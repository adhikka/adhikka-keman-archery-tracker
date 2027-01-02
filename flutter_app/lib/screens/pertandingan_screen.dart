import 'package:material_ui/material_ui.dart';

import '../models/archer_profile.dart';
import '../models/competition.dart';
import '../services/competition_engine.dart';
import '../theme/keman_theme.dart';
import 'competition_detail_screen.dart';

/// Hub modul #3 Pertandingan (daftar filter status di mobile & master-detail 2 kolom di DeX).
class PertandinganScreen extends StatefulWidget {
  const PertandinganScreen({
    super.key,
    required this.isDexWide,
    required this.competitions,
    required this.availableArchers,
    required this.onAddArcherInline,
    required this.onCreateCompetition,
    required this.onOpenCompetitionMobile,
    required this.onUpdateCompetition,
    required this.onDeleteCompetition,
  });

  final bool isDexWide;
  final List<CompetitionEvent> competitions;
  final List<ArcherProfile> availableArchers;
  final Future<ArcherProfile?> Function() onAddArcherInline;
  final VoidCallback onCreateCompetition;
  final ValueChanged<CompetitionEvent> onOpenCompetitionMobile;
  final ValueChanged<CompetitionEvent> onUpdateCompetition;
  final ValueChanged<CompetitionEvent> onDeleteCompetition;

  @override
  State<PertandinganScreen> createState() => _PertandinganScreenState();
}

