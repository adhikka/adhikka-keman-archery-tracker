import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/tracker_home_page.dart';
import 'theme/keman_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: KemanColors.canvas,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const KemanTrackerApp());
}

class KemanTrackerApp extends StatelessWidget {
  const KemanTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Keman Tracker',
      debugShowCheckedModeBanner: false,
      theme: buildKemanTheme(),
      darkTheme: buildKemanTheme(),
      themeMode: ThemeMode.dark,
      home: const TrackerHomePage(),
    );
  }
}
