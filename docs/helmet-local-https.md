# Local Galaxy HMD HTTPS (SpaceNova development)

The standard `star_base` development server now launches **both** listeners
whenever you run `mix phx.server`:

- `http://127.0.0.1:4000` — desktop/Tauri gameplay
- `https://<detected-laptop-LAN-IP>:4443` — Android SBS headset, motion sensors, gaze and recenter

There is **no** `SPACENOVA_DEV_LAN_HTTPS=1` opt-in. The HTTPS listener is
mandatory in development and never changes the production/Caddy setup.

## Prerequisite: locally trusted certificate

Only for headset work. Desktop development runs without any of this.

For the headset, the files must exist on your laptop:

- `apps/spacenova_web/priv/cert/localhost.pem`
- `apps/spacenova_web/priv/cert/localhost-key.pem`

Both files, including the private key, are ignored by Git. Never commit,
share or upload the private key or your mkcert CA key.

Use `mkcert` to create a certificate covering `localhost`, `127.0.0.1`,
and **the laptop's current LAN IP**. For example, if the address is
`192.168.0.48`:

```bash
cd ~/SpaceNova
mkdir -p apps/spacenova_web/priv/cert
mkcert -cert-file apps/spacenova_web/priv/cert/localhost.pem \
       -key-file apps/spacenova_web/priv/cert/localhost-key.pem \
       localhost 127.0.0.1 192.168.0.48
openssl x509 -in apps/spacenova_web/priv/cert/localhost.pem \
  -noout -ext subjectAltName
```

The Galaxy S21 must independently trust the mkcert CA's **public certificate**.
Install only the public CA cert on Android, never the CA private key. A
certificate served by HTTPS is not automatically trusted merely because
`curl` on the laptop succeeds. Do not bypass browser TLS warnings.

If the private LAN address changes, issue a new certificate with the new IP
and restart Phoenix.

## Normal start (no variables)

```bash
cd ~/SpaceNova
mix phx.server
```

Development automatically discovers a private IPv4 interface, preferring Wi-Fi
over wired, VPN and container interfaces. For unusual networking situations,
you can override **only the host selection**:

```bash
SPACENOVA_DEV_LAN_HOST=192.168.0.48 mix phx.server
```

The optional host override does **not** enable/disable HTTPS. When no suitable
private interface is found, or when certificate/key files are absent, the
headset listener is **withheld** and the reason is printed to stderr at boot.
It is never downgraded to plain HTTP, so there is no insecure headset
connection to fall into; there is simply no port 4443 until a certificate
exists. Desktop play on port 4000 is unaffected and needs no certificate, no
environment variables and no command-line switches. The legacy single-port
`SPACENOVA_DEV_HTTPS=1` mode should remain unset when using the normal
dual-port desktop/headset setup.

Verify:

```bash
ss -ltnp | grep -E ':(4000|4443)\\b'
curl -I https://192.168.0.48:4443/helmet
```

Replace the sample IP with the address your laptop discovers. Atlas's PILOT
HMD channel advertises the secure origin for QR enrollment; with a valid
matching origin and no manually edited host override, QR pairing will prefer
HTTPS automatically. Head tracking additionally requires a trusted browser
context and a direct **ENABLE HEAD TRACKING** tap on the phone.

Existing phones paired under HTTP won't automatically share local storage
with the HTTPS origin. Re-pair only after the phone trusts HTTPS. Do not
revoke an otherwise working pairing before verifying the secure endpoint.

## Scope

This changes **development** only. It does not enable the development
certificate on EC2, modify production TLS termination, or redirect the native
client away from localhost port 4000.

## Installed desktop relay (2026-11-25)

Open Atlas → Settings → SBS / Headset. The installed client uses the discovered HTTPS headset origin and its existing trusted local certificate automatically; no SBS environment variables are required. If no certificate is found, choose **Certificate setup** and select the existing PEM certificate and matching private key once. Only paths are saved. Reissue a certificate if its LAN IP changes; the phone must trust the issuing CA. Direct Phoenix pairing remains available if local relay prerequisites are not met.
