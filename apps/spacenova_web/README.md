# SpaceNovaWeb — Phoenix transport and presentation

The `:spacenova_web` application provides the Phoenix/Bandit endpoint, public website, pilot account pages, equipment management, authenticated native JSON API and real-time multiplayer channels. It translates authorized client intentions to server-side domains and delivers world updates; it does not own the game simulation.

Shared JavaScript/Three.js renderer sources are in `assets/js/game/`. The desktop build bundles these locally through the Tauri staging scripts. The former hosted `/play` route redirects to the desktop download page; the paired SBS browser viewer remains available at `/helmet`. The native desktop communicates through `/api/native` and authenticated game channels. The legacy verified compiled-zone HTTP route is retained for older clients and health checks.

From the umbrella root, follow [development setup](../../README.md), including the required local TLS certificate, then use:

```bash
mix phx.server
npm test --prefix apps/spacenova_web/assets
mix assets.build
```

Rebuild the native frontend separately after shared renderer changes: `npm run --prefix clients/tauri predev`. A successful web build alone does not update the packaged client.

[Desktop architecture](../../clients/tauri/README.md) · [Server architecture](../../docs/architecture.md) · [Networking](../../docs/spacenova-port-4000.md)
