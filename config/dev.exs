import Config

# Configure your database
config :spacenova, SpaceNova.Repo,
  username: "postgres",
  password: "postgres",
  hostname: "localhost",
  database: "spacenova_dev",
  stacktrace: true,
  show_sensitive_data_on_connection_error: true,
  pool_size: 10

# For development, we disable any cache and enable
# debugging and code reloading.
#
# The watchers configuration can be used to run external
# watchers to your application. For example, we can use it
# to bundle .js and .css sources.
config :spacenova_web, SpaceNovaWeb.Endpoint,
  # Dev cockpit and paired HMD must both reach the same Phoenix server.
  # Bind all interfaces by default for LAN headset access. Run on a trusted
  # network; set SPACENOVA_LOOPBACK_ONLY=1 to restrict access to this laptop.
  http: [
    ip:
      if((System.get_env("SPACENOVA_LOOPBACK_ONLY") || System.get_env("SUNRACER_LOOPBACK_ONLY")) == "1", do: {127, 0, 0, 1}, else: {0, 0, 0, 0}),
    port: 4000
  ],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "kqIfy3kcJcfaUSA/cHfmnWh/ByQViFIZM0odCFjLAj1O+aVK6y2MXqB56Gnqng2I",
  watchers: [
    esbuild: {Esbuild, :install_and_run, [:spacenova_web, ~w(--sourcemap=inline --watch)]},
    tailwind: {Tailwind, :install_and_run, [:spacenova_web, ~w(--watch)]}
  ]

# Trusted local HTTPS replaces local HTTP on the SAME port 4000. Generate
# certificates with mkcert (see clients/tauri/README.md) and opt in with
# SPACENOVA_DEV_HTTPS=1. HTTP remains the default in development.
if (System.get_env("SPACENOVA_DEV_HTTPS") || System.get_env("SUNRACER_DEV_HTTPS")) == "1" do
  cert_dir = Path.expand("../apps/spacenova_web/priv/cert", __DIR__)

  config :spacenova_web, SpaceNovaWeb.Endpoint,
    http: false,
    url: [host: "localhost", scheme: "https", port: 4000],
    https: [
      ip: {127, 0, 0, 1},
      port: 4000,
      cipher_suite: :strong,
      certfile: Path.join(cert_dir, "localhost.pem"),
      keyfile: Path.join(cert_dir, "localhost-key.pem")
    ]
end

