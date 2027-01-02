import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/archer_profile.dart';
import '../models/archery_session.dart';
import '../models/competition.dart';
import '../theme/keman_theme.dart';
import '../widgets/keman_common_widgets.dart';

/// Wizard layar penuh 3 langkah untuk membuat acara Pertandingan baru:
/// 1. Info Acara (Nama, Tanggal WIB, Lokasi)
/// 2. Format (Hitungan Perkenaan Kumulatif vs Kualifikasi + Gugur Head-to-Head)
/// 3. Pilih Peserta dari modul Pemanah (tanpa menampilkan Gmail).
class CompetitionCreateWizard extends StatefulWidget {
  const CompetitionCreateWizard({
    super.key,
    required this.initialArchers,
    required this.onAddArcherInline,
  });

  final List<ArcherProfile> initialArchers;
  final Future<ArcherProfile?> Function() onAddArcherInline;

  @override
  State<CompetitionCreateWizard> createState() =>
      _CompetitionCreateWizardState();
}

class _CompetitionCreateWizardState extends State<CompetitionCreateWizard> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _locationCtrl = TextEditingController();
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _roundCountCtrl = TextEditingController(text: '6');
  final TextEditingController _arrowsPerRoundCtrl =
      TextEditingController(text: '6');

  int _step = 0;
  String _dateWib = getTodayWib();
  CompetitionFormat _format = CompetitionFormat.qualificationKnockout;
  CompetitionScoringMode _scoringMode = CompetitionScoringMode.hitMiss;
  KnockoutMatchRule _knockoutRule = KnockoutMatchRule.setSystem;
  int _roundCount = 6;
  int _arrowsPerRound = 6;
  int _bracketSize = 8;

  late List<ArcherProfile> _archers;
  final Set<String> _selectedArcherIds = <String>{};
  final Map<String, String> _selectedBowIdByArcher = <String, String>{};

  String _searchQuery = '';
  String? _stepError;
  String? _roundCountError;
  String? _arrowsPerRoundError;

  @override
  void initState() {
    super.initState();
    _archers = List<ArcherProfile>.from(widget.initialArchers);
    for (final a in _archers) {
      if (a.bows.isNotEmpty) {
        _selectedBowIdByArcher[a.id] = a.bows.first.id;
      }
    }
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _locationCtrl.dispose();
    _searchCtrl.dispose();
    _roundCountCtrl.dispose();
    _arrowsPerRoundCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickEventDate() async {
    final parts = _dateWib.split('-');
    final initial = parts.length == 3
        ? DateTime(
            int.tryParse(parts[0]) ?? 2027,
            int.tryParse(parts[1]) ?? 1,
            int.tryParse(parts[2]) ?? 1,
          )
        : DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _dateWib =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _handleAddArcherInline() async {
    final created = await widget.onAddArcherInline();
    if (created == null || !mounted) {
      return;
    }
    setState(() {
      final idx = _archers.indexWhere((a) => a.id == created.id);
      if (idx >= 0) {
        _archers[idx] = created;
      } else {
        _archers.add(created);
      }
      _selectedArcherIds.add(created.id);
      if (created.bows.isNotEmpty) {
        _selectedBowIdByArcher[created.id] = created.bows.first.id;
      }
      _stepError = null;
    });
  }

  int? _parseRange(String raw, int min, int max) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return null;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < min || parsed > max) {
      return null;
    }
    return parsed;
  }

  bool _validateStep2() {
    final rounds = _parseRange(
      _roundCountCtrl.text,
      minCompetitionRounds,
      maxCompetitionRounds,
    );
    final arrows = _parseRange(
      _arrowsPerRoundCtrl.text,
      minCompetitionArrowsPerRound,
      maxCompetitionArrowsPerRound,
    );
    setState(() {
      _roundCountError = rounds == null
          ? 'Masukkan angka $minCompetitionRounds–$maxCompetitionRounds.'
          : null;
      _arrowsPerRoundError = arrows == null
          ? 'Masukkan angka $minCompetitionArrowsPerRound–$maxCompetitionArrowsPerRound.'
          : null;
      if (rounds != null && arrows != null) {
        _roundCount = rounds;
        _arrowsPerRound = arrows;
        _stepError = null;
      } else {
        _stepError =
            'Pastikan jumlah rambahan dan anak panah per rambahan bernilai 1–500.';
      }
    });
    return rounds != null && arrows != null;
  }

  void _applyRoundCount(int value) {
    final clamped = value.clamp(minCompetitionRounds, maxCompetitionRounds);
    setState(() {
      _roundCount = clamped;
      _roundCountCtrl.value = TextEditingValue(
        text: '$clamped',
        selection: TextSelection.collapsed(offset: '$clamped'.length),
      );
      _roundCountError = null;
      if (_arrowsPerRoundError == null) {
        _stepError = null;
      }
    });
  }

  void _applyArrowsPerRound(int value) {
    final clamped = value.clamp(
      minCompetitionArrowsPerRound,
      maxCompetitionArrowsPerRound,
    );
    setState(() {
      _arrowsPerRound = clamped;
      _arrowsPerRoundCtrl.value = TextEditingValue(
        text: '$clamped',
        selection: TextSelection.collapsed(offset: '$clamped'.length),
      );
      _arrowsPerRoundError = null;
      if (_roundCountError == null) {
        _stepError = null;
      }
    });
  }

  void _handleNext() {
    if (_step == 0) {
      if (_nameCtrl.text.trim().isEmpty) {
        setState(() => _stepError = 'Nama pertandingan wajib diisi.');
        return;
      }
      if (_locationCtrl.text.trim().isEmpty) {
        setState(() => _stepError = 'Lokasi acara wajib diisi.');
        return;
      }
      setState(() {
        _stepError = null;
        _step = 1;
      });
      return;
    }
    if (_step == 1) {
      if (!_validateStep2()) {
        return;
      }
      setState(() {
        _stepError = null;
        _step = 2;
      });
      return;
    }
    _handleSubmit();
  }

  void _handleSubmit() {
    if (_selectedArcherIds.length < 2) {
      setState(
        () => _stepError = 'Pilih minimal 2 peserta untuk membuat pertandingan.',
      );
      return;
    }
    final participants = <CompetitionParticipant>[];
    for (final archer in _archers) {
      if (!_selectedArcherIds.contains(archer.id)) {
        continue;
      }
      ArcherBow? chosenBow;
      final bowId = _selectedBowIdByArcher[archer.id];
      if (bowId != null) {
        for (final b in archer.bows) {
          if (b.id == bowId) {
            chosenBow = b;
            break;
          }
        }
      }
      chosenBow ??= archer.bows.isNotEmpty ? archer.bows.first : null;
      participants.add(
        CompetitionParticipant(
          archerId: archer.id,
          displayName: archer.name,
          bowName: chosenBow?.name ?? '',
          bowSpec: chosenBow?.specSummary ?? '',
        ),
      );
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final event = CompetitionEvent(
      id: generateCompetitionId(_dateWib),
      name: _nameCtrl.text.trim(),
      dateWib: _dateWib,
      location: _locationCtrl.text.trim(),
      format: _format,
      scoringMode: _scoringMode,
      knockoutRule: _knockoutRule,
      status: CompetitionStatus.upcoming,
      roundCount: _roundCount,
      arrowsPerRound: _arrowsPerRound,
      bracketSize: _bracketSize,
      participants: participants,
      createdAt: nowIso,
      updatedAt: nowIso,
    );
    Navigator.of(context).pop(event);
  }

  List<ArcherProfile> get _filteredArchers {
    if (_searchQuery.isEmpty) {
      return _archers;
    }
    return _archers.where((a) {
      final matchesName = a.name.toLowerCase().contains(_searchQuery);
      final matchesBow = a.bows.any(
        (b) =>
            b.name.toLowerCase().contains(_searchQuery) ||
            b.specSummary.toLowerCase().contains(_searchQuery),
      );
      return matchesName || matchesBow;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buat Pertandingan'),
        leading: IconButton(
          tooltip: 'Tutup',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildStepHeader(palette),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (_step == 0) _buildInfoStep(palette),
                        if (_step == 1) _buildFormatStep(palette),
                        if (_step == 2) _buildParticipantsStep(palette),
                        if (_stepError != null) ...<Widget>[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: palette.dangerBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: palette.dangerBorder),
                            ),
                            child: Text(
                              _stepError!,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.dangerText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _buildBottomBar(palette),
          ],
        ),
      ),
    );
  }

  Widget _buildStepHeader(KemanPalette palette) {
    const labels = <String>['Info', 'Format', 'Peserta'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(bottom: BorderSide(color: palette.borderSubtle)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Row(
            children: <Widget>[
              for (var i = 0; i < labels.length; i += 1) ...<Widget>[
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 1.5,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      color: i <= _step ? palette.accent : palette.borderSubtle,
                    ),
                  ),
                _StepPill(
                  index: i + 1,
                  label: labels[i],
                  isDone: i < _step,
                  isActive: i == _step,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoStep(KemanPalette palette) {
    return KemanSectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Info Acara',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Nama Pertandingan *'),
          TextField(
            key: const Key('comp_name_field'),
            controller: _nameCtrl,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              hintText: 'Contoh: Keman Cup — Latber Tradisional',
            ),
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Tanggal Acara (WIB) *'),
          OutlinedButton.icon(
            key: const Key('comp_date_btn'),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              minimumSize: const Size.fromHeight(48),
              backgroundColor: palette.input,
              side: BorderSide(color: palette.borderStrong),
              foregroundColor: palette.textPrimary,
            ),
            onPressed: _pickEventDate,
            icon: Icon(Icons.calendar_today_outlined, size: 18, color: palette.accent),
            label: Text(
              _dateWib,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const KemanFieldLabel('Lokasi Acara *'),
          TextField(
            key: const Key('comp_location_field'),
            controller: _locationCtrl,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.location_on_outlined, size: 19),
              hintText: 'Contoh: Lapangan Senayan, Jakarta',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormatStep(KemanPalette palette) {
    final isKnockout = _format == CompetitionFormat.qualificationKnockout;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        KemanSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Format Pertandingan',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              _FormatRadioCard(
                key: const Key('format_cumulative_card'),
                icon: Icons.track_changes,
                title: CompetitionFormat.cumulativeHitCount.label,
                description:
                    'Peringkat langsung dari total anak panah kena / skor di seluruh rambahan.',
                selected: _format == CompetitionFormat.cumulativeHitCount,
                onTap: () => setState(
                  () => _format = CompetitionFormat.cumulativeHitCount,
                ),
              ),
              const SizedBox(height: 10),
              _FormatRadioCard(
                key: const Key('format_knockout_card'),
                icon: Icons.emoji_events_outlined,
                title: CompetitionFormat.qualificationKnockout.label,
                description:
                    'Babak kualifikasi menentukan unggulan, dilanjutkan bagan gugur 1 vs 1.',
                selected: isKnockout,
                onTap: () => setState(
                  () => _format = CompetitionFormat.qualificationKnockout,
                ),
              ),
              if (isKnockout) ...<Widget>[
                const SizedBox(height: 14),
                Text(
                  'Ukuran Bagan Gugur',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final size in const <int>[4, 8, 16])
                      ChoiceChip(
                        key: Key('bracket_size_$size'),
                        label: Text('Top $size'),
                        selected: _bracketSize == size,
                        onSelected: (_) => setState(() => _bracketSize = size),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Aturan Pemenang Laga Gugur',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    ChoiceChip(
                      key: const Key('knockout_rule_set'),
                      label: Text(KnockoutMatchRule.setSystem.label),
                      selected: _knockoutRule == KnockoutMatchRule.setSystem,
                      onSelected: (_) => setState(
                        () => _knockoutRule = KnockoutMatchRule.setSystem,
                      ),
                    ),
                    ChoiceChip(
                      key: const Key('knockout_rule_cumulative'),
                      label: Text(
                        KnockoutMatchRule.singleRoundCumulative.label,
                      ),
                      selected: _knockoutRule ==
                          KnockoutMatchRule.singleRoundCumulative,
                      onSelected: (_) => setState(
                        () => _knockoutRule =
                            KnockoutMatchRule.singleRoundCumulative,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        KemanSectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Mode Skor & Rambahan',
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  ChoiceChip(
                    key: const Key('scoring_hit_miss_chip'),
                    label: Text(CompetitionScoringMode.hitMiss.label),
                    selected: _scoringMode == CompetitionScoringMode.hitMiss,
                    onSelected: (_) => setState(
                      () => _scoringMode = CompetitionScoringMode.hitMiss,
                    ),
                  ),
                  ChoiceChip(
                    key: const Key('scoring_target_points_chip'),
                    label: Text(CompetitionScoringMode.targetPoints.label),
                    selected:
                        _scoringMode == CompetitionScoringMode.targetPoints,
                    onSelected: (_) => setState(
                      () => _scoringMode = CompetitionScoringMode.targetPoints,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _NumericRangeField(
                label:
                    'Jumlah Rambahan (${isKnockout ? 'Kualifikasi' : 'Kumulatif'})',
                controller: _roundCountCtrl,
                fieldKey: const Key('comp_round_count_field'),
                decButtonKey: const Key('comp_round_dec_btn'),
                incButtonKey: const Key('comp_round_inc_btn'),
                presetKeyPrefix: 'comp_round_preset_',
                presets: const <int>[3, 5, 6, 7, 10],
                min: minCompetitionRounds,
                max: maxCompetitionRounds,
                selectedValue: _parseRange(
                  _roundCountCtrl.text,
                  minCompetitionRounds,
                  maxCompetitionRounds,
                ),
                errorText: _roundCountError,
                onChanged: (raw) {
                  final parsed = _parseRange(
                    raw,
                    minCompetitionRounds,
                    maxCompetitionRounds,
                  );
                  setState(() {
                    if (raw.trim().isEmpty) {
                      _roundCountError = null;
                    } else if (parsed == null) {
                      _roundCountError =
                          'Masukkan angka $minCompetitionRounds–$maxCompetitionRounds.';
                    } else {
                      _roundCount = parsed;
                      _roundCountError = null;
                      if (_arrowsPerRoundError == null) {
                        _stepError = null;
                      }
                    }
                  });
                },
                onStep: (delta) {
                  final current = int.tryParse(_roundCountCtrl.text.trim()) ??
                      _roundCount;
                  _applyRoundCount(current + delta);
                },
                onPresetSelected: _applyRoundCount,
              ),
              const SizedBox(height: 14),
              _NumericRangeField(
                label: 'Anak Panah per Rambahan',
                controller: _arrowsPerRoundCtrl,
                fieldKey: const Key('comp_arrows_per_round_field'),
                decButtonKey: const Key('comp_arrows_dec_btn'),
                incButtonKey: const Key('comp_arrows_inc_btn'),
                presetKeyPrefix: 'comp_arrows_preset_',
                presets: const <int>[3, 5, 6, 12],
                min: minCompetitionArrowsPerRound,
                max: maxCompetitionArrowsPerRound,
                selectedValue: _parseRange(
                  _arrowsPerRoundCtrl.text,
                  minCompetitionArrowsPerRound,
                  maxCompetitionArrowsPerRound,
                ),
                errorText: _arrowsPerRoundError,
                onChanged: (raw) {
                  final parsed = _parseRange(
                    raw,
                    minCompetitionArrowsPerRound,
                    maxCompetitionArrowsPerRound,
                  );
                  setState(() {
                    if (raw.trim().isEmpty) {
                      _arrowsPerRoundError = null;
                    } else if (parsed == null) {
                      _arrowsPerRoundError =
                          'Masukkan angka $minCompetitionArrowsPerRound–$maxCompetitionArrowsPerRound.';
                    } else {
                      _arrowsPerRound = parsed;
                      _arrowsPerRoundError = null;
                      if (_roundCountError == null) {
                        _stepError = null;
                      }
                    }
                  });
                },
                onStep: (delta) {
                  final current =
                      int.tryParse(_arrowsPerRoundCtrl.text.trim()) ??
                          _arrowsPerRound;
                  _applyArrowsPerRound(current + delta);
                },
                onPresetSelected: _applyArrowsPerRound,
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (_) {
                  final validRounds = _parseRange(
                    _roundCountCtrl.text,
                    minCompetitionRounds,
                    maxCompetitionRounds,
                  );
                  final validArrows = _parseRange(
                    _arrowsPerRoundCtrl.text,
                    minCompetitionArrowsPerRound,
                    maxCompetitionArrowsPerRound,
                  );
                  final summaryText = validRounds != null && validArrows != null
                      ? 'Rentang 1–500 · Total: ${validRounds * validArrows} panah / peserta'
                      : 'Rentang 1–500 untuk rambahan dan anak panah per rambahan';
                  return Text(
                    summaryText,
                    style: TextStyle(
                      fontFamily:
                          validRounds != null && validArrows != null
                              ? 'monospace'
                              : null,
                      fontSize: 11.5,
                      color: palette.textMuted,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildParticipantsStep(KemanPalette palette) {
    final filtered = _filteredArchers;
    final allSelected = _archers.isNotEmpty &&
        _selectedArcherIds.length == _archers.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'Peserta',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: palette.accentSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: palette.borderAccent),
                  ),
                  child: Text(
                    '${_selectedArcherIds.length} Dipilih',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.accentTextLight,
                    ),
                  ),
                ),
              ],
            ),
            OutlinedButton.icon(
              key: const Key('wizard_add_archer_btn'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                backgroundColor: palette.accentSoft,
                foregroundColor: palette.accentTextLight,
                side: BorderSide(color: palette.borderAccent),
              ),
              onPressed: _handleAddArcherInline,
              icon: const Icon(Icons.person_add_alt_1, size: 16),
              label: const Text('Pemanah Baru', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('wizard_archer_search'),
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  isDense: true,
                  prefixIcon: Icon(Icons.search, size: 19),
                  hintText: 'Cari pemanah terdaftar...',
                ),
              ),
            ),
            if (_archers.isNotEmpty) ...<Widget>[
              const SizedBox(width: 6),
              TextButton(
                onPressed: () {
                  setState(() {
                    if (allSelected) {
                      _selectedArcherIds.clear();
                    } else {
                      _selectedArcherIds
                        ..clear()
                        ..addAll(_archers.map((a) => a.id));
                    }
                    _stepError = null;
                  });
                },
                child: Text(allSelected ? 'Kosongkan' : 'Pilih Semua'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (_archers.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Text(
              'Belum ada pemanah terdaftar. Ketuk "+ Pemanah Baru" di atas untuk mendaftarkan peserta langsung.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
          )
        else if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Text(
              'Tidak ada pemanah cocok dengan "$_searchQuery".',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: palette.textSecondary),
            ),
          )
        else
          for (final archer in filtered) ...<Widget>[
            _buildArcherPickCard(palette, archer),
            const SizedBox(height: 8),
          ],
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: palette.bannerBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.borderAccent),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.shield_outlined, size: 17, color: palette.accent),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Minimal 2 peserta. Daftar diambil dari modul Pemanah; alamat Gmail tidak ditampilkan di papan pertandingan.',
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
      ],
    );
  }

  Widget _buildArcherPickCard(KemanPalette palette, ArcherProfile archer) {
    final checked = _selectedArcherIds.contains(archer.id);
    final selectedBowId = _selectedBowIdByArcher[archer.id] ??
        (archer.bows.isNotEmpty ? archer.bows.first.id : null);

    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: checked ? palette.borderAccent : palette.borderSubtle,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('wizard_pick_archer_${archer.id}'),
        onTap: () {
          setState(() {
            if (checked) {
              _selectedArcherIds.remove(archer.id);
            } else {
              _selectedArcherIds.add(archer.id);
              if (archer.bows.isNotEmpty &&
                  !_selectedBowIdByArcher.containsKey(archer.id)) {
                _selectedBowIdByArcher[archer.id] = archer.bows.first.id;
              }
            }
            _stepError = null;
          });
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Checkbox(
                    value: checked,
                    visualDensity: VisualDensity.compact,
                    onChanged: (val) {
                      setState(() {
                        if (val == true) {
                          _selectedArcherIds.add(archer.id);
                        } else {
                          _selectedArcherIds.remove(archer.id);
                        }
                        _stepError = null;
                      });
                    },
                  ),
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: checked ? palette.accentSoft : palette.elevated,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: checked
                            ? palette.borderAccent
                            : palette.borderSubtle,
                      ),
                    ),
                    child: Text(
                      archer.initials,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: checked
                            ? palette.accentTextLight
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      archer.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              if (checked && archer.bows.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: archer.bows.any((b) => b.id == selectedBowId)
                      ? selectedBowId
                      : archer.bows.first.id,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Busur digunakan',
                  ),
                  items: archer.bows
                      .map(
                        (bow) => DropdownMenuItem<String>(
                          value: bow.id,
                          child: Text(
                            bow.specSummary.isNotEmpty
                                ? '${bow.name} · ${bow.specSummary}'
                                : bow.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedBowIdByArcher[archer.id] = val);
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(KemanPalette palette) {
    final isLast = _step == 2;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.borderSubtle)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: () {
                    if (_step == 0) {
                      Navigator.of(context).pop();
                    } else {
                      setState(() {
                        _stepError = null;
                        _step -= 1;
                      });
                    }
                  },
                  child: Text(_step == 0 ? 'Batal' : 'Kembali'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton(
                  key: isLast
                      ? const Key('wizard_submit_btn')
                      : const Key('wizard_next_btn'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    backgroundColor: palette.accent,
                    foregroundColor: palette.accentInk,
                  ),
                  onPressed: _handleNext,
                  child: Text(
                    isLast
                        ? 'Buat Pertandingan (${_selectedArcherIds.length})'
                        : 'Lanjut',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.index,
    required this.label,
    required this.isDone,
    required this.isActive,
  });

  final int index;
  final String label;
  final bool isDone;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final circleColor = isDone
        ? palette.successBg
        : isActive
            ? palette.accentSoft
            : palette.elevated;
    final borderColor = isDone
        ? palette.successBorder
        : isActive
            ? palette.accent
            : palette.borderSubtle;
    final fg = isDone
        ? palette.successText
        : isActive
            ? palette.accentTextLight
            : palette.textMuted;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor),
          ),
          child: isDone
              ? Icon(Icons.check, size: 14, color: fg)
              : Text(
                  '$index',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
            color: isActive || isDone ? palette.textPrimary : palette.textMuted,
          ),
        ),
      ],
    );
  }
}

class _FormatRadioCard extends StatelessWidget {
  const _FormatRadioCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Material(
      color: selected ? palette.accentSoft : palette.input,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? palette.accent : palette.borderSubtle,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(
                icon,
                size: 22,
                color: selected ? palette.accent : palette.textSecondary,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? palette.accentTextLight
                            : palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? palette.accent : palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NumericRangeField extends StatelessWidget {
  const _NumericRangeField({
    required this.label,
    required this.controller,
    required this.fieldKey,
    required this.decButtonKey,
    required this.incButtonKey,
    required this.presetKeyPrefix,
    required this.presets,
    required this.min,
    required this.max,
    required this.selectedValue,
    required this.errorText,
    required this.onChanged,
    required this.onStep,
    required this.onPresetSelected,
  });

  final String label;
  final TextEditingController controller;
  final Key fieldKey;
  final Key decButtonKey;
  final Key incButtonKey;
  final String presetKeyPrefix;
  final List<int> presets;
  final int min;
  final int max;
  final int? selectedValue;
  final String? errorText;
  final ValueChanged<String> onChanged;
  final ValueChanged<int> onStep;
  final ValueChanged<int> onPresetSelected;

  Widget _stepperButton(
    KemanPalette palette, {
    required Key key,
    required String tooltip,
    required String symbol,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: palette.borderStrong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: key,
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: Text(
                symbol,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ),
            Text(
              '$min–$max',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                color: palette.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _stepperButton(
              palette,
              key: decButtonKey,
              tooltip: 'Kurangi $label',
              symbol: '−',
              onTap: () => onStep(-1),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: fieldKey,
                controller: controller,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                onChanged: onChanged,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: '$min–$max',
                  errorText: errorText,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _stepperButton(
              palette,
              key: incButtonKey,
              tooltip: 'Tambah $label',
              symbol: '+',
              onTap: () => onStep(1),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: <Widget>[
            for (final preset in presets)
              ChoiceChip(
                key: Key('$presetKeyPrefix$preset'),
                label: Text('$preset'),
                selected: selectedValue == preset,
                onSelected: (_) => onPresetSelected(preset),
              ),
          ],
        ),
      ],
    );
  }
}
