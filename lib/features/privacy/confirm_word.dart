import 'dart:ui';

import 'package:regula/core/locale_case.dart';

/// Whether [typed] is the [word] that confirms a deletion.
///
/// Capitals and spaces around it do not count. In Turkish the dot of the `i`
/// does not count either: a keyboard of another language has no `İ`, and in
/// capitals it can only write `SIL`.
bool isConfirmWord(String typed, String word, Locale locale) =>
    _plain(typed, locale) == _plain(word, locale);

String _plain(String text, Locale locale) =>
    text.trim().toLowerCaseIn(locale).replaceAll('ı', 'i');
