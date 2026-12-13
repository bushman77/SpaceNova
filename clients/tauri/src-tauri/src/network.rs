//! Native-only networking preferences. Remote Phoenix pages never receive
//! the Tauri capability for these commands. No SSH credentials are stored.
use serde::{Deserialize, Serialize};
use std::{fs, path::PathBuf};
use tauri::{AppHandle, Manager, Url, WebviewUrl, WebviewWindow, WebviewWindowBuilder};

#[derive(Clone, Debug, Deserialize, Serialize)]
pub struct NetworkSettings {
    pub mode: String,
    pub host: String,
    pub port: u16,
}

impl Default for NetworkSettings {
    fn default() -> Self {
        Self {
            mode: "system".into(),
            host: "127.0.0.1".into(),
            port: 1080,
        }
    }
}

#[derive(Serialize)]
pub struct NetworkView {
    pub saved: NetworkSettings,
    pub warning: Option<String>,
}

fn settings_path(app: &AppHandle) -> Result<PathBuf, String> {
    Ok(app
        .path()
        .app_config_dir()
        .map_err(|error| error.to_string())?
        .join("network.json"))
}

fn validate(settings: &NetworkSettings) -> Result<(), String> {
    if settings.mode != "system" && settings.mode != "socks5" {
        return Err("Choose system networking or SOCKS5.".into());
    }
    if settings.port == 0 {
        return Err("The proxy port must be between 1 and 65535.".into());
    }
    if settings.host.is_empty()
        || settings.host.len() > 253
        || !settings.host.is_ascii()
        || !settings
            .host
            .bytes()
            .all(|c| c.is_ascii_alphanumeric() || c == b'.' || c == b'-')
        || (settings.host.starts_with('.') || settings.host.starts_with('-'))
        || (settings.host.ends_with('.') || settings.host.ends_with('-'))
    {
        return Err("Enter a valid DNS hostname or IPv4 proxy address.".into());
    }
    Ok(())
}

fn load(app: &AppHandle) -> Result<NetworkSettings, String> {
    let path = settings_path(app)?;
    let content = match fs::read_to_string(path) {
        Ok(content) => content,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
            return Ok(NetworkSettings::default())
        }
        Err(error) => return Err(error.to_string()),
    };
    let settings: NetworkSettings =
        serde_json::from_str(&content).map_err(|error| error.to_string())?;
    validate(&settings)?;
    Ok(settings)
}

fn save(app: &AppHandle, settings: &NetworkSettings) -> Result<(), String> {
    validate(settings)?;
    let path = settings_path(app)?;
    fs::create_dir_all(path.parent().ok_or("Invalid settings path")?)
        .map_err(|error| error.to_string())?;
    let temp = path.with_extension("json.tmp");
    let bytes = serde_json::to_vec_pretty(settings).map_err(|error| error.to_string())?;
    fs::write(&temp, bytes).map_err(|error| error.to_string())?;
    fs::rename(temp, path).map_err(|error| error.to_string())?;
    Ok(())
}

// IMPORTANT: Tauri's IPC capability (tauri.conf.json: local=true, windows=
// ["main"]) is the authoritative request-origin guard. The runtime checks
// the ORIGIN OF EACH INVOKE, including after navigation to a remote URL.
// Do not re-check WebviewWindow::url() here: on Linux/WebKitGTK it can
// disagree with the actual local IPC origin and incorrectly reject the
// bundled launcher. Restrict commands to the one permitted window as a
// second, independent check. No remote capability is granted.
fn require_main_window_label(label: &str) -> Result<(), String> {
    if label == "main" {
        Ok(())
    } else {
        Err("Native launcher commands are restricted to the SpaceNova main window.".into())
    }
}

pub(crate) fn require_local(window: &WebviewWindow) -> Result<(), String> {
    require_main_window_label(window.label())
}

pub fn startup_proxy(app: &AppHandle) -> Option<String> {
    // Saved launcher preferences are the sole proxy authority.
    match load(app) {
        Ok(settings) if settings.mode == "socks5" => {
            Some(format!("socks5://{}:{}", settings.host, settings.port))
        }
        Ok(_) => None,
        Err(error) => {
            eprintln!("SpaceNova: invalid local network preferences ({error}); using system proxy");
            None
        }
    }
}

#[tauri::command]
pub fn get_network_settings(
    app: AppHandle,
    window: WebviewWindow,
) -> Result<NetworkView, String> {
    require_local(&window)?;
    Ok(match load(&app) {
        Ok(saved) => NetworkView { saved, warning: None },
        Err(error) => NetworkView {
            saved: NetworkSettings::default(),
            warning: Some(format!("Invalid saved preferences: {error}. Choose and save new settings.")),
        },
    })
}

#[tauri::command]
pub fn save_network_settings(
    app: AppHandle,
    window: WebviewWindow,
    settings: NetworkSettings,
) -> Result<(), String> {
    require_local(&window)?;
    save(&app, &settings)
}

#[tauri::command]
pub fn restart_client(app: AppHandle, window: WebviewWindow) -> Result<(), String> {
    require_local(&window)?;
    app.restart();
}

pub(crate) fn reset_proxy(app: &AppHandle) -> Result<(), String> {
    save(app, &NetworkSettings::default())
}

