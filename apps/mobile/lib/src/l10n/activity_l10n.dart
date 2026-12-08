import 'package:intl/intl.dart';

import '../format.dart' as english;
import '../society_record/record_widgets.dart' as english;
import '../society_record/society_record_models.dart';
import 'l10n.dart';
import 'l10n_format.dart';

/// Activity and work plan wording in the chosen language (issue #108 phase
/// 5). Stored values such as the sector "Economy", the dimension or the
/// status stay as the API sends them; only what people read is translated.
/// Activity names, descriptions and the dates the Society Officer typed stay
/// as written. English keeps the exact text the app showed before.
extension ActivityL10n on AppLocalizations {
  bool get _english => localeName == 'en';

  /// A month in [pattern] ("MMMM" or "MMM"), or [fallback] in English.
  String _month(int month, String pattern, String fallback) {
    if (_english) return fallback;
    try {
      return DateFormat(pattern, localeName).format(DateTime(2000, month, 15));
    } catch (_) {
      // Month names are loaded with the app's localization delegates; a
      // screen pumped without them still gets a readable month.
      return fallback;
    }
  }

  /// "September", in the language's own month names.
  String monthName(int month) => _month(month, 'MMMM', monthNames[month - 1]);

  /// "Sep"
  String monthShort(int month) =>
      _month(month, 'MMM', monthNames[month - 1].substring(0, 3));

  /// "September 2027", in the language's own order.
  String monthYear(int month, int year) {
    if (_english) return '${monthNames[month - 1]} $year';
    try {
      return DateFormat.yMMMM(localeName).format(DateTime(year, month, 15));
    } catch (_) {
      return '${monthNames[month - 1]} $year';
    }
  }

  /// "12–14 Sep · September 2027". The dates label stays as typed.
  String activityWhen(WorkPlanActivity activity) {
    final month = monthYear(activity.month, activity.year);
    return activity.datesLabel == null
        ? month
        : '${activity.datesLabel} · $month';
  }

  /// A stored sector in the reader's language; one the app does not know
  /// stays as stored.
  String sector(String sector) => switch (sarvodayaSectors.indexOf(sector)) {
    0 => progSector1,
    1 => progSector2,
    2 => progSector3,
    3 => progSector4,
    4 => progSector5,
    5 => progSector6,
    6 => progSector7,
    7 => progSector8,
    8 => progSector9,
    9 => progSector10,
    _ => sector,
  };

  /// Issue #275: a sector code ("ENVIRONMENT") in the reader's language.
  String sectorCode(String code) {
    final index = sectorCodes.indexOf(code);
    return index < 0 ? code : sector(sarvodayaSectors[index]);
  }

  /// Issue #275: an activity's sectors for reading. The SPC's final list once
  /// approved, otherwise what the catalogue applied, otherwise the sector an
  /// older activity was recorded with.
  String? activitySectors(WorkPlanActivity activity) {
    final codes = activity.categories.isNotEmpty
        ? activity.categories
        : activity.appliedCategories;
    if (codes.isNotEmpty) return codes.map(sectorCode).join(', ');
    // An unknown older sector stays exactly as recorded.
    return activity.sector == null ? null : sector(activity.sector!);
  }

  /// "4 · Economy", for sector choices and summaries.
  String sectorOption(String stored) {
    final index = sarvodayaSectors.indexOf(stored);
    if (_english) return '${index + 1} · $stored';
    return index < 0 ? stored : '${index + 1} · ${sector(stored)}';
  }

  String dimension(ActivityDimension dimension) {
    if (_english) return dimension.label;
    return switch (dimension) {
      ActivityDimension.social => progDimSocial,
      ActivityDimension.economic => progDimEconomic,
      ActivityDimension.governance => progDimGovernance,
    };
  }

  /// A UN SDG's title in the reader's language.
  String sdg(int sdg) {
    if (_english) return sdgTitle(sdg);
    return switch (sdg) {
      1 => progSdg1,
      2 => progSdg2,
      3 => progSdg3,
      4 => progSdg4,
      5 => progSdg5,
      6 => progSdg6,
      7 => progSdg7,
      8 => progSdg8,
      9 => progSdg9,
      10 => progSdg10,
      11 => progSdg11,
      12 => progSdg12,
      13 => progSdg13,
      14 => progSdg14,
      15 => progSdg15,
      16 => progSdg16,
      17 => progSdg17,
      _ => sdgTitle(sdg),
    };
  }

  /// "SDG 4: Quality Education", what a screen reader hears. SDG and the
  /// goal's number stay as the UN writes them.
  String sdgLabel(int number, {bool selected = false}) {
    final label = 'SDG $number: ${sdg(number)}';
    return selected ? actSdgSelected(label) : label;
  }

  /// "LKR 55,000", with the language's digit grouping.
  String lkr(double value) {
    if (_english) return english.formatLkr(value);
    return 'LKR ${NumberFormat('#,##0.##', localeName).format(value)}';
  }

  /// "01 Oct 2026, 09:15"
  String dateTime(DateTime value) {
    if (_english) return english.formatDateTime(value);
    return '${date(value)}, ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
  }

  /// A count such as participants, in the language's digits, or "—".
  String countText(int? value) =>
      value == null ? '—' : (_english ? '$value' : number(value));
}
