# LOCENTRA PIT: Answer Bank

These answers are based on the current source tree and the repository's implementation and test notes. Say **"the recorded build"** when describing evidence; do not turn a source-code feature into a claim that it was fully tested in production. The repository records local Firebase-emulator and Wrangler R2-simulation tests, plus an isolated trial deployment; that is not the same as production readiness. The current repository did not contain the submitted manuscript, Gantt chart, WBS, Annex B, or team meeting/task records. Answers that depend on those documents are marked **confirm from team records**.

## 1. Project overview and purpose

1. LOCENTRA is an Android app for discovering participating nearby stores and checking their product listings, prices, availability, promotions, map locations, and store-created 360° tours. It addresses the difficulty of finding local sellers and useful product information in one place.
2. Its main users are customers looking for nearby products and participating store owners or staff who maintain store and listing information. Administrators review applications and moderate content.
3. The objective is to connect customers with nearby participating stores through current, searchable store and product information and to give authorized merchants tools to manage that information.
4. Discovery/search maps to catalog search, filters, and nearby results; merchant participation maps to store applications and admin review; reliable product details map to owner-managed listings/availability; navigation maps to the embedded map and route preview; store context maps to tours and promotions.
5. The project focuses on a practical local-discovery problem: customers may not know which nearby small stores carry a product or whether a listing is available. Confirm that this was your team's original motivation if asked about interviews or needs analysis.
6. A participating store has submitted information through LOCENTRA and is represented in the system; the intended customer-facing workflow shows stores after approval. LOCENTRA does not claim to include every business in a town.
7. Customers can find participating sellers, compare supplied listing details, view locations and promotions, and preview a route without switching away from the app.
8. Owners and authorized staff get a focused way to maintain listings, prices, stock/availability, promotions, store details, staff grants, and tours. Accurate data can help customers discover their business.
9. Its contribution is the combination of local product/listing search, merchant inventory controls, map/route preview, promotions, and store-created tours in one Android workflow. It complements general maps and review platforms rather than replacing them.
10. Evaluate objectives against functional test cases and demonstrated journeys: successful search/filter, correct participating-store results, permission denial handling, owner updates, admin review, route preview, and tour/media access. Add user evaluation metrics only if actually collected.
11. Source code implements customer search and filters, store applications/review, owner inventory and promotions, staff grants, maps/routes, tours/media, and admin functions. Evidence is mixed: automated tests and local/emulator device runs exist; some AI and live-service paths are only partially verified. Check the latest CI result before calling the build green.
12. A major limitation is data coverage and freshness: results only reflect participating stores and owner-supplied listings. In addition, not every end-to-end cloud and physical-device workflow has current verification.
13. The recorded target is an Android application built with Flutter. The repository also contains an Android project and release flavors; do not claim a finished iOS release.
14. The title emphasizes the customer-facing purpose. Owner and admin tools support the data quality and participation needed for nearby-store discovery; they are supporting workflows.
15. The repository documents challenging integration work around identity/roles, controlled media uploads and accounting, and panorama privacy review. Name the part your team actually found hardest and explain the specific fix you personally contributed.

## 2. Scope, limitations, and feature claims

1. Customers can browse/search participating stores and products, filter/sort results, view listing/store details and promotions, save favorites, use the map, preview a driving route, and open published store tours.
2. Owners can apply for a store, manage approved-store details and listings, update price/unit/quantity/availability, archive listings, create promotions, manage staff grants, update location, and create/manage tours.
3. Staff can act only for stores where they have explicit grants. The recorded grant types cover inventory, promotions, and location; the backend checks membership and grant before protected actions.
4. Admin tools include store and promotion review, reports/moderation, account/user administration, and media storage quota/reconciliation/orphan review. Not every admin operation has a physical end-to-end test.
5. Online ordering, cart/checkout, payment processing, delivery dispatch, guaranteed all-area coverage, and guaranteed real-time inventory synchronization are outside the implemented scope. Full indoor floor navigation and turn-by-turn voice guidance are also not demonstrated.
6. No. LOCENTRA helps customers discover stores and listings; it does not implement cart, checkout, payment, or delivery.
7. No. Availability is supplied and updated by a merchant; the app shows its last confirmation where available. It cannot guarantee that stock has not changed since the update.
8. Participating stores only. A store absent from the catalog will not appear as a LOCENTRA listing, even if it exists in the real world.
9. The app cannot show verified details for a store that has not registered or supplied information. Customers can use other discovery options, but LOCENTRA cannot infer its stock or details.
10. The app surfaces known status and timestamps where available and has report/moderation paths. The customer should treat merchant-supplied availability as potentially stale; owners/admins can correct records. Do not claim crowdsourced verification unless demonstrated.
11. Sign-in, current catalog refresh/search, map data, routes, uploads, admin review, and cloud writes need network access. Some already-loaded screens or local state may remain visible, but offline operation is not a complete supported mode.
12. Device permission is needed for GPS-centered discovery, current-position marker/follow, and a GPS-origin route. Manual area/pin selection can be used without GPS. Store coordinates are needed for nearby results and route destinations.
13. Denying permission does not block general browsing/search. The user can choose a search area or pin manually; the map does not get a device-location marker.
14. The user can choose a location manually or keep the default search area; the app should explain that current-location features need permission. Results are limited by the chosen area.
15. Firebase Auth/Firestore, the configured Cloudflare API and upload Workers/R2, Mapbox, device location services, and Firebase AI Logic may affect related workflows. Failure of one should not be described as failure of every local screen.
16. Label features as implemented in source, demonstrated in a test, partially verified, or planned. Use the test report and current build; a scheduled WBS task is not evidence that a feature is implemented.
17. Assumptions include stores voluntarily registering and maintaining accurate details, merchants confirming stock/prices, and users having a supported Android device and occasional internet access. Record any additional assumptions from the requirements study only if documented.

## 3. Users, roles, and workflows

1. The four roles are customer, store owner, store staff, and administrator. Customers discover; owners manage their own stores; staff perform explicitly granted store tasks; admins review/moderate and manage platform functions.
2. Account creation/sign-in uses Firebase Authentication (email/password and Google sign-in paths exist). Firebase manages credentials and the app loads a separate user profile/role. Do not say passwords are stored in the app database.
3. Yes. Customers can browse/search the catalog, store details, and public content without using owner tools; signing in is required for account-specific functions such as favorites and protected actions.
4. A signed-in user enters store details and location and submits a pending store application. Submission does not itself grant owner/admin access. An administrator must review it.
5. The application collects the business/store identity and type, address or local area/landmark, schedule, coordinates/location, and any required verification material shown by the form. Use the live form as the exact field list.
6. It is stored as pending for admin review. Approval enables the store-owner relationship and customer-facing workflow; rejection leaves it unapproved and records a status/reason where supplied.
7. An authorized administrator reviews it. The backend records the status change and audit event; the mobile client's button visibility is not the authorization check.
8. Owners edit their own store's details and pin through the owner workflow. A live vendor location is optional and must be explicitly started; fixed store location is not automatically broadcast as a live movement trail.
9. Owners add/edit listing identity and store-specific values (price, unit, quantity/availability), archive listings, and submit promotions. Backend routes validate and persist protected changes.
10. An owner creates a draft tour, adds panorama viewpoints and connections, processes/reviews media as required, and requests publication. The current tour is viewpoint navigation, not indoor floor-plan routing.
11. An owner assigns a staff account to a store and selects limited grants for inventory, promotions, or location. The backend checks the grant at action time.
12. The data model supports staff membership across store IDs and per-store grants. Confirm whether the specific screen and current account flow allow multiple stores in the presented build.
13. An owner can change/remove a staff member's per-store grants; an admin has broader account controls. A presentation should name only the control demonstrated in the current UI.
14. Protected backend requests re-read current membership/grants, so removed access should be rejected on the next request. A screen may remain open until refresh; do not claim instantaneous client logout unless separately verified.
15. Admins can approve/reject/suspend stores and promotions, resolve reports, and access administrative storage controls. Owners can manage only their own stores and cannot grant themselves admin privileges.
16. Customer journey: enter a product/category/brand, set location/radius and other filters, inspect matching listings, open a store/product detail, then view the map or route preview.
17. Tap a store/result, select the route preview action, and view an in-app Mapbox driving route when configured. The app can enter a foreground route-follow screen; voice turn-by-turn guidance is not included.
18. The owner selects a supported image, the client checks type and size, requests a reservation, uploads through the scoped gateway capability, and finalizes through the trusted backend. The record is linked only after backend verification.

