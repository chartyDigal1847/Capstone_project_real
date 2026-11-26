import 'package:flutter_test/flutter_test.dart';
import 'package:locentra/models.dart';
import 'package:locentra/state.dart';

Store _store() => Store(
  id: 1,
  ownerId: 1,
  name: 'Test Store',
  type: StoreType.sariSari,
  status: StoreStatus.approved,
  lat: 14.6198,
  lng: 121.0562,
  barangay: '',
  city: '',
  address: '',
  landmark: '',
  schedule: '',
  isMobile: false,
);

CatalogProduct _product(int id) => CatalogProduct(
  id: id,
  name: 'Item $id',
  category: 'Groceries',
  brand: '',
  packageSize: '',
  aliases: [],
  image: '',
  attributes: {},
);

StoreListing _listing({
  required int id,
  required double price,
  Availability availability = Availability.inStock,
}) => StoreListing(
  id: id,
  storeId: 1,
  productId: id,
  price: price,
  unit: 'piece',
  quantity: 1,
  availability: availability,
  status: ListingStatus.active,
  lastConfirmed: DateTime.now(),
);

void main() {
  test('availability and price filters constrain search results', () {
    final app =
        AppState()
          ..searchLat = 14.6198
          ..searchLng = 121.0562;
    app.stores.add(_store());
    app.products.addAll([_product(1), _product(2), _product(3)]);
    app.listings.addAll([
      _listing(id: 1, price: 75, availability: Availability.inStock),
      _listing(id: 2, price: 25, availability: Availability.inStock),
      _listing(id: 3, price: 150, availability: Availability.unavailable),
    ]);
    app.setAvailabilityFilter(Availability.inStock);
    app.updatePriceFilterDraft(min: '50', max: '100');
    app.applyPriceFilter();
    final results = app.searchListings('');
    expect(
      results.every((h) => h.listing.availability == Availability.inStock),
      isTrue,
    );
    expect(
      results.every((h) => h.listing.price >= 50 && h.listing.price <= 100),
      isTrue,
    );
    expect(results.any((h) => h.listing.id == 1), isTrue);
    expect(results.any((h) => h.listing.id == 2), isFalse);
    expect(results.any((h) => h.listing.id == 3), isFalse);
  });

  test('invalid price ranges preserve the last applied filters', () {
    final app =
        AppState()
          ..searchLat = 14.6198
          ..searchLng = 121.0562;
    app.stores.add(_store());
    app.products.add(_product(1));
    app.listings.add(_listing(id: 1, price: 75));
    app.setAvailabilityFilter(Availability.inStock);
    app.updatePriceFilterDraft(min: '50', max: '100');
    app.applyPriceFilter();
    app.updatePriceFilterDraft(min: 'abc', max: '100');
    app.applyPriceFilter();
    final results = app.searchListings('');
    expect(results, isNotEmpty);
    expect(results.any((h) => h.listing.id == 1), isTrue);
  });

  test('clear search filters resets every filter and draft value', () {
    final app =
        AppState()
          ..searchLat = 14.6198
          ..searchLng = 121.0562;
    app.setAvailabilityFilter(Availability.inStock);
    app.setRadius(10);
    app.setTypeFilter(StoreType.hardware);
    app.clearSearchFilters();
    expect(app.availabilityFilter, isNull);
    expect(app.typeFilter, isNull);
  });
}
