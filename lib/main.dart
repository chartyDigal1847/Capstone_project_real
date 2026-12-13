import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import 'mapbox_config.dart';
import 'models.dart';
import 'screens/auth_screens.dart';
import 'screens/customer_screens.dart';
import 'screens/detail_screens.dart';
import 'screens/owner_screens.dart';
import 'state.dart';
import 'theme.dart';
import 'tutorial.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (hasMapboxPublicToken) {
    MapboxOptions.setAccessToken(mapboxAccessToken);
    debugPrint('Mapbox public token loaded from --dart-define');
  }
  runApp(const LocentraRoot());
}

class LocentraRoot extends StatefulWidget {
  const LocentraRoot({super.key});

  @override
  State<LocentraRoot> createState() => _LocentraRootState();
}

class _LocentraRootState extends State<LocentraRoot> {
  late final AppState state;
  late final ValueNotifier<ThemeMode> _themeMode;
  Timer? _catalogRefreshTimer;

  @override
  void initState() {
    super.initState();
    state = AppState();
    _themeMode = ValueNotifier(_themeModeFor(state.darkMode));
    state.addListener(_syncThemeMode);
    // Demo/widget-test roots are intentionally offline and must never initialize
    // a Firebase project. The production app entry point passes false and
    // requires explicit emulator configuration in debug builds.
    state.bootstrap();
    _catalogRefreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (state.signedIn) state.refreshCatalog();
    });
  }

  @override
  void dispose() {
    _catalogRefreshTimer?.cancel();
    state.removeListener(_syncThemeMode);
    _themeMode.dispose();
    state.dispose();
    super.dispose();
  }

  ThemeMode _themeModeFor(bool darkMode) =>
      darkMode ? ThemeMode.dark : ThemeMode.light;

  void _syncThemeMode() {
    final nextMode = _themeModeFor(state.darkMode);
    if (_themeMode.value != nextMode) _themeMode.value = nextMode;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: _themeMode,
      child: const LocentraShell(),
      builder:
          (context, themeMode, shell) => AppScope(
            notifier: state,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Locentra',
              theme: locentraTheme(),
              darkTheme: locentraDarkTheme(),
              themeMode: themeMode,
              builder: (context, child) {
                // ignore: deprecated_member_use
                return MaterialUiCompatibilityBridge(child: child!);
              },
              home: shell!,
            ),
          ),
    );
  }
}

enum AuthView { welcome, login, register }

enum OverlayView {
  none,
  product,
  store,
  tour,
  location,
  report,
  cameraSearch,
  registerStore,
  addProduct,
  inventory,
  promotions,
  tourEditor,
  staff,
  storePin,
  feedback,
  admin,
  activityLogs,
  route,
  notifications,
}

class LocentraShell extends StatefulWidget {
  const LocentraShell({super.key});
  @override
  State<LocentraShell> createState() => _LocentraShellState();
}

class _LocentraShellState extends State<LocentraShell> {
  AuthView authView = AuthView.welcome;
  int tab = 0;
  OverlayView overlay = OverlayView.none;
  CatalogProduct? product;
  Store? store;
  StoreTour? tour;
  String reportTarget = '';

  // For "press back again to exit" behaviour on the root tab.
  DateTime? _lastBackPress;

  // One-shot: request location as soon as the user is fully signed in,
  // before they tap the Map tab.
  bool _locationRequestedAtStartup = false;
  bool _notificationPromptShown = false;
  String? _tutorialIntroQueuedUid;
  bool _tutorialShowing = false;