## 4. Nearby-store discovery, search, and customer experience

1. The app uses a selected/current search coordinate and radius, queries catalog/store data, and filters/ranks matching results by distance, relevance, availability, price, category, or freshness. The stored store coordinates are the destination points.
2. Yes. The query includes the chosen search coordinates; nearby candidate selection is performed by the data/backend query and then filtered by distance. The customer location is not a permanent movement-history record by default.
3. The app uses the selected/default search area and can show the map without a GPS marker. It does not block ordinary search because permission is denied.
4. Search matches product name, brand, aliases/category/attributes and supported intent interpretation, then applies listing/store status, radius, type, availability, price, category, and sort filters. Exact retrieval is based on indexed fields, not a claim of unrestricted semantic search.
5. Yes. Name and brand are normalized search fields; aliases/synonyms expand common wording. Results show match type where available. Do not promise every spelling or alias is covered.
6. Results can be filtered by store type, category, availability, price range and radius, and sorted by relevance, distance, price, or freshness. Some filters may be unavailable in a particular screen/version.
7. The screen shows an empty-result state and suggests changing the area/radius, clearing filters, or broadening the category/query. It should not fabricate a result.
8. It displays a store pin/card and distance in the selected area. Relevance is based on the query and active listing/store data; promotions may receive a labeled sponsored placement after approval.
9. Customer search filters out stores that are not approved and listings that are not active/published. Backend and Firestore rules also prevent unauthorized publication/read paths.
10. Customers can open a product/listing or store details and see the supplied image, category/brand/attributes when present, listing price/unit/availability, store information, and approved promotions.
11. The listing model contains product, store, price, selling unit, quantity, availability, status, and last-confirmed time; exact visible fields vary by screen and data supplied.
12. Promotions have start/end times and a review status. Customer-facing selectors only return approved, currently active offers; owners submit them and admins approve/reject.
13. Customer selectors check approved status and the active time window, so expired, pending, rejected, or unpublished offers are excluded. The database row can remain for recordkeeping.
14. Screens expose loading/busy, success, empty, validation, and user-safe error states. Some network recovery paths still require more physical testing; do not claim flawless offline handling.
15. Flutter layouts use responsive widgets, scroll views, and adaptive constraints. Evidence should be described as screenshots/widget tests and the devices actually used, not as a formal accessibility audit unless one was done.
16. The app separates customer and owner/admin areas and provides labeled bottom navigation, screen titles, cards, and action buttons. Mention a usability-study result only if collected.
17. The project uses a consistent Locentra theme, Material widgets/icons, and branding assets. The exact font/color rationale should be tied to your design artifact if asked.
18. Repository notes describe widget/smoke tests and device walkthroughs, but no formal user-usability study results or participant counts were found. If you conducted one, provide the actual participants, tasks, findings, and resulting changes from team records.

## 5. Maps, directions, and location privacy

1. Mapbox supplies a Flutter map SDK and a Directions API used for an in-app map and driving-route preview. The source repository does not preserve a formal vendor-selection comparison, so frame this as the implementation choice and confirm the original rationale.
2. It uses the Mapbox Maps Flutter SDK for map rendering and the Mapbox Directions API for driving-route geometry, distance, and duration. Geocoding/location search code exists but distinguish its availability/configuration from a verified workflow.
3. The app sends origin and store destination coordinates to Directions and draws the returned route in the app when a valid public token and network are available.
4. It offers a route preview and foreground location-following screen. It does not provide voice turn-by-turn instructions or claim a full navigation engine.
5. It shows an error/configuration state and does not draw a fake route. The user can still view store details/location or retry when the service is available.
6. The app can continue using a manual search area. GPS-dependent marker/follow behavior is unavailable until location services are enabled and permission granted.
7. It asks when the user enters a feature that needs current location, such as map follow or nearby GPS search, with foreground use explained. It does not request background tracking for customer discovery.
8. Explain that the position is used to center/refresh nearby results or calculate a route while the feature is active. Offer manual area selection if they decline.
9. No customer movement-history storage is intended. A current coordinate can be sent in a nearby search or route request; its precise retention at third-party services is subject to those services' policies and the configured backend path. Do not promise a retention duration absent a policy.
10. Mapbox receives origin/destination coordinates for Directions requests and map requests receive the public restricted token. Nearby search sends a coordinate/radius to the configured catalog/backend query. A mobile public token is not a secret.
11. Request foreground permission only when needed, provide manual location, stop subscriptions when not in use, avoid background history, minimize coordinate use, restrict the public token, use HTTPS, and explain third-party processing. Publish a retention/privacy notice.
12. They can browse with a manually selected map/search area and use store pins/details; GPS follow and a current-position route origin will not work.
13. Wrong pins produce incorrect distances/routes. The owner can submit an authorized location correction; admins can review/report and correct records. Sensitive or suspicious edits should be audited.

## 6. Virtual tours, viewpoints, and media content

1. An owner builds a tour from panorama viewpoints connected by navigation links. The Android app displays the approved tour in an interactive 360° viewer. Panorama processing/review is on-device; the backend verifies media and publication conditions.
2. A tour node is a viewpoint in a store tour, with a title, panorama asset, connected-node IDs and privacy/review/publication metadata.
3. The store owner creates/edits their own draft and submits it for publication; an admin can moderate or remove content. The exact admin UI action should be shown only if demonstrated.
4. Customer visibility requires a published tour and backend-verified media. Draft and private original objects remain inaccessible through customer routes.
5. The app supports on-device blur/review, but the recorded workflow can also allow an owner to choose publication without face blur. In that case, people may remain identifiable. Owner attestation, digest checks and publication gates control workflow/integrity; they do not prove pixel-level privacy safety.
6. The app loads the stored image into the panorama viewer and shows a loading/error state if unavailable. It can retry or return to store details; it should never expose the private original as a public fallback.
7. The backend verifies Firebase identity, store ownership/membership, grant, reservation, and UID-scoped key before it issues a short-lived upload capability. The gateway derives the allowed key from signed claims.
8. Product/store images accept JPEG, PNG, or WebP up to 8 MiB in the app workflow. Panorama originals/derivatives currently use JPEG for the upload transport, with a 50 MiB limit; the editor may convert supported source panorama formats before upload.
9. Media records store an asset ID, type, ownership/store or tour relationship, storage key, size/content type, processing/review state and digest/ledger metadata where applicable. The exact linking fields depend on media kind.
10. Publishing a store photo/panorama can expose people, faces, screens, documents, payment details, or private areas. Owners should inspect the processed preview when blur is selected and avoid capturing private information; choosing no blur can leave people identifiable.
11. Temporarily unpublish or disable access, preserve evidence securely, assess exposure, remove/replace the derivative through an authorized admin flow, notify affected parties if required by policy, and record the decision. Do not leave a public URL active during review.

## 7. System architecture and technology choices

