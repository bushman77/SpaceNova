# SpaceNova — persistence and server integration

The `:spacenova` OTP application owns PostgreSQL persistence and game-domain integration. Its responsibilities include accounts and authentication records, fleet, inventory, cargo, loadouts, equipment, economy, preferences, titles, guilds, pilot-location checkpoints and quest state.

`SpaceNova.Application` verifies configured compiled-world assets before starting the world, then supervises the repository, quest catalog, DNS discovery, Phoenix PubSub and Core world runtime. Core remains independent of database and web frameworks. Ecto migrations and seeds live under `priv/repo/`; quest definitions live under `priv/quests/`.

Use the [umbrella development and test commands](../../README.md). The development database is `spacenova_dev`, the test database is `spacenova_test`; production is configured privately through `DATABASE_URL`. Preserve existing production data and migration history. See [architecture](../../docs/architecture.md) and [quest persistence](../../docs/story/QUEST_PERSISTENCE.md).
