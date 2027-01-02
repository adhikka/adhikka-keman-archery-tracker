import 'package:material_ui/material_ui.dart';

import '../models/archer_profile.dart';
import '../models/competition.dart';
import '../theme/keman_theme.dart';

/// Bottom sheet untuk menambahkan satu atau lebih pemanah (termasuk membuat
/// profil Pemanah Baru secara inline) ke Pertandingan yang belum selesai.
/// Alamat Gmail tidak pernah ditampilkan maupun disalin ke snapshot peserta.
Future<List<CompetitionParticipant>?> showAddCompetitionParticipantsSheet({
  required BuildContext context,
  required List<ArcherProfile> availableArchers,
  required Set<String> existingParticipantIds,
  required Future<ArcherProfile?> Function() onAddArcherInline,
}) {
  return showModalBottomSheet<List<CompetitionParticipant>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AddCompetitionParticipantsSheet(
      availableArchers: availableArchers,
      existingParticipantIds: existingParticipantIds,
      onAddArcherInline: onAddArcherInline,
    ),
  );
}

class _AddCompetitionParticipantsSheet extends StatefulWidget {
  const _AddCompetitionParticipantsSheet({
    required this.availableArchers,
    required this.existingParticipantIds,
    required this.onAddArcherInline,
  });

  final List<ArcherProfile> availableArchers;
  final Set<String> existingParticipantIds;
  final Future<ArcherProfile?> Function() onAddArcherInline;

  @override
  State<_AddCompetitionParticipantsSheet> createState() =>
      _AddCompetitionParticipantsSheetState();
}

