import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../state/demo_store.dart';
import '../widgets/state_views.dart';
import 'society_admin_api.dart';

/// Issue #272: first-use guidance on creating and assigning societies, for HQ
/// and District Managers. Dismissed once per account on this phone.
class CreateSocietyGuide extends StatefulWidget {
  const CreateSocietyGuide({super.key, this.forDistrictManager = false});

  /// A District Manager is told the district they can create in, from the
  /// same options as the Create society form.
  final bool forDistrictManager;

  @override
  State<CreateSocietyGuide> createState() => _CreateSocietyGuideState();
}

class _CreateSocietyGuideState extends State<CreateSocietyGuide> {
  var _dismissed = false;
  Future<CreationOptions>? _options;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Only a DM still to see the guide needs the district, so a dismissed
    // guide never makes a request whose failure nothing would handle.
    final store = DemoScope.read(context);
    final user = store.user;
    if (widget.forDistrictManager &&
        user != null &&
        !store.createGuide.seen(user.id)) {
      _options ??= store.societyAdmin.fetchCreationOptions();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final user = store.user;
    if (_dismissed || user == null || store.createGuide.seen(user.id)) {
      return const SizedBox.shrink();
    }
    if (!widget.forDistrictManager) return _card(context, store, user.id, null);
    return FutureBuilder<CreationOptions>(
      future: _options,
      builder: (context, snapshot) {
        final districts = snapshot.data?.districts ?? const [];
        // Until the district is known, or if it cannot be, nothing shows.
        if (districts.isEmpty) return const SizedBox.shrink();
        return _card(context, store, user.id, districts.first.name);
      },
    );
  }

  Widget _card(
    BuildContext context,
    DemoStore store,
    String accountId,
    String? district,
  ) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: NoticeBanner(
        icon: Icons.add_business_outlined,
        title: l.guideCreateTitle,
        message: district == null
            ? l.guideCreateBodyHq
            : l.guideCreateBodyDm(district),
        action: TextButton(
          onPressed: () {
            store.createGuide.markSeen(accountId);
            setState(() => _dismissed = true);
          },
          child: Text(l.guideDismiss),
        ),
      ),
    );
  }
}
