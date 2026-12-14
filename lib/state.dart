import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'firebase/bootstrap.dart';
import 'firebase/gateway.dart';
import 'firebase/product_ai.dart';
import 'models.dart';
import 'repositories.dart';
import 'services/directions_service.dart';

const defaultCenterLat = 12.8797; // Philippines geographic center
const defaultCenterLng = 121.7740;
const radiiKm = [1.0, 3.0, 5.0, 10.0];

enum AuthProfileStatus { signedOut, loading, loaded, unavailable, failed }

class AppState extends ChangeNotifier {
  AppState({DirectionsService? directionsService})
    : directions = directionsService ?? DirectionsService();

  final api = LocentraGateway();
  late final authRepo = AuthRepository(api);
  late final catalogRepo = CatalogRepository(api);
  final DirectionsService directions;

  // [apiOnline] is true after Firebase initializes.
  bool apiOnline = false;
  AuthProfileStatus authProfileStatus = AuthProfileStatus.signedOut;
  String? authProfileError;
  int _authProfileGeneration = 0;
  Future<void>? _bootstrapOperation;
  String? catalogLoadError;
  bool writeBusy = false;
  ApiException? lastApiError;
  String connectionNote = 'Connecting to Firebase…';

  final users = <UserAccount>[];
  final stores = <Store>[];
  final products = <CatalogProduct>[];
  final listings = <StoreListing>[];
  final promotions = <Promotion>[];
  final tours = <StoreTour>[];
  final reports = <ReportItem>[];
  final feedback = <PilotFeedback>[];
  final favoriteStoreIds = <int>{};
  final favoriteProductIds = <int>{};
  final stockChanges = <int, List<StockChange>>{};
  final auditLogs = <AuditEntry>[];
  final notifications = <AppNotification>[];
  bool notificationsEnabled = false;
  bool notificationPermissionDecided = false;
  int _nextNotificationId = 1;

  UserAccount? currentUser;
  bool locationAllowed = false;
  bool followMyLocation = false;
  double searchLat = defaultCenterLat;
  double searchLng = defaultCenterLng;
  double? deviceLat;
  double? deviceLng;
  String searchAreaLabel = 'Philippines';
  String locationNote =
      'Foreground location is off. Pick an area on the map or allow location when you open Map.';
  double radiusKm = 3;
  bool darkMode = false;
  bool distanceInMiles = false;
  DateTime? _lastCatalogRefreshAt;
  DateTime? _lastVendorPingAt;
  double? _lastCatalogLat;
  double? _lastCatalogLng;
  StreamSubscription<Position>? _positionSub;
  Timer? _radiusDebounce;
  int _locationHolders = 0;
  final vendorSessions = <int, VendorSession>{};
  RoutePreview? lastRoute;
  StoreType? typeFilter;
  Availability? availabilityFilter;
  String? categoryFilter;
  double? minPriceFilter;
  double? maxPriceFilter;
  String minPriceDraft = '';
  String maxPriceDraft = '';
  String priceFilterError = '';
  String searchAttributeKey = '';
  String searchAttributeValue = '';
  bool aiSearchInterpreting = false;
  String aiSearchNote = '';
  String? _aiIntentForQuery;
  Map<String, String> _aiSearchIntent = const {};
  String searchDraft = '';
  SearchSort searchSort = SearchSort.relevance;
  List<SearchHit>? remoteSearchHits;
  bool searchBusy = false;
  bool _catalogSnapshotInitialized = false;

  int get unreadNotificationCount =>
      notifications.where((item) => !item.read).length;

  void setNotificationPermission(bool enabled) {
    notificationPermissionDecided = true;
    notificationsEnabled = enabled;
    if (!enabled) notifications.clear();
    notifyListeners();
  }

  void addNotification({
    required String title,
    required String body,
    String kind = 'general',
  }) {
    if (!notificationsEnabled) return;
    if (notifications.any((item) => item.title == title && item.body == body)) {
      return;
    }
    notifications.insert(
      0,
      AppNotification(
        id: _nextNotificationId++,
        title: title,
        body: body,
        createdAt: DateTime.now(),
        kind: kind,
      ),
    );
    if (notifications.length > 100) notifications.removeLast();
    notifyListeners();
  }

  void markNotificationRead(AppNotification notification) {
    if (notification.read) return;
    notification.read = true;
    notifyListeners();
  }

  void markAllNotificationsRead() {
    var changed = false;
    for (final notification in notifications) {
      if (!notification.read) {
        notification.read = true;
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  String searchNote = '';
  String lastSearchQuery = '';
  int searchPage = 1;
  int searchLastPage = 1;
  int searchTotal = 0;
  String? searchNextCursor;
  bool searchResultsTruncated = false;
  int _searchGeneration = 0;
  int _recognitionGeneration = 0;

  void cancelSearch() => _searchGeneration++;

  void cancelRecognition() => _recognitionGeneration++;

  void _beginWrite() {
    writeBusy = true;
    notifyListeners();
  }

  void _endWrite() {
    writeBusy = false;
    notifyListeners();
  }

  int _nextProduct = 30;

  bool get signedIn => currentUser != null || (apiOnline && api.token != null);
  bool get profileVerified =>
      currentUser != null && authProfileStatus == AuthProfileStatus.loaded;
  AppRole get role => currentUser?.role ?? AppRole.customer;

  List<Store> managedStores() {
    final user = currentUser;
    if (user == null) return [];
    return stores.where((store) {
      if (store.status != StoreStatus.approved) return false;
      if (store.ownerId == user.id) return true;
      if (user.ownedStoreIds.contains(store.id) ||
          user.memberStoreIds.contains(store.id)) {
        return true;
      }
      return false;
    }).toList();
  }

  List<Store> storeApplications() {
    final user = currentUser;
    if (user == null || user.role != AppRole.owner) return [];
    return stores
        .where(
          (store) =>
              store.ownerId == user.id && store.status != StoreStatus.approved,
        )
        .toList();
  }

  Store? ownedStore() {
    final user = currentUser;
    if (user == null) return null;
    final managed = managedStores();
    if (managed.isNotEmpty) return managed.first;
    if (user.role == AppRole.staff) {
      return stores
          .where((s) => s.id == 1 && s.status == StoreStatus.approved)
          .firstOrNull;
    }
    return null;
  }

  Future<void> bootstrap() {
    return _bootstrapOperation ??= _bootstrap();
  }

  Future<void> _bootstrap() async {
    unawaited(_loadDisplayPreferences());
    // Initialise Firebase (reads firebase_options.dart).
    bool firebaseReady;
    try {
      firebaseReady = await initLocentraFirebase();
    } catch (error, stack) {
      debugPrint('Firebase bootstrap failed: $error\n$stack');
      apiOnline = false;
      catalogLoadError = '$error';
      authProfileError = 'No internet connection.';
      connectionNote = 'No internet connection.';
      notifyListeners();
      return;
    }

    if (firebaseReady) {
      apiOnline = true;
      _clearLocalData();
      try {
        final data = await catalogRepo.catalog();
        _applyCatalog(data);
        catalogLoadError = null;
        connectionNote = 'Connected';
        // Restore session from Firebase Auth persisted state if available.
        if (api.token != null) {
          try {
            authProfileStatus = AuthProfileStatus.loading;
            authProfileError = null;
            await _hydrateSession();
          } catch (error) {
            _recordProfileFailure(error);
            currentUser = null;
          }
        }
      } catch (e) {
        // Stay empty when Firebase is unavailable; never restore bundled data.
        catalogLoadError = '$e';
        connectionNote = 'No internet connection.';
      }
    } else {
      apiOnline = false;
      authProfileError = 'No internet connection.';
      connectionNote = 'No internet connection.';
    }
    notifyListeners();
  }

  Future<void> _loadDisplayPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    darkMode = prefs.getBool('dark_mode') ?? false;
    radiusKm = (prefs.getDouble('nearby_radius_km') ?? radiusKm).clamp(
      0.5,
      25.0,
    );
    distanceInMiles = prefs.getBool('distance_in_miles') ?? false;
    notifyListeners();
  }

  void setDarkMode(bool enabled) {
    darkMode = enabled;
    notifyListeners();
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setBool('dark_mode', enabled),
      ),
    );
  }

  void setDistanceUnit(bool miles) {
    distanceInMiles = miles;
    notifyListeners();
    unawaited(
      SharedPreferences.getInstance().then(
        (prefs) => prefs.setBool('distance_in_miles', miles),
      ),
    );
  }

  void _clearLocalData() {
    users.clear();
    stores.clear();
    products.clear();
    listings.clear();
    promotions.clear();
    tours.clear();
    reports.clear();
    feedback.clear();
    favoriteStoreIds.clear();
    favoriteProductIds.clear();
    stockChanges.clear();
    auditLogs.clear();
    notifications.clear();
    _catalogSnapshotInitialized = false;
    notificationsEnabled = false;
    notificationPermissionDecided = false;
    _nextNotificationId = 1;
    vendorSessions.clear();
    currentUser = null;
    authProfileStatus = AuthProfileStatus.signedOut;
    authProfileError = null;
    remoteSearchHits = null;
  }

  Future<void> _hydrateSession() async {
    final generation = ++_authProfileGeneration;
    final expectedUid = api.token;
    if (expectedUid == null) {
      _clearAuthenticatedProfile();
      return;
    }
    authProfileStatus = AuthProfileStatus.loading;
    authProfileError = null;
    currentUser = null;
    notifyListeners();
    final me = await authRepo.me();
    if (generation != _authProfileGeneration || api.token != expectedUid) {
      return;
    }
    final profile = userFromJson(Map<String, dynamic>.from(me['user'] as Map));
    if (api.token != expectedUid) return;
    currentUser = profile;
    authProfileStatus = AuthProfileStatus.loaded;
    authProfileError = null;
    for (final row in (me['stores'] as List? ?? [])) {
      final store = storeFromJson(Map<String, dynamic>.from(row as Map));
      stores.removeWhere((item) => item.id == store.id);
      stores.add(store);
    }
    if (currentUser?.role == AppRole.owner) {
      for (final store in stores.where(
        (item) => item.ownerId == currentUser!.id,
      )) {
        await loadStoreStaff(store.id);
      }
    }
    try {
      final favs = await api.get('/favorites');
      if (favs is List) {
        favoriteStoreIds.clear();
        favoriteProductIds.clear();
        for (final row in favs) {
          final map = Map<String, dynamic>.from(row as Map);
          final id =
              map['favoritable_id'] as int? ?? map['favoritableId'] as int?;
          final type = map['favoritable_type'] as String? ?? '';
          if (id == null) continue;
          if (type == 'store') favoriteStoreIds.add(id);
          if (type == 'product') favoriteProductIds.add(id);
        }
      }
    } catch (_) {}
    if (role == AppRole.admin) {
      unawaited(loadAudit());
    }
    notifyListeners();
  }

