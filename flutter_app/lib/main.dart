import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/tracker_home_page.dart';
import 'services/ai_insight_client.dart';
import 'services/file_transfer_service.dart';
import 'services/storage_service.dart';
import 'theme/keman_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KemanTrackerApp());
}

class KemanTrackerApp extends StatefulWidget {
  const KemanTrackerApp({
    super.key,
    this.storageService,
    this.initialThemeMode,
    this.aiClient,
    this.fileTransferService,
  });

  final StorageService? storageService;
  final ThemeMode? initialThemeMode;
  final AiInsightClient? aiClient;
  final FileTransferService? fileTransferService;

  @override
  State<KemanTrackerApp> createState() => _KemanTrackerAppState();
}

class _KemanTrackerAppState extends State<KemanTrackerApp> {
  late final StorageService _storage;
  late ThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _storage = widget.storageService ?? StorageService();
    _themeMode = widget.initialThemeMode ?? ThemeMode.dark;
    if (widget.initialThemeMode == null) {
      _loadThemeMode();
    }
  }

  Future<void> _loadThemeMode() async {
    final saved = await _storage.loadThemeMode();
    if (!mounted) {
      return;
    }
    setState(() => _themeMode = saved);
  }

  Future<void> _handleThemeModeChanged(ThemeMode mode) async {
    setState(() => _themeMode = mode);
    await _storage.saveThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Keman Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildKemanLightTheme(),
      darkTheme: buildKemanDarkTheme(),
      themeMode: _themeMode,
      home: Builder(
        builder: (context) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final palette = KemanPalette.of(context);
          final iconBrightness = isDark ? Brightness.light : Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: iconBrightness,
              statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: palette.surface,
              systemNavigationBarIconBrightness: iconBrightness,
            ),
            child: TrackerHomePage(
              storageService: _storage,
              aiClient: widget.aiClient,
              fileTransferService: widget.fileTransferService,
              themeMode: _themeMode,
              onThemeModeChanged: _handleThemeModeChanged,
            ),
          );
        },
      ),
    );
  }
}
