import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/app_navigation.dart';
import '../models/archery_session.dart';
import '../theme/keman_theme.dart';
import '../widgets/keman_common_widgets.dart';

/// Halaman penuh Material 3 untuk Pengaturan Tema, URL Backend AI, Data CSV/JSON, dan Reset Harian.
class SettingsDataPage extends StatefulWidget {
  const SettingsDataPage({
    super.key,
    required this.entriesListenable,
    required this.themeModeListenable,
    required this.backendUrlListenable,
    required this.onThemeModeChanged,
    required this.onSaveBackendUrl,
    required this.onBackupJson,
    required this.onExportCsv,
    required this.onImportCsv,
    required this.onLoadSampleCsv,
    required this.onConfirmResetDate,
    required this.onPickDate,
  });

  final ValueListenable<List<ArcherySession>> entriesListenable;
  final ValueListenable<ThemeMode> themeModeListenable;
  final ValueListenable<String> backendUrlListenable;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function(String url) onSaveBackendUrl;
  final Future<void> Function() onBackupJson;
  final Future<void> Function(List<ArcherySession> scopedEntries) onExportCsv;
  final Future<void> Function() onImportCsv;
  final Future<void> Function() onLoadSampleCsv;
  final Future<void> Function(String targetDateWib) onConfirmResetDate;
  final Future<void> Function({
    required String initialDateWib,
    required ValueChanged<String> onPicked,
  }) onPickDate;

  @override
  State<SettingsDataPage> createState() => _SettingsDataPageState();
}