class _AddCompetitionParticipantsSheetState
    extends State<_AddCompetitionParticipantsSheet> {
  final TextEditingController _searchCtrl = TextEditingController();

  late List<ArcherProfile> _archers;
  final Set<String> _selectedIds = <String>{};
  final Map<String, String> _selectedBowIdByArcher = <String, String>{};
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _archers = List<ArcherProfile>.from(widget.availableArchers);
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
    _searchCtrl.dispose();
    super.dispose();
  }

  List<ArcherProfile> get _eligibleArchers {
    return _archers.where((a) {
      if (widget.existingParticipantIds.contains(a.id)) {
        return false;
      }
      if (_searchQuery.isEmpty) {
        return true;
      }
      final matchesName = a.name.toLowerCase().contains(_searchQuery);
      final matchesBow = a.bows.any(
        (b) =>
            b.name.toLowerCase().contains(_searchQuery) ||
            b.specSummary.toLowerCase().contains(_searchQuery),
      );
      return matchesName || matchesBow;
    }).toList();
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
      if (!widget.existingParticipantIds.contains(created.id)) {
        _selectedIds.add(created.id);
      }
      if (created.bows.isNotEmpty) {
        _selectedBowIdByArcher[created.id] = created.bows.first.id;
      }
    });
  }

  void _confirmSelection() {
    final additions = <CompetitionParticipant>[];
    for (final archer in _archers) {
      if (!_selectedIds.contains(archer.id) ||
          widget.existingParticipantIds.contains(archer.id)) {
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
      additions.add(
        CompetitionParticipant(
          archerId: archer.id,
          displayName: archer.name,
          bowName: chosenBow?.name ?? '',
          bowSpec: chosenBow?.specSummary ?? '',
        ),
      );
    }
    Navigator.of(context).pop(additions);
  }

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final maxHeight = MediaQuery.of(context).size.height * 0.85;
    final candidates = _eligibleArchers;
    final hasAnyEligible = _archers.any(
      (a) => !widget.existingParticipantIds.contains(a.id),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: palette.borderStrong)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + bottomInset),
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
                            'Tambah Peserta',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            'Pilih dari modul Pemanah atau tambah profil baru (tanpa Gmail).',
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
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    OutlinedButton.icon(
                      key: const Key('add_part_new_archer_btn'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: palette.accentTextLight,
                        side: BorderSide(color: palette.borderAccent),
                        minimumSize: const Size(0, 38),
                      ),
                      onPressed: _handleAddArcherInline,
                      icon: const Icon(Icons.person_add_alt_1, size: 18),
                      label: const Text('Pemanah Baru'),
                    ),
                    if (_selectedIds.isNotEmpty)
                      Text(
                        '${_selectedIds.length} dipilih',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: palette.accentTextLight,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('add_part_search_field'),
                  controller: _searchCtrl,
                  decoration: const InputDecoration(
                    isDense: true,
                    prefixIcon: Icon(Icons.search, size: 18),
                    hintText: 'Cari nama atau busur...',
                  ),
                ),
                const SizedBox(height: 10),
                Flexible(
                  child: SingleChildScrollView(
                    child: !hasAnyEligible
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 22,
                            ),
                            decoration: BoxDecoration(
                              color: palette.input,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: palette.borderSubtle),
                            ),
                            child: Text(
                              'Semua pemanah terdaftar sudah masuk pertandingan ini. Ketuk "Pemanah Baru" di atas untuk mendaftarkan peserta baru.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: palette.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          )
                        : candidates.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: Text(
                                  'Tidak ada pemanah yang cocok dengan pencarian.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              )
                            : Column(
                                children: <Widget>[
                                  for (final archer in candidates)
                                    _buildCandidateCard(palette, archer),
                                ],
                              ),
                  ),
                ),
                const SizedBox(height: 12),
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
                        key: const Key('add_part_confirm_btn'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(44),
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentInk,
                        ),
                        onPressed:
                            _selectedIds.isEmpty ? null : _confirmSelection,
                        child: Text(
                          'Tambahkan (${_selectedIds.length})',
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

  Widget _buildCandidateCard(KemanPalette palette, ArcherProfile archer) {
    final selected = _selectedIds.contains(archer.id);
    final selectedBowId = _selectedBowIdByArcher[archer.id] ??
        (archer.bows.isNotEmpty ? archer.bows.first.id : null);
    final bowPreview = archer.bows.isEmpty
        ? 'Busur default'
        : archer.bows.first.specSummary.isNotEmpty
            ? '${archer.bows.first.name} · ${archer.bows.first.specSummary}'
            : archer.bows.first.name;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? palette.accentSoft : palette.elevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? palette.borderAccent : palette.borderSubtle,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            InkWell(
              key: Key('add_part_pick_${archer.id}'),
              onTap: () {
                setState(() {
                  if (selected) {
                    _selectedIds.remove(archer.id);
                  } else {
                    _selectedIds.add(archer.id);
                    if (archer.bows.isNotEmpty &&
                        !_selectedBowIdByArcher.containsKey(archer.id)) {
                      _selectedBowIdByArcher[archer.id] = archer.bows.first.id;
                    }
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
                child: Row(
                  children: <Widget>[
                    Checkbox(
                      value: selected,
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedIds.add(archer.id);
                            if (archer.bows.isNotEmpty &&
                                !_selectedBowIdByArcher.containsKey(archer.id)) {
                              _selectedBowIdByArcher[archer.id] =
                                  archer.bows.first.id;
                            }
                          } else {
                            _selectedIds.remove(archer.id);
                          }
                        });
                      },
                    ),
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? palette.borderAccent
                              : palette.borderSubtle,
                        ),
                      ),
                      child: Text(
                        archer.initials,
                        style: TextStyle(
                          fontSize: 11.5,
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
                            archer.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          Text(
                            bowPreview,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (selected && archer.bows.length > 1)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: DropdownButtonFormField<String>(
                  initialValue: selectedBowId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Pilih Busur',
                  ),
                  items: <DropdownMenuItem<String>>[
                    for (final bow in archer.bows)
                      DropdownMenuItem<String>(
                        value: bow.id,
                        child: Text(
                          bow.specSummary.isNotEmpty
                              ? '${bow.name} · ${bow.specSummary}'
                              : bow.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _selectedBowIdByArcher[archer.id] = val);
                    }
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
