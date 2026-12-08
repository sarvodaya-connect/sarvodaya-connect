import 'package:flutter/material.dart';

import '../incidents/incident_api.dart';
import '../incidents/incident_screens.dart';
import '../l10n/l10n.dart';
import '../society_record/activity_screens.dart';
import '../society_record/society_record_api.dart';
import '../society_record/society_record_screen.dart';
import '../state/demo_store.dart';
import '../widgets/state_views.dart';
import 'notification_destination.dart';

enum _Problem { noAccess, gone, offline, error }

/// Issue #277: opens what a notification links to, after checking that the
/// reader can still open it. The record is asked for from the API as the
/// signed-in user, so their current role, societies and temporary district
/// access decide; the link itself grants nothing.
///
/// A record that is gone, or one the reader can no longer open, shows a
/// plain message with a way back to notifications. It never shows the
/// record's name or any of its details.
class NotificationOpenScreen extends StatefulWidget {
  const NotificationOpenScreen({super.key, required this.destination});

  final NotificationDestination destination;

  @override
  State<NotificationOpenScreen> createState() => _NotificationOpenScreenState();
}

class _NotificationOpenScreenState extends State<NotificationOpenScreen> {
  _Problem? _problem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  /// Loads the record once, only to learn whether it can be opened.
  Future<void> _check(DemoStore store) {
    final id = widget.destination.id;
    return switch (widget.destination.kind) {
      DestinationKind.activityReview => store.societyRecords.fetchActivity(id),
      DestinationKind.incident => store.incidents.detail(id),
      DestinationKind.societyWorkPlan ||
      DestinationKind.societyDocuments ||
      DestinationKind.society => store.societyRecords.fetchRecord(id),
    };
  }

  Widget _target() {
    final id = widget.destination.id;
    return switch (widget.destination.kind) {
      DestinationKind.activityReview => ActivityReviewScreen(activityId: id),
      DestinationKind.incident => IncidentScreen(incidentId: id),
      DestinationKind.societyWorkPlan => SocietyRecordScreen(
        societyId: id,
        initialTab: RecordTab.workPlan,
      ),
      DestinationKind.societyDocuments => SocietyRecordScreen(
        societyId: id,
        initialTab: RecordTab.documents,
      ),
      DestinationKind.society => SocietyRecordScreen(societyId: id),
    };
  }

  static _Problem _from({required int? status, required bool offline}) =>
      offline
      ? _Problem.offline
      : switch (status) {
          403 => _Problem.noAccess,
          404 => _Problem.gone,
          _ => _Problem.error,
        };

  Future<void> _open() async {
    setState(() => _problem = null);
    final navigator = Navigator.of(context);
    try {
      await _check(DemoScope.read(context));
      if (!mounted) return;
      // The record's own screen takes this one's place, so Back returns to
      // the notifications list.
      await navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => _target()),
      );
    } on SocietyRecordException catch (error) {
      if (mounted) {
        setState(
          () => _problem = _from(status: error.status, offline: error.offline),
        );
      }
    } on IncidentException catch (error) {
      if (mounted) {
        setState(
          () => _problem = _from(status: error.status, offline: error.offline),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _problem = _Problem.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final problem = _problem;
    void back() => Navigator.of(context).pop();
    return Scaffold(
      appBar: AppBar(),
      body: switch (problem) {
        null => Center(
          child: Semantics(
            label: l.ntfOpening,
            child: const CircularProgressIndicator(),
          ),
        ),
        _Problem.noAccess => StateMessage(
          icon: Icons.lock_outline,
          tone: StateTone.noAccess,
          isAlert: true,
          title: l.ntfNoAccessTitle,
          message: l.ntfNoAccessBody,
          primaryLabel: l.ntfBack,
          onPrimary: back,
        ),
        _Problem.gone => StateMessage(
          icon: Icons.search_off,
          isAlert: true,
          title: l.ntfGoneTitle,
          message: l.ntfGoneBody,
          primaryLabel: l.ntfBack,
          onPrimary: back,
        ),
        _Problem.offline => StateMessage(
          icon: Icons.cloud_off_outlined,
          tone: StateTone.offline,
          isAlert: true,
          title: l.ntfOfflineTitle,
          message: l.ntfOfflineBody,
          primaryLabel: l.commonTryAgain,
          onPrimary: _open,
          secondaryLabel: l.ntfBack,
          onSecondary: back,
        ),
        _Problem.error => StateMessage(
          icon: Icons.error_outline,
          tone: StateTone.error,
          isAlert: true,
          title: l.ntfErrorTitle,
          message: l.ntfErrorBody,
          primaryLabel: l.commonTryAgain,
          onPrimary: _open,
          secondaryLabel: l.ntfBack,
          onSecondary: back,
        ),
      },
    );
  }
}
