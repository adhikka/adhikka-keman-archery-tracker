import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_navigation.dart';
import '../models/archer_profile.dart';
import '../models/archery_session.dart';
import '../models/competition.dart';
import '../services/ai_insight_client.dart';
import '../services/csv_sanitizer.dart';
import '../services/file_transfer_service.dart';
import '../services/storage_service.dart';
import '../theme/keman_theme.dart';
import '../widgets/archer_form_sheet.dart';
import '../widgets/bow_mark.dart';
import '../widgets/keman_navigation_drawer.dart';
import 'competition_create_wizard.dart';
import 'competition_detail_screen.dart';
import 'pemanah_screen.dart';
import 'pertandingan_screen.dart';
import 'settings_data_page.dart';
import 'tabs/ai_insight_tab.dart';
import 'tabs/catat_tab.dart';
import 'tabs/riwayat_tab.dart';

class TrackerHomePage extends StatefulWidget {
  const TrackerHomePage({
    super.key,
    this.storageService,
    this.aiClient,
    this.fileTransferService,
    this.themeMode = ThemeMode.dark,
    this.onThemeModeChanged,
  });

  final StorageService? storageService;
  final AiInsightClient? aiClient;
  final FileTransferService? fileTransferService;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode>? onThemeModeChanged;

  @override
  State<TrackerHomePage> createState() => _TrackerHomePageState();
}

