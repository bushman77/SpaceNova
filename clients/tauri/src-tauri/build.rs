fn main() {
    tauri_build::try_build(
        tauri_build::Attributes::new().app_manifest(
            tauri_build::AppManifest::new().commands(&[
                "check_client_update",
                "gamepad_snapshot",
                "world_asset_check",
                "world_asset_read",
                "get_network_settings",
                "save_network_settings",
                "restart_client",
                "open_account_page",
                "native_loopback_post",
                "remembered_credential",
                "start_helmet_gateway",
                "stop_helmet_gateway",
                "helmet_gateway_status",
                "sbs_lan_address",
                "start_sbs_relay_probe",
                "configure_sbs_relay_tls",
                "sbs_relay_probe_status",
                "stop_sbs_relay_probe",
                "publish_sbs_relay_world",
            ]),
        ),
    )
    .expect("Unable to generate local-network command permissions");
}