1. Flutter is the Android client. Firebase Authentication supplies identity and Firestore stores profile/catalog data. A trusted Cloudflare API Worker handles protected operations; a separate gateway Worker moves media to/from private Cloudflare R2. Mapbox supplies map/routes and Firebase AI Logic supports optional AI assistance.
2. Flutter handles UI, foreground location, map presentation, input checks, panorama processing/review, and calls. Firebase Auth authenticates users; Firestore holds structured data. The API Worker verifies tokens, App Check, permissions, and writes. The upload gateway validates scoped media capabilities and streams bytes to R2. Mapbox supplies map tiles/routes.
3. Flutter and Dart provide one UI codebase and Android integration. The repository shows this choice, but no formal comparison study of frameworks was found; avoid claiming it was quantitatively superior.
4. Firebase Auth provides managed credential sign-in, session tokens, and integration with profile/backend authorization. Firebase handles passwords; Locentra does not store raw passwords in Firestore.
5. App Check helps a trusted backend reject requests without a valid app/device attestation token. It supplements authentication and authorization; it does not prove that a signed-in user's requested action is permitted.
6. Firestore is the structured profile/catalog store integrated with Firebase Auth and query/rule tooling. It is a document database, not a relational MySQL schema. The repository uses IDs and indexed fields for relationships/search.
7. The Backend Worker is the trusted API for operations that must not be authorized by a modifiable mobile client alone: role/grant checks, validated writes, media reservations/finalization, quota, review/publication, and admin routes.
8. The Upload Gateway is a narrow media boundary. It streams authorized uploads/downloads to the R2 binding and checks short-lived signed capabilities, exact object scope, size/type, and object state; the main app does not get broad bucket credentials.
9. R2 stores product/store media and panorama originals/derivatives. Objects are private by default; approved customer access is mediated by the Worker. Firestore stores the metadata and accounting ledger, not image bytes.
10. Product AI uses Firebase AI Logic to analyze a selected product image and return structured product suggestions. It assists owner entry; it does not verify stock or price.
11. The input is the selected product photo (sent as image content within the configured Firebase AI request). The output is schema-constrained candidate identity/category and supported product attributes; an owner confirms or corrects it.
12. The UI can show the suggestion and allow correction or manual entry. Invalid, low-confidence, or unavailable AI results should be rejected and the owner can continue manually. Do not claim a guaranteed retry/fallback path beyond what the current screen demonstrates.
13. Device work includes rendering, foreground GPS, local validation, and panorama privacy edits/review. Trusted backends verify identity/permissions and persist protected records; R2 holds media; Mapbox calculates route geometry. Some AI handling is client-side via Firebase AI Logic.
14. A user can modify, repackage, or bypass Flutter checks. Backend identity, role, store ownership/grant, input, quota, and publication checks are therefore repeated in trusted services.
15. Never embed Firebase service-account private keys, Cloudflare/R2 secret keys, Worker signing private keys, gateway secrets, or Mapbox secret (`sk.`) tokens. The app can contain a restricted public Mapbox `pk.` token and Firebase public app config.
16. Firebase, Cloudflare Workers/R2, Mapbox, Google Play Integrity/App Check, device GPS, and Firebase AI can fail independently. Each failure can disable its workflow; the app should keep unrelated local screens accessible and show a clear retry/configuration state.
17. Recorded host/build versions include Flutter 3.47.1, Java 17, Android Build Tools 36.0.0, Android Gradle Plugin 8.13.2, and Kotlin 2.4.0. The current lockfile pins Firebase Core 3.15.2, Auth 5.7.0, Firestore 5.6.12, App Check 0.3.2+10, AI 2.3.0, Analytics 11.6.0, Crashlytics 4.3.10, and Mapbox Maps Flutter 3.35.0. Worker development uses Node.js 22+ and Wrangler 4.162.x; the trial Worker config records compatibility date 2026-11-17. `pubspec.yaml` has SDK lower bound Dart 3.7; confirm the exact Dart SDK and live service settings from build/config output before the defense.
18. Physical test record: Infinix X6873 on Android 16/API 36/arm64. A Pixel 9 API 35 emulator was also used. No minimum computer hardware specification is recorded in the repository; do not invent one.

## 8. Database design and data management

1. Firestore fits the Firebase Auth-centered app and document-oriented store/listing/profile records and supports indexed online reads. The repository does not document a controlled SQL-vs-Firestore benchmark; explain the integration fit and acknowledge that complex relational reporting may be less natural.
2. Main records include users, stores/store applications, catalog products, store listings, promotions, staff memberships/grants, tours/tour nodes, media assets/upload reservations, vendor sessions, reports/feedback, audit events, and storage quota/configuration.
3. USER stores the Auth-linked profile, role, and membership/grant references. STORE stores merchant identity, type, status, location/address/schedule, owner, and customer-visible metadata.
4. CATALOG_PRODUCT describes product identity (name, category, brand, aliases, attributes). STORE_LISTING connects that product to one store and records local price/unit, quantity/availability, status, and last confirmation.
5. Separation allows several stores to list one normalized product while maintaining different prices, units, stock, and update times. It avoids treating a catalog identity as a store's inventory claim.
6. Ownership is recorded on store/profile documents and membership/grant data identifies staff and per-store permissions. The trusted backend checks current membership/grant for protected operations.
7. A promotion stores a store ID, offer text, start/end times, approval status, and sponsored request/approval. It can be shown only while approved and within its valid time range.
8. STORE_TOUR is the store-level tour/status record; TOUR_NODE holds each viewpoint, media reference, connection, and review/privacy state.
9. MEDIA_ASSET contains metadata/ownership and R2 key, size/type, digest, processing/publication and quota state. The store/listing/tour record keeps its media asset ID or associated key rather than embedding image bytes.
10. UPLOAD_RESERVATION limits a pending media upload by user, object key, type, max size, expiry, and status. VENDOR_SESSION records a time-limited opt-in live seller location.
11. Firestore uses document paths as primary IDs and scalar document fields such as `ownerId`, `storeId`, `productId`, and asset/tour IDs as references. It does not enforce foreign keys like SQL.
12. Small, bounded values may be embedded (e.g. attributes, small arrays); larger/independently queried entities are separate documents/subcollections. Cite the actual schema paths from `cloudflare/backend-worker/src` if asked for exact nesting.
13. Validation, ID ownership checks, statuses, unique IDs, transactions, Firestore rules, and Worker authorization prevent many duplicates or incomplete privileged writes. They cannot guarantee that a human-entered product or stock value is factually correct.
14. Forms and backend routes validate required fields, allowed enum values, coordinates, dates, prices/quantity, media type/size/digest, relationships, and permissions. The backend is authoritative for protected writes.
15. Read/write errors are mapped to concise user-facing errors; detailed credentials/tokens are not intended for display. Some temporary network-failure paths remain a test item.
16. Transactional updates and media state transitions coordinate links, deletion, publication, and quota. Deletion checks that media is unlinked before removing it; archival is used for listings rather than silently erasing needed history.
17. Account deletion code removes associated identity/media and updates quota ledgers; record retention and deletion of every business record depend on backend policy. A complete approved retention schedule is not present in the repository.
18. Firestore delete protection was enabled for the isolated trial database per deployment notes. A completed scheduled export/backup and restore drill is not documented; never claim one until there is evidence.
19. Restore from a verified Firestore export and R2 object/ledger inventory, then reconcile quota and links before enabling uploads. A corruption/deletion response should preserve logs, restore to an isolated target first, and validate references.
20. Search requires Firestore indexes/query constraints described by checked-in `firestore.indexes.json`; geospatial discovery uses bounded/geohash candidate queries followed by distance filtering. Confirm an index error against the deployed index config.
21. Growth is supported through paginated queries/cursors, indexes, separated media objects, bounded Workers, and quota checks. Capacity limits, pricing/free-tier thresholds, and query performance still require monitoring/load tests.

## 9. Media-upload security workflow

