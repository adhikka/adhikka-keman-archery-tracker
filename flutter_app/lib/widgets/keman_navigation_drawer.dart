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
    required this.archerCount,
    required this.competitionCount,
    required this.themeMode,
    required this.onSelectModule,
    required this.onSelectTab,
    required this.onOpenSettings,
    required this.onThemeModeChanged,
  });

  final AppModule activeModule;
  final TrackerTab activeTab;
  final int archerCount;
  final int competitionCount;
  final ThemeMode themeMode;
  final ValueChanged<AppModule> onSelectModule;
  final ValueChanged<TrackerTab> onSelectTab;
  final VoidCallback onOpenSettings;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final isArchers = activeModule == AppModule.archers;
    final isCompetitions = activeModule == AppModule.competitions;
    final selectedNavIndex = (isArchers || isCompetitions) ? 0 : activeTab.index;

    return NavigationDrawer(
      key: const Key('nav_drawer'),
      selectedIndex: selectedNavIndex,
      onDestinationSelected: (index) {
        Navigator.of(context).pop();
        if (isArchers) {
          if (index == 0) {
            onSelectModule(AppModule.archers);
          } else {
            onOpenSettings();
          }
        } else if (isCompetitions) {
          if (index == 0) {
            onSelectModule(AppModule.competitions);
          } else {
            onOpenSettings();
          }
        } else {
          if (index < TrackerTab.values.length) {
            onSelectTab(TrackerTab.values[index]);
          } else {
            onOpenSettings();
          }
        }
      },
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
          child: Row(
            children: <Widget>[
              const KemanBowMark(size: 34),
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
                    const SizedBox(height: 2),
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
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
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
            child: Material(
              color: module == activeModule
                  ? palette.accentSoft
                  : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: module == activeModule
                      ? palette.borderAccent
                      : palette.borderSubtle,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('drawer_module_${module.name}'),
                onTap: () {
                  Navigator.of(context).pop();
                  onSelectModule(module);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        module == activeModule
                            ? module.selectedIcon
                            : module.icon,
                        size: 20,
                        color: module == activeModule
                            ? palette.accentTextLight
                            : palette.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              module.label,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: module == activeModule
                                    ? palette.accentTextLight
                                    : palette.textPrimary,
                              ),
                            ),
                            Text(
                              switch (module) {
                                AppModule.archers =>
                                  '$archerCount pemanah terdaftar',
                                AppModule.archery => 'Catat · Riwayat · AI',
                                AppModule.competitions =>
                                  '$competitionCount acara',
                              },
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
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
            ),
          ),
        const SizedBox(height: 6),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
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
        if (isArchers)
          const NavigationDrawerDestination(
            key: Key('drawer_nav_archers_list'),
            icon: Icon(Icons.groups_outlined),
            selectedIcon: Icon(Icons.groups),
            label: Text('Daftar Pemanah'),
          )
        else if (isCompetitions)
          const NavigationDrawerDestination(
            key: Key('drawer_nav_competitions_list'),
            icon: Icon(Icons.emoji_events_outlined),
            selectedIcon: Icon(Icons.emoji_events),
            label: Text('Daftar Acara'),
          )
        else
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
        const SizedBox(height: 8),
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
