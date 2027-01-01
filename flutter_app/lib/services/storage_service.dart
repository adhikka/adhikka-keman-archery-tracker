import 'dart:convert';

import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_navigation.dart';
import '../models/archer_profile.dart';
import '../models/archery_session.dart';
import '../models/competition.dart';

const String storageKeyEntries = 'keman_archery_tracker_v1';
const String storageKeyBackendUrl = 'keman_ai_backend_url_v1';
const String storageKeyThemeMode = 'keman_theme_mode_v1';
const String storageKeyHiddenDates = 'keman_hidden_dates_v1';
const String storageKeyHideTimelineRail = 'keman_hide_timeline_rail_v1';
const String storageKeyArchers = 'keman_archers_v1';
const String storageKeyActiveArcherId = 'keman_active_archer_id_v1';
const String storageKeyActiveModule = 'keman_active_module_v1';
const String storageKeyCompetitions = 'keman_competitions_v1';

class StorageService {
  StorageService([this._prefs]);

  SharedPreferences? _prefs;

  Future<SharedPreferences> _ensurePrefs() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  Future<List<ArcherySession>> loadEntries() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = prefs.getString(storageKeyEntries);
      if (raw == null || raw.trim().isEmpty) {
        return <ArcherySession>[];
      }
      final decoded = jsonDecode(raw);
      final list = switch (decoded) {
        List<dynamic> l => l,
        Map<String, dynamic> m when m['entries'] is List<dynamic> =>
          m['entries'] as List<dynamic>,
        _ => <dynamic>[],
      };

      return list
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => ArcherySession.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (_) {
      return <ArcherySession>[];
    }
  }

  Future<void> saveEntries(List<ArcherySession> entries) async {
    final prefs = await _ensurePrefs();
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'entries': entries.map((e) => e.toJson()).toList(),
    };
    await prefs.setString(storageKeyEntries, jsonEncode(payload));
  }

  Future<String> loadBackendUrl() async {
    try {
      final prefs = await _ensurePrefs();
      return (prefs.getString(storageKeyBackendUrl) ?? '').trim();
    } catch (_) {
      return '';
    }
  }

  Future<void> saveBackendUrl(String url) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(storageKeyBackendUrl, url.trim());
  }

  Future<ThemeMode> loadThemeMode() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = (prefs.getString(storageKeyThemeMode) ?? '').trim().toLowerCase();
      return switch (raw) {
        'light' => ThemeMode.light,
        'system' => ThemeMode.system,
        _ => ThemeMode.dark,
      };
    } catch (_) {
      return ThemeMode.dark;
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await _ensurePrefs();
    final value = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await prefs.setString(storageKeyThemeMode, value);
  }

  Future<Set<String>> loadHiddenDates() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = prefs.getStringList(storageKeyHiddenDates);
      if (raw == null || raw.isEmpty) {
        return <String>{};
      }
      final isoPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
      return raw
          .map((item) => item.trim())
          .where(isoPattern.hasMatch)
          .toSet();
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> saveHiddenDates(Set<String> dates) async {
    final prefs = await _ensurePrefs();
    final isoPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    final sorted = dates
        .map((item) => item.trim())
        .where(isoPattern.hasMatch)
        .toList()
      ..sort();
    await prefs.setStringList(storageKeyHiddenDates, sorted);
  }

  Future<bool> loadHideTimelineRail() async {
    try {
      final prefs = await _ensurePrefs();
      return prefs.getBool(storageKeyHideTimelineRail) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> saveHideTimelineRail(bool hide) async {
    final prefs = await _ensurePrefs();
    await prefs.setBool(storageKeyHideTimelineRail, hide);
  }

  /// Memuat daftar profil pemanah (offline-only PII).
  Future<List<ArcherProfile>> loadArchers() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = prefs.getString(storageKeyArchers);
      if (raw == null || raw.trim().isEmpty) {
        return <ArcherProfile>[];
      }
      final decoded = jsonDecode(raw);
      final list = switch (decoded) {
        List<dynamic> l => l,
        Map<String, dynamic> m when m['archers'] is List<dynamic> =>
          m['archers'] as List<dynamic>,
        _ => <dynamic>[],
      };
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map((item) => ArcherProfile.fromJson(Map<String, dynamic>.from(item)))
          .where((a) => a.name.isNotEmpty)
          .toList();
    } catch (_) {
      return <ArcherProfile>[];
    }
  }

  Future<void> saveArchers(List<ArcherProfile> archers) async {
    final prefs = await _ensurePrefs();
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'archers': archers.map((a) => a.toJson()).toList(),
    };
    await prefs.setString(storageKeyArchers, jsonEncode(payload));
  }

  Future<String?> loadActiveArcherId() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = (prefs.getString(storageKeyActiveArcherId) ?? '').trim();
      return raw.isEmpty ? null : raw;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveArcherId(String? id) async {
    final prefs = await _ensurePrefs();
    final cleaned = (id ?? '').trim();
    if (cleaned.isEmpty) {
      await prefs.remove(storageKeyActiveArcherId);
    } else {
      await prefs.setString(storageKeyActiveArcherId, cleaned);
    }
  }

  /// Default instalasi baru: Panahan agar pencatatan lapangan tetap instan.
  Future<AppModule> loadActiveModule() async {
    try {
      final prefs = await _ensurePrefs();
      final raw =
          (prefs.getString(storageKeyActiveModule) ?? '').trim().toLowerCase();
      return switch (raw) {
        'archers' => AppModule.archers,
        'competitions' => AppModule.competitions,
        _ => AppModule.archery,
      };
    } catch (_) {
      return AppModule.archery;
    }
  }

  Future<void> saveActiveModule(AppModule module) async {
    final prefs = await _ensurePrefs();
    await prefs.setString(storageKeyActiveModule, module.name);
  }

  /// Memuat daftar acara Pertandingan (tanpa data Gmail PII).
  Future<List<CompetitionEvent>> loadCompetitions() async {
    try {
      final prefs = await _ensurePrefs();
      final raw = prefs.getString(storageKeyCompetitions);
      if (raw == null || raw.trim().isEmpty) {
        return <CompetitionEvent>[];
      }
      final decoded = jsonDecode(raw);
      final list = switch (decoded) {
        List<dynamic> l => l,
        Map<String, dynamic> m when m['competitions'] is List<dynamic> =>
          m['competitions'] as List<dynamic>,
        _ => <dynamic>[],
      };
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (item) => CompetitionEvent.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((c) => c.name.isNotEmpty)
          .toList();
    } catch (_) {
      return <CompetitionEvent>[];
    }
  }

  Future<void> saveCompetitions(List<CompetitionEvent> competitions) async {
    final prefs = await _ensurePrefs();
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
      'competitions': competitions.map((c) => c.toJson()).toList(),
    };
    await prefs.setString(storageKeyCompetitions, jsonEncode(payload));
  }
}
