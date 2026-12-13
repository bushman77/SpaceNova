# Compiled world assets

SpaceNova consumes compiled AI3D environments; source models and geographic generation belong in AI3D. Install local development archives under `assets/systems/<system>/<body>/zones/<zone>/revisions/<revision>/<zone>.eqg`. Binary archives are not tracked by default. The first candidate is `assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg`.

Verify the installed archive:

    node scripts/inspect-eqg.mjs assets/systems/sol/earth/zones/continental_gateway/revisions/0001/continental_gateway.eqg continental_gateway

The static profile is PFS version 0x20000, EQGT v2 and EQGZ v1, with diffuse PNGs, bounded zlib blocks and the exact AI3D compiler shader subset. Coordinates are metres, east/north/up on disk and east/up/south in Three.js. The inspector validates structural references and texture headers; it does not certify image decoding, collision, gameplay interactions, rendering or publication. SHA-256 is computed from the installed archive, not from a hardcoded digest. The renderer, asset distribution and manifest registry, authoritative collision, interactive objects, zone admission and removal of legacy generation are subsequent work. No fallback should exist after production cutover.
