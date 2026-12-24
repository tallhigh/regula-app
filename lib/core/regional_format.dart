import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;

/// Formats dates and numbers in the app language, with the device region.
///
/// Days are passed as year, month and day. There is no time zone anywhere, so
/// a day can never move to its neighbour.
class RegionalFormat {
  /// [firstDayOfWeek] is the choice of the user, null to follow the region.
  factory RegionalFormat({
    required Locale language,
    String? region,
    int? firstDayOfWeek,
  }) {
    // Loads the date symbols that ship with Flutter. Runs synchronously and
    // only once.
    unawaited(GlobalMaterialLocalizations.delegate.load(const Locale('en')));
    return RegionalFormat._(
      _intlLocale(language, region),
      region,
      firstDayOfWeek,
    );
  }

  RegionalFormat._(this.intlLocale, this._region, this._chosenFirstDay);

  /// The `intl` locale in use, for example `en_GB`.
  final String intlLocale;

  final String? _region;
  final int? _chosenFirstDay;

  /// For example `Mar 9, 2026`.
  String date(int year, int month, int day) =>
      DateFormat.yMMMd(intlLocale).format(DateTime.utc(year, month, day));

  /// For example `March 9, 2026`.
  String dateLong(int year, int month, int day) =>
      DateFormat.yMMMMd(intlLocale).format(DateTime.utc(year, month, day));

  /// For example `Mar 9`.
  String dayMonth(int month, int day) =>
      // A leap year, so that February 29 stays February 29.
      DateFormat.MMMd(intlLocale).format(DateTime.utc(2024, month, day));

  /// For example `March 9`.
  String dayMonthLong(int month, int day) =>
      DateFormat.MMMMd(intlLocale).format(DateTime.utc(2024, month, day));

  /// For example `Monday, March 9`.
  String weekdayDayMonth(int year, int month, int day) =>
      DateFormat.MMMMEEEEd(intlLocale).format(DateTime.utc(year, month, day));

  /// For example `Monday, March 9, 2026`.
  String weekdayDate(int year, int month, int day) =>
      DateFormat.yMMMMEEEEd(intlLocale).format(DateTime.utc(year, month, day));

  /// For example `March 2026`.
  String monthYear(int year, int month) =>
      DateFormat.yMMMM(intlLocale).format(DateTime.utc(year, month));

  /// For example `1,234.5`.
  String number(num value) =>
      NumberFormat.decimalPattern(intlLocale).format(value);

  /// For example `Monday`. [weekday] goes from [DateTime.monday] to
  /// [DateTime.sunday].
  String weekday(int weekday) =>
      // January 1, 2024 was a Monday.
      DateFormat('cccc', intlLocale).format(DateTime.utc(2024, 1, weekday));

  /// [DateTime.monday] to [DateTime.sunday].
  int get firstDayOfWeek => _chosenFirstDay ?? regionFirstDayOfWeek;

  /// The same without the choice of the user.
  int get regionFirstDayOfWeek {
    final region = _region;
    if (region == null) {
      // `intl` counts from Monday = 0.
      return DateFormat(null, intlLocale).dateSymbols.FIRSTDAYOFWEEK + 1;
    }
    if (_sundayFirst.contains(region)) return DateTime.sunday;
    if (_saturdayFirst.contains(region)) return DateTime.saturday;
    if (region == 'MV') return DateTime.friday;
    return DateTime.monday;
  }

  /// The most exact locale that has both date and number data. Messages from
  /// the ARB files only know the language, so for Arabic this also keeps the
  /// digits of [number] the same as theirs.
  static String _intlLocale(Locale language, String? region) {
    final code = language.languageCode;
    final territory = switch (language.scriptCode) {
      'Hant' when region != 'HK' => 'TW',
      'Hans' => null,
      _ => region,
    };
    final exact = '${code}_$territory';
    return DateFormat.localeExists(exact) && NumberFormat.localeExists(exact)
        ? exact
        : code;
  }

  // First day of the week by region, Unicode CLDR 48 `weekData`. `intl` only
  // knows it by language. Every region that is not listed starts on Monday.
  static const _sundayFirst = {
    'AG', 'AS', 'BD', 'BR', 'BS', 'BT', 'BW', 'BZ', 'CA', 'CO', 'DM', 'DO', //
    'ET', 'GT', 'GU', 'HK', 'HN', 'ID', 'IL', 'IN', 'IS', 'JM', 'JP', 'KE',
    'KH', 'KR', 'LA', 'MH', 'MM', 'MO', 'MT', 'MX', 'MZ', 'NI', 'NP', 'PA',
    'PE', 'PH', 'PK', 'PR', 'PT', 'PY', 'SA', 'SG', 'SV', 'TH', 'TT', 'TW',
    'UM', 'US', 'VE', 'VI', 'WS', 'YE', 'ZA', 'ZW',
  };
  static const _saturdayFirst = {
    'AF', 'BH', 'DJ', 'DZ', 'EG', 'IQ', 'IR', 'JO', 'KW', 'LY', 'OM', 'QA', //
    'SD', 'SY',
  };
}