class _SettingsDataPageState extends State<SettingsDataPage> {
  late final TextEditingController _urlCtrl;
  DateFilterMode _exportMode = DateFilterMode.all;
  String _exportDateWib = '';
  String _resetDateWib = getTodayWib();

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.backendUrlListenable.value);
    widget.backendUrlListenable.addListener(_syncBackendUrl);
  }

  @override
  void dispose() {
    widget.backendUrlListenable.removeListener(_syncBackendUrl);
    _urlCtrl.dispose();
    super.dispose();
  }

  void _syncBackendUrl() {
    final next = widget.backendUrlListenable.value;
    if (_urlCtrl.text != next) {
      _urlCtrl.text = next;
    }
  }

  void _showFeedback(String message, {bool isWarning = false}) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: Duration(seconds: isWarning ? 3 : 2),
        ),
      );
  }

  Future<void> _handleSaveUrl() async {
    final value = _urlCtrl.text.trim();
    await widget.onSaveBackendUrl(value);
    if (!mounted) {
      return;
    }
    _showFeedback(
      value.isEmpty
          ? 'URL Backend AI dikosongkan.'
          : 'URL Backend AI berhasil disimpan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan & Data'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _buildThemeCard(palette),
                  const SizedBox(height: 16),
                  _buildBackendCard(palette),
                  const SizedBox(height: 16),
                  _buildDataCard(palette),
                  const SizedBox(height: 16),
                  _buildAboutCard(palette),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThemeCard(KemanPalette palette) {
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Tampilan (Tema)',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pilih tema gelap obsidian, terang perkamen, atau ikuti pengaturan sistem perangkat.',
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<ThemeMode>(
            valueListenable: widget.themeModeListenable,
            builder: (context, mode, _) {
              return SegmentedButton<ThemeMode>(
                key: const Key('settings_theme_segmented'),
                segments: const <ButtonSegment<ThemeMode>>[
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 17),
                    label: Text('Gelap'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 17),
                    label: Text('Terang'),
                  ),
                  ButtonSegment<ThemeMode>(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined, size: 17),
                    label: Text('Sistem'),
                  ),
                ],
                selected: <ThemeMode>{mode},
                onSelectionChanged: (selection) {
                  if (selection.isNotEmpty) {
                    widget.onThemeModeChanged(selection.first);
                  }
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBackendCard(KemanPalette palette) {
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Backend AI Insight',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Masukkan URL server proxy HTTPS (POST /api/tracker-insight). API key hanya disimpan di server.',
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 12),
          const KemanFieldLabel('URL Backend AI (opsional, HTTPS)'),
          TextField(
            key: const Key('settings_backend_url_input'),
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              hintText: 'Contoh: https://api.domain-anda.id',
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              key: const Key('settings_save_url_btn'),
              onPressed: _handleSaveUrl,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('Simpan URL'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDataCard(KemanPalette palette) {
    return ValueListenableBuilder<List<ArcherySession>>(
      valueListenable: widget.entriesListenable,
      builder: (context, allEntries, _) {
        final scopedExport = filterSessionsByDate(
          allEntries,
          mode: _exportMode,
          specificDateWib: _exportDateWib,
        );
        final resetCount =
            allEntries.where((e) => e.dateWib == _resetDateWib).length;

        return KemanSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Data & Sanitasi',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              const SanitizationBanner(),
              const SizedBox(height: 14),
              const KemanFieldLabel('Cakupan Export CSV'),
              DateFilterChipBar(
                keyPrefix: 'export_filter',
                mode: _exportMode,
                specificDateWib: _exportDateWib,
                onModeChanged: (mode) => setState(() {
                  _exportMode = mode;
                  if (mode == DateFilterMode.all) {
                    _exportDateWib = '';
                  }
                }),
                onPickSpecificDate: () => widget.onPickDate(
                  initialDateWib:
                      _exportDateWib.isEmpty ? getTodayWib() : _exportDateWib,
                  onPicked: (d) => setState(() {
                    _exportMode = DateFilterMode.specificDate;
                    _exportDateWib = d;
                  }),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${scopedExport.length} sesi siap diekspor (${describeDateFilter(_exportMode, _exportDateWib)}) · total ${allEntries.length} sesi tersimpan',
                key: const Key('export_scope_count'),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  color: palette.textMuted,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: const Key('settings_backup_json_btn'),
                    onPressed: widget.onBackupJson,
                    icon: const Icon(Icons.backup_outlined, size: 17),
                    label: const Text('Backup JSON'),
                  ),
                  FilledButton.tonalIcon(
                    key: const Key('settings_export_csv_btn'),
                    onPressed: () => widget.onExportCsv(scopedExport),
                    icon: const Icon(Icons.download_outlined, size: 17),
                    label: const Text('Export CSV'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('settings_import_csv_btn'),
                    onPressed: widget.onImportCsv,
                    icon: const Icon(Icons.upload_file_outlined, size: 17),
                    label: const Text('Import CSV'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('settings_sample_csv_btn'),
                    onPressed: widget.onLoadSampleCsv,
                    icon: const Icon(Icons.dataset_outlined, size: 17),
                    label: const Text('Muat Contoh CSV'),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(),
              ),
              Text(
                'Reset Harian',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  InkWell(
                    key: const Key('settings_reset_date_picker'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => widget.onPickDate(
                      initialDateWib: _resetDateWib,
                      onPicked: (d) => setState(() => _resetDateWib = d),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.input,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: palette.borderStrong),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$_resetDateWib · $resetCount sesi',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 12.5,
                              color: palette.textPrimary,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: const Key('settings_reset_daily_btn'),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: palette.dangerBg,
                      foregroundColor: palette.danger,
                      side: BorderSide(color: palette.dangerBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => widget.onConfirmResetDate(_resetDateWib),
                    icon: const Icon(Icons.delete_outline, size: 17),
                    label: const Text('Reset Harian'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAboutCard(KemanPalette palette) {
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Tentang Aplikasi',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          _infoRow(palette, 'Aplikasi', 'Keman Tracker'),
          const SizedBox(height: 6),
          _infoRow(palette, 'Versi', appVersionLabel),
          const SizedBox(height: 6),
          _infoRow(palette, 'Package ID', appPackageId),
          const SizedBox(height: 6),
          _infoRow(palette, 'Penyimpanan', 'Offline-first (perangkat lokal)'),
        ],
      ),
    );
  }

  Widget _infoRow(KemanPalette palette, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: TextStyle(fontSize: 12.5, color: palette.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: label == 'Versi' || label == 'Package ID'
                  ? 'monospace'
                  : null,
              fontSize: 12.5,
              color: palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
