import 'dart:ui' show SemanticsValidationResult;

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
    super.key,
  }) : assert(!(obscureText && multiline));

  final String label;
  final TextEditingController controller;
  final String? hint;

  /// What went wrong. Null when the text is fine.
  final String? errorText;

  /// Hides the text, for passwords.
  final bool obscureText;

  /// Starts with two lines and grows with the text.
  final bool multiline;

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
    );
    final style = multiline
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
        ExcludeSemantics(
          child: Text(
            label,
            style: RegulaText.body.copyWith(
              fontWeight: FontWeight.w600,
              color: colors.ink,
            ),
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: label,
            validationResult: hasError
                ? SemanticsValidationResult.invalid
                : SemanticsValidationResult.none,
            child: TextField(
              controller: controller,
              obscureText: obscureText,
              autocorrect: !obscureText,
              enableSuggestions: !obscureText,
              // Keeps notes about health out of the keyboard's dictionary.
              // Android only, iOS has no such setting.
              enableIMEPersonalizedLearning: false,
              minLines: multiline ? 2 : null,
              maxLines: multiline ? null : 1,
              style: style.copyWith(color: colors.ink),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: RegulaText.body.copyWith(color: colors.sub),
                hintMaxLines: 10,
                filled: true,
                fillColor: colors.card,
                isDense: true,
                constraints: multiline
                    ? null
                    : const BoxConstraints(minHeight: 54),
                contentPadding: multiline
                    ? const EdgeInsets.all(RegulaSpace.x12)
                    : const EdgeInsets.symmetric(
                        horizontal: RegulaSpace.x16,
                        vertical: 14.4,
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
