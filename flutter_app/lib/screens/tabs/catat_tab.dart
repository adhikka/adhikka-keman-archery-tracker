import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/archer_profile.dart';
import '../../models/archery_session.dart';
import '../../services/csv_sanitizer.dart';
import '../../theme/keman_theme.dart';
import '../../widgets/arrow_scores_input.dart';
import '../../widgets/keman_common_widgets.dart';

/// Tab utama pencatatan sesi panahan cepat dengan input per anak panah A1..An.
class CatatTab extends StatelessWidget {
  const CatatTab({
    super.key,
    required this.isDexWide,
    required this.bowController,
    required this.drawLengthController,
    required this.distanceController,
    required this.arrowCountController,
    required this.notesController,
    required this.selectedTechnique,
    required this.formDateWib,
    required this.arrowScores,
    required this.activeArrowIndex,
    required this.computedTotalScore,
    required this.computedAveragePerArrow,
    required this.notesSanitizePreview,
    required this.todayEntries,
    required this.expandedArrowSessionIds,
    this.activeArcher,
    this.onSelectBowPreset,
    this.onOpenArchers,
    required this.onTechniqueChanged,
    required this.onPickFormDate,
    required this.onDrawLengthPreset,
    required this.onDistancePreset,
    required this.onArrowCountChanged,
    required this.onArrowScoreChanged,
    required this.onActiveArrowIndexChanged,
    required this.onClearArrowScores,
    required this.onSaveSession,
    required this.onResetForm,
    required this.onOpenRiwayat,
    required this.onToggleArrowsExpanded,
    required this.onDeleteEntry,
  });

  final bool isDexWide;
  final TextEditingController bowController;
  final TextEditingController drawLengthController;
  final TextEditingController distanceController;
  final TextEditingController arrowCountController;
  final TextEditingController notesController;
  final String selectedTechnique;
  final String formDateWib;
  final List<int?> arrowScores;
  final int activeArrowIndex;
  final int computedTotalScore;
  final double computedAveragePerArrow;
  final SanitizeResult notesSanitizePreview;
  final List<ArcherySession> todayEntries;
  final Set<String> expandedArrowSessionIds;
  final ArcherProfile? activeArcher;
  final ValueChanged<ArcherBow>? onSelectBowPreset;
  final VoidCallback? onOpenArchers;