  void _recordProfileFailure(Object error) {
    currentUser = null;
    authProfileStatus =
        error is ApiException && error.status == 404
            ? AuthProfileStatus.unavailable
            : AuthProfileStatus.failed;
    authProfileError = shortErrorMessage(
      error,
      fallback: 'Could not verify your account.',
    );
    debugPrint(
      '[profile-state] status=${authProfileStatus.name} '
      'errorType=${error.runtimeType}',
    );
    notifyListeners();
  }

  void _clearAuthenticatedProfile() {
    _authProfileGeneration++;
    currentUser = null;
    authProfileStatus = AuthProfileStatus.signedOut;
    authProfileError = null;
    users.clear();
    favoriteStoreIds.clear();
    favoriteProductIds.clear();
    notifyListeners();
  }

  Future<void> retryProfileLoad() async {
    if (!apiOnline || api.token == null) {
      _clearAuthenticatedProfile();
      return;
    }
    try {
      await _hydrateSession();
    } catch (error) {
      _recordProfileFailure(error);
    }
  }

  void _hydrateSupplementalProfileData(int generation) {
    unawaited(() async {
      final profile = currentUser;
      if (profile == null || generation != _authProfileGeneration) return;
      if (profile.role == AppRole.owner) {
        for (final store in managedStores()) {
          if (generation != _authProfileGeneration) return;
          await loadStoreStaff(store.id);
        }
      }
      try {
        final favs = await api.get('/favorites');
        if (generation != _authProfileGeneration || favs is! List) return;
        favoriteStoreIds.clear();
        favoriteProductIds.clear();
        for (final row in favs) {
          final map = Map<String, dynamic>.from(row as Map);
          final id =
              map['favoritable_id'] as int? ?? map['favoritableId'] as int?;
          final type = map['favoritable_type'] as String? ?? '';
          if (id == null) continue;
          if (type == 'store') favoriteStoreIds.add(id);
          if (type == 'product') favoriteProductIds.add(id);
        }
      } catch (error) {
        debugPrint(
          '[profile-state] supplemental favorites unavailable: $error',
        );
      }
      if (profile.role == AppRole.admin &&
          generation == _authProfileGeneration) {
        unawaited(loadAudit());
      }
      if (generation == _authProfileGeneration) notifyListeners();
    }());
  }

  Future<void> loadAudit() async {
    if (!apiOnline || role != AppRole.admin) return;
    try {
      final rows = await api.get('/admin/audit');
      if (rows is! List) return;
      auditLogs
        ..clear()
        ..addAll([
          for (final value in rows)
            if (value is Map)
              AuditEntry(
                id: (value['id'] as num?)?.toInt() ?? 0,
                action: value['action'] as String? ?? 'User activity',
                userId: (value['user_id'] as num?)?.toInt(),
                actorId:
                    value['actor_uid']?.toString() ??
                    value['actorUid']?.toString(),
                createdAt: DateTime.tryParse(
                  value['created_at']?.toString() ?? '',
                ),
              ),
        ]);
      // Also refresh reports and feedback from Firestore for admin view.
      try {
        final reportRows = await api.get('/admin/reports') as List;
        reports
          ..clear()
          ..addAll(
            reportRows.map(
              (e) => ReportItem(
                id: (e as Map)['id'] as int? ?? 0,
                userId: e['user_id'] as int? ?? 0,
                target: e['target'] as String? ?? '',
                reason: e['reason'] as String? ?? '',
                resolved: e['resolved'] == true,
              ),
            ),
          );
      } catch (_) {}
      try {
        final feedbackRows = await api.get('/admin/feedback') as List;
        feedback
          ..clear()
          ..addAll(
            feedbackRows.map(
              (e) => PilotFeedback(
                id: (e as Map)['id'] as int? ?? 0,
                userId: e['user_id'] as int? ?? 0,
                topic: e['topic'] as String? ?? '',
                body: e['body'] as String? ?? '',
                area: e['area'] as String?,
              ),
            ),
          );
      } catch (_) {}
      notifyListeners();
    } catch (_) {}
  }

  Future<List<StockChange>> loadMovements(StoreListing listing) async {
    if (apiOnline && api.token != null) {
      try {
        final rows = await api.get('/store-products/${listing.id}/movements');
        if (rows is List) {
          final parsed = [
            for (final row in rows)
              StockChange(
                kind: (row as Map)['kind'] as String? ?? 'adjust',
                quantityDelta: (row['quantity_delta'] as num?)?.toInt() ?? 0,
                note: row['note'] as String? ?? '',
                at:
                    DateTime.tryParse(row['created_at'] as String? ?? '') ??
                    DateTime.now(),
              ),
          ];
          stockChanges[listing.id] = parsed;
          notifyListeners();
          return parsed;
        }
      } catch (_) {}
    }
    return stockChanges[listing.id] ?? const [];
  }

  void _recordMovement(
    StoreListing listing, {
    required String kind,
    required int delta,
    String note = '',
  }) {
    stockChanges.putIfAbsent(listing.id, () => []);
    stockChanges[listing.id]!.insert(
      0,
      StockChange(
        kind: kind,
        quantityDelta: delta,
        note: note,
        at: DateTime.now(),
      ),
    );
  }

  Future<void> refreshCatalog() async {
    if (!apiOnline) return;
    try {
      final data = await catalogRepo.catalog();
      final previousProductIds = products.map((item) => item.id).toSet();
      final previousListingIds = listings.map((item) => item.id).toSet();
      final previousPromotionIds = promotions.map((item) => item.id).toSet();
      final previousStoreIds = stores.map((item) => item.id).toSet();
      _applyCatalog(data);
      if (_catalogSnapshotInitialized && notificationsEnabled) {
        for (final product in products.where(
          (item) => !previousProductIds.contains(item.id),
        )) {
          addNotification(
            title: 'New product available',
            body: '${product.name} was added to Locentra.',
            kind: 'product',
          );
        }
        for (final listing in listings.where(
          (item) => !previousListingIds.contains(item.id),
        )) {
          final product = productById(listing.productId);
          final store = storeById(listing.storeId);
          addNotification(
            title: 'New store listing',
            body:
                '${product?.name ?? 'A product'} is now listed by ${store?.name ?? 'a local store'}.',
            kind: 'listing',
          );
        }
        for (final promotion in promotions.where(
          (item) => !previousPromotionIds.contains(item.id),
        )) {
          addNotification(
            title: 'New promotion',
            body: '${promotion.title} is now available.',
            kind: 'promotion',
          );
        }
        for (final store in stores.where(
          (item) => !previousStoreIds.contains(item.id),
        )) {
          addNotification(
            title: 'New store nearby',
            body: '${store.name} has joined Locentra.',
            kind: 'store',
          );
        }
      }
      _catalogSnapshotInitialized = true;
      catalogLoadError = null;
      connectionNote = 'Connected';
      notifyListeners();
    } catch (error) {
      catalogLoadError = '$error';
      connectionNote = 'No internet connection.';
      notifyListeners();
    }
  }

