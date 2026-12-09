import 'package:flutter/material.dart';

/// The membership groups' colours and icons, shared by the monthly form, its
/// chart and the Members card so a group looks the same everywhere.
///
/// Sarvodaya's approved scheme: Male dark blue, Male 0–17 light blue, Female
/// dark pink, Female 0–17 light pink. Each group also has its own icon
/// (man, boy, woman, girl), so the groups can be told apart without colour.
abstract final class MembershipPalette {
  static const male = Color(0xFF1E4E8C);
  static const maleYoung = Color(0xFF8EC3EE);
  static const female = Color(0xFFB0245E);
  static const femaleYoung = Color(0xFFF5AFCB);

  /// Members aged 0–17 of either gender, on the Members card.
  static const young = Color(0xFF6A4C9C);

  static const maleIcon = Icons.man;
  static const maleYoungIcon = Icons.boy;
  static const femaleIcon = Icons.woman;
  static const femaleYoungIcon = Icons.girl;
  static const youngIcon = Icons.child_care;

  /// A readable icon colour on top of [background]: white on the dark
  /// colours, the dark sibling on the light ones.
  static Color onColor(Color background) {
    if (background == maleYoung) return male;
    if (background == femaleYoung) return female;
    return Colors.white;
  }
}

/// A filled circle in the group's colour with the group's icon.
class MembershipBadge extends StatelessWidget {
  const MembershipBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 22,
  });

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(
        icon,
        size: size * 0.72,
        color: MembershipPalette.onColor(color),
      ),
    ),
  );
}
