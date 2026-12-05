# NourFrame roadmap

Status legend: `[x]` implemented and verified, `[~]` implemented but external validation blocked, `[ ]` not implemented.

## Phase 1 — foundation and feasibility

- [x] Monorepo conventions, architecture, setup, environment template
- [x] Strict TypeScript domain/contracts/database foundations
- [x] Planned-meal and immutable consumed-meal separation
- [x] REST API foundation, validation, auth boundary, OpenAPI
- [x] MCP Streamable HTTP server and first shared tools
- [x] PostgreSQL migration for identity, weight, plan, log, idempotency, and audit tables
- [x] Docker development infrastructure for PostgreSQL, Redis, Keycloak, Mailpit, MinIO
- [x] Production Compose/Caddy baseline with private networks and health checks
- [x] BullMQ worker foundation
- [x] Flutter iOS/Android application, offline local model, dashboard, meal consumption, weight logging
- [~] Local meal notification scheduling (permission/device behavior requires simulator/device validation)
- [~] Keycloak realm, PKCE clients, scopes, and discovery (interactive login/MCP OAuth consent still needs validation)
- [ ] Real HTTPS ChatGPT custom MCP connection (needs domains, certificates, and account access)
- [~] Critical acceptance flow verified through PostgreSQL, REST, and MCP SDK in development auth mode; mobile device and real OAuth round trip remain

## Phase 2 — nutrition foundation

- [x] USDA search and Open Food Facts barcode lookup with attribution, caching, duplicate detection and provider status
- [x] Searchable personal library, custom foods, recipes, saved meals, favorites and recent foods
- [x] Dated food diary, daily targets, partial servings, measured unit conversions, macros and micronutrients
- [x] Offline logging and retry, immutable snapshots, phone/server revision conflicts and account-scoped nutrition tools
- [~] Live camera barcode scanning is implemented. A physical-device scan remains to be verified.

See the [Phase 2 verification report](docs/phase-2-report.md) for tested flows and remaining device checks.

## Phase 3 — planner, groceries, notifications

- [x] Weekly plans, drafts, revisions, substitutions, future replacement, consumption corrections and grocery/pantry workflows
- [x] Offline Android planning, real MCP bulk creation and phone/server synchronization
- [~] Local scheduling, notification actions, reboot receivers and background reconciliation. Physical-device validation remains.
- [~] Self-hosted APNs/FCM delivery worker and registration. Live provider delivery requires credentials.

See the [Phase 3 report](docs/phase-3-report.md) for the Android test flow and verification.

## Phase 4 — progress and coaching

- [x] Mockup-based Progress dashboard with offline weight logging, range selection, rolling averages and body composition history
- [x] DEXA report attachments, chronological photo comparison and authenticated private MinIO storage
- [x] Adaptive expenditure, historical targets, weekly check-ins, coaching history and user-approved calorie proposals through the shared REST/MCP service

See the [Phase 4 report](docs/phase-4-report.md) for the Android walkthrough, calculation rules and verification scope.

## Phase 5 — external health integrations

- [x] Health dashboard, selective reads, local activity and recovery history, source attribution, workout and measurement deduplication
- [x] Private opt-in daily summary sync with export, revocation, deletion and per-account assistant access controls
- [x] Read-only Hevy importer with encrypted credentials, OAuth refresh, scheduled and incremental sync, workout history and strength progression, verified with synthetic provider responses
- [~] Health Connect and HealthKit have emulator and simulator coverage. Physical-device and wearable data, and live Hevy authorization, remain to be checked.

See the [Phase 5 Android walkthrough and verification report](docs/phase-5-report.md).

## Phase 6 — extended health functionality

- [x] User-started GPS walks, pause/resume, background tracking, route history, optional street maps and per-walk sharing controls
- [x] Custom supplement doses, local daily reminders, historical adherence, water logging and hydration targets
- [x] Seven- and 28-day walking and step analytics, workout overlap handling and a fixed light appearance
- [~] Emulator and simulator checks passed. Long outdoor recordings and reminder delivery under physical-device battery restrictions remain to be verified.

See the [Phase 6 Android preview and verification report](docs/phase-6-report.md).

## Phase 7 — production hardening

- [x] Account-scoped device and server exports, assistant consent, closed-account write protection, and retried file and identity erasure
- [x] Dependency audit, restricted database roles, indexed food-library search and automated regression checks
- [x] Encrypted PostgreSQL and attachment restoration verified with a byte comparison. Compose release rollout and rollback verified in isolation
- [x] Android signing automation, privacy and deletion pages, and store disclosure guide
- [ ] Operator release gates: production DNS/TLS and offsite recovery, physical-device checks, distribution credentials and store submission

See the [Phase 7 report and Android preview](docs/phase-7-report.md).