  Future<void> refreshNearby() async {
    if (!apiOnline) return;
    // Firebase catalog is the source of truth — use the full catalog
    // path which already returns location-aware store data.
    try {
      final query = {
        'lat': searchLat.toString(),
        'lng': searchLng.toString(),
        'radius_km': radiusKm.toString(),
      };
      final rows = await api.get('/stores/nearby', query);
      if (rows is! List) return;
      for (final row in rows) {
        final map = Map<String, dynamic>.from(row as Map);
        final incoming = storeFromJson(map);
        final existing = storeById(incoming.id);
        if (existing == null) {
          stores.add(incoming);
        } else {
          existing.lat = incoming.lat;
          existing.lng = incoming.lng;
          existing.locationMode = incoming.locationMode;
          existing.locationUpdatedAt = incoming.locationUpdatedAt;
        }
        final live = map['live_session'];
        final session = vendorSessionFromJson(
          live is Map ? Map<String, dynamic>.from(live) : null,
        );
        if (session != null) {
          vendorSessions[session.storeId] = session;
        } else {
          vendorSessions.remove(incoming.id);
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  void _applyCatalog(Map data) {
    final ownerId = currentUser?.id;
    final localApplications =
        ownerId == null
            ? <Store>[]
            : stores
                .where(
                  (store) =>
                      store.ownerId == ownerId &&
                      store.status != StoreStatus.approved,
                )
                .toList();
    final catalogStores = [
      ...((data['stores'] as List?) ?? []).map(
        (e) => storeFromJson(Map<String, dynamic>.from(e)),
      ),
    ];
    final catalogStoreIds = catalogStores.map((store) => store.id).toSet();
    stores
      ..clear()
      ..addAll(catalogStores)
      ..addAll(
        localApplications.where((store) => !catalogStoreIds.contains(store.id)),
      );
    vendorSessions.clear();
    for (final row in (data['stores'] as List? ?? [])) {
      final map = Map<String, dynamic>.from(row as Map);
      final session = vendorSessionFromJson(
        map['live_session'] is Map
            ? Map<String, dynamic>.from(map['live_session'] as Map)
            : null,
      );
      if (session != null) vendorSessions[session.storeId] = session;
    }
    products
      ..clear()
      ..addAll([
        ...((data['products'] as List?) ?? []).map(
          (e) => productFromJson(Map<String, dynamic>.from(e)),
        ),
      ]);
    listings
      ..clear()
      ..addAll([
        ...((data['listings'] as List?) ?? []).map(
          (e) => listingFromJson(Map<String, dynamic>.from(e)),
        ),
      ]);
    promotions
      ..clear()
      ..addAll([
        ...((data['promotions'] as List?) ?? []).map(
          (e) => promotionFromJson(Map<String, dynamic>.from(e)),
        ),
      ]);
    tours
      ..clear()
      ..addAll([
        ...((data['tours'] as List?) ?? []).map(
          (e) => tourFromJson(Map<String, dynamic>.from(e)),
        ),
      ]);
  }

  Future<ApiException?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    lastApiError = null;
    // The auth screen can be used while the initial catalog/bootstrap request
    // is still running. Wait for Firebase to exist before touching Firebase
    // Auth; otherwise FirebaseAuth.instance throws the misleading
    // "No Firebase App '[DEFAULT]'" error.
    await bootstrap();
    if (!apiOnline) {
      return ApiException(authProfileError ?? 'No internet connection.');
    }
    final generation = ++_authProfileGeneration;
    currentUser = null;
    authProfileStatus = AuthProfileStatus.loading;
    authProfileError = null;
    notifyListeners();
    try {
      final data = await authRepo.register(
        name: name,
        email: email,
        password: password,
      );
      if (data['verificationRequired'] == true) {
        authProfileStatus = AuthProfileStatus.signedOut;
        authProfileError = null;
        notifyListeners();
        return ApiException('Account created. Verify your email.');
      }
      // Firebase Auth manages the session — token is the UID.
      final profile = userFromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      );
      if (generation != _authProfileGeneration || api.token == null) {
        return ApiException('Sign-in changed while the profile was loading.');
      }
      currentUser = profile;
      authProfileStatus = AuthProfileStatus.loaded;
      authProfileError = null;
      _hydrateSupplementalProfileData(generation);
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      if (generation == _authProfileGeneration) _recordProfileFailure(error);
      lastApiError = error;
      notifyListeners();
      return error;
    } catch (error) {
      final mapped = ApiException('Could not verify your account.');
      if (generation == _authProfileGeneration) _recordProfileFailure(error);
      lastApiError = mapped;
      return mapped;
    }
  }

  Future<ApiException?> resetPassword(String email) async {
    await bootstrap();
    if (!apiOnline) {
      return ApiException(authProfileError ?? 'No internet connection.');
    }
    try {
      await authRepo.resetPassword(email: email.trim());
      return null;
    } on ApiException catch (error) {
      return error;
    }
  }

  Future<String?> changeInitialPassword(String password) async {
    try {
      await api.post('/auth/password-change', {'password': password});
      currentUser?.mustChangePassword = false;
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      return shortErrorMessage(error);
    } catch (_) {
      return 'Your password could not be changed. Please try again.';
    }
  }

  Future<String?> loginWithGoogle() async {
    await bootstrap();
    if (!apiOnline) {
      return authProfileError ?? 'No internet connection.';
    }
    final generation = ++_authProfileGeneration;
    currentUser = null;
    authProfileStatus = AuthProfileStatus.loading;
    authProfileError = null;
    notifyListeners();
    try {
      final data = await authRepo.googleSignIn();
      final profile = userFromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      );
      if (generation != _authProfileGeneration || api.token == null) {
        return 'Sign-in changed while the profile was loading. Please retry.';
      }
      currentUser = profile;
      authProfileStatus = AuthProfileStatus.loaded;
      authProfileError = null;
      _hydrateSupplementalProfileData(generation);
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      if (generation == _authProfileGeneration) _recordProfileFailure(error);
      return shortErrorMessage(error);
    } catch (error) {
      if (generation == _authProfileGeneration) _recordProfileFailure(error);
      return authProfileError ?? 'Google sign-in failed.';
    }
  }

  Future<String?> chooseInitialGoogleRole(AppRole role) async {
    final user = currentUser;
    if (!apiOnline || user == null) return 'Sign in again to choose your role.';
    if (!user.roleSelectionPending) {
      return 'Your account role has already been chosen.';
    }
    if (role != AppRole.customer && role != AppRole.owner) {
      return 'Choose Customer or Store owner.';
    }
    try {
      await api.post('/auth/role-selection', {'role': role.name});
      user.role = role;
      user.roleSelectionPending = false;
      notifyListeners();
      return null;
    } catch (error) {
      return shortErrorMessage(error);
    }
  }

  Future<String?> login(String email, String password) async {
    await bootstrap();
    if (!apiOnline) {
      return authProfileError ?? 'No internet connection.';
    }
    final generation = ++_authProfileGeneration;
    currentUser = null;
    authProfileStatus = AuthProfileStatus.loading;
    authProfileError = null;
    favoriteStoreIds.clear();
    favoriteProductIds.clear();
    notifyListeners();
    try {
      final data = await authRepo.login(email: email, password: password);
      final profile = userFromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      );
      if (generation != _authProfileGeneration || api.token == null) {
        return 'Sign-in changed while the profile was loading. Please retry.';
      }
      currentUser = profile;
      authProfileStatus = AuthProfileStatus.loaded;
      authProfileError = null;
      _hydrateSupplementalProfileData(generation);
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      if (generation == _authProfileGeneration) _recordProfileFailure(error);
      return shortErrorMessage(error);
    } catch (error) {
      if (generation == _authProfileGeneration) _recordProfileFailure(error);
      return authProfileError ?? 'Could not verify your account.';
    }
  }

  void logout() {
    // Firebase sign-out is handled inside the gateway's delete('/auth/logout').
    final hadFirebaseSession = apiOnline && api.token != null;
    _authProfileGeneration++;
    currentUser = null;
    authProfileStatus =
        hadFirebaseSession
            ? AuthProfileStatus.loading
            : AuthProfileStatus.signedOut;
    authProfileError = null;
    favoriteStoreIds.clear();
    favoriteProductIds.clear();
    if (apiOnline || api.token != null) {
      unawaited(
        api.delete('/auth/logout').whenComplete(() {
          authProfileStatus = AuthProfileStatus.signedOut;
          notifyListeners();
        }),
      );
    } else {
      authProfileStatus = AuthProfileStatus.signedOut;
    }
    followMyLocation = false;
    unawaited(stopLocationUpdates());
    notifyListeners();
  }

  Future<String?> deleteAccount() async {
    if (!apiOnline || api.token == null) {
      return 'No internet connection.';
    }
    try {
      await api.delete('/auth/account');
      await api.delete('/auth/logout');
      currentUser = null;
      followMyLocation = false;
      unawaited(stopLocationUpdates());
      notifyListeners();
      return null;
    } catch (error) {
      return shortErrorMessage(error);
    }
  }

  void useApproximateLocation() {
    locationAllowed = true;
    followMyLocation = false;
    searchLat = defaultCenterLat;
    searchLng = defaultCenterLng;
    deviceLat = defaultCenterLat;
    deviceLng = defaultCenterLng;
    searchAreaLabel = 'Approximate location';
    locationNote =
        'Using an approximate location. Allow precise GPS access to follow your position.';
    notifyListeners();
  }

  void denyLocation() {
    locationAllowed = false;
    followMyLocation = false;
    unawaited(stopLocationUpdates());
    locationNote =
        'Location permission is off. Choose a search area on the map.';
    notifyListeners();
  }

  void setManualCenter(double lat, double lng, String label) {
    followMyLocation = false;
    searchLat = lat;
    searchLng = lng;
    searchAreaLabel = label;
    locationNote = 'Using a manually selected search area.';
    notifyListeners();
    unawaited(refreshNearby());
  }

  void setFollowMyLocation(bool value) {
    followMyLocation = value;
    if (value && deviceLat != null && deviceLng != null) {
      searchLat = deviceLat!;
      searchLng = deviceLng!;
      searchAreaLabel = 'Following your location';
    }
    notifyListeners();
  }

