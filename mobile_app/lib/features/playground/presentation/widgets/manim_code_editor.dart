import 'package:flutter/services.dart';
// Note: On Flutter <3.47, replace package:material_ui/material_ui.dart with package:flutter/material.dart.
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/manim_theme.dart';

/// Custom TextEditingController applying 3Blue1Brown-inspired Python/Manim highlighting.
class ManimSyntaxTextController extends TextEditingController {
  ManimSyntaxTextController({super.text});

  static final RegExp _tokenPattern = RegExp(
    r'(#.*$)' // 1: comment
    r'|(r?"(?:\\.|[^"\\])*"|'
    r"'(?:\\.|[^'\\])*')" // 2: string
    r'|\b(from|import|class|def|with|as|return|for|in|if|else|elif|True|False|None|self)\b' // 3: Python keyword
    r'|\b(VoiceoverScene|Scene|ThreeDScene|MathTex|Tex|Circle|Square|Dot|Arrow|Polygon|Axes|NumberPlane|ValueTracker|always_redraw|Create|FadeIn|Write|Transform|TransformMatchingTex|BLUE|YELLOW|GREEN|RED|DOWN|UP|LEFT|RIGHT)\b' // 4: Manim symbol
    r'|\b(voiceover|tracker|duration|play|wait|animate|next_to)\b' // 5: Voiceover/animation method
    r'|\b(\d+(?:\.\d+)?)\b', // 6: number
    multiLine: true,
  );

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final baseStyle = (style ?? const TextStyle()).copyWith(
      fontFamily: 'monospace',
      fontSize: 13.5,
      height: 1.48,
      color: ManimPalette.textPrimary,
    );

    final children = <InlineSpan>[];
    var currentIndex = 0;

    for (final match in _tokenPattern.allMatches(text)) {
      if (match.start > currentIndex) {
        children.add(
          TextSpan(
            text: text.substring(currentIndex, match.start),
            style: baseStyle,
          ),
        );
      }

      Color tokenColor = ManimPalette.textPrimary;
      FontWeight? weight;
      if (match.group(1) != null) {
        tokenColor = ManimPalette.textMuted;
      } else if (match.group(2) != null) {
        tokenColor = ManimPalette.gold;
      } else if (match.group(3) != null) {
        tokenColor = ManimPalette.coral;
        weight = FontWeight.w600;
      } else if (match.group(4) != null) {
        tokenColor = ManimPalette.cyan;
        weight = FontWeight.w600;
      } else if (match.group(5) != null) {
        tokenColor = ManimPalette.emerald;
        weight = FontWeight.w600;
      } else if (match.group(6) != null) {
        tokenColor = const Color(0xFFD2A8FF);
      }

      children.add(
        TextSpan(
          text: match.group(0),
          style: baseStyle.copyWith(color: tokenColor, fontWeight: weight),
        ),
      );
      currentIndex = match.end;
    }

    if (currentIndex < text.length) {
      children.add(
        TextSpan(text: text.substring(currentIndex), style: baseStyle),
      );
    }

    return TextSpan(style: baseStyle, children: children);
  }
}

class _SnippetItem {
  const _SnippetItem({
    required this.label,
    required this.insertText,
    required this.cursorBackOffset,
    this.isPrimary = false,
  });

  final String label;
  final String insertText;
  final int cursorBackOffset;
  final bool isPrimary;
}

const List<String> _autocompleteTokens = [
  'VoiceoverScene',
  'MathTex',
  'TransformMatchingTex',
  'Axes',
  'ValueTracker',
  'always_redraw',
  'tracker.duration',
];

const List<_SnippetItem> _symbolKeys = [
  _SnippetItem(label: 'Tab', insertText: '    ', cursorBackOffset: 0),
  _SnippetItem(label: '(', insertText: '()', cursorBackOffset: 1),
  _SnippetItem(label: ')', insertText: ')', cursorBackOffset: 0),
  _SnippetItem(label: '[', insertText: '[]', cursorBackOffset: 1),
  _SnippetItem(label: ']', insertText: ']', cursorBackOffset: 0),
  _SnippetItem(label: ':', insertText: ':', cursorBackOffset: 0),
  _SnippetItem(label: '=', insertText: ' = ', cursorBackOffset: 0),
  _SnippetItem(label: '_', insertText: '_', cursorBackOffset: 0),
  _SnippetItem(label: '"', insertText: '""', cursorBackOffset: 1),
];