1. Direct broad-credential upload would expose the bucket if the app were extracted or modified. Reservation plus a short-lived, object-scoped capability limits who can upload, what key/type/size can be used, and for how long.
2. The app checks identity/type/size, requests a reservation from the API Worker, receives a short-lived scoped upload token, streams bytes to the gateway, then calls finalization. The backend verifies the stored object and actual size/digest, updates quota and links the asset only after verification.
3. The client requires sign-in, a supported image signature, non-empty bytes, and a size within the allowed limit. Client checks improve feedback but are repeated by the Workers.
4. Product/store workflow: JPEG, PNG, or WebP. Panorama upload path: JPEG; source images may be converted on device before upload.
5. Product/store images are limited to 8 MiB (8 × 1024 × 1024 bytes). Panorama original and derivative workflows allow up to 50 MiB. Oversized files are rejected before reservation, and the gateway also rejects over-limit bytes.
6. The API Worker validates Firebase identity/token, App Check, account status, request shape, role/store grant, supported type/size, rate limits, quota availability, and ownership before creating a reservation and capability.
7. Firebase ID token is signature/issuer/audience/expiry checked; App Check token is separately checked against the configured Firebase app. A valid token pair still must pass route-specific permission checks.
8. The backend resolves the user profile and checks owner/admin or staff membership/grant for the target store/media, then transactionally reserves quota within the configured 9,000,000,000-byte bucket limit.
9. A reservation is a backend record of the specific intended upload and reserved byte budget. It supports expiry, duplicate/replay rejection, quota protection, and safe finalization/cleanup.
10. A short-lived signed capability grants only the exact operation/object key/type/maximum bytes (and derivative digest/revision where relevant). Its expiry limits exposure if intercepted.
11. The gateway verifies signature, issuer/audience/expiry/JTI/scope, exact derived object key, content type, declared and streamed length, supported file signature, and conditional-create/replay constraints before writing to the private R2 binding.
12. Finalization asks R2 for object metadata and verifies actual size/type and applicable JPEG/hash constraints. The API updates the Firestore asset/reservation/quota record transactionally; the Worker does not trust the client's claim that an upload succeeded.
13. Finalization transitions a reservation to completed, records verified media metadata, accounts actual bytes, and links it to an authorized product/store/tour workflow. Panorama publication has additional review/status checks.
14. Quota moves bytes from reserved to used based on actual R2 size; deletion decreases used bytes only after verified R2 deletion. Incorrect accounting can overfill the bucket or falsely block uploads, so reconciliation is available.
15. The reservation expires and a scheduled cleanup process handles abandoned records/objects in bounded batches. The client can retry with a fresh reservation rather than reuse an expired token.
16. The object may exist but remain unlinked/private and the quota reservation remains pending/failed until retry/reconciliation. The customer must not see a broken public reference; admin reconciliation or retry resolves the mismatch.
17. Capabilities are signed, short-lived, scoped, object-key-bound, optionally digest/revision-bound, and single/replay protected. The gateway derives the key from claims and uses conditional object creation.
18. Expired-reservation cleanup runs in resumable scheduled batches; admin reconciliation enumerates R2 and compares the Firestore ledger, identifying orphaned/missing/mismatched objects. Large scans are not blindly scheduled.
19. Keys are UID-scoped and are derived by trusted code from the verified identity and reservation. A caller cannot supply an arbitrary store path or choose another user's object key.
20. The app shows actionable messages such as sign-in required, unsupported format, file too large, permission denied, storage full/paused, or upload could not be verified. It should not expose tokens, private keys, bucket credentials, or stack traces.

## 10. Security and privacy questions based on the PIT checklist

1. Sign-in is needed for account-specific features, owner/staff/admin workflows, protected writes, private media access, report/feedback actions where required, and media upload. Public catalog/tour browsing is available without owner credentials.
2. Firebase Authentication issues the ID token. Trusted Workers verify the token's signature, project issuer/audience, expiry and account status/revocation; App Check is separately verified.
3. Roles are customer, owner, staff, and admin. Owner authority is tied to owned stores; staff authority is tied to per-store grants; admin actions require an authorized admin profile/claim. Backend routes and Firestore Rules enforce this, not only screen visibility.
4. Firestore rules restrict client reads/writes, and trusted routes check caller identity plus target resource ownership/grant before returning or changing private data. Private media uses authenticated, short-lived key-scoped access.
5. Firebase provides password-reset and credential/account flows. Users should use Firebase's secure reset flow and verify the destination; app code never displays or stores the raw password.
6. Access rules, least privilege, HTTPS, short-lived tokens, private R2 objects, App Check, and user-safe UI protect sensitive records. Sensitive location history is not a feature; customer location is used foreground-only.
7. Protected writes go through validated transactions with role/grant checks; deletion and quota updates are transactional. Firestore Rules deny unauthorized direct writes to protected collections.
8. The app exposes controls only for the user's role and store grants. Backend routes verify grants for every protected action, even if a client hides or reveals a button incorrectly.
9. Network traffic uses HTTPS in deployed configurations; secrets remain in Worker secret storage, not source/mobile app. Firestore and R2 are managed cloud storage. Avoid claiming encryption configuration beyond service guarantees without configuration evidence.
10. Firebase Auth `signOut` clears the active client session; protected requests without a valid unexpired token are rejected. Backend also checks current account status/revocation where configured.
11. The code records audit events for sensitive admin/merchant actions and backend diagnostics. Avoid logging passwords, full tokens, sensitive coordinates, or raw private images. Confirm exact event coverage from audit collection before claiming complete auditability.
12. Review audit events, failed authorization/rate-limit signals, account status and Worker operational logs; preserve timestamps/request IDs. The repository does not document a fully staffed security monitoring/alerting operation.
13. Controls include Firebase Auth, App Check, server-side authorization, schema validation, rate limits, scoped tokens, file signature/size/hash checks, private object delivery, and dependency updates. These reduce risk but do not make a compromised device impossible.
14. Keep Flutter packages and Worker dependencies locked, review advisories, update Flutter/Android/Node packages, run analysis/tests, and rebuild/retest. The repository uses lockfiles and package manifests; no formal vulnerability-management SLA was found.
15. The API layer maps known errors into concise messages and truncates or sanitizes messages. It should never show credentials, bearer tokens, private data, stack traces, or full server responses.
16. Backup owner and cadence are not documented in the workspace. State the actual Firebase/Cloudflare account owner, schedule, and retention only after checking service settings.
17. Run a restore drill in an isolated project/bucket: restore Firestore export and object inventory, reconcile IDs/quota, then verify representative customer/owner/admin workflows. No completed restore drill is documented.
18. The app has report/feedback routes. For suspected compromise, use the support/report path or project contact documented in the real privacy/help screen, change/reset credentials, and notify the administrator. Add the team's actual contact channel before presenting.
19. Explain at the permission prompt/profile privacy text that location is foreground-only and can be denied in favor of manual area selection. The privacy page also explains merchant-supplied listing accuracy limits and media privacy review.
20. Membership/grants are changed in the owner/admin workflow; protected API calls recheck current access. Remove the grant and verify a backend denial using that staff account.
21. Test with a signed-in staff account lacking a grant and call the protected backend route directly; expected result is 403/permission denied and no record change. Do this in an isolated emulator/trial test environment.
22. Likely threats include credential theft, forged/modified clients, IDOR/cross-store access, fake inventory, malicious/oversized media, replayed upload tokens, location exposure, quota exhaustion, admin compromise, and third-party outages.
23. A modified client can bypass UI validation and call endpoints directly. The Worker must independently validate token, App Check, role/grant, fields, rate limits, quota, and object capability; unauthorized calls should fail without mutation.
24. Trusted checks include identity and account state, App Check, per-store grants, admin authority, data validation, application/promotion approval, reservation/quota, object signature/size/digest, deletion claims, and publication gates.
25. Use separate admin identities, strong authentication, minimal admin membership, protected devices, restricted Worker secrets, audit trails, and periodic access review. Don't claim MFA is enforced unless Firebase/admin configuration proves it.
26. Keep private signing/service-account keys only in Worker secret storage or other approved secret manager. The mobile app may use only public/restricted client configuration. Scan release artifacts and source before distribution.
27. Contain the account/endpoint, revoke sessions or signing capability as appropriate, disable affected media/upload/publication, preserve audit evidence, assess data exposure, restore/rotate credentials, notify affected parties as policy/law requires, and document lessons.
28. Data includes account name/email/role, merchant/store location and listings, uploaded images/tours, reports/feedback, and transient foreground customer coordinates for nearby/route queries. Each should have a documented purpose and access policy.
29. Retention durations for account/profile, location request logs, store data, and media are not specified in the checked-in policy. Propose minimum necessary retention and deletion rules, then obtain project/institution approval and publish the actual policy.

## 11. Testing and evaluation

