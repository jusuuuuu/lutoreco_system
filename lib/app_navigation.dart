import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'admin_dashboard_page.dart';
import 'api_client.dart';
import 'dashboard_page.dart';
import 'login_page.dart';
import 'session_gate.dart';

typedef NavigationRouteFactory<T> = Route<T> Function(RouteSettings settings);

class AppNavigation {
  AppNavigation._();

  static LutoWebRouter? web;

  static Future<T?> push<T>(
    BuildContext context,
    String name,
    NavigationRouteFactory<T> factory,
  ) {
    final router = web;

    if (kIsWeb && router != null) {
      return router.open<T>(name, factory);
    }

    return Navigator.of(context).push<T>(factory(RouteSettings(name: name)));
  }

  static bool signIn(String role) {
    final router = web;

    if (router == null) return false;

    router.signIn(role);
    return true;
  }

  static bool signOut() {
    final router = web;

    if (router == null) return false;

    router.signOut();
    return true;
  }
}

class LutoRouteParser extends RouteInformationParser<Uri> {
  const LutoRouteParser();

  @override
  Future<Uri> parseRouteInformation(RouteInformation routeInformation) {
    return SynchronousFuture(routeInformation.uri);
  }

  @override
  RouteInformation restoreRouteInformation(Uri configuration) {
    return RouteInformation(uri: configuration);
  }
}

class _WebPage<T> extends Page<T> {
  final String id;
  final NavigationRouteFactory<T> factory;

  final Completer<T?> completion = Completer<T?>();

  _WebPage({required this.id, required String name, required this.factory})
    : super(key: ValueKey(id), name: name);

  @override
  Route<T> createRoute(BuildContext context) {
    final route = factory(this);

    route.popped.then((result) {
      if (!completion.isCompleted) {
        completion.complete(result);
      }
    });

    return route;
  }
}

class _NavigationSnapshot {
  final String? role;
  final int section;
  final List<_WebPage<dynamic>> pages;

  _NavigationSnapshot(this.role, this.section, List<_WebPage<dynamic>> pages)
    : pages = List.of(pages);
}

class LutoWebRouter extends RouterDelegate<Uri>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Uri> {
  @override
  final GlobalKey<NavigatorState> navigatorKey;

  LutoWebRouter(this.navigatorKey);

  static const userSections = ['home', 'scan', 'history', 'profile'];

  static const adminSections = [
    'overview',
    'recipes',
    'users',
    'reports',
    'settings',
  ];

  final _runId = DateTime.now().microsecondsSinceEpoch.toString();

  int _counter = 0;

  bool _restoring = true;
  String? _role;
  int _section = 0;

  Uri _requested = Uri(path: '/login');

  List<_WebPage<dynamic>> _pages = [];

  final Map<String, _NavigationSnapshot> _snapshots = {};

  List<String> get _sections => _role == 'admin' ? adminSections : userSections;

  Uri get _baseUri {
    if (_role == null) {
      return Uri(path: '/login');
    }

    return Uri(path: '/$_role/${_sections[_section]}');
  }

  @override
  Uri get currentConfiguration {
    if (_restoring) return _requested;

    final base = _baseUri;

    if (_pages.isEmpty) return base;

    return base.replace(queryParameters: {'view': _pages.last.id});
  }

  void _replaceLocation(VoidCallback change) {
    final context = navigatorKey.currentContext;

    if (context != null) {
      Router.neglect(context, change);
    } else {
      change();
    }
  }

  void _applyLocation(Uri uri) {
    if (_role != ApiClient.currentUser?.role) {
      _role = null;
      _section = 0;
      _pages = [];
      _snapshots.clear();
      return;
    }

    final segments = uri.pathSegments;

    if (_role == null) {
      _section = 0;
      _pages = [];

      if (uri.path != '/login') return;
    } else {
      if (segments.length != 2 || segments.first != _role) {
        _section = 0;
        _pages = [];
        return;
      }

      final index = _sections.indexOf(segments[1]);

      _section = index < 0 ? 0 : index;
      _pages = [];
    }

    final view = uri.queryParameters['view'];

    final snapshot = _snapshots[view];

    if (snapshot != null &&
        snapshot.role == _role &&
        snapshot.section == _section) {
      _pages = List.of(snapshot.pages);
    }
  }

  @override
  Future<void> setNewRoutePath(Uri configuration) async {
    if (_restoring) {
      _requested = configuration;
      return;
    }

    _applyLocation(configuration);
  }

  void finishRestoration(AuthUser? user) {
    if (!_restoring) return;

    _replaceLocation(() {
      _restoring = false;
      _role = user?.role;
      _section = 0;
      _pages = [];
      _snapshots.clear();

      if (user != null) {
        _applyLocation(_requested);
      }

      notifyListeners();
    });
  }

  void signIn(String role) {
    if (ApiClient.currentUser?.role != role) {
      return;
    }

    _replaceLocation(() {
      _restoring = false;
      _role = role;
      _section = 0;
      _pages = [];
      _snapshots.clear();
      notifyListeners();
    });
  }

  void signOut() {
    _replaceLocation(() {
      _restoring = false;
      _role = null;
      _section = 0;
      _pages = [];
      _snapshots.clear();
      notifyListeners();
    });
  }

  bool selectSection(String role, int index) {
    if (_restoring || _role != role || ApiClient.currentUser?.role != role) {
      return false;
    }

    if (index < 0 || index >= _sections.length) {
      return false;
    }

    if (_section == index && _pages.isEmpty) {
      return true;
    }

    _section = index;
    _pages = [];

    notifyListeners();
    return true;
  }

  Future<T?> open<T>(String name, NavigationRouteFactory<T> factory) {
    if (_restoring || _role != ApiClient.currentUser?.role) {
      return Future<T?>.value(null);
    }

    const guestPages = {'register', 'forgot-password'};

    if (_role == null && !guestPages.contains(name)) {
      return Future<T?>.value(null);
    }

    final page = _WebPage<T>(
      id: '$_runId-${++_counter}',
      name: name,
      factory: factory,
    );

    _pages = [..._pages, page];

    _snapshots[page.id] = _NavigationSnapshot(_role, _section, _pages);

    // Bound the retained navigation snapshots.
    while (_snapshots.length > 80) {
      _snapshots.remove(_snapshots.keys.first);
    }

    notifyListeners();

    return page.completion.future;
  }

  void _onDidRemovePage(Page<Object?> page) {
    final index = _pages.indexWhere((candidate) => identical(candidate, page));

    // Browser-driven changes already updated
    // the list before the Navigator removed pages.
    if (index < 0) return;

    _replaceLocation(() {
      _pages = _pages.take(index).toList();
      notifyListeners();
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget root;
    final String rootKey;

    if (_restoring) {
      rootKey = 'restore';

      root = SessionGate(onRestored: finishRestoration);
    } else if (_role == 'admin' && ApiClient.currentUser?.role == 'admin') {
      rootKey = 'admin';

      root = AdminDashboardPage(webSection: _section);
    } else if (_role == 'user' && ApiClient.currentUser?.role == 'user') {
      rootKey = 'user';

      root = DashboardPage(webTab: _section);
    } else {
      rootKey = 'login';
      root = const LoginPage();
    }

    return Navigator(
      key: navigatorKey,
      reportsRouteUpdateToEngine: false,
      pages: [
        MaterialPage<void>(key: ValueKey(rootKey), child: root),
        if (_role == ApiClient.currentUser?.role) ..._pages,
      ],
      onDidRemovePage: _onDidRemovePage,
    );
  }
}