const List<_SnippetItem> _manimSnippets = [
  _SnippetItem(
    label: 'self.play()',
    insertText: 'self.play(, run_time=tracker.duration)',
    cursorBackOffset: 28,
    isPrimary: true,
  ),
  _SnippetItem(
    label: 'with self.voiceover()',
    insertText:
        'with self.voiceover(text="Объяснение...") as tracker:\n            self.play()',
    cursorBackOffset: 1,
    isPrimary: true,
  ),
  _SnippetItem(
    label: 'MathTex(r"")',
    insertText: 'MathTex(r"")',
    cursorBackOffset: 2,
  ),
  _SnippetItem(
    label: '.animate',
    insertText: '.animate.',
    cursorBackOffset: 0,
  ),
];

/// Code editor tab body featuring line numbers, Manim autocomplete chips,
/// and the thumb-zone accessory bar above the soft keyboard.
class ManimCodeEditor extends StatelessWidget {
  const ManimCodeEditor({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final ManimSyntaxTextController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  void _insertAtCursor(String snippet, int backOffset) {
    HapticFeedback.selectionClick();
    final value = controller.value;
    final currentText = value.text;
    final selection = value.selection;

    final start = selection.isValid ? selection.start : currentText.length;
    final end = selection.isValid ? selection.end : currentText.length;
    final safeStart = start.clamp(0, currentText.length);
    final safeEnd = end.clamp(safeStart, currentText.length);

    final nextText = currentText.replaceRange(safeStart, safeEnd, snippet);
    final nextOffset = (safeStart + snippet.length - backOffset).clamp(
      0,
      nextText.length,
    );

    controller.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextOffset),
    );
    onChanged(nextText);
    focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Contextual Manim autocomplete strip
        Container(
          height: 36,
          decoration: const BoxDecoration(
            color: ManimPalette.bgCard,
            border: Border(
              bottom: BorderSide(color: ManimPalette.border, width: 0.7),
            ),
          ),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            itemCount: _autocompleteTokens.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              final token = _autocompleteTokens[index];
              return InkWell(
                onTap: () => _insertAtCursor(token, 0),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ManimPalette.bgElevated,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: ManimPalette.cyan.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    token,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: ManimPalette.cyan,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        // Scrollable code field with line-number gutter
        Expanded(
          child: Container(
            color: ManimPalette.bgDeep,
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final lineCount = '\n'.allMatches(value.text).length + 1;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        padding: const EdgeInsets.only(right: 8, top: 2),
                        alignment: Alignment.topRight,
                        child: Text(
                          List.generate(lineCount, (i) => '${i + 1}').join('\n'),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12.5,
                            height: 1.59,
                            color: ManimPalette.textMuted,
                          ),
                        ),
                      ),
                      const VerticalDivider(
                        width: 1,
                        thickness: 1,
                        color: ManimPalette.border,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: TextField(
                            key: const Key('manim_code_textfield'),
                            controller: controller,
                            focusNode: focusNode,
                            onChanged: onChanged,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.newline,
                            autocorrect: false,
                            enableSuggestions: false,
                            cursorColor: ManimPalette.cyan,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13.5,
                              height: 1.48,
                              color: ManimPalette.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              filled: false,
                              contentPadding: EdgeInsets.only(top: 2, bottom: 24),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),

        // Custom keyboard Accessory Bar (Thumb Zone)
        ManimAccessoryBar(onInsert: _insertAtCursor),
      ],
    );
  }
}

class ManimAccessoryBar extends StatelessWidget {
  const ManimAccessoryBar({
    super.key,
    required this.onInsert,
  });

  final void Function(String insertText, int cursorBackOffset) onInsert;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: ManimPalette.bgCard,
        border: Border(
          top: BorderSide(color: ManimPalette.border),
          bottom: BorderSide(color: ManimPalette.border),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Quick Manim snippet chips
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              itemCount: _manimSnippets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final item = _manimSnippets[index];
                final accent = item.isPrimary
                    ? ManimPalette.emerald
                    : ManimPalette.gold;
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  backgroundColor: accent.withValues(alpha: 0.14),
                  side: BorderSide(color: accent.withValues(alpha: 0.4)),
                  label: Text(
                    item.label,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11.5,
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () =>
                      onInsert(item.insertText, item.cursorBackOffset),
                );
              },
            ),
          ),
          // Quick Python symbol keys
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 5),
              itemCount: _symbolKeys.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                final keyItem = _symbolKeys[index];
                return InkWell(
                  onTap: () =>
                      onInsert(keyItem.insertText, keyItem.cursorBackOffset),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ManimPalette.bgElevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: ManimPalette.border),
                    ),
                    child: Text(
                      keyItem.label,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: ManimPalette.textPrimary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
