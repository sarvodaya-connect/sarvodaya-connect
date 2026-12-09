import 'package:flutter/material.dart';

import '../motion/app_motion.dart';
import '../theme/app_theme.dart';

/// One Society Officer bottom-bar tab: an icon, a label of at most two words
/// and its own colour.
class OfficerNavItem {
  const OfficerNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.colour,
    this.alert = false,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final Color colour;

  /// Disaster: always a red button, as in the V5 bar, so it stands out.
  final bool alert;
}

/// The Society Officer's six-tab bar. The selected tab gets a filled pill in
/// its colour and a bold label; [selectedIndex] is null while Society
/// Overview (which has no tab) is showing. Labels may take two lines and
/// keep readable at larger text sizes on small phones.
class OfficerNavBar extends StatelessWidget {
  const OfficerNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<OfficerNavItem> items;
  final int? selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    // Six labels share the width: grow with the text setting up to a point.
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: 1, maxScaleFactor: 1.3);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.headerLine)),
      ),
      child: SafeArea(
        top: false,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 6, 2, 4),
            child: LayoutBuilder(
              builder: (context, box) {
                // One label size for all six, so no tab looks smaller.
                final size = _labelSize(
                  context,
                  box.maxWidth / items.length - 4,
                );
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (index, item) in items.indexed)
                      Expanded(
                        child: _Tab(
                          item: item,
                          labelSize: size,
                          selected: index == selectedIndex,
                          onTap: () => onSelected(index),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// The largest label size, up to 10.5, at which every label fits its tab
  /// on one line or, split at its first space, on two.
  double _labelSize(BuildContext context, double width) {
    const base = 10.5;
    var factor = 1.0;
    for (final item in items) {
      final full = _width(context, item.label, base);
      if (full <= width) continue;
      final space = item.label.indexOf(' ');
      final lines = space == -1
          ? [item.label]
          : [item.label.substring(0, space), item.label.substring(space + 1)];
      for (final line in lines) {
        final w = _width(context, line, base);
        if (w > width) factor = factor < width / w ? factor : width / w;
      }
    }
    return base * factor;
  }

  static double _width(BuildContext context, String text, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        // Measured in the app's own font, as the label is drawn.
        style: DefaultTextStyle.of(context).style
            .copyWith(fontSize: size, fontWeight: FontWeight.w800),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.labelSize,
    required this.selected,
    required this.onTap,
  });

  final OfficerNavItem item;
  final double labelSize;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colour = item.colour;
    final Color pill;
    final Color iconColour;
    if (item.alert) {
      pill = selected ? const Color(0xFF8E2219) : colour;
      iconColour = Colors.white;
    } else {
      pill = selected ? colour : Colors.transparent;
      iconColour = selected ? Colors.white : colour;
    }
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      // The InkWell's own semantics are excluded, so the tap goes here.
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: item.label,
        excludeFromSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedContainer(
                    duration: AppMotion.duration(context, AppMotion.state),
                    width: 44,
                    height: 28,
                    decoration: BoxDecoration(
                      color: pill,
                      borderRadius: BorderRadius.circular(item.alert ? 9 : 14),
                      border: selected && item.alert
                          ? Border.all(color: AppColors.ink, width: 1.5)
                          : null,
                    ),
                    child: Icon(
                      selected ? item.selectedIcon : item.icon,
                      size: 19,
                      color: iconColour,
                    ),
                  ),
                  const SizedBox(height: 3),
                  _Label(
                    item.label,
                    style: TextStyle(
                      fontSize: labelSize,
                      height: 1.15,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? colour : AppColors.inkSoft,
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

/// A tab label on one line, or two when it does not fit ("Economic /
/// Profile"). A word wider than the tab shrinks a little instead of being
/// cut off, so every label stays whole on small phones and at larger text.
class _Label extends StatelessWidget {
  const _Label(this.text, {required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      final space = text.indexOf(' ');
      final lines = width <= box.maxWidth || space == -1
          ? [text]
          : [text.substring(0, space), text.substring(space + 1)];
      return Column(
        children: [
          for (final line in lines)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(line, maxLines: 1, style: style),
            ),
        ],
      );
    },
  );
}
