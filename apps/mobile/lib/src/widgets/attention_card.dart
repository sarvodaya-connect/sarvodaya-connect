import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../theme/app_theme.dart';

class AttentionCount {
  const AttentionCount({
    required this.key,
    required this.icon,
    required this.colour,
    required this.count,
    required this.label,
    this.onTap,
    this.selected = false,
  });

  final Key key;
  final IconData icon;
  final Color colour;
  final int count;
  final String label;

  /// Where the count leads; null when there is no screen for it on the phone.
  final VoidCallback? onTap;
  final bool selected;
}

/// Needs Your Attention (DM, DDM and HQ Home): the counts that need the
/// role, each a way straight to those societies; a calm line when none does.
class AttentionCard extends StatelessWidget {
  const AttentionCard({super.key, required this.items});

  final List<AttentionCount> items;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final open = [
      for (final item in items)
        if (item.count > 0) item,
    ];
    if (open.isEmpty) {
      return Container(
        key: const ValueKey('role.attention'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFE4EFE5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.task_alt_rounded, color: AppColors.leaf),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                l.roleAllClear,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.pine,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      key: const ValueKey('role.attention'),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.warningSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE8D28A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l.spcNeedsAttention,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: AppColors.warning,
            ),
          ),
          const SizedBox(height: 8),
          // Side by side when the labels fit; one per row on small phones
          // and at larger text, so no word is broken.
          LayoutBuilder(
            builder: (context, box) {
              // Room for each label beside its icon and arrow (the tile's
              // padding, 22 icon, 8 gap and 18 arrow), measured as drawn.
              final room =
                  (box.maxWidth - 8 * (open.length - 1)) / open.length - 66;
              final fits = open.every(
                (item) => attentionLabelWidth(context, item.label) <= room,
              );
              if (fits) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, item) in open.indexed) ...[
                        if (index > 0) const SizedBox(width: 8),
                        Expanded(child: AttentionTile(item)),
                      ],
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (index, item) in open.indexed) ...[
                    if (index > 0) const SizedBox(height: 8),
                    AttentionTile(item),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// How wide [text] is in an attention tile's label style.
double attentionLabelWidth(BuildContext context, String text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(AttentionTile.label),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

class AttentionTile extends StatelessWidget {
  const AttentionTile(this.item, {super.key});

  final AttentionCount item;

  static const label = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.ink,
  );

  @override
  Widget build(BuildContext context) => Semantics(
    button: item.onTap != null,
    selected: item.selected,
    child: Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: item.selected
              ? item.colour
              : item.colour.withValues(alpha: 0.35),
          width: item.selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: item.key,
        borderRadius: BorderRadius.circular(10),
        onTap: item.onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          child: Row(
            children: [
              Icon(item.icon, color: item.colour, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.number(item.count),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: item.colour,
                      ),
                    ),
                    Text(item.label, style: label),
                  ],
                ),
              ),
              if (item.onTap != null)
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.muted,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
