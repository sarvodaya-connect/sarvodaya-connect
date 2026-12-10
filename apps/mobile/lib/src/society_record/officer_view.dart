import 'package:flutter/widgets.dart';

import '../models/user.dart';
import '../state/demo_store.dart';

/// Whether the signed-in person is a Society Officer. The Society Officer's
/// screen changes approved by Sarvodaya (Members, monthly membership, work
/// plan) apply only to them; other roles keep the screens as they were.
/// The Society Officer's visual style (coloured member figures, business
/// icons) is shared with the SPC, DDM and DM, whose screens follow it.
/// Behaviour that is the officer's own (no Edit, Families) still checks
/// [isSocietyOfficerView]. HQ keeps its own screens.
bool usesOfficerStyle(BuildContext context) {
  final role = context
      .dependOnInheritedWidgetOfExactType<DemoScope>()
      ?.notifier
      ?.user
      ?.primaryRole;
  return role != null && role != UserRole.hqAdmin;
}

/// False where there is no signed-in store above (a widget shown on its own).
bool isSocietyOfficerView(BuildContext context) =>
    context
        .dependOnInheritedWidgetOfExactType<DemoScope>()
        ?.notifier
        ?.user
        ?.roles
        .contains(UserRole.societyOfficer) ??
    false;
