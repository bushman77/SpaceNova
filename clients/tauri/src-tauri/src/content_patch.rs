//! Native content patcher. Game-server origin and content origin are independent.
//! Release tag and manifest SHA-256 are pinned by the client; no catalog or
//! webview-supplied download URLs. Application updates remain separately signed.
use ring::digest::{Context, SHA256};
use serde::{Deserialize, Serialize};
use std::{
    collections::HashSet,
    fs,
    io::Write,
    path::{Path, PathBuf},
    sync::{Mutex, atomic::{AtomicBool, AtomicU64, Ordering}},
    time::Duration,
};
use tauri::{AppHandle, Manager, WebviewWindow};

const RELEASE_BASE: &str = "https://github.com/bushman77/SpaceNova-assets/releases/download/content-v0.1.0";
const MANIFEST_SHA256: &str = "b3b5dabf52bc00e64340369bfb16e0661cd62a118241d5b06386c529c446b9ce";
const REQUIRED_WORLD_SHA256: &str = "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae";
const MANIFEST_CAP: usize = 65536;
const TOTAL_CAP: u64 = 2 * 1024 * 1024 * 1024;
static ACTIVE: AtomicBool = AtomicBool::new(false);
static NEXT_TEMP: AtomicU64 = AtomicU64::new(0);
static PROGRESS: Mutex<Progress> = Mutex::new(Progress {
    total: 0, verified: 0, received: 0, phase: "Checking manifest",
});
#[derive(Clone, Serialize)]
pub struct Progress {
    total: u64,
    verified: u64,
    received: u64,
    phase: &'static str,
}
#[derive(Deserialize)]
struct Manifest { schema: String, assets: Vec<Asset> }
#[derive(Deserialize)]
struct Asset { kind: String, sha256: String, bytes: u64 }

struct ActiveGuard;
impl Drop for ActiveGuard {
    fn drop(&mut self) { ACTIVE.store(false, Ordering::Release); }
}
struct Temp(PathBuf);
impl Drop for Temp {
    fn drop(&mut self) { let _ = fs::remove_file(&self.0); }
}
fn update(total: u64, verified: u64, received: u64, phase: &'static str) {
    if let Ok(mut state) = PROGRESS.lock() { *state = Progress {total, verified, received, phase}; }
}
fn origin_allowed(origin: &str) -> bool {
    matches!(origin, "http://127.0.0.1:4000" | "http://localhost:4000" | "https://spacenova.info")
}
fn cap(kind: &str) -> u64 {
    match kind { "world" => 256 * 1024 * 1024, "equipment" => 16 * 1024 * 1024, _ => 0 }
}
fn valid_digest(s: &str) -> bool {
    s.len() == 64 && s.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}
