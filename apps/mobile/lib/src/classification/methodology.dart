/// Social Impact Tracking Methodology v1.1, page 2: one icon and colour for
/// each development dimension and Sarvodaya sector, and the numbered UN SDG
/// badges. Colours are sampled from the PDF. The same table is in
/// docs/methodology-icons.md for the dashboard, so each category looks the
/// same on mobile and web.
library;

import 'package:flutter/material.dart';

import '../l10n/activity_l10n.dart';
import '../l10n/l10n.dart';
import '../society_record/sdg_widgets.dart' show sdgColour;
import '../society_record/society_record_models.dart';
import '../theme/app_theme.dart';

class MethodologyStyle {
  const MethodologyStyle(this.icon, this.colour);
  final IconData icon;
  final Color colour;

  /// The colour for text on white: darker where the icon colour is light.
  Color get text => Color.lerp(colour, AppColors.ink, 0.28)!;
}

/// SOCIAL, ECONOMIC and GOVERNANCE.
const dimensionStyles = <String, MethodologyStyle>{
  'SOCIAL': MethodologyStyle(Icons.people_alt_outlined, Color(0xFF3B7AA1)),
  'ECONOMIC': MethodologyStyle(
    Icons.insert_chart_outlined_rounded,
    Color(0xFFC58117),
  ),
  'GOVERNANCE': MethodologyStyle(
    Icons.account_balance_outlined,
    Color(0xFF6E55A0),
  ),
};

/// The ten sectors, by API code, in the methodology's order.
const sectorStyles = <String, MethodologyStyle>{
  'COMMUNITY_EDUCATION': MethodologyStyle(
    Icons.menu_book_rounded,
    Color(0xFF3580BD),
  ),
  'CHILD_WELLBEING': MethodologyStyle(
    Icons.accessibility_new_rounded,
    Color(0xFFE18D27),
  ),
  'CULTURE': MethodologyStyle(Icons.music_note_rounded, Color(0xFFBF4782)),
  'ECONOMY': MethodologyStyle(Icons.toll_rounded, Color(0xFF388D61)),
  'GOVERNANCE': MethodologyStyle(Icons.balance_rounded, Color(0xFF5F4F9D)),
  'HEALTH_AND_NUTRITION': MethodologyStyle(
    Icons.monitor_heart_outlined,
    Color(0xFFCD4E38),
  ),
  'HOUSING_AND_INFRASTRUCTURE': MethodologyStyle(
    Icons.house_outlined,
    Color(0xFF5C687B),
  ),
  'SPIRITUAL_DEVELOPMENT': MethodologyStyle(
    Icons.spa_outlined,
    Color(0xFFC48B28),
  ),
  'AGRICULTURE': MethodologyStyle(Icons.eco_outlined, Color(0xFF6B9D35)),
  'ENVIRONMENT': MethodologyStyle(Icons.park_outlined, Color(0xFF228B85)),
};

const _unknown = MethodologyStyle(Icons.category_outlined, AppColors.muted);

MethodologyStyle dimensionStyle(String? api) =>
    dimensionStyles[api] ?? _unknown;

MethodologyStyle sectorStyle(String? code) => sectorStyles[code] ?? _unknown;

/// A sector's API code from a code or from an older stored name
/// ("Community education"); null when the app does not know it.
String? sectorCodeOf(String value) {
  if (sectorStyles.containsKey(value)) return value;
  final index = sarvodayaSectors.indexOf(value);
  return index < 0 ? null : sectorCodes[index];
}

/// A sector's code, or the recorded text as it is when the app does not
/// know it (an older free-text sector): shown with the generic icon, never
/// dropped.
String _sectorKey(String value) => sectorCodeOf(value) ?? value;

/// What an activity is classified as, for showing. The first sector and SDG
/// are primary only when the methodology says so: a catalogue activity's
/// first applied entry, or the only one. Otherwise none is marked primary.
class ShownClassification {
  const ShownClassification({
    this.dimension,
    this.sectors = const [],
    this.sdgs = const [],
    this.primarySector,
    this.primarySdg,
  });

