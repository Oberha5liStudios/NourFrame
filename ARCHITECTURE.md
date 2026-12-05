# NourFrame architecture

## System shape

NourFrame starts as a modular monolith with four deployable processes: Flutter mobile, Fastify REST API, MCP resource server, and BullMQ worker. Domain/application packages are shared so REST and MCP cannot drift in validation or authorization behavior.

```text
Flutter + external MCP clients
          |
 Caddy / Keycloak (OIDC + PKCE)
     |             |
 Fastify API    MCP Streamable HTTP
     \             /
      application services
              |
    Drizzle/PostgreSQL + Redis/BullMQ
```

## Decisions

1. **Identity:** Keycloak is the OAuth authorization server. APIs validate issuer, signature, audience, expiry, and scopes. `AUTH_DEV_BYPASS` is an explicit local-only mock and defaults off.
2. **Tenant isolation:** the verified JWT `sub` maps to a local user. Repositories require a `UserContext` for every read/write. No public boundary accepts a user ID.
3. **Offline-first:** mobile writes stable UUID mutations to a local Drift outbox. Server idempotency records make retries safe. Revision columns detect conflicts.
4. **Planned vs actual:** `planned_meals` store intent; `food_logs` store immutable nutrition/name snapshots and may reference a plan. Consuming updates plan status and creates a log in one transaction.
5. **Nutrition precision:** energy uses integer kcal and nutrient grams use `numeric(12,3)`. Nullable fields preserve unknown values.
6. **MCP:** the MCP service uses Streamable HTTP, bearer authentication, OAuth protected-resource metadata, strict schemas, scope checks, and shared services.
7. **Notifications:** the server stores schedules and enqueues remote jobs; the device schedules local reminders from synchronized plans. Idempotency/deduplication keys prevent duplicate delivery.
8. **Files:** reports and photos will use private S3-compatible storage with short-lived access; no public buckets.

## Initial module boundaries

- `packages/contracts`: Zod request/response contracts.
- `packages/domain`: nutrition and trend calculations, entities, application services.
- `packages/database`: Drizzle schema, migrations, PostgreSQL repositories.
- `packages/configuration`: validated environment configuration and authentication.
- `apps/api`: REST/OpenAPI boundary.
- `apps/mcp`: authenticated MCP boundary.
- `apps/worker`: notifications and integration jobs.
- `apps/mobile`: local-first Flutter experience.

## External health integrations

NourFrame reads Health Connect and HealthKit through platform channels. Each signed-in account has its own device database. The default is local storage. A device can replace a single account-owned server summary after explicit consent. External assistants have no access to that summary. Hevy uses separate encrypted backend credentials and independent workout-sharing consent. The API process schedules read-only imports. PostgreSQL coordinates their leases, cursors and cancellation. [Phase 5 implementation and data rules](docs/phase-5-report.md)

## Security model

Production requires HTTPS, exact CORS origins, Keycloak issuer/audience validation, least-privilege scopes, rate limiting, audit records, encrypted integration credentials, private files, and revocation. This architecture is security-conscious but makes no claim of regulatory compliance.


## GPS and daily routines

A user-started mobile location session writes accepted fixes and resumable checkpoints to account-scoped Drift storage. The wellness outbox sends basic summaries, water entries, schedules and dose logs to the authenticated activity service. Precise route backup and assistant summary sharing are separate per-walk choices. The assistant query projects only shareable fields. The REST change feed carries revisioned records and deletion markers. Local notifications follow the supplement times in the device’s time zone. [Phase 6 implementation](docs/phase-6-report.md)

## Account lifecycle and recovery

The authenticated subject owns the account. REST and MCP evaluate account closure and assistant consent before admitting a request. Erasure serializes with account creation, removes dependent rows and records a durable cleanup job. After private object and Keycloak cleanup only a hashed closure marker and operational metadata remain. Client cleanup closes its account database and erases local files. Exports stream account-scoped records and attachment contents with a completion marker. Production uses separate application and identity database roles, tagged application releases, and an encrypted database-plus-object backup. [Phase 7 verification](docs/phase-7-report.md)
