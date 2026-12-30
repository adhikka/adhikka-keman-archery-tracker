import 'package:material_ui/material_ui.dart';

import '../../models/app_navigation.dart';
import '../../models/archery_session.dart';
import '../../theme/keman_theme.dart';
import '../../widgets/keman_common_widgets.dart';
import '../../widgets/score_trend_card.dart';

/// Tab Riwayat Latihan + Grafik Tren Latihan (vertikal di mobile, berdampingan di DeX).
class RiwayatTab extends StatelessWidget {
  const RiwayatTab({
    super.key,
    required this.isDexWide,
    required this.allEntries,
    required this.filteredEntries,
    required this.filterMode,
    required this.filterDateWib,
    required this.trendDateWib,
    required this.expandedArrowSessionIds,
    required this.onFilterModeChanged,
    required this.onPickFilterDate,
    required this.onPickTrendDate,
    required this.onLoadSampleCsv,
    required this.onToggleArrowsExpanded,
    required this.onDeleteEntry,
  });

  final bool isDexWide;
  final List<ArcherySession> allEntries;
  final List<ArcherySession> filteredEntries;
  final DateFilterMode filterMode;
  final String filterDateWib;
  final String trendDateWib;
  final Set<String> expandedArrowSessionIds;

  final ValueChanged<DateFilterMode> onFilterModeChanged;
  final VoidCallback onPickFilterDate;
  final VoidCallback onPickTrendDate;
  final VoidCallback onLoadSampleCsv;
  final ValueChanged<String> onToggleArrowsExpanded;
  final ValueChanged<String> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    final horizontalPad = isDexWide ? 24.0 : 16.0;
    final historyCard = _buildHistoryCard(context);
    final trendCard = ScoreTrendCard(
      entries: allEntries,
      selectedDateWib: trendDateWib,
      onPickDate: onPickTrendDate,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(horizontalPad, 14, horizontalPad, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SessionSummaryStrip(entries: filteredEntries, wide: isDexWide),
              const SizedBox(height: 16),
              if (isDexWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 6, child: historyCard),
                    const SizedBox(width: 16),
                    Expanded(flex: 5, child: trendCard),
                  ],
                )
              else ...<Widget>[
                historyCard,
                const SizedBox(height: 16),
                trendCard,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHistoryCard(BuildContext context) {
    final palette = KemanPalette.of(context);
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Riwayat Latihan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          DateFilterChipBar(
            keyPrefix: 'history_filter',
            mode: filterMode,
            specificDateWib: filterDateWib,
            onModeChanged: onFilterModeChanged,
            onPickSpecificDate: onPickFilterDate,
          ),
          const SizedBox(height: 14),
          if (filteredEntries.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
              decoration: BoxDecoration(
                color: palette.input,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: palette.borderStrong),
              ),
              child: Column(
                children: <Widget>[
                  Text(
                    'Belum ada catatan pada filter ini',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Simpan sesi dari tab Catat, impor CSV dari Pengaturan & Data, atau muat data contoh yang aman.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: palette.textSecondary),
                  ),
                  if (allEntries.isEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: onLoadSampleCsv,
                      icon: const Icon(Icons.dataset_outlined, size: 17),
                      label: const Text('Muat Contoh CSV'),
                    ),
                  ],
                ],
              ),
            )
          else
            Column(
              children: filteredEntries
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
}
