import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/app_navigation.dart';
import '../../models/archery_session.dart';
import '../../models/daily_history_group.dart';
import '../../theme/keman_theme.dart';
import '../../widgets/daily_history_timeline.dart';
import '../../widgets/keman_common_widgets.dart';
import '../../widgets/score_trend_card.dart';

/// Tab Riwayat Latihan (Option 3: Vertical Date Timeline + Collapse/Hide) & Grafik Tren Latihan.
class RiwayatTab extends StatefulWidget {
  const RiwayatTab({
    super.key,
    required this.isDexWide,
    required this.allEntries,
    required this.filteredEntries,
    required this.entriesListenable,
    required this.hiddenDatesListenable,
    required this.hideTimelineRailListenable,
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
    required this.onHideDate,
    required this.onUnhideDate,
    required this.onUnhideAllDates,
    required this.onHideTimelineRailChanged,
  });

  final bool isDexWide;
  final List<ArcherySession> allEntries;
  final List<ArcherySession> filteredEntries;
  final ValueListenable<List<ArcherySession>> entriesListenable;
  final ValueListenable<Set<String>> hiddenDatesListenable;
  final ValueListenable<bool> hideTimelineRailListenable;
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
  final ValueChanged<String> onHideDate;
  final ValueChanged<String> onUnhideDate;
  final VoidCallback onUnhideAllDates;
  final ValueChanged<bool> onHideTimelineRailChanged;

  @override
  State<RiwayatTab> createState() => _RiwayatTabState();
}

class _RiwayatTabState extends State<RiwayatTab> {
  final Set<String> _expandedDates = <String>{};
  final Set<String> _knownVisibleDates = <String>{};
  bool _initializedExpansion = false;

  void _syncExpansionState(List<DailyHistoryGroup> visibleGroups) {
    final currentDates = visibleGroups.map((g) => g.dateWib).toSet();
    _expandedDates.removeWhere((d) => !currentDates.contains(d));

    if (visibleGroups.isEmpty) {
      _knownVisibleDates.clear();
      return;
    }

    final newestDate = visibleGroups.first.dateWib;
    if (!_initializedExpansion) {
      _expandedDates
        ..clear()
        ..add(newestDate);
      _initializedExpansion = true;
    } else {
      final newlyVisible = currentDates.difference(_knownVisibleDates);
      if (newlyVisible.contains(newestDate) ||
          (_knownVisibleDates.isEmpty && newlyVisible.isNotEmpty)) {
        _expandedDates.add(newestDate);
      }
    }

    _knownVisibleDates
      ..clear()
      ..addAll(currentDates);
  }