fn validate(m: &Manifest) -> Result<u64, String> {
    if m.schema != "spacenova.content.v1" || m.assets.is_empty() || m.assets.len() > 128 {
        return Err("Unsupported content manifest.".into());
    }
    let mut total = 0u64;
    let mut worlds = 0;
    let mut seen = HashSet::new();
    for a in &m.assets {
        if !valid_digest(&a.sha256) || a.bytes == 0 || a.bytes > cap(&a.kind)
            || !seen.insert((&a.kind, &a.sha256)) {
            return Err("Invalid content descriptor.".into());
        }
        if a.kind == "world" { worlds += 1; }
        total = total.checked_add(a.bytes).ok_or("Content size overflow.")?;
    }
    if worlds != 1 || total > TOTAL_CAP {
        return Err("Invalid required world or content size.".into());
    }
    Ok(total)
}
fn target(root: &Path, a: &Asset) -> PathBuf {
    let (dir, name) = if a.kind == "world" {
        ("world-assets", "continental_gateway.eqg")
    } else { ("equipment-assets", "model.glb") };
    root.join(dir).join(&a.sha256).join(name)
}
fn verified(path: &Path, a: &Asset) -> bool {
    crate::world_assets::verified_bytes_with_limit(path, &a.sha256, cap(&a.kind))
        .map(|b| b.len() as u64 == a.bytes).unwrap_or(false)
}
fn release_redirect_allowed(url: &reqwest::Url) -> bool {
    url.scheme() == "https" && url.port_or_known_default() == Some(443)
        && url.username().is_empty() && url.password().is_none()
        && matches!(url.host_str(), Some("release-assets.githubusercontent.com" | "objects.githubusercontent.com" | "github-releases.githubusercontent.com"))
}
fn asset_url(a: &Asset) -> String {
    let extension = if a.kind == "world" { "eqg" } else { "glb" };
    format!("{RELEASE_BASE}/{}-{}.{extension}", a.kind, a.sha256)
}
fn decode_pinned_manifest(bytes: &[u8]) -> Result<Manifest, String> {
    let actual: String = ring::digest::digest(&SHA256, bytes).as_ref().iter().map(|b| format!("{b:02x}")).collect();
    if actual != MANIFEST_SHA256 { return Err("Published manifest SHA-256 differs from the pinned release.".into()); }
    let m: Manifest = serde_json::from_slice(bytes).map_err(|_| "Invalid content manifest JSON.")?;
    validate(&m)?;
    if !m.assets.iter().any(|a| a.kind == "world" && a.sha256 == REQUIRED_WORLD_SHA256) {
        return Err("Published release does not contain the required Earth revision.".into());
    }
    Ok(m)
}
async fn response(client: &reqwest::Client, url: String) -> Result<reqwest::Response, String> {
    // Avoid including signed CDN query strings in diagnostics.
    let response = client.get(url).send().await.map_err(|e| format!("GitHub content unavailable: {}", e.without_url()))?;
    if !response.status().is_success() {
        return Err(format!("Content server returned HTTP {}.", response.status().as_u16()));
    }
    Ok(response)
}
async fn manifest(client: &reqwest::Client) -> Result<Manifest, String> {
    let mut r = response(client, format!("{RELEASE_BASE}/manifest.json")).await?;
    let mut bytes = Vec::new();
    while let Some(chunk) = r.chunk().await.map_err(|e| e.without_url().to_string())? {
        if bytes.len().saturating_add(chunk.len()) > MANIFEST_CAP { return Err("Content manifest too large.".into()); }
        bytes.extend_from_slice(&chunk);
    }
    decode_pinned_manifest(&bytes)
}
async fn download(client: &reqwest::Client, path: &Path, a: &Asset,
                  total: u64, done: u64) -> Result<(), String> {
    let dir = path.parent().ok_or("Invalid content directory.")?;
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let temp = Temp(dir.join(format!(".patch-{}-{}", std::process::id(), NEXT_TEMP.fetch_add(1, Ordering::Relaxed))));
    let mut file = fs::OpenOptions::new().write(true).create_new(true).open(&temp.0).map_err(|e| e.to_string())?;
    let mut r = response(client, asset_url(a)).await?;
    if r.content_length().is_some_and(|n| n != a.bytes) { return Err("Content length mismatch.".into()); }
    let mut hash = Context::new(&SHA256);
    let mut received = 0u64;
    while let Some(chunk) = r.chunk().await.map_err(|e| e.without_url().to_string())? {
        received = received.checked_add(chunk.len() as u64).ok_or("Content size overflow.")?;
        if received > a.bytes { return Err("Content exceeds manifest size.".into()); }
        hash.update(&chunk);
        file.write_all(&chunk).map_err(|e| e.to_string())?;
        update(total, done, received, "Downloading content");
    }
    let actual: String = hash.finish().as_ref().iter().map(|b| format!("{b:02x}")).collect();
    if received != a.bytes || actual != a.sha256 { return Err("Content SHA-256 or size mismatch.".into()); }
    file.sync_all().map_err(|e| e.to_string())?;
    drop(file);
    if verified(path, a) { return Ok(()); }
    // Windows cannot replace an existing invalid file with rename. Never
    // remove a valid revision and only replace after the new file verifies.
    #[cfg(windows)]
    if fs::symlink_metadata(path).is_ok() { fs::remove_file(path).map_err(|e| e.to_string())?; }
    fs::rename(&temp.0, path).map_err(|e| e.to_string())?;
    Ok(())
}

