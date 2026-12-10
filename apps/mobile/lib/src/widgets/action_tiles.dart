import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_theme.dart';

/// A white section with its heading and action tiles, as Society Officer
/// Home's "Manage Your Society".
class ActionSection extends StatelessWidget {
  const ActionSection({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.line),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

/// Action tiles, three to a row, or two when the labels need the room
/// (small phones, larger text).
class ActionGrid extends StatelessWidget {
  const ActionGrid({super.key, required this.actions});

  final List<ActionTile> actions;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final perRow = box.maxWidth / 3 >= 96 * scale ? 3 : 2;
      return Column(
        children: [
          for (var i = 0; i < actions.length; i += perRow) ...[
            if (i > 0) const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + perRow; j++) ...[
                    if (j > i) const SizedBox(width: 8),
                    Expanded(
                      child: j < actions.length
                          ? actions[j]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// An action: a coloured tile with a familiar icon and a short label.
/// Without [onTap] it is shown dimmed, for people who may not do it.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.colour,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Color colour;
  final VoidCallback? onTap;

  /// The main action (Add Activity, Review Activities) is filled, as in M05.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final background = filled
        ? colour
        : Color.alphaBlend(colour.withValues(alpha: 0.10), AppColors.surface);
    final foreground = filled ? Colors.white : colour;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: filled ? colour : colour.withValues(alpha: 0.35),
          ),
        ),
        child: MotionPress(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: filled
                          ? Colors.white.withValues(alpha: 0.18)
                          : AppColors.surface,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 20, color: foreground),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: filled ? Colors.white : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