class _TrackerHomePageState extends State<TrackerHomePage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  late final StorageService _storage;
  late final AiInsightClient _aiClient;
  late final FileTransferService _fileTransfer;

  final ValueNotifier<List<ArcherySession>> _entriesNotifier =
      ValueNotifier<List<ArcherySession>>(<ArcherySession>[]);
  final ValueNotifier<List<ArcherProfile>> _archersNotifier =
      ValueNotifier<List<ArcherProfile>>(<ArcherProfile>[]);
  final ValueNotifier<List<CompetitionEvent>> _competitionsNotifier =
      ValueNotifier<List<CompetitionEvent>>(<CompetitionEvent>[]);
  final ValueNotifier<String?> _activeArcherIdNotifier =
      ValueNotifier<String?>(null);
  final ValueNotifier<String> _backendUrlNotifier = ValueNotifier<String>('');
  final ValueNotifier<Set<String>> _hiddenDatesNotifier =
      ValueNotifier<Set<String>>(<String>{});
  final ValueNotifier<bool> _hideTimelineRailNotifier =
      ValueNotifier<bool>(false);
  late final ValueNotifier<ThemeMode> _themeModeNotifier;

  final _bowCtrl = TextEditingController(text: defaultBow);
  final _drawLengthCtrl = TextEditingController(text: defaultDrawLength);
  final _distanceCtrl = TextEditingController(text: '18');
  final _arrowCountCtrl = TextEditingController(text: '6');
  final _notesCtrl = TextEditingController();
  final _aiFocusCtrl = TextEditingController();

  AppModule _activeModule = AppModule.archery;
  TrackerTab _activeTab = TrackerTab.catat;

  String _selectedTechnique = defaultTechnique;
  String _formDateWib = getTodayWib();

  DateFilterMode _historyFilterMode = DateFilterMode.all;
  String _historyFilterDateWib = '';
  String _trendDateWib = getTodayWib();

  DateFilterMode _aiFilterMode = DateFilterMode.all;
  String _aiFilterDateWib = '';

  List<int?> _arrowScores = List<int?>.filled(6, null, growable: true);
  int _activeArrowIndex = 0;
  final Set<String> _expandedArrowSessionIds = <String>{};

  bool _isBootstrapping = true;
  bool _showCsvPreview = false;

  bool _aiLoading = false;
  String? _aiStatusMessage;
  bool _aiStatusIsError = false;
  TrackerInsightResult? _aiResult;

  SanitizeResult _notesSanitizePreview = const SanitizeResult(
    value: '',
    redactedCount: 0,
    categories: <String>[],
  );

  List<ArcherySession> get _entries => _entriesNotifier.value;
  List<ArcherProfile> get _archers => _archersNotifier.value;
  List<CompetitionEvent> get _competitions => _competitionsNotifier.value;

  ArcherProfile? get _activeArcher {
    final activeId = _activeArcherIdNotifier.value;
    if (activeId == null) {
      return null;
    }
    for (final a in _archers) {
      if (a.id == activeId) {
        return a;
      }
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _storage = widget.storageService ?? StorageService();
    _aiClient = widget.aiClient ?? AiInsightClient();
    _fileTransfer = widget.fileTransferService ?? const FileTransferService();
    _themeModeNotifier = ValueNotifier<ThemeMode>(widget.themeMode);

    _arrowCountCtrl.addListener(_onArrowCountChanged);
    _notesCtrl.addListener(_onNotesChanged);

    _bootstrap();
  }

  @override
  void didUpdateWidget(covariant TrackerHomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.themeMode != widget.themeMode) {
      _themeModeNotifier.value = widget.themeMode;
    }
  }

  @override
  void dispose() {
    _aiClient.cancelActiveRequest();
    _bowCtrl.dispose();
    _drawLengthCtrl.dispose();
    _distanceCtrl.dispose();
    _arrowCountCtrl.dispose();
    _notesCtrl.dispose();
    _aiFocusCtrl.dispose();
    _entriesNotifier.dispose();
    _archersNotifier.dispose();
    _competitionsNotifier.dispose();
    _activeArcherIdNotifier.dispose();
    _backendUrlNotifier.dispose();
    _hiddenDatesNotifier.dispose();
    _hideTimelineRailNotifier.dispose();
    _themeModeNotifier.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final loadedEntries = await _storage.loadEntries();
    final loadedArchers = await _storage.loadArchers();
    final loadedCompetitions = await _storage.loadCompetitions();
    final savedActiveArcherId = await _storage.loadActiveArcherId();
    final savedActiveModule = await _storage.loadActiveModule();
    final savedUrl = await _storage.loadBackendUrl();
    final savedHiddenDates = await _storage.loadHiddenDates();
    final savedHideRail = await _storage.loadHideTimelineRail();
    if (!mounted) {
      return;
    }
    final validActiveArcherId = savedActiveArcherId != null &&
            loadedArchers.any((a) => a.id == savedActiveArcherId)
        ? savedActiveArcherId
        : (loadedArchers.isNotEmpty ? loadedArchers.first.id : null);

    setState(() {
      _entriesNotifier.value = loadedEntries;
      _archersNotifier.value = loadedArchers;
      _competitionsNotifier.value = loadedCompetitions;
      _activeArcherIdNotifier.value = validActiveArcherId;
      _activeModule = savedActiveModule;
      _backendUrlNotifier.value = savedUrl;
      _hiddenDatesNotifier.value = savedHiddenDates;
      _hideTimelineRailNotifier.value = savedHideRail;
      _isBootstrapping = false;
    });
  }

  void _setEntries(List<ArcherySession> next) {
    _entriesNotifier.value = next;
  }

  Future<void> _selectModule(AppModule module) async {
    if (_activeModule != module) {
      setState(() => _activeModule = module);
    }
    await _storage.saveActiveModule(module);
  }

  Future<void> _setActiveArcher(String? id) async {
    _activeArcherIdNotifier.value = id;
    if (mounted) {
      setState(() {});
    }
    await _storage.saveActiveArcherId(id);
  }

  Future<void> _openAddArcherSheet() async {
    final created = await showArcherFormSheet(
      context: context,
      existingArchers: _archers,
    );
    if (created == null || !mounted) {
      return;
    }
    final next = <ArcherProfile>[..._archers, created];
    _archersNotifier.value = next;
    await _storage.saveArchers(next);
    if (_activeArcherIdNotifier.value == null) {
      await _setActiveArcher(created.id);
    } else if (mounted) {
      setState(() {});
    }
    _showToast('Pemanah "${created.name}" berhasil ditambahkan.');
  }

  Future<void> _openEditArcherSheet(ArcherProfile archer) async {
    final updated = await showArcherFormSheet(
      context: context,
      existingArchers: _archers,
      initialArcher: archer,
    );
    if (updated == null || !mounted) {
      return;
    }
    final next = _archers
        .map((item) => item.id == archer.id ? updated : item)
        .toList();
    _archersNotifier.value = next;
    await _storage.saveArchers(next);
    if (mounted) {
      setState(() {});
    }
    _showToast('Profil "${updated.name}" diperbarui.');
  }

  Future<void> _confirmDeleteArcher(ArcherProfile archer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pemanah?'),
        content: Text(
          'Hapus "${archer.name}" (${archer.gmail}) beserta ${archer.bows.length} busur terdaftar dari perangkat ini? Riwayat skor latihan tidak ikut terhapus.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('confirm_delete_archer_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: KemanPalette.of(ctx).dangerSolid,
              foregroundColor: KemanPalette.of(ctx).textPrimary,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    final next = _archers.where((item) => item.id != archer.id).toList();
    _archersNotifier.value = next;
    await _storage.saveArchers(next);
    if (_activeArcherIdNotifier.value == archer.id) {
      await _setActiveArcher(next.isNotEmpty ? next.first.id : null);
    } else if (mounted) {
      setState(() {});
    }
    _showToast('Pemanah "${archer.name}" dihapus.', isWarning: true);
  }

  Future<void> _upsertBowForArcher(String archerId, ArcherBow bow) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final next = _archers.map((archer) {
      if (archer.id != archerId) {
        return archer;
      }
      final idx = archer.bows.indexWhere((b) => b.id == bow.id);
      final updatedBows = List<ArcherBow>.from(archer.bows);
      if (idx >= 0) {
        updatedBows[idx] = bow;
      } else {
        updatedBows.add(bow);
      }
      return archer.copyWith(bows: updatedBows, updatedAt: nowIso);
    }).toList();
    _archersNotifier.value = next;
    await _storage.saveArchers(next);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _removeBowFromArcher(String archerId, String bowId) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final next = _archers.map((archer) {
      if (archer.id != archerId) {
        return archer;
      }
      final updatedBows = archer.bows.where((b) => b.id != bowId).toList();
      return archer.copyWith(bows: updatedBows, updatedAt: nowIso);
    }).toList();
    _archersNotifier.value = next;
    await _storage.saveArchers(next);
    if (mounted) {
      setState(() {});
    }
  }

  void _applyBowPreset(ArcherBow bow) {
    setState(() {
      _bowCtrl.text = bow.name;
      if (bow.drawLengthIn != null) {
        _drawLengthCtrl.text = bow.drawLengthPresetValue;
      }
    });
    _showToast(
      bow.specSummary.isNotEmpty
          ? 'Busur diisi: ${bow.name} (${bow.specSummary}).'
          : 'Busur diisi: ${bow.name}.',
    );
  }

  Future<ArcherProfile?> _addArcherInline() async {
    final created = await showArcherFormSheet(
      context: context,
      existingArchers: _archers,
    );
    if (created == null || !mounted) {
      return null;
    }
    final next = <ArcherProfile>[..._archers, created];
    _archersNotifier.value = next;
    await _storage.saveArchers(next);
    if (_activeArcherIdNotifier.value == null) {
      await _setActiveArcher(created.id);
    } else if (mounted) {
      setState(() {});
    }
    return created;
  }

  Future<void> _openCreateCompetitionWizard({required bool isDexWide}) async {
    final created = await Navigator.of(context).push<CompetitionEvent>(
      MaterialPageRoute<CompetitionEvent>(
        builder: (_) => CompetitionCreateWizard(
          initialArchers: _archers,
          onAddArcherInline: _addArcherInline,
        ),
      ),
    );
    if (created == null || !mounted) {
      return;
    }
    final next = <CompetitionEvent>[created, ..._competitions];
    _competitionsNotifier.value = next;
    await _storage.saveCompetitions(next);
    if (mounted) {
      setState(() {});
    }
    _showToast('Pertandingan "${created.name}" dibuat.');
    if (!isDexWide && mounted) {
      _openCompetitionDetailMobile(created);
    }
  }

  Future<void> _updateCompetition(CompetitionEvent updated) async {
    final next = _competitions
        .map((item) => item.id == updated.id ? updated : item)
        .toList();
    _competitionsNotifier.value = next;
    await _storage.saveCompetitions(next);
    if (mounted) {
      setState(() {});
    }
  }

  Future<bool> _confirmDeleteCompetition(CompetitionEvent event) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Pertandingan?'),
        content: Text(
          'Hapus acara "${event.name}" beserta seluruh skor kualifikasi dan bagan gugur dari perangkat ini? Profil pemanah dan riwayat latihan tidak ikut terhapus.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('confirm_delete_comp_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: KemanPalette.of(ctx).dangerSolid,
              foregroundColor: KemanPalette.of(ctx).textPrimary,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return false;
    }
    final next = _competitions.where((item) => item.id != event.id).toList();
    _competitionsNotifier.value = next;
    await _storage.saveCompetitions(next);
    if (mounted) {
      setState(() {});
    }
    _showToast('Pertandingan "${event.name}" dihapus.', isWarning: true);
    return true;
  }

  void _openCompetitionDetailMobile(CompetitionEvent event) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CompetitionDetailScreen(
          competitionId: event.id,
          competitionsListenable: _competitionsNotifier,
          archersListenable: _archersNotifier,
          onAddArcherInline: _addArcherInline,
          onUpdateCompetition: _updateCompetition,
          onDeleteCompetition: _confirmDeleteCompetition,
        ),
      ),
    );
  }

  Future<void> _hideDate(String dateWib) async {
    final next = <String>{..._hiddenDatesNotifier.value, dateWib};
    _hiddenDatesNotifier.value = next;
    await _storage.saveHiddenDates(next);
    if (!mounted) {
      return;
    }
    _showToast(
      'Tanggal $dateWib disembunyikan.',
      isWarning: true,
      action: SnackBarAction(
        label: 'Urungkan',
        textColor: KemanPalette.of(context).accent,
        onPressed: () {
          _unhideDate(dateWib);
        },
      ),
    );
  }

  Future<void> _unhideDate(String dateWib) async {
    if (!_hiddenDatesNotifier.value.contains(dateWib)) {
      return;
    }
    final next = <String>{..._hiddenDatesNotifier.value}..remove(dateWib);
    _hiddenDatesNotifier.value = next;
    await _storage.saveHiddenDates(next);
  }

  Future<void> _unhideAllDates() async {
    if (_hiddenDatesNotifier.value.isEmpty) {
      return;
    }
    _hiddenDatesNotifier.value = <String>{};
    await _storage.saveHiddenDates(<String>{});
  }

  Future<void> _setHideTimelineRail(bool hide) async {
    _hideTimelineRailNotifier.value = hide;
    await _storage.saveHideTimelineRail(hide);
  }

  void _handleThemeModeChanged(ThemeMode mode) {
    _themeModeNotifier.value = mode;
    widget.onThemeModeChanged?.call(mode);
  }

  void _cycleThemeMode() {
    final next = switch (_themeModeNotifier.value) {
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
      ThemeMode.system => ThemeMode.dark,
    };
    _handleThemeModeChanged(next);
  }

  void _syncArrowScoreSlots(int count) {
    final clamped = count.clamp(1, maxArrowsPerSession);
    if (_arrowScores.length < clamped) {
      _arrowScores.addAll(
        List<int?>.filled(clamped - _arrowScores.length, null),
      );
    } else if (_arrowScores.length > clamped) {
      _arrowScores = _arrowScores.sublist(0, clamped).toList(growable: true);
    }
    if (_activeArrowIndex >= clamped) {
      _activeArrowIndex = clamped - 1;
    }
  }

  void _onArrowCountChanged() {
    final raw = _arrowCountCtrl.text.trim();
    final parsed = int.tryParse(raw);
    if (parsed != null && parsed > maxArrowsPerSession) {
      final capped = '$maxArrowsPerSession';
      _arrowCountCtrl.value = TextEditingValue(
        text: capped,
        selection: TextSelection.collapsed(offset: capped.length),
      );
      _syncArrowScoreSlots(maxArrowsPerSession);
    } else if (parsed != null && parsed >= 1) {
      _syncArrowScoreSlots(parsed);
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _onNotesChanged() {
    final result = sanitizeText(_notesCtrl.text);
    if (mounted) {
      setState(() {
        _notesSanitizePreview = result;
      });
    }
  }

  int get _computedTotalScore =>
      _arrowScores.fold<int>(0, (sum, value) => sum + (value ?? 0));

  double get _computedAveragePerArrow =>
      _arrowScores.isEmpty ? 0 : _computedTotalScore / _arrowScores.length;

  void _showToast(
    String message, {
    bool isError = false,
    bool isWarning = false,
    SnackBarAction? action,
  }) {
    if (!mounted) {
      return;
    }
    final palette = KemanPalette.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isError
        ? (isDark ? const Color(0xFF281917) : const Color(0xFFFDF0EE))
        : isWarning
            ? (isDark ? const Color(0xFF241F15) : const Color(0xFFFAF3E3))
            : (isDark ? const Color(0xFF1B241E) : const Color(0xFFEDF6F0));
    final border = isError
        ? palette.dangerBorder
        : isWarning
            ? palette.borderAccent
            : palette.successBorder;
    final textColor = isError
        ? palette.dangerText
        : isWarning
            ? palette.accentTextLight
            : palette.successText;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: border),
          ),
          content: Text(
            message,
            style: TextStyle(color: textColor, fontSize: 13.5),
          ),
          action: action,
          persist: false,
          duration: Duration(seconds: action != null ? 4 : 3),
        ),
      );
  }

  Future<void> _persistEntries() async {
    await _storage.saveEntries(_entries);
  }

  void _resetFormToDefaults() {
    setState(() {
      _bowCtrl.text = defaultBow;
      _drawLengthCtrl.text = defaultDrawLength;
      _selectedTechnique = defaultTechnique;
      _formDateWib = getTodayWib();
      _distanceCtrl.text = '18';
      _arrowCountCtrl.text = '6';
      _arrowScores = List<int?>.filled(6, null, growable: true);
      _activeArrowIndex = 0;
      _notesCtrl.clear();
    });
  }

  Future<void> _pickDate({
    required BuildContext dialogContext,
    required String initialDateWib,
    required ValueChanged<String> onPicked,
  }) async {
    final initial = DateTime.tryParse(initialDateWib) ?? DateTime.now();
    final picked = await showDatePicker(
      context: dialogContext,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      helpText: 'Pilih Tanggal (WIB)',
    );
    if (picked != null) {
      final formatted =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      onPicked(formatted);
    }
  }

  Future<void> _saveSession() async {
    final bow = _bowCtrl.text.trim();
    final drawLength = formatDrawLength(
      _drawLengthCtrl.text.trim().isEmpty
          ? defaultDrawLength
          : _drawLengthCtrl.text.trim(),
    );
    final distanceM =
        double.tryParse(_distanceCtrl.text.trim().replaceAll(',', '.'));
    final arrowCount = int.tryParse(_arrowCountCtrl.text.trim());

    if (bow.isEmpty) {
      _showToast('Nama busur wajib diisi.', isWarning: true);
      return;
    }
    if (distanceM == null || distanceM <= 0) {
      _showToast('Jarak harus lebih dari 0 meter.', isWarning: true);
      return;
    }
    if (arrowCount == null || arrowCount < 1 || arrowCount > maxArrowsPerSession) {
      _showToast(
        'Jumlah anak panah harus antara 1 hingga $maxArrowsPerSession.',
        isWarning: true,
      );
      return;
    }

    _syncArrowScoreSlots(arrowCount);
    final missingIdx = _arrowScores.indexOf(null);
    if (missingIdx >= 0) {
      setState(() => _activeArrowIndex = missingIdx);
      _showToast(
        'Lengkapi skor semua anak panah (belum diisi: A${missingIdx + 1}).',
        isWarning: true,
      );
      return;
    }

    final filledScores = List<int>.unmodifiable(_arrowScores.cast<int>());
    final totalScore = filledScores.fold<int>(0, (sum, s) => sum + s).toDouble();

    final cleanBow = sanitizeText(bow);
    final cleanNotes = sanitizeText(_notesCtrl.text.trim());
    final newSession = ArcherySession(
      id: createEntryId(_formDateWib),
      dateWib: _formDateWib,
      bow: cleanBow.value,
      drawLength: drawLength,
      technique: _selectedTechnique,
      distanceM: distanceM,
      arrowCount: filledScores.length,
      totalScore: totalScore,
      arrowScores: filledScores,
      status: 'logged',
      sanitizedFlag: true,
      notes: cleanNotes.value,
      createdAt: DateTime.now().toUtc().toIso8601String(),
    );

    HapticFeedback.lightImpact();
    setState(() {
      _setEntries(<ArcherySession>[newSession, ..._entries]);
      _arrowScores = List<int?>.filled(filledScores.length, null, growable: true);
      _activeArrowIndex = 0;
      _notesCtrl.clear();
    });
    await _persistEntries();
    await _unhideDate(_formDateWib);
    if (!mounted) {
      return;
    }

    final totalRedacted = cleanBow.redactedCount + cleanNotes.redactedCount;
    final viewHistoryAction = SnackBarAction(
      label: 'Lihat Riwayat',
      textColor: KemanPalette.of(context).accent,
      onPressed: () {
        if (mounted) {
          setState(() => _activeTab = TrackerTab.riwayat);
        }
      },
    );

    if (totalRedacted > 0) {
      _showToast(
        'Sesi disimpan. $totalRedacted pola sensitif otomatis disamarkan.',
        isWarning: true,
        action: viewHistoryAction,
      );
    } else {
      _showToast(
        'Sesi panahan berhasil disimpan di perangkat.',
        action: viewHistoryAction,
      );
    }
  }

  Future<void> _deleteEntry(String id) async {
    setState(() {
      _setEntries(_entries.where((e) => e.id != id).toList());
    });
    await _persistEntries();
    _showToast('Sesi dihapus.', isWarning: true);
  }

  void _toggleArrowsExpanded(String id) {
    setState(() {
      if (_expandedArrowSessionIds.contains(id)) {
        _expandedArrowSessionIds.remove(id);
      } else {
        _expandedArrowSessionIds.add(id);
      }
    });
  }

  ({int added, int updated}) _mergeEntries(List<ArcherySession> incoming) {
    final byId = <String, ArcherySession>{
      for (final item in _entries) item.id: item,
    };
    var added = 0;
    var updated = 0;
    for (final item in incoming) {
      if (byId.containsKey(item.id)) {
        updated += 1;
      } else {
        added += 1;
      }
      byId[item.id] = item;
    }
    _setEntries(byId.values.toList());
    return (added: added, updated: updated);
  }

  Future<void> _saveBackendUrl(String url) async {
    final trimmed = url.trim();
    _backendUrlNotifier.value = trimmed;
    await _storage.saveBackendUrl(trimmed);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _handleBackupJson() async {
    if (_entries.isEmpty) {
      _showToast('Belum ada data untuk di-backup.', isWarning: true);
      return;
    }

    try {
      final sanitizedEntries = _entries.map((entry) {
        return entry
            .copyWith(
              bow: sanitizeText(entry.bow).value,
              notes: sanitizeText(entry.notes).value,
              sanitizedFlag: true,
            )
            .toJson();
      }).toList();

      final payload = <String, dynamic>{
        'schemaVersion': 1,
        'module': defaultModule,
        'exportedAtWib': getTodayWib(),
        'sanitized': true,
        'entries': sanitizedEntries,
      };
      final filename = 'archery-backup-${getTodayWib()}.json';
      await _fileTransfer.shareTextFile(
        content: const JsonEncoder.withIndent('  ').convert(payload),
        filename: filename,
        mimeType: 'application/json',
        subject: 'Backup JSON Keman Tracker',
      );
      _showToast(
        'Backup JSON siap disimpan/dibagikan (${sanitizedEntries.length} sesi).',
      );
    } catch (e) {
      _showToast('Gagal menyiapkan backup JSON: $e', isError: true);
    }
  }

  Future<void> _handleExportCsv(List<ArcherySession> scopedEntries) async {
    if (scopedEntries.isEmpty) {
      _showToast(
        'Tidak ada data pada cakupan ekspor yang dipilih.',
        isWarning: true,
      );
      return;
    }

    try {
      final report = exportEntriesToSanitizedCsv(scopedEntries);
      final filename = 'archery-log-${getTodayWib()}.csv';
      await _fileTransfer.shareTextFile(
        content: report.csv,
        filename: filename,
        mimeType: 'text/csv',
        subject: 'Export CSV Keman Tracker (Tersanitasi)',
      );
      final info = report.redactedCount > 0
          ? ' (${report.redactedCount} pola disamarkan)'
          : ' (bersih)';
      _showToast('Export CSV siap: ${scopedEntries.length} sesi$info.');
    } catch (e) {
      _showToast('Gagal mengekspor CSV: $e', isError: true);
    }
  }

  Future<void> _handleImportCsv() async {
    try {
      final raw = await _fileTransfer.pickCsvContent();
      if (raw == null) {
        return;
      }
      final imported = importCsvToEntries(raw);
      final stats = _mergeEntries(imported.entries);
      setState(() {});
      await _persistEntries();
      final maskNote = imported.redactedCount > 0
          ? ' · ${imported.redactedCount} pola disamarkan'
          : '';
      _showToast(
        'Import CSV berhasil: +${stats.added} baru, ${stats.updated} diperbarui$maskNote.',
      );
    } on FormatException catch (e) {
      _showToast(e.message, isError: true);
    } catch (e) {
      _showToast('Gagal mengimpor file CSV: $e', isError: true);
    }
  }

  Future<void> _handleLoadSampleCsv() async {
    try {
      final csvText =
          await rootBundle.loadString('assets/sample-archery-log.csv');
      final imported = importCsvToEntries(csvText);
      final stats = _mergeEntries(imported.entries);
      setState(() {});
      await _persistEntries();
      _showToast(
        'Data contoh dimuat: +${stats.added} baru, ${stats.updated} diperbarui.',
      );
    } catch (e) {
      _showToast('Gagal memuat contoh CSV: $e', isError: true);
    }
  }

  Future<void> _confirmResetDate(
    BuildContext dialogContext,
    String targetDate,
  ) async {
    final palette = KemanPalette.of(dialogContext);
    final count = _entries.where((e) => e.dateWib == targetDate).length;

    if (count == 0) {
      _showToast('Tidak ada catatan untuk tanggal $targetDate.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Reset Harian'),
        content: Text(
          'Hapus $count catatan latihan pada tanggal $targetDate (WIB)? Pastikan Anda sudah menyimpan Backup JSON atau Export CSV terlebih dahulu.',
          style: TextStyle(color: palette.textSecondary, height: 1.45),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Batal',
              style: TextStyle(color: palette.textSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: palette.dangerSolid,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Ya, Hapus Log'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      HapticFeedback.mediumImpact();
      setState(() {
        _setEntries(_entries.where((e) => e.dateWib != targetDate).toList());
      });
      await _persistEntries();
      _showToast(
        'Reset harian selesai: $count catatan tanggal $targetDate dihapus.',
        isWarning: true,
      );
    }
  }

  Future<void> _handleRequestInsight() async {
    if (_aiClient.isInFlight) {
      return;
    }

    final filtered = filterSessionsByDate(
      _entries,
      mode: _aiFilterMode,
      specificDateWib: _aiFilterDateWib,
    );
    if (filtered.isEmpty) {
      setState(() {
        _aiStatusMessage =
            'Tidak ada sesi pada filter aktif. Simpan atau muat data contoh terlebih dahulu.';
        _aiStatusIsError = true;
      });
      return;
    }

    final report = exportEntriesToSanitizedCsv(filtered);
    setState(() {
      _aiLoading = true;
      _aiResult = null;
      _aiStatusMessage =
          'Mengirim CSV tersanitasi ke POST /api/tracker-insight...';
      _aiStatusIsError = false;
    });

    try {
      final dateFilterLabel =
          _aiFilterMode == DateFilterMode.specificDate && _aiFilterDateWib.isNotEmpty
              ? _aiFilterDateWib
              : _aiFilterMode.name;

      final result = await _aiClient.requestTrackerInsight(
        endpointUrl: _backendUrlNotifier.value,
        csv: report.csv,
        focus: _aiFocusCtrl.text.trim(),
        dateFilter: dateFilterLabel,
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _aiResult = result;
        _aiStatusMessage = null;
        _aiStatusIsError = false;
      });
    } on TrackerInsightException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _aiStatusMessage = e.message;
        _aiStatusIsError = true;
      });
    } finally {
      if (mounted) {
        setState(() {
          _aiLoading = false;
        });
      }
    }
  }

  void _openSettingsPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => SettingsDataPage(
          entriesListenable: _entriesNotifier,
          themeModeListenable: _themeModeNotifier,
          backendUrlListenable: _backendUrlNotifier,
          onThemeModeChanged: _handleThemeModeChanged,
          onSaveBackendUrl: _saveBackendUrl,
          onBackupJson: _handleBackupJson,
          onExportCsv: _handleExportCsv,
          onImportCsv: _handleImportCsv,
          onLoadSampleCsv: _handleLoadSampleCsv,
          onConfirmResetDate: (date) => _confirmResetDate(routeContext, date),
          onPickDate: ({
            required String initialDateWib,
            required ValueChanged<String> onPicked,
          }) =>
              _pickDate(
            dialogContext: routeContext,
            initialDateWib: initialDateWib,
            onPicked: onPicked,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final todayEntries = filterSessionsByDate(
      _entries,
      mode: DateFilterMode.today,
    );
    final historyFiltered = filterSessionsByDate(
      _entries,
      mode: _historyFilterMode,
      specificDateWib: _historyFilterDateWib,
    );
    final aiFiltered = filterSessionsByDate(
      _entries,
      mode: _aiFilterMode,
      specificDateWib: _aiFilterDateWib,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDexWide = constraints.maxWidth >= 900;

        final panahanContent = IndexedStack(
          index: _activeTab.index,
          children: <Widget>[
            CatatTab(
              isDexWide: isDexWide,
              bowController: _bowCtrl,
              drawLengthController: _drawLengthCtrl,
              distanceController: _distanceCtrl,
              arrowCountController: _arrowCountCtrl,
              notesController: _notesCtrl,
              selectedTechnique: _selectedTechnique,
              formDateWib: _formDateWib,
              arrowScores: _arrowScores,
              activeArrowIndex: _activeArrowIndex,
              computedTotalScore: _computedTotalScore,
              computedAveragePerArrow: _computedAveragePerArrow,
              notesSanitizePreview: _notesSanitizePreview,
              todayEntries: todayEntries,
              expandedArrowSessionIds: _expandedArrowSessionIds,
              activeArcher: _activeArcher,
              onSelectBowPreset: _applyBowPreset,
              onOpenArchers: () => _selectModule(AppModule.archers),
              onTechniqueChanged: (val) =>
                  setState(() => _selectedTechnique = val),
              onPickFormDate: () => _pickDate(
                dialogContext: context,
                initialDateWib: _formDateWib,
                onPicked: (d) => setState(() => _formDateWib = d),
              ),
              onDrawLengthPreset: (preset) =>
                  setState(() => _drawLengthCtrl.text = preset),
              onDistancePreset: (d) =>
                  setState(() => _distanceCtrl.text = '$d'),
              onArrowCountChanged: (count) => setState(() {
                _arrowCountCtrl.text = '$count';
                _syncArrowScoreSlots(count);
              }),
              onArrowScoreChanged: (idx, score) => setState(() {
                if (idx >= 0 && idx < _arrowScores.length) {
                  _arrowScores[idx] = score;
                }
              }),
              onActiveArrowIndexChanged: (idx) => setState(() {
                if (_arrowScores.isNotEmpty) {
                  _activeArrowIndex = idx.clamp(0, _arrowScores.length - 1);
                }
              }),
              onClearArrowScores: () => setState(() {
                _arrowScores = List<int?>.filled(
                  _arrowScores.length,
                  null,
                  growable: true,
                );
                _activeArrowIndex = 0;
              }),
              onSaveSession: _saveSession,
              onResetForm: _resetFormToDefaults,
              onOpenRiwayat: () =>
                  setState(() => _activeTab = TrackerTab.riwayat),
              onToggleArrowsExpanded: _toggleArrowsExpanded,
              onDeleteEntry: _deleteEntry,
            ),
            RiwayatTab(
              isDexWide: isDexWide,
              allEntries: _entries,
              filteredEntries: historyFiltered,
              entriesListenable: _entriesNotifier,
              hiddenDatesListenable: _hiddenDatesNotifier,
              hideTimelineRailListenable: _hideTimelineRailNotifier,
              filterMode: _historyFilterMode,
              filterDateWib: _historyFilterDateWib,
              trendDateWib: _trendDateWib,
              expandedArrowSessionIds: _expandedArrowSessionIds,
              onFilterModeChanged: (mode) => setState(() {
                _historyFilterMode = mode;
                if (mode == DateFilterMode.all) {
                  _historyFilterDateWib = '';
                }
              }),
              onPickFilterDate: () => _pickDate(
                dialogContext: context,
                initialDateWib: _historyFilterDateWib.isEmpty
                    ? getTodayWib()
                    : _historyFilterDateWib,
                onPicked: (d) {
                  _unhideDate(d);
                  setState(() {
                    _historyFilterMode = DateFilterMode.specificDate;
                    _historyFilterDateWib = d;
                  });
                },
              ),
              onPickTrendDate: () => _pickDate(
                dialogContext: context,
                initialDateWib: _trendDateWib,
                onPicked: (d) => setState(() => _trendDateWib = d),
              ),
              onLoadSampleCsv: _handleLoadSampleCsv,
              onToggleArrowsExpanded: _toggleArrowsExpanded,
              onDeleteEntry: _deleteEntry,
              onHideDate: _hideDate,
              onUnhideDate: _unhideDate,
              onUnhideAllDates: _unhideAllDates,
              onHideTimelineRailChanged: _setHideTimelineRail,
            ),
            AiInsightTab(
              isDexWide: isDexWide,
              filteredEntries: aiFiltered,
              filterMode: _aiFilterMode,
              filterDateWib: _aiFilterDateWib,
              backendUrl: _backendUrlNotifier.value,
              focusController: _aiFocusCtrl,
              showCsvPreview: _showCsvPreview,
              aiLoading: _aiLoading,
              aiStatusMessage: _aiStatusMessage,
              aiStatusIsError: _aiStatusIsError,
              aiResult: _aiResult,
              onFilterModeChanged: (mode) => setState(() {
                _aiFilterMode = mode;
                if (mode == DateFilterMode.all) {
                  _aiFilterDateWib = '';
                }
              }),
              onPickFilterDate: () => _pickDate(
                dialogContext: context,
                initialDateWib:
                    _aiFilterDateWib.isEmpty ? getTodayWib() : _aiFilterDateWib,
                onPicked: (d) => setState(() {
                  _aiFilterMode = DateFilterMode.specificDate;
                  _aiFilterDateWib = d;
                }),
              ),
              onOpenSettings: _openSettingsPage,
              onToggleCsvPreview: () =>
                  setState(() => _showCsvPreview = !_showCsvPreview),
              onRequestInsight: _handleRequestInsight,
              onCancelInsight: _aiClient.cancelActiveRequest,
            ),
          ],
        );

        final indexedContent = IndexedStack(
          index: _activeModule.index,
          children: <Widget>[
            PemanahScreen(
              isDexWide: isDexWide,
              archers: _archers,
              activeArcherId: _activeArcherIdNotifier.value,
              onAddArcher: _openAddArcherSheet,
              onEditArcher: _openEditArcherSheet,
              onDeleteArcher: _confirmDeleteArcher,
              onSetActiveArcher: _setActiveArcher,
              onUpsertBow: _upsertBowForArcher,
              onRemoveBow: _removeBowFromArcher,
            ),
            panahanContent,
            PertandinganScreen(
              isDexWide: isDexWide,
              competitions: _competitions,
              availableArchers: _archers,
              onAddArcherInline: _addArcherInline,
              onCreateCompetition: () =>
                  _openCreateCompetitionWizard(isDexWide: isDexWide),
              onOpenCompetitionMobile: _openCompetitionDetailMobile,
              onUpdateCompetition: _updateCompetition,
              onDeleteCompetition: _confirmDeleteCompetition,
            ),
          ],
        );

        final wrappedBody = DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -1.2),
              radius: 1.15,
              colors: <Color>[palette.headerGlow, palette.canvas],
            ),
          ),
          child: _isBootstrapping
              ? Center(
                  child: CircularProgressIndicator(color: palette.accent),
                )
              : indexedContent,
        );

        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.enter, control: true): () {
              if (_activeModule == AppModule.archery &&
                  _activeTab == TrackerTab.catat) {
                _saveSession();
              }
            },
            const SingleActivator(LogicalKeyboardKey.enter, meta: true): () {
              if (_activeModule == AppModule.archery &&
                  _activeTab == TrackerTab.catat) {
                _saveSession();
              }
            },
            const SingleActivator(LogicalKeyboardKey.digit0, control: true): () {
              _selectModule(AppModule.archers);
            },
            const SingleActivator(LogicalKeyboardKey.digit1, control: true): () {
              _selectModule(AppModule.archery);
              setState(() => _activeTab = TrackerTab.catat);
            },
            const SingleActivator(LogicalKeyboardKey.digit2, control: true): () {
              _selectModule(AppModule.archery);
              setState(() => _activeTab = TrackerTab.riwayat);
            },
            const SingleActivator(LogicalKeyboardKey.digit3, control: true): () {
              _selectModule(AppModule.archery);
              setState(() => _activeTab = TrackerTab.aiInsight);
            },
            const SingleActivator(LogicalKeyboardKey.digit4, control: true): () {
              _selectModule(AppModule.competitions);
            },
            const SingleActivator(LogicalKeyboardKey.comma, control: true):
                _openSettingsPage,
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              key: _scaffoldKey,
              appBar: isDexWide ? null : _buildMobileAppBar(palette),
              drawer: KemanNavigationDrawer(
                activeModule: _activeModule,
                activeTab: _activeTab,
                archerCount: _archers.length,
                competitionCount: _competitions.length,
                themeMode: _themeModeNotifier.value,
                onSelectModule: _selectModule,
                onSelectTab: (tab) {
                  _selectModule(AppModule.archery);
                  setState(() => _activeTab = tab);
                },
                onOpenSettings: _openSettingsPage,
                onThemeModeChanged: _handleThemeModeChanged,
              ),
              bottomNavigationBar:
                  isDexWide || _activeModule != AppModule.archery
                      ? null
                      : _buildBottomNavBar(palette),
              floatingActionButton: isDexWide
                  ? null
                  : switch (_activeModule) {
                      AppModule.archers => FloatingActionButton.extended(
                          key: const Key('add_archer_fab'),
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentInk,
                          onPressed: _openAddArcherSheet,
                          icon: const Icon(Icons.add),
                          label: const Text(
                            'Tambah Pemanah',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      AppModule.competitions => FloatingActionButton.extended(
                          key: const Key('create_competition_fab'),
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentInk,
                          onPressed: () =>
                              _openCreateCompetitionWizard(isDexWide: isDexWide),
                          icon: const Icon(Icons.add),
                          label: const Text(
                            'Buat Pertandingan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      AppModule.archery => null,
                    },
              body: SafeArea(
                top: isDexWide,
                bottom: false,
                child: isDexWide
                    ? Row(
                        children: <Widget>[
                          _buildNavigationRail(palette),
                          const VerticalDivider(width: 1),
                          Expanded(
                            child: Column(
                              children: <Widget>[
                                _buildDexHeader(palette),
                                Expanded(child: wrappedBody),
                              ],
                            ),
                          ),
                        ],
                      )
                    : wrappedBody,
              ),
            ),
          ),
        );
      },
    );
  }

  PreferredSizeWidget _buildMobileAppBar(KemanPalette palette) {
    final subtitle = switch (_activeModule) {
      AppModule.archers => 'Pemanah · ${_archers.length} terdaftar',
      AppModule.archery => _activeTab.subtitle,
      AppModule.competitions => 'Pertandingan · ${_competitions.length} acara',
    };
    return AppBar(
      titleSpacing: 4,
      leading: IconButton(
        key: const Key('open_drawer_btn'),
        tooltip: 'Buka Menu',
        icon: const Icon(Icons.menu),
        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      title: Row(
        children: <Widget>[
          const KemanBowMark(size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Keman Tracker',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  subtitle,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: <Widget>[
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'WIB',
                style: TextStyle(
                  fontSize: 9.5,
                  letterSpacing: 0.9,
                  color: palette.textMuted,
                ),
              ),
              Text(
                getTodayWib(),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: palette.textPrimary,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomNavBar(KemanPalette palette) {
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: palette.borderSubtle)),
      ),
      child: NavigationBar(
        key: const Key('nav_bar'),
        selectedIndex: _activeTab.index,
        onDestinationSelected: (idx) =>
            setState(() => _activeTab = TrackerTab.values[idx]),
        destinations: <NavigationDestination>[
          for (final tab in TrackerTab.values)
            NavigationDestination(
              key: Key('nav_bar_${tab.name}'),
              icon: Icon(tab.icon),
              selectedIcon: Icon(tab.selectedIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }

  Widget _buildNavigationRail(KemanPalette palette) {
    final themeIcon = switch (_themeModeNotifier.value) {
      ThemeMode.dark => Icons.dark_mode_outlined,
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.system => Icons.brightness_auto_outlined,
    };

    final railIndex = switch (_activeModule) {
      AppModule.archers => 0,
      AppModule.archery => 1 + _activeTab.index,
      AppModule.competitions => 4,
    };

    return NavigationRail(
      key: const Key('nav_rail'),
      selectedIndex: railIndex,
      labelType: NavigationRailLabelType.all,
      onDestinationSelected: (idx) {
        if (idx == 0) {
          _selectModule(AppModule.archers);
        } else if (idx == 4) {
          _selectModule(AppModule.competitions);
        } else {
          _selectModule(AppModule.archery);
          setState(() => _activeTab = TrackerTab.values[idx - 1]);
        }
      },
      leading: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 14),
        child: Column(
          children: <Widget>[
            IconButton(
              key: const Key('open_drawer_btn'),
              tooltip: 'Buka Menu & Modul',
              icon: const Icon(Icons.menu),
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            ),
            const SizedBox(height: 8),
            const KemanBowMark(size: 36),
          ],
        ),
      ),
      destinations: <NavigationRailDestination>[
        const NavigationRailDestination(
          icon: Icon(Icons.groups_outlined),
          selectedIcon: Icon(Icons.groups),
          label: Text('Pemanah'),
        ),
        for (final tab in TrackerTab.values)
          NavigationRailDestination(
            icon: Icon(tab.icon),
            selectedIcon: Icon(tab.selectedIcon),
            label: Text(tab.label),
          ),
        const NavigationRailDestination(
          icon: Icon(Icons.emoji_events_outlined),
          selectedIcon: Icon(Icons.emoji_events),
          label: Text('Pertandingan'),
        ),
      ],
      trailing: Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                IconButton(
                  key: const Key('rail_theme_btn'),
                  tooltip: 'Ganti Tema (Gelap / Terang / Sistem)',
                  icon: Icon(themeIcon, color: palette.textSecondary),
                  onPressed: _cycleThemeMode,
                ),
                const SizedBox(height: 4),
                IconButton(
                  key: const Key('rail_settings_btn'),
                  tooltip: 'Pengaturan & Data (Ctrl+,)',
                  icon: Icon(
                    Icons.settings_outlined,
                    color: palette.textSecondary,
                  ),
                  onPressed: _openSettingsPage,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDexHeader(KemanPalette palette) {
    final headerTitle = switch (_activeModule) {
      AppModule.archers => 'Keman Tracker · Pemanah (${_archers.length})',
      AppModule.archery => 'Keman Tracker · ${_activeTab.subtitle}',
      AppModule.competitions =>
        'Keman Tracker · Pertandingan (${_competitions.length})',
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.borderSubtle)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  headerTitle,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.25,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  'Modul ${_activeModule.label} · Ctrl+0 Pemanah · Ctrl+1/2/3 Panahan · Ctrl+4 Pertandingan · Ctrl+, pengaturan',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                'WIB',
                style: TextStyle(
                  fontSize: 10,
                  letterSpacing: 1.0,
                  color: palette.textMuted,
                ),
              ),
              Text(
                getTodayWib(),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: palette.textPrimary,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
