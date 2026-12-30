import 'package:material_ui/material_ui.dart';

import '../models/app_navigation.dart';
import '../theme/keman_theme.dart';
import 'bow_mark.dart';

/// Material 3 NavigationDrawer untuk pemilihan modul, navigasi cepat, dan tema.
class KemanNavigationDrawer extends StatelessWidget {
  const KemanNavigationDrawer({
    super.key,
    required this.activeModule,
    required this.activeTab,
    required this.themeMode,
    required this.onSelectTab,
    required this.onOpenSettings,
    required this.onThemeModeChanged,
  });

  final AppModule activeModule;
  final TrackerTab activeTab;
  final ThemeMode themeMode;
  final ValueChanged<TrackerTab> onSelectTab;
  final VoidCallback onOpenSettings;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return NavigationDrawer(
      key: const Key('nav_drawer'),
      selectedIndex: activeTab.index,
      onDestinationSelected: (index) {
        Navigator.of(context).pop();
        if (index < TrackerTab.values.length) {
          onSelectTab(TrackerTab.values[index]);
        } else {
          onOpenSettings();
        }
      },
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Row(
            children: <Widget>[
              const KemanBowMark(size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Keman Tracker',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            'Panahan Tradisional',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.accentSoft,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: palette.borderAccent),
                          ),
                          child: Text(
                            'v$appVersionName',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: palette.accentTextLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Text(
            'MODUL',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
              color: palette.textMuted,
            ),
          ),
        ),
        for (final module in AppModule.values)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: module == activeModule
                    ? palette.accentSoft
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: module == activeModule
                      ? palette.borderAccent
                      : palette.borderSubtle,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    module.icon,
                    size: 19,
                    color: module == activeModule
                        ? palette.accentTextLight
                        : palette.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      module.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: module == activeModule
                            ? palette.accentTextLight
                            : palette.textPrimary,
                      ),
                    ),
                  ),
                  if (module == activeModule)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.successBg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: palette.successBorder),
                      ),
                      child: Text(
                        'Aktif',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: palette.successText,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 10),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Text(
            'NAVIGASI',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
              color: palette.textMuted,
            ),
          ),
        ),
        for (final tab in TrackerTab.values)
          NavigationDrawerDestination(
            icon: Icon(tab.icon),
            selectedIcon: Icon(tab.selectedIcon),
            label: Text(tab.label),
          ),
        const NavigationDrawerDestination(
          key: Key('drawer_settings_item'),
          icon: Icon(Icons.settings_outlined),
          selectedIcon: Icon(Icons.settings),
          label: Text('Pengaturan & Data'),
        ),
        const SizedBox(height: 12),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Text(
            'TEMA',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.0,
              color: palette.textMuted,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: SegmentedButton<ThemeMode>(
            key: const Key('drawer_theme_segmented'),
            showSelectedIcon: false,
            segments: const <ButtonSegment<ThemeMode>>[
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                label: Text('Gelap'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                label: Text('Terang'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                label: Text('Sistem'),
              ),
            ],
            selected: <ThemeMode>{themeMode},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                onThemeModeChanged(selection.first);
              }
            },
          ),
        ),
      ],
    );
  }
}
