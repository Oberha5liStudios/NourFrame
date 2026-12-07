# Tamble setup and operations

## Production operator kit

The deployment, backup, identity administration and live troubleshooting helpers referenced below are distributed privately by the operator. Extract the operator kit at the checkout root before building the backup or storage-access images or running maintenance commands. Keep its files on the Droplet across source updates. Local development, automated tests and the Android build helper use the public checkout.

## Verified local environment (December 4, 2026)

- Flutter 3.50.1 / Dart 3.14.0 stable
- Node.js 24.14.0 LTS locally; container image pins Node 24.23.0 LTS
- pnpm 10.6.3
- Xcode 27.2 and CocoaPods 1.17.0
- OpenJDK 21.0.13.1
- Docker 29.9.2 and Docker Compose 5.8.1
- PostgreSQL client 16.15

The Android SDK and build tools are installed. Android debug APK and unsigned iOS device builds have passed. The iOS 27.2 Simulator runtime still requires installation. Flutter stable and Node LTS selection follow the [Flutter stable-channel guidance](https://docs.flutter.dev/install/upgrade) and [Node release policy](https://nodejs.org/en/about/previous-releases).

## Install dependencies

```sh
corepack enable
pnpm install
cd apps/mobile
flutter pub get
dart run build_runner build
cd ../..
```

On macOS when Homebrew's Java 21 is keg-only:

```sh
export PATH="/opt/homebrew/opt/openjdk@21/bin:$PATH"
```

## Configure local services

```sh
cp .env.example .env
```

Replace every `change-me` value. For development only, set `AUTH_DEV_BYPASS=true`; never enable it in production. Start infrastructure:

```sh
docker-compose -f docker-compose.dev.yml up -d
docker-compose -f docker-compose.dev.yml ps
```

The Homebrew plugin can also be exposed as `docker compose` by adding `/opt/homebrew/lib/docker/cli-plugins` to Docker's `cliPluginsExtraDirs` setting.

Development PostgreSQL and Redis bind to host ports `55432` and `56379` to avoid colliding with locally installed services. In production, change `DATABASE_URL` to `postgresql://healthos:<password>@postgres:5432/healthos` and `REDIS_URL` to `redis://redis:6379` because services communicate on the private Compose network.

Run the migration and processes:

```sh
set -a
. ./.env
set +a
pnpm db:migrate
pnpm dev:api
```

In separate terminals:

```sh
set -a; . ./.env; set +a; pnpm dev:mcp
set -a; . ./.env; set +a; pnpm dev:worker
```

REST health and OpenAPI are at `http://localhost:3000/health` and `http://localhost:3000/openapi.json`. Keycloak is at `http://localhost:8080`; Mailpit is at `http://localhost:8025`; MinIO is at `http://localhost:9002`.

For Progress photos and PDF reports, load the backend environment, build the API and initialize its dedicated bucket once.

```sh
pnpm build
pnpm progress:storage:init
```

For development the example S3 key matches the local MinIO user. Inside production Compose set `S3_ENDPOINT=http://minio:9000` and use your provisioned application credentials. The initialization command creates a missing bucket or verifies an existing one. The API checks the owner-only ACL and the absence of a bucket policy before storing or reading an object. Its identity needs object read/write and bucket ACL/policy read permissions. Bucket creation can run under a separate provisioning identity. Include the private object volume alongside PostgreSQL in your backup process. The existing database dump covers attachment metadata.

MinIO Community Edition is built from its pinned upstream source tag because maintained prebuilt community images are no longer distributed. The resulting service runs as a non-root user and exposes no production host port.

## Keycloak

The development Compose file imports `infrastructure/keycloak/healthos-realm.json`. It disables public registration and configures:

- `healthos-mobile`: public authorization-code client with PKCE S256.
- `healthos-api`: bearer-only audience.
- `healthos-mcp-client`: public development MCP client with optional health/plan scopes.

Sign in to the admin console, select the `healthos` realm, and create the initial user under **Users**. Set an email/password and clear the temporary-password flag. Configure SMTP under **Realm settings → Email** before testing password reset or verification. Enable email verification and MFA only after SMTP and recovery paths have been tested.

For public MCP clients, confirm their exact redirect URI and dynamic-client-registration expectations before production. A generic OAuth client is not proof of ChatGPT compatibility.

## Run the mobile application

Install the [Phase 7 Android preview](apps/mobile/build/app/outputs/flutter-apk/NourFrame-Phase-7.apk) over the previous preview. In Planner, tap the profile icon, then **Account & privacy**. You can export device data offline. Server exports, assistant consent and deletion require a connection to your configured API. Walks, routines and trends remain under Health. [Phase 7 walkthrough](docs/phase-7-report.md)

Open **Progress → Current Weight → Log weight** to record a measurement. For the Phase 3 planner, open **Planner → Try a sample day** in an empty week. For the food diary, use **Nutrition → Log food → Quick entry**. The preview uses a local development session. Meal planning, grocery lists, the pantry and food logging work offline. See the [Phase 3 report](docs/phase-3-report.md) for worker configuration and verification.

For online food lookups and shared sync, configure `USDA_API_KEY` in the backend environment, start PostgreSQL, run the migrations and start the API as described above. Open Food Facts barcode lookup needs network access. Keep the preview API on loopback. With an authorized USB debugging connection and one Android phone connected:

```sh
# In the backend terminal, after loading the development environment
API_HOST=127.0.0.1 AUTH_DEV_BYPASS=true pnpm dev:api

# In a second terminal
"$ANDROID_HOME/platform-tools/adb" reverse tcp:3000 tcp:3000
```

While signed in and open, the app checks for server changes every 10 seconds and retries queued offline edits. Pull down on a screen for an immediate refresh. Sign-in builds should use the real authenticated service configuration below. Keep the USDA key on the server.

Development bypass (explicit mock auth):

```sh
cd apps/mobile
flutter run --dart-define=AUTH_DEV_BYPASS=true --dart-define=API_BASE_URL=http://localhost:3000
```

Real Keycloak login:

```sh
cd apps/mobile
flutter run \
  --dart-define=API_BASE_URL=http://localhost:3000 \
  --dart-define=KEYCLOAK_ISSUER=http://localhost:8080/realms/healthos
```

Use `10.0.2.2` instead of `localhost` for an Android emulator. Real devices need a host reachable from the device and HTTPS outside a strictly local development setup.

Build each platform:

```sh
cd apps/mobile
flutter build apk --debug
flutter build ios --no-codesign
```

Android prerequisites:

```sh
brew install --cask android-commandlinetools
flutter doctor --android-licenses
```

Install the requested iOS Simulator runtime from **Xcode → Settings → Components** when simulator testing is needed. App Store builds also require an Apple Developer team, signing certificate, provisioning profile, bundle identifier, privacy declarations, and APNs credentials.

## Test and verify

```sh
pnpm typecheck
pnpm test
cd apps/mobile
flutter analyze
flutter test
```

MCP protected-resource discovery:

```sh
curl http://localhost:3001/.well-known/oauth-protected-resource/mcp
curl -i http://localhost:3001/mcp
```

The second command should return a bearer challenge when development bypass is off. Run the official inspector against the remote endpoint:

```sh
npx @modelcontextprotocol/inspector
```

Choose Streamable HTTP, enter `http://localhost:3001/mcp`, and use the `healthos-mcp-client` Keycloak client. A real ChatGPT/Codex connection requires a public HTTPS MCP URL, matching Keycloak issuer, exact redirect URI, OAuth metadata accessible without authentication, and the applicable product/account connector access.

## Database migrations

Generate a migration after schema changes, inspect it, and then apply it:

```sh
pnpm db:generate
pnpm db:migrate
```

Never edit a migration that has already reached production; add a new migration.

## Hevy and device health sync

Apply the database migrations before starting the Phase 5 API and MCP processes. Device imports work without a server. For private daily summary sync or Hevy, use the USB loopback connection above or a build pointing to your HTTPS API. Use real authentication for a network deployment.

- **Personal Hevy account.** Generate a 32-byte backend encryption key with `openssl rand -base64 32`. Save that value as `HEVY_ENCRYPTION_KEY` in the server environment and keep it across restarts and database restores. Restart the API. In the phone app, open **Health → Connect Hevy**, choose **Use personal Pro key**, and enter the personal API key from Hevy. [Hevy personal API access](https://help.hevyapp.com/hc/en-us/articles/44834585028375-How-to-Access-and-Use-the-Hevy-API)
- **Hevy OAuth.** Register a confidential application in Hevy’s developer portal. Select the read scopes `read-workout`, `read-routine`, `read-exercise` and `read-body-measurement`. Register the exact HTTPS callback ending in `/v1/activity/hevy/callback`. Configure `HEVY_CLIENT_ID`, `HEVY_CLIENT_SECRET`, and `HEVY_REDIRECT_URI` in addition to the encryption key, and restart the API. Choose **Sign in with Hevy**. After consent, return to the app and tap **Check connection → Sync workouts**. Keep tokens, callback query strings and authorization headers out of reverse-proxy access logs. [Hevy authentication](https://developers.hevy.com/authentication)
- **Scheduled imports.** Keep the API running. It checks for due connections every minute. Successful imports schedule the next sync six hours later. The phone also offers **Sync workouts**. The Health tab opens cached training history offline.
- **Device summaries.** The user can enable **Sync daily summaries to my server** in **Health → Manage connections**. One phone supplies the account’s current summary. The same panel shows the copy and offers deletion. Device readings and summaries are private to the mobile client. Sharing Hevy workouts with an assistant requires its own switch.

## GPS walks, maps and routine sync

Walk recording and routine logging work offline. For account sync, apply migration 0007 with `pnpm db:migrate` and use the API connection above. The standard Android preview uses USB loopback for server sync. GPS asks for precise location when you start a walk. Allow notifications to see the ongoing Android notification and receive optional supplement reminders.

Street tiles load only when the user chooses **Load street map**. The default OpenFreeMap vector style requires no key. To use your own compatible HTTPS vector style, replace the style and attribution at build time. A licensed HTTPS XYZ raster tile service can instead supply `WALK_TILE_URL` with `{z}/{x}/{y}` placeholders. Set the provider’s required attribution as well.

```sh
cd apps/mobile
flutter build apk --debug --dart-define=AUTH_DEV_BYPASS=true
# Example build for an operator-hosted style
flutter build apk --dart-define=WALK_STYLE_URL=https://maps.example.org/styles/light.json --dart-define='WALK_TILE_ATTRIBUTION=© OpenStreetMap contributors'
```

## Production deployment on DigitalOcean

On the Droplet, install Docker Engine, Docker Compose v2 and Node 24 for identity setup. Initial setup needs a fresh, dedicated database or a verified backup of the existing installation. For a domain deployment, point the API, MCP and auth DNS names at the host. For an IP deployment, use the settings below. Allow inbound TCP 80 and 443. Use the DigitalOcean browser console or your configured SSH account for administration. Clone the release checkout and configure a private `.env` from `.env.example`. Keep credentials outside Git.

- Configure the HTTPS `KEYCLOAK_ISSUER`, `MCP_RESOURCE_URL`, exact HTTPS `CORS_ORIGINS`, public domains, ACME email and monitored `PRIVACY_CONTACT_EMAIL`.
- Set `DATABASE_URL` to the administrator connection inside Compose, using host `postgres` and port 5432. Set `APP_DATABASE_URL` to the same database with user `nourframe_runtime` and password `NOURFRAME_RUNTIME_PASSWORD`. The deploy script creates the runtime and identity database logins. Use a separate `NOURFRAME_IDENTITY_PASSWORD` for Keycloak. Percent-encode reserved characters in database URLs. Rotate existing database passwords explicitly in PostgreSQL and update the environment together.
- Set `REDIS_URL=redis://redis:6379`. Set `S3_ENDPOINT=http://minio:9000`, a private bucket and its application credentials. Use independent MinIO root credentials. Provision the application key for its dedicated bucket with bucket listing, version listing, bucket ACL/policy inspection and object read/write/delete permissions, including object versions. Pre-create the private bucket or grant creation during initialization. The backup uses the configured bucket credentials for reads.
- Set the dedicated Keycloak erasure client ID and secret, Keycloak bootstrap administrator values, and optional provider settings. The erasure client needs the realm’s `manage-users` role. Use a dedicated Tamble realm. The API receives the service credential. Bootstrap administrator credentials stay with Keycloak and the operator.
- Generate the backup key on a trusted recovery machine with `age-keygen -o nourframe-recovery.key`. Set only its public recipient on the droplet. Configure the encrypted backup destination and separately retain production configuration, signing keys and the Hevy encryption key in your secret manager.

For the bundled MinIO service, run these commands once after configuring the private environment. The final command grants the application account access to its bucket and verifies an upload, download and deletion using that account.

```sh
docker compose up -d --build --wait minio
./scripts/prepare-minio-bucket.sh
docker compose run --rm --build --no-deps storage-access
```

```sh
chmod 600 .env
scripts/deploy.sh deploy release-001
# Load the private environment for this operator command.
set -a
. ./.env
set +a
node scripts/configure-keycloak.mjs
docker compose ps
curl --fail "https://$API_DOMAIN/ready"
curl --fail "https://$MCP_DOMAIN/ready"
```

For an interactive first install, `python3 scripts/setup-mobile-login.py` runs the identity setup in a Node container and creates a personal mobile account in the imported realm. Run it after the HTTPS endpoint is ready. Enter the mobile password at its hidden console prompt. Existing accounts keep their passwords.

The Android app renders sign-in, account creation, password changes, email recovery, profile, connected applications and device sessions using Flutter. First-party credential forms use the existing realm's authorization-code flow with PKCE and an in-memory cookie jar per sign-in. The client reads the supported form fields and actions from the pinned Keycloak login theme. Retest sign-in and required actions before changing the identity server version or authentication flow. Fingerprint sign-in continues to use Android's biometric prompt.

On an existing deployment, pull the release, deploy the updated services and configure native account management:

```sh
git pull --ff-only
./scripts/deploy.sh
docker compose run --rm -T --no-deps identity-setup --native-accounts
```

The setup grants the mobile client access to the signed-in user's account API and applies the light Tamble theme to the browser sign-in and consent pages used by ChatGPT. If a phone already has an older token, sign in again to load account settings.

A private realm still supports operator-created accounts. To allow users to create their own accounts, configure and test the realm's SMTP sender, then run `docker compose run --rm -T --no-deps identity-setup --enable-signup`. New users verify their email. In the app, choose **Sign in securely → Create account**. For recovery, choose **Forgot password?** and copy the link from the email into **Use a link from your email**.

To enable fingerprint unlock, open the profile icon on **Today**, choose **Account & privacy**, and turn on **Biometric unlock**. Confirm using a fingerprint or another biometric enrolled on the phone. Tamble keeps your session unlocked during short app switches. After 30 minutes away, or when a restored session has no recent unlock history, it asks you to unlock again. When signing out, confirm the Android biometric prompt to keep a protected sign-in credential on this phone. Next time, choose **Sign in with fingerprint**. Fingerprint sign-in after sign-out requires an internet connection. If you cancel saving the credential or your server revokes it, use **Sign in securely**.

The deployment provisions database roles, migrates PostgreSQL, initializes the private bucket and waits for service readiness. Subsequent deployments take an encrypted backup before migration. Release tags must be unique. The operator command configures existing realms as well as fresh imports. Run it again after changing the erasure client secret. Check both public policy pages, sign in with PKCE, and exercise an export using the production configuration.

### Use a public IPv4 address

Set these values in the private `.env`, replacing every instance of `203.0.113.10` with the Droplet's public IPv4 address. Keep the database, storage, backup and identity settings from the production instructions above. Set `ACME_EMAIL` and `PRIVACY_CONTACT_EMAIL` to monitored addresses.

```dotenv
CADDY_CONFIG_FILE=./infrastructure/caddy/Caddyfile.ip
API_DOMAIN=203.0.113.10
AUTH_DOMAIN=203.0.113.10
MCP_DOMAIN=203.0.113.10
KEYCLOAK_ISSUER=https://203.0.113.10/realms/healthos
MCP_RESOURCE_URL=https://203.0.113.10/mcp
CORS_ORIGINS=https://203.0.113.10
AUTH_DEV_BYPASS=false
```

Caddy routes the API, Keycloak and MCP by request path on one HTTPS port. It requests and renews a public IP certificate from Let's Encrypt using the `shortlived` profile. Keep port 80 reachable for HTTP validation and retain the `caddy-data` volume across releases. [Let's Encrypt IP certificates](https://letsencrypt.org/2026/01/15/6day-and-ip-general-availability/)

After deployment, check the three services from outside the Droplet, substituting the same IPv4 address:

```sh
origin=https://203.0.113.10
curl --fail "$origin/ready"
curl --fail "$origin/mcp/ready"
curl --fail "$origin/realms/healthos/.well-known/openid-configuration"
```

Build the signed-in Android test app on the development Mac from `apps/mobile`, using the same `origin` value:

```sh
flutter build apk --debug --dart-define=AUTH_DEV_BYPASS=false \
  --dart-define="API_BASE_URL=$origin" \
  --dart-define="KEYCLOAK_ISSUER=$origin/realms/healthos"
```

### Enable HTTPS on nourframe.com alongside the IP deployment

With the A records for `api.nourframe.com`, `auth.nourframe.com`, and `mcp.nourframe.com` pointing at the Droplet and inbound TCP 80 and 443 available, run this in the Droplet console:

```sh
cd /root/NourFrame && git pull --ff-only && ./scripts/enable-domain-https.sh
```

The command validates Caddy’s configuration, updates its config-file selection in `.env`, applies the change to Caddy and verifies public HTTPS for the API readiness endpoint, the realm metadata and the protected MCP endpoint. HTTP 401 is expected for the anonymous MCP check. Issuer and resource metadata still use the existing IP until the separate OAuth and Android hostname migration.

### Switch the existing realm to the permanent Tamble hostnames

After all three HTTPS checks pass, run `cd /root/NourFrame && git pull --ff-only && ./scripts/switch-domain-oauth.py` on the Droplet. This stages the new environment, builds the API and MCP images, briefly restarts the affected services, provisions the persistent ChatGPT client, and checks public OAuth discovery. On success it saves the domain configuration to the private `.env`. The existing Keycloak realm, database and account IDs continue to back both Android and ChatGPT.

Create a fresh **Tamble** custom MCP connector using `https://mcp.nourframe.com/mcp`, **OAuth → Auto-discover** and **Client Identifier Metadata Document (CIMD)**. Keycloak handles the exact ChatGPT callback, S256 PKCE, consent and token refresh at `https://auth.nourframe.com/realms/healthos`. This deployment uses the pinned ChatGPT public client and offers planning and health tools to opted-in accounts. The operator registration window described below applies to the separate DCR configuration.

Install the updated Android preview over the existing app and sign in again with the same account. The preview uses `API_BASE_URL=https://api.nourframe.com` and `KEYCLOAK_ISSUER=https://auth.nourframe.com/realms/healthos`. Its database filename still resolves to the same account’s previous on-device diary and sync outbox. Re-enable fingerprint sign-in if prompted. Use the new connector to read a known dinner before testing further writes.

### Update an existing Tamble connector

Run the domain switch command above on the Droplet, then refresh the tools in the existing ChatGPT connector. Reconnect and approve the health permissions to use health history, weigh-ins and coaching. The scopes are `plans:read plans:write health:read health:write`. The optional `profile` scope adds the account display name. A planning-only grant can continue to use planning tools. Assistant access must also be enabled in Tamble.

For a read-only check, ask ChatGPT “Use Tamble to show my current nutrition targets and summarize the past seven days of logged food.” To replace meals, create an unpublished draft for the same week, then call `replace_weekly_meal_plan` with both plan revisions and the local cutoff date. Get a shopping list ID from `get_weekly_meal_plan` and read its revision before editing the items. Use the revision from `get_nutrition_targets` when proposing calories, protein, carbohydrates, fat or fiber. Revision 0 initializes a new account after approval. Include only the targets to change and a reason. The read tool returns pending proposals separately from active targets. Proposals appear under **Progress → Goals & coaching** for the user to approve or decline.

For the automated connector check, set `NUTRITION_TEST_DATABASE_URL` to an isolated, migrated test database. Run `pnpm build && node --test apps/mcp/test/connected-tools.test.mjs`. The suite starts a separate MCP server, signs short-lived fixture tokens, and calls the tools over Streamable HTTP.

### Test ChatGPT connectivity without signing in

Create a separate custom MCP plugin named **Tamble Ping**. Choose **Server URL**, enter the public MCP origin followed by `/mcp/ping`, and set **Authentication** to **None**. In a new chat, select **Tamble Ping** and ask it to call `ping`. A successful tool call returns `pong`. On the IP deployment, `./scripts/trace-chatgpt.sh` shows incoming requests to this endpoint as `ping`. The meal planner uses the separate OAuth endpoint at `/mcp`.

### Test a real meal plan through a temporary Cloudflare hostname

On the deployed Ubuntu Droplet, run `./scripts/test-chatgpt-planner.sh`. The script builds a separate MCP image, starts a Cloudflare Quick Tunnel, and prints the manual OAuth settings for a new ChatGPT test plugin. Copy the exact callback from that plugin into the console. Keep the console open while connecting and testing. Use the account you sync to Android and enable **Allow connected assistants** for that account.

The browser signs in at the existing Keycloak issuer. ChatGPT exchanges the PKCE code at the printed tunnel token URL. Cloudflare carries the token exchange and planner requests. Tokens are valid for 15 minutes, scoped to the dedicated client and tunnel resource. Only meal-plan read, create and publish tools are exposed. Publish a test dinner, then open its date in Planner. This writes a real plan and leaves the food diary unchanged.

Press Enter when finished. The script removes the temporary containers and OAuth client, and the trial service independently rejects requests after 45 minutes. The Android API and issuer keep their usual addresses. Remove the temporary plugin from ChatGPT when finished.

### Test OAuth auto-discovery through the tunnel

Run `./scripts/test-chatgpt-planner.sh --discover` on the Droplet. Keep the console open until **Public discovery verified** appears. If Cloudflare rate-limits hostname allocation, the script reports HTTP 429 and retries after 60 seconds, then 120 seconds. Create a fresh **Tamble Discovery Test** plugin with the printed server URL. Select **OAuth → Auto-discover** and **Client Identifier Metadata Document (CIMD)** if prompted. Create the plugin, choose **Connect**, sign in with the Android account and approve meal-planning access. Ask the plugin to read back a dinner you already published. Press Enter in the console to end the 45-minute trial and see its request stages.

The tunnel publishes both the protected resource and authorization server metadata. It validates ChatGPT’s published client document and uses its registered callback with issuer identification and S256 PKCE. Keycloak authenticates the user and issues a 15-minute access token for the temporary planner. The public tunnel carries the authorization callback, token exchange and planner traffic. A shared plugin needs a stable deployment for continuing user connections. [OpenAI plugin authentication](https://developers.openai.com/plugins/build/auth)

### Connect ChatGPT to the meal planner

The server operator runs this once when creating a shared ChatGPT plugin. From the deployed checkout on the Droplet:

```sh
git pull --ff-only
./scripts/enable-chatgpt.sh
```

Deploy the current commit with `./scripts/deploy.sh` before running this command on an older installation. The command restarts the registration service and Caddy, then tests an unauthenticated MCP POST, protected-resource discovery, issuer metadata and the registration route. It opens a one-hour window for up to five ChatGPT client registrations. Run it again if the window expires before setup finishes. Existing registered plugins can still sign in and refresh after the window closes. Each registration gets a separate client ID bound to the exact approved ChatGPT callback URLs, with PKCE and user consent required. The operator's credentials stay in the identity setup container.

In ChatGPT on the web, open **Plugins → + → Add custom MCP server**, enter **Tamble** and the public HTTPS URL ending in `/mcp`. Choose **OAuth** and **Auto-discover**. Select **Dynamic client registration** if offered a choice and leave the client ID and secret blank. For meal planning, request `plans:read` and `plans:write`. Use a fresh draft if the existing draft keeps its manually registered credentials. Complete sign-in and test the draft. A successful first registration appears as `registration 201` in the IP deployment's Caddy stage logs.

To trace a hosted retry on the IP deployment, start `docker compose logs -f --since=1s --no-log-prefix caddy` **after** the setup check finishes, then click **Auto-discover** once. Look for `mcp_stage` and `status`. Discovery can fetch metadata directly or follow a `transport 401` challenge. Dynamic registration, browser sign-in and token exchange are later steps. Stop the log stream with Ctrl+C.

Publish the tested plugin to your ChatGPT workspace if your account has permission. Members with access can then select **Tamble → Connect** without entering the server URL or OAuth settings. For people outside that workspace, public distribution requires a separate submission and approval. [ChatGPT custom MCP setup and workspace publishing](https://help.openai.com/en/articles/12584461-connecting-custom-mcp-servers-in-chatgpt) · [OpenAI plugin submission](https://developers.openai.com/plugins/deploy/submission)

Each person needs a Tamble account. In the Android app, enable **Today → profile → Account & privacy → Allow connected assistants**. In ChatGPT, connect with the same account and approve the requested access. In a new chat, select **@Tamble** and ask it to read next week’s meal plan. To test a write, ask “Publish one dinner for next Tuesday to my Tamble Planner.” Open that date in the Android Planner after sync. A published meal appears as planned until you explicitly log eating it. Workspace permissions and plan eligibility govern write access.

### Rollback

```sh
scripts/deploy.sh rollback release-001
```

The script records verified application release tags in `.deploy`. Retain the images and this directory across releases. Rollback switches the API, MCP and worker to a verified tag under the current schema. Use compatible additive migrations or a tested recovery plan for a breaking schema change.

## Backups and restoration

The backup captures PostgreSQL, including the in-database Keycloak schema, and the private attachment bucket. A shared database lock coordinates the copy with account file cleanup. A completed age-encrypted archive appears atomically in the backup volume. The service retries capture failures. Local archives expire after `BACKUP_RETENTION_DAYS` (default 30). Configure the remote storage lifecycle separately.

```sh
docker compose run --rm -T --entrypoint /usr/local/bin/backup-once backup
docker compose exec backup ls -lh /backups
docker compose cp backup:/backups/ARCHIVE.tar.age ./ARCHIVE.tar.age
```

For off-server copies, set `RCLONE_REMOTE` to the destination and `RCLONE_CONFIG_FILE` to the read-only configuration file containing that remote. Make it readable by the container backup user. Monitor backup health, free staging disk and remote retention. The temporary directory must accommodate the database dump, private objects and unencrypted tar during capture.

Install PostgreSQL client tools, age, Python 3, OpenSSL and rclone on a trusted recovery host. Create an empty database and private bucket. Configure the recovery rclone remote for that bucket.

```sh
createdb nourframe_restore_test
rclone mkdir recovery:nourframe-restore-test
DATABASE_URL=postgresql://localhost/nourframe_restore_test \
AGE_IDENTITY_FILE=/secure/nourframe-recovery.key \
RESTORE_OBJECT_DEST=recovery:nourframe-restore-test \
scripts/restore-backup.sh ./ARCHIVE.tar.age
```

The restore checks file digests against the database and compares restored object bytes. It rejects an occupied database or attachment destination. After an interrupted restore use fresh isolated destinations. Legacy PostgreSQL-only archives retain their earlier filename format and need an independent copy of their objects. Before routing real traffic to a recovered installation, restore the correct secrets and database grants, replay deletion requests and revocations since the snapshot, and test sign-in, attachment access and account isolation. Review the offsite lifecycle with the operator. [Executed restore drill](docs/phase-7-report.md)

## Account management and verification

The account interface uses authenticated mobile REST routes. MCP access defaults off per account and also requires a scoped token. The keycloak setup script adds the subject mapper to existing realms. Reauthenticate old sessions after updating the realm. Clinical or nutritional records remain until user deletion. Audit events expire after `AUDIT_RETENTION_DAYS` (default 90). A deletion job retries private object and identity cleanup. Monitor pending jobs via an aggregate count that omits account identifiers.

```sh
psql "$DATABASE_URL" -c "select count(*) as pending_erasures from account_erasures where pending_subject is not null"
# Use only an isolated, disposable test database for the verification suite.
NUTRITION_TEST_DATABASE_URL=postgresql://localhost/nourframe_test scripts/verify.sh
osv-scanner scan source --lockfile apps/mobile/pubspec.lock
```

## Capacity baseline

Container resource limits are safety ceilings, not measured requirements. Production container usage has not yet been measured under representative synchronization, Keycloak, and MCP load, so a minimum droplet size is intentionally not claimed. Start capacity testing on at least 2 vCPU / 4 GiB RAM with swap disabled for PostgreSQL benchmarking, record steady-state and peak RSS/CPU/disk IOPS, then set the minimum from those measurements. A 4 vCPU / 8 GiB candidate is appropriate for the first full-stack load test, not a purchasing guarantee.

## Privacy and store preparation

Use the [store release guide](docs/store-release.md) for signing commands, data disclosures, account deletion URLs, physical-device checks and submission requirements. The self-hosted API serves `/privacy` and `/account-deletion`. Update the operator contact and retention information for the actual deployment before publishing.
