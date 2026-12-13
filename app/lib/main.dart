import 'package:flutter/material.dart';
import 'package:workmanager/workmanager.dart';

import 'api.dart';
import 'models.dart';
import 'notifications.dart';
import 'screens/alerts_screen.dart';
import 'screens/detail_screen.dart';
import 'screens/feed_screen.dart';
import 'settings.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final settings = await Settings.load();
  await initNotifications();
  try {
    await Workmanager().initialize(callbackDispatcher);
    if (settings.notificationsOn) await scheduleBackgroundCheck();
  } catch (e) {
    debugPrint('Background checks unavailable: $e');
  }
  final launchId = await launchRecallId();
  runApp(RecallsApp(settings: settings, launchRecallId: launchId));
}

class RecallsApp extends StatelessWidget {
  final Settings settings;
  final String? launchRecallId;
  const RecallsApp({super.key, required this.settings, this.launchRecallId});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFFD84315);
    return MaterialApp(
      title: 'Recalls',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: ThemeData(colorSchemeSeed: seed, useMaterial3: true, brightness: Brightness.light),
      darkTheme: ThemeData(colorSchemeSeed: seed, useMaterial3: true, brightness: Brightness.dark),
      home: HomeShell(settings: settings, launchRecallId: launchRecallId),
    );
  }
}

class HomeShell extends StatefulWidget {
  final Settings settings;
  final String? launchRecallId;
  const HomeShell({super.key, required this.settings, this.launchRecallId});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  List<Category> _categories = defaultCategories;
  Key _feedKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    onNotificationTap = _openRecall;
    _loadCategories();
    final id = widget.launchRecallId;
    if (id != null && id.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openRecall(id));
    }
    _checkNow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkNow();
  }

  Future<void> _checkNow() async {
    try {
      await checkForNewRecalls();
    } catch (_) {}
  }

  Future<void> _loadCategories() async {
    final url = widget.settings.serverUrl;
    if (url.isEmpty) return;
    try {
      final cats = await Api(url).categories();
      if (mounted && cats.isNotEmpty) setState(() => _categories = cats);
    } catch (_) {}
  }

  void _openRecall(String id) {
    if (id.isEmpty) return;
    navigatorKey.currentState?.push(MaterialPageRoute(
      builder: (_) => DetailScreen(recallId: id, api: Api(widget.settings.serverUrl)),
    ));
  }

  void _serverChanged() {
    setState(() => _feedKey = UniqueKey());
    _loadCategories();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          FeedScreen(
            key: _feedKey,
            settings: widget.settings,
            categories: _categories,
            onOpenSettings: () => setState(() => _tab = 1),
          ),
          AlertsScreen(settings: widget.settings, categories: _categories, onServerChanged: _serverChanged),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.report_outlined), selectedIcon: Icon(Icons.report), label: 'Tilbagekaldelser'),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), selectedIcon: Icon(Icons.notifications), label: 'Notifikationer'),
        ],
      ),
    );
  }
}
