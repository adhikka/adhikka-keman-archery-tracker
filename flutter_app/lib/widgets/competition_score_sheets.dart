import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/competition.dart';
import '../services/competition_engine.dart';
import '../theme/keman_theme.dart';

const int _maxInlineRoundChips = 12;
const int _autoSummaryArrowThreshold = 36;
const int _arrowsPerPage = 24;

/// Bottom sheet untuk mencatat skor 1 rambahan (Hit/Miss atau Poin Target 0–10),
/// mendukung hingga 500 rambahan & 500 anak panah per rambahan (Per-Panah berhalaman
/// atau Total Langsung yang ringkas).
Future<QualificationRoundScore?> showQualificationRoundSheet({
  required BuildContext context,
  required CompetitionEvent event,
  required CompetitionParticipant participant,
  required int initialRoundNumber,
}) {
  return showModalBottomSheet<QualificationRoundScore>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _QualificationRoundSheet(
      event: event,
      participant: participant,
      initialRoundNumber: initialRoundNumber,
    ),
  );
}

class _QualificationRoundSheet extends StatefulWidget {
  const _QualificationRoundSheet({
    required this.event,
    required this.participant,
    required this.initialRoundNumber,
  });

  final CompetitionEvent event;
  final CompetitionParticipant participant;
  final int initialRoundNumber;

  @override
  State<_QualificationRoundSheet> createState() =>
      _QualificationRoundSheetState();
}

class _QualificationRoundSheetState extends State<_QualificationRoundSheet> {
  final TextEditingController _roundJumpCtrl = TextEditingController();
  final TextEditingController _summaryPointsCtrl = TextEditingController();
  final TextEditingController _summaryHitsCtrl = TextEditingController();

  late int _roundNumber;
  late List<int> _values;
  int _activeArrowIndex = 0;
  int _arrowPage = 0;
  bool _useSummaryMode = false;
  bool _roundHasSavedScore = false;
  String? _summaryError;

  bool get _isHitMiss =>
      widget.event.scoringMode == CompetitionScoringMode.hitMiss;
  int get _arrowTarget => widget.event.arrowsPerRound;

  @override
  void initState() {
    super.initState();
    _roundNumber = widget.initialRoundNumber.clamp(1, widget.event.roundCount);
    _loadRound(_roundNumber);
  }

  @override
  void dispose() {
    _roundJumpCtrl.dispose();
    _summaryPointsCtrl.dispose();
    _summaryHitsCtrl.dispose();
    super.dispose();
  }

  void _loadRound(int roundNum) {
    final safeRound = roundNum.clamp(1, widget.event.roundCount);
    final rounds =
        widget.event.qualificationScores[widget.participant.archerId] ??
            const <QualificationRoundScore>[];
    QualificationRoundScore? existing;
    for (final r in rounds) {
      if (r.roundNumber == safeRound) {
        existing = r;
        break;
      }
    }
    _roundNumber = safeRound;
    _roundJumpCtrl.value = TextEditingValue(
      text: '$safeRound',
      selection: TextSelection.collapsed(offset: '$safeRound'.length),
    );
    _roundHasSavedScore = existing != null;

    if (existing != null && existing.isSummaryEntry) {
      _useSummaryMode = true;
      _values = List<int>.filled(_arrowTarget, 0);
      _summaryHitsCtrl.text = '${existing.hits}';
      _summaryPointsCtrl.text = '${existing.points}';
    } else if (existing != null && existing.values.length == _arrowTarget) {
      _useSummaryMode = false;
      _values = List<int>.from(existing.values);
      _summaryHitsCtrl.text = '${existing.hits}';
      _summaryPointsCtrl.text = '${existing.points}';
    } else {
      _useSummaryMode = _arrowTarget > _autoSummaryArrowThreshold;
      _values = List<int>.filled(_arrowTarget, 0);
      _summaryHitsCtrl.clear();
      _summaryPointsCtrl.clear();
    }
    _activeArrowIndex = 0;
    _arrowPage = 0;
    _summaryError = null;
  }

  int get _hits => _values.where((v) => v > 0).length;
  int get _points => _values.fold<int>(0, (s, v) => s + v);