# The Galaxy headset requires a secure context for orientation sensors.
# Always run its separate HTTPS listener on port 4443 in development.
# Tauri keeps the ordinary HTTP listener on port 4000. No launch flags needed.
# Use a certificate trusted by Android with the LAN address in its SAN.
#
# Prefer an explicit host override for unusual networks; otherwise discover the
# laptop's active private Wi-Fi/LAN IP, prioritizing Wi-Fi over wired/VPN.
# This is intentionally restricted to the dev config: production TLS is
# terminated independently by Caddy.
# CI compiles the desktop assets without launching the headset listener. Only
# interactive local development requires locally trusted HMD certificates.
if System.get_env("CI") != "true" do
  lan_host =
    case (System.get_env("SPACENOVA_DEV_LAN_HOST") || System.get_env("SUNRACER_DEV_LAN_HOST")) do
      host when is_binary(host) and host != "" ->
        String.trim(host)

      _ ->
        interfaces =
          case :inet.getifaddrs() do
            {:ok, found} -> found
            {:error, _reason} -> []
          end

        candidates =
          for {interface, attrs} <- interfaces,
              :up in Keyword.get(attrs, :flags, []),
              {:addr, {a, b, c, d}} <- attrs,
              a == 10 or (a == 172 and b in 16..31) or
                (a == 192 and b == 168) or (a == 100 and b in 64..127) do
            name = to_string(interface)

            priority =
              cond do
                String.match?(name, ~r/^(wl|wlan|wifi)/i) -> 0
                String.match?(name, ~r/^(en|eth)/i) -> 1
                String.match?(name, ~r/^(usb|rndis)/i) -> 2
                String.match?(name, ~r/^(tailscale|wg|tun|tap)/i) -> 3
                String.match?(name, ~r/^(docker|veth|br-|virbr|podman)/i) -> 9
                true -> 4
              end

            {priority, {a, b, c, d}}
          end

        case candidates |> Enum.sort_by(&elem(&1, 0)) |> List.first() do
          {_, address} ->
            address |> :inet.ntoa() |> to_string()

          nil ->
            nil
        end
    end

  private_lan? =
    case lan_host && :inet.parse_address(String.to_charlist(lan_host)) do
      {:ok, {a, b, c, d}}
      when b in 0..255 and c in 0..255 and d in 1..254 and
             (a == 10 or (a == 172 and b in 16..31) or
                (a == 192 and b == 168) or (a == 100 and b in 64..127)) ->
        true

      _ ->
        false
    end

  cert_dir = Path.expand("../apps/spacenova_web/priv/cert", __DIR__)
  certfile = Path.join(cert_dir, "localhost.pem")
  keyfile = Path.join(cert_dir, "localhost-key.pem")

  certified? = File.regular?(certfile) and File.regular?(keyfile)

  # A missing certificate withholds the headset listener; it never downgrades it
  # to plain HTTP. Desktop play on port 4000 is configured above and unaffected,
  # so ordinary development needs no environment variables to boot.
  withheld =
    cond do
      not private_lan? ->
        "no active private LAN IPv4 was found. Connect Wi-Fi, or set " <>
          "SPACENOVA_DEV_LAN_HOST to the laptop's LAN address."

      not certified? ->
        "the TLS certificate or key is missing from #{cert_dir}. Generate a " <>
          "locally trusted certificate with mkcert covering localhost, 127.0.0.1 " <>
          "and #{lan_host}, then trust the issuing CA on the phone. " <>
          "Never commit certificate private keys."

      true ->
        nil
    end

  if withheld do
    IO.puts(:stderr, """

    [SpaceNova] Headset SBS/VR on port 4443 is not being served: #{withheld}
    Desktop play on http://127.0.0.1:4000 is unaffected.
    """)
  else
    config :spacenova_web, SpaceNovaWeb.Endpoint,
      https: [
        ip: {0, 0, 0, 0},
        port: 4443,
        cipher_suite: :strong,
        certfile: certfile,
        keyfile: keyfile
      ]

    config :spacenova_web, :helmet_dev_lan_https_origin, "https://" <> lan_host <> ":4443"
  end
end

# Reload browser tabs when matching files change.
config :spacenova_web, SpaceNovaWeb.Endpoint,
  live_reload: [
    web_console_logger: true,
    patterns: [
      # Static assets, except user uploads
      ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$",
      # Gettext translations
      ~r"priv/gettext/.*\.po$",
      # Router, Controllers, LiveViews and LiveComponents
      ~r"lib/spacenova_web/router\.ex$",
      ~r"lib/spacenova_web/(controllers|live|components)/.*\.(ex|heex)$"
    ]
  ]

# Development registration emails remain local (Swoosh.Local).
config :spacenova_web,
  registration_email_enabled: true,
  registration_from: "noreply@localhost"

# The Tauri development webview uses its own local origin while Phoenix
# listens on 4000. Keep this allowlist development-only and exact-match.
# Production does not load config/dev.exs.
config :spacenova_web, native_dev_socket_origins: ["http://127.0.0.1:1430"]

# HMD pairing uses the laptop's discovered LAN address (e.g. 192.168.x.x)
# but /socket has its own origin check. In development only, accept HTTP
# WebSocket origins matching this machine's active HMD LAN host list.
# Production does not load this setting.
config :spacenova_web, allow_hmd_lan_socket_origin: true

# Enable dev routes for dashboard and mailbox
config :spacenova_web, dev_routes: true

# Do not include metadata nor timestamps in development logs
config :logger, :default_formatter, format: "[$level] $message\n"

# Initialize plugs at runtime for faster development compilation
config :phoenix, :plug_init_mode, :runtime

config :phoenix_live_view,
  # Include debug annotations and locations in rendered markup.
  # Changing this configuration will require mix clean and a full recompile.
  debug_heex_annotations: true,
  debug_attributes: true,
  # Enable helpful, but potentially expensive runtime checks
  enable_expensive_runtime_checks: true

# Disable swoosh api client as it is only required for production adapters.
config :swoosh, :api_client, false

# Set a higher stacktrace during development. Avoid configuring such
# in production as building large stacktraces may be expensive.
config :phoenix, :stacktrace_depth, 20
