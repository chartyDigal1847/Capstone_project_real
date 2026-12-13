import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';

import '../api.dart';
import '../map_view.dart';
import '../models.dart';
import 'owner_screens.dart';
import '../services/mapbox_location_search.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

String _distanceText(AppState app, double km) =>
    '${(km * (app.distanceInMiles ? 0.621371 : 1)).toStringAsFixed(1)} ${app.distanceInMiles ? 'mi' : 'km'}';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onSearch,
    required this.onMap,
    required this.onStore,
    required this.onLocation,
    required this.onCameraSearch,
    required this.onSaved,
    required this.onNotifications,
    this.tutorialTitleKey,
    this.tutorialSearchKey,
    this.tutorialCameraKey,
  });

  final VoidCallback onSearch;
  final VoidCallback onMap;
  final ValueChanged<Store> onStore;
  final VoidCallback onLocation;
  final VoidCallback onCameraSearch;
  final VoidCallback onSaved;
  final VoidCallback onNotifications;
  final GlobalKey? tutorialTitleKey;
  final GlobalKey? tutorialSearchKey;
  final GlobalKey? tutorialCameraKey;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    // Request location permission as soon as the home screen first appears.
    // addPostFrameCallback ensures the frame is fully rendered before the OS
    // dialog is shown, so the user sees the home screen, not a black screen.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = AppScope.of(context);
      // Only request if we don't already have a real device position.
      if (app.deviceLat == null) {
        app.requestForegroundLocation(startUpdates: true, autoFollow: true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final sponsored = app.liveSponsored();
    final stores = app.nearbyStores();
    final hot = app.hotStores().take(8).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        PageHeader(
          'Home',
          tutorialAnchorKey: widget.tutorialTitleKey,
          subtitle: app.searchAreaLabel,
          onSubtitleTap: widget.onLocation,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NotificationBell(onTap: widget.onNotifications),
              IconButton(
                onPressed: widget.onSaved,
                tooltip: 'Open your saved products and stores.',
                icon: Icon(
                  Icons.favorite_border,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
        const SeededDataBanner(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
          child: InkWell(
            key: widget.tutorialSearchKey,
            onTap: widget.onSearch,
            borderRadius: BorderRadius.circular(28),
            child: Tooltip(
              message: 'Search products, brands, categories, and local terms.',
              child: Container(
                height: 48,
                padding: const EdgeInsets.only(left: 16, right: 6),
                decoration: BoxDecoration(
                  color: appColor(context, paper),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: appColor(context, line)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.search,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search products, brands, aliases…',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    IconButton(
                      key: widget.tutorialCameraKey,
                      onPressed: widget.onCameraSearch,
                      tooltip: 'Find product suggestions from a photo.',
                      icon: Icon(
                        Icons.photo_camera_outlined,
                        color: appColor(context, leafDark),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // ── Category browse chips ─────────────────────────────────
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 0, 0),
          child: SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final family in browseFamilies)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(family.$1),
                      tooltip: 'Browse products in ${family.$1}.',
                      onPressed: () {
                        AppScope.of(context)
                          ..setCategoryFilter(familyFilterValue(family.$2))
                          ..applySearchDraft(family.$1);
                        widget.onSearch();
                      },
                      backgroundColor: appColor(context, paper),
                      side: BorderSide(color: appColor(context, line)),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (sponsored.isNotEmpty || hot.isNotEmpty) ...[
          const SizedBox(height: 8),
          SectionHeading(
            'Hot & sponsored',
            onTap: widget.onMap,
            action: 'Open map',
          ),
          SizedBox(
            height: 168,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: (sponsored.isNotEmpty ? sponsored.length : hot.length),
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, index) {
                if (sponsored.isNotEmpty) {
                  final promo = sponsored[index];
                  final store = app.storeById(promo.storeId);
                  if (store == null) return const SizedBox.shrink();
                  return SizedBox(
                    width: 220,
                    child: Stack(
                      children: [
                        StoreImageCard(
                          store: store,
                          distanceKm: app.distanceKm(
                            app.searchLat,
                            app.searchLng,
                            store.lat,
                            store.lng,
                          ),
                          badge: 'Sponsored',
                          width: 220,
                          height: 168,
                          onTap: () => widget.onStore(store),
                        ),
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 40,
                          child: Text(
                            promo.offer,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final store = hot[index];
                return StoreImageCard(
                  store: store,
                  distanceKm: app.distanceKm(
                    app.searchLat,
                    app.searchLng,
                    store.lat,
                    store.lng,
                  ),
                  badge: 'Popular',
                  onTap: () => widget.onStore(store),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 10),
        SectionHeading(
          'Stores near you',
          onTap: widget.onMap,
          action: 'Open map',
        ),
        if (stores.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: EmptyNote(
              'No participating stores in this area yet. Widen the radius in Search.',
            ),
          )
        else
          SizedBox(
            height: 188,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: stores.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, index) {
                final store = stores[index];
                return StoreImageCard(
                  store: store,
                  distanceKm: app.distanceKm(
                    app.searchLat,
                    app.searchLng,
                    store.lat,
                    store.lng,
                  ),
                  onTap: () => widget.onStore(store),
                );
              },
            ),
          ),
        const SizedBox(height: 18),
        const SectionHeading('Suggested from nearby stores'),
        ...stores.map((store) {
          final picks = app.listingsForStore(store.id).take(2).toList();
          if (picks.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
            child: SoftCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => widget.onStore(store),
                    child: Row(
                      children: [
                        NetworkPhoto(
                          store.image,
                          width: 40,
                          height: 40,
                          radius: 10,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '${store.type.label} · ${_distanceText(app, app.distanceKm(app.searchLat, app.searchLng, store.lat, store.lng))}',
                                style: TextStyle(
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...picks.map((listing) {
                    final product = app.productById(listing.productId);
                    if (product == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => widget.onStore(store),
                        child: Row(
                          children: [
                            NetworkPhoto(
                              product.image,
                              width: 52,
                              height: 52,
                              radius: 10,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    product.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${peso(listing.price)} / ${listing.unit} · ${availabilityLabel(listing.availability)}',
                                    style: TextStyle(
                                      color:
                                          Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.onProduct,
    required this.onStore,
    this.initialQuery = '',
    this.tutorialAnchorKey,
  });
  final ValueChanged<CatalogProduct> onProduct;
  final ValueChanged<Store> onStore;
  final String initialQuery;
  final GlobalKey? tutorialAnchorKey;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  late final controller = TextEditingController(text: widget.initialQuery);
  Timer? _debounce;
  String activeQuery = '';
  var _started = false;
  AppState? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    _app = app;
    if (app.searchDraft.isNotEmpty) {
      controller.text = app.searchDraft;
      activeQuery = app.searchDraft;
      app.searchDraft = '';
    }
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        AppScope.of(
          context,
        ).fetchSearch(activeQuery.isEmpty ? controller.text : activeQuery),
      );
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _app?.cancelSearch();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final query = activeQuery.isEmpty ? controller.text : activeQuery;
    final hits = app.remoteSearchHits ?? app.searchListings(query);
    final storeQuery = query.trim().toLowerCase();
    final nearbyStores =
        app.nearbyStores().where((store) {
          if (storeQuery.isEmpty) return true;
          final searchable =
              [
                store.name,
                store.type.label,
                store.barangay,
                store.city,
                store.address,
                store.landmark,
              ].join(' ').toLowerCase();
          return storeQuery
              .split(RegExp(r'\s+'))
              .where((term) => term.isNotEmpty)
              .every(searchable.contains);
        }).toList();
    final distanceLabel =
        app.searchLat != 0 || app.searchLng != 0
            ? ' within ${_distanceText(app, app.radiusKm)}'
            : '';
    final countLabel =
        app.searchResultsTruncated
            ? 'At least ${app.searchTotal} matching listings$distanceLabel'
            : app.searchTotal > 0
            ? '${hits.length} of ${app.searchTotal} participating listings$distanceLabel'
            : '${hits.length} participating listings$distanceLabel';

    final controls = <Widget>[
      const PageHeader('Search products'),
      if (app.searchBusy)
        LinearProgressIndicator(minHeight: 2, color: appColor(context, leaf)),
      if (app.searchNote.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  app.searchNote,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ),
              TextButton(
                onPressed: () => app.fetchSearch(query),
                child: Text('Retry'),
              ),
            ],
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: TextField(
          key: widget.tutorialAnchorKey,
          controller: controller,
          onChanged: (value) {
            setState(() {});
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 280), () {
              if (!mounted) return;
              setState(() => activeQuery = value);
              AppScope.of(context).fetchSearch(value);
            });
          },
          onSubmitted: (value) {
            setState(() => activeQuery = value);
            app.fetchSearch(value);
          },
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Name, brand, category, or local term',
            prefixIcon: Icon(
              Icons.search,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            suffixIcon:
                controller.text.isEmpty
                    ? null
                    : IconButton(
                      tooltip: 'Clear the current search text.',
                      onPressed: () {
                        controller.clear();
                        setState(() => activeQuery = '');
                        app.fetchSearch('');
                      },
                      icon: Icon(Icons.close, size: 18),
                    ),
          ),
        ),
      ),
      if (query.trim().isNotEmpty || app.aiSearchNote.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              if (app.aiSearchInterpreting)
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (app.aiSearchNote.isNotEmpty)
                Expanded(
                  child: Text(
                    app.aiSearchNote,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                )
              else
                const Spacer(),
              TextButton.icon(
                onPressed:
                    app.aiSearchInterpreting
                        ? null
                        : app.hasSearchIntent
                        ? app.clearSearchIntent
                        : () {
                          setState(() => activeQuery = query);
                          unawaited(app.interpretSearchIntent(query));
                        },
                icon: Icon(
                  app.hasSearchIntent
                      ? Icons.filter_alt_off
                      : Icons.auto_awesome,
                  size: 17,
                ),
                label: Text(
                  app.hasSearchIntent
                      ? 'Clear AI filters'
                      : 'Interpret with AI',
                ),
              ),
            ],
          ),
        ),
      const CatalogFilters(),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Text(
          countLabel,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '${nearbyStores.length} nearby ${nearbyStores.length == 1 ? 'store' : 'stores'} within ${_distanceText(app, app.radiusKm)} · ${app.searchAreaLabel}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ];

    if (hits.isEmpty && nearbyStores.isEmpty) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: Column(children: controls)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const EmptyNote(
                    'No participating seller listed this yet.\nTry another name, a parent category, or a wider radius.',
                    icon: Icons.search_off,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => app.setRadius(10),
                    child: Text('Widen to 10 km'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: app.clearSearchFilters,
                    child: Text('Clear filters'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () {
                      app.clearSearchFilters();
                      controller.clear();
                      setState(() => activeQuery = '');
                      app.fetchSearch('');
                    },
                    child: Text('Clear search and filters'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: Column(children: controls)),
        if (nearbyStores.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
              child: Text(
                storeQuery.isEmpty ? 'Nearby stores' : 'Matching stores nearby',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final store = nearbyStores[index];
                final distance = app.distanceKm(
                  app.searchLat,
                  app.searchLng,
                  store.lat,
                  store.lng,
                );
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    onTap: () => widget.onStore(store),
                    child: Row(
                      children: [
                        IconWell(
                          Icons.storefront_outlined,
                          color: appColor(context, leafDark),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.name,
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${store.type.label} · ${store.city}${store.barangay.isEmpty ? '' : ', ${store.barangay}'}',
                                style: TextStyle(
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '${_distanceText(app, distance)} away',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                );
              }, childCount: nearbyStores.length),
            ),
          ),
        ],
        if (hits.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
              child: Text(
                'Product listings',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        if (hits.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final hit = hits[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    onTap: () => widget.onProduct(hit.product),
                    child: Row(
                      children: [
                        NetworkPhoto(hit.product.image, width: 70, height: 70),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hit.product.name,
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              StatusChip(
                                matchTypeLabel(hit.matchType),
                                color:
                                    hit.matchType == SearchMatchType.exact
                                        ? appColor(context, leaf)
                                        : appColor(context, champagne),
                              ),
                              Text(
                                hit.store.name,
                                style: TextStyle(
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                '${peso(hit.listing.price)} / ${hit.listing.unit} · ${_distanceText(app, hit.distanceKm)}',
                                style: TextStyle(fontSize: 12),
                              ),
                              Text(
                                '${availabilityLabel(hit.listing.availability)} · ${freshness(hit.listing.lastConfirmed)}',
                                style: TextStyle(
                                  fontSize: 10,
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Open ${hit.store.name} seller details.',
                          onPressed: () => widget.onStore(hit.store),
                          icon: Icon(Icons.storefront_outlined),
                        ),
                      ],
                    ),
                  ),
                );
              }, childCount: hits.length),
            ),
          ),
        if (app.canLoadMoreSearch)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: OutlinedButton(
                onPressed:
                    app.searchBusy
                        ? null
                        : () => app.fetchSearch(query, nextPage: true),
                child: Text('Load more'),
              ),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 20)),
      ],
    );
  }
}

class MapPage extends StatefulWidget {
  const MapPage({
    super.key,
    required this.onStore,
    this.onRoute,
    this.tutorialAnchorKey,
  });
  final ValueChanged<Store> onStore;
  final ValueChanged<Store>? onRoute;
  final GlobalKey? tutorialAnchorKey;

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  final _areaSearchController = TextEditingController();
  List<MapboxLocationResult> _areaSuggestions = const [];
  String? _areaSearchError;
  bool _searchingArea = false;
  Store? selected;
  AppState? _app;
  var _permissionGranted = false;
  var _checkingPermission = false;
  var _asked = false;
  String _permissionMessage = 'Location access is required to use the map.';
  var _holdingLocation = false;

  @override
  void dispose() {
    _areaSearchController.dispose();
    if (_holdingLocation) _app?.releaseForegroundLocation();
    super.dispose();
  }

  Future<void> _searchArea(AppState app) async {
    final query = _areaSearchController.text.trim();
    if (query.length < 2) {
      setState(() {
        _areaSuggestions = const [];
        _areaSearchError = 'Enter at least 2 characters to search.';
      });
      return;
    }
    setState(() {
      _searchingArea = true;
      _areaSearchError = null;
      _areaSuggestions = const [];
    });
    try {
      final results = await searchMapboxLocations(
        query,
        latitude: app.searchLat,
        longitude: app.searchLng,
      );
      if (!mounted) return;
      setState(() {
        _areaSuggestions = results;
        if (results.isEmpty) _areaSearchError = 'No matching places found.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _areaSearchError = shortErrorMessage(error));
    } finally {
      if (mounted) setState(() => _searchingArea = false);
    }
  }

  Future<void> _goToMyLocation(AppState app) async {
    await app.requestForegroundLocation(startUpdates: true);
    if (!mounted) return;
    if (app.locationAllowed && app.deviceLat != null && app.deviceLng != null) {
      app.setFollowMyLocation(true);
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(app.locationNote)));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.of(context);
    if (_asked) return;
    _asked = true;
    _ensureLocationPermission(requestIfNeeded: true);
  }

  Future<void> _ensureLocationPermission({
    required bool requestIfNeeded,
  }) async {
    if (_checkingPermission) return;
    setState(() => _checkingPermission = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && requestIfNeeded) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        setState(() {
          _permissionGranted = true;
          _permissionMessage = '';
        });
        await _app?.requestForegroundLocation(startUpdates: true);
        if (!mounted) return;
        if (_app?.locationAllowed == true && !_holdingLocation) {
          _app?.retainForegroundLocation();
          _holdingLocation = true;
        }
      } else {
        setState(() {
          _permissionGranted = false;
          _permissionMessage =
              permission == LocationPermission.deniedForever
                  ? 'Location access is blocked. Enable it in app settings to use the map.'
                  : 'Allow foreground location access to use the map.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _permissionGranted = false;
          _permissionMessage = 'Could not check location access. Try again.';
        });
      }
    } finally {
      if (mounted) setState(() => _checkingPermission = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final stores = app.nearbyStores();
    final focusLat =
        app.followMyLocation ? (app.deviceLat ?? app.searchLat) : app.searchLat;
    final focusLng =
        app.followMyLocation ? (app.deviceLng ?? app.searchLng) : app.searchLng;
    if (!_permissionGranted) {
      return Column(
        children: [
          PageHeader('Map', tutorialAnchorKey: widget.tutorialAnchorKey),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: SoftCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const IconWell(Icons.location_on_outlined),
                      const SizedBox(height: 16),
                      Text(
                        'Location access required',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(_permissionMessage, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      PrimaryButton(
                        _checkingPermission
                            ? 'Checking…'
                            : 'Allow location access',
                        onPressed:
                            _checkingPermission
                                ? null
                                : () async {
                                  final permission =
                                      await Geolocator.checkPermission();
                                  if (permission ==
                                      LocationPermission.deniedForever) {
                                    await Geolocator.openAppSettings();
                                  } else {
                                    await _ensureLocationPermission(
                                      requestIfNeeded: true,
                                    );
                                  }
                                },
                      ),
                      if (_permissionMessage.contains('app settings')) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed:
                              () => _ensureLocationPermission(
                                requestIfNeeded: false,
                              ),
                          child: Text('Check permission again'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        PageHeader('Map', tutorialAnchorKey: widget.tutorialAnchorKey),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Column(
            children: [
              TextField(
                controller: _areaSearchController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _searchArea(app),
                decoration: InputDecoration(
                  hintText: 'Search an area or address',
                  prefixIcon: Icon(Icons.search),
                  suffixIcon:
                      _searchingArea
                          ? const Padding(
                            padding: EdgeInsets.all(14),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                          : IconButton(
                            tooltip: 'Search for this address or area.',
                            onPressed: () => _searchArea(app),
                            icon: Icon(Icons.arrow_forward),
                          ),
                  filled: true,
                  fillColor: appColor(context, paper),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: appColor(context, line)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: appColor(context, line)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(
                      color: appColor(context, leafDark),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              if (_areaSearchError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _areaSearchError!,
                      style: TextStyle(
                        color: appColor(context, clay),
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              if (_areaSuggestions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: SoftCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < _areaSuggestions.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.place_outlined),
                            title: Text(_areaSuggestions[i].name),
                            subtitle: Text(_areaSuggestions[i].placeName),
                            onTap: () {
                              final place = _areaSuggestions[i];
                              FocusScope.of(context).unfocus();
                              app.setManualCenter(
                                place.latitude,
                                place.longitude,
                                place.placeName,
                              );
                              setState(() {
                                _areaSearchController.text = place.name;
                                _areaSuggestions = const [];
                                _areaSearchError = null;
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const CatalogFilters(showCategory: false),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Stack(
            children: [
              LocalMapView(
                stores: stores,
                centerLat: focusLat,
                centerLng: focusLng,
                userLat: app.deviceLat ?? app.searchLat,
                userLng: app.deviceLng ?? app.searchLng,
                selectedId: selected?.id,
                onSelect: widget.onStore,
                followUser: app.followMyLocation,
                onUserPan: () {
                  if (app.followMyLocation) app.setFollowMyLocation(false);
                },
                height: 240,
              ),
              Positioned(
                right: 10,
                bottom: 28,
                child: Material(
                  color: appColor(context, paper),
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: IconButton(
                    tooltip: 'Center the map on your current location.',
                    onPressed: () => _goToMyLocation(app),
                    icon: Icon(
                      Icons.my_location,
                      color: appColor(context, leafDark),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              InfoBanner(app.locationNote, icon: Icons.my_location_outlined),
              const SizedBox(height: 12),
              if (selected != null)
                SoftCard(
                  onTap: () => widget.onStore(selected!),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selected!.name,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        '${selected!.type.label} · ${selected!.landmark}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      if (selected!.isMobile)
                        Text(
                          selected!.locationMode == LocationMode.live
                              ? 'Live public location'
                              : 'Regular selling area',
                          style: TextStyle(
                            fontSize: 11,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text('Tap for catalog, tour and in-app route preview'),
                      if (widget.onRoute != null)
                        TextButton(
                          onPressed: () => widget.onRoute!(selected!),
                          child: Text('Preview route in Locentra'),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              ...stores.map(
                (store) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SoftCard(
                    onTap: () => setState(() => selected = store),
                    child: Row(
                      children: [
                        IconWell(
                          Icons.place_outlined,
                          color:
                              store.id == selected?.id
                                  ? appColor(context, clay)
                                  : appColor(context, leafDark),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                store.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${store.type.label} · ${_distanceText(app, app.distanceKm(app.searchLat, app.searchLng, store.lat, store.lng))}',
                                style: TextStyle(
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SavedPage extends StatelessWidget {
  const SavedPage({
    super.key,
    required this.onProduct,
    required this.onStore,
    this.tutorialAnchorKey,
  });
  final ValueChanged<CatalogProduct> onProduct;
  final ValueChanged<Store> onStore;
  final GlobalKey? tutorialAnchorKey;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final stores =
        app.stores.where((s) => app.favoriteStoreIds.contains(s.id)).toList();
    final products =
        app.products
            .where((p) => app.favoriteProductIds.contains(p.id))
            .toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        PageHeader('Saved', tutorialAnchorKey: tutorialAnchorKey),
        const SectionHeading('Stores'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child:
              stores.isEmpty
                  ? const EmptyNote(
                    'Saved stores will appear here.',
                    icon: Icons.bookmark_border,
                  )
                  : SoftCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (var i = 0; i < stores.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          MenuRow(
                            icon: Icons.storefront_outlined,
                            title: stores[i].name,
                            subtitle: stores[i].type.label,
                            onTap: () => onStore(stores[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
        ),
        const SizedBox(height: 18),
        const SectionHeading('Products'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child:
              products.isEmpty
                  ? const EmptyNote(
                    'Saved products will appear here.',
                    icon: Icons.favorite_border,
                  )
                  : Column(
                    children: [
                      for (final p in products)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SoftCard(
                            onTap: () => onProduct(p),
                            child: Row(
                              children: [
                                NetworkPhoto(p.image, width: 52, height: 52),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    p.name,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right,
                                  color:
                                      Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
        ),
      ],
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.onLogout,
    required this.onAdmin,
    required this.onActivityLogs,
    required this.onFeedback,
    required this.onRegisterStore,
    this.tutorialAnchorKey,
  });
  final VoidCallback onLogout;
  final VoidCallback onAdmin;
  final VoidCallback onActivityLogs;
  final VoidCallback onFeedback;
  final VoidCallback onRegisterStore;
  final GlobalKey? tutorialAnchorKey;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final user = app.currentUser!;
    final profileName = user.name.trim();
    final profileInitial =
        profileName.isEmpty ? '?' : profileName.substring(0, 1).toUpperCase();
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        PageHeader('Profile', tutorialAnchorKey: tutorialAnchorKey),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SoftCard(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: appColor(context, leafDark),
                  child: Text(
                    profileInitial,
                    style: TextStyle(
                      color: Colors.white,
                      fontFamily: 'Georgia',
                      fontSize: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profileName.isEmpty ? 'Locentra user' : profileName,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 17,
                        ),
                      ),
                      Text(
                        '${user.email} · ${roleLabel(user.role)}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  secondary: Icon(
                    app.darkMode
                        ? Icons.dark_mode_outlined
                        : Icons.light_mode_outlined,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text(
                    'Dark mode',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('Use a darker color theme throughout the app'),
                  value: app.darkMode,
                  onChanged: app.setDarkMode,
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Nearby store distance',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        '${(app.radiusKm * (app.distanceInMiles ? 0.621371 : 1)).toStringAsFixed(1)} ${app.distanceInMiles ? 'mi' : 'km'}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Slider(
                  min: 0.5,
                  max: 25,
                  divisions: 49,
                  value: app.radiusKm.clamp(0.5, 25),
                  label:
                      '${(app.radiusKm * (app.distanceInMiles ? 0.621371 : 1)).toStringAsFixed(1)} ${app.distanceInMiles ? 'mi' : 'km'}',
                  onChanged: app.setRadius,
                ),
                SwitchListTile.adaptive(
                  secondary: Icon(
                    Icons.straighten,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: Text('Show distance in miles'),
                  subtitle: Text('Off shows kilometers'),
                  value: app.distanceInMiles,
                  onChanged: app.setDistanceUnit,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Stores within this distance of ${app.searchAreaLabel} will appear in nearby results.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (user.roleSelectionPending) ...[
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: _InitialGoogleRolePicker(),
          ),
        ],
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                if (user.role != AppRole.admin) ...[
                  MenuRow(
                    icon: Icons.flag_outlined,
                    title: 'Reports you filed',
                    subtitle:
                        '${app.reports.where((r) => r.userId == user.id).length} reports',
                    onTap: () {
                      final mine =
                          app.reports
                              .where((r) => r.userId == user.id)
                              .toList();
                      showDialog<void>(
                        context: context,
                        builder:
                            (ctx) => AlertDialog(
                              title: Text('Your reports'),
                              content:
                                  mine.isEmpty
                                      ? Text(
                                        'You have not filed any reports yet.',
                                      )
                                      : SizedBox(
                                        width: 340,
                                        child: ListView(
                                          shrinkWrap: true,
                                          children: [
                                            for (final r in mine)
                                              ListTile(
                                                dense: true,
                                                title: Text(
                                                  r.target,
                                                  style: TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 13,
                                                  ),
                                                ),
                                                subtitle: Text(
                                                  r.reason,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                trailing:
                                                    r.resolved
                                                        ? StatusChip(
                                                          'Resolved',
                                                          color: appColor(
                                                            context,
                                                            leaf,
                                                          ),
                                                        )
                                                        : StatusChip(
                                                          'Pending',
                                                          color: appColor(
                                                            context,
                                                            champagne,
                                                          ),
                                                        ),
                                              ),
                                          ],
                                        ),
                                      ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text('Close'),
                                ),
                              ],
                            ),
                      );
                    },
                  ),
                  const Divider(height: 1),
                  MenuRow(
                    icon: Icons.forum_outlined,
                    title: 'Feedback',
                    subtitle: 'Failed search, wrong pin, or stale stock',
                    onTap: onFeedback,
                  ),
                ],
                if (user.role == AppRole.customer) ...[
                  const Divider(height: 1),
                  MenuRow(
                    icon: Icons.storefront_outlined,
                    title: 'Apply as a business',
                    subtitle: 'Owner access is granted after review approval',
                    onTap: onRegisterStore,
                  ),
                ],
                const Divider(height: 1),
                MenuRow(
                  icon: Icons.shield_outlined,
                  title: 'Security and privacy',
                  subtitle: 'Account safety and privacy responsibilities',
                  onTap: () => _showSecurityGuidance(context),
                ),
                if (user.role != AppRole.admin) ...[
                  const Divider(height: 1),
                  MenuRow(
                    icon: Icons.report_gmailerrorred_outlined,
                    title: 'Report a security concern',
                    subtitle:
                        'Tell the team about suspected unauthorized access',
                    onTap: () => _showSecurityIncidentForm(context, app),
                  ),
                ],
                if (user.role == AppRole.admin) ...[
                  const Divider(height: 1),
                  MenuRow(
                    icon: Icons.history,
                    title: 'Activity logs',
                    subtitle: 'Review recent user and system actions',
                    onTap: onActivityLogs,
                  ),
                  const Divider(height: 1),
                  MenuRow(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Admin review',
                    onTap: onAdmin,
                  ),
                ],
                const Divider(height: 1),
                MenuRow(
                  icon: Icons.logout,
                  title: 'Sign out',
                  iconColor: appColor(context, clay),
                  onTap: onLogout,
                ),
                const Divider(height: 1),
                MenuRow(
                  icon: Icons.delete_forever_outlined,
                  title: 'Delete account',
                  subtitle: 'Permanently remove your Locentra account',
                  iconColor: appColor(context, clay),
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder:
                          (dialogContext) => AlertDialog(
                            title: Text('Delete your account?'),
                            content: Text(
                              'Your profile, saved favorites, reports, feedback and staff access will be removed. This cannot be undone.',
                            ),
                            actions: [
                              TextButton(
                                onPressed:
                                    () => Navigator.pop(dialogContext, false),
                                child: Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed:
                                    () => Navigator.pop(dialogContext, true),
                                child: Text('Delete account'),
                              ),
                            ],
                          ),
                    );
                    if (confirmed != true || !context.mounted) return;
                    final error = await app.deleteAccount();
                    if (!context.mounted) return;
                    if (error == null) {
                      onLogout();
                    } else {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(error)));
                    }
                  },
                ),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: InfoBanner(
            'Photos used for product recognition are suggestions only. Businesses confirm identity, price and stock. Locentra lists participating sellers, not every vendor in the Philippines. Lawful product categories such as groceries, hardware and electronics are supported. The 2D map, route preview and business-created 360° store tour stay inside the app. Customer location is used in the foreground only and is not stored as a movement history.',
          ),
        ),
      ],
    );
  }
}

class _InitialGoogleRolePicker extends StatefulWidget {
  const _InitialGoogleRolePicker();

  @override
  State<_InitialGoogleRolePicker> createState() =>
      _InitialGoogleRolePickerState();
}

class _InitialGoogleRolePickerState extends State<_InitialGoogleRolePicker> {
  AppRole selectedRole = AppRole.customer;
  bool saving = false;

  Future<void> _save() async {
    setState(() => saving = true);
    final message = await AppScope.of(
      context,
    ).chooseInitialGoogleRole(selectedRole);
    if (!mounted) return;
    if (message != null) {
      setState(() => saving = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose your account role',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 4),
        Text(
          'Choose this once for your Google account. You can select Customer or Store owner. After saving, it cannot be changed unless you delete this account and create another one.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Customers browse listings and save items. Store owners use business tools and submit stores for review.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 12,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: Text('Customer'),
              selected: selectedRole == AppRole.customer,
              onSelected:
                  saving
                      ? null
                      : (_) => setState(() => selectedRole = AppRole.customer),
            ),
            ChoiceChip(
              label: Text('Store owner'),
              selected: selectedRole == AppRole.owner,
              onSelected:
                  saving
                      ? null
                      : (_) => setState(() => selectedRole = AppRole.owner),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: saving ? null : _save,
            child:
                saving
                    ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : Text('Save role'),
          ),
        ),
      ],
    ),
  );
}

void _showSecurityGuidance(BuildContext context) {
  showDialog<void>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text('Security and privacy'),
          content: const SingleChildScrollView(
            child: Text(
              'Keep your sign-in credentials private and sign out on shared devices. '
              'Only submit information needed to use Locentra. Do not include passwords, '
              'verification codes, or payment details in reports. Your account role '
              'controls which business and administration features you can access. '
              'Report suspected unauthorized access promptly so the team can review it.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('Close'),
            ),
          ],
        ),
  );
}

Future<void> _showSecurityIncidentForm(
  BuildContext context,
  AppState app,
) async {
  final details = TextEditingController();
  final formKey = GlobalKey<FormState>();
  var submitting = false;
  await showDialog<void>(
    context: context,
    builder:
        (dialogContext) => StatefulBuilder(
          builder:
              (dialogContext, setDialogState) => AlertDialog(
                title: Text('Report a security concern'),
                content: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Describe what happened and when. Do not include passwords or verification codes.',
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: details,
                        minLines: 3,
                        maxLines: 6,
                        maxLength: 400,
                        decoration: const InputDecoration(
                          labelText: 'Incident details',
                        ),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          if (text.length < 10) {
                            return 'Enter at least 10 characters.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        submitting ? null : () => Navigator.pop(dialogContext),
                    child: Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed:
                        submitting
                            ? null
                            : () async {
                              if (!formKey.currentState!.validate()) return;
                              setDialogState(() => submitting = true);
                              final error = await app.addReport(
                                'Security incident',
                                details.text.trim(),
                              );
                              if (!dialogContext.mounted) return;
                              if (error != null) {
                                setDialogState(() => submitting = false);
                                ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(SnackBar(content: Text(error)));
                                return;
                              }
                              Navigator.pop(dialogContext);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Security concern submitted for administrator review.',
                                  ),
                                ),
                              );
                            },
                    child: Text(submitting ? 'Submitting…' : 'Submit report'),
                  ),
                ],
              ),
        ),
  );
  details.dispose();
}
