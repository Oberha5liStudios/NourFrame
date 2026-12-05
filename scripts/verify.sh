#!/bin/sh
set -eu
: "${NUTRITION_TEST_DATABASE_URL:?Use a dedicated disposable test database}"
pnpm install --frozen-lockfile
pnpm audit
pnpm typecheck
pnpm test
DATABASE_URL="$NUTRITION_TEST_DATABASE_URL" pnpm db:migrate
node --test apps/api/test/*.integration.mjs
(cd apps/mobile && flutter pub get --enforce-lockfile && flutter analyze && flutter test)
