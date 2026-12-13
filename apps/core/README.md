# Core

`Core` owns pure SpaceNova game mechanics and the supervised authoritative OTP world runtime. It is independent of Phoenix, Ecto and PostgreSQL. Catalogues, ship statistics, combat, movement, NPC decisions, navigation, world sessions, maps and compiled-zone collision are defined here.

The persistence application starts `Core.World.Supervisor` with server-side integration callbacks. Clients may predict local presentation and submit movement intentions or bounded compiled paths; Core owns the accepted simulation state. Isolated tests use deterministic manual ticks and injected event sinks.

Run tests from the [umbrella root](../../README.md) with `mix test apps/core/test`. See [architecture](../../docs/architecture.md) and [compiled-world contract](../../assets/README.md).
