import 'package:material_ui/material_ui.dart';

import '../models/archer_profile.dart';
import '../models/archery_session.dart';
import '../theme/keman_theme.dart';

/// Membuka modal bottom sheet Material 3 untuk menambah atau mengedit profil pemanah.
Future<ArcherProfile?> showArcherFormSheet({
  required BuildContext context,
  required List<ArcherProfile> existingArchers,
  ArcherProfile? initialArcher,
}) {
  return showModalBottomSheet<ArcherProfile>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ArcherFormSheet(
      existingArchers: existingArchers,
      initialArcher: initialArcher,
    ),
  );
}

class ArcherFormSheet extends StatefulWidget {
  const ArcherFormSheet({
    super.key,
    required this.existingArchers,
    this.initialArcher,
  });

  final List<ArcherProfile> existingArchers;
  final ArcherProfile? initialArcher;

  @override
  State<ArcherFormSheet> createState() => _ArcherFormSheetState();
}

class _ArcherFormSheetState extends State<ArcherFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _gmailCtrl;
  final TextEditingController _bowNameCtrl = TextEditingController();
  final TextEditingController _bowWeightCtrl = TextEditingController();
  final TextEditingController _bowDrawLengthCtrl = TextEditingController();

  late List<ArcherBow> _bows;
  String? _editingBowId;

  String? _nameError;
  String? _gmailError;
  String? _bowError;

  bool get _isEditing => widget.initialArcher != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialArcher;
    _nameCtrl = TextEditingController(text: initial?.name ?? '');
    _gmailCtrl = TextEditingController(text: initial?.gmail ?? '');
    _bows = initial != null
        ? List<ArcherBow>.from(initial.bows)
        : <ArcherBow>[];

    _nameCtrl.addListener(_onNameChanged);
    _gmailCtrl.addListener(_onGmailChanged);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _gmailCtrl.dispose();
    _bowNameCtrl.dispose();
    _bowWeightCtrl.dispose();
    _bowDrawLengthCtrl.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    if (_nameError != null && _nameCtrl.text.trim().isNotEmpty) {
      setState(() => _nameError = null);
    }
  }

  void _onGmailChanged() {
    setState(() {
      if (_gmailCtrl.text.trim().isEmpty) {
        _gmailError = null;
      } else {
        _gmailError = validateGmailAddress(
          _gmailCtrl.text,
          existing: widget.existingArchers,
          excludeArcherId: widget.initialArcher?.id,
        );
      }
    });
  }

  bool get _isGmailLiveValid =>
      _gmailCtrl.text.trim().isNotEmpty &&
      validateGmailAddress(
            _gmailCtrl.text,
            existing: widget.existingArchers,
            excludeArcherId: widget.initialArcher?.id,
          ) ==
          null;

  void _startEditBow(ArcherBow bow) {
    setState(() {
      _editingBowId = bow.id;
      _bowNameCtrl.text = bow.name;
      _bowWeightCtrl.text =
          bow.drawWeightLb != null ? formatNumberValue(bow.drawWeightLb!) : '';
      _bowDrawLengthCtrl.text =
          bow.drawLengthIn != null ? formatNumberValue(bow.drawLengthIn!) : '';
      _bowError = null;
    });
  }

  void _cancelEditBow() {
    setState(() {
      _editingBowId = null;
      _bowNameCtrl.clear();
      _bowWeightCtrl.clear();
      _bowDrawLengthCtrl.clear();
      _bowError = null;
    });
  }

  bool _commitBowForm() {
    final name = _bowNameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _bowError = 'Nama busur wajib diisi.');
      return false;
    }
    final weightErr = validateOptionalPositiveMetric(
      _bowWeightCtrl.text,
      fieldLabel: 'Berat tarik',
      min: 1,
      max: 200,
    );
    if (weightErr != null) {
      setState(() => _bowError = weightErr);
      return false;
    }
    final drawLenErr = validateOptionalPositiveMetric(
      _bowDrawLengthCtrl.text,
      fieldLabel: 'Draw length',
      min: 10,
      max: 45,
    );
    if (drawLenErr != null) {
      setState(() => _bowError = drawLenErr);
      return false;
    }

    final weight = parseOptionalPositiveMetric(_bowWeightCtrl.text);
    final drawLength = parseOptionalPositiveMetric(_bowDrawLengthCtrl.text);

    setState(() {
      if (_editingBowId != null) {
        final idx = _bows.indexWhere((b) => b.id == _editingBowId);
        if (idx >= 0) {
          _bows[idx] = ArcherBow(
            id: _editingBowId!,
            name: name,
            drawWeightLb: weight,
            drawLengthIn: drawLength,
          );
        }
      } else {
        _bows.add(
          ArcherBow(
            id: generateBowId(),
            name: name,
            drawWeightLb: weight,
            drawLengthIn: drawLength,
          ),
        );
      }
      _editingBowId = null;
      _bowNameCtrl.clear();
      _bowWeightCtrl.clear();
      _bowDrawLengthCtrl.clear();
      _bowError = null;
    });
    return true;
  }

  void _addTurkishPreset() {
    final exists = _bows.any(
      (b) =>
          b.name.toLowerCase() == defaultBow.toLowerCase() &&
          b.drawWeightLb == 40 &&
          b.drawLengthIn == 28,
    );
    if (exists) {
      setState(() => _bowError = 'Preset Turkish Bow sudah ada di daftar.');
      return;
    }
    setState(() {
      _bows.add(
        ArcherBow(
          id: generateBowId(),
          name: defaultBow,
          drawWeightLb: 40,
          drawLengthIn: 28,
        ),
      );
      _bowError = null;
    });
  }

  void _handleSave() {
    final name = _nameCtrl.text.trim();
    final nameErr = name.isEmpty ? 'Nama pemanah wajib diisi.' : null;
    final gmailErr = validateGmailAddress(
      _gmailCtrl.text,
      existing: widget.existingArchers,
      excludeArcherId: widget.initialArcher?.id,
    );

    if (nameErr != null || gmailErr != null) {
      setState(() {
        _nameError = nameErr;
        _gmailError = gmailErr;
      });
      return;
    }

    // Jika pengguna mengetik busur namun langsung menekan Simpan Pemanah, ikut sertakan.
    if (_bowNameCtrl.text.trim().isNotEmpty) {
      final ok = _commitBowForm();
      if (!ok) {
        return;
      }
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final initial = widget.initialArcher;
    final result = ArcherProfile(
      id: initial?.id ?? generateArcherId(),
      name: name,
      gmail: _gmailCtrl.text.trim().toLowerCase(),
      bows: List<ArcherBow>.unmodifiable(_bows),
      createdAt: initial?.createdAt ?? nowIso,
      updatedAt: nowIso,
    );
    Navigator.of(context).pop(result);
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
                      child: Text(
                        _isEditing ? 'Edit Pemanah' : 'Tambah Pemanah',
                        style: TextStyle(
                          fontSize: 18,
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
                Text(
                  'Nama Pemanah *',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 5),
                TextField(
                  key: const Key('archer_name_field'),
                  controller: _nameCtrl,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: 'Contoh: Adhikka Pratama',
                    errorText: _nameError,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Akun Gmail *',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 5),
                TextField(
                  key: const Key('archer_gmail_field'),
                  controller: _gmailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.mail_outline, size: 19),
                    hintText: 'nama@gmail.com',
                    errorText: _gmailError,
                  ),
                ),
                if (_isGmailLiveValid) ...<Widget>[
                  const SizedBox(height: 5),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.check_circle,
                        size: 15,
                        color: palette.successText,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Alamat @gmail.com valid',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: palette.successText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Daftar Busur (${_bows.length})',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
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
                      Text(
                        'Nama Busur *',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        key: const Key('bow_name_field'),
                        controller: _bowNameCtrl,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          isDense: true,
                          hintText: 'Contoh: Korean Traditional Bow',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Berat Tarik (#)',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                TextField(
                                  key: const Key('bow_weight_field'),
                                  controller: _bowWeightCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    hintText: 'Opsional (cth. 40)',
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Draw Length (")',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                TextField(
                                  key: const Key('bow_draw_length_field'),
                                  controller: _bowDrawLengthCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  textInputAction: TextInputAction.done,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    hintText: 'Opsional (cth. 28)',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_bowError != null) ...<Widget>[
                        const SizedBox(height: 8),
                        Text(
                          _bowError!,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.dangerText,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          OutlinedButton.icon(
                            key: const Key('bow_submit_btn'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              backgroundColor: palette.accentSoft,
                              foregroundColor: palette.accentTextLight,
                              side: BorderSide(color: palette.borderAccent),
                            ),
                            onPressed: _commitBowForm,
                            icon: Icon(
                              _editingBowId != null ? Icons.check : Icons.add,
                              size: 16,
                            ),
                            label: Text(
                              _editingBowId != null
                                  ? 'Simpan Busur'
                                  : 'Tambah Busur',
                            ),
                          ),
                          if (_editingBowId != null)
                            TextButton(
                              onPressed: _cancelEditBow,
                              child: const Text('Batal Edit'),
                            ),
                          ActionChip(
                            key: const Key('bow_preset_turkish'),
                            label: const Text('+ Turkish Bow · 40# · 28"'),
                            labelStyle: TextStyle(
                              fontSize: 11.5,
                              color: palette.accentTextLight,
                            ),
                            backgroundColor: palette.elevated,
                            side: BorderSide(color: palette.borderSubtle),
                            onPressed: _addTurkishPreset,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_bows.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 10),
                  for (final bow in _bows) ...<Widget>[
                    Container(
                      key: Key('form_bow_row_${bow.id}'),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: palette.elevated,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _editingBowId == bow.id
                              ? palette.borderAccent
                              : palette.borderSubtle,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.gps_fixed,
                            size: 17,
                            color: palette.accent,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  bow.name,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                if (bow.specSummary.isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: <Widget>[
                                      if (bow.drawWeightLb != null)
                                        _BowSpecPill(
                                          text:
                                              '${formatNumberValue(bow.drawWeightLb!)}#',
                                        ),
                                      if (bow.drawLengthIn != null)
                                        _BowSpecPill(
                                          text: bow.drawLengthPresetValue,
                                        ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key('edit_bow_${bow.id}'),
                            tooltip: 'Edit Busur',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _startEditBow(bow),
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                          ),
                          IconButton(
                            key: Key('remove_bow_${bow.id}'),
                            tooltip: 'Hapus Busur',
                            visualDensity: VisualDensity.compact,
                            onPressed: () {
                              setState(() {
                                _bows.removeWhere((b) => b.id == bow.id);
                                if (_editingBowId == bow.id) {
                                  _editingBowId = null;
                                  _bowNameCtrl.clear();
                                  _bowWeightCtrl.clear();
                                  _bowDrawLengthCtrl.clear();
                                }
                              });
                            },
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
                ],
                const SizedBox(height: 10),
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
                          'Disimpan lokal di perangkat (offline-first). Akun Gmail tidak pernah dikirim ke server.',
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
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const Key('save_archer_btn'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          backgroundColor: palette.accent,
                          foregroundColor: palette.accentInk,
                        ),
                        onPressed: _handleSave,
                        child: const Text(
                          'Simpan Pemanah',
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

class _BowSpecPill extends StatelessWidget {
  const _BowSpecPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = KemanPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: palette.accentSoft,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: palette.borderAccent),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: palette.accentTextLight,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