1. Tests include Flutter unit/widget tests, Worker unit/integration tests, Firebase Auth/Firestore emulator checks, Wrangler local R2 simulation, and limited Android device/emulator workflows. Identify the actual executor/team member from team records; code alone cannot prove who performed each run.
2. Expected result is the requirement stated before execution; actual result is what the tester observed. Annex B should quote the run/build/device/date/evidence and then mark Pass/Fail; no blank field should be filled from assumption.
3. Not all cases are proven complete. Historical reports record passing automated/emulator runs but also incomplete physical, AI, and live-service checks. The CI screenshot from this conversation showed 34 passed and one failed filter-reset test; the local rerun stalled, so current green status is unconfirmed.
4. Evidence should be an automated assertion/log, screenshot/video, backend record, or repeatable device result linked to a test ID and build. A developer saying "coded" is not pass evidence.
5. Use Firebase Auth emulator or isolated trial account: create a new user with valid credentials, sign in, verify profile/role and sign out; separately test invalid password, duplicate email, reset, and network failure. Record which cases actually ran.
6. Use separate customer, owner, staff, and admin accounts. Attempt both allowed and denied actions, including a direct backend call without the required grant; verify denial and unchanged data.
7. Enable foreground permission on the recorded Infinix or another listed device, check the location marker, nearby results, map pins and route origin. Historical physical checks used emulator data and Mapbox; cite the date/configuration.
8. Deny permission in Android settings or the system prompt; confirm the app still opens search and accepts a manual area without showing a GPS marker or repeatedly prompting.
9. Seed known active and inactive listings in an isolated catalog; run exact/alias/category searches, filters, sorting and no-match query; compare returned records to expected fixture data.
10. Seed active, expired, pending, rejected promotions and listing states; verify price/unit/availability and that only approved, in-window promotions appear.
11. Use a valid Mapbox public token to request a route; separately test no token, no network, invalid coordinates, and no-route responses. Physical route preview is recorded, but list precisely which error branches were executed.
12. Create a draft tour with connected viewpoints, test draft invisibility, publish only after required review/media, then open as customer. Privacy settings need separate negative tests for private originals and unreviewed derivatives.
13. The repository has AI schema/validation tests. A complete provider-on-device success and provider-unavailable/irrelevant-result usability run is not documented; don't claim one without a test artifact.
14. Submit a pending store application, verify owner cannot approve it, then run admin approve/reject and confirm persisted status and customer visibility. Worker tests cover promotion review; confirm the exact store physical workflow evidence.
15. Use owner and staff accounts with inventory/promotions/location grants. Verify allowed operation, missing-grant denial, revoked-grant denial, audit/status changes, and location-session expiry. Use isolated data.
16. The Worker/client checks enforce 8 MiB product/store media and 50 MiB panorama limits; test just below/at/above thresholds with supported JPEG/PNG/WebP and panorama JPEG. Do not confuse the 8 MiB regular-image cap with the panorama cap.
17. Test extension/signature mismatch, malformed bytes, empty file, oversized file, wrong content type, and JPEG/hash mismatch. Confirm gateway rejection and no public link is created.
18. Use emulator Worker tests for reservation, auth, App Check, grant/quota rejection, gateway byte/type/signature checks, R2 object verification, finalization, retry and cleanup. The local R2 simulation is not proof against a deployed R2 service.
19. Call protected endpoints unauthenticated and as a wrong role/cross-store user; expect 401/403 and no persisted mutation. Keep tests away from production data.
20. Emulator/Worker failure tests are documented; physical poor-network and deployed-cloud outage matrix is incomplete. Test loss/recovery during search, upload, finalize, and route request and verify retry safety.
21. Recorded devices: Infinix X6873 Android 16/API 36/arm64; Pixel 9 API 35 emulator. Do not add other phones/OS versions unless team records show them.
22. Records document role/profile loading issues, Android image-processing/JNI failures, quota transaction contention, and panorama review limitations; fixes are in code and later test notes. Use actual issue IDs/logs for final defect counts.
23. Remaining release work in the available records includes complete privacy/tour evidence, live-service/R2 verification where applicable, full device/error matrix, backup/restore drill, production observability and release configuration. Check latest deployment/readiness note before claiming these remain.
24. Functionality is checked with feature tests and journeys; usability with observed task completion/participant feedback; security with authorization/rules/gateway negative tests; reliability with retries/outage/reconciliation. Do not present one category's tests as covering the others.
25. Map each objective to test IDs and actual pass evidence. The existing repo gives implementation and partial validation; it does not contain the completed Annex B or a formal objective-by-objective evaluation, so complete that mapping from the executed team records.

## 12. Software engineering method and project management

1. The repository does not record which formal SDLC model the team declared or actually followed. A defensible description from source history is iterative/incremental development with repeated implementation, integration, tests, and revisions—but call it the team's method only if members confirm it.
2. The system artifacts show requirements/design planning, Flutter and backend implementation, emulator/device checks, bug fixes, and revisions. Use the actual approved plan and dated evidence to say when each phase happened.
3. No interview/survey/requirement-priority record was present in the current repository. Describe the actual stakeholder discussions, observations, or instructor requirements from your team's minutes/manuscript.
4. Say how the team logged, estimated, accepted, and reprioritized changes only if it happened. A sound answer is to note that scope decisions were checked against time, user value, security and integration dependencies and then reflected in requirements/WBS.
5. **Confirm from the assignment table and team records.** The workspace lacks an authoritative task roster; do not infer individual contributions from code authorship.
6. Git is used for source control. Branch/review, issue-tracker, chat and build-coordination practices must be confirmed from the team's actual tools and records.
7. Integrations are split behind repositories/API wrappers and explicit environment configuration. Local emulators and Worker/R2 simulation permit isolated testing; trial and production settings are separate. Use integration tests before claiming a service is live.
8. A milestone should have a dated deliverable and acceptance evidence: requirements approved, design reviewed, feature merged, tests passed, demo built, and final documentation checked. The actual milestone dates are absent here.
9. Risks include changing cloud configuration/cost, third-party availability, location permission/GPS, media privacy and upload failure, indexes, device performance, and schedule/integration delay. Track risk owner, likelihood/impact, mitigation, and status in the real risk log.
10. I would baseline scope and dependencies earlier, reserve explicit time for integration/security/device testing, use acceptance criteria per task, and update schedule actual dates/progress from evidence.
11. Use one source-of-truth feature inventory and reconcile the current app, architecture, test cases, WBS, Gantt and manuscript before submission. Remove or label planned/legacy terms consistently.

12. The repository supports consistency checks but does not show that the team completed one. For the defense, trace each claim through the current screen, backend/data flow, test evidence, architecture diagram, use case, and manuscript; document and resolve every mismatch.

## 13. System diagrams and technical explanation

1. Explain: Customer/Owner/Admin → Flutter Android app → Firebase Auth/Firestore for identity/catalog; protected operations → Cloudflare API Worker → Firestore REST and Upload Gateway → private R2; map/routes → Mapbox; AI assistance → Firebase AI Logic. Label local/trial/production boundaries.
2. Context diagram shows LOCENTRA as one system and external actors/services with named data exchanges. Keep internal modules, collections, and low-level endpoints for lower-level diagrams.
3. Level 1 DFD can show authenticate/load profile, discover/search, manage stores/listings/promos, moderate, create/publish tour, and reserve/upload/finalize media; stores include Auth/Firestore records, R2 objects, and audit/quota records.
4. Sequence: app authenticates and requests reservation → API validates identity/App Check/role/quota → gateway accepts short-lived capability and bytes into R2 → app finalizes → API verifies actual object and updates asset/quota → customer access only after publication checks.
5. Actors are unauthenticated/customer, owner, staff, and admin; use cases include browse/search/map/route/tour, apply/manage listings/promotions/staff/tours, and review/moderate/reconcile. Draw only implemented actions solid; planned ones separately labeled.
6. The media flowchart needs success and reject branches for sign-in, role/grant, type/size, quota, reservation expiry, gateway signature/object verification, finalization and cleanup/retry.
7. ER conceptual entities include USER, STORE, CATALOG_PRODUCT, STORE_LISTING, PROMOTION, STORE_TOUR, TOUR_NODE, MEDIA_ASSET, UPLOAD_RESERVATION, VENDOR_SESSION, REPORT/FEEDBACK and audit/quota records, with ownership/membership/listing links.
8. Firestore documents and subcollections do not implement SQL foreign keys or joins. The ER diagram is conceptual: it communicates logical relationships while actual storage uses document paths and scalar IDs.
9. Example: the app sends a signed store-listing update to the API Worker; Worker verifies identity, store ownership/grant, and fields, then commits Firestore transaction and returns a result for the Flutter UI to refresh.
10. Internal: app state/screens and backend route logic. External: Firebase Auth/Firestore, Cloudflare edge/R2, Mapbox, device location/GPS, and Firebase AI. Draw trust boundaries around credentials and media.
11. If Auth fails, sign-in/protected actions fail; if Firestore/Worker fails, cloud search/write/review/upload may fail; if R2 fails, media fails; if Mapbox fails, maps/routes degrade; if AI fails, manual entry remains the fallback.

