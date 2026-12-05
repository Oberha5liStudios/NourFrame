# NourFrame Phase 5 — Health and training

## Try it on Android

Install the debug APK over your previous NourFrame preview. Open **Health → Choose health data**, select **Steps** and any other categories you want, then tap **Apply permissions**. Approve the categories in Android’s Health Connect sheet. Your phone needs readings from a compatible app, watch or scale to populate the dashboard. If a source has just started sharing, tap the link icon in Health, then **Sync device now**. The APK uses development authentication. Device imports work offline. [Android preview APK](../apps/mobile/build/app/outputs/flutter-apk/NourFrame-Phase-5.apk) · [Android screenshot with synthetic data](screenshots/phase-5-health.png)

The date arrows move through the last 28 days. The chart menu changes the seven-day metric. **Training → History** shows exercise sessions, recorded sets and personal records. **Today** shows steps and workouts. **Progress** incorporates measured weight, body fat and imported workout counts. In strength history, a workout date with a recorded weigh-in also shows body weight for that day.

For Hevy, open **Health → Connect Hevy** after configuring the backend. Use a personal Pro key or a registered OAuth app. **Sync workouts** starts an import. **Check connection** refreshes the status and cached catalog. Personal records come from the imported history. [Setup instructions](../SETUP.md#hevy-and-device-health-sync) · [Official Hevy API](https://developers.hevy.com/docs)

## Data and privacy decisions

- **Device activity.** NourFrame requests read access for the selected categories. Android and iOS supply daily activity totals using their aggregate APIs. Heart rates are daily averages. Distance follows the platform’s definition, which can include running or other activity. Steps represent the total returned by the platform for each day. Reads run on demand and on return to the foreground. Both bridges request foreground, read-only access. [Health Connect reads](https://developer.android.com/health-and-fitness/health-connect/read-data) · [HealthKit statistics](https://developer.apple.com/documentation/healthkit/hkstatistics)
- **Sleep and recovery.** Overlapping asleep intervals count once and split at local midnight. An Android sleep session with no stages contributes its recorded interval. The dashboard shows sleep duration and resting heart rate. A blank value indicates missing coverage. Apple Health can return an empty result when access is denied, so NourFrame displays “No readable data.” [HealthKit authorization](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)
- **Duplicate records.** Re-importing a successful device category replaces its local snapshot. A Hevy workout takes precedence when a device session overlaps at least 70% of the shorter session. Manual weigh-ins take precedence over nearly identical scale records within two minutes. Date-only Hevy weights are matched against same-day measurements. These matching rules can merge distinct overlapping sessions or leave differently timed duplicates. Source details remain visible in Health and in the export.
- **Hevy.** The API encrypts each account’s credential with AES-256-GCM. It fetches complete initial workout history, then consumes update and deletion events with a one-minute overlap. It refreshes the paginated routine, template and measurement collections each sync. A single transaction publishes each completed import. A connection identifier and database lease prevent stale imports from restoring a disconnected account. Recorded volume sums available external kilograms multiplied by repetitions. Working-set records exclude warm-ups. [Hevy authentication](https://developers.hevy.com/authentication) · [Hevy API schema](https://developers.hevy.com/openapi.json)
- **Storage and sharing.** Health records stay in the account’s local database by default. Selecting **Sync daily summaries to my server** uploads daily values and sources for the selected categories. Changing the selection clears that consent. One device supplies the account’s current summary. Assistants cannot read that copy. A separate switch allows assistants to read Hevy workouts and strength history. **Export data** opens the system share sheet with a JSON file. The device cleanup and Hevy disconnect controls remove their corresponding local imports and queue server deletion while offline. Apple Health users finish permission revocation in the Health app. Previously exported files and server backups follow their own retention policies.

## Implementation map

| Area | Phase 5 changes |
| --- | --- |
| Mobile | [Flutter Health screens, sync and aggregation](../apps/mobile/lib/src/health/), [Drift tables](../apps/mobile/lib/src/database/health_store.dart), [Today and navigation](../apps/mobile/lib/src/app.dart), [Progress integration](../apps/mobile/lib/src/progress/screen.dart), mobile service and shared weight provider. The account database migrates to version 5. |
| Native bridges | [Android Health Connect](../apps/mobile/android/app/src/main/kotlin/com/healthos/healthos/HealthBridge.kt), Android activity, manifest and Gradle dependency. [Apple HealthKit](../apps/mobile/ios/Runner/HealthBridge.swift), Apple usage description, entitlement, app delegate and Xcode target. |
| Backend | [Validation and tool contracts](../packages/contracts/src/activity.ts), [workout calculations](../packages/domain/src/training.ts), [Hevy sync](../packages/database/src/hevy.ts), [activity and consent service](../packages/database/src/activity.ts), [REST routes](../apps/api/src/activity.ts), API scheduler and MCP registration. |
| Database | [Migration 0006](../packages/database/migrations/0006_health_integrations.sql) adds account-owned connection, expiring OAuth state, imported records and device summary tables. Client consent and connection IDs make stale writes and deletions safe across devices. |
| Verification and setup | [Mobile tests](../apps/mobile/test/health_test.dart), [service integration tests](../apps/api/test/activity.integration.mjs), environment template, [setup guide](../SETUP.md), [roadmap](../ROADMAP.md). |

## REST and MCP

The eight read operations take a date, time zone and window length. Each is available at `POST /v1/activity/<name>` and as an MCP tool with the same name. Both use the same validated service.

| Tools | Returned information |
| --- | --- |
| `get_workout_history`, `get_workout_summary`, `get_strength_progression` | Hevy sessions, workout volume and exercise records within the selected window. |
| `get_activity_history`, `get_walk_history`, `get_step_history` | Available source-tagged activity. Walking history identifies Hevy sessions made up of walking exercises. Raw device sessions stay on the phone. |
| `get_sleep_summary`, `get_recovery_summary` | Manual check-ins. The mobile client can also retrieve its opted-in sleep and heart-rate summaries. |

Authenticated mobile routes under `/v1/activity` include `GET hevy`, `GET hevy/catalog`, `POST hevy/connect`, `POST hevy/authorize`, `POST hevy/sync`, `PUT hevy/sharing`, and `DELETE hevy`. Hevy returns to `GET hevy/callback` with a one-time, expiring state. Device summary controls use `POST backup/enable`, `PUT backup`, `GET backup`, and `DELETE backup/:consent`. Each private operation derives account ownership from the authenticated request.

## Verification

| Check | Observed result |
| --- | --- |
| Android API 37 emulator | Installed over the Phase 4 preview. Selected five read permissions and imported seven days from a synthetic Health Connect writer. Today and Health both displayed 4,200 steps. Health displayed 195 active kcal, seven hours of sleep, 59 bpm resting heart rate and a 30-minute walk. Verified the APK signature and in-place install. |
| Revocation, export and deletion | PostgreSQL held zero device summaries before opt-in and 30 daily values after opt-in. Revoking steps removed seven step values from the server and cleared Today while sleep remained available. Export opened the Android share sheet with `NourFrame-health.json`. **Revoke access** cleared the server copy and Android reported all nine read grants off after the app restarted. |
| iOS simulator | Selected steps alone and observed Apple’s read-permission sheet. An empty store showed no readable steps. Entered 3,210 synthetic steps in Apple Health and verified that Health’s chart and step card imported 3,210. Built the iOS simulator app and an unsigned iOS device release. |
| Hevy and database | Tested API-key and OAuth flows against synthetic HTTP responses using migrated PostgreSQL. Verified encryption at rest, page traversal, event replay, deletes, rate-limit backoff, token rotation, scheduled sync and disconnect during an active import. All four API integration suites passed, including prior nutrition, planning and progress checks. |
| MCP | An SDK client listed the tools and called workout and step summaries. The test mobile client could read seven days of backed-up steps. The MCP client for the same account returned zero backed-up step days. |
| Regression | TypeScript builds and type checks passed. Twelve domain tests, the worker test and ten Flutter tests passed. Flutter analysis reported no issues. The mobile suite covers overlapping intervals, mixed-source workouts and weights, partial reads, revocation and offline cleanup. |

Production OAuth sign-in with a real Hevy account, physical phones and wearables, Android’s older standalone Health Connect provider, and production store distribution remain unverified. The isolated fixtures contained synthetic records only. GPS walk recording, maps, supplements and hydration are scheduled for Phase 6.

Run the checks below after installing dependencies. Export `NUTRITION_TEST_DATABASE_URL` with the URL of a dedicated test database first. Use the IDs from `flutter devices` when choosing a phone or simulator. The setup guide also covers starting Docker Compose, Keycloak realm import, the API, MCP Inspector, DigitalOcean deployment, and encrypted backup and restore. [Setup and operations](../SETUP.md)

```sh
pnpm install
pnpm typecheck
pnpm test
DATABASE_URL="$NUTRITION_TEST_DATABASE_URL" pnpm db:migrate
node --test apps/api/test/*.integration.mjs

cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d <android-device-id> --dart-define=AUTH_DEV_BYPASS=true
flutter run -d <ios-simulator-id> --dart-define=AUTH_DEV_BYPASS=true
```