  void _openManageDatesSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => ManageHiddenDatesSheet(
        entriesListenable: widget.entriesListenable,
        hiddenDatesListenable: widget.hiddenDatesListenable,
        hideTimelineRailListenable: widget.hideTimelineRailListenable,
        onUnhideDate: widget.onUnhideDate,
        onUnhideAll: widget.onUnhideAllDates,
        onHideTimelineRailChanged: widget.onHideTimelineRailChanged,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final horizontalPad = widget.isDexWide ? 24.0 : 16.0;
    final trendCard = ScoreTrendCard(
      entries: widget.allEntries,
      selectedDateWib: widget.trendDateWib,
      onPickDate: widget.onPickTrendDate,
    );

    return ValueListenableBuilder<Set<String>>(
      valueListenable: widget.hiddenDatesListenable,
      builder: (context, hiddenDates, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: widget.hideTimelineRailListenable,
          builder: (context, hideRail, _) {
            final historyCard = _buildHistoryCard(
              context,
              hiddenDates: hiddenDates,
              hideTimelineRail: hideRail,
            );

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(horizontalPad, 14, horizontalPad, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1200),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      SessionSummaryStrip(
                        entries: widget.filteredEntries,
                        wide: widget.isDexWide,
                      ),
                      const SizedBox(height: 16),
                      if (widget.isDexWide)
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
          },
        );
      },
    );
  }

  Widget _buildHistoryCard(
    BuildContext context, {
    required Set<String> hiddenDates,
    required bool hideTimelineRail,
  }) {
    final palette = KemanPalette.of(context);
    final allFilteredGroups = groupSessionsByDay(widget.filteredEntries);
    final visibleGroups = allFilteredGroups
        .where((group) => !hiddenDates.contains(group.dateWib))
        .toList();
    final hiddenGroupsCount = groupSessionsByDay(widget.allEntries)
        .where((group) => hiddenDates.contains(group.dateWib))
        .length;

    _syncExpansionState(visibleGroups);

    final anyExpanded =
        visibleGroups.any((group) => _expandedDates.contains(group.dateWib));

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
            mode: widget.filterMode,
            specificDateWib: widget.filterDateWib,
            onModeChanged: widget.onFilterModeChanged,
            onPickSpecificDate: widget.onPickFilterDate,
          ),
          const SizedBox(height: 10),
          _buildUtilityBar(
            palette,
            hiddenGroupsCount: hiddenGroupsCount,
            hasVisibleGroups: visibleGroups.isNotEmpty,
            anyExpanded: anyExpanded,
            onToggleCollapseAll: () {
              setState(() {
                if (anyExpanded) {
                  _expandedDates.clear();
                } else {
                  _expandedDates
                    ..clear()
                    ..addAll(visibleGroups.map((g) => g.dateWib));
                }
              });
            },
          ),
          const SizedBox(height: 12),
          if (widget.filteredEntries.isEmpty)
            _buildNoDataState(palette)
          else if (visibleGroups.isEmpty)
            _buildAllHiddenState(palette)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < visibleGroups.length; i += 1)
                  DailyTimelineGroupCard(
                    group: visibleGroups[i],
                    isExpanded:
                        _expandedDates.contains(visibleGroups[i].dateWib),
                    isFirstGroup: i == 0,
                    isLastGroup: i == visibleGroups.length - 1,
                    hideTimelineRail: hideTimelineRail,
                    expandedArrowSessionIds: widget.expandedArrowSessionIds,
                    onToggleExpanded: () {
                      final dateKey = visibleGroups[i].dateWib;
                      setState(() {
                        if (_expandedDates.contains(dateKey)) {
                          _expandedDates.remove(dateKey);
                        } else {
                          _expandedDates.add(dateKey);
                        }
                      });
                    },
                    onHideDate: () => widget.onHideDate(visibleGroups[i].dateWib),
                    onToggleArrowsExpanded: widget.onToggleArrowsExpanded,
                    onDeleteEntry: widget.onDeleteEntry,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildUtilityBar(
    KemanPalette palette, {
    required int hiddenGroupsCount,
    required bool hasVisibleGroups,
    required bool anyExpanded,
    required VoidCallback onToggleCollapseAll,
  }) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        if (hiddenGroupsCount > 0)
          InkWell(
            key: const Key('hidden_dates_chip'),
            borderRadius: BorderRadius.circular(20),
            onTap: _openManageDatesSheet,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: palette.bannerBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: palette.borderAccent),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.visibility_off_outlined,
                    size: 15,
                    color: palette.accent,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '$hiddenGroupsCount tanggal disembunyikan · Kelola',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.bannerText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          OutlinedButton.icon(
            key: const Key('manage_timeline_display_btn'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: palette.textSecondary,
              side: BorderSide(color: palette.borderSubtle),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            onPressed: _openManageDatesSheet,
            icon: const Icon(Icons.tune, size: 15),
            label: const Text('Tampilan'),
          ),
        if (hasVisibleGroups)
          TextButton.icon(
            key: const Key('toggle_collapse_all_btn'),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              foregroundColor: palette.textSecondary,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: onToggleCollapseAll,
            icon: Icon(
              anyExpanded ? Icons.unfold_less : Icons.unfold_more,
              size: 16,
            ),
            label: Text(anyExpanded ? 'Lipat Semua' : 'Buka Semua'),
          ),
      ],
    );
  }

  Widget _buildNoDataState(KemanPalette palette) {
    return Container(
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
          if (widget.allEntries.isEmpty) ...<Widget>[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: widget.onLoadSampleCsv,
              icon: const Icon(Icons.dataset_outlined, size: 17),
              label: const Text('Muat Contoh CSV'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAllHiddenState(KemanPalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 26),
      decoration: BoxDecoration(
        color: palette.input,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderAccent),
      ),
      child: Column(
        children: <Widget>[
          Icon(
            Icons.visibility_off_outlined,
            size: 26,
            color: palette.accent,
          ),
          const SizedBox(height: 8),
          Text(
            'Semua tanggal pada filter ini disembunyikan',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Ringkasan KPI, Grafik Tren Latihan, dan Export CSV tetap menghitung seluruh data yang tersimpan.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            key: const Key('empty_unhide_all_btn'),
            onPressed: widget.onUnhideAllDates,
            icon: const Icon(Icons.visibility_outlined, size: 17),
            label: const Text('Tampilkan Semua Tanggal'),
          ),
        ],
      ),
    );
  }
}
