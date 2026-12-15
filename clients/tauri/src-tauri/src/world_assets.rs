//! Local, content-addressed world storage. No network or arbitrary path IPC.
use ring::digest::{digest, SHA256};
use std::{fs, io::Read, path::{Path, PathBuf}};
use tauri::{AppHandle, Manager, WebviewWindow};
#[cfg(test)]
use std::{io::Write, sync::Mutex};

const MAX_BYTES: u64 = 256 * 1024 * 1024;
const FILE_NAME: &str = "continental_gateway.eqg";
#[cfg(test)]
static INSTALL_LOCK: Mutex<()> = Mutex::new(());

fn valid_digest(value: &str) -> bool {
    value.len() == 64 && value.bytes().all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

fn archive_path(root: &Path, sha: &str) -> Result<PathBuf, String> {
    if !valid_digest(sha) {
        return Err("Invalid world revision digest.".into());
    }
    Ok(root.join(sha).join(FILE_NAME))
}

fn root(app: &AppHandle) -> Result<PathBuf, String> {
    Ok(app.path().app_local_data_dir().map_err(|e| e.to_string())?.join("world-assets"))
}

fn verified_bytes(path: &Path, sha: &str) -> Result<Vec<u8>, String> {
    verified_bytes_with_limit(path, sha, MAX_BYTES)
}

fn verified_bytes_with_limit(path: &Path, sha: &str, limit: u64) -> Result<Vec<u8>, String> {
    let metadata = fs::symlink_metadata(path).map_err(|_| "Required world archive is not installed.".to_string())?;
    if !metadata.is_file() || metadata.len() == 0 || metadata.len() > limit {
        return Err("Invalid world archive size or file type.".into());
    }
    let mut bytes = Vec::with_capacity(metadata.len() as usize);
    fs::File::open(path).map_err(|e| e.to_string())?
        .take(limit + 1).read_to_end(&mut bytes).map_err(|e| e.to_string())?;
    if bytes.len() as u64 != metadata.len() || bytes.len() as u64 > limit {
        return Err("World archive changed while reading.".into());
    }
    let actual: String = digest(&SHA256, &bytes).as_ref().iter().map(|b| format!("{b:02x}")).collect();
    if actual != sha {
        return Err("World archive SHA-256 does not match the required revision.".into());
    }
    Ok(bytes)
}

// Keep the verified installation primitive under test until the downloader is implemented.
#[cfg(test)]
fn install(root: &Path, source: &Path, sha: &str) -> Result<(), String> {
    let destination = archive_path(root, sha)?;
    let _guard = INSTALL_LOCK.lock().map_err(|_| "World installation lock unavailable.")?;
    let bytes = verified_bytes(source, sha)?;
    if verified_bytes(&destination, sha).is_ok() {
        return Ok(());
    }
    let dir = destination.parent().ok_or("Invalid world directory.")?;
    fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    // Write privately to a fresh staging file. A rejected source never touches
    // the installed archive. Keep the previous valid revision by digest.
    let mut temporary = None;
    for i in 0..100 {
        let path = dir.join(format!(".install-{}-{i}.tmp", std::process::id()));
        match fs::OpenOptions::new().write(true).create_new(true).open(&path) {
            Ok(file) => { temporary = Some((path, file)); break; }
            Err(e) if e.kind() == std::io::ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(e.to_string()),
        }
    }
    let (temp, mut file) = temporary.ok_or("Cannot allocate world staging file.")?;
    let result = (|| {
        file.write_all(&bytes).map_err(|e| e.to_string())?;
        file.sync_all().map_err(|e| e.to_string())?;
        drop(file);
        verified_bytes(&temp, sha)?;
        // Windows cannot rename over an existing file. Remove only an invalid
        // destination after the replacement has passed checksum verification.
        if destination.exists() || fs::symlink_metadata(&destination).is_ok() {
            fs::remove_file(&destination).map_err(|e| e.to_string())?;
        }
        fs::rename(&temp, &destination).map_err(|e| e.to_string())?;
        Ok(())
    })();
    if result.is_err() { let _ = fs::remove_file(&temp); }
    result
}

#[tauri::command]
pub async fn world_asset_check(app: AppHandle, window: WebviewWindow, digest: String) -> Result<u64, String> {
    crate::network::require_local(&window)?;
    let path = archive_path(&root(&app)?, &digest)?;
    tauri::async_runtime::spawn_blocking(move || {
        verified_bytes(&path, &digest).map(|bytes| bytes.len() as u64)
    }).await.map_err(|e| e.to_string())?
}

#[tauri::command]
pub async fn world_asset_read(app: AppHandle, window: WebviewWindow, digest: String) -> Result<tauri::ipc::Response, String> {
    crate::network::require_local(&window)?;
    let path = archive_path(&root(&app)?, &digest)?;
    let bytes = tauri::async_runtime::spawn_blocking(move || verified_bytes(&path, &digest))
        .await.map_err(|e| e.to_string())??;
    Ok(tauri::ipc::Response::new(bytes))
}

// Read-only, digest-addressed equipment storage. No arbitrary paths, network,
// write IPC or publication authority.
#[tauri::command]
pub async fn equipment_asset_read(app: AppHandle, window: WebviewWindow, digest: String) -> Result<tauri::ipc::Response, String> {
    crate::network::require_local(&window)?;
    if !valid_digest(&digest) {
        return Err("Invalid equipment revision digest.".into());
    }
    let path = app.path().app_local_data_dir().map_err(|e| e.to_string())?
        .join("equipment-assets").join(&digest).join("model.glb");
    let bytes = tauri::async_runtime::spawn_blocking(move || verified_bytes_with_limit(&path, &digest, 16 * 1024 * 1024))
        .await.map_err(|e| e.to_string())??;
    Ok(tauri::ipc::Response::new(bytes))
}

// Explicit developer-only readiness check. A released binary cannot enable
// this path, even if the environment flag is set. Keep the published gate
// independent, and never accept a remote server origin.
#[tauri::command]
pub async fn local_equipment_playtest_check(app: AppHandle, window: WebviewWindow, origin: String) -> Result<(), String> {
    crate::network::require_local(&window)?;
    if !cfg!(debug_assertions) || std::env::var("SPACENOVA_LOCAL_PLAYTEST").as_deref() != Ok("1")
        || origin != "http://127.0.0.1:4000" {
        return Err("Local equipment playtest is not enabled.".into());
    }
    let data = app.path().app_local_data_dir().map_err(|e| e.to_string())?;
    tauri::async_runtime::spawn_blocking(move || {
        let world = "a0d651692671816bfd07d37c7b20feb46becc4d7ef80f1952db58b2f495df8ae";
        let equipment = "0dff4a25701e56256de5189836bb931dc3d47546b543294a36e351b9822d5aec";
        verified_bytes(&archive_path(&data.join("world-assets"), world)?, world)?;
        verified_bytes_with_limit(&data.join("equipment-assets").join(equipment).join("model.glb"), equipment, 16 * 1024 * 1024)?;
        Ok(())
    }).await.map_err(|e| e.to_string())?
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn paths_accept_only_lowercase_sha256() {
        let root = Path::new("world-assets");
        assert!(archive_path(root, &"a".repeat(64)).is_ok());
        for invalid in ["../secret", "abc", &"A".repeat(64), &"g".repeat(64)] {
            assert!(archive_path(root, invalid).is_err());
        }
    }

    #[test]
    fn import_verifies_content_and_never_replaces_with_wrong_revision() {
        let dir = std::env::temp_dir().join(format!("spacenova-world-test-{}-{:?}", std::process::id(), std::thread::current().id()));
        fs::create_dir_all(&dir).unwrap();
        let source = dir.join("source.eqg");
        let bytes = b"test world";
        let sha: String = digest(&SHA256, bytes).as_ref().iter().map(|b| format!("{b:02x}")).collect();
        fs::write(&source, bytes).unwrap();
        let root = dir.join("installed");
        install(&root, &source, &sha).unwrap();
        let destination = archive_path(&root, &sha).unwrap();
        assert_eq!(verified_bytes(&destination, &sha).unwrap(), bytes);
        fs::write(&source, b"wrong revision").unwrap();
        assert!(install(&root, &source, &sha).is_err());
        assert_eq!(verified_bytes(&destination, &sha).unwrap(), bytes);
        fs::remove_dir_all(dir).unwrap();
    }
}
