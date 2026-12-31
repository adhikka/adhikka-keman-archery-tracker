import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/archery_session.dart';
import '../models/daily_history_group.dart';
import '../theme/keman_theme.dart';

/// Grup harian Option 3: garis timeline vertikal kiri + lingkaran tanggal + header ringkas yang dapat dilipat & disembunyikan.
class DailyTimelineGroupCard extends StatelessWidget {
  const DailyTimelineGroupCard({
    super.key,
    required this.group,
    required this.isExpanded,
    required this.isFirstGroup,
    required this.isLastGroup,
    required this.hideTimelineRail,
    required this.expandedArrowSessionIds,
    required this.onToggleExpanded,
    required this.onHideDate,
    required this.onToggleArrowsExpanded,
    required this.onDeleteEntry,
  });

  final DailyHistoryGroup group;
  final bool isExpanded;
  final bool isFirstGroup;
  final bool isLastGroup;
  final bool hideTimelineRail;
  final Set<String> expandedArrowSessionIds;
  final VoidCallback onToggleExpanded;
  final VoidCallback onHideDate;
  final ValueChanged<String> onToggleArrowsExpanded;
  final ValueChanged<String> onDeleteEntry;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final content = _buildGroupContent(context, palette);

    if (hideTimelineRail) {
      return Padding(
        padding: EdgeInsets.only(bottom: isLastGroup ? 0 : 12),
        child: content,
      );
    }

