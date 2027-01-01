import 'package:material_ui/material_ui.dart';

import '../models/archer_profile.dart';
import '../models/archery_session.dart';
import '../theme/keman_theme.dart';
import '../widgets/keman_common_widgets.dart';

/// Layar modul #1 Pemanah (Daftar mobile pada S26+ & Master-Detail 2 kolom pada Samsung DeX).
class PemanahScreen extends StatefulWidget {
  const PemanahScreen({
    super.key,
    required this.isDexWide,
    required this.archers,
    required this.activeArcherId,
    required this.onAddArcher,
    required this.onEditArcher,
    required this.onDeleteArcher,
    required this.onSetActiveArcher,
    required this.onUpsertBow,
    required this.onRemoveBow,
  });

  final bool isDexWide;
  final List<ArcherProfile> archers;
  final String? activeArcherId;
  final VoidCallback onAddArcher;
  final ValueChanged<ArcherProfile> onEditArcher;
  final ValueChanged<ArcherProfile> onDeleteArcher;
  final ValueChanged<String> onSetActiveArcher;
  final void Function(String archerId, ArcherBow bow) onUpsertBow;
  final void Function(String archerId, String bowId) onRemoveBow;

  @override
  State<PemanahScreen> createState() => _PemanahScreenState();
}

class _PemanahScreenState extends State<PemanahScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _inlineBowNameCtrl = TextEditingController();
  final TextEditingController _inlineBowWeightCtrl = TextEditingController();
  final TextEditingController _inlineBowLengthCtrl = TextEditingController();

  String _searchQuery = '';
  String? _selectedArcherId;
  String? _editingInlineBowId;
  String? _inlineBowError;

  @override
  void initState() {
    super.initState();
    _selectedArcherId = widget.activeArcherId ??
        (widget.archers.isNotEmpty ? widget.archers.first.id : null);
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.trim().toLowerCase());
    });
  }

  @override
  void didUpdateWidget(covariant PemanahScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hasSelected = widget.archers.any((a) => a.id == _selectedArcherId);
    if (!hasSelected) {
      _selectedArcherId = widget.archers.any((a) => a.id == widget.activeArcherId)
          ? widget.activeArcherId
          : (widget.archers.isNotEmpty ? widget.archers.first.id : null);
      _clearInlineBowEditor();
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _inlineBowNameCtrl.dispose();
    _inlineBowWeightCtrl.dispose();
    _inlineBowLengthCtrl.dispose();
    super.dispose();
  }

  List<ArcherProfile> get _filteredArchers {
    if (_searchQuery.isEmpty) {
      return widget.archers;
    }
    return widget.archers.where((archer) {
      final matchesName = archer.name.toLowerCase().contains(_searchQuery);
      final matchesGmail = archer.gmail.toLowerCase().contains(_searchQuery);
      final matchesBow = archer.bows.any(
        (b) =>
            b.name.toLowerCase().contains(_searchQuery) ||
            b.specSummary.toLowerCase().contains(_searchQuery),
      );
      return matchesName || matchesGmail || matchesBow;
    }).toList();
  }

  int get _totalBows =>
      widget.archers.fold<int>(0, (sum, a) => sum + a.bows.length);

  ArcherProfile? get _selectedArcher {
    for (final a in widget.archers) {
      if (a.id == _selectedArcherId) {
        return a;
      }
    }
    return widget.archers.isNotEmpty ? widget.archers.first : null;
  }

  void _clearInlineBowEditor() {
    _editingInlineBowId = null;
    _inlineBowNameCtrl.clear();
    _inlineBowWeightCtrl.clear();
    _inlineBowLengthCtrl.clear();
    _inlineBowError = null;
  }

  void _submitInlineBow(ArcherProfile archer) {
    final name = _inlineBowNameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _inlineBowError = 'Nama busur wajib diisi.');
      return;
    }
    final weightErr = validateOptionalPositiveMetric(
      _inlineBowWeightCtrl.text,
      fieldLabel: 'Berat tarik',
      min: 1,
      max: 200,
    );
    if (weightErr != null) {
      setState(() => _inlineBowError = weightErr);
      return;
    }
    final lenErr = validateOptionalPositiveMetric(
      _inlineBowLengthCtrl.text,
      fieldLabel: 'Draw length',
      min: 10,
      max: 45,
    );
    if (lenErr != null) {
      setState(() => _inlineBowError = lenErr);
      return;
    }
    final bow = ArcherBow(
      id: _editingInlineBowId ?? generateBowId(),
      name: name,
      drawWeightLb: parseOptionalPositiveMetric(_inlineBowWeightCtrl.text),
      drawLengthIn: parseOptionalPositiveMetric(_inlineBowLengthCtrl.text),
    );
    widget.onUpsertBow(archer.id, bow);
    setState(_clearInlineBowEditor);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredArchers;
    if (widget.isDexWide) {
      return _buildDexLayout(context, filtered);
    }
    return _buildMobileLayout(context, filtered);
  }

  Widget _buildMobileLayout(
    BuildContext context,
    List<ArcherProfile> filtered,
  ) {
    final palette = KemanPalette.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildSearchField(palette),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Icon(Icons.groups_outlined, size: 16, color: palette.accent),
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(
                      '${widget.archers.length} Pemanah · $_totalBows Busur',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        color: palette.textSecondary,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.archers.isEmpty)
                _buildEmptyState(palette, isSearch: false)
              else if (filtered.isEmpty)
                _buildEmptyState(palette, isSearch: true)
              else
                for (final archer in filtered) ...<Widget>[
                  _ArcherMobileCard(
                    archer: archer,
                    isActive: archer.id == widget.activeArcherId,
                    onEdit: () => widget.onEditArcher(archer),
                    onDelete: () => widget.onDeleteArcher(archer),
                    onActivate: () => widget.onSetActiveArcher(archer.id),
                  ),
                  const SizedBox(height: 12),
                ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDexLayout(
    BuildContext context,
    List<ArcherProfile> filtered,
  ) {
    final palette = KemanPalette.of(context);
    final selected = _selectedArcher;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1240),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                flex: 45,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Daftar Pemanah',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.archers.length} pemanah terdaftar · $_totalBows busur',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          key: const Key('dex_add_archer_btn'),
                          style: FilledButton.styleFrom(
                            backgroundColor: palette.accent,
                            foregroundColor: palette.accentInk,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                          onPressed: widget.onAddArcher,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Tambah'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _buildSearchField(palette),
                    const SizedBox(height: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            if (widget.archers.isEmpty)
                              _buildEmptyState(palette, isSearch: false)
                            else if (filtered.isEmpty)
                              _buildEmptyState(palette, isSearch: true)
                            else
                              for (final archer in filtered) ...<Widget>[
                                _ArcherMasterTile(
                                  archer: archer,
                                  isSelected: selected?.id == archer.id,
                                  isActive: archer.id == widget.activeArcherId,
                                  onTap: () => setState(() {
                                    _selectedArcherId = archer.id;
                                    _clearInlineBowEditor();
                                  }),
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
                flex: 55,
                child: SingleChildScrollView(
                  child: selected == null
                      ? KemanSectionCard(
                          child: _buildEmptyState(palette, isSearch: false),
                        )
                      : _buildDexDetailCard(palette, selected),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDexDetailCard(KemanPalette palette, ArcherProfile archer) {
    final isActive = archer.id == widget.activeArcherId;
    return KemanSectionCard(
      key: Key('dex_archer_detail_${archer.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Detail & Busur Pemanah',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              OutlinedButton.icon(
                key: Key('dex_edit_archer_${archer.id}'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                ),
                onPressed: () => widget.onEditArcher(archer),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: Key('dex_delete_archer_${archer.id}'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  foregroundColor: palette.dangerText,
                  side: BorderSide(color: palette.dangerBorder),
                ),
                onPressed: () => widget.onDeleteArcher(archer),
                icon: const Icon(Icons.delete_outline, size: 16),
                label: const Text('Hapus'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              _MonogramAvatar(initials: archer.initials, size: 54),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          archer.name,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        if (isActive)
                          const _ActiveBadge()
                        else
                          TextButton.icon(
                            key: Key('activate_archer_${archer.id}'),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 30),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              foregroundColor: palette.accentTextLight,
                            ),
                            onPressed: () =>
                                widget.onSetActiveArcher(archer.id),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 15,
                            ),
                            label: const Text('Jadikan Aktif'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.mail_outline,
                          size: 15,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            archer.gmail,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.check_circle,
                          size: 15,
                          color: palette.successText,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(),
          ),
          Text(
            'Daftar Busur (${archer.bows.length})',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.input,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                TextField(
                  key: const Key('dex_inline_bow_name'),
                  controller: _inlineBowNameCtrl,
                  decoration: const InputDecoration(
                    isDense: true,
                    hintText: 'Nama busur baru...',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('dex_inline_bow_weight'),
                        controller: _inlineBowWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Berat (#) opsional',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('dex_inline_bow_length'),
                        controller: _inlineBowLengthCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'DL (") opsional',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      key: const Key('dex_inline_bow_submit'),
                      style: FilledButton.styleFrom(
                        backgroundColor: palette.accentSoft,
                        foregroundColor: palette.accentTextLight,
                        side: BorderSide(color: palette.borderAccent),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () => _submitInlineBow(archer),
                      icon: Icon(
                        _editingInlineBowId != null ? Icons.check : Icons.add,
                        size: 16,
                      ),
                      label: Text(
                        _editingInlineBowId != null ? 'Simpan' : 'Tambah Busur',
                      ),
                    ),
                  ],
                ),
                if (_inlineBowError != null) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    _inlineBowError!,
                    style: TextStyle(fontSize: 12, color: palette.dangerText),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (archer.bows.isEmpty)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.elevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: palette.borderSubtle),
              ),
              child: Text(
                'Belum ada busur terdaftar untuk pemanah ini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: palette.textSecondary),
              ),
            )
          else
            for (final bow in archer.bows) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: palette.elevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.borderSubtle),
                ),
                child: Row(
                  children: <Widget>[
                    Icon(Icons.gps_fixed, size: 18, color: palette.accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            bow.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          if (bow.specSummary.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.accentSoft,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: palette.borderAccent),
                              ),
                              child: Text(
                                bow.specSummary,
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.accentTextLight,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit Busur',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        setState(() {
                          _editingInlineBowId = bow.id;
                          _inlineBowNameCtrl.text = bow.name;
                          _inlineBowWeightCtrl.text = bow.drawWeightLb != null
                              ? formatNumberValue(bow.drawWeightLb!)
                              : '';
                          _inlineBowLengthCtrl.text = bow.drawLengthIn != null
                              ? formatNumberValue(bow.drawLengthIn!)
                              : '';
                          _inlineBowError = null;
                        });
                      },
                      icon: Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: palette.textSecondary,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Hapus Busur',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => widget.onRemoveBow(archer.id, bow.id),
                      icon: Icon(
                        Icons.close,
                        size: 18,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Icon(Icons.lock_outline, size: 15, color: palette.textMuted),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'Data disimpan secara lokal di perangkat · Privasi Gmail terjaga',
                  style: TextStyle(fontSize: 12, color: palette.textMuted),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField(KemanPalette palette) {
    return TextField(
      key: const Key('pemanah_search_field'),
      controller: _searchCtrl,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search, size: 20),
        hintText: 'Cari nama, Gmail, atau busur...',
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                tooltip: 'Hapus Pencarian',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _searchCtrl.clear(),
              )
            : null,
      ),
    );
  }

  Widget _buildEmptyState(KemanPalette palette, {required bool isSearch}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 28),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.borderSubtle),
      ),
      child: Column(
        children: <Widget>[
          Icon(
            isSearch ? Icons.search_off : Icons.groups_outlined,
            size: 36,
            color: palette.accent,
          ),
          const SizedBox(height: 10),
          Text(
            isSearch
                ? 'Tidak ada pemanah yang cocok dengan "$_searchQuery".'
                : 'Belum ada pemanah terdaftar.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isSearch
                ? 'Coba kata kunci nama, Gmail, atau nama busur lain.'
                : 'Tambahkan profil pemanah lengkap dengan akun Gmail valid dan daftar busur untuk dipakai cepat di tab Catat.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12.5,
              color: palette.textSecondary,
              height: 1.4,
            ),
          ),
          if (!isSearch) ...<Widget>[
            const SizedBox(height: 14),
            FilledButton.icon(
              key: const Key('empty_add_archer_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: palette.accent,
                foregroundColor: palette.accentInk,
              ),
              onPressed: widget.onAddArcher,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah Pemanah'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ArcherMobileCard extends StatelessWidget {
  const _ArcherMobileCard({
    required this.archer,
    required this.isActive,
    required this.onEdit,
    required this.onDelete,
    required this.onActivate,
  });

  final ArcherProfile archer;
  final bool isActive;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      key: Key('archer_card_${archer.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? palette.borderAccent : palette.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _MonogramAvatar(initials: archer.initials, size: 42),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          archer.name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                        if (isActive) const _ActiveBadge(),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.mail_outline,
                          size: 14,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            archer.gmail,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Icon(
                          Icons.check_circle,
                          size: 14,
                          color: palette.successText,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('edit_archer_${archer.id}'),
                tooltip: 'Edit Pemanah',
                visualDensity: VisualDensity.compact,
                onPressed: onEdit,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 19,
                  color: palette.textSecondary,
                ),
              ),
              IconButton(
                key: Key('delete_archer_${archer.id}'),
                tooltip: 'Hapus Pemanah',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: palette.textMuted,
                ),
              ),
            ],
          ),
          if (!isActive) ...<Widget>[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: Key('activate_archer_${archer.id}'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  foregroundColor: palette.accentTextLight,
                  side: BorderSide(color: palette.borderSubtle),
                ),
                onPressed: onActivate,
                icon: const Icon(Icons.check_circle_outline, size: 15),
                label: const Text(
                  'Jadikan Aktif',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1),
          ),
          Text(
            'BUSUR (${archer.bows.length})',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.9,
              color: palette.textMuted,
            ),
          ),
          const SizedBox(height: 7),
          if (archer.bows.isEmpty)
            Text(
              'Belum ada busur terdaftar.',
              style: TextStyle(fontSize: 12, color: palette.textMuted),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (var i = 0; i < archer.bows.length; i += 1)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: palette.elevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: i == 0 && isActive
                            ? palette.borderAccent
                            : palette.borderSubtle,
                      ),
                    ),
                    child: Text(
                      archer.bows[i].specSummary.isNotEmpty
                          ? '${archer.bows[i].name} · ${archer.bows[i].specSummary}'
                          : archer.bows[i].name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: i == 0 && isActive
                            ? palette.accentTextLight
                            : palette.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ArcherMasterTile extends StatelessWidget {
  const _ArcherMasterTile({
    required this.archer,
    required this.isSelected,
    required this.isActive,
    required this.onTap,
  });

  final ArcherProfile archer;
  final bool isSelected;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Material(
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isSelected ? palette.accent : palette.borderSubtle,
          width: isSelected ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('dex_archer_tile_${archer.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: <Widget>[
              _MonogramAvatar(initials: archer.initials, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            archer.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                        if (isActive) ...<Widget>[
                          const SizedBox(width: 6),
                          const _ActiveBadge(),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      archer.gmail,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: palette.elevated,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: palette.borderSubtle),
                      ),
                      child: Text(
                        '${archer.bows.length} busur',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonogramAvatar extends StatelessWidget {
  const _MonogramAvatar({required this.initials, required this.size});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.accentSoft,
        shape: BoxShape.circle,
        border: Border.all(color: palette.borderAccent),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: size * 0.36,
          fontWeight: FontWeight.w700,
          color: palette.accentTextLight,
        ),
      ),
    );
  }
}

class _ActiveBadge extends StatelessWidget {
  const _ActiveBadge();

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.successBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.successBorder),
      ),
      child: Text(
        'Aktif',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: palette.successText,
        ),
      ),
    );
  }
}
