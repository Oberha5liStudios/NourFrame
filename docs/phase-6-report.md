# NourFrame Phase 6

## Try it on Android

Install the Phase 6 APK over the previous NourFrame preview. The app keeps its white theme when you change your phone’s appearance. This is a debug-signed preview with a local development session. [Android APK](../apps/mobile/build/app/outputs/flutter-apk/NourFrame-Phase-6.apk)

| Open in Health | What to try |
| --- | --- |
| **Walks** | Tap **Start walk**, allow precise location while using the app, then start walking. Pause, resume and finish. Tap the saved walk to see its route, active and total time, distance, pace, elevation gain and estimated active energy when available. |
| **Daily routine** | Set a water target, tap **+250 mL** or **+500 mL**, or enter a custom amount. Expand water entries to remove a log. Add a supplement with your chosen dose, unit and daily times. Optional local reminders open the routine. Mark a dose taken or skipped. Use the date arrows to revisit the checklist and seven-day adherence. |
| **Activity trends** | Switch between 7 and 28 days to see walk count, distance, active time, distance-weighted pace, the previous period’s count and distance, step-goal coverage and same-day steps and weight. Configure your step and walk goals here. |

Today also includes quick water logging and the day’s supplements. The route and routine below use synthetic emulator data. [Walk details](screenshots/phase-6-walk.png) · [Daily routine](screenshots/phase-6-routine.png)

## Tracking and privacy

- **Location.** A user-started session subscribes to native location updates. Android uses a location foreground service and offers an ongoing notification. iOS uses an active fitness location session with a background indicator. Pause and finish cancel the subscription. An interrupted recording reopens paused at its last checkpoint. Separate route segments preserve breaks between fixes and after a pause. [Android location foreground services](https://developer.android.com/develop/background-work/services/fgs/service-types#location) · [Apple background location](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background)
- **Maps.** The route draws locally and works offline. **Load street map** explains which provider will receive requests for the visible area. The default light street map uses OpenFreeMap’s Positron vector style with visible attribution. A Flutter tile layer supports this MapLibre-style source or an operator-configured HTTPS tile server without a native map SDK. [OpenFreeMap](https://openfreemap.org/) · [MapLibre style specification](https://maplibre.org/maplibre-style-spec/) · [OpenStreetMap tile policy](https://operations.osmfoundation.org/policies/tiles/)
- **Sync and sharing.** Routine entries and basic walk summaries queue for the signed-in account’s server. Coordinates stay on the recording phone by default. Each walk has separate switches for backing up its route and sharing a summary with assistants. Revoking consent redacts unsent writes and queues the change for the next successful sync. Deleting a walk clears its local fixes and syncs a deletion. A disconnected device or server receives changes when it next syncs.
- **Calculations.** Pace uses active time. GPS distance skips inaccurate, implausible or stale fixes and gaps longer than two minutes. Elevation gain uses sufficiently accurate altitude samples. The approximate active-energy calculation uses 0.5 kcal per kilogram per kilometre and a manually recorded weight. Missing inputs display a dash. Activity logs leave the food diary and nutrition targets unchanged.
- **History.** Overlapping GPS and imported workouts use a time-overlap heuristic in combined views. The dedicated walking screen retains each recording. Step averages and goal coverage use measured days. Supplement adherence counts due doses on the selected day and the preceding six days. An ended schedule retains its historic doses.

## Implementation and interfaces

| Area | Files and behavior |
| --- | --- |
| Mobile features | [Walk recorder](../apps/mobile/lib/src/wellness/walk.dart), [walk views](../apps/mobile/lib/src/wellness/walk_screen.dart), [map adapter](../apps/mobile/lib/src/wellness/route_map.dart), [routine](../apps/mobile/lib/src/wellness/routine.dart), [trends](../apps/mobile/lib/src/wellness/trends.dart) and [history calculations](../apps/mobile/lib/src/wellness/model.dart). The app shell, Today, Health, Progress, health session aggregation and local notification service integrate these features. |
| Device storage and sync | Drift schema version 6 adds wellness entries and exact GPS fixes. The account’s existing database stores recording checkpoints and its outbox. [Database migration](../apps/mobile/lib/src/database/app_database.dart) · [Local store](../apps/mobile/lib/src/database/wellness_store.dart) · [Sync and conflict handling](../apps/mobile/lib/src/wellness/sync.dart) |
| Native settings | Android manifest, resources and iOS Info.plist configure location and light appearance. Mobile dependencies and platform registrations include geolocation and route rendering. [Flutter theme](../apps/mobile/lib/src/app.dart) · [Android manifest](../apps/mobile/android/app/src/main/AndroidManifest.xml) · [iOS settings](../apps/mobile/ios/Runner/Info.plist) |
| PostgreSQL | Migration 0007 adds account-scoped revisioned wellness records, a change cursor and indexes for sync and date-range history. Apply it with `pnpm db:migrate`. [Migration](../packages/database/migrations/0007_wellness.sql) · [Schema](../packages/database/src/schema.ts) |
| REST | Mobile-only `GET /v1/activity/wellness?after=<cursor>` pages through changes, `GET /v1/activity/wellness/:id` returns the account’s record, and `POST /v1/activity/wellness` applies a revision-checked, idempotent write or deletion. [Routes](../apps/api/src/activity.ts) · [Validation](../packages/contracts/src/wellness.ts) |
| MCP | Existing `get_walk_history` and `get_activity_history` include explicitly shared GPS summaries. The service selects summary fields for these tools. Precise routes, water and doses are accessible through the mobile interface. [Shared activity service](../packages/database/src/activity.ts) · [MCP registration](../apps/mcp/src/server.ts) |

## Verification

- All 13 Flutter tests passed and Flutter analysis was clean. New coverage includes live OS appearance changes, offline water and dose corrections, pending edits during a server pull, interrupted walk recovery, wearable overlap, and removing coordinates from queued uploads. [Mobile regression tests](../apps/mobile/test/wellness_test.dart)
- TypeScript build and typecheck passed. All 13 domain/worker tests and five API integration tests passed against a newly migrated, isolated PostgreSQL database. The wellness suite checks account isolation, stale writes, retry receipts, cursor updates, deletions, sharing, and separation from consumed food. A live MCP SDK client verified that a walk appeared after sharing and disappeared after deletion. [API integration test](../apps/api/test/wellness.integration.mjs)
- Android emulator checks covered installing over a previous preview, GPS recording in the background, pause/resume, route history and live street rendering. The walk details screen’s app pixels matched with Android night mode on and off. The emulator registered a daily supplement notification, recorded skipped and taken states, and retained an offline water edit through an app restart. The Android APK passed signature verification.
- The iOS simulator recorded and saved a walk across pause and resume. The walk history screen kept its light appearance under both system modes. The unsigned iOS device build succeeded.

GPS and reminder timing still need testing on physical phones, particularly during long screen-locked walks and under battery saving. Android can deliver reminders inexactly. The overlap heuristic can group distinct simultaneous workouts. Public tiles require network access and a reachable provider. A route backup includes up to 3,000 points, while the recording phone retains the accepted fixes.

GPS, routines, local reminders and the default street provider need no external API key. Server sync uses the existing backend and authentication. Physical iOS distribution requires signing. Phase 7 covers production hardening and distribution. [Setup, build, test, Keycloak, MCP and deployment commands](../SETUP.md) · [Roadmap](../ROADMAP.md)
