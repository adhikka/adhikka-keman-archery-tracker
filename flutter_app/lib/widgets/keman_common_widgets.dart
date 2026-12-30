import 'package:material_ui/material_ui.dart';

import '../models/app_navigation.dart';
import '../models/archery_session.dart';
import '../theme/keman_theme.dart';

/// Banner pengingat sanitasi wajib sesuai kontrak AGENTS.md.
class SanitizationBanner extends StatelessWidget {
  const SanitizationBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: palette.bannerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderAccent),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.shield_outlined, size: 19, color: palette.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pastikan catatan log sudah disanitasi sebelum diekspor.',
              style: TextStyle(
                color: palette.bannerText,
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
}

/// Wrapper M3 Card dengan padding seragam 16px.
class KemanSectionCard extends StatelessWidget {
  const KemanSectionCard({super.key, required this.child, this.padding = 16});

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: child,
      ),
    );
  }
}

/// Label field konsisten di seluruh form dan pengaturan.
class KemanFieldLabel extends StatelessWidget {
  const KemanFieldLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}

/// Bar filter tanggal berbasis Material 3 FilterChip yang dapat digunakan independen.
class DateFilterChipBar extends StatelessWidget {
  const DateFilterChipBar({
    super.key,
    required this.mode,
    required this.specificDateWib,
    required this.onModeChanged,
    required this.onPickSpecificDate,
    this.keyPrefix = 'filter',
  });

  final DateFilterMode mode;
  final String specificDateWib;
  final ValueChanged<DateFilterMode> onModeChanged;
  final VoidCallback onPickSpecificDate;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        FilterChip(
          key: Key('${keyPrefix}_today'),
          label: const Text('Hari Ini'),
          selected: mode == DateFilterMode.today,
          showCheckmark: false,
          onSelected: (_) => onModeChanged(DateFilterMode.today),
        ),
        FilterChip(
          key: Key('${keyPrefix}_7days'),
          label: const Text('7 Hari'),
          selected: mode == DateFilterMode.sevenDays,
          showCheckmark: false,
          onSelected: (_) => onModeChanged(DateFilterMode.sevenDays),
        ),
        FilterChip(
          key: Key('${keyPrefix}_all'),
          label: const Text('Semua'),
          selected: mode == DateFilterMode.all,
          showCheckmark: false,
          onSelected: (_) => onModeChanged(DateFilterMode.all),
        ),
        FilterChip(
          key: Key('${keyPrefix}_date'),
          avatar: const Icon(Icons.calendar_today_outlined, size: 15),
          label: Text(
            mode == DateFilterMode.specificDate && specificDateWib.isNotEmpty
                ? specificDateWib
                : 'Pilih Tanggal',
          ),
          selected: mode == DateFilterMode.specificDate,
          showCheckmark: false,
          onSelected: (_) => onPickSpecificDate(),
        ),
      ],
    );
  }
}

/// Strip ringkasan KPI (2×2 di mobile, 4 kolom di Samsung DeX).
class SessionSummaryStrip extends StatelessWidget {
  const SessionSummaryStrip({
    super.key,
    required this.entries,
    required this.wide,
  });

  final List<ArcherySession> entries;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final sessions = entries.length;
    final arrows = entries.fold<int>(0, (sum, e) => sum + e.arrowCount);
    final score = entries.fold<double>(0, (sum, e) => sum + e.totalScore);
    final avg = arrows > 0 ? score / arrows : 0.0;

    final cells = <Widget>[
      _metricTile(palette, 'SESI', '$sessions'),
      _metricTile(palette, 'TOTAL PANAH', '$arrows'),
      _metricTile(palette, 'TOTAL SKOR', formatNumberValue(score)),
      _metricTile(palette, 'RATA-RATA / PANAH', formatDecimalId(avg), accent: true),
    ];

    return Card(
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
                              : Border(
                                  left: BorderSide(color: palette.borderSubtle),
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
                    Container(width: 1, height: 64, color: palette.borderSubtle),
                    Expanded(child: cells[1]),
                  ],
                ),
                Divider(height: 1, color: palette.borderSubtle),
                Row(
                  children: <Widget>[
                    Expanded(child: cells[2]),
                    Container(width: 1, height: 64, color: palette.borderSubtle),
                    Expanded(child: cells[3]),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _metricTile(
    KemanPalette palette,
    String label,
    String value, {
    bool accent = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 0.7,
              color: palette.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 21,
              fontWeight: FontWeight.w600,
              color: accent ? palette.accent : palette.textPrimary,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu sesi latihan lengkap dengan badge A1..An yang dapat dilipat bila > 12 panah.
class SessionHistoryCard extends StatelessWidget {
  const SessionHistoryCard({
    super.key,
    required this.entry,
    required this.isArrowsExpanded,
    required this.onToggleArrowsExpanded,
    this.onDelete,
  });

  final ArcherySession entry;
  final bool isArrowsExpanded;
  final VoidCallback onToggleArrowsExpanded;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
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
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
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
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 11.5,
                                color: palette.textSecondary,
                                fontFeatures: const <FontFeature>[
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
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: palette.accent,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    '${formatDecimalId(entry.averagePerArrow)} / panah',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: palette.textMuted,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (entry.arrowScores.isNotEmpty) ...<Widget>[
            const SizedBox(height: 9),
            _buildArrowScoreBadges(palette),
          ],
          if (entry.notes.isNotEmpty) ...<Widget>[
            const SizedBox(height: 9),
            Text(
              entry.notes,
              style: TextStyle(
                fontSize: 13,
                color: palette.notesText,
                height: 1.45,
              ),
            ),
          ],
          const SizedBox(height: 9),
          Divider(height: 1, color: palette.borderSubtle),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  entry.id,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    color: palette.textMuted,
                  ),
                ),
              ),
              if (onDelete != null)
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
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

  Widget _buildArrowScoreBadges(KemanPalette palette) {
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