  final _homeTitleKey = GlobalKey();
  final _homeSearchKey = GlobalKey();
  final _homeCameraKey = GlobalKey();
  final _cameraSearchKey = GlobalKey();
  final _ownerToolsKey = GlobalKey();
  final _searchFeatureKey = GlobalKey();
  final _mapFeatureKey = GlobalKey();
  final _savedFeatureKey = GlobalKey();
  final _profileFeatureKey = GlobalKey();
  final _inventoryFeatureKey = GlobalKey();
  final _scanFeatureKey = GlobalKey();
  final _promotionsFeatureKey = GlobalKey();
  final _adminFeatureKey = GlobalKey();
  final _adminPromotionsKey = GlobalKey();
  final _customerMapTabKey = GlobalKey();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    // Fire once the profile is verified so we ask for permission when the
    // home screen first appears, not only when the user opens the map tab.
    if (_locationRequestedAtStartup && !app.signedIn) {
      // Reset after sign-out so the next sign-in requests location again.
      _locationRequestedAtStartup = false;
      _notificationPromptShown = false;
      return;
    }
    if (!_locationRequestedAtStartup && app.profileVerified) {
      _locationRequestedAtStartup = true;
      // Run after the current frame so the OS permission dialog appears
      // above a fully rendered home screen, not during a build cycle.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        app.requestForegroundLocation(startUpdates: true, autoFollow: true);
      });
    }
    if (!_notificationPromptShown && app.profileVerified) {
      _notificationPromptShown = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _askNotificationPermission(app);
        await Future<void>.delayed(const Duration(milliseconds: 250));
        await _showHomeTutorial(app);
      });
    }
  }

  Future<void> _showHomeTutorial(AppState app) async {
    final uid = app.currentUser?.id.toString() ?? app.api.token;
    if (!mounted || uid == null || _tutorialIntroQueuedUid == uid) return;
    _tutorialIntroQueuedUid = uid;
    final steps = <TutorialStep>[
      TutorialStep(
        anchor: _homeTitleKey,
        title: 'Welcome to Locentra',
        description:
            'Your home screen is the starting point. Browse nearby participating stores and see useful updates here.',
      ),
    ];
    if (app.role == AppRole.customer) {
      steps.addAll([
        TutorialStep(
          anchor: _homeSearchKey,
          title: 'Find a product',
          description:
              'Search by product name, brand, category, or local term. Open a result to see its store and reported availability.',
        ),
        TutorialStep(
          anchor: _homeCameraKey,
          title: 'Search with a photo',
          description:
              'Use the camera button to get product suggestions from a photo. Review suggestions before searching.',
        ),
        TutorialStep(
          anchor: _customerMapTabKey,
          title: 'Explore the map',
          description:
              'Open Map to browse nearby participating sellers and choose a store for directions.',
        ),
      ]);
    } else if (app.role == AppRole.owner || app.role == AppRole.staff) {
      if (app.ownedStore() != null) {
        steps.add(
          TutorialStep(
            anchor: _ownerToolsKey,
            title: 'Your business tools',
            description:
                'Use these cards to update inventory, add products, manage offers, and open the tools your account is allowed to use.',
          ),
        );
      } else {
        steps.first = TutorialStep(
          anchor: _homeTitleKey,
          title: 'Your business workspace',
          description:
              'Your store application is reviewed before business tools are enabled. You can check its status here.',
        );
      }
    } else if (app.role == AppRole.admin) {
      steps.addAll([
        TutorialStep(
          anchor: _adminFeatureKey,
          title: 'Admin review',
          description:
              'Review store applications, promotions, reports, and system activity. Only approved administrators can access these controls.',
        ),
        TutorialStep(
          anchor: _adminPromotionsKey,
          title: 'Review offers',
          description:
              'Review pending offers before they appear to customers. Storage health and audit activity are further down this page.',
        ),
      ]);
    }
    await _showTutorial(app, 'home', steps);
  }

  Future<void> _showTutorial(
    AppState app,
    String feature,
    List<TutorialStep> steps,
  ) async {
    if (!mounted || _tutorialShowing) return;
    final uid = app.currentUser?.id.toString() ?? app.api.token;
    if (uid == null) return;
    _tutorialShowing = true;
    try {
      await TutorialCoach.showOnce(
        context: context,
        userId: uid,
        role: app.role.name,
        feature: feature,
        steps: steps,
      );
    } finally {
      _tutorialShowing = false;
    }
  }

  void _selectTab(int index) {
    final app = AppScope.of(context);
    setState(() => tab = index);
    if (index == 0) return;
    final target = switch ((app.role, index)) {
      (AppRole.customer, 1) => (
        _searchFeatureKey,
        'search',
        'Search products',
        'Enter a product name, then use filters to narrow the listings.',
      ),
      (AppRole.customer, 2) => (
        _mapFeatureKey,
        'map',
        'Map',
        'Browse sellers on the map. Select a pin to view store details or route options.',
      ),
      (AppRole.customer, 3) => (
        _savedFeatureKey,
        'saved',
        'Saved items',
        'Items you bookmark are collected here for quick access.',
      ),
      (AppRole.owner, 1) || (AppRole.staff, 1) => (
        _inventoryFeatureKey,
        'inventory',
        'Inventory',
        'Review listings, adjust quantities and availability, or add a product.',
      ),
      (AppRole.owner, 2) || (AppRole.staff, 2) => (
        _scanFeatureKey,
        'scan',
        'Add a product',
        'Enter product details and confirm the price, unit, and stock before saving.',
      ),
      (AppRole.owner, 3) || (AppRole.staff, 3) => (
        _promotionsFeatureKey,
        'promotions',
        'Promotions',
        'Create an offer and check its review status here.',
      ),
      (AppRole.admin, 0) => (
        _adminFeatureKey,
        'admin_review',
        'Admin review',
        'Review store applications, promotions, reports, and system activity.',
      ),
      _ => (
        _profileFeatureKey,
        'profile',
        'Profile',
        'Manage account actions, saved reports, security guidance, and sign-out.',
      ),
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _showTutorial(app, target.$2, [
          TutorialStep(
            anchor: target.$1,
            title: target.$3,
            description: target.$4,
          ),
        ]);
      }
    });
  }

  Future<void> _askNotificationPermission(
    AppState app, {
    bool allowRepeat = false,
  }) async {
    if (!allowRepeat && app.notificationPermissionDecided) return;
    final allow = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder:
          (dialogContext) => AlertDialog(
            title: Text('Allow notifications?'),
            content: Text(
              'Receive updates about your store, inventory, and account activity. You can change this choice later from Notifications.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text('Not now'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text('Allow notifications'),
              ),
            ],
          ),
    );
    if (!mounted || allow == null) return;
    app.setNotificationPermission(allow);
  }

  /// Returns true if the back event was consumed (stay in app),
  /// false if the app should exit.
  bool _handleBack() {
    final app = AppScope.of(context);

    // ── Auth screens ──────────────────────────────────────────────
    if (!app.signedIn) {
      if (authView != AuthView.welcome) {
        setState(() => authView = AuthView.welcome);
        return true;
      }
      return false; // let the system exit at the welcome screen
    }

    // ── Nested overlays: route → store, tour → store ─────────────
    if (overlay == OverlayView.route || overlay == OverlayView.tour) {
      setState(() => overlay = OverlayView.store);
      return true;
    }

    // ── Any other overlay → close it ─────────────────────────────
    if (overlay != OverlayView.none) {
      setState(() => overlay = OverlayView.none);
      return true;
    }

    // ── On a non-home tab → go to tab 0 ──────────────────────────
    if (tab != 0) {
      setState(() => tab = 0);
      return true;
    }

    // ── Already at root (tab 0, no overlay) ──────────────────────
    // Show a "press back again to exit" snackbar.
    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return true; // consumed — don't exit yet
    }
    return false; // second press within 2 s → exit
  }

  void _openProduct(CatalogProduct value) => setState(() {
    product = value;
    overlay = OverlayView.product;
  });

  void _openStore(Store value) => setState(() {
    store = value;
    overlay = OverlayView.store;
  });

  void _openFeatureOverlay(
    AppState app,
    OverlayView destination,
    String feature,
    GlobalKey anchor,
    String title,
    String description,
  ) {
    setState(() => overlay = destination);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _showTutorial(app, feature, [
          TutorialStep(anchor: anchor, title: title, description: description),
        ]);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    Widget body;
    var showNav = false;

    if (!app.signedIn) {
      body = switch (authView) {
        AuthView.welcome => WelcomePage(
          onLogin: () => setState(() => authView = AuthView.login),
          onRegister: () => setState(() => authView = AuthView.register),
        ),
        AuthView.login => LoginPage(
          onBack: () => setState(() => authView = AuthView.welcome),
          onRegister: () => setState(() => authView = AuthView.register),
          onSuccess:
              () => setState(() {
                tab = 0;
                overlay = OverlayView.none;
              }),
        ),
        AuthView.register => RegisterPage(
          onBack: () => setState(() => authView = AuthView.welcome),
          onSuccess:
              () => setState(() {
                tab = 0;
                overlay = OverlayView.none;
              }),
        ),
      };
    } else if (!app.profileVerified) {
      showNav = false;
      body = _AccountProfileGate(
        status: app.authProfileStatus,
        message: app.authProfileError,
        onRetry: app.retryProfileLoad,
        onSignOut: () {
          app.logout();
          setState(() {
            authView = AuthView.welcome;
            tab = 0;
            overlay = OverlayView.none;
          });
        },
      );
    } else if (app.currentUser?.mustChangePassword == true) {
      showNav = false;
      body = ChangeInitialPasswordPage(onComplete: () => setState(() {}));
    } else {
      showNav = overlay == OverlayView.none;
      body = switch (overlay) {
        OverlayView.product => ProductDetailPage(
          product: product!,
          onBack: () => setState(() => overlay = OverlayView.none),
          onStore: _openStore,
        ),
        OverlayView.store => StoreDetailPage(
          store: store!,
          onBack: () => setState(() => overlay = OverlayView.none),
          onProduct: _openProduct,
          onTour: () {
            final published = app.tourForStore(store!.id);
            if (published == null) return;
            setState(() {
              tour = published;
              overlay = OverlayView.tour;
            });
          },
          onReport:
              () => setState(() {
                reportTarget = store!.name;
                overlay = OverlayView.report;
              }),
          onRoute: () => setState(() => overlay = OverlayView.route),
        ),
        OverlayView.route => RoutePreviewPage(
          store: store!,
          onBack: () => setState(() => overlay = OverlayView.store),
        ),
        OverlayView.tour => TourViewerPage(
          tour: tour!,
          onBack: () => setState(() => overlay = OverlayView.store),
        ),
        OverlayView.location => LocationPage(
          onBack: () => setState(() => overlay = OverlayView.none),
          onStore: _openStore,
        ),
        OverlayView.report => ReportPage(
          target: reportTarget,
          onBack: () => setState(() => overlay = OverlayView.store),
        ),
        OverlayView.cameraSearch => CameraSearchPage(
          onBack: () => setState(() => overlay = OverlayView.none),
          onProduct: _openProduct,
          onStore: _openStore,
          tutorialAnchorKey: _cameraSearchKey,
        ),
        OverlayView.registerStore => StoreRegisterPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.addProduct => AddProductPage(
          onBack: () => setState(() => overlay = OverlayView.none),
          tutorialAnchorKey: _scanFeatureKey,
        ),
        OverlayView.inventory => InventoryPage(
          onBack: () => setState(() => overlay = OverlayView.none),
          onAdd: () => setState(() => overlay = OverlayView.addProduct),
          tutorialAnchorKey: _inventoryFeatureKey,
        ),
        OverlayView.promotions => PromotionsPage(
          onBack: () => setState(() => overlay = OverlayView.none),
          tutorialAnchorKey: _promotionsFeatureKey,
        ),
        OverlayView.tourEditor => TourEditorPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.staff => StaffPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.storePin => StorePinPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.feedback => FeedbackPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.admin => AdminPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.activityLogs => ActivityLogsPage(
          onBack: () => setState(() => overlay = OverlayView.none),
        ),
        OverlayView.notifications => NotificationsPage(
          onBack: () => setState(() => overlay = OverlayView.none),
          onEnable: () => _askNotificationPermission(app, allowRepeat: true),
        ),
        OverlayView.none => _tabBody(app),
      };
    }

    final destinations = _destinations(app.role);
    if (tab >= destinations.length) tab = 0;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final consumed = _handleBack();
        if (!consumed) {
          exit(0);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > 700;
          return Scaffold(
            body: SizedBox.expand(
              child: Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: wide ? 520 : constraints.maxWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      boxShadow:
                          wide
                              ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: .05),
                                  blurRadius: 20,
                                ),
                              ]
                              : null,
                    ),
                    child: Material(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: SafeArea(bottom: !showNav, child: body),
                    ),
                  ),
                ),
              ),
            ),
            bottomNavigationBar:
                showNav
                    ? SizedBox(
                      height: 66,
                      child: Center(
                        child: Container(
                          width: wide ? 520 : constraints.maxWidth,
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            border: Border(
                              top: BorderSide(
                                color: Theme.of(context).dividerColor,
                              ),
                            ),
                          ),
                          child: NavigationBar(
                            height: 66,
                            backgroundColor:
                                Theme.of(context).colorScheme.surface,
                            indicatorColor:
                                Theme.of(
                                  context,
                                ).colorScheme.secondaryContainer,
                            selectedIndex: tab,
                            onDestinationSelected: _selectTab,
                            destinations: destinations,
                          ),
                        ),
                      ),
                    )
                    : null,
          );
        },
      ),
    );
  }

  Widget _tabBody(AppState app) {
    final ownerish = app.role == AppRole.owner || app.role == AppRole.staff;
    if (ownerish) {
      return switch (tab) {
        0 => OwnerDashboard(
          tutorialTitleKey: _homeTitleKey,
          tutorialToolsKey: _ownerToolsKey,
          onAddProduct:
              () => _openFeatureOverlay(
                app,
                OverlayView.addProduct,
                'scan',
                _scanFeatureKey,
                'Add a product',
                'Enter product details and confirm the price, unit, and stock before saving.',
              ),
          onInventory:
              () => _openFeatureOverlay(
                app,
                OverlayView.inventory,
                'inventory',
                _inventoryFeatureKey,
                'Inventory',
                'Review listings, adjust quantities and availability, or add a product.',
              ),
          onRegister: () => setState(() => overlay = OverlayView.registerStore),
          onPromos:
              () => _openFeatureOverlay(
                app,
                OverlayView.promotions,
                'promotions',
                _promotionsFeatureKey,
                'Promotions',
                'Create an offer and check its review status here.',
              ),
          onTour: () => setState(() => overlay = OverlayView.tourEditor),
          onStaff: () => setState(() => overlay = OverlayView.staff),
          onPin: () => setState(() => overlay = OverlayView.storePin),
          onNotifications:
              () => setState(() => overlay = OverlayView.notifications),
        ),
        1 => InventoryPage(
          tutorialAnchorKey: _inventoryFeatureKey,
          onAdd:
              () => _openFeatureOverlay(
                app,
                OverlayView.addProduct,
                'scan',
                _scanFeatureKey,
                'Add a product',
                'Enter product details and confirm the price, unit, and stock before saving.',
              ),
        ),
        2 => AddProductPage(tutorialAnchorKey: _scanFeatureKey),
        3 => PromotionsPage(tutorialAnchorKey: _promotionsFeatureKey),
        _ => ProfilePage(
          onLogout:
              () => setState(() {
                AppScope.of(context).logout();
                authView = AuthView.welcome;
                tab = 0;
              }),
          onAdmin: () => setState(() => overlay = OverlayView.admin),
          onActivityLogs:
              () => setState(() => overlay = OverlayView.activityLogs),
          onFeedback: () => setState(() => overlay = OverlayView.feedback),
          onRegisterStore:
              () => setState(() => overlay = OverlayView.registerStore),
          tutorialAnchorKey: _profileFeatureKey,
        ),
      };
    }

    if (app.role == AppRole.admin) {
      return switch (tab) {
        0 => AdminPage(
          tutorialAnchorKey: _adminFeatureKey,
          tutorialPromotionsKey: _adminPromotionsKey,
        ),
        1 => SearchPage(
          onProduct: _openProduct,
          onStore: _openStore,
          tutorialAnchorKey: _searchFeatureKey,
        ),
        2 => MapPage(
          onStore: _openStore,
          tutorialAnchorKey: _mapFeatureKey,
          onRoute:
              (value) => setState(() {
                store = value;
                overlay = OverlayView.route;
              }),
        ),
        _ => ProfilePage(
          onLogout:
              () => setState(() {
                AppScope.of(context).logout();
                authView = AuthView.welcome;
                tab = 0;
              }),
          onAdmin: () => setState(() => overlay = OverlayView.admin),
          onActivityLogs:
              () => setState(() => overlay = OverlayView.activityLogs),
          onFeedback: () => setState(() => overlay = OverlayView.feedback),
          onRegisterStore:
              () => setState(() => overlay = OverlayView.registerStore),
          tutorialAnchorKey: _profileFeatureKey,
        ),
      };
    }

    return switch (tab) {
      0 => HomePage(
        tutorialTitleKey: _homeTitleKey,
        tutorialSearchKey: _homeSearchKey,
        tutorialCameraKey: _homeCameraKey,
        onSearch: () => _selectTab(1),
        onMap: () => _selectTab(2),
        onStore: _openStore,
        onLocation: () => setState(() => overlay = OverlayView.location),
        onCameraSearch:
            () => _openFeatureOverlay(
              app,
              OverlayView.cameraSearch,
              'camera_search',
              _cameraSearchKey,
              'Search with a photo',
              'Use the camera or gallery to get product suggestions. Review them before searching.',
            ),
        onSaved: () => _selectTab(3),
        onNotifications:
            () => setState(() => overlay = OverlayView.notifications),
      ),
      1 => SearchPage(
        onProduct: _openProduct,
        onStore: _openStore,
        tutorialAnchorKey: _searchFeatureKey,
      ),
      2 => MapPage(
        onStore: _openStore,
        tutorialAnchorKey: _mapFeatureKey,
        onRoute:
            (value) => setState(() {
              store = value;
              overlay = OverlayView.route;
            }),
      ),
      3 => SavedPage(
        onProduct: _openProduct,
        onStore: _openStore,
        tutorialAnchorKey: _savedFeatureKey,
      ),
      _ => ProfilePage(
        onLogout:
            () => setState(() {
              AppScope.of(context).logout();
              authView = AuthView.welcome;
              tab = 0;
            }),
        onAdmin: () => setState(() => overlay = OverlayView.admin),
        onActivityLogs:
            () => setState(() => overlay = OverlayView.activityLogs),
        onFeedback: () => setState(() => overlay = OverlayView.feedback),
        onRegisterStore:
            () => setState(() => overlay = OverlayView.registerStore),
        tutorialAnchorKey: _profileFeatureKey,
      ),
    };
  }

  List<NavigationDestination> _destinations(AppRole role) {
    if (role == AppRole.owner || role == AppRole.staff) {
      return const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Home',
          tooltip: 'Open the store dashboard and business tools.',
        ),
        NavigationDestination(
          icon: Icon(Icons.inventory_2_outlined),
          label: 'Inventory',
          tooltip: 'Search and update store product listings.',
        ),
        NavigationDestination(
          icon: Icon(Icons.photo_camera_outlined),
          label: 'Scan',
          tooltip: 'Add a product using a photo or manual details.',
        ),
        NavigationDestination(
          icon: Icon(Icons.campaign_outlined),
          label: 'Promos',
          tooltip: 'Create and review store promotions.',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Profile',
          tooltip: 'View account details and security options.',
        ),
      ];
    }
    if (role == AppRole.admin) {
      return const [
        NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          label: 'Review',
          tooltip: 'Review stores, promotions, reports, and system activity.',
        ),
        NavigationDestination(
          icon: Icon(Icons.search),
          label: 'Search',
          tooltip: 'Search products and nearby listings.',
        ),
        NavigationDestination(
          icon: Icon(Icons.map_outlined),
          label: 'Map',
          tooltip: 'Browse store locations and directions.',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
          tooltip: 'View account details and security options.',
        ),
      ];
    }
    return [
      NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home),
        label: 'Home',
        tooltip: 'Browse nearby stores and product suggestions.',
      ),
      NavigationDestination(
        icon: Icon(Icons.search),
        label: 'Search',
        tooltip: 'Find products and nearby listings.',
      ),
      NavigationDestination(
        key: _customerMapTabKey,
        icon: Icon(Icons.map_outlined),
        selectedIcon: Icon(Icons.map),
        label: 'Map',
        tooltip: 'Browse store locations and directions.',
      ),
      NavigationDestination(
        icon: Icon(Icons.bookmark_border),
        selectedIcon: Icon(Icons.bookmark),
        label: 'Saved',
        tooltip: 'Open products and stores you bookmarked.',
      ),
      NavigationDestination(
        icon: Icon(Icons.person_outline),
        selectedIcon: Icon(Icons.person),
        label: 'Profile',
        tooltip: 'View account details and security options.',
      ),
    ];
  }
}

