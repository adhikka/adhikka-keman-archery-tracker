import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/archery_session.dart';
import '../services/ai_insight_client.dart';
import '../services/csv_sanitizer.dart';
import '../services/file_transfer_service.dart';
import '../services/storage_service.dart';
import '../theme/keman_theme.dart';
import '../widgets/arrow_scores_input.dart';
import '../widgets/bow_mark.dart';
import '../widgets/score_trend_card.dart';

enum DateFilterMode { today, sevenDays, all, specificDate }

class TrackerHomePage extends StatefulWidget {
  const TrackerHomePage({
    super.key,
    this.storageService,
    this.aiClient,
    this.fileTransferService,
  });

  final StorageService? storageService;
  final AiInsightClient? aiClient;
  final FileTransferService? fileTransferService;

  @override
  State<TrackerHomePage> createState() => _TrackerHomePageState();
}

class _TrackerHomePageState extends State<TrackerHomePage> {
  late final StorageService _storage;
  late final AiInsightClient _aiClient;
  late final FileTransferService _fileTransfer;

  final _bowCtrl = TextEditingController(text: defaultBow);
  final _drawLengthCtrl = TextEditingController(text: defaultDrawLength);
  final _distanceCtrl = TextEditingController(text: '18');
  final _arrowCountCtrl = TextEditingController(text: '6');
  final _notesCtrl = TextEditingController();
  final _backendUrlCtrl = TextEditingController();
  final _aiFocusCtrl = TextEditingController();

  String _selectedTechnique = defaultTechnique;
  String _formDateWib = getTodayWib();
  DateFilterMode _filterMode = DateFilterMode.all;
  String _filterDateWib = '';
  String _trendDateWib = getTodayWib();

  List<int?> _arrowScores = List<int?>.filled(6, null, growable: true);
  int _activeArrowIndex = 0;
  final Set<String> _expandedArrowSessionIds = <String>{};

  List<ArcherySession> _entries = <ArcherySession>[];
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

  @override
  void initState() {
    super.initState();
    _storage = widget.storageService ?? StorageService();
    _aiClient = widget.aiClient ?? AiInsightClient();
    _fileTransfer = widget.fileTransferService ?? const FileTransferService();

    _arrowCountCtrl.addListener(_onArrowCountChanged);
    _notesCtrl.addListener(_onNotesChanged);

    _bootstrap();
  }

  @override
  void dispose() {
    _aiClient.cancelActiveRequest();
    _bowCtrl.dispose();
    _drawLengthCtrl.dispose();
    _distanceCtrl.dispose();
    _arrowCountCtrl.dispose();
    _notesCtrl.dispose();
    _backendUrlCtrl.dispose();
    _aiFocusCtrl.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final loadedEntries = await _storage.loadEntries();
    final savedUrl = await _storage.loadBackendUrl();
    if (!mounted) {
      return;
    }
    setState(() {
      _entries = loadedEntries;
      _backendUrlCtrl.text = savedUrl;
      _isBootstrapping = false;
    });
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

  List<ArcherySession> get _filteredEntries {
    final today = getTodayWib();
    final cutoff7 = getDateDaysAgoWib(6);

    final filtered = _entries.where((entry) {
      switch (_filterMode) {
        case DateFilterMode.today:
          return entry.dateWib == today;
        case DateFilterMode.sevenDays:
          return entry.dateWib.compareTo(cutoff7) >= 0 &&
              entry.dateWib.compareTo(today) <= 0;
        case DateFilterMode.specificDate:
          return _filterDateWib.isEmpty || entry.dateWib == _filterDateWib;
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

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  void _showToast(String message, {bool isError = false, bool isWarning = false}) {
    if (!mounted) {
      return;
    }
    final bg = isError
        ? const Color(0xFF281917)
        : isWarning
            ? const Color(0xFF241F15)
            : const Color(0xFF1B241E);
    final border = isError
        ? const Color(0x73CF6B5F)
        : isWarning
            ? KemanColors.borderAccent
            : const Color(0x7373A987);
    final textColor = isError
        ? const Color(0xFFF3B5AD)
        : isWarning
            ? KemanColors.accentTextLight
            : const Color(0xFFC2E2CD);

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: border),
          ),
          content: Text(message, style: TextStyle(color: textColor, fontSize: 13.5)),
          duration: const Duration(seconds: 3),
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
    required String initialDateWib,
    required ValueChanged<String> onPicked,
  }) async {
    final initial = DateTime.tryParse(initialDateWib) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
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
      _drawLengthCtrl.text.trim().isEmpty ? defaultDrawLength : _drawLengthCtrl.text.trim(),
    );
    final distanceM = double.tryParse(_distanceCtrl.text.trim().replaceAll(',', '.'));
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
      _entries = <ArcherySession>[newSession, ..._entries];
      _arrowScores = List<int?>.filled(filledScores.length, null, growable: true);
      _activeArrowIndex = 0;
      _notesCtrl.clear();
    });
    await _persistEntries();