## 14. Related literature and existing applications

1. The defensible gap is a focused local product/store discovery workflow for participating small merchants: listing-level details and merchant tools connected to nearby search, route preview and tours. This is a scoped design gap in the reviewed sample, not proof that no similar system exists.
2. Literature supports evaluating usefulness alongside privacy, relevance, and usability. It informed foreground-only location, opt-in controls, merchant supplied data, and making promotions contextual and limited; it does not prove these design choices improve outcomes without an LOCENTRA evaluation.
3. Lin et al. (2021) studied factors affecting LBS app downloads using privacy calculus and technology-acceptance ideas. Use it to explain that users weigh service benefits against location/privacy risks, which motivates clear purpose and user control. [Article](https://www.management-review.org/en/all-issues/articles/400301)
4. Rodríguez-Priego, Porcu, and Kitchen examine privacy-protection motivation in location-based mobile apps. It supports treating privacy choices and protection behavior as part of LBS adoption; it is not a technical security control for LOCENTRA. [Journal article](https://doi.org/10.1016/j.jbusres.2021.11.022)
5. Molitor et al. (2023) analyze mobile search behavior in offline shopping and the role of product search plus real-world location. It supports linking online product information to offline store discovery, while LOCENTRA must still evaluate its own search quality. [Article](https://www.sciencedirect.com/science/article/abs/pii/S0167923623000933)
6. An AR-game paper is only tangential if it informs location-aware interaction or spatial privacy. LOCENTRA is not an AR game and does not implement AR gameplay. The exact Zhang and Zhang (2021) citation was not in the repository, so verify its title/authors and remove it if its relevance cannot be explained accurately.
7. Garcia (2022) reports a user-centered geofencing/marketing app and identifies privacy, security, offer relevance, and notification overload as concerns. The lesson is to keep location use transparent and promotions relevant/controlled; it does not establish that LOCENTRA's notifications are optimal. [Paper](https://doi.org/10.1504/IJTMKT.2022.10047566)
8. Google Maps is a broad place search, map and directions product. Yelp emphasizes local-business discovery with user reviews/ratings. Google Business Profile lets a business manage its presentation across Google Search/Maps. Matterport focuses on 3D digital twins/immersive space tours. Each is a comparator for a different Locentra feature.
9. Google Maps overlaps in nearby place search, map display and routes. LOCENTRA narrows the use case to participating merchants' product listings and store-supplied availability/price, with owner inventory tools; it is not a general map catalogue. [Maps features](https://support.google.com/maps/answer/144349?co=GENIE.Platform%3DAndroid)
10. Yelp emphasizes business discovery supported by consumer reviews and ratings; LOCENTRA's core data is store/product listings, not a review community. [Yelp Trust & Safety report](https://trust.yelp.com/wp-content/uploads/2021/02/Yelp-Trust-and-Safety-Report-2020.pdf)
11. Google Business Profile is a business-owned/managed listing for Google's Search and Maps. LOCENTRA is a separate participating-store catalog with inventory/listing workflows inside its own app. [Google Business Profile](https://support.google.com/business/answer/7039811?hl=en)
12. Both Matterport and LOCENTRA let people inspect a space remotely. Matterport produces richer 3D digital twins and space tools; LOCENTRA's scope is a store-created 360° panorama tour with connected viewpoints, not measurement-grade 3D scanning or floor-plan navigation. [Matterport digital twins](https://matterport.com/learn/digital-twin)
13. Check the paper publisher/DOI or author copy and official product documentation, then compare those claims with the current build. Do not rely on a secondary summary alone or cite a paper title/authors you have not checked.
14. The review is limited by its selection, date, and language. It can identify a need in the team's target context, but it cannot establish global novelty or prove no competing app has the same features.
15. Compare a local online marketplace or social-commerce channel used by the target community, such as Facebook Marketplace, if it is in the team's market scan. Verify its current local features; compare coverage, product-level availability, merchant verification, and map/navigation rather than assuming it matches LOCENTRA.

## 15. Risks, failures, and scenario questions

1. They can browse, search and select a manual area; the app explains that GPS-centered features need permission. It should not repeatedly block them with a permission prompt.
2. New nearby results/search/routes may fail or become stale; the app shows a connection/error state and retry. It must not represent cached/stale inventory as guaranteed current.
3. The owner submits a corrected pin/details; the authorized backend validates ownership and records the change. Admin review/report can be used for disputed or suspicious corrections.
4. Backend grant check rejects the operation (403/permission denied) and leaves inventory unchanged. Client-side hidden controls are only a usability layer.
5. The next protected request should fail because the Worker rechecks current grants. Ask the staff user to refresh/re-authenticate if an already-open UI still shows stale controls.
6. Client rejects it before a reservation with an 8 MiB file-size message; the gateway independently limits the upload. Panorama files have a separate 50 MiB limit.
7. The gateway rejects the bytes and the app reports that the image could not be uploaded/verified. It remains unlinked and must not be publicly displayed; cleanup/reconciliation handles any partial object/reservation.
8. Finalization must leave the asset unlinked/private and reservation/accounting pending or failed, not mark a public link ready. Retry finalization or run authorized reconciliation/cleanup before publication.
9. The trusted API Worker rejects reservation based on the transactional quota ledger and returns a storage-full/temporarily-unavailable error. The UI suggests removing unused media/contacting an admin where appropriate.
10. It remains rejected/unapproved and is hidden from customer discovery. The status and reason are retained for owner/admin review; dependent listings/public assets should not be published.
11. Admin disables publication/access first, then reviews and removes/replaces the image or tour. Preserve an audit record and follow the privacy/incident policy.
12. Show a Mapbox configuration/network/no-route error and allow retry or viewing the store pin/details. Do not draw an invented route.
13. Active customer selectors check approval and start/end time, so expired offer is omitted even if its document remains stored.
14. The repository/API returns an error or skips malformed catalog rows; the screen should show a retryable error/partial state and avoid crashing. Report the data issue for repair.
15. Revoke/disable the admin identity, rotate affected backend secrets/capabilities, inspect audit/Worker logs, disable high-risk actions, and investigate. Separate admin access and backups limit impact; the actual incident plan must be approved.
16. Treat it as a potential privacy incident: acknowledge/report it, restrict the affected record or media, verify the access-control path and logs, contain unauthorized access, preserve evidence, notify the responsible administrator/affected user under policy, and fix/retest the authorization issue.
17. Yes. The AI output is a suggestion subject to schema/allowlist validation; the owner can reject it and manually encode the product. AI must not create confirmed stock, price, brand or model without owner confirmation.

## 16. Questions about project-document readiness

1. The current repository does not contain the manuscript or a formal SDLC statement. Confirm the model and add the process description to the manuscript based on actual dated activities.
2. The actual Gantt/WBS file is absent here. Use the team's approved chart and compare planned dates to actual completion records; do not substitute the development-plan roadmap.
3. Repo evidence includes Flutter 3.47.1, Java 17, Android Build Tools 36.0.0, Node.js 22+ for Workers, Wrangler 4.162.x, and the dependency versions in lockfiles. Service configuration must be checked in Firebase/Cloudflare/Mapbox consoles at defense time.
4. Recorded test device is Infinix X6873 Android 16/API 36/arm64; the Pixel 9 API 35 was an emulator. Minimum development-PC specifications are not in the repo.
5. No submitted prototype screenshot set was present. Identify each slide screenshot by build/date and replace old mockups with a current-build capture.
6. Annex B was not in the repository. Complete actual-result and Pass/Fail from test evidence; do not fill it from expected behavior or a feature list.
7. Team meeting schedule, communication channels, and role records are absent. State them from minutes/chat/task board, or say no formal record was maintained and correct the project documentation.
8. No: present only features visible in the current build and backed by tests. Mark incomplete items as partial/planned/unavailable—especially full indoor navigation, booking, checkout/payment/delivery, guaranteed live inventory, and unverified push messaging.
9. Compare every diagram against current app routes, Worker routes, Firestore rules/indexes, R2 flow, and test artifacts. Update stale Cloud Functions/Google Cloud items where the Worker/Mapbox stack is the current architecture.
10. Yes. State plainly that the system is a discovery/listing tool. Online ordering, payment, delivery and real-time guaranteed inventory sync are not implemented claims.

## 17. Gantt chart and schedule

1. **Confirm from the actual chart.** The attachment's questions indicate weekly headings ending November 30 and WBS task dates extending to December 4; give the chart's exact displayed period and explain whether headings are week starts or ends.
2. The chart's legend and team update history are not available. Say whether it is baseline or actual only after checking its title, legend, and dated revisions. If it only contains planned bars, do not call it actual progress.
3. Project start and planned finish dates are not recorded in this repository. Read them directly from the approved Gantt/WBS.
4. If the last heading is November 30 but a task ends December 4, explain that its final workdays continue into the next week and add the missing week/date to avoid ambiguity. Confirm dates against the actual chart.
5. Estimates should be based on task decomposition, team capacity, dependencies, integration/testing effort, and prior experience. Give the team's actual estimation method, not a retrospective invention.
6. Black bars usually depict scheduled task intervals only if that is what the chart legend says. Check the legend; they do not automatically mean actual completion or 100% progress.
7. The WBS/Gantt file is absent, so specific overlap tasks are unknown. Explain parallel work only for independent deliverables and identify how integration ownership/dependencies were coordinated.
8. No critical path is recorded in the repository. Determine it from predecessor links and durations; likely integration, backend/media, and final testing are dependency-heavy, but do not label those the team's actual critical path without calculation.
9. Milestone names/dates are unavailable here. Use accepted deliverables and objective acceptance criteria from the actual chart/minutes to prove each milestone.
10. No version history of the team schedule is present. Say it was updated only if chart revisions or dated meeting records show it.
11. The repository has no verified planned-versus-actual task comparison. Name delayed work and cause only from team records.
12. Likewise, no early-completion evidence is present. Give a task/date only if the WBS has actual completion dates.
13. Explain the real task estimates from team capacity and complexity; do not reverse-engineer duration from a black bar.
14. The WBS's all-100% values need acceptance evidence, not code existence. Cite test pass, reviewed artifact, or demo, and revise unsupported percentages.
15. The attachment flags all activities at 100%. Answer with the WBS update date and evidence from the team's records. If no evidence/date exists, acknowledge the values were not adequately tracked and correct them.
16. The question bank suggests the plan includes research, diagrams, implementation and documentation. Verify testing, evaluation and revision have explicit tasks; add them if missing rather than implying they are included in generic optimization.
17. Testing is partly documented in repository test reports, but its task placement in the chart is unknown. Show separate test planning/execution, bug-fix, security, and regression activities if the schedule is revised.
18. Deployment/release, backup setup and training are not proven schedule tasks in this workspace. If they were out of scope, say so; if they were promised, add explicit owner, duration and acceptance evidence.
19. Add a new iteration with requirements refinement, backlog prioritization, implementation, integration/security testing, user evaluation, documentation, and release gates. Estimate from actual team availability.
20. Planned completion is the baseline date; actual completion is when acceptance criteria passed. Keep both dates and explain variances rather than changing the baseline silently.

## 18. Work breakdown structure, dependencies, and responsibilities

1. The WBS decomposes project deliverables into assignable tasks; the Gantt places those tasks on a timeline. It supports effort estimates, ownership, dependencies and progress checks.
2. Explain the chart's top-level work areas and child IDs from its legend/table. That WBS is absent from the repository, so confirm the exact hierarchy before reciting it.
3. Those categories reflect user experience, merchant workflow, backend, admin and quality deliverables. Confirm that the actual chart uses those names and that each contains acceptance criteria.
4. The submitted-bank prompt names Charty Digal, Dexter Tagbas and Harold Pata in the assignment table; specific tasks/support roles are not available here. Read the table exactly and describe actual contributions, not inferred code ownership.
5. **Do not invent Romalyn Cubao's contribution.** The question identifies a mismatch: four names in the project reference but only three in WBS assignments. Confirm her actual tasks with her and the team, then correct the WBS/manuscript or explain the omission honestly.
6. No peer-review record is present. Cite actual pull requests, test assignments, review sheets, or demo feedback if they exist; otherwise describe cross-review as a process improvement, not past fact.
7. Reassign a task with an explicit owner/support member and acceptance criteria; keep the team informed and update the board/WBS so responsibility is not lost.
8. Maintain one task owner, a shared board, task IDs, dependencies, status, and a short acceptance condition. Review the board regularly and split oversized tasks.
9. A dependency is a prerequisite task that must finish before another can be accepted. It should name a different predecessor task ID that actually produces required input.
10. A task cannot normally be its own predecessor; repeated self-ID entries are likely data-entry errors or a column-copy issue. Confirm with the original author and correct them.
11. The corrected ID sequence cannot be stated without the real WBS IDs. At the deliverable level use requirements → UX/data design → Flutter/backend interface → integration → functional/security testing → fixes/regression → documentation/demo.
12. Agree API/data contracts early, stub or emulator-test parallel work, then integrate client, Auth/Firestore, Workers, Mapbox and R2 behind feature flags/environment config. Avoid connecting a debug build to production services.
13. Yes, if independent subtasks can proceed on agreed interfaces (e.g. UI mock while API contract is defined). Mark partial progress and avoid claiming dependent integration is complete before its prerequisite.
14. The missing WBS prevents a reliable missing-ID audit. Check for requirements, data model, security, service setup, integration, test design/execution, defect/retest, backup/recovery, release, documentation and demo tasks.
15. Estimate effort, name an owner/support, sequence dependencies, define a completion test, and check evidence at each review. Percent complete should reflect accepted work, not elapsed time.

## 19. Differences between the schedule and the LOCENTRA system reference

1. Booking is not part of the implemented LOCENTRA discovery workflow. The WBS booking items appear to be leftover, proposed, or from an earlier scope; identify which from revision history and mark them accordingly.
2. There is no cart, checkout, payment, order fulfillment, or delivery flow in the current app. Therefore a booking task cannot be presented as an implemented ordering service without working screens, backend records and tests.
3. The current system vocabulary is local stores, products, store listings, store owners, staff, customers, and administrators. Use “service provider/search” only if explaining a legacy plan term.
4. It helps customers discover nearby stores and product listings; it does not manage customer bookings with providers.
5. Provider messaging is not an implemented workflow in the source examined. There are feedback/report routes, but those are not real-time customer-owner messaging.
6. The app has opt-in in-app notification state for some store/inventory/promotion updates, but a cloud push notification service was not verified. Do not claim a complete remote push system.
7. Price is a field on a store-specific product listing (price plus unit); promotions are time-bound offers with approval status and optional sponsored placement. They are different data/workflows.
8. Store application submission creates a pending request; administrator review approves/rejects it and establishes authorized store ownership. Explain that workflow rather than generic provider registration.
9. Tours use connected 360° viewpoints. There is no demonstrated room/floor selection, indoor positioning, AR arrows, or building-level navigation.
10. The current system demonstrates connected panoramas/viewpoints and a 360° viewer, not indoor floor navigation. Describe only the number/type of viewpoints shown in the build.
11. Current architecture notes identify Mapbox, Cloudflare Workers and R2. Firebase Auth/Firestore remain in use. Google Cloud APIs/Cloud Functions are not the primary current migration target; a legacy Functions fallback/source remains and must be labeled legacy if shown.
12. They appear to be legacy/planned schedule entries if the current reference uses the Worker/Mapbox architecture. Confirm their source, then edit the chart/manuscript/diagram so one stack is named consistently.
13. Admin functions include store/promotion review, reports and storage administration; the repository does not support claiming admin ad banners or generic ad-management tools. Sponsored offers are an owner request approved by admin.
14. Feedback and report submission exist; customer-support case management and user-data analytics are not documented as complete. Firebase Analytics is present for app-start analytics, but do not claim product analytics dashboard unless built/configured.
15. A schedule item is reflected in the current system only if a screen/route/data model and test/demo support it. Cite concrete artifacts for store applications, search, listings, promotions, maps/routes, tours and media workflows.
16. The current code includes media reservation, scoped gateway validation, R2 finalization and quota accounting. These should be added to WBS/diagrams if omitted, with backend, integration, security and failure-path tests.
17. Reconcile using an implementation feature matrix and revision review with the team: compare every feature/technology in schedule, WBS, architecture, use cases, test suite and live build; update scope labels together.
18. For implementation claims, current source plus the latest build/test report is the evidence source. The approved project scope/manuscript remains the academic authority and must be amended to match, not silently replaced by code.
19. Show a feature only when it is present and demonstrable; otherwise call it planned/out of scope. Add a trace from feature to screen, backend route/data, and executed test.
20. Remove/label booking, messaging, unimplemented notifications, ad banners, analytics dashboards, and indoor navigation; replace Functions/GCP references with the actual Worker/Mapbox/Firebase stack where applicable; add media workflow; correct WBS IDs, roles and percentages; update Annex B and diagrams from evidence.

## 20. Project monitoring, quality, and risk management

1. Monitoring practice is not documented in the current repository. Describe actual weekly/daily checks and compare completed acceptance evidence to planned dates from minutes or board history.
2. The person who edited the chart is not recorded here. Name the actual schedule owner and update cadence from team records.
3. Mark a task complete only when its deliverable meets acceptance criteria and has review/test evidence. “Code written” alone is not sufficient for an integration or quality task.
4. Run its required functional test, review expected/actual behavior, and obtain another member's acceptance or demo if that was the agreed process. Retest after fixes.
5. It should cover triaged defects, fixes, performance/usability polish, regression checks and integration cleanup. Provide actual issue IDs/changes from the team's log; the activity title alone is not evidence.
6. The chart details are absent. If quality has only one generic task, it hides test planning, execution, security, user evaluation and regression; split those tasks in the revision.
7. Keep defect description, severity, reproduction steps, owner, fix commit, and retest result in an issue log. No full team issue log was found in this workspace.
8. Main risks are cloud/vendor outage or configuration drift, permission/GPS denial, stale merchant data, media rejection/finalization mismatch, privacy leak, quota exhaustion, Android performance, and schedule integration delays. Assign mitigation and owner in the risk log.
9. Isolate integration with emulator/stubs and feature flags, resolve blocked interfaces early, re-sequence independent work, and reduce lower-priority scope before cutting security or regression testing.
10. Prioritize core customer search and trustworthy data, role/security enforcement, merchant listing workflows, and essential map/media paths. Keep non-core booking, ads, messaging, and advanced indoor navigation out unless scope is formally changed.
11. A compressed schedule can reduce security testing if no explicit time is reserved. The WBS should give authorization, upload-abuse, privacy, and recovery tests a named task/owner and protected time.
12. Allocate a dedicated integration window with stable API schemas, isolated Firebase project/emulators, local Worker/R2 fixtures, and scripted end-to-end cases; track each external service's configuration separately.
13. Use change logs/commits, test reports and user feedback to identify changes. Cite actual before/after examples; do not claim feedback caused a change unless the trace exists.
14. Record removal as a scope change with reason, approval, affected requirements/diagrams/tests and revised timeline; communicate it in the presentation and mark the feature out of scope.
15. For next time: baseline scope, use correct non-self dependencies, include integration/security time, update planned and actual dates, set evidence-based completion criteria, and reconcile documents at every milestone.

## Highest-priority questions to rehearse aloud

These repeat questions above. Use the short answer here for oral practice; the detailed version is in the referenced section.

1. LOCENTRA helps customers discover nearby participating stores and their supplied product listings; customers benefit from discovery, merchants from visibility and inventory controls. (Sections 1.1–1.9.)
2. Customer discovers; owner manages their store; staff act only within per-store grants; admin reviews and moderates. (Sections 2.1–2.4 and 3.1.)
3. Nearby results use a selected/current coordinate and radius. If permission is denied, users can select an area manually; GPS follow is unavailable. (Sections 4.1–4.3, 5.7–5.12.)
4. Product search shows participating listings and filters; maps/routes use Mapbox; tours are connected 360° viewpoints; promotions require approval and valid dates. (Sections 4–6.)
5. Flutter implements Android UI; Firebase handles Auth/Firestore; Cloudflare Workers protect backend/media operations and R2 stores media; Mapbox supplies maps/routes. (Section 7.)
6. The client is untrusted, so the Worker checks identity, App Check, role/grant, input, quota and publication before protected writes or media access. (Sections 7.13 and 10.23–10.24.)
7. App validates → API reserves/checks permissions and quota → gateway verifies scoped token and bytes → R2 stores → API finalizes actual size/hash/accounting. Regular photos max 8 MiB; panoramas max 50 MiB. (Section 9.)
8. Owner access follows store ownership; staff have per-store inventory/promotions/location grants; admin has moderation functions. Trusted backend checks each protected request. (Sections 3.1, 10.3.)
9. Core entities are users, stores, products, listings, promotions, tours/nodes, media/reservations, staff grants, vendor sessions, reports, audits and quota records. (Section 8.2.)
10. Testing used Flutter and Worker suites, Firebase emulators, local R2 simulation, and limited Android-device workflows. Current CI status must be checked; the screenshot shared showed one failing filter-reset test. (Section 11.)
11. The review suggests a focused gap in small-store product discovery. LOCENTRA differs by tying participating stores' listings and merchant management to nearby search; Google Maps, Yelp, Business Profile and Matterport emphasize broader maps, reviews, business profiles and 3D tours, respectively. (Section 14.)
12. Limits include participating-store coverage, merchant data freshness, Android focus, internet/third-party dependencies, and incomplete live-service/device verification. (Sections 2.5–2.17 and 11.)
13. The repository supports an iterative/incremental description, but the team's declared SDLC is not documented here. Confirm it from the manuscript/minutes before claiming a formal model. (Section 12.1.)
14. Risks include account/role abuse, cross-store access, location/media exposure, upload replay and quota abuse; mitigations are server-side grants, App Check, scoped capabilities, private media and audit/reconciliation. (Section 10.)
15. Claim only features shown in the current build and backed by a test. Booking, checkout/payment/delivery, guaranteed live inventory, full indoor navigation, and full push messaging should not be claimed. (Sections 2, 16 and 19.)

## Additional Gantt/WBS questions to prioritize

1. Different features/technologies likely reflect an outdated schedule; reconcile all documents against current source and latest test/deployment records. (Sections 16 and 19.)
2. Booking, provider messaging, admin banners, analytics dashboards and indoor navigation are not confirmed implemented; describe each as planned or out of scope unless the current build proves otherwise. (Section 19.)
3. A predecessor should be a different prerequisite task ID. A self-reference is likely an error; correct it from the dependency graph. (Section 18.9–18.11.)
4. 100% progress needs a dated WBS update and acceptance evidence for every task; otherwise revise the percentages. (Section 17.14–17.15.)
5. The repository cannot establish Romalyn Cubao's role. Confirm with the team and correct the assignment table rather than guessing. (Section 18.5.)
6. Current architecture notes identify Firebase Auth/Firestore, Mapbox, Cloudflare Workers and R2. Legacy Functions remain in source; Google Cloud APIs/Functions should not be called the deployed stack without current evidence. (Sections 7 and 19.11–19.12.)
7. Completion means acceptance criteria passed and evidence recorded, especially for tests and optimization. (Sections 17.14–17.18 and 20.3–20.6.)
8. Revise Gantt, WBS, system reference, architecture, use cases and Annex B together using an implementation matrix; mark planned/out-of-scope features explicitly. (Sections 16 and 19.17–19.20.)