class _AccountProfileGate extends StatelessWidget {
  const _AccountProfileGate({
    required this.status,
    required this.message,
    required this.onRetry,
    required this.onSignOut,
  });

  final AuthProfileStatus status;
  final String? message;
  final Future<void> Function() onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final loading = status == AuthProfileStatus.loading;
    final unavailable = status == AuthProfileStatus.unavailable;
    final deviceVerificationUnavailable =
        message?.toLowerCase().contains('device verification') == true ||
        message?.toLowerCase().contains('app check') == true ||
        message?.toLowerCase().contains('rate limited') == true;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading) const CircularProgressIndicator(),
            if (loading) const SizedBox(height: 16),
            Text(
              loading
                  ? 'Verifying your account profile…'
                  : deviceVerificationUnavailable
                  ? 'Device verification temporarily unavailable'
                  : unavailable
                  ? 'Account profile unavailable'
                  : 'Could not verify account profile',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (message != null) ...[
              const SizedBox(height: 10),
              Text(message!, textAlign: TextAlign.center),
            ],
            if (!loading) ...[
              const SizedBox(height: 18),
              FilledButton.tonal(onPressed: onRetry, child: Text('Retry')),
              TextButton(onPressed: onSignOut, child: Text('Sign out')),
            ],
          ],
        ),
      ),
    );
  }
}