  /// From an activity: the SPC's final classification once approved,
  /// otherwise what the catalogue applied, otherwise the older single sector.
  factory ShownClassification.of(WorkPlanActivity activity) => _resolve(
    catalogueRef: activity.catalogueRef,
    dimension: activity.dimension?.api,
    sectors: [
      for (final code
          in activity.categories.isNotEmpty
              ? activity.categories
              : activity.appliedCategories.isNotEmpty
              ? activity.appliedCategories
              : [?activity.sector])
        _sectorKey(code),
    ],
    sdgs: activity.sdgs.isNotEmpty ? activity.sdgs : activity.appliedSdgs,
  );

  /// From a queue row (M50).
  factory ShownClassification.ofQueueItem(ActivityQueueItem item) => _resolve(
    catalogueRef: item.catalogueRef,
    dimension: item.dimension,
    sectors: [for (final code in item.categories) _sectorKey(code)],
    sdgs: item.sdgs,
  );

  static ShownClassification _resolve({
    required String? catalogueRef,
    required String? dimension,
    required List<String> sectors,
    required List<int> sdgs,
  }) {
    final entry = catalogueActivity(catalogueRef);
    final allSectors = {...?entry?.sectors, ...sectors}.toList();
    final allSdgs = {...?entry?.sdgs, ...sdgs}.toList();
    String? primarySector = entry?.sectors.firstOrNull;
    int? primarySdg = entry?.sdgs.firstOrNull;
    if (entry == null && allSectors.length == 1) primarySector = allSectors[0];
    if (entry == null && allSdgs.length == 1) primarySdg = allSdgs[0];
    return ShownClassification(
      dimension: dimension ?? entry?.dimension,
      sectors: allSectors,
      sdgs: allSdgs,
      primarySector: primarySector,
      primarySdg: primarySdg,
    );
  }

  final String? dimension;
  final List<String> sectors;
  final List<int> sdgs;
  final String? primarySector;
  final int? primarySdg;

  bool get isEmpty => dimension == null && sectors.isEmpty && sdgs.isEmpty;
  List<String> get secondarySectors => [
    for (final s in sectors)
      if (s != primarySector) s,
  ];
  List<int> get secondarySdgs => [
    for (final s in sdgs)
      if (s != primarySdg) s,
  ];
}

/// The round coloured icon used for dimensions and sectors.
class MethodologyIcon extends StatelessWidget {
  const MethodologyIcon(this.style, {super.key, this.size = 28});

  final MethodologyStyle style;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: style.colour, shape: BoxShape.circle),
      child: Icon(style.icon, size: size * 0.6, color: Colors.white),
    ),
  );
}

/// An icon with its label. [large] for a primary classification.
class MethodologyTag extends StatelessWidget {
  const MethodologyTag({
    super.key,
    required this.style,
    required this.label,
    this.large = true,
    this.colouredLabel = false,
  });

  final MethodologyStyle style;
  final String label;
  final bool large;

  /// Dimensions write their name in their colour, as in the methodology.
  final bool colouredLabel;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      MethodologyIcon(style, size: large ? 28 : 20),
      SizedBox(width: large ? 8 : 6),
      Flexible(
        child: Text(
          label,
          style: TextStyle(
            fontSize: large ? 13 : 12,
            height: 1.2,
            fontWeight: large ? FontWeight.w700 : FontWeight.w500,
            color: colouredLabel ? style.text : AppColors.ink,
          ),
        ),
      ),
    ],
  );
}

class DimensionTag extends StatelessWidget {
  const DimensionTag(this.dimension, {super.key, this.large = true});

  /// SOCIAL, ECONOMIC or GOVERNANCE.
  final String dimension;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final value = ActivityDimension.fromApi(dimension);
    return MethodologyTag(
      key: ValueKey('dimension.$dimension'),
      style: dimensionStyle(dimension),
      label: value == null ? dimension : context.l10n.dimension(value),
      large: large,
      colouredLabel: true,
    );
  }
}

class SectorTag extends StatelessWidget {
  const SectorTag(this.code, {super.key, this.large = true});

  final String code;
  final bool large;

