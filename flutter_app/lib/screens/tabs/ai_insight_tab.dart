import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../models/app_navigation.dart';
import '../../models/archery_session.dart';
import '../../services/ai_insight_client.dart';
import '../../services/csv_sanitizer.dart';
import '../../theme/keman_theme.dart';
import '../../widgets/keman_common_widgets.dart';

/// Tab khusus AI Insight (Aman) dengan filter tanggal independen & status URL backend.
class AiInsightTab extends StatelessWidget {
  const AiInsightTab({
    super.key,
    required this.isDexWide,
    required this.filteredEntries,
    required this.filterMode,
    required this.filterDateWib,
    required this.backendUrl,
    required this.focusController,
    required this.showCsvPreview,
    required this.aiLoading,
    required this.aiStatusMessage,
    required this.aiStatusIsError,
    required this.aiResult,
    required this.onFilterModeChanged,
    required this.onPickFilterDate,
    required this.onOpenSettings,
    required this.onToggleCsvPreview,
    required this.onRequestInsight,
    required this.onCancelInsight,
  });

  final bool isDexWide;
  final List<ArcherySession> filteredEntries;
  final DateFilterMode filterMode;
  final String filterDateWib;
  final String backendUrl;
  final TextEditingController focusController;
  final bool showCsvPreview;
  final bool aiLoading;
  final String? aiStatusMessage;
  final bool aiStatusIsError;
  final TrackerInsightResult? aiResult;