#[tauri::command]
pub fn content_patch_progress(window: WebviewWindow) -> Result<Progress, String> {
    crate::network::require_local(&window)?;
    PROGRESS.lock().map(|p| p.clone()).map_err(|_| "Content progress unavailable.".into())
}

#[tauri::command]
pub async fn patch_game_content(app: AppHandle, window: WebviewWindow, origin: String) -> Result<(), String> {
    crate::network::require_local(&window)?;
    if !origin_allowed(&origin) { return Err("Select the official SpaceNova server or local development server.".into()); }
    if ACTIVE.compare_exchange(false, true, Ordering::Acquire, Ordering::Relaxed).is_err() {
        return Err("Content check already running.".into());
    }
    let _guard = ActiveGuard;
    update(0, 0, 0, "Checking manifest");
    // GitHub release downloads redirect to signed HTTPS CDN URLs. Permit only
    // the explicit asset hosts, bound the chain, and never forward credentials.
    // System proxy settings apply even when the selected game server is local.
    let client = reqwest::Client::builder()
        .redirect(reqwest::redirect::Policy::custom(|attempt| {
            if attempt.previous().len() >= 5 || !release_redirect_allowed(attempt.url()) {
                attempt.error("Unexpected GitHub content redirect")
            } else { attempt.follow() }
        }))
        .connect_timeout(Duration::from_secs(10)).timeout(Duration::from_secs(300))
        .build().map_err(|e| e.to_string())?;
    let m = manifest(&client).await?;
    let total = validate(&m)?;
    let root = app.path().app_local_data_dir().map_err(|e| e.to_string())?;
    let mut done = 0;
    for a in &m.assets {
        update(total, done, 0, "Verifying installed content");
        let path = target(&root, a);
        if !verified(&path, a) {
            download(&client, &path, a, total, done).await?;
            if !verified(&path, a) { return Err("Installed content failed verification.".into()); }
        }
        done += a.bytes;
        update(total, done, 0, "Verified content");
    }
    update(total, total, 0, "Ready");
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn pinned_release_urls_and_redirect_policy() {
        let world = Asset {kind:"world".into(),sha256:REQUIRED_WORLD_SHA256.into(),bytes:14426399};
        assert_eq!(asset_url(&world),format!("{RELEASE_BASE}/world-{REQUIRED_WORLD_SHA256}.eqg"));
        let equipment = Asset {kind:"equipment".into(),sha256:"b".repeat(64),bytes:42};
        assert_eq!(asset_url(&equipment),format!("{RELEASE_BASE}/equipment-{}.glb", "b".repeat(64)));
        for url in ["https://release-assets.githubusercontent.com/path?signature=x", "https://objects.githubusercontent.com/path", "https://github-releases.githubusercontent.com/path"] {
            assert!(release_redirect_allowed(&reqwest::Url::parse(url).unwrap()));
        }
        for url in ["http://release-assets.githubusercontent.com/path", "https://release-assets.githubusercontent.com.evil.test/path", "https://release-assets.githubusercontent.com:444/path", "https://user@objects.githubusercontent.com/path", "https://github.com/another/repository", "https://spacenova.info/path", "http://127.0.0.1:4000/path"] {
            assert!(!release_redirect_allowed(&reqwest::Url::parse(url).unwrap()), "{url}");
        }
        assert!(decode_pinned_manifest(b"{}").is_err());
        assert!(valid_digest(MANIFEST_SHA256));
    }
    #[test]
    fn catalog_rejects_paths_unknown_types_duplicates_and_missing_world() {
        let world = || Asset {kind:"world".into(),sha256:"a".repeat(64),bytes:42};
        let mut m = Manifest {schema:"spacenova.content.v1".into(),assets:vec![world()]};
        assert_eq!(validate(&m).unwrap(),42);
        m.assets.push(world());
        assert!(validate(&m).is_err());
        m.assets.pop();
        m.assets[0].sha256 = "../secret".into();
        assert!(validate(&m).is_err());
        m.assets[0] = Asset {kind:"equipment".into(),sha256:"b".repeat(64),bytes:42};
        assert!(validate(&m).is_err());
        assert!(!origin_allowed("https://spacenova.info.evil.test"));
        assert!(origin_allowed("http://127.0.0.1:4000"));
    }
}
