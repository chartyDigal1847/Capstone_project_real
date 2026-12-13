import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:panorama_viewer/panorama_viewer.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../map_view.dart';
import '../models.dart';
import '../services/directions_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class ProductDetailPage extends StatefulWidget {
  const ProductDetailPage({
    super.key,
    required this.product,
    required this.onBack,
    required this.onStore,
  });
  final CatalogProduct product;
  final VoidCallback onBack;
  final ValueChanged<Store> onStore;

  @override
  State<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends State<ProductDetailPage> {
  List<SearchHit>? _remoteHits;
  bool _loading = false;
  AppState? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.of(context);
    if (_remoteHits == null && !_loading) _loadRemote();
  }

  @override
  void dispose() {
    _app?.cancelSearch();
    super.dispose();
  }

  Future<void> _loadRemote() async {
    final app = AppScope.of(context);
    if (!app.apiOnline) return;
    setState(() => _loading = true);
    try {
      final envelope = await app.catalogRepo.searchListings({
        'q': widget.product.name,
        'lat': app.searchLat.toString(),
        'lng': app.searchLng.toString(),
        'radius_km': app.radiusKm.toString(),
      });
      if (!mounted) return;
      final rows = envelope['data'];
      if (rows is List) {
        final hits = <SearchHit>[];
        for (final row in rows) {
          try {
            final r = Map<String, dynamic>.from(row as Map);
            final p = productFromJson(
              Map<String, dynamic>.from(r['product'] as Map),
            );
            // Only show results for this exact product.
            if (p.id != widget.product.id &&
                p.name.toLowerCase() != widget.product.name.toLowerCase()) {
              continue;
            }
            hits.add(
              SearchHit(
                listing: listingFromJson(
                  Map<String, dynamic>.from(r['listing'] as Map),
                ),
                store: storeFromJson(
                  Map<String, dynamic>.from(r['store'] as Map),
                ),
                product: p,
                distanceKm: (r['distance_km'] as num?)?.toDouble() ?? 0,
                matchType: SearchMatchType.exact,
              ),
            );
          } catch (_) {}
        }
        setState(() {
          _remoteHits = hits;
          _loading = false;
        });
        return;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final localHits = app.listingsForProduct(widget.product.id);
    final hits = _remoteHits ?? localHits;
    final saved = app.favoriteProductIds.contains(widget.product.id);
    return ListView(
      children: [
        Stack(
          children: [
            NetworkPhoto(
              widget.product.image,
              height: 240,
              width: double.infinity,
              radius: 0,
            ),
            Positioned(
              top: 12,
              left: 8,
              child: IconButton.filledTonal(
                onPressed: widget.onBack,
                tooltip: 'Back to the previous screen.',
                icon: Icon(Icons.arrow_back),
              ),
            ),
            Positioned(
              top: 12,
              right: 8,
              child: IconButton.filledTonal(
                onPressed: () => app.toggleFavoriteProduct(widget.product.id),
                tooltip:
                    saved
                        ? 'Remove this product from Saved.'
                        : 'Save this product for later.',
                icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow(widget.product.category.toUpperCase()),
                    const SizedBox(height: 6),
                    Text(
                      widget.product.name,
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 28,
                        height: 1.1,
                      ),
                    ),
                    if (widget.product.brand.isNotEmpty)
                      Text(
                        widget.product.brand,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    Text(
                      widget.product.packageSize,
                      style: TextStyle(fontSize: 13),
                    ),
                    if (widget.product.attributes.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      for (final entry in widget.product.attributes.entries)
                        Text(
                          '${entry.key}: ${entry.value}',
                          style: TextStyle(
                            fontSize: 12,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                    const SizedBox(height: 10),
                    Text(
                      'Also searched as: ${widget.product.aliases.join(', ')}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Participating sellers',
                      style: TextStyle(fontFamily: 'Georgia', fontSize: 22),
                    ),
                  ),
                  if (_loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  if (!_loading && app.apiOnline)
                    IconButton(
                      icon: Icon(Icons.refresh, size: 20),
                      tooltip: 'Refresh sellers',
                      onPressed: _loadRemote,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (hits.isEmpty && !_loading)
                const EmptyNote(
                  'No approved nearby store has listed this product yet.',
                  icon: Icons.storefront_outlined,
                )
              else
                ...hits.map(
                  (hit) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      onTap: () => widget.onStore(hit.store),
                      child: Row(
                        children: [
                          NetworkPhoto(
                            hit.store.image,
                            width: 60,
                            height: 60,
                            radius: 10,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  hit.store.name,
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '${hit.store.type.label} · ${hit.distanceKm.toStringAsFixed(1)} km',
                                  style: TextStyle(
                                    color:
                                        Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  '${peso(hit.listing.price)} / ${hit.listing.unit} · ${availabilityLabel(hit.listing.availability)}',
                                ),
                                Text(
                                  freshness(hit.listing.lastConfirmed),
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
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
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

class StoreDetailPage extends StatelessWidget {
  const StoreDetailPage({
    super.key,
    required this.store,
    required this.onBack,
    required this.onProduct,
    required this.onTour,
    required this.onReport,
    required this.onRoute,
  });
  final Store store;
  final VoidCallback onBack;
  final ValueChanged<CatalogProduct> onProduct;
  final VoidCallback onTour;
  final VoidCallback onReport;
  final VoidCallback onRoute;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final catalog = app.listingsForStore(store.id);
    final tour = app.tourForStore(store.id);
    final saved = app.favoriteStoreIds.contains(store.id);
    return ListView(
      children: [
        Stack(
          children: [
            NetworkPhoto(
              store.image,
              height: 210,
              width: double.infinity,
              radius: 0,
            ),
            Positioned(
              top: 12,
              left: 8,
              child: IconButton.filledTonal(
                onPressed: onBack,
                tooltip: 'Back to the previous screen.',
                icon: Icon(Icons.arrow_back),
              ),
            ),
            Positioned(
              top: 12,
              right: 8,
              child: IconButton.filledTonal(
                onPressed: () => app.toggleFavoriteStore(store.id),
                tooltip:
                    saved
                        ? 'Remove this store from Saved.'
                        : 'Save this store for later.',
                icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusChip(storeStatusLabel(store.status)),
                    const SizedBox(height: 8),
                    Text(
                      store.name,
                      style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 28,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      store.type.label,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text('${store.address}, ${store.barangay}, ${store.city}'),
                    Text(
                      'Landmark: ${store.landmark}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(store.schedule, style: TextStyle(fontSize: 12)),
                    if (store.isMobile) ...[
                      const SizedBox(height: 8),
                      Text(
                        _vendorLocationCopy(store),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              LocalMapView(
                stores: [store],
                centerLat: store.lat,
                centerLng: store.lng,
                userLat: app.deviceLat ?? app.searchLat,
                userLng: app.deviceLng ?? app.searchLng,
                selectedId: store.id,
                height: 160,
              ),
              const SizedBox(height: 12),
              PrimaryButton('Preview route in Locentra', onPressed: onRoute),
              const Padding(
                padding: EdgeInsets.only(top: 10, bottom: 10),
                child: InfoBanner(
                  'The route stays on the Locentra map. An external map app is optional. Owner-created 360° tours are the immersive store view in this release.',
                  icon: Icons.map_outlined,
                ),
              ),
              if (tour != null)
                _TourPreviewCard(tour: tour, onOpen: onTour)
              else
                const EmptyNote(
                  'No published store tour yet.',
                  icon: Icons.threesixty_outlined,
                ),
              TextButton(
                onPressed: onReport,
                child: Text('Report a problem with this listing'),
              ),
              const SizedBox(height: 10),
              // ── Active promotions ──────────────────────────────────
              Builder(
                builder: (context) {
                  final now = DateTime.now();
                  final promos =
                      app.promotions
                          .where(
                            (p) =>
                                p.storeId == store.id &&
                                p.status == PromotionStatus.approved &&
                                !now.isBefore(p.startsAt) &&
                                !now.isAfter(p.endsAt),
                          )
                          .toList();
                  if (promos.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Promotions',
                        style: TextStyle(fontFamily: 'Georgia', fontSize: 22),
                      ),
                      const SizedBox(height: 8),
                      ...promos.map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SoftCard(
                            color: appColor(context, sand),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.campaign_outlined,
                                  color: appColor(context, leafDark),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              p.title,
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (p.sponsored)
                                            StatusChip(
                                              'Sponsored',
                                              color: appColor(
                                                context,
                                                champagne,
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        p.offer,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color:
                                              Theme.of(
                                                context,
                                              ).colorScheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                    ],
                  );
                },
              ),
              Text(
                'Sold here',
                style: TextStyle(fontFamily: 'Georgia', fontSize: 22),
              ),
              const SizedBox(height: 8),
              const InfoBanner(
                'These are this store’s listings only.',
                icon: Icons.inventory_2_outlined,
              ),
              const SizedBox(height: 12),
              if (catalog.isEmpty)
                const EmptyNote(
                  'This store has not published products yet.',
                  icon: Icons.inventory_2_outlined,
                )
              else
                ...catalog.map((listing) {
                  final product = app.productById(listing.productId);
                  if (product == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SoftCard(
                      onTap: () => onProduct(product),
                      child: Row(
                        children: [
                          NetworkPhoto(
                            product.image,
                            width: 72,
                            height: 72,
                            radius: 12,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '${peso(listing.price)} / ${listing.unit}',
                                  style: TextStyle(fontSize: 13),
                                ),
                                Text(
                                  '${availabilityLabel(listing.availability)} · ${freshness(listing.lastConfirmed)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color:
                                        Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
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
      ],
    );
  }
}

class TourViewerPage extends StatefulWidget {
  const TourViewerPage({super.key, required this.tour, required this.onBack});
  final StoreTour tour;
  final VoidCallback onBack;

  @override
  State<TourViewerPage> createState() => _TourViewerPageState();
}

class _TourViewerPageState extends State<TourViewerPage> {
  late int nodeId = widget.tour.nodes.first.id;
  String? _mediaUrl;
  Map<String, String>? _mediaHeaders;
  String? _mediaError;
  bool _loadingMedia = true;
  bool _startedMediaLookup = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startedMediaLookup) {
      return;
    }
    _startedMediaLookup = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadCurrentMedia(nodeId);
    });
  }

  Future<void> _loadCurrentMedia(int targetNodeId) async {
    final node = widget.tour.nodes.firstWhere(
      (item) => item.id == targetNodeId,
    );
    final app = AppScope.of(context);
    if (!app.apiOnline) {
      if (mounted) {
        setState(() {
          _mediaUrl = node.image;
          _mediaHeaders = null;
          _loadingMedia = false;
        });
      }
      return;
    }
    setState(() {
      _mediaUrl = null;
      _mediaHeaders = null;
      _mediaError = null;
      _loadingMedia = true;
    });
    try {
      final result =
          await app.api.get(
                '/tours/${widget.tour.id}/nodes/$targetNodeId/public-media',
              )
              as Map;
      if (!mounted || nodeId != targetNodeId) return;
      final url = result['url'];
      final token = result['token'];
      if (url is! String || token is! String || url.isEmpty || token.isEmpty) {
        throw StateError('Published panorama access was not granted.');
      }
      setState(() {
        _mediaUrl = url;
        _mediaHeaders = {'X-Gateway-Authorization': 'Bearer $token'};
        _loadingMedia = false;
      });
    } catch (error) {
      debugPrint('[panorama-load] error node=$targetNodeId: $error');
      if (mounted && nodeId == targetNodeId) {
        setState(() {
          _mediaError = shortErrorMessage(
            error,
            fallback: 'Could not load panorama. Tap to retry.',
          );
          _loadingMedia = false;
        });
      }
    }
  }

  void _selectNode(int targetNodeId) {
    setState(() {
      nodeId = targetNodeId;
      _mediaError = null;
    });
    _loadCurrentMedia(targetNodeId);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final node = widget.tour.nodes.firstWhere((n) => n.id == nodeId);
    final displayUrl = app.apiOnline ? (_mediaUrl ?? '') : node.image;
    final connections =
        node.connections
            .where((id) => widget.tour.nodes.any((item) => item.id == id))
            .toList()
          ..sort();
    final previousId = connections.where((id) => id < node.id).lastOrNull;
    final nextId = connections.where((id) => id > node.id).firstOrNull;
    final leftTarget =
        previousId ??
        (nextId == null && connections.length > 1 ? connections.last : null);
    final rightTarget =
        nextId ??
        (leftTarget == null && connections.isNotEmpty
            ? connections.first
            : null);
    return Column(
      children: [
        PageHeader(widget.tour.title, onBack: widget.onBack),
        Expanded(
          child: ClipRect(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRect(
                  child: ColoredBox(
                    color: Colors.black,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child:
                          _loadingMedia
                              ? const Center(
                                key: ValueKey('loading-panorama'),
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              )
                              : _mediaError != null
                              ? GestureDetector(
                                key: ValueKey('error-panorama'),
                                onTap: () {
                                  setState(() {
                                    _mediaError = null;
                                    _loadingMedia = true;
                                  });
                                  _loadCurrentMedia(nodeId);
                                },
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.threesixty,
                                          color: Colors.white54,
                                          size: 48,
                                        ),
                                        const SizedBox(height: 12),
                                        Text(
                                          _mediaError!,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Tap to retry',
                                          style: TextStyle(
                                            color: Colors.white38,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              : displayUrl.trim().isEmpty
                              ? const SizedBox.expand(
                                key: ValueKey('empty-panorama'),
                              )
                              : PanoramaViewer(
                                key: ValueKey('panorama-$nodeId-$displayUrl'),
                                latitude: -10,
                                zoom: .85,
                                minZoom: .85,
                                sensitivity: 1.0,
                                maxZoom: 3.0,
                                child: Image(
                                  image: panoramaImageProvider(
                                    displayUrl,
                                    headers: _mediaHeaders,
                                  ),
                                  fit: BoxFit.cover,
                                ),
                              ),
                    ),
                  ),
                ),
                if (_loadingMedia)
                  const Center(child: CircularProgressIndicator())
                else if (displayUrl.trim().isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: EmptyNote(
                        'This viewpoint has no published panorama yet.',
                        icon: Icons.hide_image_outlined,
                      ),
                    ),
                  ),
                if (leftTarget != null)
                  Positioned(
                    left: 14,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _TourDirectionButton(
                        icon: Icons.arrow_back_rounded,
                        destination:
                            widget.tour.nodes
                                .firstWhere((item) => item.id == leftTarget)
                                .title,
                        onPressed: () => _selectNode(leftTarget),
                      ),
                    ),
                  ),
                if (rightTarget != null)
                  Positioned(
                    right: 14,
                    top: 0,
                    bottom: 0,
                    child: Center(
                      child: _TourDirectionButton(
                        icon: Icons.arrow_forward_rounded,
                        destination:
                            widget.tour.nodes
                                .firstWhere((item) => item.id == rightTarget)
                                .title,
                        onPressed: () => _selectNode(rightTarget),
                      ),
                    ),
                  ),
                Positioned(
                  top: 14,
                  left: 14,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: .55),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.threesixty, color: Colors.white, size: 18),
                          SizedBox(width: 6),
                          Text('360°', style: TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 24,
                  child: SoftCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          node.title,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Drag to look around · tap an arrow to move to a connected viewpoint',
                          style: TextStyle(
                            fontSize: 11,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TourPreviewCard extends StatefulWidget {
  const _TourPreviewCard({required this.tour, required this.onOpen});

  final StoreTour tour;
  final VoidCallback onOpen;

  @override
  State<_TourPreviewCard> createState() => _TourPreviewCardState();
}

class _TourPreviewCardState extends State<_TourPreviewCard> {
  String? _url;
  Map<String, String>? _headers;
  bool _loading = true;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadPreview());
  }

  Future<void> _loadPreview() async {
    if (widget.tour.nodes.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final node = widget.tour.nodes.first;
    final app = AppScope.of(context);
    if (!app.apiOnline) {
      if (mounted) {
        setState(() {
          _url = node.image;
          _loading = false;
        });
      }
      return;
    }
    try {
      final result =
          await app.api.get(
                '/tours/${widget.tour.id}/nodes/${node.id}/public-media',
              )
              as Map;
      final url = result['url'];
      final token = result['token'];
      if (!mounted) return;
      if (url is String &&
          token is String &&
          url.isNotEmpty &&
          token.isNotEmpty) {
        setState(() {
          _url = url;
          _headers = {'X-Gateway-Authorization': 'Bearer $token'};
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (error) {
      debugPrint('[panorama-preview] error tour=${widget.tour.id}: $error');
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasPreview = _url != null && _url!.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Semantics(
        button: true,
        label: 'Interactive 360 degree store tour preview. Tap to explore.',
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: GestureDetector(
            onTap: _loading ? null : widget.onOpen,
            child: SizedBox(
              height: 230,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasPreview)
                    PanoramaViewer(
                      key: ValueKey('tour-preview-${widget.tour.id}-$_url'),
                      latitude: -10,
                      zoom: .85,
                      sensitivity: 1.0,
                      minZoom: .85,
                      maxZoom: 2.5,
                      latSegments: 48,
                      lonSegments: 96,
                      child: Image(
                        image: panoramaImageProvider(_url!, headers: _headers),
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Center(
                      child:
                          _loading
                              ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                              : const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.threesixty,
                                    color: Colors.white,
                                    size: 36,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    '360° tour preview',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ],
                              ),
                    ),
                  IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: .42),
                            Colors.transparent,
                            Colors.transparent,
                            Colors.black.withValues(alpha: .55),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .58),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.threesixty,
                              size: 17,
                              color: Colors.white,
                            ),
                            SizedBox(width: 5),
                            Text(
                              '360° preview',
                              style: TextStyle(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 14,
                    bottom: 12,
                    child: Text(
                      hasPreview
                          ? 'Drag to look around · Tap to explore'
                          : 'Tap to explore the store tour',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        shadows: [Shadow(color: Colors.black54, blurRadius: 5)],
                      ),
                    ),
                  ),
                  Positioned(
                    right: 8,
                    bottom: 4,
                    child: IconButton.filled(
                      onPressed: widget.onOpen,
                      tooltip: 'Explore store tour',
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black.withValues(alpha: .62),
                        foregroundColor: Colors.white,
                      ),
                      icon: Icon(Icons.arrow_forward_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TourDirectionButton extends StatelessWidget {
  const _TourDirectionButton({
    required this.icon,
    required this.destination,
    required this.onPressed,
  });

  final IconData icon;
  final String destination;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Go to $destination',
    child: Material(
      color: Colors.black.withValues(alpha: .58),
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        tooltip: 'Go to $destination',
        color: Colors.white,
        iconSize: 30,
        icon: Icon(icon),
      ),
    ),
  );
}

String _vendorLocationCopy(Store store) {
  return switch (store.locationMode) {
    LocationMode.live =>
      'Mobile vendor · live public location is on${store.locationUpdatedAt == null ? '' : ' · updated ${freshness(store.locationUpdatedAt!)}'}.',
    LocationMode.stale =>
      'Mobile vendor · live session expired. Showing the regular selling area.',
    LocationMode.regular =>
      'Mobile vendor · regular selling area. Live sharing is off.',
    LocationMode.fixed => 'Mobile vendor · registered pin.',
  };
}

class RoutePreviewPage extends StatefulWidget {
  const RoutePreviewPage({
    super.key,
    required this.store,
    required this.onBack,
  });
  final Store store;
  final VoidCallback onBack;

  @override
  State<RoutePreviewPage> createState() => _RoutePreviewPageState();
}

class _RoutePreviewPageState extends State<RoutePreviewPage> {
  RoutePreview? preview;
  String? error;
  var loading = true;
  var navigating = false;
  var _holdingLocation = false;
  AppState? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.of(context);
    if (_holdingLocation) return;
    _holdingLocation = true;
    _app!.retainForegroundLocation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    if (_holdingLocation) _app?.releaseForegroundLocation();
    super.dispose();
  }

  Future<void> _load() async {
    final app = AppScope.of(context);
    try {
      final result = await app.previewRoute(
        destLat: widget.store.lat,
        destLng: widget.store.lng,
      );
      if (!mounted) return;
      setState(() {
        preview = result;
        loading = false;
      });
    } on DirectionsException catch (routeError) {
      if (!mounted) return;
      setState(() {
        error = routeError.message;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        error = 'Could not build a route preview.';
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final route = preview?.coordinates ?? const <GeoPoint>[];
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        PageHeader('Route preview', onBack: widget.onBack),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LocalMapView(
            stores: [widget.store],
            centerLat:
                navigating
                    ? (app.deviceLat ?? app.searchLat)
                    : widget.store.lat,
            centerLng:
                navigating
                    ? (app.deviceLng ?? app.searchLng)
                    : widget.store.lng,
            userLat: app.deviceLat ?? app.searchLat,
            userLng: app.deviceLng ?? app.searchLng,
            selectedId: widget.store.id,
            route: route,
            followUser: navigating,
            height: 280,
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SoftCard(
            child:
                loading
                    ? Text('Drawing the route on the Locentra map…')
                    : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.store.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        if (preview != null) ...[
                          Text(
                            '${preview!.distanceKm.toStringAsFixed(1)} km${preview!.durationMinutes == null ? '' : ' · ${preview!.durationMinutes} min'}',
                          ),
                          Text(
                            'Road route from ${preview!.provider}. Turn-by-turn voice guidance is not included.',
                            style: TextStyle(
                              color:
                                  Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                        if (error != null)
                          Text(
                            error!,
                            style: TextStyle(color: appColor(context, clay)),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          navigating
                              ? 'Following your position on the Locentra map. Turn-by-turn voice guidance is a later enhancement.'
                              : 'Stay inside Locentra to preview this route.',
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: PrimaryButton(
            navigating ? 'Stop following' : 'Start in-app navigation',
            onPressed: () async {
              if (navigating) {
                app.setFollowMyLocation(false);
                setState(() => navigating = false);
                return;
              }
              await app.requestForegroundLocation(startUpdates: true);
              app.setFollowMyLocation(true);
              if (!mounted) return;
              setState(() => navigating = true);
            },
          ),
        ),
        TextButton(
          onPressed: () {
            final uri = Uri.parse(
              'https://www.openstreetmap.org/directions?from=${app.searchLat},${app.searchLng}&to=${widget.store.lat},${widget.store.lng}',
            );
            launchUrl(uri, mode: LaunchMode.externalApplication);
          },
          child: Text('Optional: open in an external map app'),
        ),
      ],
    );
  }
}

class LocationPage extends StatelessWidget {
  const LocationPage({super.key, required this.onBack, required this.onStore});
  final VoidCallback onBack;
  final ValueChanged<Store> onStore;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        PageHeader('Search area', onBack: onBack),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: InfoBanner(app.locationNote, icon: Icons.privacy_tip_outlined),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LocalMapView(
            stores:
                app.stores
                    .where((s) => s.status == StoreStatus.approved)
                    .toList(),
            centerLat: app.searchLat,
            centerLng: app.searchLng,
            userLat: app.deviceLat,
            userLng: app.deviceLng,
            onSelect: onStore,
            onPick:
                (lat, lng) => app.setManualCenter(
                  lat,
                  lng,
                  'Pinned area (${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)})',
                ),
            height: 280,
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: PrimaryButton(
            'Use my current location',
            onPressed: () => app.requestForegroundLocation(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: OutlinedButton(
            onPressed: app.useApproximateLocation,
            child: Text('Use approximate location'),
          ),
        ),
        TextButton(
          onPressed: app.denyLocation,
          child: Text('Keep using a manual area'),
        ),
      ],
    );
  }
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.target, required this.onBack});
  final String target;
  final VoidCallback onBack;

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final reason = TextEditingController();
  bool submitting = false;

  @override
  void dispose() {
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        PageHeader('Report listing', onBack: widget.onBack),
        SoftCard(
          child: Text(
            widget.target,
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ),
        const SizedBox(height: 12),
        SoftCard(
          child: LabeledField(
            'What is wrong?',
            reason,
            maxLines: 4,
            maxLength: 400,
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          submitting ? 'Submitting report…' : 'Submit report',
          onPressed:
              submitting
                  ? null
                  : () async {
                    if (reason.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Describe the issue before submitting.',
                          ),
                        ),
                      );
                      return;
                    }
                    setState(() => submitting = true);
                    final error = await app.addReport(
                      widget.target,
                      reason.text.trim(),
                    );
                    if (!context.mounted) return;
                    setState(() => submitting = false);
                    if (error != null) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text(error)));
                      return;
                    }
                    widget.onBack();
                  },
        ),
      ],
    );
  }
}

class CameraSearchPage extends StatefulWidget {
  const CameraSearchPage({
    super.key,
    required this.onBack,
    required this.onProduct,
    required this.onStore,
    this.tutorialAnchorKey,
  });
  final VoidCallback onBack;
  final ValueChanged<CatalogProduct> onProduct;
  final ValueChanged<Store> onStore;
  final GlobalKey? tutorialAnchorKey;

  @override
  State<CameraSearchPage> createState() => _CameraSearchPageState();
}

class _CameraSearchPageState extends State<CameraSearchPage> {
  bool loading = false;
  VisualSearchResult? result;
  String? selectedObject;
  AppState? _app;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _app = AppScope.of(context);
  }

  @override
  void dispose() {
    _app?.cancelRecognition();
    super.dispose();
  }

  List<RecognitionSuggestion> get _visibleSuggestions {
    final current = result;
    if (current == null) return const [];
    if (selectedObject == null || current.objects.length <= 1) {
      return current.suggestions;
    }
    return [
      for (final object in current.objects)
        if (object.label == selectedObject) ...object.suggestions,
    ];
  }

  List<SearchHit> get _visibleHits {
    final current = result;
    if (current == null) return const [];
    final ids = {
      for (final suggestion in _visibleSuggestions)
        if (suggestion.product != null) suggestion.product!.id,
    };
    if (ids.isEmpty) return current.hits;
    return [
      for (final hit in current.hits)
        if (ids.contains(hit.product.id)) hit,
    ];
  }

  Future<void> _lookup(String hint, {String? image}) async {
    setState(() => loading = true);
    final next = await AppScope.of(
      context,
    ).visualSearch(hint: hint, image: image);
    if (!mounted) return;
    setState(() {
      loading = false;
      result = next;
      selectedObject =
          next.objects.length > 1 ? next.objects.first.label : null;
    });
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
      );
      if (file == null) return;
      String? image;
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty && bytes.length <= 1500000) {
          image = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        }
      } catch (_) {}
      await _lookup(
        file.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' '),
        image: image,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Camera unavailable. Try a sample photo.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        PageHeader(
          'Photo search',
          onBack: widget.onBack,
          tutorialAnchorKey: widget.tutorialAnchorKey,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 20),
          child: InfoBanner(
            'A photo suggests likely products, then Locentra searches participating listings nearby. It does not invent stock a store has not reported.',
            icon: Icons.photo_camera_outlined,
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SoftCard(
            child: CaptureActions(
              onCamera: () => _pick(ImageSource.camera),
              onGallery: () => _pick(ImageSource.gallery),
            ),
          ),
        ),
        if (loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SoftCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final key in const [
                  'mango',
                  'oil',
                  'sardines',
                  'hammer',
                  'mango and oil',
                  'unknown',
                ]) ...[
                  if (key != 'mango') const Divider(height: 1),
                  MenuRow(
                    icon: Icons.image_outlined,
                    title: 'Photo: $key',
                    onTap: () => _lookup(key),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (result != null) ...[
          const SectionHeading('Suggested identity'),
          if (result!.objects.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final object in result!.objects)
                    ChoiceChip(
                      label: Text(object.label),
                      selected: selectedObject == object.label,
                      onSelected:
                          (_) => setState(() => selectedObject = object.label),
                    ),
                ],
              ),
            ),
          if (result!.uncertain)
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: InfoBanner(
                'Match is uncertain. Showing similar participating listings when possible.',
                icon: Icons.help_outline,
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SoftCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < _visibleSuggestions.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    MenuRow(
                      icon: Icons.auto_awesome_outlined,
                      title: _visibleSuggestions[i].label,
                      subtitle:
                          'Confidence ${(_visibleSuggestions[i].confidence * 100).round()}%',
                      onTap:
                          _visibleSuggestions[i].product == null
                              ? null
                              : () => widget.onProduct(
                                _visibleSuggestions[i].product!,
                              ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SectionHeading('Nearby participating listings'),
          if (_visibleHits.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: EmptyNote(
                'No participating seller listed a match in this search area.',
                icon: Icons.search_off,
              ),
            )
          else
            ..._visibleHits.map(
              (hit) => Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: SoftCard(
                  onTap: () => widget.onStore(hit.store),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hit.product.name,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${hit.store.name} · ${peso(hit.listing.price)} / ${hit.listing.unit} · ${hit.distanceKm.toStringAsFixed(1)} km',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
