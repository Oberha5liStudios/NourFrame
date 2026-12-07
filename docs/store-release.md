# Tamble store release preparation

The Tamble Android preview uses the production sign-in under auth.nourframe.com. Local development builds can enable the development bypass. Build store artifacts with the production issuer, API origin and owner-controlled signing credentials. The Android Play application ID is `com.brokencuffstudio.tamble`. Existing sideloaded Android previews and the Apple bundle use `com.healthos.healthos`. Future updates for an existing listing must retain its identifier and signing identity.

## Disclosures for the operator

| Feature | Data flow to review |
| --- | --- |
| Identity and sync | Keycloak handles the sign-in identity. Diary items, targets, meals, grocery lists, check-ins, body measurements, supplements, water entries and walk summaries sync with the operator. Reports and photos use private object storage. Account identifiers link these records. |
| Device health | Users select categories for Health Connect or HealthKit reads. Device records stay local unless the user enables daily-summary backup. State the precise categories, the user benefit and how to revoke permission. |
| Walks and maps | Location starts with a deliberate walk. Precise route backup is per walk. Loading streets sends map-area requests to the configured tile provider. Android uses a location foreground service. Reviewers should have a short demonstration of start, background indicator, pause and finish. |
| Optional services | Hevy supplies authorized training records. Food lookups transmit the query or barcode. Push delivery uses device tokens. Review the operator’s actual providers and enabled features when completing store forms. |
| Export and deletion | Profile → Account & privacy offers device and server exports and account deletion. Publish the production API’s `/privacy` and `/account-deletion` pages at accessible HTTPS URLs. Verify contact mail is monitored and external requests receive identity verification and follow-through. |

**Google Play.** Complete the Health apps declaration and Data safety form, declare the Health Connect data types and purposes matching the manifest, and provide the external account-deletion URL. Review foreground-service and background-location policies against the final manifest and real recording behavior. The current Android build requests foreground fine/coarse location and a location foreground service. The OS controls notification permission. [Health content policy](https://support.google.com/googleplay/android-developer/answer/16679511) · [Health Connect publication](https://developer.android.com/health-and-fitness/health-connect/publish) · [Location review](https://support.google.com/googleplay/android-developer/answer/9799150) · [Account deletion](https://support.google.com/googleplay/android-developer/answer/13327111)

**App Store.** Complete App Privacy details for the actual collection and linkage of health, fitness, precise location, identifiers and user content by the operator and enabled third parties. Verify the privacy policy, HealthKit entitlement and purpose strings, location background mode, and notification prompts. Supply review credentials and notes explaining how to start a walk and request deletion. [App Privacy details](https://developer.apple.com/app-store/app-privacy-details/) · [HealthKit privacy](https://developer.apple.com/documentation/healthkit/protecting-user-privacy) · [Account deletion](https://developer.apple.com/support/offering-account-deletion-in-your-app/) · [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

## Build and verify

For the first Google Play test, open **Test and release → Testing → Internal testing** for Tamble. On **Testers**, select an email list that includes the Google account on the test phone. On **Releases**, create a release, configure Play App Signing and upload the signed Android App Bundle. Check the package name and version in the preview before rolling out to internal testing. Open the tester opt-in link using the selected Google account on the phone, join the test, then install Tamble from Google Play. [Google Play testing instructions](https://support.google.com/googleplay/android-developer/answer/9845334)

The Play app installs alongside the older sideloaded preview. Let the preview finish syncing, then sign in to the Play app with the same Tamble account. Verify the synced records before removing the preview. Android stores each app’s local data, biometric enrollment and Health Connect permissions separately.

For Android, put the following values in the release environment or secret manager. The build script requires a private upload keystore and HTTPS endpoints. Its output is `apps/mobile/build/app/outputs/bundle/release/app-release.aab`.

```sh
export NOURFRAME_UPLOAD_STORE=/secure/nourframe-upload.jks
export NOURFRAME_KEY_ALIAS=nourframe
# Supply NOURFRAME_STORE_PASSWORD and NOURFRAME_KEY_PASSWORD from your secret manager.
export API_BASE_URL=https://api.your-domain.example
export KEYCLOAK_ISSUER=https://auth.your-domain.example/realms/healthos
scripts/build-android-store.sh
jarsigner -verify apps/mobile/build/app/outputs/bundle/release/app-release.aab
```

For iOS, configure the Apple team, distribution certificate and provisioning profile in the Runner target. Enable HealthKit and any push capabilities used by the deployment. Run the following from the project root and upload the signed IPA through the operator’s App Store Connect account.

```sh
cd apps/mobile
flutter build ipa --release --dart-define=AUTH_DEV_BYPASS=false \
  --dart-define="API_BASE_URL=$API_BASE_URL" --dart-define="KEYCLOAK_ISSUER=$KEYCLOAK_ISSUER"
```

Before submission, verify system permission changes, screen-locked GPS, notification delivery under power saving, account switching, export files and deletion on physical phones. Check the signing identity, version/build number, current SDK requirements, production domains, offsite backup lifecycle, support identity, policy URLs and store answers for the actual deployment. The Phase 7 verification used a temporary QA upload key and an unsigned iOS device build. [Verification report](phase-7-report.md)
