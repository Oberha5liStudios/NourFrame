# Development environment audit — 2026-12-04

The repository began empty. The following tools were discovered or installed during Phase 1:

| Tool | Result |
| --- | --- |
| Flutter | Installed stable 3.50.1 (Dart 3.14.0) |
| Node | Existing 24.14.0; Node 24 is LTS |
| pnpm | Existing 10.6.3 |
| Xcode | Existing 27.2; iOS 27.2 Simulator runtime missing |
| CocoaPods | Installed 1.17.0 |
| Java | Installed OpenJDK 21.0.13.1; keg-only PATH required |
| Android SDK | SDK 36 present; command-line tools and accepted licenses missing |
| Docker | Existing 29.9.2 |
| Docker Compose | Installed 5.8.1; available as `docker-compose` until plugin directory is configured |
| PostgreSQL client | Existing 16.15 |

Dependency versions are pinned in the lockfiles. The backend uses Node 24 LTS, Fastify 5.12.8, Drizzle 0.45.4, MCP TypeScript SDK 1.32.2, and Zod 4.6.7. Flutter packages were resolved by Flutter 3.50.1 to their latest mutually compatible versions on the installation date.

External credentials/accounts eventually required: production DNS/droplet, SMTP, APNs, FCM transport, Apple Developer, Google Play, USDA FoodData Central, optional Hevy access, private backup destination, and an age encryption key pair.