  Future<void> requestForegroundLocation({
    bool startUpdates = false,
    bool autoFollow = false,
  }) async {
    try {
      final service = await Geolocator.isLocationServiceEnabled();
      if (!service) {
        locationAllowed = false;
        locationNote =
            'Device location is off. Turn it on, or pick an area manually.';
        notifyListeners();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        denyLocation();
        locationNote =
            permission == LocationPermission.deniedForever
                ? 'Location is blocked for this app. Use a manual search area.'
                : 'Location permission denied. Use a manual search area.';
        notifyListeners();
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      _applyDevicePosition(
        position.latitude,
        position.longitude,
        recenterSearch: true,
      );
      locationAllowed = true;
      locationNote =
          'Foreground location is on. Locentra does not request background tracking.';
      if (autoFollow) setFollowMyLocation(true);
      if (startUpdates) await startLocationUpdates();
      notifyListeners();
    } catch (_) {
      locationNote =
          'Could not read GPS on this device. Pick an area or use the approximate fix.';
      notifyListeners();
    }
  }

  Future<void> startLocationUpdates() async {
    await _positionSub?.cancel();
    if (!locationAllowed) return;
    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 8,
      ),
    ).listen((position) {
      _applyDevicePosition(
        position.latitude,
        position.longitude,
        recenterSearch: followMyLocation,
      );
    }, onError: (_) {});
  }

  Future<void> stopLocationUpdates() async {
    await _positionSub?.cancel();
    _positionSub = null;
  }

  bool get isWatchingLocation => _locationHolders > 0;

  void retainForegroundLocation() {
    _locationHolders++;
    if (_locationHolders == 1 && locationAllowed) {
      unawaited(startLocationUpdates());
    }
  }

  void releaseForegroundLocation() {
    if (_locationHolders == 0) return;
    _locationHolders--;
    if (_locationHolders == 0) {
      unawaited(stopLocationUpdates());
    }
  }

  @visibleForTesting
  void applyDevicePositionForTest(double lat, double lng) {
    locationAllowed = true;
    _applyDevicePosition(lat, lng, recenterSearch: false);
  }

  void _applyDevicePosition(
    double lat,
    double lng, {
    required bool recenterSearch,
  }) {
    deviceLat = lat;
    deviceLng = lng;
    if (recenterSearch) {
      searchLat = lat;
      searchLng = lng;
      searchAreaLabel = 'Current location';
    }
    final movedFar =
        _lastCatalogLat == null ||
        distanceKm(_lastCatalogLat!, _lastCatalogLng ?? lng, lat, lng) >= 0.15;
    final stale =
        _lastCatalogRefreshAt == null ||
        DateTime.now().difference(_lastCatalogRefreshAt!) >
            const Duration(seconds: 45);
    if (movedFar && stale) {
      _lastCatalogLat = lat;
      _lastCatalogLng = lng;
      _lastCatalogRefreshAt = DateTime.now();
      unawaited(refreshNearby());
    }
    _maybePingVendorSessions(lat, lng);
    notifyListeners();
  }

  void _maybePingVendorSessions(double lat, double lng) {
    if (currentUser == null) return;
    if (role != AppRole.owner && role != AppRole.staff) return;
    if (_lastVendorPingAt != null &&
        DateTime.now().difference(_lastVendorPingAt!) <
            const Duration(seconds: 15)) {
      return;
    }
    for (final store in managedStores()) {
      final session = vendorSessions[store.id];
      if (session == null || !session.isActive) continue;
      if (distanceKm(session.lat, session.lng, lat, lng) < 0.03) continue;
      _lastVendorPingAt = DateTime.now();
      unawaited(pingVendorSession(store, lat, lng));
    }
  }

  Future<RoutePreview> previewRoute({
    required double destLat,
    required double destLng,
  }) async {
    final originLat = deviceLat ?? searchLat;
    final originLng = deviceLng ?? searchLng;
    lastRoute = await directions.getDrivingRoute(
      originLat: originLat,
      originLng: originLng,
      destinationLat: destLat,
      destinationLng: destLng,
    );
    notifyListeners();
    return lastRoute!;
  }

  VendorSession? sessionFor(Store store) {
    final session = vendorSessions[store.id];
    if (session == null) return null;
    if (!session.isActive) {
      if (store.isMobile) store.locationMode = LocationMode.stale;
      return session.endedAt == null ? session : null;
    }
    return session;
  }

  bool canShareLiveLocation(Store store) {
    final user = currentUser;
    if (user == null) return false;
    if (user.role == AppRole.admin || store.ownerId == user.id) return true;
    return user.storeGrants[store.id]?.location == true;
  }

  bool canEditInventory(Store store) {
    final user = currentUser;
    if (user == null) return false;
    if (user.role == AppRole.admin || store.ownerId == user.id) return true;
    // Membership alone does not grant inventory access. The server is the
    // final authority, but the client must not expose inventory controls when
    // a store grant is missing.
    return user.storeGrants[store.id]?.inventory == true;
  }

  bool canManagePromotions(Store store) {
    final user = currentUser;
    if (user == null) return false;
    if (user.role == AppRole.admin || store.ownerId == user.id) return true;
    return user.storeGrants[store.id]?.promotions == true;
  }

  Future<void> startVendorSession(
    Store store, {
    double? lat,
    double? lng,
  }) async {
    if (!canShareLiveLocation(store)) return;
    final nextLat = lat ?? deviceLat ?? store.lat;
    final nextLng = lng ?? deviceLng ?? store.lng;
    final session = VendorSession(
      storeId: store.id,
      lat: nextLat,
      lng: nextLng,
      startedAt: DateTime.now(),
      lastUpdateAt: DateTime.now(),
      expiresAt: DateTime.now().add(const Duration(hours: 2)),
    );
    vendorSessions[store.id] = session;
    store.lat = nextLat;
    store.lng = nextLng;
    store.locationMode = LocationMode.live;
    store.locationUpdatedAt = session.lastUpdateAt;
    notifyListeners();
    try {
      final data =
          await api.post('/stores/${store.id}/location-sessions', {
                'lat': nextLat,
                'lng': nextLng,
              })
              as Map;
      final remote = vendorSessionFromJson(Map<String, dynamic>.from(data));
      if (remote != null) vendorSessions[store.id] = remote;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> pingVendorSession(Store store, double lat, double lng) async {
    final session = vendorSessions[store.id];
    if (session == null || !session.isActive) return;
    session.lat = lat;
    session.lng = lng;
    session.lastUpdateAt = DateTime.now();
    store.lat = lat;
    store.lng = lng;
    store.locationUpdatedAt = session.lastUpdateAt;
    notifyListeners();
    unawaited(
      api.patch('/stores/${store.id}/location-sessions/current', {
        'lat': lat,
        'lng': lng,
      }),
    );
  }

  Future<void> stopVendorSession(Store store) async {
    if (!canShareLiveLocation(store)) return;
    final session = vendorSessions[store.id];
    session?.endedAt = DateTime.now();
    store.locationMode =
        store.isMobile ? LocationMode.regular : LocationMode.fixed;
    notifyListeners();
    try {
      await api.delete('/stores/${store.id}/location-sessions/current');
    } catch (_) {}
  }

  void setRadius(double km) {
    radiusKm = km.clamp(0.5, 25.0);
    notifyListeners();
    _radiusDebounce?.cancel();
    _radiusDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_persistNearbyRadius(radiusKm));
      unawaited(refreshNearby());
      unawaited(fetchSearch(lastSearchQuery));
    });
  }

  Future<void> _persistNearbyRadius(double radius) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('nearby_radius_km', radius);
    } catch (_) {
      // Search state remains usable when preferences are unavailable, such as
      // in tests or on a platform where the preferences plugin has failed.
    }
  }

  void setTypeFilter(StoreType? type) {
    typeFilter = type;
    notifyListeners();
    unawaited(refreshNearby());
    unawaited(fetchSearch(lastSearchQuery));
  }

  void setAvailabilityFilter(Availability? availability) {
    availabilityFilter = availability;
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  void updatePriceFilterDraft({String? min, String? max}) {
    if (min != null) minPriceDraft = min;
    if (max != null) maxPriceDraft = max;
  }

  void applyPriceFilter() {
    double? parse(String value) =>
        value.trim().isEmpty ? null : double.tryParse(value.trim());
    final min = parse(minPriceDraft);
    final max = parse(maxPriceDraft);
    if ((minPriceDraft.trim().isNotEmpty &&
            (min == null || !min.isFinite || min < 0)) ||
        (maxPriceDraft.trim().isNotEmpty &&
            (max == null || !max.isFinite || max < 0))) {
      priceFilterError = 'Enter valid non-negative prices.';
      notifyListeners();
      return;
    }
    if (min != null && max != null && min > max) {
      priceFilterError = 'Minimum price must not exceed maximum price.';
      notifyListeners();
      return;
    }
    minPriceFilter = min;
    maxPriceFilter = max;
    priceFilterError = '';
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  void clearPriceFilter() {
    minPriceFilter = null;
    maxPriceFilter = null;
    minPriceDraft = '';
    maxPriceDraft = '';
    priceFilterError = '';
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  void clearSearchFilters() {
    _radiusDebounce?.cancel();
    radiusKm = 3;
    unawaited(_persistNearbyRadius(radiusKm));
    typeFilter = null;
    availabilityFilter = null;
    categoryFilter = null;
    searchSort = SearchSort.relevance;
    minPriceFilter = null;
    maxPriceFilter = null;
    minPriceDraft = '';
    maxPriceDraft = '';
    priceFilterError = '';
    searchAttributeKey = '';
    searchAttributeValue = '';
    notifyListeners();
    unawaited(refreshNearby());
    unawaited(fetchSearch(lastSearchQuery));
  }

  void setCategoryFilter(String? category) {
    categoryFilter = category;
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  void setSearchSort(SearchSort sort) {
    searchSort = sort;
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  void updateSearchAttributeDraft({String? key, String? value}) {
    if (key != null) searchAttributeKey = key;
    if (value != null) searchAttributeValue = value;
  }

  void applySearchAttributeFilter() {
    searchAttributeKey = searchAttributeKey
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    searchAttributeValue = searchAttributeValue.trim();
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  Future<void> interpretSearchIntent(String query) async {
    final phrase = query.trim();
    if (phrase.isEmpty) return;
    lastSearchQuery = phrase;
    final generation = ++_searchGeneration;
    aiSearchInterpreting = true;
    aiSearchNote = '';
    String? fallbackNote;
    notifyListeners();
    try {
      final intent = await ProductAiSuggestionService.interpretSearchIntent(
        phrase,
      );
      if (generation != _searchGeneration || lastSearchQuery != phrase) return;
      _aiIntentForQuery = phrase;
      _aiSearchIntent = intent;
      aiSearchNote = 'AI filters applied · review results before choosing';
    } catch (_) {
      if (generation != _searchGeneration || lastSearchQuery != phrase) return;
      _aiIntentForQuery = null;
      _aiSearchIntent = const {};
      fallbackNote = 'AI interpretation unavailable · using standard search';
    }
    if (generation != _searchGeneration) return;
    aiSearchInterpreting = false;
    notifyListeners();
    await fetchSearch(phrase);
    if (fallbackNote != null && lastSearchQuery == phrase) {
      aiSearchNote = fallbackNote;
      notifyListeners();
    }
  }

  void clearSearchIntent() {
    _aiIntentForQuery = null;
    _aiSearchIntent = const {};
    aiSearchNote = '';
    aiSearchInterpreting = false;
    notifyListeners();
    unawaited(fetchSearch(lastSearchQuery));
  }

  bool get canLoadMoreSearch =>
      apiOnline && searchNextCursor != null && !searchBusy;
  bool get hasSearchIntent =>
      _aiIntentForQuery == lastSearchQuery && _aiSearchIntent.isNotEmpty;

  Future<void> fetchSearch(String query, {bool nextPage = false}) async {
    lastSearchQuery = query;
    if (_aiIntentForQuery != query.trim()) {
      _aiIntentForQuery = null;
      _aiSearchIntent = const {};
      aiSearchInterpreting = false;
      aiSearchNote = '';
    }
    if (!apiOnline) {
      remoteSearchHits = null;
      searchBusy = false;
      searchNote = 'Search requires a connection.';
      searchPage = 1;
      searchLastPage = 1;
      searchTotal = 0;
      searchNextCursor = null;
      searchResultsTruncated = false;
      notifyListeners();
      return;
    }
    if (nextPage) {
      if (searchNextCursor == null) return;
      searchPage += 1;
    } else {
      searchPage = 1;
      searchLastPage = 1;
      searchTotal = 0;
      searchNextCursor = null;
      searchResultsTruncated = false;
    }
    final generation = ++_searchGeneration;
    searchBusy = true;
    notifyListeners();
    try {
      final hasAiIntent = _aiIntentForQuery == query.trim();
      final aiSearchTerm = _aiSearchIntent['search_term'] ?? '';
      final aiFamily = _aiSearchIntent['category_family'] ?? 'none';
      final aiAttributeKey = _aiSearchIntent['attribute_key'] ?? 'none';
      final aiAttributeValue = _aiSearchIntent['attribute_value'] ?? '';
      final envelope = await catalogRepo.searchListings({
        'q': hasAiIntent && aiSearchTerm.isNotEmpty ? aiSearchTerm : query,
        'lat': searchLat.toString(),
        'lng': searchLng.toString(),
        'radius_km': radiusKm.toString(),
        'sort': searchSort.name,
        'per_page': '20',
        if (nextPage) 'cursor': searchNextCursor!,
        if (!nextPage) 'page': '1',
        if (typeFilter != null) 'type': typeFilter!.name,
        if (availabilityFilter != null)
          'availability': switch (availabilityFilter!) {
            Availability.inStock => 'in_stock',
            Availability.low => 'low',
            Availability.unavailable => 'unavailable',
          },
        if (minPriceFilter != null) 'min_price': minPriceFilter.toString(),
        if (maxPriceFilter != null) 'max_price': maxPriceFilter.toString(),
        if (categoryFilter != null)
          'category': categoryFilter!
        else if (hasAiIntent && aiFamily != 'none')
          'category': 'family:$aiFamily',
        if (searchAttributeKey.isNotEmpty && searchAttributeValue.isNotEmpty)
          'attribute.$searchAttributeKey': searchAttributeValue,
        if (hasAiIntent &&
            aiAttributeKey != 'none' &&
            aiAttributeValue.isNotEmpty)
          'attribute.$aiAttributeKey': aiAttributeValue,
      });
      if (generation != _searchGeneration) return;
      final rows = envelope['data'];
      final meta =
          envelope['meta'] is Map
              ? Map<String, dynamic>.from(envelope['meta'] as Map)
              : const <String, dynamic>{};
      if (meta['cursor_expired'] == true) {
        searchNextCursor = null;
        searchPage = 1;
        searchLastPage = 1;
        searchNote =
            'Search results expired · run the search again to continue';
        searchBusy = false;
        notifyListeners();
        return;
      }
      searchTotal =
          (meta['total'] as num?)?.toInt() ?? (rows is List ? rows.length : 0);
      searchPage = (meta['current_page'] as num?)?.toInt() ?? searchPage;
      searchLastPage = (meta['last_page'] as num?)?.toInt() ?? 1;
      searchNextCursor = meta['next_cursor'] as String?;
      searchResultsTruncated = meta['candidate_truncated'] == true;
      if (rows is! List) {
        if (!nextPage) remoteSearchHits = null;
        searchNote = 'Firebase search returned no catalog results · retry';
      } else {
        final pageHits = <SearchHit>[];
        for (final row in rows) {
          try {
            final r = Map<String, dynamic>.from(row as Map);
            pageHits.add(
              SearchHit(
                listing: listingFromJson(
                  Map<String, dynamic>.from(r['listing'] as Map),
                ),
                store: storeFromJson(
                  Map<String, dynamic>.from(r['store'] as Map),
                ),
                product: productFromJson(
                  Map<String, dynamic>.from(r['product'] as Map),
                ),
                distanceKm: (r['distance_km'] as num?)?.toDouble() ?? 0,
                matchType: _parseMatchType(r['match_type'] as String?),
              ),
            );
          } catch (_) {
            // Skip malformed rows rather than dropping the whole result.
          }
        }
        if (nextPage && remoteSearchHits != null) {
          remoteSearchHits = [...remoteSearchHits!, ...pageHits];
        } else {
          remoteSearchHits = pageHits;
        }
        final notes = <String>[
          if (searchResultsTruncated)
            'Partial sample · Load more shows its remaining matches; narrow the area or filters to improve coverage',
          if (pageHits.isEmpty && rows.isNotEmpty)
            'Some results could not be parsed · showing what loaded',
        ];
        searchNote = notes.join(' · ');
      }
    } catch (e) {
      if (generation != _searchGeneration) return;
      if (!nextPage) remoteSearchHits = null;
      searchNote =
          'Firebase search failed · check your connection or access, then retry';
    }
    if (generation != _searchGeneration) return;
    searchBusy = false;
    notifyListeners();
  }

  SearchMatchType _parseMatchType(String? raw) {
    return switch (raw) {
      'category' => SearchMatchType.category,
      'attribute' => SearchMatchType.attribute,
      'similar' => SearchMatchType.similar,
      'identifier' => SearchMatchType.identifier,
      'semantic' => SearchMatchType.semantic,
      _ => SearchMatchType.exact,
    };
  }

  void toggleFavoriteStore(int id) {
    if (!signedIn) return;
    final wasAdded = favoriteStoreIds.add(id);
    if (!wasAdded) favoriteStoreIds.remove(id);
    notifyListeners();
    unawaited(() async {
      try {
        await api.post('/favorites/toggle', {
          'favoritable_type': 'store',
          'favoritable_id': id,
        });
      } catch (_) {
        // Roll back the optimistic toggle.
        if (wasAdded) {
          favoriteStoreIds.remove(id);
        } else {
          favoriteStoreIds.add(id);
        }
        notifyListeners();
      }
    }());
  }

  void toggleFavoriteProduct(int id) {
    if (!signedIn) return;
    final wasAdded = favoriteProductIds.add(id);
    if (!wasAdded) favoriteProductIds.remove(id);
    notifyListeners();
    unawaited(() async {
      try {
        await api.post('/favorites/toggle', {
          'favoritable_type': 'product',
          'favoritable_id': id,
        });
      } catch (_) {
        // Roll back the optimistic toggle.
        if (wasAdded) {
          favoriteProductIds.remove(id);
        } else {
          favoriteProductIds.add(id);
        }
        notifyListeners();
      }
    }());
  }

  Future<String?> registerStore({
    required String name,
    required StoreType type,
    required double lat,
    required double lng,
    required String barangay,
    required String city,
    required String address,
    required String landmark,
    required String schedule,
    required bool isMobile,
    required String verificationNote,
    String? imageAssetId,
  }) async {
    final owner = currentUser;
    if (owner == null) {
      return 'Sign in to submit a store application.';
    }
    _beginWrite();
    try {
      final result = await api.post('/stores', {
        'name': name,
        'type': type.name,
        'lat': lat,
        'lng': lng,
        'barangay': barangay,
        'city': city,
        'address': address,
        'landmark': landmark,
        'schedule': schedule,
        'is_mobile': isMobile,
        'verification_note': verificationNote,
        if (imageAssetId != null) 'image_asset_id': imageAssetId,
      });
      if (result is! Map || result['id'] is! int) {
        throw const FormatException('The application response was invalid.');
      }
      final store = Store(
        id: result['id'] as int,
        ownerId: owner.id,
        name: name,
        type: type,
        status: StoreStatus.pending,
        lat: lat,
        lng: lng,
        barangay: barangay,
        city: city,
        address: address,
        landmark: landmark,
        schedule: schedule,
        isMobile: isMobile,
        verificationNote: verificationNote,
      );
      stores.removeWhere((item) => item.id == store.id);
      stores.add(store);
      await refreshCatalog();
      addNotification(
        title: 'Store application submitted',
        body: '$name is waiting for review before customers can see it.',
        kind: 'store',
      );
      notifyListeners();
      return null;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> inviteStaff({
    required int storeId,
    required String email,
    bool inventory = true,
    bool promotions = false,
    bool location = false,
  }) async {
    final owner = currentUser;
    final store = storeById(storeId);
    if (owner == null || store == null) {
      return 'Sign in as the business account first.';
    }
    if (owner.role != AppRole.owner && owner.role != AppRole.admin) {
      return 'Only the business account can invite staff.';
    }
    if (owner.role == AppRole.owner && store.ownerId != owner.id) {
      return 'You can only invite staff to your own store.';
    }
    final normalized = email.trim().toLowerCase();
    _beginWrite();
    try {
      await api.post('/stores/$storeId/staff', {
        'email': normalized,
        'can_inventory': inventory,
        'can_promotions': promotions,
        'can_location': location,
      });
      final loadError = await loadStoreStaff(storeId);
      return loadError;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> loadStoreStaff(int storeId) async {
    if (!apiOnline || api.token == null) return null;
    try {
      final response = await api.get('/stores/$storeId/staff');
      final rows = response is Map ? response['members'] : null;
      if (rows is! List) return 'Staff list response was invalid.';
      final incoming = [
        for (final row in rows)
          userFromJson(Map<String, dynamic>.from(row as Map)),
      ];
      final incomingIds = incoming.map((user) => user.id).toSet();
      for (final existing in [...users]) {
        if (existing.memberStoreIds.contains(storeId) &&
            !incomingIds.contains(existing.id)) {
          existing.memberStoreIds = [
            ...existing.memberStoreIds.where((id) => id != storeId),
          ];
          existing.storeGrants.remove(storeId);
          if (existing.memberStoreIds.isEmpty) users.remove(existing);
        }
      }
      for (final user in incoming) {
        final index = users.indexWhere((existing) => existing.id == user.id);
        if (index < 0) {
          users.add(user);
        } else {
          users[index] = user;
        }
      }
      notifyListeners();
      return null;
    } catch (error) {
      return _submissionError(error);
    }
  }

  Future<String?> setStaffGrant(
    int storeId,
    UserAccount member, {
    bool? inventory,
    bool? promotions,
    bool? location,
  }) async {
    final grant = member.storeGrants.putIfAbsent(storeId, () => StoreGrant());
    final previousInventory = grant.inventory;
    final previousPromotions = grant.promotions;
    final previousLocation = grant.location;
    if (inventory != null) grant.inventory = inventory;
    if (promotions != null) grant.promotions = promotions;
    if (location != null) grant.location = location;
    notifyListeners();
    try {
      await api.patch('/stores/$storeId/staff/${member.id}', {
        if (inventory != null) 'can_inventory': inventory,
        if (promotions != null) 'can_promotions': promotions,
        if (location != null) 'can_location': location,
      });
    } catch (error) {
      if (inventory != null) grant.inventory = previousInventory;
      if (promotions != null) grant.promotions = previousPromotions;
      if (location != null) grant.location = previousLocation;
      notifyListeners();
      return _submissionError(error);
    }
    return null;
  }

  Future<String?> removeStaff(int storeId, UserAccount member) async {
    try {
      await api.delete('/stores/$storeId/staff/${member.id}');
    } catch (error) {
      return shortErrorMessage(error);
    }
    member.memberStoreIds.remove(storeId);
    member.storeGrants.remove(storeId);
    if (member.role == AppRole.staff && member.memberStoreIds.isEmpty) {
      member.role = AppRole.customer;
    }
    notifyListeners();
    return null;
  }

  List<UserAccount> staffForStore(int storeId) =>
      users.where((user) => user.memberStoreIds.contains(storeId)).toList();

  bool canEditStoreDetails(Store store) {
    final user = currentUser;
    return user != null &&
        (user.role == AppRole.admin || store.ownerId == user.id);
  }

  Future<String?> updateStore(
    Store store, {
    double? lat,
    double? lng,
    String? name,
    String? barangay,
    String? city,
    String? address,
    String? landmark,
    String? schedule,
  }) async {
    final user = currentUser;
    if (user == null) return 'Sign in to update this store.';
    final detailsChanged =
        name != null ||
        barangay != null ||
        city != null ||
        address != null ||
        landmark != null ||
        schedule != null;
    final isOwnerOrAdmin = canEditStoreDetails(store);
    if (!isOwnerOrAdmin &&
        (detailsChanged || user.storeGrants[store.id]?.location != true)) {
      return 'This account does not have permission to update this store.';
    }
    _beginWrite();
    try {
      await api.patch('/stores/${store.id}', {
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        if (isOwnerOrAdmin && name != null) 'name': name,
        if (isOwnerOrAdmin && barangay != null) 'barangay': barangay,
        if (isOwnerOrAdmin && city != null) 'city': city,
        if (isOwnerOrAdmin && address != null) 'address': address,
        if (isOwnerOrAdmin && landmark != null) 'landmark': landmark,
        if (isOwnerOrAdmin && schedule != null) 'schedule': schedule,
      });
      if (lat != null) store.lat = lat;
      if (lng != null) store.lng = lng;
      if (isOwnerOrAdmin && name != null) store.name = name;
      if (isOwnerOrAdmin && barangay != null) store.barangay = barangay;
      if (isOwnerOrAdmin && city != null) store.city = city;
      if (isOwnerOrAdmin && address != null) store.address = address;
      if (isOwnerOrAdmin && landmark != null) store.landmark = landmark;
      if (isOwnerOrAdmin && schedule != null) store.schedule = schedule;
      await refreshCatalog();
      notifyListeners();
      return null;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> updateStorePin(
    Store store,
    double lat,
    double lng, {
    String? name,
    String? barangay,
    String? city,
    String? address,
    String? landmark,
    String? schedule,
  }) => updateStore(
    store,
    lat: lat,
    lng: lng,
    name: name,
    barangay: barangay,
    city: city,
    address: address,
    landmark: landmark,
    schedule: schedule,
  );

  Future<String?> addFeedback({
    required String topic,
    required String body,
    String? area,
  }) async {
    final cleanTopic = topic.trim();
    final cleanBody = body.trim();
    final cleanArea = area?.trim();
    if (cleanTopic.isEmpty || cleanTopic.length > 80) {
      return 'Topic must be between 1 and 80 characters.';
    }
    if (cleanBody.isEmpty || cleanBody.length > 1000) {
      return 'Feedback must be between 1 and 1000 characters.';
    }
    if (cleanArea != null && cleanArea.length > 120) {
      return 'Area must be 120 characters or fewer.';
    }
    try {
      await api.post('/feedback', {
        'topic': cleanTopic,
        'body': cleanBody,
        if (cleanArea != null) 'area': cleanArea,
      });
      final entry = PilotFeedback(
        id: feedback.length + 1,
        userId: currentUser?.id ?? 0,
        topic: cleanTopic,
        body: cleanBody,
        area: cleanArea,
      );
      feedback.add(entry);
      notifyListeners();
    } catch (error) {
      return _submissionError(error);
    }
    return null;
  }

  String _submissionError(Object error) {
    return shortErrorMessage(error);
  }

  Future<String?> setStoreStatus(Store store, StoreStatus status) async {
    final previousStatus = store.status;
    store.status = status;
    notifyListeners();
    try {
      await api.patch('/admin/stores/${store.id}', {'status': status.name});
      if (status == StoreStatus.approved) await refreshCatalog();
    } catch (error) {
      store.status = previousStatus;
      notifyListeners();
      return _submissionError(error);
    }
    return null;
  }

  CatalogProduct createProduct({
    required String name,
    required String category,
    required String brand,
    required String packageSize,
    required List<String> aliases,
    String? barcode,
    required String image,
    Map<String, String> attributes = const {},
  }) {
    final product = CatalogProduct(
      id: _nextProduct++,
      name: name,
      category: category,
      brand: brand,
      packageSize: packageSize,
      aliases: aliases,
      barcode: barcode,
      image: image,
      attributes: attributes,
    );
    products.add(product);
    notifyListeners();
    return product;
  }

  Future<String?> addListing({
    required int storeId,
    int? productId,
    required String name,
    String category = 'Groceries',
    String brand = '',
    String packageSize = '',
    String? barcode,
    required double price,
    required String unit,
    required int quantity,
    required Availability availability,
    Map<String, String> attributes = const {},
    String? imageUrl,
    String? imageAssetId,
  }) async {
    _beginWrite();
    try {
      final result = await api.post('/stores/$storeId/products', {
        if (productId != null) 'product_id': productId,
        'name': name,
        'category': category,
        'brand': brand,
        'package_size': packageSize,
        'barcode': barcode,
        'price': price,
        'unit': unit,
        'quantity': quantity,
        'availability': availabilityApi(availability),
        'attributes': attributes,
        if (imageAssetId != null) 'image_asset_id': imageAssetId,
      });
      if (result is! Map ||
          result['id'] is! int ||
          result['productId'] is! int) {
        throw const FormatException('The listing response was invalid.');
      }
      final resolvedId = result['productId'] as int;
      if (productId == null) {
        products.add(
          CatalogProduct(
            id: resolvedId,
            name: name,
            category: category,
            brand: brand,
            packageSize: packageSize,
            aliases: [name.toLowerCase()],
            barcode: barcode,
            image: imageUrl ?? '',
            attributes: attributes,
          ),
        );
      }
      final listing = StoreListing(
        id: result['id'] as int,
        storeId: storeId,
        productId: resolvedId,
        price: price,
        unit: unit,
        quantity: quantity,
        availability: availability,
        lastConfirmed: DateTime.now(),
      );
      listings.add(listing);
      _recordMovement(
        listing,
        kind: 'add',
        delta: quantity,
        note: 'Owner confirmed listing',
      );
      addNotification(
        title: 'Product added',
        body: '$name was added to your store inventory.',
        kind: 'inventory',
      );
      await refreshCatalog();
      notifyListeners();
      return null;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> updateListing(
    StoreListing listing, {
    double? price,
    String? unit,
    int? quantity,
    Availability? availability,
    ListingStatus? status,
    int? quantityDelta,
    String note = 'Stock update',
  }) async {
    final nextPrice = price ?? listing.price;
    final nextUnit = unit ?? listing.unit;
    final nextQuantity = quantity ?? listing.quantity;
    final nextAvailability = availability ?? listing.availability;
    final nextStatus = status ?? listing.status;
    _beginWrite();
    try {
      await api.patch('/store-products/${listing.id}', {
        'price': nextPrice,
        'unit': nextUnit,
        'quantity': nextQuantity,
        'availability': availabilityApi(nextAvailability),
        'status': nextStatus.name,
      });
      listing.price = nextPrice;
      listing.unit = nextUnit;
      listing.quantity = nextQuantity;
      listing.availability = nextAvailability;
      listing.status = nextStatus;
      listing.lastConfirmed = DateTime.now();
      _recordMovement(
        listing,
        kind: nextStatus == ListingStatus.archived ? 'archive' : 'adjust',
        delta: quantityDelta ?? 0,
        note: note,
      );
      addNotification(
        title: 'Inventory updated',
        body: 'The listing details and stock were updated.',
        kind: 'inventory',
      );
      await refreshCatalog();
      notifyListeners();
      return null;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> archiveListing(StoreListing listing) => updateListing(
    listing,
    status: ListingStatus.archived,
    availability: Availability.unavailable,
    quantity: 0,
    note: 'Archived listing',
  );

  Future<String?> addPromotion({
    required int storeId,
    required String title,
    required String offer,
    required bool sponsored,
    int days = 14,
  }) async {
    _beginWrite();
    final starts = DateTime.now();
    final ends = starts.add(Duration(days: days < 1 ? 14 : days));
    try {
      await api.post('/stores/$storeId/promotions', {
        'title': title,
        'offer': offer,
        'sponsored': sponsored,
        'starts_at': starts.toIso8601String(),
        'ends_at': ends.toIso8601String(),
      });
      await refreshCatalog();
      return null;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> setPromotionStatus(
    Promotion promo,
    PromotionStatus status,
  ) async {
    _beginWrite();
    try {
      await api.patch('/admin/promotions/${promo.id}', {'status': status.name});
      promo.status = status;
      await refreshCatalog();
      notifyListeners();
      return null;
    } catch (error) {
      return _submissionError(error);
    } finally {
      _endWrite();
    }
  }

  Future<String?> addTour(int storeId, String title) async {
    final tour = StoreTour(
      id: 0,
      storeId: storeId,
      title: title,
      status: TourStatus.draft,
      nodes: [],
    );
    tours.add(tour);
    notifyListeners();
    try {
      final data =
          await api.post('/stores/$storeId/tours', {'title': title}) as Map;
      _replaceTour(tour.id, tourFromJson(Map<String, dynamic>.from(data)));
    } catch (error) {
      tours.remove(tour);
      notifyListeners();
      return shortErrorMessage(error);
    }
    return null;
  }

  void _replaceTour(int localId, StoreTour incoming) {
    tours.removeWhere((item) => item.id == localId || item.id == incoming.id);
    tours.add(incoming);
    notifyListeners();
  }

  Future<String?> connectTourNodes(
    StoreTour tour,
    TourNode from,
    TourNode to,
  ) async {
    final oldFrom = [...from.connections];
    final oldTo = [...to.connections];
    if (!from.connections.contains(to.id)) from.connections.add(to.id);
    if (!to.connections.contains(from.id)) to.connections.add(from.id);
    notifyListeners();
    try {
      final data =
          await api.post('/tours/${tour.id}/connections', {
                'from_node_id': from.id,
                'to_node_id': to.id,
              })
              as Map;
      _replaceTour(tour.id, tourFromJson(Map<String, dynamic>.from(data)));
    } catch (error) {
      from.connections = oldFrom;
      to.connections = oldTo;
      notifyListeners();
      return shortErrorMessage(error);
    }
    return null;
  }

  Future<String?> addTourNode(
    StoreTour tour,
    String title,
    String image, {
    String? originalStoragePath,
  }) async {
    _beginWrite();
    final previousNode = tour.nodes.isEmpty ? null : tour.nodes.last;
    final node = TourNode(
      id: tour.nodes.length + 1,
      title: title,
      image: '',
      connections: [],
      privacyStatus: PrivacyStatus.processing,
      ownerReviewed: false,
      originalRetained: true,
      originalStoragePath: originalStoragePath,
    );
    if (previousNode != null) {
      previousNode.connections.add(node.id);
      node.connections.add(previousNode.id);
    }
    tour.nodes.add(node);
    notifyListeners();
    try {
      final data =
          await api.post('/tours/${tour.id}/nodes', {
                'title': title,
                'image': '',
                'node_id': node.id,
                'original_path': originalStoragePath,
              })
              as Map;
      _replaceTour(tour.id, tourFromJson(Map<String, dynamic>.from(data)));
      return null;
    } catch (error) {
      tour.nodes.remove(node);
      previousNode?.connections.remove(node.id);
      notifyListeners();
      return shortErrorMessage(error);
    } finally {
      _endWrite();
    }
  }

  Future<Map<String, dynamic>> replaceTourNodePanorama(
    StoreTour tour,
    TourNode node,
    String originalPath,
  ) async {
    _beginWrite();
    try {
      final data =
          await api.post('/tours/${tour.id}/nodes/${node.id}/replace', {
                'original_path': originalPath,
              })
              as Map;
      final response = Map<String, dynamic>.from(data);
      _replaceTour(tour.id, tourFromJson(response));
      return response;
    } finally {
      _endWrite();
    }
  }

  Future<Map<String, dynamic>> removeTourNodePanorama(
    StoreTour tour,
    TourNode node,
  ) async {
    _beginWrite();
    try {
      final data =
          await api.post('/tours/${tour.id}/nodes/${node.id}/remove', {})
              as Map;
      final response = Map<String, dynamic>.from(data);
      _replaceTour(tour.id, tourFromJson(response));
      return response;
    } finally {
      _endWrite();
    }
  }

  Future<void> processTourNode(
    StoreTour tour,
    TourNode node, {
    bool fail = false,
  }) async {
    if (apiOnline && api.token != null) return;
    if (fail) {
      node.privacyStatus = PrivacyStatus.failed;
      node.image = '';
      node.ownerReviewed = false;
    } else {
      node.privacyStatus = PrivacyStatus.ready;
      node.image = '/storage/tours/${node.id}/sanitized.jpg';
    }
    notifyListeners();
  }

  void markOnlineTourNodeVerified(
    StoreTour tour,
    int nodeId, {
    required bool unblurred,
  }) {
    final currentTour = tours.where((item) => item.id == tour.id).firstOrNull;
    final node =
        (currentTour ?? tour).nodes
            .where((item) => item.id == nodeId)
            .firstOrNull;
    if (node == null) return;
    node.privacyStatus = PrivacyStatus.ready;
    node.ownerReviewed = true;
    node.publishedWithoutFaceBlur = unblurred;
    node.originalRetained = true;
    notifyListeners();
  }

  String? reviewTourNode(StoreTour tour, TourNode node) {
    if (apiOnline && api.token != null) {
      return 'Trusted panorama privacy processing is not available yet. The original remains private.';
    }
    if (node.privacyStatus != PrivacyStatus.ready) {
      return 'Privacy processing must finish before review.';
    }
    node.ownerReviewed = true;
    notifyListeners();
    return null;
  }

  String? addManualTourBlur(
    StoreTour tour,
    TourNode node, {
    BlurRegion? region,
  }) {
    if (apiOnline && api.token != null) {
      return 'Manual masks can be saved after the panorama privacy processor is configured.';
    }
    final mask = region ?? const BlurRegion(x: 0.35, y: 0.35, w: 0.3, h: 0.3);
    node.manualBlur = true;
    node.privacyStatus = PrivacyStatus.ready;
    if (node.image.trim().isEmpty) {
      node.image = '/storage/tours/${node.id}/sanitized.jpg';
    }
    node.blurRegions = [...node.blurRegions, mask];
    notifyListeners();
    return null;
  }

  Future<String?> publishTour(StoreTour tour) async {
    final currentTour =
        tours.where((item) => item.id == tour.id).firstOrNull ?? tour;
    if (currentTour.nodes.isEmpty) {
      return 'Upload at least one panorama before publishing.';
    }
    if (!apiOnline &&
        currentTour.nodes.any(
          (node) =>
              !node.canPublish ||
              node.image.contains('#') ||
              node.image.contains('tours/originals'),
        )) {
      return 'Every viewpoint needs privacy processing and owner review before publishing.';
    }
    if (apiOnline && api.token != null) {
      _beginWrite();
      try {
        await api.post('/tours/${currentTour.id}/publish');
        await refreshCatalog();
        return null;
      } catch (error) {
        return 'Tour publication failed: $error';
      } finally {
        _endWrite();
      }
    }
    _beginWrite();
    currentTour.status = TourStatus.published;
    notifyListeners();
    _endWrite();
    return null;
  }

  Future<String?> addReport(String target, String reason) async {
    final cleanTarget = target.trim();
    final cleanReason = reason.trim();
    if (cleanTarget.isEmpty || cleanTarget.length > 120) {
      return 'Report target must be between 1 and 120 characters.';
    }
    if (cleanReason.isEmpty || cleanReason.length > 400) {
      return 'Report reason must be between 1 and 400 characters.';
    }
    try {
      await api.post('/reports', {
        'target': cleanTarget,
        'reason': cleanReason,
      });
      final report = ReportItem(
        id: reports.length + 1,
        userId: currentUser?.id ?? 0,
        target: cleanTarget,
        reason: cleanReason,
      );
      reports.add(report);
      notifyListeners();
    } catch (error) {
      return _submissionError(error);
    }
    return null;
  }

  void resolveReport(ReportItem report) {
    report.resolved = true;
    notifyListeners();
    unawaited(api.patch('/admin/reports/${report.id}'));
  }

  List<CatalogProduct> searchCatalog(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return products;
    return products.where((p) => _matchesProduct(p, q)).toList();
  }

  void applySearchDraft(String query) {
    searchDraft = query;
    notifyListeners();
  }

  List<SearchHit> searchListings(String query) {
    final q = query.trim().toLowerCase();
    final familyCats = expandedCategories(q);
    final hits = <SearchHit>[];
    for (final listing in listings) {
      if (listing.status != ListingStatus.active) continue;
      final store = storeById(listing.storeId);
      final product = productById(listing.productId);
      if (store == null || product == null) continue;
      if (store.status != StoreStatus.approved) continue;
      if (typeFilter != null && store.type != typeFilter) continue;
      if (availabilityFilter != null &&
          listing.availability != availabilityFilter) {
        continue;
      }
      if (minPriceFilter != null && listing.price < minPriceFilter!) continue;
      if (maxPriceFilter != null && listing.price > maxPriceFilter!) continue;
      if (!productMatchesCategoryFilter(product.category, categoryFilter)) {
        continue;
      }
      final distance = distanceKm(searchLat, searchLng, store.lat, store.lng);
      if (distance > radiusKm) continue;
      final keyword = q.isEmpty || _matchesProduct(product, q);
      final categoryHit = familyCats.any(
        (cat) => cat.toLowerCase() == product.category.toLowerCase(),
      );
      if (q.isNotEmpty &&
          !keyword &&
          !categoryHit &&
          !_semanticMatch(product, q)) {
        continue;
      }
      hits.add(
        SearchHit(
          listing: listing,
          store: store,
          product: product,
          distanceKm: distance,
          matchType:
              q.isEmpty
                  ? SearchMatchType.exact
                  : _matchKind(product, q, familyCats),
        ),
      );
    }
    hits.sort((a, b) {
      switch (searchSort) {
        case SearchSort.price:
          return a.listing.price.compareTo(b.listing.price);
        case SearchSort.freshness:
          return b.listing.lastConfirmed.compareTo(a.listing.lastConfirmed);
        case SearchSort.distance:
          return a.distanceKm.compareTo(b.distanceKm);
        case SearchSort.relevance:
          if (q.isNotEmpty) {
            final byRelevance = _relevance(
              a.product,
              q,
              familyCats,
            ).compareTo(_relevance(b.product, q, familyCats));
            if (byRelevance != 0) return byRelevance;
          }
          final byDistance = a.distanceKm.compareTo(b.distanceKm);
          if (byDistance != 0) return byDistance;
          return a.product.name.compareTo(b.product.name);
      }
    });
    return hits;
  }

  List<Store> hotStores() {
    final sponsoredIds = liveSponsored().map((promo) => promo.storeId).toSet();
    final stores = nearbyStores();
    stores.sort((a, b) {
      final hotA = sponsoredIds.contains(a.id) ? 0 : 1;
      final hotB = sponsoredIds.contains(b.id) ? 0 : 1;
      if (hotA != hotB) return hotA.compareTo(hotB);
      return listingsForStore(
        b.id,
      ).length.compareTo(listingsForStore(a.id).length);
    });
    return stores;
  }

  List<Store> nearbyStores() {
    final result =
        stores.where((s) {
            if (s.status != StoreStatus.approved) return false;
            if (typeFilter != null && s.type != typeFilter) return false;
            return distanceKm(searchLat, searchLng, s.lat, s.lng) <= radiusKm;
          }).toList()
          ..sort(
            (a, b) => distanceKm(
              searchLat,
              searchLng,
              a.lat,
              a.lng,
            ).compareTo(distanceKm(searchLat, searchLng, b.lat, b.lng)),
          );
    return result;
  }

  List<SearchHit> nearbyProducts() => searchListings('');

  List<Promotion> liveSponsored() {
    final now = DateTime.now();
    return promotions
        .where(
          (p) =>
              p.status == PromotionStatus.approved &&
              p.sponsored &&
              !now.isBefore(p.startsAt) &&
              !now.isAfter(p.endsAt),
        )
        .toList();
  }

  Store? storeById(int id) => stores.where((s) => s.id == id).firstOrNull;
  CatalogProduct? productById(int id) =>
      products.where((p) => p.id == id).firstOrNull;
  List<StoreListing> listingsForStore(int storeId) =>
      listings
          .where(
            (l) => l.storeId == storeId && l.status == ListingStatus.active,
          )
          .toList();
  List<SearchHit> listingsForProduct(int productId) =>
      searchListings('').where((h) => h.product.id == productId).toList();
  StoreTour? tourForStore(int storeId) =>
      tours
          .where(
            (t) => t.storeId == storeId && t.status == TourStatus.published,
          )
          .firstOrNull;
  StoreTour? draftOrPublishedTour(int storeId) =>
      tours.where((t) => t.storeId == storeId).firstOrNull;

  CatalogProduct? _named(String needle) =>
      products
          .where(
            (p) =>
                p.name.toLowerCase().contains(needle) ||
                p.aliases.any((a) => a.toLowerCase().contains(needle)),
          )
          .firstOrNull;

  Future<dynamic> _awaitRecognitionJob(dynamic data, int generation) async {
    if (data is! Map) return data;
    final id = data['id'];
    var status = data['status'] as String?;
    Map current = data;
    for (var i = 0; i < 8 && status == 'pending' && id != null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (generation != _recognitionGeneration) return current;
      current = Map<String, dynamic>.from(
        await api.get('/product-recognition/jobs/$id') as Map,
      );
      status = current['status'] as String?;
    }
    return current;
  }

  List<RecognitionSuggestion> _suggestionsFrom(dynamic data) {
    final rows =
        data is List
            ? data
            : data is Map && data['suggestions'] is List
            ? data['suggestions'] as List
            : const [];
    return [
      for (final row in rows)
        RecognitionSuggestion(
          row['product'] == null
              ? null
              : productFromJson(
                Map<String, dynamic>.from(row['product'] as Map),
              ),
          row['label'] as String? ?? 'Suggestion',
          (row['confidence'] as num?)?.toDouble() ?? 0.4,
          unknownFields:
              row['unknown_fields'] is List
                  ? [
                    ...(row['unknown_fields'] as List).map((e) => e.toString()),
                  ]
                  : const ['price', 'stock'],
          ocrText: row['ocr'] as String?,
          suggestedName: row['suggested_name'] as String?,
          suggestedCategory: row['suggested_category'] as String?,
          suggestedBrand: row['suggested_brand'] as String?,
          suggestedPackageSize: row['suggested_package_size'] as String?,
          suggestedAttributes:
              row['suggested_attributes'] is Map
                  ? Map<String, String>.from(
                    (row['suggested_attributes'] as Map).map(
                      (key, value) => MapEntry('$key', '$value'),
                    ),
                  )
                  : const {},
          isAiGenerated: row['is_ai_generated'] == true,
        ),
    ];
  }

  List<RecognizedObject> _objectsFrom(
    dynamic data,
    List<RecognitionSuggestion> fallback,
  ) {
    if (data is Map &&
        data['objects'] is List &&
        (data['objects'] as List).isNotEmpty) {
      return [
        for (final row in data['objects'] as List)
          RecognizedObject(
            label: (row as Map)['label'] as String? ?? 'item',
            suggestions: _suggestionsFrom(row),
          ),
      ];
    }
    return fallback.isEmpty
        ? const []
        : [RecognizedObject(label: 'item', suggestions: fallback)];
  }

  List<String> _objectHints(String hint) {
    final parts =
        hint
            .split(RegExp(r'\s*(?:,|&|\band\b)\s+', caseSensitive: false))
            .map((part) => part.trim())
            .where((part) => part.isNotEmpty)
            .toList();
    return parts.isEmpty ? [hint] : parts;
  }

  Future<List<RecognitionSuggestion>> suggestFromCapture({
    String? hint,
    String? barcode,
    String? image,
  }) async {
    final generation = ++_recognitionGeneration;
    if (apiOnline) {
      try {
        var data = await api.post('/product-recognition/suggest', {
          if (hint != null && hint.trim().isNotEmpty) 'hint': hint.trim(),
          if (barcode != null && barcode.trim().isNotEmpty)
            'barcode': barcode.trim(),
          if (image != null && image.isNotEmpty) 'image': image,
        });
        if (generation != _recognitionGeneration) return const [];
        data = await _awaitRecognitionJob(data, generation);
        if (generation != _recognitionGeneration) return const [];
        final remoteSuggestions = _suggestionsFrom(data);
        if (remoteSuggestions.isNotEmpty) return remoteSuggestions;
      } catch (_) {}
    }
    if (generation != _recognitionGeneration) return const [];
    final parts = _objectHints(hint ?? barcode ?? 'unknown');
    if (parts.length == 1) return suggestFromPhoto(parts.first);
    return [for (final part in parts) ...suggestFromPhoto(part)];
  }

  Future<VisualSearchResult> visualSearch({
    String? hint,
    String? barcode,
    String? image,
  }) async {
    final generation = ++_recognitionGeneration;
    if (apiOnline) {
      try {
        final data =
            await api.post('/search/by-image', {
                  if (hint != null && hint.trim().isNotEmpty)
                    'hint': hint.trim(),
                  if (barcode != null && barcode.trim().isNotEmpty)
                    'barcode': barcode.trim(),
                  if (image != null && image.isNotEmpty) 'image': image,
                  'lat': searchLat.toString(),
                  'lng': searchLng.toString(),
                  'radius_km': radiusKm.toString(),
                })
                as Map;
        if (generation != _recognitionGeneration) {
          return VisualSearchResult(
            suggestions: const [],
            hits: const [],
            uncertain: true,
          );
        }
        final suggestions = _suggestionsFrom(data);
        final hits = [
          for (final row in (data['hits'] as List? ?? []))
            SearchHit(
              listing: listingFromJson(
                Map<String, dynamic>.from((row as Map)['listing'] as Map),
              ),
              store: storeFromJson(
                Map<String, dynamic>.from(row['store'] as Map),
              ),
              product: productFromJson(
                Map<String, dynamic>.from(row['product'] as Map),
              ),
              distanceKm: (row['distance_km'] as num?)?.toDouble() ?? 0,
              matchType: SearchMatchType.similar,
            ),
        ];
        return VisualSearchResult(
          suggestions: suggestions,
          hits: hits,
          uncertain:
              data['uncertain'] == true ||
              suggestions.every((s) => s.product == null || s.confidence < 0.5),
          objects: _objectsFrom(data, suggestions),
        );
      } catch (_) {}
    }
    final suggestions = await suggestFromCapture(
      hint: hint,
      barcode: barcode,
      image: image,
    );
    final hits = <SearchHit>[];
    final seen = <int>{};
    for (final suggestion in suggestions) {
      final product = suggestion.product;
      if (product == null) continue;
      for (final hit in listingsForProduct(product.id)) {
        if (seen.add(hit.listing.id)) {
          hits.add(
            SearchHit(
              listing: hit.listing,
              store: hit.store,
              product: hit.product,
              distanceKm: hit.distanceKm,
              matchType: SearchMatchType.similar,
            ),
          );
        }
      }
    }
    final query = hint ?? barcode ?? '';
    if (hits.isEmpty && query.trim().isNotEmpty) {
      for (final hit in searchListings(query)) {
        if (seen.add(hit.listing.id)) hits.add(hit);
      }
    }
    final uncertain =
        suggestions.isEmpty ||
        suggestions.every((s) => s.product == null || s.confidence < 0.5);
    final objects = [
      for (final part in _objectHints(hint ?? barcode ?? 'item'))
        RecognizedObject(label: part, suggestions: suggestFromPhoto(part)),
    ];
    return VisualSearchResult(
      suggestions: suggestions,
      hits: hits,
      uncertain: uncertain,
      objects: objects,
    );
  }

  List<RecognitionSuggestion> suggestFromPhoto(String imageKey) {
    return switch (imageKey) {
      'mango' => [
        RecognitionSuggestion(
          _named('mango'),
          'Likely mango · produce',
          0.86,
          unknownFields: const ['price', 'stock', 'variety'],
        ),
        RecognitionSuggestion(
          _named('banana'),
          'Similar fruit · banana',
          0.41,
          unknownFields: const ['price', 'stock', 'variety'],
        ),
      ],
      'oil' => [
        RecognitionSuggestion(
          _named('oil'),
          'Cooking oil bottle detected',
          0.78,
          ocrText: 'Minola 1L',
          unknownFields: const ['price', 'stock'],
        ),
      ],
      'sardines' => [
        RecognitionSuggestion(
          _named('sardine'),
          'Canned sardines · OCR: YOUNG\'S',
          0.81,
          ocrText: "YOUNG'S TOWN",
          unknownFields: const ['price', 'stock'],
        ),
      ],
      'hammer' => [
        RecognitionSuggestion(
          _named('hammer'),
          'Likely claw hammer · hardware',
          0.84,
          unknownFields: const ['price', 'stock', 'dimensions'],
        ),
      ],
      _ => [
        RecognitionSuggestion(
          null,
          'Uncertain match · encode manually',
          0.22,
          unknownFields: const ['identity', 'price', 'stock'],
        ),
      ],
    };
  }

  bool _matchesProduct(CatalogProduct product, String q) {
    if (_identifierMatch(product, q) || _semanticMatch(product, q)) return true;
    for (final field in _productFields(product)) {
      if (field.contains(q) ||
          (field.length >= 3 && q.contains(field)) ||
          _lev(field, q) <= 2) {
        return true;
      }
      for (final token in field.split(RegExp(r'[^a-z0-9]+'))) {
        if (token.length < 3) continue;
        if (token.contains(q) || q.contains(token) || _lev(token, q) <= 2) {
          return true;
        }
      }
    }
    return false;
  }

  SearchMatchType _matchKind(
    CatalogProduct product,
    String q,
    List<String> familyCats,
  ) {
    if (_identifierMatch(product, q)) return SearchMatchType.identifier;
    final rank = _relevance(product, q, familyCats);
    if (rank <= 3) return SearchMatchType.exact;
    if (_semanticMatch(product, q)) return SearchMatchType.semantic;
    if (familyCats.any(
      (cat) => cat.toLowerCase() == product.category.toLowerCase(),
    )) {
      return SearchMatchType.category;
    }
    return SearchMatchType.exact;
  }

  bool _identifierMatch(CatalogProduct product, String q) {
    final isBarcode = RegExp(r'^\d{8,14}$').hasMatch(q);
    final isModel = RegExp(r'[a-z]+\d|\d+[a-z]').hasMatch(q);
    if (product.barcode != null && product.barcode!.toLowerCase() == q) {
      return true;
    }
    for (final field in _productFields(product)) {
      if (field == q) return true;
      if (isBarcode && field.replaceAll(RegExp(r'\D+'), '') == q) return true;
      if (isModel && field.contains(q)) return true;
    }
    return false;
  }

  bool _semanticMatch(CatalogProduct product, String q) {
    const stop = {
      'for',
      'the',
      'a',
      'an',
      'of',
      'and',
      'or',
      'to',
      'in',
      'on',
      'near',
      'me',
      'nearby',
      'with',
      'from',
    };
    final qTokens =
        q
            .split(RegExp(r'[^a-z0-9]+'))
            .where((t) => t.length >= 2 && !stop.contains(t))
            .toList();
    if (qTokens.length < 2) return false;
    final hay =
        _productFields(product)
            .join(' ')
            .split(RegExp(r'[^a-z0-9]+'))
            .where((t) => t.length >= 2)
            .toSet();
    final overlap = qTokens.where(hay.contains).length;
    return overlap / qTokens.length >= 0.4;
  }

  int _relevance(
    CatalogProduct product,
    String q, [
    List<String> familyCats = const [],
  ]) {
    final name = product.name.toLowerCase();
    if (_identifierMatch(product, q)) return 0;
    if (name == q) return 0;
    if (name.startsWith(q)) return 1;
    if (name.contains(q)) return 2;
    if (product.aliases.any(
      (alias) => alias.toLowerCase() == q || alias.toLowerCase().contains(q),
    )) {
      return 3;
    }
    if (_semanticMatch(product, q)) return 4;
    if (familyCats.any(
      (cat) => cat.toLowerCase() == product.category.toLowerCase(),
    )) {
      return 5;
    }
    return 8;
  }

  Iterable<String> _productFields(CatalogProduct product) => [
    product.name,
    product.brand,
    product.category,
    product.packageSize,
    ...product.aliases,
    ...product.attributes.values,
  ].map((e) => e.toLowerCase());

  int _lev(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    if ((a.length - b.length).abs() > 2) return 99;
    final prev = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 0; i < a.length; i++) {
      var diag = i;
      prev[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final tmp = prev[j + 1];
        prev[j + 1] =
            a[i] == b[j] ? diag : 1 + min(min(diag, prev[j]), prev[j + 1]);
        diag = tmp;
      }
    }
    return prev[b.length];
  }

  double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_rad(lat1)) * cos(_rad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _rad(double d) => d * pi / 180;

  @override
  void dispose() {
    _radiusDebounce?.cancel();
    unawaited(stopLocationUpdates());
    super.dispose();
  }
}

class RecognitionSuggestion {
  RecognitionSuggestion(
    this.product,
    this.label,
    this.confidence, {
    this.unknownFields = const ['price', 'stock'],
    this.ocrText,
    this.suggestedName,
    this.suggestedCategory,
    this.suggestedBrand,
    this.suggestedPackageSize,
    this.suggestedAttributes = const {},
    this.isAiGenerated = false,
  });
  final CatalogProduct? product;
  final String label;
  final double confidence;
  final List<String> unknownFields;
  final String? ocrText;
  final String? suggestedName;
  final String? suggestedCategory;
  final String? suggestedBrand;
  final String? suggestedPackageSize;
  final Map<String, String> suggestedAttributes;
  final bool isAiGenerated;
}

class RecognizedObject {
  RecognizedObject({required this.label, required this.suggestions});
  final String label;
  final List<RecognitionSuggestion> suggestions;
}

class VisualSearchResult {
  VisualSearchResult({
    required this.suggestions,
    required this.hits,
    required this.uncertain,
    this.objects = const [],
  });
  final List<RecognitionSuggestion> suggestions;
  final List<SearchHit> hits;
  final bool uncertain;
  final List<RecognizedObject> objects;
}
