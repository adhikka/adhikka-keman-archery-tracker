import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/archer_profile.dart';
import '../models/competition.dart';
import '../services/competition_engine.dart';
import '../theme/keman_theme.dart';
import '../widgets/add_competition_participants_sheet.dart';
import '../widgets/competition_score_sheets.dart';
import '../widgets/keman_common_widgets.dart';

/// Halaman detail penuh Pertandingan untuk layar mobile (mendengarkan update live dari ValueNotifier).
class CompetitionDetailScreen extends StatelessWidget {
  const CompetitionDetailScreen({
    super.key,
    required this.competitionId,
    required this.competitionsListenable,
    required this.archersListenable,
    required this.onAddArcherInline,
    required this.onUpdateCompetition,
    required this.onDeleteCompetition,
  });

  final String competitionId;
  final ValueListenable<List<CompetitionEvent>> competitionsListenable;
  final ValueListenable<List<ArcherProfile>> archersListenable;
  final Future<ArcherProfile?> Function() onAddArcherInline;
  final ValueChanged<CompetitionEvent> onUpdateCompetition;
  final Future<bool> Function(CompetitionEvent) onDeleteCompetition;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<CompetitionEvent>>(
      valueListenable: competitionsListenable,
      builder: (context, items, _) {
        CompetitionEvent? event;
        for (final item in items) {
          if (item.id == competitionId) {
            event = item;
            break;
          }
        }
        if (event == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Pertandingan')),
            body: const Center(child: Text('Acara pertandingan tidak ditemukan.')),
          );
        }
        final activeEvent = event;
        Future<void> handleDelete() async {
          final deleted = await onDeleteCompetition(activeEvent);
          if (deleted && context.mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(activeEvent.name, overflow: TextOverflow.ellipsis),
            actions: <Widget>[
              IconButton(
                tooltip: 'Hapus Pertandingan',
                icon: const Icon(Icons.delete_outline),
                onPressed: handleDelete,
              ),
            ],
          ),
          body: SafeArea(
            child: ValueListenableBuilder<List<ArcherProfile>>(
              valueListenable: archersListenable,
              builder: (context, archers, _) => CompetitionDetailView(
                event: activeEvent,
                isDexWide: false,
                availableArchers: archers,
                onAddArcherInline: onAddArcherInline,
                onUpdateCompetition: onUpdateCompetition,
                onDeleteCompetition: handleDelete,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Konten detail interaktif Pertandingan (dipakai ulang di halaman mobile & panel kanan Samsung DeX).
class CompetitionDetailView extends StatefulWidget {
  const CompetitionDetailView({
    super.key,
    required this.event,
    required this.isDexWide,
    required this.availableArchers,
    required this.onAddArcherInline,
    required this.onUpdateCompetition,
    required this.onDeleteCompetition,
  });

  final CompetitionEvent event;
  final bool isDexWide;
  final List<ArcherProfile> availableArchers;
  final Future<ArcherProfile?> Function() onAddArcherInline;
  final ValueChanged<CompetitionEvent> onUpdateCompetition;
  final VoidCallback onDeleteCompetition;

  @override
  State<CompetitionDetailView> createState() => _CompetitionDetailViewState();
}

class _CompetitionDetailViewState extends State<CompetitionDetailView> {
  int _mobileTab = 0; // 0: Klasemen/Kualifikasi, 1: Bagan Gugur (knockout), last: Peserta
  int _selectedBracketRound = 0;

  bool get _isKnockout =>
      widget.event.format == CompetitionFormat.qualificationKnockout;

  Future<void> _openRoundScoreSheet(CompetitionParticipant participant) async {
    final existingRounds =
        widget.event.qualificationScores[participant.archerId] ??
            const <QualificationRoundScore>[];
    final nextRound = existingRounds.length < widget.event.roundCount
        ? existingRounds.length + 1
        : widget.event.roundCount;

    final result = await showQualificationRoundSheet(
      context: context,
      event: widget.event,
      participant: participant,
      initialRoundNumber: nextRound,
    );
    if (result == null || !mounted) {
      return;
    }
    final updated = saveQualificationRound(
      widget.event,
      participant.archerId,
      result,
    );
    widget.onUpdateCompetition(updated);
  }

  Future<void> _generateBracket() async {
    final hasPlayedMatches = widget.event.bracketMatches.any(
      (m) => !m.isBye && m.isCompleted,
    );
    if (hasPlayedMatches) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Buat Ulang Bagan?'),
          content: const Text(
            'Sudah ada skor laga yang tercatat. Membuat ulang bagan akan mengganti bagan saat ini berdasarkan peringkat kualifikasi terbaru.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Buat Ulang'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) {
        return;
      }
    }

    final standings = computeStandings(widget.event);
    final matches = generateKnockoutBracket(widget.event, standings);
    final updated = widget.event.copyWith(
      bracketMatches: matches,
      status: CompetitionStatus.ongoing,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    widget.onUpdateCompetition(updated);
    setState(() {
      _selectedBracketRound = 0;
      if (!widget.isDexWide && _isKnockout) {
        _mobileTab = 1;
      }
    });
  }

  Future<void> _openMatchSheet(KnockoutMatch match) async {
    final result = await showKnockoutMatchSheet(
      context: context,
      event: widget.event,
      match: match,
    );
    if (result == null || !mounted) {
      return;
    }
    final updated = applyMatchResult(widget.event, result);
    widget.onUpdateCompetition(updated);
  }

  Future<void> _openAddParticipantsSheet() async {
    if (widget.event.status == CompetitionStatus.completed) {
      return;
    }
    final existingIds = widget.event.participants
        .map((p) => p.archerId)
        .toSet();
    final added = await showAddCompetitionParticipantsSheet(
      context: context,
      availableArchers: widget.availableArchers,
      existingParticipantIds: existingIds,
      onAddArcherInline: widget.onAddArcherInline,
    );
    if (added == null || added.isEmpty || !mounted) {
      return;
    }
    final updated = addCompetitionParticipants(widget.event, added);
    widget.onUpdateCompetition(updated);
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final event = widget.event;
    final standings = computeStandings(event);
    final podium = computePodium(event);

    if (widget.isDexWide) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _buildHeaderCard(palette, event),
            if (podium.hasWinner &&
                event.status == CompetitionStatus.completed) ...<Widget>[
              const SizedBox(height: 12),
              _buildPodiumCard(palette, podium),
            ],
            const SizedBox(height: 12),
            if (_isKnockout) ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    flex: 42,
                    child: _buildStandingsSection(palette, event, standings),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 58,
                    child: _buildBracketSection(palette, event, isWide: true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildParticipantsSection(palette, event),
            ] else ...<Widget>[
              _buildStandingsSection(palette, event, standings),
              const SizedBox(height: 12),
              _buildParticipantsSection(palette, event),
            ],
          ],
        ),
      );
    }

    final maxTab = _isKnockout ? 2 : 1;
    final tabIdx = _mobileTab.clamp(0, maxTab);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildHeaderCard(palette, event),
          if (podium.hasWinner &&
              event.status == CompetitionStatus.completed) ...<Widget>[
            const SizedBox(height: 12),
            _buildPodiumCard(palette, podium),
          ],
          const SizedBox(height: 12),
          SegmentedButton<int>(
            showSelectedIcon: false,
            segments: <ButtonSegment<int>>[
              ButtonSegment<int>(
                value: 0,
                label: Text(_isKnockout ? 'Kualifikasi' : 'Klasemen'),
              ),
              if (_isKnockout)
                const ButtonSegment<int>(
                  value: 1,
                  label: Text('Bagan Gugur'),
                ),
              ButtonSegment<int>(
                value: _isKnockout ? 2 : 1,
                label: const Text('Peserta'),
              ),
            ],
            selected: <int>{tabIdx},
            onSelectionChanged: (sel) {
              if (sel.isNotEmpty) {
                setState(() => _mobileTab = sel.first);
              }
            },
          ),
          const SizedBox(height: 12),
          if (tabIdx == 0)
            _buildStandingsSection(palette, event, standings)
          else if (_isKnockout && tabIdx == 1)
            _buildBracketSection(palette, event, isWide: false)
          else
            _buildParticipantsSection(palette, event),
        ],
      ),
    );
  }

  Widget _buildHeaderCard(KemanPalette palette, CompetitionEvent event) {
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

    return KemanSectionCard(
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
                      event.name,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${event.dateWib} · ${event.location}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusBorder),
                ),
                child: Text(
                  event.status.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              _InfoPill(text: event.format.label, accent: true),
              _InfoPill(text: event.scoringMode.label),
              _InfoPill(
                text: '${event.roundCount} rambahan × ${event.arrowsPerRound} panah',
              ),
              if (_isKnockout) _InfoPill(text: event.knockoutRule.label),
              _InfoPill(text: '${event.participants.length} Pemanah'),
            ],
          ),
          if (event.format == CompetitionFormat.cumulativeHitCount) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                if (event.status != CompetitionStatus.completed)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      foregroundColor: palette.successText,
                      side: BorderSide(color: palette.successBorder),
                    ),
                    onPressed: () => widget.onUpdateCompetition(
                      event.copyWith(
                        status: CompetitionStatus.completed,
                        updatedAt: DateTime.now().toUtc().toIso8601String(),
                      ),
                    ),
                    icon: const Icon(Icons.flag_outlined, size: 16),
                    label: const Text('Selesaikan'),
                  )
                else
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                    ),
                    onPressed: () => widget.onUpdateCompetition(
                      event.copyWith(
                        status: CompetitionStatus.ongoing,
                        updatedAt: DateTime.now().toUtc().toIso8601String(),
                      ),
                    ),
                    icon: const Icon(Icons.replay, size: 16),
                    label: const Text('Buka Kembali'),
                  ),
                if (widget.isDexWide)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: palette.dangerText,
                    ),
                    onPressed: widget.onDeleteCompetition,
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Hapus'),
                  ),
              ],
            ),
          ] else if (widget.isDexWide) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: palette.dangerText,
                ),
                onPressed: widget.onDeleteCompetition,
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Hapus Acara'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPodiumCard(KemanPalette palette, CompetitionPodium podium) {
    return Container(
      key: const Key('competition_podium_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.emoji_events, size: 20, color: palette.accent),
              const SizedBox(width: 8),
              Text(
                'Podium Juara',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: palette.accentTextLight,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: <Widget>[
              if (podium.first != null)
                _PodiumRow(place: 'Juara 1', name: podium.first!.displayName),
              if (podium.second != null)
                _PodiumRow(place: 'Juara 2', name: podium.second!.displayName),
              if (podium.third != null)
                _PodiumRow(place: 'Juara 3', name: podium.third!.displayName),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStandingsSection(
    KemanPalette palette,
    CompetitionEvent event,
    List<QualificationStanding> standings,
  ) {
    final isHitMiss = event.scoringMode == CompetitionScoringMode.hitMiss;
    final maxPossible = isHitMiss
        ? event.roundCount * event.arrowsPerRound
        : event.roundCount * event.arrowsPerRound * 10;

    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            _isKnockout ? 'Peringkat Kualifikasi' : 'Klasemen Kumulatif',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          for (final st in standings) ...<Widget>[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: st.seed <= 4 && _isKnockout && st.completedRounds > 0
                    ? palette.accentSoft
                    : palette.elevated,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: st.seed == 1 && st.completedRounds > 0
                      ? palette.borderAccent
                      : palette.borderSubtle,
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scoreLabel = isHitMiss
                      ? '${st.totalHits}/$maxPossible kena'
                      : '${st.totalPoints} pts (${st.totalHits} kena)';
                  final leftInfo = Row(
                    children: <Widget>[
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(color: palette.borderSubtle),
                        ),
                        child: Text(
                          '${st.seed}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: st.seed <= 3
                                ? palette.accentTextLight
                                : palette.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              st.participant.displayName,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                            Text(
                              '${st.completedRounds}/${event.roundCount} rambahan · $scoreLabel',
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
                    ],
                  );
                  final inputBtn = OutlinedButton(
                    key: Key('input_qual_score_${st.participant.archerId}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      foregroundColor: palette.accentTextLight,
                      side: BorderSide(color: palette.borderAccent),
                    ),
                    onPressed: () => _openRoundScoreSheet(st.participant),
                    child: const Text(
                      'Input Skor',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  );

                  if (constraints.maxWidth < 310) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        leftInfo,
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: inputBtn,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(child: leftInfo),
                      const SizedBox(width: 8),
                      inputBtn,
                    ],
                  );
                },
              ),
            ),
          ],
          if (_isKnockout) ...<Widget>[
            const SizedBox(height: 6),
            FilledButton.icon(
              key: const Key('generate_bracket_btn'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(42),
                backgroundColor: palette.accent,
                foregroundColor: palette.accentInk,
              ),
              onPressed: _generateBracket,
              icon: const Icon(Icons.account_tree_outlined, size: 18),
              label: Text(
                event.bracketMatches.isEmpty
                    ? 'Buat Bagan Gugur dari Kualifikasi'
                    : 'Perbarui Bagan Gugur dari Kualifikasi',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBracketSection(
    KemanPalette palette,
    CompetitionEvent event, {
    required bool isWide,
  }) {
    if (event.bracketMatches.isEmpty) {
      return KemanSectionCard(
        child: Column(
          children: <Widget>[
            Icon(Icons.account_tree_outlined, size: 34, color: palette.accent),
            const SizedBox(height: 8),
            Text(
              'Bagan Gugur Belum Dibuat',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Masukkan skor kualifikasi terlebih dahulu lalu tekan tombol di bawah untuk membuat bagan Head-to-Head otomatis (termasuk BYE bila perlu).',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: palette.textSecondary),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('generate_bracket_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.accentInk,
              ),
              onPressed: _generateBracket,
              icon: const Icon(Icons.auto_fix_high, size: 17),
              label: const Text('Buat Bagan Gugur'),
            ),
          ],
        ),
      );
    }

    final rounds = <int, List<KnockoutMatch>>{};
    for (final m in event.bracketMatches) {
      rounds.putIfAbsent(m.roundIndex, () => <KnockoutMatch>[]).add(m);
    }
    final roundKeys = rounds.keys.toList()..sort();

    if (isWide) {
      return KemanSectionCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Bagan Gugur Head-to-Head (${event.knockoutRule.label})',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final rIdx in roundKeys) ...<Widget>[
                    SizedBox(
                      width: 248,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              rounds[rIdx]!
                                  .firstWhere((m) => !m.isBronzeMatch,
                                      orElse: () => rounds[rIdx]!.first)
                                  .roundLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: palette.accentTextLight,
                              ),
                            ),
                          ),
                          for (final match in rounds[rIdx]!) ...<Widget>[
                            _buildMatchCard(palette, event, match),
                            const SizedBox(height: 10),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    final safeRoundIdx = _selectedBracketRound.clamp(0, roundKeys.length - 1);
    final activeRoundKey = roundKeys[safeRoundIdx];

    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Bagan Gugur Head-to-Head',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            event.knockoutRule.label,
            style: TextStyle(fontSize: 12, color: palette.textSecondary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (var i = 0; i < roundKeys.length; i += 1)
                ChoiceChip(
                  key: Key('bracket_round_tab_$i'),
                  label: Text(
                    rounds[roundKeys[i]]!
                        .firstWhere((m) => !m.isBronzeMatch,
                            orElse: () => rounds[roundKeys[i]]!.first)
                        .roundLabel,
                  ),
                  selected: safeRoundIdx == i,
                  onSelected: (_) =>
                      setState(() => _selectedBracketRound = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          for (final match in rounds[activeRoundKey]!) ...<Widget>[
            _buildMatchCard(palette, event, match),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  Widget _buildMatchCard(
    KemanPalette palette,
    CompetitionEvent event,
    KnockoutMatch match,
  ) {
    final isSet = event.knockoutRule == KnockoutMatchRule.setSystem;
    final nameA = match.participantA?.displayName ?? 'Menunggu...';
    final nameB = match.isBye
        ? 'BYE'
        : (match.participantB?.displayName ?? 'Menunggu...');
    final scoreA = isSet
        ? '${match.setPointsA}'
        : (match.cumulativeA?.toString() ?? '–');
    final scoreB = isSet
        ? '${match.setPointsB}'
        : (match.cumulativeB?.toString() ?? '–');
    final wonA = match.winnerId != null &&
        match.winnerId == match.participantA?.archerId;
    final wonB = match.winnerId != null &&
        match.winnerId == match.participantB?.archerId;

    return Container(
      key: Key('match_card_${match.id}'),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: palette.elevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: match.isPlayable && !match.isCompleted
              ? palette.accent
              : palette.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  match.isBronzeMatch
                      ? 'Perebutan Juara 3'
                      : match.roundLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                    color: palette.textMuted,
                  ),
                ),
              ),
              if (match.isBye)
                const _InfoPill(text: 'BYE')
              else if (match.isCompleted)
                const _InfoPill(text: 'Selesai', success: true)
              else if (match.isPlayable)
                const _InfoPill(text: 'Siap', accent: true),
            ],
          ),
          const SizedBox(height: 8),
          _MatchParticipantLine(
            seed: match.seedA,
            name: nameA,
            score: match.isCompleted || match.setScores.isNotEmpty || match.cumulativeA != null
                ? scoreA
                : '–',
            isWinner: wonA,
          ),
          const SizedBox(height: 5),
          _MatchParticipantLine(
            seed: match.seedB,
            name: nameB,
            score: match.isBye
                ? '–'
                : (match.isCompleted || match.setScores.isNotEmpty || match.cumulativeB != null
                    ? scoreB
                    : '–'),
            isWinner: wonB,
          ),
          if (match.shootOffWinnerId != null) ...<Widget>[
            const SizedBox(height: 5),
            Text(
              'Diputuskan via Shoot-Off',
              style: TextStyle(
                fontSize: 10.5,
                color: palette.accentTextLight,
              ),
            ),
          ],
          if (match.isPlayable) ...<Widget>[
            const SizedBox(height: 8),
            FilledButton.tonal(
              key: Key('score_match_${match.id}'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(36),
                backgroundColor: match.isCompleted
                    ? palette.surface
                    : palette.accentSoft,
                foregroundColor: match.isCompleted
                    ? palette.textSecondary
                    : palette.accentTextLight,
              ),
              onPressed: () => _openMatchSheet(match),
              child: Text(
                match.isCompleted ? 'Edit Skor' : 'Input Skor Laga',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildParticipantsSection(KemanPalette palette, CompetitionEvent event) {
    final canAddParticipants = event.status != CompetitionStatus.completed;
    final showBracketNotice =
        _isKnockout && canAddParticipants && event.bracketMatches.isNotEmpty;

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
              Text(
                'Daftar Peserta (${event.participants.length})',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              if (canAddParticipants)
                FilledButton.icon(
                  key: const Key('detail_add_participants_btn'),
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentInk,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: _openAddParticipantsSheet,
                  icon: const Icon(Icons.person_add_alt_1, size: 17),
                  label: const Text(
                    'Tambah Peserta',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          if (showBracketNotice) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const Key('bracket_outdated_notice'),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: palette.bannerBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderAccent),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: palette.bannerText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bagan gugur sudah berjalan. Peserta yang ditambahkan masuk ke Kualifikasi tanpa menghapus bagan — ketuk "Perbarui Bagan Gugur dari Kualifikasi" bila ingin menyusun ulang bagan.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: palette.bannerText,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (final p in event.participants) ...<Widget>[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: palette.elevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.accentSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: palette.borderAccent),
                    ),
                    child: Text(
                      p.initials,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: palette.accentTextLight,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          p.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        Text(
                          p.bowLabel,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ],
                    ),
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

class _MatchParticipantLine extends StatelessWidget {
  const _MatchParticipantLine({
    this.seed,
    required this.name,
    required this.score,
    required this.isWinner,
  });

  final int? seed;
  final String name;
  final String score;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: isWinner ? palette.accentSoft : palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isWinner ? palette.borderAccent : palette.borderSubtle,
        ),
      ),
      child: Row(
        children: <Widget>[
          if (seed != null) ...<Widget>[
            Text(
              '#$seed',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: palette.textMuted,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isWinner ? FontWeight.w700 : FontWeight.w500,
                color: isWinner ? palette.accentTextLight : palette.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            score,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: isWinner ? palette.accent : palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PodiumRow extends StatelessWidget {
  const _PodiumRow({required this.place, required this.name});

  final String place;
  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.borderAccent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            place,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: palette.textMuted,
            ),
          ),
          Text(
            name,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: palette.accentTextLight,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.text,
    this.accent = false,
    this.success = false,
  });

  final String text;
  final bool accent;
  final bool success;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final bg = success
        ? palette.successBg
        : accent
            ? palette.accentSoft
            : palette.elevated;
    final border = success
        ? palette.successBorder
        : accent
            ? palette.borderAccent
            : palette.borderSubtle;
    final fg = success
        ? palette.successText
        : accent
            ? palette.accentTextLight
            : palette.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