  @override
  Widget build(BuildContext context) => MethodologyTag(
    key: ValueKey('sector.$code'),
    style: sectorStyle(code),
    label: context.l10n.sectorCode(code),
    large: large,
  );
}

/// The numbered SDG badge in its official colour, with the goal's name. The
/// primary goal is a larger square with "SDG" above the number.
class SdgBadge extends StatelessWidget {
  const SdgBadge(this.sdg, {super.key, this.primary = false});

  final int sdg;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final size = primary ? 40.0 : 24.0;
    return Semantics(
      label: l.sdgLabel(sdg),
      excludeSemantics: true,
      child: Row(
        key: ValueKey('sdg.$sdg${primary ? '.primary' : ''}'),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sdgColour(sdg),
              borderRadius: BorderRadius.circular(primary ? 5 : 4),
            ),
            // The number shrinks to fit at larger text sizes.
            padding: const EdgeInsets.all(2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (primary)
                    const Text(
                      'SDG',
                      style: TextStyle(
                        fontSize: 7,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  Text(
                    '$sdg',
                    style: TextStyle(
                      fontSize: primary ? 18 : 12,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(width: primary ? 8 : 6),
          Flexible(
            child: Text(
              l.sdg(sdg),
              style: TextStyle(
                fontSize: primary ? 13 : 12,
                height: 1.2,
                fontWeight: primary ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// An activity's classification as in the methodology's activity mapping:
/// the dimension and primary sector large, other sectors small, then the
/// primary SDG large and the others small. Labelled, so primary and secondary
/// read differently to screen readers too.
class ClassificationSummary extends StatelessWidget {
  const ClassificationSummary(this.classification, {super.key});

  final ShownClassification classification;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = classification;
    final primarySector = c.primarySector;
    final primarySdg = c.primarySdg;
    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(spacing: 12, runSpacing: 8, children: children),
        ],
      ),
    );
    return Column(
      key: const ValueKey('classification.summary'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.dimension != null)
          group(l.actFieldDimension, [DimensionTag(c.dimension!)]),
        if (primarySector != null)
          group(l.classPrimarySector, [SectorTag(primarySector)]),
        if (c.secondarySectors.isNotEmpty)
          group(
            primarySector == null ? l.actFieldSector : l.classSecondarySectors,
            [
              for (final code in c.secondarySectors)
                SectorTag(code, large: primarySector == null),
            ],
          ),
        if (primarySdg != null)
          group(l.classPrimarySdg, [SdgBadge(primarySdg, primary: true)]),
        if (c.secondarySdgs.isNotEmpty)
          group(primarySdg == null ? l.actSdgs : l.classSecondarySdgs, [
            for (final sdg in c.secondarySdgs) SdgBadge(sdg),
          ]),
      ],
    );
  }
}

/// One line for lists: the dimension and primary sector icons, then the SDG
/// numbers, so rows can be told apart at a glance.
class ClassificationStrip extends StatelessWidget {
  const ClassificationStrip(
    this.classification, {
    super.key,
    this.sdgNames = false,
  });

  final ShownClassification classification;

  /// The goals with their names, where the list has room (approved rows).
  final bool sdgNames;

  @override
  Widget build(BuildContext context) {
    final c = classification;
    final sector = c.primarySector ?? c.sectors.firstOrNull;
    return Wrap(
      key: const ValueKey('classification.strip'),
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (c.dimension != null) DimensionTag(c.dimension!, large: false),
        if (sector != null) SectorTag(sector, large: false),
        for (final sdg in c.sdgs)
          sdgNames
              ? SdgBadge(sdg)
              : _SdgNumber(sdg, primary: sdg == c.primarySdg),
      ],
    );
  }
}

class _SdgNumber extends StatelessWidget {
  const _SdgNumber(this.sdg, {required this.primary});

  final int sdg;
  final bool primary;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.sdgLabel(sdg),
    excludeSemantics: true,
    child: Container(
      key: ValueKey('sdgNumber.$sdg'),
      width: primary ? 26 : 22,
      height: primary ? 26 : 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: sdgColour(sdg),
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsets.all(2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '$sdg',
          style: TextStyle(
            fontSize: primary ? 13 : 11,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    ),
  );
}
