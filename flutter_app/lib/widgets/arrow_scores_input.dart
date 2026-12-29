import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/archery_session.dart';
import '../theme/keman_theme.dart';

const List<int> quickScoreOptions = <int>[10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0];

/// Membatasi input nilai satu anak panah ke string kosong atau bilangan bulat 0..10
/// (menolak angka > 10, negatif, non-digit, serta nol di depan seperti "00" atau "05").
class ArrowScoreInputFormatter extends TextInputFormatter {
  const ArrowScoreInputFormatter();

  static final RegExp _validPattern = RegExp(r'^(?:0|[1-9]|10)$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (text.isEmpty || _validPattern.hasMatch(text)) {
      return newValue;
    }
    return oldValue;
  }
}

class ArrowScoresInput extends StatefulWidget {
  const ArrowScoresInput({
    super.key,
    required this.scores,
    required this.activeIndex,
    required this.onScoreChanged,
    required this.onActiveIndexChanged,
    required this.onClearAll,
  });

  final List<int?> scores;
  final int activeIndex;
  final void Function(int index, int? score) onScoreChanged;
  final ValueChanged<int> onActiveIndexChanged;
  final VoidCallback onClearAll;

  @override
  State<ArrowScoresInput> createState() => _ArrowScoresInputState();
}

class _ArrowScoresInputState extends State<ArrowScoresInput> {
  final List<TextEditingController> _controllers = <TextEditingController>[];
  final List<FocusNode> _focusNodes = <FocusNode>[];

  @override
  void initState() {
    super.initState();
    _syncSlotObjects();
  }

  @override
  void didUpdateWidget(covariant ArrowScoresInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSlotObjects();
  }