  final ValueChanged<String> onTechniqueChanged;
  final VoidCallback onPickFormDate;
  final ValueChanged<String> onDrawLengthPreset;
  final ValueChanged<int> onDistancePreset;
  final ValueChanged<int> onArrowCountChanged;
  final void Function(int index, int? score) onArrowScoreChanged;
  final ValueChanged<int> onActiveArrowIndexChanged;
  final VoidCallback onClearArrowScores;
  final VoidCallback onSaveSession;
  final VoidCallback onResetForm;
  final VoidCallback onOpenRiwayat;
  final ValueChanged<String> onToggleArrowsExpanded;
  final ValueChanged<String> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    final horizontalPad = isDexWide ? 24.0 : 16.0;
    final bottomPad = isDexWide ? 28.0 : 88.0;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 14, horizontalPad, bottomPad),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: isDexWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 410,
                      child: _buildFormCard(context, showShortcutHint: true),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          SessionSummaryStrip(entries: todayEntries, wide: true),
                          const SizedBox(height: 16),
                          _buildRecentTodayCard(context),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _buildTodayMiniPill(context),
                    const SizedBox(height: 12),
                    _buildFormCard(context, showShortcutHint: false),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildTodayMiniPill(BuildContext context) {
    final palette = KemanPalette.of(context);
    final arrows = todayEntries.fold<int>(0, (sum, e) => sum + e.arrowCount);
    final score = todayEntries.fold<double>(0, (sum, e) => sum + e.totalScore);
    return InkWell(
      key: const Key('today_summary_pill'),
      borderRadius: BorderRadius.circular(12),
      onTap: onOpenRiwayat,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Row(
          children: <Widget>[
            Icon(Icons.today_outlined, size: 17, color: palette.accent),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                'Hari Ini: ${todayEntries.length} sesi · $arrows panah · ${formatNumberValue(score)} pts',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: palette.textPrimary,
                  fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                ),
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: palette.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildRecentTodayCard(BuildContext context) {
    final palette = KemanPalette.of(context);
    final preview = todayEntries.take(3).toList();
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Sesi Terbaru Hari Ini',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              TextButton(
                onPressed: onOpenRiwayat,
                child: const Text('Lihat Semua di Riwayat'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (preview.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
              decoration: BoxDecoration(
                color: palette.input,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.borderStrong),
              ),
              child: Text(
                'Belum ada sesi yang disimpan hari ini. Isi skor A1..An di panel kiri lalu tekan Simpan Sesi (Ctrl+Enter).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            )
          else
            Column(
              children: preview
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: SessionHistoryCard(
                        entry: entry,
                        isArrowsExpanded:
                            expandedArrowSessionIds.contains(entry.id),
                        onToggleArrowsExpanded: () =>
                            onToggleArrowsExpanded(entry.id),
                        onDelete: () => onDeleteEntry(entry.id),
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildFormCard(BuildContext context, {required bool showShortcutHint}) {
    final palette = KemanPalette.of(context);
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Input Sesi Cepat',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              if (showShortcutHint)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Text(
                    'Ctrl+Enter',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: palette.textMuted,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Busur'),
          TextField(
            controller: bowController,
            textInputAction: TextInputAction.next,
          ),
          if (activeArcher != null) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Icon(Icons.person_outline, size: 15, color: palette.accent),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Pemanah aktif: ${activeArcher!.name}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
                if (onOpenArchers != null) ...<Widget>[
                  const SizedBox(width: 6),
                  TextButton(
                    key: const Key('catat_change_archer_btn'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: palette.accentTextLight,
                    ),
                    onPressed: onOpenArchers,
                    child: const Text(
                      'Ganti',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ],
            ),
            if (activeArcher!.bows.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final bow in activeArcher!.bows)
                    ActionChip(
                      key: Key('catat_bow_preset_${bow.id}'),
                      backgroundColor: palette.elevated,
                      side: BorderSide(
                        color: bowController.text.trim() == bow.name
                            ? palette.accent
                            : palette.borderSubtle,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        color: bowController.text.trim() == bow.name
                            ? palette.accentTextLight
                            : palette.textPrimary,
                      ),
                      label: Text(
                        bow.specSummary.isNotEmpty
                            ? '${bow.name} · ${bow.specSummary}'
                            : bow.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onPressed: onSelectBowPreset != null
                          ? () => onSelectBowPreset!(bow)
                          : null,
                    ),
                ],
              ),
            ],
          ],
          const SizedBox(height: 14),
          const KemanFieldLabel('Draw Length'),
          TextField(
            controller: drawLengthController,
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
                    context,
                    preset,
                    () => onDrawLengthPreset(preset),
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
                    const KemanFieldLabel('Teknik'),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: selectedTechnique,
                      dropdownColor: palette.elevated,
                      decoration: const InputDecoration(
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 11, vertical: 12),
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
                          onTechniqueChanged(val);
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
                    const KemanFieldLabel('Tanggal (WIB)'),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: onPickFormDate,
                      child: InputDecorator(
                        decoration: InputDecoration(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 12,
                          ),
                          suffixIconConstraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          suffixIcon: Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                        ),
                        child: Text(
                          formDateWib,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            fontFeatures: <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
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
          const KemanFieldLabel('Jarak (m)'),
          TextField(
            controller: distanceController,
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
                    context,
                    '${d}m',
                    () => onDistancePreset(d),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Jumlah Anak Panah'),
          Row(
            children: <Widget>[
              _stepperButton(
                context,
                label: '−',
                onTap: () {
                  final cur = int.tryParse(arrowCountController.text.trim()) ?? 1;
                  final next = cur > 1 ? cur - 1 : 1;
                  onArrowCountChanged(next);
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  key: const Key('arrow_count_input'),
                  controller: arrowCountController,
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
                context,
                label: '+',
                onTap: () {
                  final cur = int.tryParse(arrowCountController.text.trim()) ?? 0;
                  final next = cur < maxArrowsPerSession
                      ? cur + 1
                      : maxArrowsPerSession;
                  onArrowCountChanged(next);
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
                    context,
                    '$c',
                    () => onArrowCountChanged(c),
                    key: Key('arrow_count_preset_$c'),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          ArrowScoresInput(
            scores: arrowScores,
            activeIndex: activeArrowIndex,
            onScoreChanged: onArrowScoreChanged,
            onActiveIndexChanged: onActiveArrowIndexChanged,
            onClearAll: onClearArrowScores,
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Total Skor'),
          Container(
            key: const Key('total_score_display'),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              color: palette.input,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.borderStrong),
            ),
            child: Row(
              children: <Widget>[
                Text(
                  '$computedTotalScore',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.accent,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'pts · otomatis (A1–A${arrowScores.length})',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: palette.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Rata-rata: ${formatDecimalId(computedAveragePerArrow)} poin / panah',
            key: const Key('average_score_display'),
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12,
              color: palette.textMuted,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Catatan Rilis'),
          TextField(
            key: const Key('notes_input'),
            controller: notesController,
            minLines: 3,
            maxLines: 5,
            maxLength: 1000,
            decoration: const InputDecoration(
              hintText:
                  'Contoh: thumb ring pas, khatra stabil, sedikit dorong bahu depan di akhir rilis.',
              counterText: '',
            ),
          ),
          if (notesSanitizePreview.redactedCount > 0) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Terdeteksi ${notesSanitizePreview.redactedCount} pola sensitif (${notesSanitizePreview.categories.join(', ')}) — akan disamarkan otomatis saat simpan/ekspor.',
              style: TextStyle(
                color: palette.warningText,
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
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentInk,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: onSaveSession,
                  child: const Text('Simpan Sesi'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  foregroundColor: palette.textSecondary,
                  side: BorderSide(color: palette.borderSubtle),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onResetForm,
                child: const Text('Reset Form'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPresetChip(
    BuildContext context,
    String label,
    VoidCallback onTap, {
    Key? key,
  }) {
    final palette = KemanPalette.of(context);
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
          color: palette.elevated,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: palette.borderSubtle),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 11.5,
            color: palette.textSecondary,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }

  Widget _stepperButton(
    BuildContext context, {
    required String label,
    required VoidCallback onTap,
  }) {
    final palette = KemanPalette.of(context);
    return SizedBox(
      width: 46,
      height: 46,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: palette.elevated,
          foregroundColor: palette.textPrimary,
          side: BorderSide(color: palette.borderStrong),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Text(
          label,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
