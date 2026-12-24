import 'dart:ui' show SemanticsInputType, SemanticsValidationResult;

import 'package:material_ui/material_ui.dart';
import 'package:regula/ui/theme/regula_colors.dart';
import 'package:regula/ui/theme/regula_metrics.dart';
import 'package:regula/ui/theme/regula_text.dart';

/// A text field with its name above and the error below.
class RegulaTextField extends StatelessWidget {
  const RegulaTextField({
    required this.label,
    required this.controller,
    this.hint,
    this.errorText,
    this.obscureText = false,
    this.multiline = false,
    this.codeWord = false,
    this.onSubmitted,
    this.roomBelow = 0,
    super.key,
  }) : _search = false,
       assert(!(obscureText && multiline)),
       assert(!(codeWord && multiline));

  /// A search field. [label] shows inside while the field is empty and stays
  /// its screen reader name.
  const RegulaTextField.search({
    required this.label,
    required this.controller,
    super.key,
  }) : _search = true,
       hint = null,
       errorText = null,
       obscureText = false,
       multiline = false,
       codeWord = false,
       onSubmitted = null,
       roomBelow = 0;

  final String label;
  final TextEditingController controller;
  final String? hint;

  /// What went wrong. Null when the text is fine.
  final String? errorText;

  /// Hides the text, for passwords.
  final bool obscureText;

  /// Starts with two lines and grows with the text.
  final bool multiline;

  /// The text has to match a given word. The keyboard starts with capitals and
  /// neither corrects nor suggests anything.
  final bool codeWord;

  /// The done key of the keyboard. Without it the key goes to the next field or
  /// closes the keyboard.
  final VoidCallback? onSubmitted;

  /// Height that stays in view between this field and the keyboard, for a
  /// button below it.
  final double roomBelow;

  final bool _search;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final errorText = this.errorText;
    final hasError = errorText != null;

    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(
        multiline ? RegulaRadius.option : RegulaRadius.button,
      ),
      borderSide: BorderSide(color: color, width: width),
      // The gap would be added to the content padding.
      gapPadding: 0,
    );
    final hintStyle = RegulaText.body.copyWith(color: colors.sub);
    final style = multiline || _search
        ? RegulaText.body
        : RegulaText.section.copyWith(
            fontWeight: FontWeight.w500,
            color: colors.ink,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: RegulaSpace.x8,
      children: [
        // The field itself carries the name.
        if (!_search)
          ExcludeSemantics(
            child: Text(
              label,
              // The note names its card in `Log`, so it is as large as a card
              // heading.
              style:
                  (multiline
                          ? RegulaText.button
                          : RegulaText.body.copyWith(
                              fontWeight: FontWeight.w600,
                            ))
                      .copyWith(color: colors.ink),
            ),
          ),
        MergeSemantics(
          child: Semantics(
            label: label,
            inputType: _search ? SemanticsInputType.search : null,
            validationResult: hasError
                ? SemanticsValidationResult.invalid
                : SemanticsValidationResult.none,
            child: TextField(
              controller: controller,
              textInputAction: _search ? TextInputAction.search : null,
              onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
              obscureText: obscureText,
              // No password manager is offered a password.
              autofillHints: obscureText ? null : const [],
              autocorrect: !obscureText && !codeWord,
              enableSuggestions: !obscureText && !codeWord,
              textCapitalization: codeWord
                  ? TextCapitalization.characters
                  : TextCapitalization.none,
              // Keeps notes about health out of the keyboard's dictionary.
              // Android only, iOS has no such setting.
              enableIMEPersonalizedLearning: false,
              minLines: multiline ? 2 : null,
              maxLines: multiline ? null : 1,
              // Above the keyboard the line below the cursor stays in view.
              scrollPadding: multiline
                  ? const EdgeInsets.fromLTRB(20, 20, 20, 72)
                  : EdgeInsets.fromLTRB(20, 20, 20, 20 + roomBelow),
              style: style.copyWith(color: colors.ink),
              decoration: InputDecoration(
                hintText: hint,
                hint: _search
                    ? ExcludeSemantics(child: Text(label, style: hintStyle))
                    : null,
                hintStyle: hintStyle,
                hintMaxLines: 10,
                filled: true,
                fillColor: colors.card,
                isDense: true,
                constraints: multiline
                    ? null
                    : BoxConstraints(minHeight: _search ? 50 : 54),
                contentPadding: EdgeInsets.symmetric(
                  // The border takes room in the design.
                  horizontal:
                      (multiline ? RegulaSpace.x12 : RegulaSpace.x16) + 1.5,
                  vertical: multiline
                      ? RegulaSpace.x12
                      : (_search ? 13.8 : 14.4),
                ),
                enabledBorder: hasError
                    ? border(colors.blood, 2)
                    : border(colors.line, 1.5),
                focusedBorder: border(hasError ? colors.blood : colors.ink, 2),
              ),
            ),
          ),
        ),
        if (hasError)
          Semantics(
            liveRegion: true,
            child: Text(
              errorText,
              style: RegulaText.bodySmall.copyWith(color: colors.blood),
            ),
          ),
      ],
    );
  }
}