  final ValueChanged<DateFilterMode> onFilterModeChanged;
  final VoidCallback onPickFilterDate;
  final VoidCallback onOpenSettings;
  final VoidCallback onToggleCsvPreview;
  final VoidCallback onRequestInsight;
  final VoidCallback onCancelInsight;

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  String _describeBackendUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      return 'URL Backend AI belum diatur';
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.host;
    }
    return trimmed;
  }

  @override
  Widget build(BuildContext context) {
    final csvReport = filteredEntries.isEmpty
        ? const CsvSanitizeReport(
            csv: '',
            redactedCount: 0,
            categories: <String>[],
            rowCount: 0,
          )
        : exportEntriesToSanitizedCsv(filteredEntries);
    final payloadBytes = filteredEntries.isEmpty
        ? 0
        : utf8.encode(jsonEncode(<String, String>{'csv': csvReport.csv})).length;
    final horizontalPad = isDexWide ? 24.0 : 16.0;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 14, horizontalPad, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const SanitizationBanner(),
              const SizedBox(height: 16),
              if (isDexWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 420,
                      child: _buildControlsCard(context, csvReport, payloadBytes),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildOutputCard(context, csvReport),
                    ),
                  ],
                )
              else ...<Widget>[
                _buildControlsCard(context, csvReport, payloadBytes),
                if (showCsvPreview ||
                    aiStatusMessage != null ||
                    aiResult != null) ...<Widget>[
                  const SizedBox(height: 16),
                  _buildOutputCard(context, csvReport),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControlsCard(
    BuildContext context,
    CsvSanitizeReport csvReport,
    int payloadBytes,
  ) {
    final palette = KemanPalette.of(context);
    final isOver = payloadBytes > maxPayloadBytes;
    final hasUrl = backendUrl.trim().isNotEmpty;

    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'AI Insight (Aman)',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'CSV disanitasi ulang sebelum dikirim (maks. 256 KB). API key hanya di server.',
                    style: TextStyle(fontSize: 12, color: palette.textSecondary),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isOver ? palette.dangerBg : palette.elevated,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: isOver ? palette.dangerBorder : palette.borderSubtle,
                  ),
                ),
                child: Text(
                  '${_formatBytes(payloadBytes)} / 256 KB',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: isOver ? palette.danger : palette.textSecondary,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Rentang Data Analisis'),
          DateFilterChipBar(
            keyPrefix: 'ai_filter',
            mode: filterMode,
            specificDateWib: filterDateWib,
            onModeChanged: onFilterModeChanged,
            onPickSpecificDate: onPickFilterDate,
          ),
          const SizedBox(height: 6),
          Text(
            '${filteredEntries.length} sesi dipilih (${describeDateFilter(filterMode, filterDateWib)}) · ${csvReport.rowCount} baris CSV',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              color: palette.textMuted,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.input,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  hasUrl ? Icons.cloud_done_outlined : Icons.cloud_off_outlined,
                  size: 18,
                  color: hasUrl ? palette.success : palette.textMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Endpoint Backend AI',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textMuted,
                        ),
                      ),
                      Text(
                        _describeBackendUrl(backendUrl),
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: hasUrl ? 'monospace' : null,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: hasUrl
                              ? palette.textPrimary
                              : palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  key: const Key('ai_configure_url_btn'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    foregroundColor: palette.accentTextLight,
                    side: BorderSide(color: palette.borderAccent),
                    backgroundColor: palette.accentSoft,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: onOpenSettings,
                  icon: const Icon(Icons.settings_outlined, size: 15),
                  label: const Text('Atur URL'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Fokus Evaluasi (opsional)'),
          TextField(
            controller: focusController,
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
                  backgroundColor: palette.accent,
                  foregroundColor: palette.accentInk,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: aiLoading ? null : onRequestInsight,
                child: Text(aiLoading ? 'Menganalisis...' : 'Analisis dengan AI'),
              ),
              if (aiLoading)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: palette.textSecondary,
                    side: BorderSide(color: palette.borderSubtle),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: onCancelInsight,
                  child: const Text('Batal'),
                ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  foregroundColor: palette.textSecondary,
                  side: BorderSide(color: palette.borderSubtle),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  textStyle: const TextStyle(fontSize: 12.5),
                ),
                onPressed: onToggleCsvPreview,
                child: Text(
                  showCsvPreview
                      ? 'Tutup Pratinjau CSV'
                      : 'Pratinjau CSV Tersanitasi',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOutputCard(BuildContext context, CsvSanitizeReport csvReport) {
    final palette = KemanPalette.of(context);
    final hasOutput =
        showCsvPreview || aiStatusMessage != null || aiResult != null;

    if (!hasOutput) {
      return KemanSectionCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
          child: Column(
            children: <Widget>[
              Icon(Icons.auto_awesome_outlined, size: 32, color: palette.accent),
              const SizedBox(height: 10),
              Text(
                'Siap Menganalisis Sesi Tersanitasi',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Pilih rentang data di panel kiri, tinjau payload CSV tersanitasi, lalu tekan Analisis dengan AI.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showCsvPreview) ...<Widget>[
          KemanSectionCard(
            padding: 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: palette.elevated,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Payload CSV (sanitized_flag=true)',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textSecondary,
                        ),
                      ),
                      Text(
                        '${csvReport.redactedCount} pola disamarkan',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(14),
                  child: SelectableText(
                    csvReport.csv.isEmpty
                        ? '(Tidak ada data sesi pada filter aktif)'
                        : csvReport.csv,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: palette.codeText,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (aiStatusMessage != null || aiResult != null)
            const SizedBox(height: 14),
        ],
        if (aiStatusMessage != null) ...<Widget>[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: aiStatusIsError ? palette.dangerBg : palette.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: aiStatusIsError
                    ? palette.dangerBorder
                    : palette.borderAccent,
              ),
            ),
            child: Text(
              aiStatusMessage!,
              style: TextStyle(
                fontSize: 13,
                color: aiStatusIsError
                    ? palette.dangerText
                    : palette.accentTextLight,
                height: 1.45,
              ),
            ),
          ),
          if (aiResult != null) const SizedBox(height: 14),
        ],
        if (aiResult != null)
          KemanSectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 8,
                  runSpacing: 4,
                  children: <Widget>[
                    Text(
                      'Model: ${aiResult!.model ?? 'Gemini'}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: palette.textMuted,
                      ),
                    ),
                    Text(
                      'Sanitasi: ${aiResult!.redactedCount} pola · ${_formatBytes(aiResult!.payloadBytes)}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(),
                ),
                SelectableText(
                  aiResult!.insight.isEmpty
                      ? 'Tidak ada ringkasan yang dikembalikan.'
                      : aiResult!.insight,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.55,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
