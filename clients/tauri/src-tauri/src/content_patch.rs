//! Native content patcher. No paths/URLs supplied by catalog or webview.
//! TLS authenticates the official origin; SHA-256 authenticates the bytes
//! against that origin's manifest. Application updates remain separately signed.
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
async fn response(client: &reqwest::Client, url: String) -> Result<reqwest::Response, String> {
    let response = client.get(url).send().await.map_err(|e| format!("Content server unavailable: {e}"))?;
    if !response.status().is_success() {
        return Err(format!("Content server returned HTTP {}.", response.status().as_u16()));
    }
    Ok(response)
}
async fn manifest(client: &reqwest::Client, origin: &str) -> Result<Manifest, String> {
    let mut r = response(client, format!("{origin}/game-content/v1/manifest.json")).await?;
    let mut bytes = Vec::new();
    while let Some(chunk) = r.chunk().await.map_err(|e| e.to_string())? {
        if bytes.len().saturating_add(chunk.len()) > MANIFEST_CAP { return Err("Content manifest too large.".into()); }
        bytes.extend_from_slice(&chunk);
    }
    serde_json::from_slice(&bytes).map_err(|_| "Invalid content manifest JSON.".into())
}
async fn download(client: &reqwest::Client, origin: &str, path: &Path, a: &Asset,
                  total: u64, done: u64) -> Result<(), String> {
    let dir = path.parent().ok_or("Invalid content directory.")?;
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    let temp = Temp(dir.join(format!(".patch-{}-{}", std::process::id(), NEXT_TEMP.fetch_add(1, Ordering::Relaxed))));
    let mut file = fs::OpenOptions::new().write(true).create_new(true).open(&temp.0).map_err(|e| e.to_string())?;
    let mut r = response(client, format!("{origin}/game-content/v1/{}/{}", a.kind, a.sha256)).await?;
    if r.content_length().is_some_and(|n| n != a.bytes) { return Err("Content length mismatch.".into()); }
    let mut hash = Context::new(&SHA256);
    let mut received = 0u64;
    while let Some(chunk) = r.chunk().await.map_err(|e| e.to_string())? {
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
    let mut builder = reqwest::Client::builder().redirect(reqwest::redirect::Policy::none())
        .connect_timeout(Duration::from_secs(10)).timeout(Duration::from_secs(300));
    if origin.starts_with("http://") { builder = builder.no_proxy(); }
    let client = builder.build().map_err(|e| e.to_string())?;
    let m = manifest(&client, &origin).await?;
    let total = validate(&m)?;
    let root = app.path().app_local_data_dir().map_err(|e| e.to_string())?;
    let mut done = 0;
    for a in &m.assets {
        update(total, done, 0, "Verifying installed content");
        let path = target(&root, a);
        if !verified(&path, a) {
            download(&client, &origin, &path, a, total, done).await?;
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
