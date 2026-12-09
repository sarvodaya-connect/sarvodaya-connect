import 'package:flutter/widgets.dart';

import '../models/user.dart';
import '../state/demo_store.dart';

/// Whether the signed-in person is a Society Officer. The Society Officer's
/// screen changes approved by Sarvodaya (Members, monthly membership, work
/// plan) apply only to them; other roles keep the screens as they were.
bool isSocietyOfficerView(BuildContext context) =>
    DemoScope.of(context).user?.roles.contains(UserRole.societyOfficer) ??
    false;
