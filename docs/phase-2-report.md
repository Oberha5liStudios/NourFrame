# NourFrame Phase 2

The Nutrition tab now uses a dated meal log, calorie ring, macro bars, quick-add favorites and a Log food action. Today reads from the same consumed diary. The [shared mockups](https://chatgpt.com/s/m_6b13ae93d4188191a0cdc5673b61f123) also show Planner and Progress, whose functionality belongs to later phases.

## Try it on Android

[Android emulator screenshot with synthetic entries](screenshots/phase-2-nutrition.png)

Install `apps/mobile/build/app/outputs/flutter-apk/NourFrame-Phase-2.apk` over the earlier debug preview. Under **Nutrition → Log food → Quick entry**, enter a food name and known nutrients per serving, choose a portion and confirm. Tap the diary row to inspect nutrients, repeat it or copy it to another date. Use the sliders icon beside the search button to edit daily targets.

**Log food → Create +** saves foods, recipes and meals. A recipe uses saved ingredient portions and a batch yield. Star a library item for one-tap access from Nutrition. The search field accepts a food name or barcode. The camera button opens the scanner. Online lookup and cross-device sync use the backend. See [Setup](../SETUP.md) for Android USB networking, Keycloak, deployment, migrations, backups and restore commands.

## Storage and calculations

- `packages/contracts/src/index.ts` defines food snapshots, recipe ingredients, servings, nutrition targets and diary writes. `packages/domain/src/nutrition.ts` converts mass, US volume or servings with explicit per-food measurements. Raw and cooked ingredients carry separate labels. Unknown nutrients propagate through totals.
- `packages/database/migrations/0001_nutrition.sql` adds the personal library, targets and optional food-source snapshots to the existing diary. Tenant-first keys support library pagination. Local-day queries use a half-open range on the indexed consumption timestamp. Multi-record writes and retry receipts commit together.
- `packages/database/src/nutrition.ts` serves REST and MCP. Personal writes use the verified subject. Library and target revisions detect conflicting updates. Recipe and diary entries retain ingredient or portion snapshots.
- `apps/mobile/lib/src/nutrition/` contains the screens, forms and portion calculations. Drift schema v2 preserves earlier offline logs. The phone saves local mutations and queue entries transactionally, retries in the foreground and lets the user select the local or remote version on a library or target conflict.
- Authenticated mobile accounts have separate database files derived from issuer and subject. The development preview retains the original preview filename. An older authenticated installation with unscoped local-only data requires ownership verification before importing that legacy file.

## Provider behavior

USDA generic and branded food results carry source IDs, standard portions, retrieval times and available nutrients. Set the server-side API key to enable USDA. [FoodData Central API guide](https://fdc.nal.usda.gov/api-guide/)

Open Food Facts supplies packaged-food barcodes and available label values. Results retain attribution. Positive responses are cached for 24 hours and misses for five minutes. Caches are bounded and process-local. Provider failure, disabled search and rate limits have separate UI states. [Open Food Facts API guide](https://openfoodfacts.github.io/openfoodfacts-server/api/)

## Backend entry points

All new REST routes are under `/v1/nutrition`. Reads require `health:read`, writes require `health:write`.

| Route | Purpose |
| --- | --- |
| GET /library, GET /library/:id | Search or page through the personal library and retrieve a saved item |
| POST /library | Create or revise a food, recipe or saved meal |
| GET /search, GET /barcode/:barcode | Look up USDA foods or packaged products |
| POST /diary, GET /day | Log a portion or read a local calendar day with targets and totals |
| GET /targets, PUT /targets | Read or set personal targets |

Fourteen new MCP tools bring the total to 20. Food tools include `search_foods`, `lookup_barcode`, `get_food_details`, `create_custom_food`, `update_custom_food` and `log_food`. Recipe and meal tools include `create_recipe`, `update_recipe`, `get_recipe`, `search_recipes`, `create_saved_meal` and `get_saved_meals`. Summary tools are `get_nutrition_summary` and `get_nutrition_targets`. Each MCP request authenticates independently.

## Verification

- TypeScript typecheck and nine domain/provider tests passed. The PostgreSQL REST integration test passed with signed test tokens, read/write scopes, two users, stale revisions, simultaneous retries, fingerprint mismatch, immutable food logs and a daylight-saving boundary.
- Both migrations ran in a fresh isolated PostgreSQL 16 instance. Flutter analysis and four Flutter tests passed, including Drift v1 upgrade, offline snapshots, conflict resolution and opening quick entry.
- Live USDA search returned 20 results using the public demonstration key. Live Open Food Facts lookup returned a product. Two concurrent MCP SDK clients each discovered 20 tools and created and retrieved their own test recipe.
- An Android emulator imported a synthetic food and targets, logged it from favorites, recorded a second entry while disconnected, and synced after reconnecting. The server reported exactly two entries and 520 kcal. Fiber remained unknown. The unsigned iOS device build compiled.
- The final APK installed over the earlier build in the emulator and reopened the existing diary. Android requested camera permission and opened a camera session when the scanner was selected. A physical barcode scan, interactive OAuth on a phone and signed iOS installation still need device validation. The preview uses local development authentication. The test data and demonstration key are excluded from the shipped preview.

```sh
pnpm install
pnpm typecheck
pnpm test
# Point this at an isolated test database. The test writes synthetic records.
DATABASE_URL="$NUTRITION_TEST_DATABASE_URL" pnpm db:migrate
node --test apps/api/test/nutrition.integration.mjs
cd apps/mobile
flutter pub get
dart run build_runner build
flutter analyze
flutter test
flutter build apk --debug --dart-define=AUTH_DEV_BYPASS=true
flutter build ios --no-codesign
```
