# NourFrame Phase 3

The Planner tab follows the third screen in the design reference. It shows a Monday–Sunday date picker, adherence for the selected day and plan, planned calories and macros, a meal timeline, and a grocery checklist. The bars compare planned grams with the user's targets. With no target, they show each macro's share of calculated macro energy when all three quantities are known. [Design reference](https://chatgpt.com/s/m_6b13ae93d4188191a0cdc5673b61f123) · [Android screenshot](screenshots/phase-3-planner.png)

## Try it on Android

Install `apps/mobile/build/app/outputs/flutter-apk/NourFrame-Phase-3.apk` over the previous NourFrame debug preview. Open **Planner → Try a sample day** in an empty week, or use **Plan a meal** to enter your own. The optional sample creates four scheduled meals and a grocery list. Tap a meal and choose **Mark as eaten** to create one diary entry. **Log a different portion** accepts partial servings and **Undo food log** corrects a mistaken confirmation.

Choose **View Full List** to check purchases, add manual items or recurring staples, manage the pantry, generate another list, or share one. In the sample, dinner's grocery quantities cover three household portions. Logging dinner records one personal portion by default.

The bell opens meal reminders, quiet hours, lock-screen privacy and daily or weekly personal reminders. Enable notifications when prompted. Android alarm timing opens the system's special-access setting when available. Android can batch alarms when precise alarm access is unavailable.

## Planning and grocery data

- The weekly menu creates and publishes drafts, switches between plans, copies a previous week, and displays planned weekly averages and synced revision history. A published future schedule can be replaced by a draft for the same week. Cutover protects earlier meals and confirmed consumption. Individual unconsumed meals can be moved within their week, skipped, replaced, or removed.
- Each meal stores its time zone, personal portion, known nutrients, ingredients, household count, restaurant flag and optional training/rest timing. Saved foods, recipes and meals can supply portions and ingredients. Missing nutrient values propagate through totals.
- Grocery generation merges compatible units separately by ingredient and preparation state, excludes restaurant meals and excluded ingredients, and preserves exact amounts alongside optional rounded purchase quantities. Pantry deductions use confirmed matching units. Expired stock is ignored, and estimated stock needs explicit confirmation.
- Drift schema v3 keeps the planner, lists, pantry and mutation queue on the phone. Android can create, consume, edit and shop offline. The app retries on resume and while open. Conflicting requests are retained for review alongside the server version. Revision history and bulk future-plan replacement use the server.
- PostgreSQL stores plan revisions, soft removals, grocery lists, pantry inventory and delivery events. Correcting a meal log retains its original nutrient snapshot and timestamps the reversal. Repeated writes use tenant-scoped receipts. Published schedules, actual intake and grocery quantities remain independent.

## REST and MCP

Use the existing meal plan creation, daily plan and consumption endpoints. Additional REST operations use `POST /v1/planner/<tool_name>`. Device registration uses `PUT /v1/planner/device` and removal uses `DELETE /v1/planner/device/:installation`. The service obtains ownership from the authenticated subject.

The MCP server advertises 43 tools. The new planner and grocery tools use the same input validation, transactions and revision checks as REST. Plan writes require `plans:write`, plan reads require `plans:read`, and logging or undoing consumption requires `health:write`.

| Area | Additional tools |
| --- | --- |
| Plan reads | `get_weekly_meal_plan`, `get_planned_nutrition_summary`, `get_meal_plan_adherence`, `get_plan_revisions` |
| Plan writes | `publish_meal_plan`, `replace_future_meal_plan`, `copy_weekly_meal_plan`, `add_planned_meal`, `update_planned_meal`, `replace_planned_meal`, `reschedule_planned_meal`, `skip_planned_meal`, `remove_planned_meal`, `undo_planned_consumption` |
| Shopping and pantry | `generate_grocery_list`, `get_grocery_list`, `create_grocery_list`, `add_grocery_item`, `update_grocery_item`, `remove_grocery_item`, `mark_grocery_item_purchased`, `get_pantry_inventory`, `update_pantry_inventory` |

For a plan that follows the phone's calendar, set `weekStartsOn` to the Monday local date and use UTC or offset-qualified instants for its meals. To generate groceries from an uploaded plan, provide `details.ingredients` with ingredient name, amount, unit and optional department, state and exclusion flag. Set `details.household` to the number of personal portions to cook.

## Reminder delivery

The phone schedules from its local database. Stable notification IDs, revisioned actions, a 60-slot budget, Android reboot receivers, snoozing and reconciliation handle changes to upcoming meals. Notifications open the meal, and action buttons can log, skip or snooze it. Opening the meal also exposes rescheduling and consumption correction. Privacy defaults hide the meal name and nutrition on the lock screen.

The self-hosted worker reads a PostgreSQL outbox and queues a separate BullMQ job for each registered device. Jobs recheck their owner and registration, retry transient errors and disable expired registrations. Remote updates carry the affected week. The phone refreshes the schedule and handles meal alerts locally to avoid duplicate alerts. Foreground and resume sync also reconcile the cache. Background execution depends on the OS.

For Android push-enabled builds, pass the public Firebase app values as Dart defines `FCM_API_KEY`, `FCM_APP_ID`, `FCM_PROJECT_ID` and `FCM_SENDER_ID`. Set `FCM_SERVICE_ACCOUNT_JSON` only on the worker. The Android preview works offline without these. Firebase is used for message delivery. [FCM sending and device identifiers](https://firebase.google.com/docs/reference/fcm/rest/v1/projects.messages)

For signed iOS builds, enable Push Notifications for the app identifier and signing profile. The worker reads `APNS_TEAM_ID`, `APNS_KEY_ID`, `APNS_PRIVATE_KEY` and `APNS_TOPIC`. Set `APNS_SANDBOX=true` for a development entitlement. With no provider credentials the worker reports disabled delivery. [Apple provider authentication](https://developer.apple.com/documentation/usernotifications/establishing-a-token-based-connection-to-apns)

## Verification

- TypeScript build and typecheck passed across the workspace. Nine domain/provider tests and one simulated FCM transport test passed. The transport test exercised authentication, targeting, an expired registration and a transient failure.
- All four migrations ran against a fresh, isolated PostgreSQL database. Nutrition and planner integration tests passed, including tenant isolation, concurrent replay, draft visibility, publication, partial pantry certainty, stale writes, substitutions, daylight-saving copying, future replacement, undo and log preservation.
- A live MCP SDK client listed 43 tools, created a published seven-day plan and generated 700 g of groceries from seven 50 g portions cooked for two. That plan and list appeared on the Android emulator.
- Flutter analysis and five Flutter tests passed. On the Android emulator the preview created the sample day offline, logged breakfast and reconnected. PostgreSQL held four meals, one consumed meal and exactly one diary entry. Android registered alarms for the remaining meals. With precise alarm access enabled, Android displayed a private meal reminder. Tapping **Mark as eaten** on that notification opened the matching plan and produced exactly one server diary entry. **Undo food log** returned it to planned and recorded the reversal. An unsigned iOS device build compiled.
- The PostgreSQL/Redis worker started locally with both external transports disabled and drained the test outbox. End-to-end delivery through live FCM or APNs requires project credentials and a registered physical device. Physical-device reboot, OEM battery restrictions and signed iOS delivery remain unverified.

## Sample imagery

The built-in ImageGen tool produced the four-tile meal photograph atlas used by the optional test day. The prompt requested an edge-to-edge 2 × 2 grid of top-down, natural-light photographs on warm linen, with berry oats, a lemon chicken quinoa bowl, roasted salmon with broccoli and rice, and peach yogurt with almonds. [Bundled sample meal atlas](../apps/mobile/assets/planner/sample-meals.jpg)