    return Stack(
      children: <Widget>[
        Positioned(
          left: 21.25,
          top: isFirstGroup ? 22 : 0,
          bottom: isLastGroup ? (isExpanded ? 12 : 22) : 0,
          width: 1.5,
          child: ColoredBox(color: palette.borderAccent),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: isLastGroup ? 0 : 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildRailNode(palette),
              const SizedBox(width: 10),
              Expanded(child: content),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRailNode(KemanPalette palette) {
    return Container(
      key: Key('timeline_rail_node_${group.dateWib}'),
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isExpanded ? palette.accent : palette.elevated,
        border: Border.all(
          color: isExpanded ? palette.accent : palette.borderStrong,
          width: isExpanded ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            group.railDay,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13.5,
              height: 1.0,
              fontWeight: FontWeight.w700,
              color: isExpanded ? palette.accentInk : palette.textPrimary,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          if (group.railMonth.isNotEmpty) ...<Widget>[
            const SizedBox(height: 1),
            Text(
              group.railMonth,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.0,
                fontWeight: FontWeight.w600,
                color: isExpanded ? palette.accentInk : palette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupContent(BuildContext context, KemanPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: palette.input,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isExpanded ? palette.borderAccent : palette.borderSubtle,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('timeline_group_${group.dateWib}'),
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 10, 8, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${group.formattedDate} · ${group.sessionCount} sesi',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      IconButton(
                        key: Key('hide_date_${group.dateWib}'),
                        tooltip: 'Sembunyikan tanggal ini',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          Icons.visibility_off_outlined,
                          size: 18,
                          color: palette.textMuted,
                        ),
                        onPressed: onHideDate,
                      ),
                      IconButton(
                        key: Key('toggle_date_${group.dateWib}'),
                        tooltip: isExpanded ? 'Lipat' : 'Buka',
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints(
                          minWidth: 34,
                          minHeight: 34,
                        ),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 21,
                          color: palette.textSecondary,
                        ),
                        onPressed: onToggleExpanded,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          group.bowSummary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.accentTextLight,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${group.drawLengthSummary} · ${group.techniqueSummary} · ${group.distanceSummary}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                            color: palette.textSecondary,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                        const SizedBox(height: 9),
                        if (isExpanded)
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.elevated,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: palette.borderSubtle,
                                    ),
                                  ),
                                  child: Text(
                                    'Total: ${formatNumberValue(group.totalScore)} pts',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.accent,
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.accentSoft,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: palette.borderAccent,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'Rata-rata: ${formatDecimalId(group.averagePerSession, decimals: 1)} / sesi',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.accentTextLight,
                                          fontFeatures: const <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${formatDecimalId(group.averagePerArrow)} / panah',
                                        style: TextStyle(
                                          fontFamily: 'monospace',
                                          fontSize: 10.5,
                                          color: palette.textSecondary,
                                          fontFeatures: const <FontFeature>[
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Text(
                            'Total: ${formatNumberValue(group.totalScore)} pts · Rata-rata: ${formatDecimalId(group.averagePerSession, decimals: 1)} / sesi (${formatDecimalId(group.averagePerArrow)} / panah)',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: palette.accent,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (isExpanded)
          Padding(
            padding: const EdgeInsets.only(top: 9, left: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (var i = 0; i < group.sessions.length; i += 1) ...<Widget>[
                  if (i > 0) const SizedBox(height: 9),
                  TimelineSessionDetailCard(
                    item: group.sessions[i],
                    isArrowsExpanded: expandedArrowSessionIds.contains(
                      group.sessions[i].session.id,
                    ),
                    onToggleArrowsExpanded: () =>
                        onToggleArrowsExpanded(group.sessions[i].session.id),
                    onDelete: () => onDeleteEntry(group.sessions[i].session.id),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Kartu detail per sesi di dalam grup tanggal, menonjolkan Total Skor & Rata-rata per panah.
class TimelineSessionDetailCard extends StatelessWidget {
  const TimelineSessionDetailCard({
    super.key,
    required this.item,
    required this.isArrowsExpanded,
    required this.onToggleArrowsExpanded,
    required this.onDelete,
  });

  final NumberedDailySession item;
  final bool isArrowsExpanded;
  final VoidCallback onToggleArrowsExpanded;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final entry = item.session;
    final clockPart = item.wibClock != null ? ' · ${item.wibClock}' : '';

    return Container(
      key: Key('session_detail_${entry.id}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LayoutBuilder(
            builder: (context, constraints) {
              final titleWidget = Text(
                'Sesi #${item.sequenceNumber}$clockPart · ${entry.arrowCount} panah',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              );

              final pillsWidget = item.overridePills.isNotEmpty
                  ? Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: item.overridePills
                          .map(
                            (pill) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.accentSoft,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: palette.borderAccent,
                                ),
                              ),
                              child: Text(
                                pill,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accentTextLight,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    )
                  : null;

              final scoreText = Text(
                '${formatNumberValue(entry.totalScore)} pts',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: palette.accent,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              );

              final avgText = Text(
                'Rata-rata: ${formatDecimalId(entry.averagePerArrow)} / panah',
                key: Key('session_avg_${entry.id}'),
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: palette.accentTextLight,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              );

              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    titleWidget,
                    if (pillsWidget != null) ...<Widget>[
                      const SizedBox(height: 5),
                      pillsWidget,
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        scoreText,
                        avgText,
                      ],
                    ),
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        titleWidget,
                        if (pillsWidget != null) ...<Widget>[
                          const SizedBox(height: 5),
                          pillsWidget,
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      scoreText,
                      avgText,
                    ],
                  ),
                ],
              );
            },
          ),
          if (entry.arrowScores.isNotEmpty) ...<Widget>[
            const SizedBox(height: 9),
            _buildArrowBadges(palette, entry),
          ],
          if (entry.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              entry.notes,
              style: TextStyle(
                fontSize: 12.5,
                color: palette.notesText,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Divider(height: 1, color: palette.borderSubtle),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  entry.id,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: palette.textMuted,
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 28),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  foregroundColor: palette.textMuted,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: onDelete,
                child: const Text('Hapus', style: TextStyle(fontSize: 12)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArrowBadges(KemanPalette palette, ArcherySession entry) {
    final scores = entry.arrowScores;
    final hasOverflow = scores.length > 12;
    final visibleCount = (!hasOverflow || isArrowsExpanded) ? scores.length : 12;

    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: <Widget>[
        for (var i = 0; i < visibleCount; i += 1)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: scores[i] >= 9 ? palette.accentSoft : palette.input,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: scores[i] >= 9
                    ? palette.borderAccent
                    : palette.borderSubtle,
              ),
            ),
            child: Text(
              'A${i + 1}:${scores[i]}',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10.5,
                color: scores[i] >= 9
                    ? palette.accentTextLight
                    : palette.textSecondary,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
        if (hasOverflow)
          InkWell(
            key: Key('toggle_arrows_${entry.id}'),
            borderRadius: BorderRadius.circular(5),
            onTap: onToggleArrowsExpanded,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: palette.borderStrong),
              ),
              child: Text(
                isArrowsExpanded ? 'Ringkas' : '+${scores.length - 12} lainnya',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Modal Bottom Sheet Material 3 untuk toggle kolom tanggal kiri & memulihkan tanggal tersembunyi.
class ManageHiddenDatesSheet extends StatelessWidget {
  const ManageHiddenDatesSheet({
    super.key,
    required this.entriesListenable,
    required this.hiddenDatesListenable,
    required this.hideTimelineRailListenable,
    required this.onUnhideDate,
    required this.onUnhideAll,
    required this.onHideTimelineRailChanged,
  });

  final ValueListenable<List<ArcherySession>> entriesListenable;
  final ValueListenable<Set<String>> hiddenDatesListenable;
  final ValueListenable<bool> hideTimelineRailListenable;
  final ValueChanged<String> onUnhideDate;
  final VoidCallback onUnhideAll;
  final ValueChanged<bool> onHideTimelineRailChanged;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: palette.borderStrong)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        child: ValueListenableBuilder<List<ArcherySession>>(
          valueListenable: entriesListenable,
          builder: (context, allEntries, _) {
            return ValueListenableBuilder<Set<String>>(
              valueListenable: hiddenDatesListenable,
              builder: (context, hiddenDates, _) {
                final hiddenGroups = groupSessionsByDay(allEntries)
                    .where((g) => hiddenDates.contains(g.dateWib))
                    .toList();

                return SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 38,
                          height: 4,
                          decoration: BoxDecoration(
                            color: palette.borderStrong,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Kelola Tampilan Tanggal',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ValueListenableBuilder<bool>(
                        valueListenable: hideTimelineRailListenable,
                        builder: (context, hideRail, _) {
                          return Material(
                            color: palette.elevated,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: palette.borderSubtle),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile(
                              key: const Key('toggle_timeline_rail_switch'),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 2,
                              ),
                              title: Text(
                                'Sembunyikan kolom tanggal di kiri',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                'Mode lebar tanpa lingkaran tanggal di sisi kiri',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.textSecondary,
                                ),
                              ),
                              value: hideRail,
                              onChanged: onHideTimelineRailChanged,
                            ),
                          );
                        },
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(),
                      ),
                      Text(
                        'TANGGAL DISEMBUNYIKAN (${hiddenGroups.length})',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                          color: palette.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (hiddenGroups.isEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 16,
                          ),
                          decoration: BoxDecoration(
                            color: palette.input,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: palette.borderSubtle),
                          ),
                          child: Text(
                            'Belum ada tanggal yang disembunyikan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.textSecondary,
                            ),
                          ),
                        )
                      else
                        Column(
                          children: hiddenGroups
                              .map(
                                (group) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.elevated,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: palette.borderSubtle,
                                      ),
                                    ),
                                    child: Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Text(
                                                group.formattedDate,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: palette.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${group.bowSummary} · ${group.sessionCount} sesi · ${formatNumberValue(group.totalScore)} pts',
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 11,
                                                  color: palette.textSecondary,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton.icon(
                                          key: Key('unhide_date_${group.dateWib}'),
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(0, 36),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                            ),
                                            foregroundColor:
                                                palette.accentTextLight,
                                            backgroundColor: palette.accentSoft,
                                            side: BorderSide(
                                              color: palette.borderAccent,
                                            ),
                                          ),
                                          onPressed: () =>
                                              onUnhideDate(group.dateWib),
                                          icon: const Icon(
                                            Icons.visibility_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Tampilkan'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: palette.bannerBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: palette.borderAccent),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.shield_outlined,
                              size: 17,
                              color: palette.accent,
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Menyembunyikan tanggal hanya menyaring tampilan Riwayat. Data tetap tersimpan aman dan tetap ikut Export CSV.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: palette.bannerText,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (hiddenGroups.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        OutlinedButton(
                          key: const Key('unhide_all_dates_btn'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            foregroundColor: palette.accentTextLight,
                            side: BorderSide(color: palette.borderAccent),
                          ),
                          onPressed: () {
                            onUnhideAll();
                            Navigator.of(context).pop();
                          },
                          child: const Text('Tampilkan Semua Tanggal'),
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
