# Locentra

Philippine local store and product locator. Vendors publish listings; customers search nearby stores and navigate there. There is no cart, checkout, or delivery.

## Project layout

- Flutter Android application: `lib/`
- Firebase Authentication, Cloud Firestore rules, and indexes: repository root
- Local Cloudflare API Worker: `cloudflare/backend-worker/`
- Separate upload and media gateway Worker: `cloudflare/worker/`
- Migration, security, and free-tier planning: `docs/`
- Current trial APK: `dist/` (regenerable builds under `build/` are not kept)

The backend uses Firebase Authentication and Firestore with Cloudflare Workers and R2 for trusted operations.

## Local development

1. Install Flutter, Node.js 22 or newer, Java, and Firebase CLI. Run `flutter pub get`.
2. Start only the Auth and Firestore emulators with `firebase emulators:start --project demo-localspot --only auth,firestore`.
3. For API and media validation, follow the two-Worker commands in [docs/OPERATIONS.md](docs/OPERATIONS.md). The API Worker uses local emulators and R2 simulation; no production bucket is configured. For API-only development, install dependencies in `cloudflare/backend-worker` and run `npm run dev` there.
4. Run the Android app with the emulator settings from [docs/OPERATIONS.md](docs/OPERATIONS.md). To render Mapbox Streets and Directions locally, supply the ignored `config/local.json` file with `--dart-define-from-file=config/local.json`.
5. Run Flutter checks with `flutter analyze` and `flutter test`. Worker checks are `npm run typecheck` and `npm test` from `cloudflare/backend-worker`.

For physical-device or media-gateway setup, environment-specific ports, and emulator host addresses, follow [docs/OPERATIONS.md](docs/OPERATIONS.md). Never use emulator settings or local R2 simulation in a release build.

## Building the trial APK

The Docker toolchain that previously lived in this repository has been removed. Builds now run directly on the host with Flutter 3.47.1, Java 17, and Android Build Tools 36.0.0.

Release builds require the ignored `config/local.json`, `android/key.properties`, and release keystore to be in place on the host. Then run the guarded trial build used by this repository:

```powershell
flutter build apk --flavor trial --release --target-platform android-arm64 `
  --dart-define=LOCENTRA_TRIAL_RELEASE=true `
  --dart-define=LOCENTRA_BACKEND_URL="https://locentra-api-trial-20261117.digalcharty0.workers.dev" `
  --dart-define-from-file=config/local.json `
  --android-project-arg=locentraReleaseEnvironment=trial `
  --android-project-arg=locentraReleaseProjectId=locentra-spark-trial-20261117 `
  --android-project-arg=locentraReleaseApplicationId=app.locentra.mobile
```

The APK appears under `build\app\outputs\apk\trial\release\`. After building, copy the APK you want to keep into `dist\` and delete the `build\` directory; it regenerates on the next build and otherwise grows to several gigabytes across flavors. Local Mapbox configuration, signing keys, secrets, and build outputs are never committed.

## Mapbox configuration

The restricted public token is stored in the ignored `config/local.json` file under `PUBLIC_MAPBOX_ACCESS_TOKEN`. Flutter receives it at launch/build time with `--dart-define-from-file=config/local.json`. Do not put the token in Dart source or commit the local config file. Never use a private `sk.` token or a service-account credential in the mobile app.

The app renders Mapbox Streets and requests driving routes from the Mapbox Directions API. Create a public token (`pk.`) with the read scopes required for Maps and Directions. Restrict it by platform, package name, allowed URLs, and usage limits in the Mapbox dashboard. The SDK's Mapbox logo and clickable attribution remain visible, including the telemetry opt-out. Check [Mapbox pricing and terms](https://www.mapbox.com/pricing/) before production use: the Flutter Maps SDK is measured in monthly active users, while Directions is measured in API requests. Free-tier amounts, prices, and rate limits depend on the current plan; see the [Maps SDK pricing guide](https://docs.mapbox.com/flutter/maps/guides/pricing/) and [Directions API pricing and limits](https://docs.mapbox.com/api/navigation/directions/).

Customer GPS is requested only while using the app. Store/provider coordinates come from Firestore. With no Mapbox token, the app shows a configuration notice and does not draw a fake road route.

## Migration and release

Read [docs/CLOUDFLARE_BACKEND_MIGRATION.md](docs/CLOUDFLARE_BACKEND_MIGRATION.md) for current migration state, [docs/CLOUDFLARE_FUNCTIONS_MIGRATION.md](docs/CLOUDFLARE_FUNCTIONS_MIGRATION.md) for the Function-to-Worker inventory, and [docs/LOCENTRA_FREE_TRIAL_DEPLOYMENT.md](docs/LOCENTRA_FREE_TRIAL_DEPLOYMENT.md) for the gated trial plan. Production setup and deployment require separate review and approval. Do not activate Firebase Blaze, link billing, deploy Functions, or point local Workers at existing production resources as part of local development.
