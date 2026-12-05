# Phase 1 implementation report

Date: December 4, 2026 (America/Denver)

## Implemented

- pnpm/TypeScript monorepo and Flutter Android/iOS application.
- Fastify REST server with rate limiting, secure headers, exact CORS configuration, structured errors, OpenAPI document, and JWT verification boundary.
- Keycloak realm import with disabled registration, public PKCE mobile client, MCP development client, API audience, scopes, reset-password capability, and optional verification/MFA configuration path.
- PostgreSQL/Drizzle schema and migration for users, meal plans, planned meals, immutable food-log snapshots, weigh-ins, idempotency records, and audit logs.
- Shared application service used by REST and MCP.
- MCP Streamable HTTP server with protected-resource metadata, per-tool scopes, input schemas, annotations, token-subject ownership, and six functional Phase 1 tools.
- Flutter Material 3 five-tab shell, secure token storage, authorization-code + PKCE login, Drift offline cache/outbox, day plan sync, explicit meal consumption, quick weigh-in, and local inexact meal reminders.
- Docker development services and production topology for Caddy, API, MCP, worker, PostgreSQL, Redis, Keycloak, private MinIO, and encrypted scheduled backups.
- Deployment, migration, backup, and guarded restore scripts.

## Migration

- `packages/database/migrations/0000_phase1_foundation.sql`

The migration was actually applied to PostgreSQL 18.1 in the development Compose stack.

## REST endpoints

- `GET /health`
- `GET /openapi.json`
- `POST /v1/meal-plans`
- `GET /v1/meal-plans/day`
- `POST /v1/planned-meals/:id/consume`
- `GET /v1/food-diary`
- `POST /v1/weigh-ins`
- `GET /v1/weigh-ins`

## MCP tools

- `create_weekly_meal_plan`
- `get_daily_meal_plan`
- `log_consumed_meal`
- `get_food_diary`
- `log_weigh_in`
- `get_weight_history`

## Verification actually executed

- `pnpm typecheck`: passed.
- `pnpm test`: passed, 2 files / 5 domain tests.
- `flutter analyze`: passed with no issues.
- `flutter test`: passed, 1 widget test.
- `docker-compose ... config --quiet`: development and production files passed.
- Keycloak 26.5.2 realm import/health: passed; OIDC discovery returned the expected issuer, authorization/token endpoints, and S256 PKCE support.
- Pinned source-built MinIO object-storage image: built successfully and its live health endpoint passed.
- Production backup image: built successfully; its non-root user could write the backup volume and the bundled `age` and `rclone` executables ran.
- `pnpm db:migrate`: passed against PostgreSQL 18.1 container.
- REST smoke flow: health, create published plan, fetch local day, consume meal, and fetch diary all passed.
- MCP TypeScript SDK client: initialized Streamable HTTP, listed six tools, and called `get_daily_meal_plan` successfully.
- `flutter build ios --no-codesign`: passed; produced `Runner.app`.
- `flutter build apk --debug`: passed; produced `app-debug.apk`.

The synthetic smoke record demonstrated that the plan was initially `planned`, consumption changed only its status/revision, and the food diary received a separate immutable nutrient/name/portion snapshot. An unknown carbohydrate value remained `null` throughout.

## Known limitations and blockers

- Keycloak discovery and realm import are verified, but no interactive mobile login or standards-client OAuth consent test has yet been completed.
- No public HTTPS endpoint, DNS, or product account is available for a real ChatGPT custom MCP test.
- Local notifications compile and schedule but still need permission, timezone-change, reboot, replacement, and action testing on physical devices/simulators.
- The remote notification worker is intentionally a development transport until APNs/FCM credentials exist.
- iOS device code signing and store builds require Apple developer credentials. An iOS 27.2 Simulator runtime is not locally installed.
- Backup configuration validates, but an encrypted backup/restore drill has not yet been executed because an age key pair and isolated restore target were not supplied.
- Phase 2–7 features remain explicitly unimplemented in `ROADMAP.md`; placeholder tabs do not claim otherwise.

## External credentials still required

- Public domains/DNS and a DigitalOcean droplet.
- SMTP credentials.
- Apple Developer signing/APNs credentials and Google Play/FCM service account.
- `age` backup recipient plus private off-server identity and optional rclone remote.
- USDA FoodData Central key and verified Hevy access when those later phases begin.