  void _switchInputMode(bool useSummary) {
    if (_useSummaryMode == useSummary) {
      return;
    }
    setState(() {
      if (useSummary) {
        if (_points > 0 || _hits > 0) {
          _summaryHitsCtrl.text = '$_hits';
          _summaryPointsCtrl.text = '$_points';
        }
      } else {
        _arrowPage = 0;
      }
      _useSummaryMode = useSummary;
      _summaryError = null;
    });
  }

  void _handleSave() {
    if (!_useSummaryMode) {
      Navigator.of(context).pop(
        QualificationRoundScore(
          roundNumber: _roundNumber,
          values: List<int>.unmodifiable(_values),
        ),
      );
      return;
    }

    final n = _arrowTarget;
    if (_isHitMiss) {
      final rawHits = _summaryHitsCtrl.text.trim();
      final hits = int.tryParse(rawHits);
      if (hits == null || hits < 0 || hits > n) {
        setState(
          () => _summaryError = 'Masukkan jumlah kena antara 0–$n.',
        );
        return;
      }
      Navigator.of(context).pop(
        QualificationRoundScore(
          roundNumber: _roundNumber,
          values: const <int>[],
          summaryHits: hits,
          summaryPoints: hits,
          arrowCountOverride: n,
        ),
      );
      return;
    }

    final maxPoints = n * 10;
    final totalPoints = int.tryParse(_summaryPointsCtrl.text.trim());
    if (totalPoints == null || totalPoints < 0 || totalPoints > maxPoints) {
      setState(
        () => _summaryError = 'Masukkan total skor antara 0–$maxPoints.',
      );
      return;
    }

    final rawHits = _summaryHitsCtrl.text.trim();
    int hits;
    if (rawHits.isEmpty) {
      hits = totalPoints == 0 ? 0 : ((totalPoints + 9) ~/ 10).clamp(1, n);
    } else {
      final parsedHits = int.tryParse(rawHits);
      if (parsedHits == null || parsedHits < 0 || parsedHits > n) {
        setState(
          () => _summaryError = 'Jumlah kena harus di antara 0–$n.',
        );
        return;
      }
      if (parsedHits > totalPoints || totalPoints > parsedHits * 10) {
        setState(
          () => _summaryError =
              'Total skor ($totalPoints) tidak konsisten dengan $parsedHits panah kena (rentang $parsedHits–${parsedHits * 10}).',
        );
        return;
      }
      hits = parsedHits;
    }

    Navigator.of(context).pop(
      QualificationRoundScore(
        roundNumber: _roundNumber,
        values: const <int>[],
        summaryHits: hits,
        summaryPoints: totalPoints,
        arrowCountOverride: n,
      ),
    );
  }