// Keep the local packaged protocol and local Phoenix out of the remote
// proxy route. Do not change certificate validation or remote routing.
#[cfg(target_os = "linux")]
pub(crate) fn local_proxy_bypass(window: &WebviewWindow, proxy: String, reload_launcher: bool) -> tauri::Result<()> {
    use webkit2gtk::{NetworkProxyMode, NetworkProxySettings, WebContextExt, WebViewExt, WebsiteDataManagerExt};
    window.with_webview(move |platform| {
        let view = platform.inner();
        if let Some(manager) = view.context().and_then(|context| context.website_data_manager()) {
            let mut settings = NetworkProxySettings::new(Some(proxy.as_str()), &["localhost", "tauri.localhost", "ipc.localhost", "127.0.0.1", "::1"]);
            manager.set_network_proxy_settings(NetworkProxyMode::Custom, Some(&mut settings));
            if reload_launcher {
                view.load_uri("tauri://localhost/index.html");
            }
        } else {
            eprintln!("SpaceNova: local proxy bypass could not be applied; use Connection recovery.");
        }
    })
}

// Never replace the bundled launcher with a remote network page.
pub(crate) fn bundled_url(url: &Url) -> bool {
    (url.scheme() == "tauri" && url.host_str() == Some("localhost")) ||
        (matches!(url.scheme(), "http" | "https") &&
            url.host_str() == Some("tauri.localhost") && url.port().is_none())
}

fn account_destination(raw: &str) -> Result<Url, String> {
    let url = Url::parse(raw).map_err(|_| "Invalid account page address.")?;
    let local = matches!(url.host_str(), Some("127.0.0.1" | "localhost" | "[::1]"));
    let network = match url.scheme() {
        "https" => matches!(url.port_or_known_default(), Some(443 | 4000)),
        "http" => local && url.port() == Some(4000),
        _ => false,
    };
    if !network || bundled_url(&url) || url.host_str().is_none() ||
        !url.username().is_empty() || url.password().is_some() ||
        url.query().is_some() || url.fragment().is_some() ||
        !matches!(url.path(), "/" | "/register" | "/forgot-password") {
        return Err("Unsupported account page address.".into());
    }
    Ok(url)
}

// No native IPC capability is granted to the account window. Async IPC
// avoids synchronous WebView2 window creation deadlocks.
#[tauri::command]
pub async fn open_account_page(app: AppHandle, window: WebviewWindow, destination: String) -> Result<(), String> {
    require_local(&window)?;
    let url = account_destination(&destination)?;
    if let Some(existing) = app.get_webview_window("account") {
        existing.set_focus().map_err(|e| e.to_string())?;
        return Err("Close the existing website window before opening another page.".into());
    }
    let origin = url.origin();
    let mut builder = WebviewWindowBuilder::new(&app, "account", WebviewUrl::External(url))
        .title("SpaceNova — Account / Website")
        .inner_size(1050.0, 760.0)
        .on_navigation(move |next| next.origin() == origin && !bundled_url(next));
    let proxy = startup_proxy(&app);
    if let Some(address) = proxy.as_ref() {
        builder = builder.proxy_url(address.parse().map_err(|_| "Invalid proxy address.")?);
    }
    let account = builder.build().map_err(|e| e.to_string())?;
    #[cfg(target_os = "linux")]
    if let Some(address) = proxy {
        local_proxy_bypass(&account, address, false).map_err(|e| e.to_string())?;
    }
    #[cfg(not(target_os = "linux"))]
    let _ = account;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn launcher_command_requires_the_main_window() {
        // Remote origins are denied by Tauri's local-only command ACL,
        // tested separately against the packaged capability declaration.
        assert!(require_main_window_label("main").is_ok());
        assert!(require_main_window_label("remote").is_err());
        assert!(require_main_window_label("popup").is_err());
        assert!(require_main_window_label("").is_err());
    }

    #[test]
    fn bundled_and_account_origins_stay_separate() {
        assert!(bundled_url(&Url::parse("tauri://localhost/index.html").unwrap()));
        assert!(bundled_url(&Url::parse("http://tauri.localhost/game.html").unwrap()));
        assert!(!bundled_url(&Url::parse("https://spacenova.info/register").unwrap()));
        assert!(account_destination("https://spacenova.info/register").is_ok());
        assert!(account_destination("http://127.0.0.1:4000/forgot-password").is_ok());
        for invalid in ["tauri://localhost/index.html", "http://tauri.localhost/",
            "https://tauri.localhost/", "https://spacenova.info/play",
            "http://example.com/register", "https://user:secret@example.com/register"] {
            assert!(account_destination(invalid).is_err(), "{invalid}");
        }
    }

    #[test]
    fn defaults_and_proxy_inputs() {
        assert_eq!(NetworkSettings::default().mode, "system");
        assert!(validate(&NetworkSettings {
            mode: "socks5".into(),
            host: "127.0.0.1".into(),
            port: 1080
        }).is_ok());
        assert!(validate(&NetworkSettings {
            mode: "socks5".into(),
            host: "somewhere@evil".into(),
            port: 1080
        }).is_err());
        assert!(validate(&NetworkSettings {
            mode: "https".into(),
            host: "127.0.0.1".into(),
            port: 1080
        }).is_err());
    }
}
