import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../models/user.dart';

/// Lets the presenter show the offline, error, empty, location-permission and
/// conflicting-update states during the demo.
///
/// Opens only in a demonstration, wherever it is called from.
Future<void> showDemoOptions(BuildContext context) {
  if (!DemoScope.read(context).isDemo) return Future<void>.value();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final store = DemoScope.of(context);
      final l = context.l10n;
      return SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(
                  l.demoOptionsTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  l.demoOptionsBody,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
              if (store.user != null) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    l.demoPreviewRole,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                RadioGroup<UserRole>(
                  groupValue: store.activeRole,
                  onChanged: (value) {
                    if (value == null) return;
                    store.switchDemoRole(value);
                    Navigator.of(context).pop();
                  },
                  child: Column(
                    children: [
                      for (final role in UserRole.values)
                        RadioListTile<UserRole>(
                          value: role,
                          title: Text(
                            l.localeName == 'en'
                                ? role.label
                                : switch (role) {
                                    UserRole.societyOfficer =>
                                      l.recRoleSocietyOfficer,
                                    UserRole.deputyDistrictManager => l.roleDdm,
                                    UserRole.districtManager => l.roleDm,
                                    _ => role.label,
                                  },
                          ),
                          subtitle: Text(l.demoFictionalAccount),
                        ),
                    ],
                  ),
                ),
              ],
              SwitchListTile(
                title: Text(l.demoOfflineTitle),
                subtitle: Text(l.demoOfflineBody),
                value: store.offline,
                onChanged: (value) => store.setDemoOptions(offline: value),
              ),
              SwitchListTile(
                title: Text(l.demoLoadErrorTitle),
                subtitle: Text(l.demoLoadErrorBody),
                value: store.failLoads,
                onChanged: (value) => store.setDemoOptions(failLoads: value),
              ),
              SwitchListTile(
                title: Text(l.demoNoSubmissionsTitle),
                subtitle: Text(l.demoNoSubmissionsBody),
                value: store.emptyTracker,
                onChanged: (value) => store.setDemoOptions(emptyTracker: value),
              ),
              SwitchListTile(
                title: Text(l.demoNoRecordsTitle),
                subtitle: Text(l.demoNoRecordsBody),
                value: store.emptyRecords,
                onChanged: (value) => store.setDemoOptions(emptyRecords: value),
              ),
              SwitchListTile(
                title: Text(l.demoUploadTitle),
                subtitle: Text(l.demoUploadBody),
                value: store.failNextUpload,
                onChanged: (value) =>
                    store.setDemoOptions(failNextUpload: value),
              ),
              SwitchListTile(
                title: Text(l.demoSetupTitle),
                subtitle: Text(l.demoSetupBody),
                value: store.firstSignInSetup,
                onChanged: (value) =>
                    store.setDemoOptions(firstSignInSetup: value),
              ),
              SwitchListTile(
                title: Text(l.demoLocationTitle),
                subtitle: Text(l.demoLocationBody),
                value: store.locationPermissionDenied,
                onChanged: (value) =>
                    store.setDemoOptions(locationPermissionDenied: value),
              ),
              ListTile(
                leading: const Icon(Icons.sync_problem),
                title: Text(l.demoNewerRecordTitle),
                subtitle: Text(
                  store.recordVersion == 1
                      ? l.demoNewerRecordBody
                      : l.demoRecordVersion(l.number(store.recordVersion)),
                ),
                onTap: store.demoNewerRecord,
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.logout),
                title: Text(l.moreSignOut),
                onTap: () {
                  Navigator.of(context).pop();
                  store.signOut();
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}