  Widget _buildRoundSelector(KemanPalette palette) {
    if (widget.event.roundCount <= _maxInlineRoundChips) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          for (var r = 1; r <= widget.event.roundCount; r += 1)
            ChoiceChip(
              key: Key('round_pick_$r'),
              label: Text('R$r'),
              selected: _roundNumber == r,
              onSelected: (_) => setState(() => _loadRound(r)),
            ),
        ],
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.input,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                key: const Key('round_prev_btn'),
                tooltip: 'Rambahan Sebelumnya',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left),
                onPressed: _roundNumber > 1
                    ? () => setState(() => _loadRound(_roundNumber - 1))
                    : null,
              ),
              Text(
                'Rambahan',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 64,
                child: TextField(
                  key: const Key('round_jump_field'),
                  controller: _roundJumpCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 8,
                    ),
                  ),
                  onChanged: (raw) {
                    final parsed = int.tryParse(raw.trim());
                    if (parsed != null &&
                        parsed >= 1 &&
                        parsed <= widget.event.roundCount &&
                        parsed != _roundNumber) {
                      setState(() => _loadRound(parsed));
                    }
                  },
                  onSubmitted: (raw) {
                    final parsed = int.tryParse(raw.trim()) ?? _roundNumber;
                    setState(() => _loadRound(parsed));
                  },
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '/ ${widget.event.roundCount}',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12.5,
                  color: palette.textMuted,
                ),
              ),
              IconButton(
                key: const Key('round_next_btn'),
                tooltip: 'Rambahan Berikutnya',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right),
                onPressed: _roundNumber < widget.event.roundCount
                    ? () => setState(() => _loadRound(_roundNumber + 1))
                    : null,
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _roundHasSavedScore ? palette.successBg : palette.elevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _roundHasSavedScore
                    ? palette.successBorder
                    : palette.borderSubtle,
              ),
            ),
            child: Text(
              _roundHasSavedScore ? 'Tersimpan' : 'Belum diisi',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _roundHasSavedScore
                    ? palette.successText
                    : palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryEditor(KemanPalette palette) {
    final n = _arrowTarget;
    final maxPoints = n * 10;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          _isHitMiss
              ? 'Total Kena (Ringkas · $n panah)'
              : 'Total Skor Rambahan (Ringkas · maks $maxPoints)',
          style: TextStyle(
            fontFamily: 'monospace',
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: palette.accentTextLight,
          ),
        ),
        const SizedBox(height: 10),
        if (_isHitMiss) ...<Widget>[
          TextField(
            key: const Key('round_summary_hits_field'),
            controller: _summaryHitsCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            onChanged: (_) => setState(() => _summaryError = null),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Jumlah Kena (0–$n)',
              hintText: '0–$n',
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              ActionChip(
                label: const Text('0'),
                onPressed: () => setState(() {
                  _summaryHitsCtrl.text = '0';
                  _summaryError = null;
                }),
              ),
              ActionChip(
                label: Text('Semua ($n)'),
                onPressed: () => setState(() {
                  _summaryHitsCtrl.text = '$n';
                  _summaryError = null;
                }),
              ),
            ],
          ),
        ] else ...<Widget>[
          TextField(
            key: const Key('round_summary_points_field'),
            controller: _summaryPointsCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
            onChanged: (_) => setState(() => _summaryError = null),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Total Skor (0–$maxPoints)',
              hintText: '0–$maxPoints',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('round_summary_hits_field'),
            controller: _summaryHitsCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            onChanged: (_) => setState(() => _summaryError = null),
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 14,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Jumlah Kena (opsional, 0–$n)',
              helperText: 'Untuk tie-break; kosongkan untuk estimasi otomatis',
              helperMaxLines: 2,
            ),
          ),
        ],
        if (_summaryError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _summaryError!,
            style: TextStyle(fontSize: 12, color: palette.dangerText),
          ),
        ],
      ],
    );
  }

  Widget _buildPerArrowEditor(KemanPalette palette) {
    final totalArrows = _values.length;
    final usePagination = totalArrows > _arrowsPerPage;
    final totalPages =
        usePagination ? (totalArrows + _arrowsPerPage - 1) ~/ _arrowsPerPage : 1;
    final safePage = _arrowPage.clamp(0, totalPages - 1);
    final start = usePagination ? safePage * _arrowsPerPage : 0;
    final end = usePagination
        ? (start + _arrowsPerPage).clamp(0, totalArrows)
        : totalArrows;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            Text(
              _isHitMiss
                  ? 'Perkenaan: $_hits / $totalArrows'
                  : 'Skor: $_points pts ($_hits kena)',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: palette.accentTextLight,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (_isHitMiss)
                  TextButton(
                    onPressed: () => setState(() {
                      _values = List<int>.filled(totalArrows, 1);
                    }),
                    child: const Text('Semua Kena'),
                  ),
                TextButton(
                  onPressed: () => setState(() {
                    _values = List<int>.filled(totalArrows, 0);
                    _activeArrowIndex = 0;
                    _arrowPage = 0;
                  }),
                  child: const Text('Reset'),
                ),
              ],
            ),
          ],
        ),
        if (usePagination) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              IconButton(
                key: const Key('arrow_page_prev_btn'),
                tooltip: 'Halaman Panah Sebelumnya',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left),
                onPressed: safePage > 0
                    ? () => setState(() => _arrowPage = safePage - 1)
                    : null,
              ),
              Expanded(
                child: Text(
                  'Panah ${start + 1}–$end / $totalArrows (Hal ${safePage + 1}/$totalPages)',
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11.5,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              IconButton(
                key: const Key('arrow_page_next_btn'),
                tooltip: 'Halaman Panah Berikutnya',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right),
                onPressed: safePage < totalPages - 1
                    ? () => setState(() => _arrowPage = safePage + 1)
                    : null,
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        if (_isHitMiss)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (var i = start; i < end; i += 1)
                FilterChip(
                  key: Key('round_hit_toggle_$i'),
                  selected: _values[i] > 0,
                  showCheckmark: false,
                  backgroundColor: palette.elevated,
                  selectedColor: palette.successBg,
                  side: BorderSide(
                    color: _values[i] > 0
                        ? palette.successBorder
                        : palette.borderSubtle,
                  ),
                  label: Text(
                    _values[i] > 0 ? 'A${i + 1}: Kena' : 'A${i + 1}: Luput',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _values[i] > 0
                          ? palette.successText
                          : palette.textSecondary,
                    ),
                  ),
                  onSelected: (selected) {
                    setState(() {
                      _values[i] = selected ? 1 : 0;
                    });
                  },
                ),
            ],
          )
        else ...<Widget>[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (var i = start; i < end; i += 1)
                ChoiceChip(
                  selected: _activeArrowIndex == i,
                  showCheckmark: false,
                  selectedColor: palette.accentSoft,
                  side: BorderSide(
                    color: _activeArrowIndex == i
                        ? palette.accent
                        : palette.borderSubtle,
                  ),
                  label: Text(
                    'A${i + 1}:${_values[i]}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _activeArrowIndex == i
                          ? palette.accentTextLight
                          : palette.textPrimary,
                    ),
                  ),
                  onSelected: (_) => setState(() => _activeArrowIndex = i),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (var v = 10; v >= 0; v -= 1)
                ActionChip(
                  key: Key('round_point_btn_$v'),
                  backgroundColor: palette.elevated,
                  side: BorderSide(color: palette.borderSubtle),
                  label: Text(
                    '$v',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      _values[_activeArrowIndex] = v;
                      if (_activeArrowIndex < totalArrows - 1) {
                        _activeArrowIndex += 1;
                        if (usePagination) {
                          _arrowPage = _activeArrowIndex ~/ _arrowsPerPage;
                        }
                      }
                    });
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: palette.borderStrong)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + bottomInset),
          child: SingleChildScrollView(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.participant.displayName,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            '${widget.event.scoringMode.label} · $_arrowTarget panah/rambahan',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildRoundSelector(palette),
                const SizedBox(height: 10),
                SegmentedButton<bool>(
                  key: const Key('round_input_mode_segmented'),
                  showSelectedIcon: false,
                  segments: const <ButtonSegment<bool>>[
                    ButtonSegment<bool>(
                      value: false,
                      label: Text('Per-Panah'),
                    ),
                    ButtonSegment<bool>(
                      value: true,
                      label: Text('Total Langsung'),
                    ),
                  ],
                  selected: <bool>{_useSummaryMode},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) {
                      _switchInputMode(sel.first);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.input,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: _useSummaryMode
                      ? _buildSummaryEditor(palette)
                      : _buildPerArrowEditor(palette),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const Key('round_score_save_btn'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentInk,
                        ),
                        onPressed: _handleSave,
                        child: Text(
                          'Simpan Rambahan $_roundNumber',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet untuk mencatat skor laga gugur Head-to-Head (Sistem Set atau Total Kumulatif).
Future<KnockoutMatch?> showKnockoutMatchSheet({
  required BuildContext context,
  required CompetitionEvent event,
  required KnockoutMatch match,
}) {
  return showModalBottomSheet<KnockoutMatch>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _KnockoutMatchSheet(event: event, match: match),
  );
}

class _KnockoutMatchSheet extends StatefulWidget {
  const _KnockoutMatchSheet({required this.event, required this.match});

  final CompetitionEvent event;
  final KnockoutMatch match;

  @override
  State<_KnockoutMatchSheet> createState() => _KnockoutMatchSheetState();
}

class _KnockoutMatchSheetState extends State<_KnockoutMatchSheet> {
  final List<TextEditingController> _setACtrls = <TextEditingController>[];
  final List<TextEditingController> _setBCtrls = <TextEditingController>[];
  late final TextEditingController _cumACtrl;
  late final TextEditingController _cumBCtrl;

  String? _shootOffWinnerId;
  String? _errorText;

  bool get _isSetSystem =>
      widget.event.knockoutRule == KnockoutMatchRule.setSystem;

  @override
  void initState() {
    super.initState();
    _shootOffWinnerId = widget.match.shootOffWinnerId;
    _cumACtrl = TextEditingController(
      text: widget.match.cumulativeA?.toString() ?? '',
    );
    _cumBCtrl = TextEditingController(
      text: widget.match.cumulativeB?.toString() ?? '',
    );
    _cumACtrl.addListener(_onChanged);
    _cumBCtrl.addListener(_onChanged);

    if (widget.match.setScores.isNotEmpty) {
      for (final s in widget.match.setScores) {
        _addSetRow(initialA: '${s.scoreA}', initialB: '${s.scoreB}');
      }
    } else {
      for (var i = 0; i < 3; i += 1) {
        _addSetRow();
      }
    }
  }

  void _addSetRow({String initialA = '', String initialB = ''}) {
    if (_setACtrls.length >= 5) {
      return;
    }
    final cA = TextEditingController(text: initialA)..addListener(_onChanged);
    final cB = TextEditingController(text: initialB)..addListener(_onChanged);
    _setACtrls.add(cA);
    _setBCtrls.add(cB);
  }

  void _onChanged() {
    if (mounted) {
      setState(() => _errorText = null);
    }
  }

  @override
  void dispose() {
    for (final c in _setACtrls) {
      c.dispose();
    }
    for (final c in _setBCtrls) {
      c.dispose();
    }
    _cumACtrl.dispose();
    _cumBCtrl.dispose();
    super.dispose();
  }

  List<KnockoutSetScore> _collectSets() {
    final sets = <KnockoutSetScore>[];
    for (var i = 0; i < _setACtrls.length; i += 1) {
      final rawA = _setACtrls[i].text.trim();
      final rawB = _setBCtrls[i].text.trim();
      if (rawA.isEmpty && rawB.isEmpty) {
        continue;
      }
      final a = int.tryParse(rawA);
      final b = int.tryParse(rawB);
      if (a == null || b == null || a < 0 || b < 0) {
        continue;
      }
      sets.add(KnockoutSetScore(setNumber: sets.length + 1, scoreA: a, scoreB: b));
    }
    return sets;
  }

  void _handleSave() {
    final pA = widget.match.participantA;
    final pB = widget.match.participantB;
    if (pA == null || pB == null) {
      return;
    }

    if (_isSetSystem) {
      final sets = _collectSets();
      if (sets.isEmpty) {
        setState(() => _errorText = 'Isi minimal 1 set skor.');
        return;
      }
      final eval = evaluateSetSystemMatch(
        setScores: sets,
        archerAId: pA.archerId,
        archerBId: pB.archerId,
        shootOffWinnerId: _shootOffWinnerId,
      );
      if (eval.needsShootOff) {
        setState(
          () => _errorText =
              'Skor set imbang 5–5. Pilih pemenang Shoot-Off (1 anak panah).',
        );
        return;
      }
      if (eval.winnerId == null) {
        setState(
          () => _errorText =
              'Belum ada pemenang (target 6 poin set). Tambah set skor lagi.',
        );
        return;
      }
      final loserId =
          eval.winnerId == pA.archerId ? pB.archerId : pA.archerId;
      Navigator.of(context).pop(
        widget.match.copyWith(
          setScores: sets,
          setPointsA: eval.setPointsA,
          setPointsB: eval.setPointsB,
          shootOffWinnerId: eval.setPointsA == 6 && eval.setPointsB == 5 ||
                  eval.setPointsA == 5 && eval.setPointsB == 6
              ? _shootOffWinnerId
              : null,
          clearShootOffWinnerId:
              !(eval.setPointsA == 6 && eval.setPointsB == 5) &&
                  !(eval.setPointsA == 5 && eval.setPointsB == 6),
          winnerId: eval.winnerId,
          loserId: loserId,
        ),
      );
    } else {
      final cumA = int.tryParse(_cumACtrl.text.trim());
      final cumB = int.tryParse(_cumBCtrl.text.trim());
      if (cumA == null || cumB == null || cumA < 0 || cumB < 0) {
        setState(
          () => _errorText = 'Masukkan total angka yang valid untuk kedua pemanah.',
        );
        return;
      }
      final eval = evaluateSingleRoundMatch(
        cumulativeA: cumA,
        cumulativeB: cumB,
        archerAId: pA.archerId,
        archerBId: pB.archerId,
        shootOffWinnerId: _shootOffWinnerId,
      );
      if (eval.needsShootOff || eval.winnerId == null) {
        setState(
          () => _errorText =
              'Skor kumulatif seri. Pilih pemenang Shoot-Off (1 anak panah).',
        );
        return;
      }
      final loserId =
          eval.winnerId == pA.archerId ? pB.archerId : pA.archerId;
      Navigator.of(context).pop(
        widget.match.copyWith(
          cumulativeA: cumA,
          cumulativeB: cumB,
          shootOffWinnerId: cumA == cumB ? _shootOffWinnerId : null,
          clearShootOffWinnerId: cumA != cumB,
          winnerId: eval.winnerId,
          loserId: loserId,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final pA = widget.match.participantA!;
    final pB = widget.match.participantB!;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final setEval = _isSetSystem
        ? evaluateSetSystemMatch(
            setScores: _collectSets(),
            archerAId: pA.archerId,
            archerBId: pB.archerId,
            shootOffWinnerId: _shootOffWinnerId,
          )
        : null;

    final cumAVal = int.tryParse(_cumACtrl.text.trim());
    final cumBVal = int.tryParse(_cumBCtrl.text.trim());
    final cumTied = !_isSetSystem &&
        cumAVal != null &&
        cumBVal != null &&
        cumAVal == cumBVal;
    final showShootOff = _isSetSystem
        ? (setEval!.setPointsA == 5 && setEval.setPointsB == 5 ||
            setEval.setPointsA == 6 && setEval.setPointsB == 5 && _shootOffWinnerId != null ||
            setEval.setPointsA == 5 && setEval.setPointsB == 6 && _shootOffWinnerId != null)
        : cumTied;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(top: BorderSide(color: palette.borderStrong)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + bottomInset),
          child: SingleChildScrollView(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Input Skor Laga · ${widget.match.roundLabel}',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            widget.event.knockoutRule.label,
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Tutup',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.elevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.borderSubtle),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          pA.displayName,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.accentSoft,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: palette.borderAccent),
                        ),
                        child: Text(
                          _isSetSystem
                              ? '${setEval!.setPointsA} - ${setEval.setPointsB}'
                              : '${cumAVal ?? 0} - ${cumBVal ?? 0}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.accentTextLight,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          pB.displayName,
                          textAlign: TextAlign.end,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_isSetSystem) ...<Widget>[
                  for (var i = 0; i < _setACtrls.length; i += 1)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 48,
                            child: Text(
                              'Set ${i + 1}',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              key: Key('set_${i + 1}_a'),
                              controller: _setACtrls[i],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: pA.initials,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text(
                              'vs',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.textMuted,
                              ),
                            ),
                          ),
                          Expanded(
                            child: TextField(
                              key: Key('set_${i + 1}_b'),
                              controller: _setBCtrls[i],
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: pB.initials,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_setACtrls.length < 5)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const Key('add_set_row_btn'),
                        onPressed: () => setState(_addSetRow),
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Tambah Set'),
                      ),
                    ),
                ] else
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              pA.displayName,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            TextField(
                              key: const Key('cum_match_a'),
                              controller: _cumACtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: 'Total kena/poin',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              pB.displayName,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            TextField(
                              key: const Key('cum_match_b'),
                              controller: _cumBCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                isDense: true,
                                hintText: 'Total kena/poin',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                if (showShootOff) ...<Widget>[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.bannerBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: palette.borderAccent),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'Shoot-Off (1 Anak Panah) — Pilih Pemenang:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.bannerText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: <Widget>[
                            ChoiceChip(
                              key: const Key('shootoff_pick_a'),
                              label: Text(pA.displayName),
                              selected: _shootOffWinnerId == pA.archerId,
                              onSelected: (_) => setState(
                                () => _shootOffWinnerId = pA.archerId,
                              ),
                            ),
                            ChoiceChip(
                              key: const Key('shootoff_pick_b'),
                              label: Text(pB.displayName),
                              selected: _shootOffWinnerId == pB.archerId,
                              onSelected: (_) => setState(
                                () => _shootOffWinnerId = pB.archerId,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
                if (_errorText != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Text(
                    _errorText!,
                    style: TextStyle(fontSize: 12, color: palette.dangerText),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const Key('save_match_result_btn'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentInk,
                        ),
                        onPressed: _handleSave,
                        child: const Text(
                          'Simpan Hasil Laga',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