class _PertandinganScreenState extends State<PertandinganScreen> {
  CompetitionStatus? _statusFilter; // null = Semua
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId =
        widget.competitions.isNotEmpty ? widget.competitions.first.id : null;
  }

  @override
  void didUpdateWidget(covariant PertandinganScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final stillExists = widget.competitions.any((c) => c.id == _selectedId);
    if (!stillExists) {
      _selectedId =
          widget.competitions.isNotEmpty ? widget.competitions.first.id : null;
    }
  }

  List<CompetitionEvent> get _filtered {
    if (_statusFilter == null) {
      return widget.competitions;
    }
    return widget.competitions
        .where((c) => c.status == _statusFilter)
        .toList();
  }

  CompetitionEvent? get _selectedEvent {
    for (final c in widget.competitions) {
      if (c.id == _selectedId) {
        return c;
      }
    }
    return widget.competitions.isNotEmpty ? widget.competitions.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final filtered = _filtered;

    if (widget.isDexWide) {
      final selected = _selectedEvent;
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1320),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  flex: 36,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Pertandingan',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          FilledButton.icon(
                            key: const Key('dex_create_comp_btn'),
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.accent,
                              foregroundColor: palette.accentInk,
                            ),
                            onPressed: widget.onCreateCompetition,
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Buat'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _buildStatusFilters(palette),
                      const SizedBox(height: 12),
                      Expanded(
                        child: SingleChildScrollView(
                          child: filtered.isEmpty
                              ? _buildEmptyState(palette)
                              : Column(
                                  children: <Widget>[
                                    for (final ev in filtered) ...<Widget>[
                                      _CompetitionCard(
                                        event: ev,
                                        isSelected: selected?.id == ev.id,
                                        onTap: () => setState(
                                          () => _selectedId = ev.id,
                                        ),
                                        onDelete: () =>
                                            widget.onDeleteCompetition(ev),
                                      ),
                                      const SizedBox(height: 10),
                                    ],
                                  ],
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  flex: 64,
                  child: selected == null
                      ? _buildEmptyState(palette)
                      : CompetitionDetailView(
                          event: selected,
                          isDexWide: true,
                          availableArchers: widget.availableArchers,
                          onAddArcherInline: widget.onAddArcherInline,
                          onUpdateCompetition: widget.onUpdateCompetition,
                          onDeleteCompetition: () =>
                              widget.onDeleteCompetition(selected),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildStatusFilters(palette),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                _buildEmptyState(palette)
              else
                for (final ev in filtered) ...<Widget>[
                  _CompetitionCard(
                    event: ev,
                    isSelected: false,
                    onTap: () => widget.onOpenCompetitionMobile(ev),
                    onDelete: () => widget.onDeleteCompetition(ev),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusFilters(KemanPalette palette) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        ChoiceChip(
          key: const Key('comp_filter_all'),
          label: const Text('Semua'),
          selected: _statusFilter == null,
          onSelected: (_) => setState(() => _statusFilter = null),
        ),
        ChoiceChip(
          key: const Key('comp_filter_ongoing'),
          label: Text(CompetitionStatus.ongoing.label),
          selected: _statusFilter == CompetitionStatus.ongoing,
          onSelected: (_) =>
              setState(() => _statusFilter = CompetitionStatus.ongoing),
        ),
        ChoiceChip(
          key: const Key('comp_filter_upcoming'),
          label: Text(CompetitionStatus.upcoming.label),
          selected: _statusFilter == CompetitionStatus.upcoming,
          onSelected: (_) =>
              setState(() => _statusFilter = CompetitionStatus.upcoming),
        ),
        ChoiceChip(
          key: const Key('comp_filter_completed'),
          label: Text(CompetitionStatus.completed.label),
          selected: _statusFilter == CompetitionStatus.completed,
          onSelected: (_) =>
              setState(() => _statusFilter = CompetitionStatus.completed),
        ),
      ],
    );
  }

  Widget _buildEmptyState(KemanPalette palette) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: <Widget>[
          Icon(Icons.emoji_events_outlined, size: 36, color: palette.accent),
          const SizedBox(height: 10),
          Text(
            _statusFilter == null
                ? 'Belum ada acara pertandingan.'
                : 'Tidak ada acara berstatus "${_statusFilter!.label}".',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Buat pertandingan baru dengan memilih Info Acara, Format (Kumulatif / Bagan Gugur), lalu pilih pemanah peserta.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: palette.textSecondary,
              height: 1.4,
            ),
          ),
          if (_statusFilter == null) ...<Widget>[
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('empty_create_comp_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.accentInk,
              ),
              onPressed: widget.onCreateCompetition,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Buat Pertandingan'),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompetitionCard extends StatelessWidget {
  const _CompetitionCard({
    required this.event,
    required this.isSelected,
    required this.onTap,
    required this.onDelete,
  });

  final CompetitionEvent event;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final podium = computePodium(event);
    final (statusBg, statusBorder, statusFg) = switch (event.status) {
      CompetitionStatus.ongoing => (
          palette.successBg,
          palette.successBorder,
          palette.successText,
        ),
      CompetitionStatus.completed => (
          palette.elevated,
          palette.borderSubtle,
          palette.textSecondary,
        ),
      CompetitionStatus.upcoming => (
          palette.accentSoft,
          palette.borderAccent,
          palette.accentTextLight,
        ),
    };

    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isSelected ? palette.accent : palette.borderSubtle,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('comp_card_${event.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      event.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: statusBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: statusBorder),
                    ),
                    child: Text(
                      event.status.label,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: statusFg,
                      ),
                    ),
                  ),
                  IconButton(
                    key: Key('delete_comp_${event.id}'),
                    tooltip: 'Hapus Pertandingan',
                    visualDensity: VisualDensity.compact,
                    onPressed: onDelete,
                    icon: Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${event.dateWib} · ${event.location}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.borderAccent),
                    ),
                    child: Text(
                      event.format == CompetitionFormat.qualificationKnockout
                          ? 'Kualifikasi + Gugur (Top ${event.bracketSize})'
                          : event.format.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.accentTextLight,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.elevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: palette.borderSubtle),
                    ),
                    child: Text(
                      '${event.participants.length} Pemanah',
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (event.status == CompetitionStatus.completed &&
                  podium.first != null) ...<Widget>[
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1),
                ),
                Row(
                  children: <Widget>[
                    Icon(Icons.emoji_events, size: 16, color: palette.accent),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Juara 1: ${podium.first!.displayName}',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.accentTextLight,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
