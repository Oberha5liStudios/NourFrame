# NourFrame development guide

## Scope and product rules

- The current app name is **NourFrame**. Use this spelling in user-facing text and project documentation.
- Use the [four-screen design reference](https://chatgpt.com/s/m_6b13ae93d4188191a0cdc5673b61f123) for Today, Nutrition, Planner and Progress. Use actual stored measurements and user-selected targets in its rings, bars and meal lists.
- Keep NourFrame in its light theme regardless of the device appearance setting.
- NourFrame is an offline-capable Flutter client backed by a TypeScript modular monolith.
- Never treat a planned meal as consumed. Consumption always creates an immutable nutrition snapshot after an explicit user action.
- Missing nutrient values are `null`/unknown, never zero.
- Health, location, credentials, and tokens are sensitive. Never log them or place real user data in fixtures.
- Every server query and mutation is scoped from the verified token subject; APIs never accept an arbitrary user ID.
- MCP and REST must call the same application services, validation, authorization, and persistence layer.
- AI-originated target changes remain pending until the user approves them.
- External integrations are optional and must expose a disabled or explicitly labeled development implementation when credentials are absent.

## Engineering conventions

- Node 24 LTS, pnpm workspaces, TypeScript strict mode, ESM.
- Flutter stable, Riverpod, GoRouter, Drift, Material 3.
- Validate boundary data with Zod. Use UTC instants plus IANA time-zone identifiers for schedules.
- Use UUIDs generated at the client or service boundary, transactions for multi-record writes, revision checks for concurrent edits, and idempotency keys for mutations.
- Add tests for tenant isolation and planned/consumed separation whenever changing persistence or authorization.
- Keep `ROADMAP.md` honest: only mark work complete after it is implemented and verified.

## Commands

- `pnpm install`, `pnpm test`, `pnpm typecheck`, `pnpm build`
- `docker compose -f docker-compose.dev.yml up -d`
- `pnpm db:migrate`
- `cd apps/mobile && flutter test`

