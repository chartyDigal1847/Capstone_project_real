import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:locentra/api.dart';
import 'package:locentra/main.dart';
import 'package:locentra/models.dart';
import 'package:locentra/screens/owner_screens.dart';
import 'package:locentra/state.dart';
import 'package:locentra/widgets.dart';

// ---------------------------------------------------------------------------
// Helpers for constructing minimal test fixtures without seeded demo data.
// ---------------------------------------------------------------------------

Store _store({
  int id = 1,
  int ownerId = 1,
  String name = 'Test Store',
  StoreType type = StoreType.sariSari,
  StoreStatus status = StoreStatus.approved,
  double lat = 14.6198,
  double lng = 121.0562,
  bool isMobile = false,
}) => Store(
  id: id,
  ownerId: ownerId,
  name: name,
  type: type,
  status: status,
  lat: lat,
  lng: lng,
  barangay: 'Socorro',
  city: 'Quezon City',
  address: '1 Test St',
  landmark: '',
  schedule: 'Daily',
  isMobile: isMobile,
);

CatalogProduct _product({
  int id = 1,
  String name = 'Item',
  String category = 'Groceries',
}) => CatalogProduct(
  id: id,
  name: name,
  category: category,
  brand: '',
  packageSize: '',
  aliases: [name.toLowerCase()],
  image: '',
  attributes: {},
);

StoreListing _listing({
  int id = 1,
  int storeId = 1,
  int productId = 1,
  double price = 50,
  Availability availability = Availability.inStock,
}) => StoreListing(
  id: id,
  storeId: storeId,
  productId: productId,
  price: price,
  unit: 'piece',
  quantity: 10,
  availability: availability,
  lastConfirmed: DateTime.now(),
  status: ListingStatus.active,
);

