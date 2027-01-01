import 'package:material_ui/material_ui.dart';

import 'archery_session.dart';

const String appVersionName = '1.3.0';
const String appVersionLabel = '1.3.0+6';
const String appPackageId = 'id.adhikka.keman.tracker';

/// Modul aplikasi di Navigation Drawer & NavigationRail (urutan tampil sesuai deklarasi).
enum AppModule {
  archers('Pemanah', Icons.groups_outlined, Icons.groups),
  archery('Panahan', Icons.gps_fixed, Icons.gps_fixed),
  competitions('Pertandingan', Icons.emoji_events_outlined, Icons.emoji_events);

  const AppModule(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Tab utama untuk modul Panahan (NavigationBar di mobile & NavigationRail di DeX).
enum TrackerTab {
  catat('Catat', 'Input Sesi Cepat', Icons.edit_outlined, Icons.edit),
  riwayat('Riwayat', 'Riwayat & Tren', Icons.history_outlined, Icons.history),
  aiInsight('AI Insight', 'Analisis Aman', Icons.auto_awesome_outlined, Icons.auto_awesome);

  const TrackerTab(this.label, this.subtitle, this.icon, this.selectedIcon);

  final String label;
  final String subtitle;
  final IconData icon;
  final IconData selectedIcon;
}

enum DateFilterMode { today, sevenDays, all, specificDate }

/// Menyaring dan mengurutkan sesi terbaru lebih dulu sesuai mode filter tanggal WIB.
List<ArcherySession> filterSessionsByDate(
  List<ArcherySession> entries, {
  required DateFilterMode mode,
  String specificDateWib = '',
}) {
  final today = getTodayWib();
  final cutoff7 = getDateDaysAgoWib(6);

  final filtered = entries.where((entry) {
    switch (mode) {
      case DateFilterMode.today:
        return entry.dateWib == today;
      case DateFilterMode.sevenDays:
        return entry.dateWib.compareTo(cutoff7) >= 0 &&
            entry.dateWib.compareTo(today) <= 0;
      case DateFilterMode.specificDate:
        return specificDateWib.isEmpty || entry.dateWib == specificDateWib;
      case DateFilterMode.all:
        return true;
    }
  }).toList();

  filtered.sort((a, b) {
    final dateCmp = b.dateWib.compareTo(a.dateWib);
    if (dateCmp != 0) {
      return dateCmp;
    }
    return b.createdAt.compareTo(a.createdAt);
  });

  return filtered;
}

String describeDateFilter(DateFilterMode mode, String specificDateWib) {
  return switch (mode) {
    DateFilterMode.today => 'Hari Ini',
    DateFilterMode.sevenDays => '7 Hari',
    DateFilterMode.all => 'Semua',
    DateFilterMode.specificDate =>
      specificDateWib.isNotEmpty ? specificDateWib : 'Pilih Tanggal',
  };
}