    final totalRedacted = cleanBow.redactedCount + cleanNotes.redactedCount;
    if (totalRedacted > 0) {
      _showToast(
        'Sesi disimpan. $totalRedacted pola sensitif otomatis disamarkan.',
        isWarning: true,
      );
    } else {
      _showToast('Sesi panahan berhasil disimpan di perangkat.');
    }
  }

  Future<void> _deleteEntry(String id) async {
    setState(() {
      _entries = _entries.where((e) => e.id != id).toList();
    });
    await _persistEntries();
    _showToast('Sesi dihapus.', isWarning: true);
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
    _entries = byId.values.toList();
    return (added: added, updated: updated);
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
      _showToast('Backup JSON siap disimpan/dibagikan (${sanitizedEntries.length} sesi).');
    } catch (e) {
      _showToast('Gagal menyiapkan backup JSON: $e', isError: true);
    }
  }

  Future<void> _handleExportCsv() async {
    final filtered = _filteredEntries;
    if (filtered.isEmpty) {
      _showToast('Tidak ada data pada filter aktif untuk diekspor.', isWarning: true);
      return;
    }

    try {
      final report = exportEntriesToSanitizedCsv(filtered);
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
      _showToast('Export CSV siap: ${filtered.length} sesi$info.');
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
      final csvText = await rootBundle.loadString('assets/sample-archery-log.csv');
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

  Future<void> _confirmResetDaily() async {
    final targetDate = _filterMode == DateFilterMode.specificDate && _filterDateWib.isNotEmpty
        ? _filterDateWib
        : getTodayWib();
    final count = _entries.where((e) => e.dateWib == targetDate).length;

    if (count == 0) {
      _showToast('Tidak ada catatan untuk tanggal $targetDate.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Reset Harian'),
        content: Text(
          'Hapus $count catatan latihan pada tanggal $targetDate (WIB)? Pastikan Anda sudah menyimpan Backup JSON atau Export CSV terlebih dahulu.',
          style: const TextStyle(color: KemanColors.textSecondary, height: 1.45),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal', style: TextStyle(color: KemanColors.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: KemanColors.dangerSolid,
              foregroundColor: const Color(0xFFFFF5F3),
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
        _entries = _entries.where((e) => e.dateWib != targetDate).toList();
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

    final filtered = _filteredEntries;
    if (filtered.isEmpty) {
      setState(() {
        _aiStatusMessage =
            'Tidak ada sesi pada filter aktif. Simpan atau muat data contoh terlebih dahulu.';
        _aiStatusIsError = true;
      });
      return;
    }

    final backendUrl = _backendUrlCtrl.text.trim();
    await _storage.saveBackendUrl(backendUrl);

    final report = exportEntriesToSanitizedCsv(filtered);
    setState(() {
      _aiLoading = true;
      _aiResult = null;
      _aiStatusMessage = 'Mengirim CSV tersanitasi ke POST /api/tracker-insight...';
      _aiStatusIsError = false;
    });

    try {
      final dateFilterLabel = _filterMode == DateFilterMode.specificDate && _filterDateWib.isNotEmpty
          ? _filterDateWib
          : _filterMode.name;

      final result = await _aiClient.requestTrackerInsight(
        endpointUrl: backendUrl,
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

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredEntries;
    final csvReport = filtered.isEmpty
        ? const CsvSanitizeReport(csv: '', redactedCount: 0, categories: [], rowCount: 0)
        : exportEntriesToSanitizedCsv(filtered);
    final payloadBytes = filtered.isEmpty
        ? 0
        : utf8.encode(jsonEncode(<String, String>{'csv': csvReport.csv})).length;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -1.15),
            radius: 1.15,
            colors: <Color>[Color(0x16D4A259), KemanColors.canvas],
          ),
        ),
        child: SafeArea(
          child: _isBootstrapping
              ? const Center(
                  child: CircularProgressIndicator(color: KemanColors.accent),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final isDexWide = constraints.maxWidth >= 900;
                    final horizontalPad = isDexWide ? 28.0 : 16.0;

                    return CallbackShortcuts(
                      bindings: <ShortcutActivator, VoidCallback>{
                        const SingleActivator(LogicalKeyboardKey.enter, control: true):
                            _saveSession,
                        const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                            _saveSession,
                      },
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          horizontalPad,
                          14,
                          horizontalPad,
                          32,
                        ),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1280),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                _buildHeader(),
                                const SizedBox(height: 14),
                                _buildSafetyBanner(),
                                const SizedBox(height: 16),
                                if (isDexWide)
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      SizedBox(
                                        width: 390,
                                        child: _buildFormPanel(showShortcutHint: true),
                                      ),
                                      const SizedBox(width: 20),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.stretch,
                                          children: <Widget>[
                                            _buildSummaryStrip(filtered, wide: true),
                                            const SizedBox(height: 16),
                                            _buildHistoryPanel(filtered),
                                            const SizedBox(height: 16),
                                            ScoreTrendCard(
                                              entries: _entries,
                                              selectedDateWib: _trendDateWib,
                                              onPickDate: () => _pickDate(
                                                initialDateWib: _trendDateWib,
                                                onPicked: (d) =>
                                                    setState(() => _trendDateWib = d),
                                              ),
                                            ),
                                            const SizedBox(height: 16),
                                            _buildAiInsightPanel(csvReport, payloadBytes),
                                          ],
                                        ),
                                      ),
                                    ],
                                  )
                                else
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: <Widget>[
                                      _buildFormPanel(showShortcutHint: false),
                                      const SizedBox(height: 16),
                                      _buildSummaryStrip(filtered, wide: false),
                                      const SizedBox(height: 16),
                                      _buildHistoryPanel(filtered),
                                      const SizedBox(height: 16),
                                      ScoreTrendCard(
                                        entries: _entries,
                                        selectedDateWib: _trendDateWib,
                                        onPickDate: () => _pickDate(
                                          initialDateWib: _trendDateWib,
                                          onPicked: (d) =>
                                              setState(() => _trendDateWib = d),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _buildAiInsightPanel(csvReport, payloadBytes),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: <Widget>[
        const KemanBowMark(size: 38),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Keman Tracker',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: KemanColors.textPrimary,
                ),
              ),
              Text(
                'Panahan Tradisional · Log Sesi',
                style: TextStyle(fontSize: 12.5, color: KemanColors.textSecondary),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            const Text(
              'WIB',
              style: TextStyle(
                fontSize: 10.5,
                letterSpacing: 1.0,
                color: KemanColors.textMuted,
              ),
            ),
            Text(
              getTodayWib(),
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: KemanColors.textPrimary,
                fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSafetyBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: KemanColors.bannerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: KemanColors.borderAccent),
      ),
      child: const Row(
        children: <Widget>[
          Icon(Icons.shield_outlined, size: 19, color: KemanColors.accent),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pastikan catatan log sudah disanitasi sebelum diekspor.',
              style: TextStyle(
                color: Color(0xFFE8CFA3),
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panelCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KemanColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KemanColors.borderSubtle),
      ),
      child: child,
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: KemanColors.textSecondary,
        ),
      ),
    );
  }

  Widget _buildPresetChip(String label, VoidCallback onTap, {Key? key}) {
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: 30, minWidth: 38),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: KemanColors.elevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: KemanColors.borderSubtle),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: KemanColors.textSecondary,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _buildFormPanel({required bool showShortcutHint}) {
    return _panelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Input Sesi Cepat',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              if (showShortcutHint)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: KemanColors.borderSubtle),
                  ),
                  child: const Text(
                    'Ctrl+Enter',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: KemanColors.textMuted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _fieldLabel('Busur'),
          TextField(
            controller: _bowCtrl,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 14),
          _fieldLabel('Draw Length'),
          TextField(
            controller: _drawLengthCtrl,
            style: const TextStyle(fontFamily: 'monospace'),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: drawLengthPresets
                .map(
                  (preset) => _buildPresetChip(
                    preset,
                    () => setState(() => _drawLengthCtrl.text = preset),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _fieldLabel('Teknik'),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selectedTechnique,
                      dropdownColor: KemanColors.elevated,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 11, vertical: 12),
                      ),
                      items: techniqueOptions
                          .map(
                            (tech) => DropdownMenuItem(
                              value: tech,
                              child: Text(tech, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedTechnique = val);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _fieldLabel('Tanggal (WIB)'),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => _pickDate(
                        initialDateWib: _formDateWib,
                        onPicked: (d) => setState(() => _formDateWib = d),
                      ),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          contentPadding: EdgeInsets.symmetric(horizontal: 11, vertical: 12),
                          suffixIconConstraints: BoxConstraints(minWidth: 32, minHeight: 32),
                          suffixIcon: Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: KemanColors.textSecondary,
                          ),
                        ),
                        child: Text(
                          _formDateWib,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _fieldLabel('Jarak (m)'),
          TextField(
            controller: _distanceCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: distancePresets
                .map(
                  (d) => _buildPresetChip(
                    '${d}m',
                    () => setState(() => _distanceCtrl.text = '$d'),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          _fieldLabel('Jumlah Anak Panah'),
          Row(
            children: <Widget>[
              _stepperButton(
                label: '−',
                onTap: () {
                  final cur = int.tryParse(_arrowCountCtrl.text.trim()) ?? 1;
                  final next = cur > 1 ? cur - 1 : 1;
                  setState(() {
                    _arrowCountCtrl.text = '$next';
                    _syncArrowScoreSlots(next);
                  });
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('arrow_count_input'),
                  controller: _arrowCountCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _stepperButton(
                label: '+',
                onTap: () {
                  final cur = int.tryParse(_arrowCountCtrl.text.trim()) ?? 0;
                  final next = cur < maxArrowsPerSession
                      ? cur + 1
                      : maxArrowsPerSession;
                  setState(() {
                    _arrowCountCtrl.text = '$next';
                    _syncArrowScoreSlots(next);
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: arrowCountPresets
                .map(
                  (c) => _buildPresetChip(
                    '$c',
                    () => setState(() {
                      _arrowCountCtrl.text = '$c';
                      _syncArrowScoreSlots(c);
                    }),
                    key: Key('arrow_count_preset_$c'),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          ArrowScoresInput(
            scores: _arrowScores,
            activeIndex: _activeArrowIndex,
            onScoreChanged: (idx, score) {
              setState(() {
                if (idx >= 0 && idx < _arrowScores.length) {
                  _arrowScores[idx] = score;
                }
              });
            },
            onActiveIndexChanged: (idx) {
              setState(() {
                if (_arrowScores.isNotEmpty) {
                  _activeArrowIndex = idx.clamp(0, _arrowScores.length - 1);
                }
              });
            },
            onClearAll: () {
              setState(() {
                _arrowScores = List<int?>.filled(
                  _arrowScores.length,
                  null,
                  growable: true,
                );
                _activeArrowIndex = 0;
              });
            },
          ),
          const SizedBox(height: 14),
          _fieldLabel('Total Skor'),
          Container(
            key: const Key('total_score_display'),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              color: KemanColors.input,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: KemanColors.borderStrong),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '$_computedTotalScore',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: KemanColors.accent,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'pts · otomatis (A1–A${_arrowScores.length})',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: KemanColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Rata-rata: ${formatDecimalId(_computedAveragePerArrow)} poin / panah',
            key: const Key('average_score_display'),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: KemanColors.textMuted,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 14),
          _fieldLabel('Catatan Rilis'),
          TextField(
            key: const Key('notes_input'),
            controller: _notesCtrl,
            minLines: 3,
            maxLines: 5,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText:
                  'Contoh: thumb ring pas, khatra stabil, sedikit dorong bahu depan di akhir rilis.',
              counterText: '',
            ),
          ),
          if (_notesSanitizePreview.redactedCount > 0) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Terdeteksi ${_notesSanitizePreview.redactedCount} pola sensitif (${_notesSanitizePreview.categories.join(', ')}) — akan disamarkan otomatis saat simpan/ekspor.',
              style: const TextStyle(
                color: Color(0xFFE6BE78),
                fontSize: 12,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: KemanColors.accent,
                    foregroundColor: KemanColors.accentInk,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                  onPressed: _saveSession,
                  child: const Text('Simpan Sesi'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: KemanColors.textSecondary,
                  side: const BorderSide(color: KemanColors.borderSubtle),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: _resetFormToDefaults,
                child: const Text('Reset Form'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stepperButton({required String label, required VoidCallback onTap}) {
    return SizedBox(
      width: 46,
      height: 46,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: KemanColors.elevated,
          foregroundColor: KemanColors.textPrimary,
          side: const BorderSide(color: KemanColors.borderStrong),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Text(label, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
      ),
    );
  }

  Widget _buildSummaryStrip(List<ArcherySession> filtered, {required bool wide}) {
    final sessions = filtered.length;
    final arrows = filtered.fold<int>(0, (sum, e) => sum + e.arrowCount);
    final score = filtered.fold<double>(0, (sum, e) => sum + e.totalScore);
    final avg = arrows > 0 ? score / arrows : 0.0;

    final cells = <Widget>[
      _metricTile('SESI', '$sessions'),
      _metricTile('TOTAL PANAH', '$arrows'),
      _metricTile('TOTAL SKOR', formatNumberValue(score)),
      _metricTile('RATA-RATA / PANAH', formatDecimalId(avg), accent: true),
    ];

    return Container(
      decoration: BoxDecoration(
        color: KemanColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: KemanColors.borderSubtle),
      ),
      child: wide
          ? Row(
              children: cells
                  .asMap()
                  .entries
                  .map(
                    (entry) => Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: entry.key == 0
                              ? null
                              : const Border(
                                  left: BorderSide(color: KemanColors.borderSubtle),
                                ),
                        ),
                        child: entry.value,
                      ),
                    ),
                  )
                  .toList(),
            )
          : Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(child: cells[0]),
                    Container(width: 1, height: 64, color: KemanColors.borderSubtle),
                    Expanded(child: cells[1]),
                  ],
                ),
                Container(height: 1, color: KemanColors.borderSubtle),
                Row(
                  children: <Widget>[
                    Expanded(child: cells[2]),
                    Container(width: 1, height: 64, color: KemanColors.borderSubtle),
                    Expanded(child: cells[3]),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _metricTile(String label, String value, {bool accent = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.7,
              color: KemanColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 21,
              fontWeight: FontWeight.w600,
              color: accent ? KemanColors.accent : KemanColors.textPrimary,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterPill(String label, bool active, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? KemanColors.accentSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? KemanColors.borderAccent : KemanColors.borderSubtle,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: active ? KemanColors.accentTextLight : KemanColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryPanel(List<ArcherySession> filtered) {
    return _panelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'Riwayat Latihan',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              _buildFilterPill(
                'Hari Ini',
                _filterMode == DateFilterMode.today,
                () => setState(() => _filterMode = DateFilterMode.today),
              ),
              _buildFilterPill(
                '7 Hari',
                _filterMode == DateFilterMode.sevenDays,
                () => setState(() => _filterMode = DateFilterMode.sevenDays),
              ),
              _buildFilterPill(
                'Semua',
                _filterMode == DateFilterMode.all,
                () => setState(() {
                  _filterMode = DateFilterMode.all;
                  _filterDateWib = '';
                }),
              ),
              _buildFilterPill(
                _filterMode == DateFilterMode.specificDate && _filterDateWib.isNotEmpty
                    ? _filterDateWib
                    : 'Pilih Tanggal',
                _filterMode == DateFilterMode.specificDate,
                () => _pickDate(
                  initialDateWib: _filterDateWib.isEmpty ? getTodayWib() : _filterDateWib,
                  onPicked: (d) => setState(() {
                    _filterMode = DateFilterMode.specificDate;
                    _filterDateWib = d;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: KemanColors.borderSubtle),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _toolbarButton('Backup JSON', _handleBackupJson),
              _toolbarButton('Export CSV', _handleExportCsv),
              _toolbarButton('Import CSV', _handleImportCsv),
              _toolbarButton('Muat Contoh CSV', _handleLoadSampleCsv, subtle: true),
              _toolbarButton('Reset Harian', _confirmResetDaily, danger: true),
            ],
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: KemanColors.borderStrong,
                  style: BorderStyle.solid,
                ),
              ),
              child: const Column(
                children: <Widget>[
                  Text(
                    'Belum ada catatan pada filter ini',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Simpan sesi pertama dari form input cepat, impor CSV, atau muat data contoh yang aman untuk mencoba fitur ekspor dan analisis.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: KemanColors.textSecondary),
                  ),
                ],
              ),
            )
          else
            Column(
              children: filtered
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _buildSessionCard(entry),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _toolbarButton(
    String label,
    VoidCallback onPressed, {
    bool danger = false,
    bool subtle = false,
  }) {
    final bg = danger
        ? KemanColors.dangerBg
        : subtle
            ? Colors.transparent
            : KemanColors.elevated;
    final fg = danger
        ? KemanColors.danger
        : subtle
            ? KemanColors.textSecondary
            : KemanColors.textPrimary;
    final border = danger
        ? const Color(0x59CF6B5F)
        : subtle
            ? KemanColors.borderSubtle
            : KemanColors.borderStrong;

    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        backgroundColor: bg,
        foregroundColor: fg,
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      onPressed: onPressed,
      child: Text(label),
    );
  }

  Widget _buildSessionCard(ArcherySession entry) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KemanColors.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: KemanColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      entry.bow,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: KemanColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      children: <String>[
                        entry.dateWib,
                        entry.technique,
                        'DL ${entry.drawLength}',
                        '${formatNumberValue(entry.distanceM)} m',
                        '${entry.arrowCount} panah',
                      ]
                          .map(
                            (part) => Text(
                              part,
                              style: const TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                color: KemanColors.textSecondary,
                                fontFeatures: <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Text(
                    '${formatNumberValue(entry.totalScore)} pts',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: KemanColors.accent,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    '${formatDecimalId(entry.averagePerArrow)} / panah',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: KemanColors.textMuted,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (entry.arrowScores.isNotEmpty) ...<Widget>[
            const SizedBox(height: 9),
            _buildArrowScoreBadges(entry),
          ],
          if (entry.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 9),
            Text(
              entry.notes,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFFCFCAC0),
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 9),
          const Divider(height: 1, color: Color(0x10ECE8DF)),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  entry.id,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: KemanColors.textMuted,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  foregroundColor: KemanColors.textMuted,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () => _deleteEntry(entry.id),
                child: const Text('Hapus', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArrowScoreBadges(ArcherySession entry) {
    final scores = entry.arrowScores;
    final hasOverflow = scores.length > 12;
    final isExpanded = _expandedArrowSessionIds.contains(entry.id);
    final visibleCount = (!hasOverflow || isExpanded) ? scores.length : 12;

    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: <Widget>[
        for (var i = 0; i < visibleCount; i += 1)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: scores[i] >= 9 ? KemanColors.accentSoft : KemanColors.input,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: scores[i] >= 9
                    ? KemanColors.borderAccent
                    : KemanColors.borderSubtle,
              ),
            ),
            child: Text(
              'A${i + 1}:${scores[i]}',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: scores[i] >= 9
                    ? KemanColors.accentTextLight
                    : KemanColors.textSecondary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        if (hasOverflow)
          InkWell(
            key: Key('toggle_arrows_${entry.id}'),
            borderRadius: BorderRadius.circular(5),
            onTap: () {
              setState(() {
                if (isExpanded) {
                  _expandedArrowSessionIds.remove(entry.id);
                } else {
                  _expandedArrowSessionIds.add(entry.id);
                }
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: KemanColors.borderStrong),
              ),
              child: Text(
                isExpanded ? 'Ringkas' : '+${scores.length - 12} lainnya',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: KemanColors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAiInsightPanel(CsvSanitizeReport csvReport, int payloadBytes) {
    final isOver = payloadBytes > maxPayloadBytes;

    return _panelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'AI Insight (Aman)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'CSV disanitasi ulang sebelum dikirim (maks. 256 KB). API key hanya di server.',
                    style: TextStyle(fontSize: 12, color: KemanColors.textSecondary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isOver ? KemanColors.dangerBg : KemanColors.elevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isOver ? const Color(0x73CF6B5F) : KemanColors.borderSubtle,
                  ),
                ),
                child: Text(
                  '${_formatBytes(payloadBytes)} / 256 KB',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: isOver ? KemanColors.danger : KemanColors.textSecondary,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _fieldLabel('URL Backend AI (opsional, HTTPS)'),
          TextField(
            controller: _backendUrlCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'Contoh: https://api.domain-anda.id',
            ),
          ),
          const SizedBox(height: 12),
          _fieldLabel('Fokus Evaluasi (opsional)'),
          TextField(
            controller: _aiFocusCtrl,
            maxLength: 200,
            decoration: const InputDecoration(
              hintText: 'Contoh: konsistensi rilis thumb-draw & jarak 18m',
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  backgroundColor: KemanColors.accent,
                  foregroundColor: KemanColors.accentInk,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                onPressed: _aiLoading ? null : _handleRequestInsight,
                child: Text(_aiLoading ? 'Menganalisis...' : 'Analisis dengan AI'),
              ),
              if (_aiLoading)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: KemanColors.textSecondary,
                    side: const BorderSide(color: KemanColors.borderSubtle),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _aiClient.cancelActiveRequest,
                  child: const Text('Batal'),
                ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  foregroundColor: KemanColors.textSecondary,
                  side: const BorderSide(color: KemanColors.borderSubtle),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  textStyle: const TextStyle(fontSize: 12.5),
                ),
                onPressed: () => setState(() => _showCsvPreview = !_showCsvPreview),
                child: Text(
                  _showCsvPreview ? 'Tutup Pratinjau CSV' : 'Pratinjau CSV Tersanitasi',
                ),
              ),
            ],
          ),
          if (_showCsvPreview) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: KemanColors.input,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: KemanColors.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: const BoxDecoration(
                      color: KemanColors.elevated,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Text(
                          'Payload CSV (sanitized_flag=true)',
                          style: TextStyle(fontSize: 11.5, color: KemanColors.textSecondary),
                        ),
                        Text(
                          '${csvReport.redactedCount} pola disamarkan',
                          style: const TextStyle(fontSize: 11.5, color: KemanColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.all(12),
                    child: SelectableText(
                      csvReport.csv.isEmpty
                          ? '(Tidak ada data sesi pada filter aktif)'
                          : csvReport.csv,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: Color(0xFFC9C3B8),
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_aiStatusMessage != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _aiStatusIsError ? KemanColors.dangerBg : KemanColors.accentSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _aiStatusIsError
                      ? const Color(0x66CF6B5F)
                      : KemanColors.borderAccent,
                ),
              ),
              child: Text(
                _aiStatusMessage!,
                style: TextStyle(
                  fontSize: 13,
                  color: _aiStatusIsError
                      ? const Color(0xFFF3B5AD)
                      : KemanColors.accentTextLight,
                  height: 1.45,
                ),
              ),
            ),
          ],
          if (_aiResult != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: KemanColors.input,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: KemanColors.borderStrong),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 8,
                    runSpacing: 4,
                    children: <Widget>[
                      Text(
                        'Model: ${_aiResult!.model ?? 'Gemini'}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: KemanColors.textMuted,
                        ),
                      ),
                      Text(
                        'Sanitasi: ${_aiResult!.redactedCount} pola · ${_formatBytes(_aiResult!.payloadBytes)}',
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: KemanColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 18, color: KemanColors.borderSubtle),
                  SelectableText(
                    _aiResult!.insight.isEmpty
                        ? 'Tidak ada ringkasan yang dikembalikan.'
                        : _aiResult!.insight,
                    style: const TextStyle(fontSize: 13.5, height: 1.55),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