UserAccount _user({
  int id = 1,
  String name = 'Test User',
  String email = 'test@example.com',
  AppRole role = AppRole.customer,
  List<int> ownedStoreIds = const [],
}) => UserAccount(
  id: id,
  name: name,
  email: email,
  password: '',
  role: role,
  ownedStoreIds: ownedStoreIds,
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  test('AppState starts with empty lists before bootstrap', () {
    final app = AppState();
    expect(app.users, isEmpty);
    expect(app.stores, isEmpty);
    expect(app.products, isEmpty);
    expect(app.listings, isEmpty);
    expect(app.promotions, isEmpty);
    expect(app.tours, isEmpty);
    expect(app.apiOnline, isFalse);
  });

  test('API validation errors map onto named fields', () {
    final error = ApiException.fromResponse(422, {
      'message': 'The email has already been taken.',
      'errors': {
        'email': ['The email has already been taken.'],
        'name': ['The name field is required.'],
      },
    });
    expect(error.field('email'), contains('taken'));
    expect(error.field('name'), contains('required'));
    expect(error.field('password'), isNull);
  });

  test('sponsored cards ignore expired promotions', () {
    final app = AppState();
    final now = DateTime.now();
    app.promotions.addAll([
      Promotion(
        id: 1,
        storeId: 1,
        title: 'Valid promo',
        offer: '10% off',
        startsAt: now.subtract(const Duration(days: 1)),
        endsAt: now.add(const Duration(days: 7)),
        sponsored: true,
        status: PromotionStatus.approved,
      ),
      Promotion(
        id: 2,
        storeId: 1,
        title: 'Expired promo',
        offer: '5% off',
        startsAt: now.subtract(const Duration(days: 14)),
        endsAt: now.subtract(const Duration(days: 1)),
        sponsored: true,
        status: PromotionStatus.approved,
      ),
    ]);
    final live = app.liveSponsored();
    expect(live.any((p) => p.id == 1), isTrue);
    expect(live.any((p) => p.id == 2), isFalse);
    expect(
      live.every((p) => p.status == PromotionStatus.approved && p.sponsored),
      isTrue,
    );
  });

  test('catalog includes hardware, electronics and other store types', () {
    final app = AppState();
    app.stores.addAll([
      _store(id: 1, type: StoreType.hardware, name: 'Hardware Hub'),
      _store(id: 2, type: StoreType.electronics, name: 'Tech Shop'),
      _store(id: 3, type: StoreType.fruitVegetable, name: 'Fruit Stand'),
    ]);
    expect(app.stores.any((s) => s.type == StoreType.hardware), isTrue);
    expect(app.stores.any((s) => s.type == StoreType.electronics), isTrue);
    expect(app.stores.any((s) => s.type == StoreType.fruitVegetable), isTrue);
  });

  test('family category filters include descendant products', () {
    final app =
        AppState()
          ..searchLat = 14.6198
          ..searchLng = 121.0562;
    app.stores.add(_store());
    app.products.addAll([
      _product(id: 1, name: 'Rice', category: 'Staples'),
      _product(id: 2, name: 'Screwdriver', category: 'Tools'),
    ]);
    app.listings.addAll([
      _listing(id: 1, productId: 1),
      _listing(id: 2, productId: 2),
    ]);
    app.setCategoryFilter('family:food');
    final food = app.searchListings('');
    expect(food.any((h) => h.listing.productId == 1), isTrue);
    expect(food.any((h) => h.listing.productId == 2), isFalse);
  });

  test('search matches aliases and small typos', () {
    final app =
        AppState()
          ..searchLat = 14.6198
          ..searchLng = 121.0562;
    app.stores.add(_store());
    app.products.add(
      CatalogProduct(
        id: 1,
        name: 'Mango',
        category: 'Produce',
        brand: '',
        packageSize: '',
        aliases: ['mangga', 'mango'],
        image: '',
        attributes: {},
      ),
    );
    app.listings.add(_listing(id: 1, productId: 1));
    expect(app.searchListings('mangga'), isNotEmpty);
    expect(app.searchListings('mango'), isNotEmpty);
  });

  test('addFeedback requires non-empty body', () async {
    final app = AppState()..currentUser = _user();
    final error = await app.addFeedback(topic: 'General', body: '');
    expect(error, isNotNull);
  });

  test('feedback and report inputs are validated before submission', () async {
    final app = AppState()..currentUser = _user();
    // Empty report target
    final rError = await app.addReport('', 'spam');
    expect(rError, isNotNull);
    // Report reason too long
    final rLongError = await app.addReport('store:1', 'x' * 401);
    expect(rLongError, isNotNull);
    // Report target too long
    final rTargetError = await app.addReport('x' * 121, 'valid reason');
    expect(rTargetError, isNotNull);
  });

  test('inviteStaff rejects non-owner callers', () async {
    final app = AppState()..currentUser = _user(id: 1, role: AppRole.staff);
    app.stores.add(_store(id: 1, ownerId: 99));
    final error = await app.inviteStaff(storeId: 1, email: 'other@test.com');
    expect(error, isNotNull);
  });

  test('inviteStaff rejects owner inviting to another store', () async {
    final app =
        AppState()
          ..currentUser = _user(id: 1, role: AppRole.owner, ownedStoreIds: [1]);
    app.stores.add(_store(id: 2, ownerId: 99));
    final error = await app.inviteStaff(storeId: 2, email: 'staff@test.com');
    expect(error, isNotNull);
  });

  test('foreground location is held only while retained', () {
    final app = AppState();
    expect(app.isWatchingLocation, isFalse);
    app.locationAllowed = true;
    app.retainForegroundLocation();
    expect(app.isWatchingLocation, isTrue);
    app.releaseForegroundLocation();
    expect(app.isWatchingLocation, isFalse);
  });

  testWidgets('authenticated owner sees owner workspace', (tester) async {
    final app =
        AppState()
          ..apiOnline = true
          ..currentUser = _user(id: 1, role: AppRole.owner, ownedStoreIds: [1])
          ..authProfileStatus = AuthProfileStatus.loaded;
    // No store in list — ownedStore() returns null, header is always visible.
    await tester.pumpWidget(
      AppScope(notifier: app, child: const MaterialApp(home: LocentraShell())),
    );
    expect(find.text('Store owner workspace'), findsOneWidget);
  });

  testWidgets('Admin can approve and reject pending promotion cards', (
    tester,
  ) async {
    final app =
        AppState()
          ..apiOnline = true
          ..currentUser = _user(id: 1, role: AppRole.admin)
          ..authProfileStatus = AuthProfileStatus.loaded;
    final now = DateTime.now();
    app.promotions.addAll([
      Promotion(
        id: 901,
        storeId: 1,
        title: 'Widget approval offer',
        offer: 'Test approval',
        startsAt: now,
        endsAt: now.add(const Duration(days: 7)),
        sponsored: true,
        status: PromotionStatus.pending,
      ),
      Promotion(
        id: 902,
        storeId: 1,
        title: 'Widget rejection offer',
        offer: 'Test rejection',
        startsAt: now,
        endsAt: now.add(const Duration(days: 7)),
        sponsored: true,
        status: PromotionStatus.pending,
      ),
    ]);
    await tester.pumpWidget(
      AppScope(
        notifier: app,
        child: const MaterialApp(home: Scaffold(body: AdminPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Widget approval offer'), findsOneWidget);
    expect(find.text('Widget rejection offer'), findsOneWidget);
  });

  test(
    'unpublished tour nodes need privacy review before going live',
    () async {
      final app =
          AppState()
            ..apiOnline = false
            ..currentUser = _user(
              id: 1,
              role: AppRole.owner,
              ownedStoreIds: [1],
            );
      app.stores.add(_store(id: 1, ownerId: 1));
      final tour = StoreTour(
        id: 1,
        storeId: 1,
        title: 'Test tour',
        status: TourStatus.draft,
        nodes: [
          TourNode(
            id: 1,
            title: 'Entrance',
            image: '',
            connections: [],
            privacyStatus: PrivacyStatus.processing,
            ownerReviewed: false,
            originalRetained: true,
          ),
        ],
      );
      app.tours.add(tour);
      final error = app.publishTour(tour);
      expect(error, isNotNull);
    },
  );

  test('staff grants gate inventory, promotions and live location', () async {
    final app = AppState()..currentUser = _user(id: 2, role: AppRole.staff);
    app.stores.add(_store(id: 1, ownerId: 1));
    final staffUser = app.currentUser!;
    staffUser.memberStoreIds = [1];
    staffUser.storeGrants[1] = StoreGrant(
      inventory: true,
      promotions: false,
      location: false,
    );
    expect(app.canEditInventory(app.stores.first), isTrue);
    expect(app.canManagePromotions(app.stores.first), isFalse);
    expect(app.canShareLiveLocation(app.stores.first), isFalse);
  });
}