  @override
  void dispose() {
    for (final ctrl in _controllers) {
      ctrl.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncSlotObjects() {
    final targetLen = widget.scores.length;

    while (_controllers.length < targetLen) {
      final idx = _controllers.length;
      final initialText = widget.scores[idx]?.toString() ?? '';
      _controllers.add(TextEditingController(text: initialText));

      final node = FocusNode();
      node.addListener(() {
        if (!mounted || !node.hasFocus) {
          return;
        }
        final currentIdx = _focusNodes.indexOf(node);
        if (currentIdx >= 0 && currentIdx != widget.activeIndex) {
          widget.onActiveIndexChanged(currentIdx);
        }
      });
      _focusNodes.add(node);
    }

    while (_controllers.length > targetLen) {
      _controllers.removeLast().dispose();
      _focusNodes.removeLast().dispose();
    }

    for (var i = 0; i < targetLen; i += 1) {
      final expected = widget.scores[i]?.toString() ?? '';
      if (_controllers[i].text != expected) {
        _controllers[i].value = TextEditingValue(
          text: expected,
          selection: TextSelection.collapsed(offset: expected.length),
        );
      }
    }
  }

  void _handleQuickScoreTap(int score) {
    if (widget.scores.isEmpty) {
      return;
    }
    final len = widget.scores.length;
    final safeActive = widget.activeIndex.clamp(0, len - 1);
    final scoreText = '$score';

    HapticFeedback.selectionClick();
    _controllers[safeActive].value = TextEditingValue(
      text: scoreText,
      selection: TextSelection.collapsed(offset: scoreText.length),
    );
    widget.onScoreChanged(safeActive, score);

    var nextIdx = safeActive;
    if (safeActive + 1 < len) {
      nextIdx = safeActive + 1;
    } else {
      final firstEmpty = List<int>.generate(len, (i) => i).firstWhere(
        (i) => i != safeActive && widget.scores[i] == null,
        orElse: () => len - 1,
      );
      nextIdx = firstEmpty;
    }

    widget.onActiveIndexChanged(nextIdx);
    if (_focusNodes[safeActive].hasFocus && nextIdx != safeActive) {
      _focusNodes[nextIdx].requestFocus();
    }
  }

  void _advanceFromKeyboard(int index) {
    final len = widget.scores.length;
    if (index + 1 < len) {
      final nextIdx = index + 1;
      widget.onActiveIndexChanged(nextIdx);
      _focusNodes[nextIdx].requestFocus();
    } else {
      _focusNodes[index].unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final len = widget.scores.length;
    final safeActive = len == 0 ? 0 : widget.activeIndex.clamp(0, len - 1);
    final filledCount = widget.scores.where((s) => s != null).length;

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
              'Skor Per Anak Panah (A1–A$len)',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: KemanColors.textSecondary,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: filledCount == len && len > 0
                        ? KemanColors.successBg
                        : KemanColors.elevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: filledCount == len && len > 0
                          ? const Color(0x6673A987)
                          : KemanColors.borderSubtle,
                    ),
                  ),
                  child: Text(
                    'Terisi $filledCount/$len',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      color: filledCount == len && len > 0
                          ? KemanColors.success
                          : KemanColors.textSecondary,
                      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                if (filledCount > 0) ...<Widget>[
                  const SizedBox(width: 6),
                  TextButton(
                    key: const Key('clear_arrow_scores_btn'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 28),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: KemanColors.textMuted,
                    ),
                    onPressed: widget.onClearAll,
                    child: const Text('Reset Skor', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Ketuk cepat (target: A${safeActive + 1}):',
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 11,
            color: KemanColors.textMuted,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: quickScoreOptions.map((score) {
            final isHigh = score >= 9;
            return InkWell(
              key: Key('quick_score_$score'),
              borderRadius: BorderRadius.circular(7),
              onTap: () => _handleQuickScoreTap(score),
              child: Container(
                constraints: const BoxConstraints(minWidth: 38, minHeight: 34),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: isHigh ? KemanColors.accentSoft : KemanColors.elevated,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isHigh ? KemanColors.borderAccent : KemanColors.borderSubtle,
                  ),
                ),
                child: Text(
                  '$score',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isHigh
                        ? KemanColors.accentTextLight
                        : KemanColors.textPrimary,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final maxW = constraints.maxWidth;
            final cols = maxW >= 620 ? 6 : (maxW >= 440 ? 4 : 3);
            const spacing = 8.0;
            final itemWidth = math.max(
              72.0,
              ((maxW - (cols - 1) * spacing) / cols) - 0.1,
            );

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: List<Widget>.generate(len, (i) {
                final isActive = i == safeActive;
                final hasValue = widget.scores[i] != null;

                return Container(
                  key: Key('arrow_cell_${i + 1}'),
                  width: itemWidth,
                  height: 46,
                  decoration: BoxDecoration(
                    color: KemanColors.input,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isActive
                          ? KemanColors.accent
                          : (hasValue
                              ? KemanColors.borderStrong
                              : KemanColors.borderSubtle),
                      width: isActive ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(left: 10, right: 4),
                        child: Text(
                          'A${i + 1}',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isActive
                                ? KemanColors.accent
                                : KemanColors.textMuted,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: TextField(
                          key: Key('arrow_input_${i + 1}'),
                          controller: _controllers[i],
                          focusNode: _focusNodes[i],
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          textInputAction: i + 1 < len
                              ? TextInputAction.next
                              : TextInputAction.done,
                          inputFormatters: const <TextInputFormatter>[
                            ArrowScoreInputFormatter(),
                          ],
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: KemanColors.textPrimary,
                            fontFeatures: <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            filled: false,
                            hintText: '–',
                            hintStyle: TextStyle(color: KemanColors.textMuted),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 10,
                            ),
                          ),
                          onTap: () {
                            if (widget.activeIndex != i) {
                              widget.onActiveIndexChanged(i);
                            }
                          },
                          onChanged: (raw) {
                            if (raw.isEmpty) {
                              widget.onScoreChanged(i, null);
                              return;
                            }
                            final parsed = int.tryParse(raw);
                            if (parsed != null &&
                                parsed >= minArrowScore &&
                                parsed <= maxArrowScore) {
                              widget.onScoreChanged(i, parsed);
                              // Tahan fokus pada '1' agar pengguna bisa lanjut mengetik '0' untuk skor 10
                              if (parsed != 1) {
                                _advanceFromKeyboard(i);
                              }
                            }
                          },
                          onSubmitted: (_) => _advanceFromKeyboard(i),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            );
          },
        ),
      ],
    );
  }
}
