#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod network;
mod native_loopback;
mod remembered_login;
mod sbs_relay_probe;
mod helmet_gateway;
mod gamepad;
mod world_assets;
mod content_patch;

use std::sync::atomic::{AtomicBool, Ordering};
use tauri::menu::{Menu, MenuItem, Submenu};
use tauri_plugin_dialog::{DialogExt, MessageDialogButtons, MessageDialogKind};
use tauri_plugin_updater::UpdaterExt;

// Only the bundled launcher can request a check. Consent, signature
// verification and installation stay native; remote pages get no capability.
static UPDATE_ACTIVE: AtomicBool = AtomicBool::new(false);

struct UpdateGuard;

impl Drop for UpdateGuard {
    fn drop(&mut self) {
        UPDATE_ACTIVE.store(false, Ordering::Release);
    }
}

#[tauri::command]
async fn check_client_update(app: tauri::AppHandle, window: tauri::WebviewWindow) -> Result<String, String> {
    network::require_local(&window)?;
    check_for_updates(app).await
}
fn main() {
    tauri::Builder::default()
        .manage(gamepad::GamepadState::start())
        .invoke_handler(tauri::generate_handler![
            check_client_update,
            gamepad::gamepad_snapshot,
            world_assets::world_asset_check,
            world_assets::world_asset_read,
            world_assets::equipment_asset_read,
            content_patch::patch_game_content,
            content_patch::content_patch_progress,
            network::get_network_settings,
            network::save_network_settings,
            network::restart_client,
            network::open_account_page,
            native_loopback::native_loopback_post,
            remembered_login::remembered_credential,
            helmet_gateway::start_helmet_gateway,
            helmet_gateway::stop_helmet_gateway,
            helmet_gateway::helmet_gateway_status,
            sbs_relay_probe::sbs_lan_address,
            sbs_relay_probe::start_sbs_relay_probe,
            sbs_relay_probe::configure_sbs_relay_tls,
            sbs_relay_probe::sbs_relay_probe_status,
            sbs_relay_probe::stop_sbs_relay_probe,
            sbs_relay_probe::publish_sbs_relay_world,
        ])
        // Native menu is independent of page loading and Javascript IPC.
        .menu(|app| {
            let restart = MenuItem::with_id(app, "restart-launcher", "Restart client", true, None::<&str>)?;
            let reset = MenuItem::with_id(app, "reset-network", "Use system networking and restart", true, None::<&str>)?;
            Menu::with_items(app, &[&Submenu::with_items(app, "Connection recovery", true, &[&restart, &reset])?])
        })
        .on_menu_event(|app, event| {
            if event.id() == "restart-launcher" {
                app.restart();
            } else if event.id() == "reset-network" {
                let handle = app.clone();
                app.dialog().message("Disable the manual proxy and restart SpaceNova? System networking will be used.")
                    .title("Connection recovery")
                    .buttons(MessageDialogButtons::OkCancel)
                    .show(move |accepted| {
                        if accepted {
                            match network::reset_proxy(&handle) {
                                Ok(()) => handle.restart(),
                                Err(error) => handle.dialog().message(error).title("Unable to reset networking").show(|_| {}),
                            }
                        }
                    });
            }
        })
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .setup(|app| {
            // Create the installed production webview using its bundled window
            // configuration, with an optional native SOCKS5 tunnel override.
            // Never expose this control to the remote page or enable it by default.
            let window_config = &app.config().app.windows[0];
            let mut window = tauri::WebviewWindowBuilder::from_config(app.handle(), window_config)?
                .on_navigation(|url| {
                    let allowed = network::bundled_url(url);
                    if !allowed {
                        // Avoid logging query strings or credentials.
                        eprintln!("SpaceNova: blocked main navigation to {}://{}:{}",
                            url.scheme(), url.host_str().unwrap_or(""), url.port_or_known_default().unwrap_or(0));
                    }
                    allowed
                })
                .on_page_load(|_window, payload| {
                    let url = payload.url();
                    eprintln!("SpaceNova: main page {:?} {}://{}{}",
                        payload.event(), url.scheme(), url.host_str().unwrap_or(""),
                        if network::bundled_url(url) { url.path() } else { "" });
                });

            let proxy = network::startup_proxy(app.handle());
            if let Some(proxy_url) = proxy.as_ref() {
                window = window.proxy_url(proxy_url.parse()?);
                eprintln!("SpaceNova: native webview proxy enabled ({proxy_url})");
            }

            let main = window.build()?;
            // Linux's default Wry proxy settings have no host exclusions.
            // Apply local bypasses and explicitly reload the packaged entry.
            #[cfg(target_os = "linux")]
            if let Some(proxy_url) = proxy {
                network::local_proxy_bypass(&main, proxy_url, true)?;
            }
            #[cfg(not(target_os = "linux"))]
            let _ = main;

            let handle = app.handle().clone();
            tauri::async_runtime::spawn(async move {
                if let Err(error) = check_for_updates(handle).await {
                    // Never block game access when GitHub Releases is unreachable
                    // (for example, on a restricted institutional network).
                    eprintln!("SpaceNova update check unavailable: {error}");
                }
            });
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("failed to launch the SpaceNova desktop client");
}

async fn check_for_updates(app: tauri::AppHandle) -> Result<String, String> {
    // Keep one check, confirmation or installation in flight across both entry points.
    if UPDATE_ACTIVE.compare_exchange(false, true, Ordering::Acquire, Ordering::Relaxed).is_err() {
        return Ok("An update check or installation is already in progress.".into());
    }
    let _guard = UpdateGuard;
    // The Linux updater is intended for self-contained AppImages, not .deb
    // installations managed by apt/dpkg.
    #[cfg(target_os = "linux")]
    if std::env::var_os("APPIMAGE").is_none() {
        return Ok("For Debian packages, download and install the latest .deb from GitHub Releases. In-app updates are available for AppImage and Windows.".into());
    }

    let updater = app
        .updater_builder()
        .timeout(std::time::Duration::from_secs(15))
        .build().map_err(|error| error.to_string())?;

    let Some(update) = updater.check().await.map_err(|error| error.to_string())? else {
        return Ok("SpaceNova is up to date.".into());
    };
    let version = update.version.clone();
    let (send, receive) = tokio::sync::oneshot::channel();
    app.dialog()
        .message(format!(
            "SpaceNova {version} is available. Download and install the signed update now?"
        ))
        .title("SpaceNova update available")
        .buttons(MessageDialogButtons::OkCancel)
        .show(move |accepted| { let _ = send.send(accepted); });

    let accepted = receive.await.unwrap_or(false);
    if !accepted {
        return Ok(format!("SpaceNova {version} is available. Update postponed."));
    }

    match update.download_and_install(|_, _| {}, || {}).await {
        Ok(()) => {
            // Windows exits automatically when NSIS begins installing.
            #[cfg(not(target_os = "windows"))]
            app.restart();
            #[allow(unreachable_code)]
            Ok("Update installed. Restarting SpaceNova.".into())
        }
        Err(error) => {
            eprintln!("SpaceNova update installation failed: {error}");
            app.dialog()
                .message("The signed update could not be installed.")
                .kind(MessageDialogKind::Error)
                .title("SpaceNova update failed")
                .show(|_| {});
            Err(error.to_string())
        }
    }
}
