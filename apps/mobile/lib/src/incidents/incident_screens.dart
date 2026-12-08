import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';

import '../district_access/access_format.dart';
import '../society_record/society_record_models.dart' show PickedDocument;
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/count_field.dart';
import '../widgets/state_views.dart';
import 'assessment_queue.dart';
import 'assessment_queue_card.dart';
import 'incident_api.dart';
import 'incident_cache.dart';
import 'incident_format.dart';
import 'nearby_help_api.dart';

part 'nearby_help_screens.dart';

/// Tells the person the figures are fictional sample data (demo mode only).
class _SampleLabel extends StatelessWidget {
  const _SampleLabel();

  @override
  Widget build(BuildContext context) => DemoStore.demoMode
      ? Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            context.l10n.incidentSample,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
        )
      : const SizedBox.shrink();
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = 14});
  final Widget child;
  final double padding;

  // Material, so list tiles inside show their ink.
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.line),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(padding: EdgeInsets.all(padding), child: child),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.8,
        color: AppColors.muted,
      ),
    ),
  );
}

/// A status badge with a dot. Statuses are badges, never bars.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.tone});
  final String label;
  final ({Color background, Color foreground}) tone;

  static const blue = (
    background: Color(0xFFE6EEF8),
    foreground: Color(0xFF24476B),
  );
  static const amber = (
    background: AppColors.warningSoft,
    foreground: AppColors.warning,
  );
  static const green = (
    background: AppColors.bannerEditBg,
    foreground: AppColors.bannerEditText,
  );
  static const red = (
    background: AppColors.dangerSoft,
    foreground: AppColors.danger,
  );

  static StatusBadge helper(HelperStatus status) => StatusBadge(
    label: helperStatusLabels[status]!,
    tone: switch (status) {
      HelperStatus.assigned => blue,
      HelperStatus.inProgress => amber,
      HelperStatus.delivered => green,
    },
  );

  static StatusBadge action(AppLocalizations l, ActionState state) =>
      StatusBadge(
        label: switch (state) {
          ActionState.needed => l.incidentNeeded,
          ActionState.assigned => l.incidentAssigned,
          ActionState.inProgress => l.incidentInProgress,
          ActionState.delivered => l.incidentDone,
        },
        tone: switch (state) {
          ActionState.needed => red,
          ActionState.assigned => blue,
          ActionState.inProgress => amber,
          ActionState.delivered => green,
        },
      );

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      '● $label',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: tone.foreground,
      ),
    ),
  );
}

/// The red strip on incident screens: "INC-2026-09 · Floods — North Western · disaster record".
class _IncidentStrip extends StatelessWidget {
  const _IncidentStrip(this.incident);
  final IncidentSummary incident;

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.danger,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        const Icon(Icons.warning_amber_rounded, size: 16, color: Colors.white),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${incident.reference} · ${incident.title} · Disaster Record',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _TitledBar extends StatelessWidget implements PreferredSizeWidget {
  const _TitledBar({
    required this.title,
    this.subtitle,
    this.close = false,
    this.actions,
  });
  final String title;
  final String? subtitle;
  final bool close;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 8);

  @override
  Widget build(BuildContext context) => AppBar(
    leading: close
        ? IconButton(
            tooltip: context.l10n.commonClose,
            icon: const Icon(Icons.close),
            onPressed: () => Navigator.of(context).maybePop(),
          )
        : null,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        if (subtitle != null)
          Text(
            subtitle!,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400),
          ),
      ],
    ),
    actions: actions,
  );
}

/// V5 M40: the red card on the home screen while an incident is live.
class ActiveIncidentCard extends StatelessWidget {
  const ActiveIncidentCard({
    super.key,
    required this.incident,
    required this.now,
    required this.onStart,
    this.onOpen,
  });
  final IncidentSummary incident;
  final DateTime now;
  final VoidCallback? onStart;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final due = incident.assessmentsDueAt;
    final name = incident.openedByName ?? l.incidentUnknownOpener;
    final role = switch (incident.openedByRole) {
      'HQ_ADMIN' => l.incidentOpenerHq,
      'DISTRICT_MANAGER' => l.incidentOpenerDm,
      'DEPUTY_DISTRICT_MANAGER' => l.incidentOpenerDdm,
      'PROGRAMME_COORDINATOR' => l.incidentOpenerSpc,
      'SOCIETY_OFFICER' => l.recRoleSocietyOfficer,
      _ => null,
    };
    return Semantics(
      container: true,
      liveRegion: true,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.danger,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.incidentActive(incident.reference),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                        Text(
                          incident.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text.rich(
                          TextSpan(
                            text: l.incidentOpenedBy(
                              role == null ? name : '$name ($role)',
                              l.accessDateTime(incident.openedAt),
                            ),
                            children: [
                              if (due != null) ...[
                                const TextSpan(text: ' '),
                                ...styledSpans(
                                  l.incidentDue(
                                    styledSlot,
                                    l.accessTimeLeft(due, now),
                                  ),
                                  TextSpan(
                                    text: l.accessEndsAt(due),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (onStart != null) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size.fromHeight(44),
                  ),
                  onPressed: onStart,
                  icon: const Icon(Icons.checklist, size: 18),
                  label: Text(l.incidentStartAssessment),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _helpersLine(AppLocalizations l, ResponseAction action) {
  if (action.helpers.isEmpty) return l.incidentNoHelper;
  final names = action.helpers
      .map((helper) => helper.society.name)
      .reduce(l.incidentJoinHelpers);
  if (action.state == ActionState.delivered) {
    return l.incidentDeliveredBy(names);
  }
  final quantity = l.localeName == 'en'
      ? '${action.quantity}'
      : l.number(action.quantity);
  final total = action.state == ActionState.inProgress || action.unit.isEmpty
      ? quantity
      : '$quantity ${action.unit}';
  return l.incidentHelping(
    names,
    l.localeName == 'en' ? '${action.delivered}' : l.number(action.delivered),
    total,
  );
}

IconData _needIcon(String need) => switch (need) {
  'DRINKING_WATER' => Icons.water_drop_outlined,
  'DRY_RATIONS' => Icons.local_shipping_outlined,
  'TEMPORARY_SHELTER' => Icons.home_outlined,
  'VOLUNTEERS' => Icons.person_outline,
  'MEDICAL_HELP' => Icons.medical_services_outlined,
  _ => Icons.inventory_2_outlined,
};

/// One response action row (M40, M45): what, how much, who helps, and its badge.
class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.action, required this.subtitle});
  final ResponseAction action;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(_needIcon(action.need), size: 18, color: AppColors.inkSoft),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${action.title} · ${quantityLine(action.quantity, action.unit)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        StatusBadge.action(context.l10n, action.state),
      ],
    ),
  );
}

/// V5 M40 on the home screens: the live incident and what HQ has arranged.
/// Shows nothing when no incident covers the user's societies.
class IncidentHomeSection extends StatefulWidget {
  const IncidentHomeSection({super.key, this.societyId});

  /// The Society Officer's own society, for "Response actions for your society".
  final String? societyId;

  @override
  State<IncidentHomeSection> createState() => _IncidentHomeSectionState();
}

class _IncidentHomeSectionState extends State<IncidentHomeSection> {
  IncidentDetail? _detail;

  /// Only the newest load may update the screen, so a slow first load never
  /// replaces the refresh after a delivery.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool send = true}) async {
    final store = DemoScope.read(context);
    final api = store.incidents;
    final generation = ++_generation;
    if (send) _sendSavedThen(store, () => mounted ? _load(send: false) : null);
    try {
      // Issue #126: what loads here is saved for offline reading. A saved
      // copy is shown on the Incident tab, with its notice, not here.
      final active = await store.incidentCache.incidents(api);
      if (active.cached) return;
      final detail = active.value.isEmpty
          ? null
          : await store.incidentCache.incident(api, active.value.first.id);
      if (detail?.cached ?? false) return;
      if (mounted && generation == _generation) {
        setState(() => _detail = detail?.value);
      }
    } on IncidentException {
      // The home still works without the incident card; the Incident tab shows the error.
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    if (detail == null) {
      return PendingAssessmentsCard(onSent: () => _load(send: false));
    }
    final store = DemoScope.of(context);
    final mine = widget.societyId == null
        ? const <ResponseAction>[]
        : detail.forSociety(widget.societyId!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PendingAssessmentsCard(onSent: () => _load(send: false)),
        ActiveIncidentCard(
          incident: detail.incident,
          now: store.now,
          onOpen: () => openIncident(context, detail.incident.id),
          onStart: detail.canAssess
              ? () => startAssessment(
                  context,
                  detail,
                  societyId: widget.societyId,
                )
              : null,
        ),
        if (mine.isNotEmpty) ...[
          _SectionLabel(context.l10n.incidentYourActions),
          _Card(
            padding: 12,
            child: Column(
              children: [
                for (final (index, action) in mine.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  _ActionRow(
                    action: action,
                    subtitle: _helpersLine(context.l10n, action),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Issue #125: sends assessments saved on this phone when a disaster screen
/// opens or is refreshed. Problems are kept on each saved item and shown in
/// its card; they never stop the screen loading.
///
/// It runs alongside loading the screen, never before it: large photos or a
/// stalled upload must not keep anyone from the incident and its response
/// actions. When something was sent, [onSent] reloads the screen once so
/// its counts include it.
void _sendSavedThen(DemoStore store, void Function() onSent) {
  unawaited(
    store.assessments.sync().then(
      (result) {
        if (result.sent > 0) onSent();
      },
      onError: (Object error) {
        debugPrint('Saved assessments were not sent: $error');
      },
    ),
  );
}

/// Saved assessments stay in reach while the screen loads or cannot load,
/// for example offline: their state, Retry sending and Remove.
///
/// One scroll view holds both, so however many items are saved and however
/// large the text, every item, Retry sending and the loading or error content
/// below can be scrolled to. The content fills the space under the card as
/// before, and grows to its full height rather than scrolling on its own.
Widget _withSavedAssessments(Widget child, VoidCallback onSent) =>
    CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: PendingAssessmentsCard(onSent: onSent),
          ),
        ),
        SliverFillRemaining(hasScrollBody: false, child: child),
      ],
    );

Future<void> openIncident(BuildContext context, String id) => Navigator.of(
  context,
).push<void>(MaterialPageRoute(builder: (_) => IncidentScreen(incidentId: id)));

Future<bool?> startAssessment(
  BuildContext context,
  IncidentDetail detail, {
  String? societyId,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(
    builder: (_) => RapidAssessmentScreen(
      incident: detail.incident,
      societies: detail.assessableSocieties,
      initialSocietyId: societyId,
    ),
  ),
);

/// Issue #126: says the screen shows a saved copy, when it was saved, and
/// offers Try again.
class _SavedCopyNotice extends StatelessWidget {
  const _SavedCopyNotice({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: NoticeBanner(
        icon: Icons.cloud_off_outlined,
        tone: NoticeTone.warning,
        title: l.icSavedTitle,
        message: message,
        action: Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(l.commonTryAgain),
          ),
        ),
      ),
    );
  }
}

/// Issue #126: offline (or no answer) with nothing saved yet. Never shown as
/// "no incidents".
Widget _nothingSaved(
  BuildContext context, {
  required String title,
  required String message,
  required VoidCallback onRetry,
}) => StateMessage(
  icon: Icons.cloud_off_outlined,
  tone: StateTone.offline,
  isAlert: true,
  title: title,
  message: message,
  primaryLabel: context.l10n.commonTryAgain,
  onPrimary: onRetry,
);

/// The Incident tab: live incidents covering the user's societies, incident
/// notifications (M48n, in the app) and "Report an incident" (M48).
class IncidentsScreen extends StatefulWidget {
  const IncidentsScreen({super.key});

  @override
  State<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends State<IncidentsScreen> {
  List<IncidentSummary>? _incidents;
  List<IncidentNotification> _alerts = const [];
  String? _error;

  /// When the list shown was saved (issue #126). Null when it is fresh.
  DateTime? _savedAt;

  /// Offline or no answer, and nothing saved on this phone yet.
  bool _nothingSavedYet = false;

  /// Only the newest load may update the screen.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool send = true}) async {
    final store = DemoScope.read(context);
    final api = store.incidents;
    final generation = ++_generation;
    setState(() {
      _error = null;
      _nothingSavedYet = false;
    });
    if (send) _sendSavedThen(store, () => mounted ? _load(send: false) : null);
    try {
      final loaded = await store.incidentCache.incidents(api);
      // Notifications are not saved; a saved list shows none.
      final alerts = loaded.cached
          ? const <IncidentNotification>[]
          : await api.notifications().catchError(
              (_) => const <IncidentNotification>[],
            );
      if (mounted && generation == _generation) {
        setState(() {
          _incidents = loaded.value;
          _savedAt = loaded.savedAt;
          _alerts = alerts;
        });
      }
    } on IncidentException catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          if (canUseSavedCopy(error)) {
            _nothingSavedYet = true;
          } else {
            _error = error.message;
          }
        });
      }
    }
  }

  Future<void> _report() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ReportIncidentScreen()),
    );
    if (id != null && mounted) {
      await _load();
      if (mounted) await openIncident(context, id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final l = context.l10n;
    final incidents = _incidents;
    final savedAt = _savedAt;
    return Scaffold(
      appBar: _TitledBar(
        title: l.incidentListTitle,
        subtitle: l.incidentListSubtitle,
      ),
      body: _error != null
          ? _withSavedAssessments(
              StateMessage(
                icon: Icons.error_outline,
                tone: StateTone.error,
                isAlert: true,
                title: l.incidentListError,
                message: _error!,
                primaryLabel: l.commonTryAgain,
                onPrimary: _load,
              ),
              () => _load(send: false),
            )
          : _nothingSavedYet
          ? _withSavedAssessments(
              _nothingSaved(
                context,
                title: l.icNoSavedTitle,
                message: l.icNoSavedMessage,
                onRetry: _load,
              ),
              () => _load(send: false),
            )
          : incidents == null
          ? _withSavedAssessments(
              LoadingSkeleton(label: l.incidentListLoading),
              () => _load(send: false),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const _SampleLabel(),
                  if (savedAt != null)
                    _SavedCopyNotice(
                      message: l.icSavedListMessage(l.accessDateTime(savedAt)),
                      onRetry: _load,
                    ),
                  PendingAssessmentsCard(onSent: () => _load(send: false)),
                  if (incidents.isEmpty)
                    _Card(
                      child: Text(
                        l.incidentListEmpty,
                        style: const TextStyle(fontSize: 13, height: 1.4),
                      ),
                    ),
                  for (final incident in incidents) ...[
                    ActiveIncidentCard(
                      incident: incident,
                      now: store.now,
                      onOpen: () => openIncident(context, incident.id),
                      onStart: null,
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(
                        color: AppColors.bannerIncidentLine,
                      ),
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: _report,
                    icon: const Icon(Icons.add),
                    label: Text(l.incidentReportAction),
                  ),
                  if (_alerts.isNotEmpty) ...[
                    _SectionLabel(l.incidentNotifications),
                    for (final alert in _alerts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _Card(
                          padding: 12,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.warning_amber_rounded,
                                    size: 14,
                                    color: AppColors.muted,
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'Sarvodaya Connect',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: AppColors.muted,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    l.accessDateTime(alert.at),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                alert.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              if (alert.body.isNotEmpty)
                                Text(
                                  alert.body,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.inkBody,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    Text(
                      l.incidentNotificationAudience,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

/// V5 M49 (with the incident's own page behind it): who opened it, how many
/// societies sent assessments, the user's response actions, the situation
/// report and "Close incident".
class IncidentScreen extends StatefulWidget {
  const IncidentScreen({super.key, required this.incidentId});
  final String incidentId;

  @override
  State<IncidentScreen> createState() => _IncidentScreenState();
}

class _IncidentScreenState extends State<IncidentScreen> {
  IncidentDetail? _detail;
  String? _error;
  bool _closing = false;

  /// When the page shown was saved (issue #126). Null when it is fresh.
  DateTime? _savedAt;

  /// Offline or no answer, and this incident is not saved on this phone.
  bool _nothingSavedYet = false;

  /// Only the newest load may update the screen.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({bool send = true}) async {
    final generation = ++_generation;
    setState(() {
      _error = null;
      _nothingSavedYet = false;
    });
    final store = DemoScope.read(context);
    if (send) {
      _sendSavedThen(store, () => mounted ? _load(send: false) : null);
    }
    try {
      final loaded = await store.incidentCache.incident(
        store.incidents,
        widget.incidentId,
      );
      if (mounted && generation == _generation) {
        setState(() {
          _detail = loaded.value;
          _savedAt = loaded.savedAt;
        });
      }
    } on IncidentException catch (error) {
      if (mounted && generation == _generation) {
        setState(() {
          if (canUseSavedCopy(error)) {
            _nothingSavedYet = true;
          } else {
            _error = error.message;
          }
        });
      }
    }
  }

  Future<void> _close(IncidentDetail detail) async {
    final store = DemoScope.read(context);
    final user = store.user;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: const Text('Close This Incident?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Everyone covering the area is told it is closed. Your name and the time are recorded. You can\'t undo this from the phone.',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _Fact(
                      label: 'Closed by',
                      value: user?.displayName ?? 'You',
                    ),
                  ),
                  Expanded(
                    child: _Fact(
                      label: 'When',
                      value: 'Now · ${accessDateTime(store.now)}',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              minimumSize: const Size.fromHeight(46),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Close incident'),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep open'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _closing = true);
    try {
      await store.incidents.close(detail.incident.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Incident closed. Your name and the time are recorded.',
            ),
          ),
        );
      await _load();
    } on IncidentException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    final store = DemoScope.of(context);
    final l = context.l10n;
    final savedAt = _savedAt;
    final mySocieties = store.user?.societyIds ?? const <String>[];
    final helping = detail == null
        ? const <ResponseAction>[]
        : detail.actions
              .where((a) => a.helpers.any((h) => h.canUpdate))
              .toList();
    // Response actions for the societies the user looks after (M45).
    final ownSocieties = detail == null
        ? const <SocietyRef>[]
        : {
            for (final a in detail.actions)
              if (a.forSociety != null &&
                  (mySocieties.contains(a.forSociety!.id) ||
                      detail.assessableSocieties.any(
                        (s) => s.id == a.forSociety!.id,
                      )))
                a.forSociety!.id: a.forSociety!,
          }.values.toList();
    return Scaffold(
      appBar: _TitledBar(
        title: 'Incident',
        subtitle: detail == null
            ? null
            : '${detail.incident.reference} · ${detail.incident.title}',
        actions: [
          if (detail != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: detail.incident.isClosed
                    ? const StatusBadge(
                        label: 'Closed',
                        tone: (
                          background: AppColors.stateGrey,
                          foreground: AppColors.inkSoft,
                        ),
                      )
                    : const StatusBadge(label: 'Active', tone: StatusBadge.red),
              ),
            ),
        ],
      ),
      body: _error != null
          ? _withSavedAssessments(
              StateMessage(
                icon: Icons.lock_outline,
                tone: StateTone.noAccess,
                title: "Can't open this incident",
                message: _error!,
                primaryLabel: 'Try again',
                onPrimary: _load,
              ),
              () => _load(send: false),
            )
          : _nothingSavedYet
          ? _withSavedAssessments(
              _nothingSaved(
                context,
                title: l.icNoSavedIncidentTitle,
                message: l.icNoSavedIncidentMessage,
                onRetry: _load,
              ),
              () => _load(send: false),
            )
          : detail == null
          ? _withSavedAssessments(
              const LoadingSkeleton(label: 'Loading the incident'),
              () => _load(send: false),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const _SampleLabel(),
                  if (savedAt != null)
                    _SavedCopyNotice(
                      message: l.icSavedIncidentMessage(
                        l.accessDateTime(savedAt),
                      ),
                      onRetry: _load,
                    ),
                  PendingAssessmentsCard(onSent: () => _load(send: false)),
                  _Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _Fact(
                                label: 'Opened by',
                                value: detail.incident.openedByName ?? '—',
                              ),
                            ),
                            Expanded(
                              child: _Fact(
                                label: 'Opened',
                                value: accessDateTime(detail.incident.openedAt),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _Fact(
                                label: 'Assessed',
                                value:
                                    '${detail.incident.assessed} of ${detail.incident.societiesInArea}',
                              ),
                            ),
                            Expanded(
                              child: _Fact(
                                label: 'Actions',
                                value: '${detail.totals.actions}',
                              ),
                            ),
                          ],
                        ),
                        if (detail.incident.isClosed) ...[
                          const SizedBox(height: 10),
                          _Fact(
                            label: 'Closed',
                            value:
                                '${detail.incident.closedByName ?? 'Someone'} · ${accessDateTime(detail.incident.closedAt!)}',
                          ),
                        ] else if (dueLine(detail.incident, store.now)
                            case final due?) ...[
                          const SizedBox(height: 10),
                          _Fact(label: 'Assessments Due', value: due),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (detail.canAssess)
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: () async {
                        final sent = await startAssessment(context, detail);
                        if (sent == true) await _load();
                      },
                      icon: const Icon(Icons.checklist),
                      label: const Text('Start rapid assessment'),
                    ),
                  for (final society in ownSocieties)
                    _LinkTile(
                      icon: Icons.inventory_2_outlined,
                      title: 'Response Actions',
                      subtitle: society.name,
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => SocietyActionsScreen(
                            detail: detail,
                            society: society,
                          ),
                        ),
                      ),
                    ),
                  if (helping.isNotEmpty)
                    _LinkTile(
                      icon: Icons.volunteer_activism_outlined,
                      title: 'Helping Another Society',
                      subtitle:
                          '${helping.length} ${helping.length == 1 ? 'request' : 'requests'} from HQ',
                      onTap: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => HelpingScreen(detail: detail),
                          ),
                        );
                        await _load();
                      },
                    ),
                  if (detail.reports.isNotEmpty)
                    _LinkTile(
                      icon: Icons.description_outlined,
                      title: 'Situation Report',
                      subtitle:
                          'Report ${detail.reports.first.number} · ${accessDateTime(detail.reports.first.asOf)}',
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => SituationReportScreen(
                            reportId: detail.reports.first.id,
                          ),
                        ),
                      ),
                    ),
                  // Closing is never offered from a saved copy (issue #126).
                  if (detail.canClose && savedAt == null) ...[
                    const SizedBox(height: 16),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(
                          color: AppColors.bannerIncidentLine,
                        ),
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: _closing ? null : () => _close(detail),
                      child: Text(_closing ? 'Closing…' : 'Close incident'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
      Text(
        value,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    ],
  );
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.inkSoft),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    ),
  );
}

/// − 6 + : whole numbers only, never below zero. Issue #132: the number can
/// also be typed straight in; [onChanged] gets null while it is not a valid count.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onChanged,
    this.detail,
  });
  final String label;
  final String? detail;
  final int value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
              ],
            ),
          ),
        ),
        CountField(
          label: label,
          value: value,
          onChanged: onChanged,
          max: _maxIncidentCount,
          compact: true,
          decreaseTooltip: 'Fewer: $label',
          increaseTooltip: 'More: $label',
        ),
      ],
    ),
  );
}

/// The API's limit for incident counts and quantities (emergency.dto.ts MAX_COUNT).
const _maxIncidentCount = 1000000;

class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: selected ? AppColors.mintSoft : AppColors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected ? AppColors.leaf : AppColors.line,
          width: selected ? 1.5 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                size: 18,
                color: selected ? AppColors.leaf : AppColors.muted,
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// V5 M41–M43: a rapid assessment, one question at a time, then "Check before
/// sending" and "Assessment sent". Issue #125: sending first saves the
/// assessment on this phone, encrypted for the signed-in account, then sends
/// it. When the connection fails it stays saved and is sent later while the
/// app is open; the same id on every retry means it is never recorded twice.
class RapidAssessmentScreen extends StatefulWidget {
  const RapidAssessmentScreen({
    super.key,
    required this.incident,
    required this.societies,
    this.initialSocietyId,
  });
  final IncidentSummary incident;
  final List<SocietyRef> societies;
  final String? initialSocietyId;

  @override
  State<RapidAssessmentScreen> createState() => _RapidAssessmentScreenState();
}

class _RapidAssessmentScreenState extends State<RapidAssessmentScreen> {
  final _answers = AssessmentAnswers();
  late final _note = TextEditingController();
  // One id per assessment: sending again after a dropped connection is safe.
  final _clientMutationId = newClientMutationId();
  late String? _societyId =
      widget.societies.any((s) => s.id == widget.initialSocietyId)
      ? widget.initialSocietyId
      : widget.societies.length == 1
      ? widget.societies.single.id
      : null;
  int _step = 0;
  bool _sending = false;
  String? _error;

  /// Issue #132: counts whose box does not hold a valid number right now.
  final _invalidCounts = <String>{};

  void _count(String key, int? value, void Function(int) apply) {
    setState(() {
      if (value == null) {
        _invalidCounts.add(key);
      } else {
        _invalidCounts.remove(key);
        apply(value);
      }
    });
  }

  void _move(int delta) {
    if (delta > 0 && _invalidCounts.isNotEmpty) {
      setState(() => _error = context.l10n.countFixBeforeNext);
      return;
    }
    setState(() {
      // Going back keeps the last valid number; the box shows it again.
      _invalidCounts.clear();
      _error = null;
      _step += delta;
    });
  }

  List<AssessmentUpdate>? _sent;
  String _status = '';

  /// Saved on the phone but not (fully) sent yet.
  QueuedAssessment? _saved;

  static const _questions = 10;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  SocietyRef? get _society =>
      widget.societies.where((s) => s.id == _societyId).firstOrNull;

  Future<void> _addPhoto() async {
    final picked = await DemoScope.read(context).documentPicker.pick();
    if (picked == null || !mounted) return;
    if (picked.sizeBytes > 10000000) {
      setState(() => _error = 'Choose a photo or PDF of 10 MB or less.');
      return;
    }
    setState(() {
      _error = null;
      _answers.photos.add(picked);
    });
  }

  Future<void> _send() async {
    final society = _society;
    if (society == null) return;
    final l = context.l10n;
    final store = DemoScope.read(context);
    final queue = store.assessments;
    _answers.note = _note.text;
    setState(() {
      _sending = true;
      _error = null;
      _status = l.aqSaving;
    });
    final QueuedAssessment saved;
    try {
      // Saved before any attempt to send, so a dropped connection loses nothing.
      saved = await queue.save(
        incident: widget.incident,
        societyId: society.id,
        societyName: society.name,
        clientMutationId: _clientMutationId,
        answers: _answers,
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _sending = false;
          _status = '';
          _error = l.aqSaveFailed('$error');
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _status = l.aqSyncing);
    // A failure while sending (for example, the phone's storage is full) is
    // not a failure to save: the answers are on the phone already.
    var syncFailed = false;
    try {
      await queue.sync();
    } catch (error) {
      debugPrint('The saved assessment was not sent: $error');
      syncFailed = true;
    }
    if (!mounted) return;
    // "Sent" only once the API confirmed this assessment and every photo.
    // Missing from the queue is not enough: a sign-out during sending hides
    // the account's saved items without sending them.
    if (syncFailed || !queue.delivered(_clientMutationId)) {
      final current = queue.items
          .where((item) => item.clientMutationId == _clientMutationId)
          .firstOrNull;
      setState(() {
        _saved =
            current ??
            (store.user == null
                ? saved.copyWith(
                    problem: QueueProblem.signIn,
                    message: 'Sign in again to send this.',
                  )
                : saved);
        _sending = false;
        _status = '';
      });
      return;
    }
    List<AssessmentUpdate> updates;
    try {
      updates = await store.incidents.updates(widget.incident.id, society.id);
    } on IncidentException {
      // It arrived; only the list of earlier updates could not be loaded.
      updates = const [];
    }
    if (!mounted) return;
    setState(() {
      _sent = updates;
      _status = '';
      _sending = false;
    });
  }

  Widget _savedView(String subtitle) => Scaffold(
    appBar: _TitledBar(
      title: 'Rapid Assessment',
      subtitle: subtitle,
      close: true,
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [SavedAssessmentNotice(item: _saved!)],
    ),
    bottomNavigationBar: BottomActionBar(
      primary: OutlinedButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: const Text('Done'),
      ),
    ),
  );

  Widget _question() {
    final a = _answers;
    void set(VoidCallback change) => setState(change);
    return switch (_step) {
      0 => Column(
        children: [
          for (final impact in impactLabels.keys)
            _Choice(
              label: impactLabels[impact]!,
              selected: a.impact == impact,
              onTap: () => set(() => a.impact = impact),
            ),
        ],
      ),
      1 => _Stepper(
        label: 'Families affected',
        value: a.families,
        onChanged: (v) => _count('families', v, (n) => a.families = n),
      ),
      2 => _Stepper(
        label: 'People affected',
        value: a.people,
        onChanged: (v) => _count('people', v, (n) => a.people = n),
      ),
      3 => _Stepper(
        label: 'Injured',
        value: a.injured,
        onChanged: (v) => _count('injured', v, (n) => a.injured = n),
      ),
      4 => _Card(
        padding: 6,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Stepper(
                label: 'Fully damaged',
                detail: 'Cannot be lived in',
                value: a.housesFully,
                onChanged: (v) =>
                    _count('housesFully', v, (n) => a.housesFully = n),
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: _Stepper(
                label: 'Partly damaged',
                detail: 'Can be lived in after repair',
                value: a.housesPartly,
                onChanged: (v) =>
                    _count('housesPartly', v, (n) => a.housesPartly = n),
              ),
            ),
          ],
        ),
      ),
      5 => _Stepper(
        label: 'In safety centres',
        value: a.displaced,
        onChanged: (v) => _count('displaced', v, (n) => a.displaced = n),
      ),
      6 => Column(
        children: [
          for (final road in roadLabels.keys)
            _Choice(
              label: roadLabels[road]!,
              selected: a.roadAccess == road,
              onTap: () => set(() => a.roadAccess = road),
            ),
        ],
      ),
      7 => Column(
        children: [
          for (final need in needLabels.keys)
            _Choice(
              label: needLabels[need]!,
              selected: a.needs.contains(need),
              onTap: () => set(
                () => a.needs.contains(need)
                    ? a.needs.remove(need)
                    : a.needs.add(need),
              ),
            ),
        ],
      ),
      8 => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (index, _) in a.photos.indexed)
                InputChip(
                  avatar: const Icon(Icons.image_outlined, size: 18),
                  label: Text('Photo ${index + 1}'),
                  onDeleted: () => set(() => a.photos.removeAt(index)),
                ),
              if (a.photos.length < 10)
                OutlinedButton.icon(
                  onPressed: _addPhoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Add a photo'),
                ),
            ],
          ),
        ],
      ),
      _ => const SizedBox.shrink(),
    };
  }

  static const _titles = [
    ('Is the Society Affected?', "Choose how the society's village is now."),
    (
      'How Many Families Are Affected?',
      "Count families in the society's village only. Give your best estimate.",
    ),
    ('How Many People Are Affected?', 'Everyone in the affected families.'),
    ('How Many People Are Injured?', 'Numbers only. Never names.'),
    (
      'How Many Houses Were Damaged?',
      "Count houses in the society's village only. Give your best estimate.",
    ),
    (
      'How Many People Are in Safety Centres?',
      'People who had to leave their homes.',
    ),
    ('Can Vehicles Reach the Village?', 'Road access now.'),
    (
      'What Is Most Urgently Needed?',
      'Choose all that apply. Items, people or tasks only — no money.',
    ),
    (
      'Add Photos (Optional)',
      "PDF, JPG or PNG, up to 10 MB each. Don't photograph faces or documents.",
    ),
    (
      'Anything Else HQ Should Know?',
      'Optional. Do not include names or NIC numbers.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final society = _society;
    final subtitle =
        '${society?.name ?? 'Choose a society'} · ${widget.incident.reference}';
    if (_sent != null) return _sentView(subtitle);
    if (_saved != null) return _savedView(subtitle);
    final reviewing = _step == _questions;
    return Scaffold(
      appBar: _TitledBar(
        title: reviewing ? 'Check Before Sending' : 'Rapid Assessment',
        subtitle: subtitle,
        close: !reviewing,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_step == 0 && widget.societies.length > 1) ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _societyId,
              decoration: const InputDecoration(labelText: 'Society *'),
              items: [
                for (final s in widget.societies)
                  DropdownMenuItem(
                    value: s.id,
                    child: Text('${s.name} · ${s.code}'),
                  ),
              ],
              onChanged: (value) => setState(() => _societyId = value),
            ),
            const SizedBox(height: 12),
          ],
          if (reviewing)
            ..._review()
          else ...[
            Text(
              'QUESTION ${_step + 1} OF $_questions',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _titles[_step].$1,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              _titles[_step].$2,
              style: const TextStyle(fontSize: 12.5, color: AppColors.inkBody),
            ),
            const SizedBox(height: 12),
            _question(),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLength: 1000,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const NoticeBanner(
              icon: Icons.info_outline,
              title: 'This is a disaster record. It does not change the society record (members, Exco or plan).',
              tone: NoticeTone.info,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            NoticeBanner(
              icon: Icons.error_outline,
              title: _error!,
              tone: NoticeTone.error,
            ),
          ],
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_status, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          onPressed: _sending
              ? null
              : _step == 0
              ? () => Navigator.of(context).maybePop()
              : () => _move(-1),
          child: Text(_step == 0 ? 'Cancel' : 'Back'),
        ),
        primary: FilledButton(
          onPressed: society == null || _sending
              ? null
              : reviewing
              ? _send
              : () => _move(1),
          child: Text(
            reviewing
                ? (_sending ? 'Sending…' : 'Send assessment')
                : _step == _questions - 1
                ? 'Check answers'
                : 'Next',
          ),
        ),
      ),
    );
  }

  List<Widget> _review() {
    final a = _answers;
    final rows = [
      ('What happened', incidentTypeLabels[widget.incident.type] ?? 'Incident'),
      ('Society', impactLabels[a.impact]!),
      ('Families affected', '${a.families}'),
      ('People affected', '${a.people}'),
      ('Houses fully / partly damaged', '${a.housesFully} / ${a.housesPartly}'),
      ('Injured', '${a.injured}'),
      ('In safety centres', '${a.displaced}'),
      ('Road access', roadLabels[a.roadAccess]!),
      (
        'Most urgent needs',
        a.needs.isEmpty ? 'None' : a.needs.map((n) => needLabels[n]).join(', '),
      ),
      ('Photos', '${a.photos.length}'),
    ];
    return [
      _Card(
        padding: 0,
        child: Column(
          children: [
            for (final (index, row) in rows.indexed) ...[
              if (index > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.inkBody,
                        ),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        row.$2,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      const NoticeBanner(
        icon: Icons.info_outline,
        title: 'Only counts are sent — no names or NIC numbers of affected families.',
        tone: NoticeTone.warning,
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: a.confirmedWithPresident,
        onChanged: (value) =>
            setState(() => a.confirmedWithPresident = value ?? false),
        title: const Text(
          'I checked these answers with the society President.',
          style: TextStyle(fontSize: 13),
        ),
      ),
    ];
  }

  Widget _sentView(String subtitle) {
    final updates = _sent!;
    final latest = updates.isEmpty ? null : updates.first;
    return Scaffold(
      appBar: _TitledBar(
        title: 'Rapid Assessment',
        subtitle: subtitle,
        close: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 16),
          const Center(
            child: CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.navIndicator,
              child: Icon(Icons.check_circle_outline, color: AppColors.forest),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Assessment Sent',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Received${latest == null ? '' : ' at ${accessDateTime(latest.sentAt)}'}. HQ and everyone following ${widget.incident.reference} can see it in the live incident.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: AppColors.inkBody),
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 8),
            NoticeBanner(
              icon: Icons.info_outline,
              title: _status,
              tone: NoticeTone.warning,
            ),
          ],
          const SizedBox(height: 14),
          _Card(
            padding: 4,
            child: Column(
              children: [
                for (final (index, update) in updates.indexed) ...[
                  if (index > 0) const Divider(height: 1),
                  ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: AppColors.leaf,
                      size: 20,
                    ),
                    title: Text(
                      'Update ${update.number} · ${incidentTypeLabels[widget.incident.type] ?? 'Incident'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Sent ${accessDateTime(update.sentAt)}${update.photos == 0 ? '' : ' · ${update.photos} ${update.photos == 1 ? 'photo' : 'photos'}'}',
                    ),
                    trailing: const StatusBadge(
                      label: 'Received',
                      tone: StatusBadge.green,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        primary: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Done'),
        ),
      ),
    );
  }
}

/// V5 M45: what HQ has arranged for one society, and who is helping.
class SocietyActionsScreen extends StatelessWidget {
  const SocietyActionsScreen({
    super.key,
    required this.detail,
    required this.society,
  });
  final IncidentDetail detail;
  final SocietyRef society;

  @override
  Widget build(BuildContext context) {
    final actions = detail.forSociety(society.id);
    final helpers = {
      for (final a in actions)
        for (final h in a.helpers) h.society.name,
    };
    return Scaffold(
      appBar: _TitledBar(
        title: 'Response Actions',
        subtitle: '${society.name} · ${detail.incident.reference}',
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _IncidentStrip(detail.incident),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SampleLabel(),
                _Card(
                  padding: 12,
                  child: actions.isEmpty
                      ? const Text(
                          'HQ has not assigned any response actions for this society yet.',
                        )
                      : Column(
                          children: [
                            for (final (index, action) in actions.indexed) ...[
                              if (index > 0) const Divider(height: 1),
                              _ActionRow(
                                action: action,
                                subtitle: action.helpers.isEmpty
                                    ? 'No helper yet'
                                    : 'Helping: ${action.helpers.map((h) => h.society.name).join(' and ')}'
                                          '${action.state == ActionState.inProgress
                                              ? ' · ${action.delivered} of ${action.quantity} delivered'
                                              : action.state == ActionState.assigned
                                              ? ' · assigned by HQ ${accessDateTime(action.helpers.first.assignedAt)}'
                                              : ''}',
                              ),
                            ],
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Societies Helping You',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            'Coordinated by HQ',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        helpers.isEmpty ? 'None yet' : helpers.join(' · '),
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const NoticeBanner(
                  icon: Icons.info_outline,
                  title: 'Needs and items or tasks delivered only. No money, prices, payments or contributions are recorded.',
                  tone: NoticeTone.warning,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// V5 M45h: what HQ asked the user's society to provide for another society.
class HelpingScreen extends StatefulWidget {
  const HelpingScreen({super.key, required this.detail});
  final IncidentDetail detail;

  @override
  State<HelpingScreen> createState() => _HelpingScreenState();
}

class _HelpingScreenState extends State<HelpingScreen> {
  late IncidentDetail _detail = widget.detail;

  Future<void> _update(ResponseAction action, Helper helper) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => DeliveryUpdateScreen(action: action, helper: helper),
      ),
    );
    if (saved == true && mounted) {
      final detail = await DemoScope.read(context).incidents
          .detail(_detail.incident.id);
      if (mounted) setState(() => _detail = detail);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final action in _detail.actions)
        for (final helper in action.helpers)
          if (helper.canUpdate) (action: action, helper: helper),
    ];
    final first = rows.firstOrNull;
    return Scaffold(
      appBar: _TitledBar(
        title: 'Helping Another Society',
        subtitle:
            '${first?.helper.society.name ?? ''} · ${_detail.incident.reference}',
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _IncidentStrip(_detail.incident),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SampleLabel(),
                if (first != null && first.action.forSociety != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      border: Border.all(
                        color: AppColors.bannerTemporaryText,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'HQ asked your society to help',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.inkBody,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.person_outline, size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                first.action.forSociety!.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${first.action.forSociety!.code} · ${first.action.forSociety!.districtName}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Assigned by ${first.helper.assignedBy} (HQ) · ${accessDateTime(first.helper.assignedAt)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.bannerTemporaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                const _SectionLabel('What Your Society Provides'),
                _Card(
                  padding: 4,
                  child: Column(
                    children: [
                      for (final (index, row) in rows.indexed) ...[
                        if (index > 0) const Divider(height: 1),
                        ListTile(
                          leading: Icon(_needIcon(row.action.need)),
                          title: Text(
                            '${row.action.title} · ${row.helper.deliveredQuantity > 0 && row.helper.status != HelperStatus.delivered ? '${row.helper.deliveredQuantity} of ' : ''}${quantityLine(row.helper.quantity, row.action.unit)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            'To ${row.action.forSociety?.name ?? 'the society in need'}${row.action.dueAt == null ? '' : ' · by ${accessDateTime(row.action.dueAt!)}'}${row.helper.note.isEmpty ? '' : '\n${row.helper.note}'}',
                          ),
                          trailing: StatusBadge.helper(row.helper.status),
                          onTap: _detail.incident.isClosed
                              ? null
                              : () => _update(row.action, row.helper),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const NoticeBanner(
                  icon: Icons.info_outline,
                  title: 'Items, people and tasks only — no payments, prices or financial contributions.',
                  tone: NoticeTone.warning,
                ),
                const SizedBox(height: 8),
                const Text(
                  "This help is a disaster record. It does not change either society's record. Tap a row to update the delivery.",
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// V5 M46: the helping society records what it has delivered.
class DeliveryUpdateScreen extends StatefulWidget {
  const DeliveryUpdateScreen({
    super.key,
    required this.action,
    required this.helper,
  });
  final ResponseAction action;
  final Helper helper;

  @override
  State<DeliveryUpdateScreen> createState() => _DeliveryUpdateScreenState();
}

class _DeliveryUpdateScreenState extends State<DeliveryUpdateScreen> {
  late HelperStatus _status = widget.helper.status;
  late final _delivered = TextEditingController(
    text: '${widget.helper.deliveredQuantity}',
  );
  late final _note = TextEditingController(text: widget.helper.deliveryNote);
  // Calendar fields in Sri Lanka time.
  late DateTime _deliveredOn = sriLanka(DemoScope.read(context).now);
  PickedDocument? _photo;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _delivered.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final delivered = int.tryParse(_delivered.text.trim());
    if (delivered == null ||
        delivered < 0 ||
        delivered > widget.helper.quantity) {
      setState(
        () => _error = 'Enter a number from 0 to ${widget.helper.quantity}.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final local = _deliveredOn;
    // Something delivered means the delivery has started.
    final status = _status == HelperStatus.assigned && delivered > 0
        ? HelperStatus.inProgress
        : _status;
    try {
      await DemoScope.read(context).incidents.updateDelivery(
        widget.helper.id,
        status: status,
        delivered: delivered,
        deliveredOn: status == HelperStatus.delivered
            ? '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}'
            : null,
        note: _note.text,
        photo: _photo,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on IncidentException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final local = _deliveredOn;
    return Scaffold(
      appBar: _TitledBar(
        title: 'Update Delivery',
        subtitle:
            '${widget.action.title} · ${widget.helper.society.name} → ${widget.action.forSociety?.name ?? ''}',
        close: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<HelperStatus>(
            isExpanded: true,
            initialValue: _status,
            decoration: const InputDecoration(labelText: 'Status *'),
            items: [
              for (final status in HelperStatus.values)
                DropdownMenuItem(
                  value: status,
                  child: Text(helperStatusLabels[status]!),
                ),
            ],
            onChanged: (value) => setState(() => _status = value ?? _status),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _delivered,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Delivered so far *',
                    helperText: 'Was ${widget.helper.deliveredQuantity}',
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 18, 10, 0),
                child: Text('of'),
              ),
              Expanded(
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Read only',
                    enabled: false,
                  ),
                  child: Text(
                    quantityLine(widget.helper.quantity, widget.action.unit),
                  ),
                ),
              ),
            ],
          ),
          if (_status == HelperStatus.delivered) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                alignment: Alignment.centerLeft,
              ),
              onPressed: () async {
                final store = DemoScope.read(context);
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _deliveredOn,
                  firstDate: sriLanka(store.now)
                      .subtract(const Duration(days: 30)),
                  lastDate: sriLanka(store.now),
                );
                if (picked != null) setState(() => _deliveredOn = picked);
              },
              icon: const Icon(Icons.calendar_today_outlined, size: 18),
              label: Text(
                'Delivered on ${local.day}/${local.month}/${local.year}',
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: _note,
            maxLength: 1000,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Note (optional)'),
          ),
          Row(
            children: [
              if (_photo != null)
                InputChip(
                  avatar: const Icon(Icons.image_outlined, size: 18),
                  label: const Text('Photo'),
                  onDeleted: () => setState(() => _photo = null),
                )
              else
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await DemoScope.read(context).documentPicker
                        .pick();
                    if (picked != null && mounted) {
                      setState(() => _photo = picked);
                    }
                  },
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Photo (optional)'),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            NoticeBanner(
              icon: Icons.error_outline,
              title: _error!,
              tone: NoticeTone.error,
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          onPressed: _saving ? null : () => Navigator.of(context).maybePop(),
          child: const Text('Cancel'),
        ),
        primary: FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save update'),
        ),
      ),
    );
  }
}

/// V5 M47: the latest situation report. Counts only, no personal details.
class SituationReportScreen extends StatefulWidget {
  const SituationReportScreen({super.key, required this.reportId});
  final String reportId;

  @override
  State<SituationReportScreen> createState() => _SituationReportScreenState();
}

class _SituationReportScreenState extends State<SituationReportScreen> {
  SituationReport? _report;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final report = await DemoScope.read(context).incidents
          .report(widget.reportId);
      if (mounted) setState(() => _report = report);
    } on IncidentException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = _report;
    Widget tile(String label, String value, {Color colour = AppColors.ink}) =>
        Expanded(
          child: _Card(
            padding: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.inkBody,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: colour,
                  ),
                ),
              ],
            ),
          ),
        );
    return Scaffold(
      appBar: _TitledBar(
        title: 'Situation Report',
        subtitle: report == null
            ? null
            : '${report.incident.reference} · report ${report.number} · ${accessDateTime(report.asOf)}',
      ),
      body: _error != null
          ? StateMessage(
              icon: Icons.error_outline,
              tone: StateTone.error,
              isAlert: true,
              title: "Couldn't load the report",
              message: _error!,
              primaryLabel: 'Try again',
              onPrimary: _load,
            )
          : report == null
          ? const LoadingSkeleton(label: 'Loading the situation report')
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                _IncidentStrip(report.incident),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SampleLabel(),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            tile(
                              'Societies Affected',
                              grouped(report.totals.affected),
                              colour: AppColors.danger,
                            ),
                            const SizedBox(width: 10),
                            tile(
                              'People affected',
                              grouped(report.totals.people),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            tile(
                              'Houses fully / partly',
                              '${report.totals.housesFully} / ${report.totals.housesPartly}',
                            ),
                            const SizedBox(width: 10),
                            tile(
                              'Not Yet Assessed',
                              grouped(report.totals.notAssessed),
                              colour: AppColors.warning,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'By District',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            for (final (index, d)
                                in report.totals.byDistrict.indexed) ...[
                              if (index > 0) const Divider(),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(12, 6, 0, 2),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '${d.affected} affected · ${grouped(d.people)} people',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.inkBody,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Urgent Needs',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              report.totals.needs.isEmpty
                                  ? 'None reported yet.'
                                  : [
                                      for (final (index, n)
                                          in report.totals.needs.indexed)
                                        '${index == 0 ? needLabels[n.need] : needLabels[n.need]!.toLowerCase()} (${n.societies}${index == 0 ? ' societies' : ''})',
                                    ].join(' · '),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Societies Helping',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${report.helpingSocieties} ${report.helpingSocieties == 1 ? 'society is' : 'societies are'} helping ${report.helpedSocieties} affected ${report.helpedSocieties == 1 ? 'society' : 'societies'}.',
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Counts only, from received assessments. No personal details.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// V5 M48: report an incident for a society the user looks after. People
/// covering the area are notified straight away (M48n).
class ReportIncidentScreen extends StatefulWidget {
  const ReportIncidentScreen({super.key});

  @override
  State<ReportIncidentScreen> createState() => _ReportIncidentScreenState();
}

class _ReportIncidentScreenState extends State<ReportIncidentScreen> {
  ReportOptions? _options;
  String _type = 'FLOOD';
  String? _societyId;
  final Set<String> _districts = {};
  final _description = TextEditingController();
  late DateTime _startedAt = DemoScope.read(context).now;
  bool _opening = false;
  String? _error;
  bool _missingDetails = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final options = await DemoScope.read(context).incidents.reportOptions();
      if (!mounted) return;
      setState(() {
        _options = options;
        if (options.societies.length == 1) {
          _chooseSociety(options.societies.single);
        }
      });
    } on IncidentException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  void _chooseSociety(SocietyRef society) {
    _societyId = society.id;
    // The reporting society's district is always in the area.
    final district =
        society.districtId ??
        _options?.districts
            .where((d) => d.name == society.districtName)
            .firstOrNull
            ?.id;
    if (district != null) _districts.add(district);
  }

  Future<void> _open() async {
    if (_societyId == null ||
        _districts.isEmpty ||
        _description.text.trim().isEmpty) {
      setState(() => _missingDetails = true);
      return;
    }
    setState(() {
      _opening = true;
      _missingDetails = false;
      _error = null;
    });
    try {
      final id = await DemoScope.read(context).incidents.open(
        type: _type,
        reportingSocietyId: _societyId!,
        districtIds: _districts.toList(),
        description: _description.text,
        startedAt: _startedAt,
      );
      if (mounted) Navigator.of(context).pop(id);
    } on IncidentException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    final l = context.l10n;
    return Scaffold(
      appBar: _TitledBar(
        title: l.incidentReportTitle,
        subtitle: l.incidentReportSubtitle,
        close: true,
      ),
      body: options == null && _error == null
          ? LoadingSkeleton(label: l.incidentReportLoading)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                NoticeBanner(
                  icon: Icons.info_outline,
                  title: l.incidentReportInfo,
                  tone: NoticeTone.info,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: _type,
                  decoration: InputDecoration(labelText: l.incidentReportType),
                  items: [
                    for (final type in incidentTypeLabels.keys)
                      DropdownMenuItem(
                        value: type,
                        child: Text(switch (type) {
                          'FLOOD' => l.incidentTypeFlood,
                          'LANDSLIDE' => l.incidentTypeLandslide,
                          'CYCLONE' => l.incidentTypeCyclone,
                          'DROUGHT' => l.incidentTypeDrought,
                          'FIRE' => l.incidentTypeFire,
                          'PUBLIC_HEALTH' => l.incidentTypeHealth,
                          _ => l.incidentTypeOther,
                        }),
                      ),
                  ],
                  onChanged: (value) => setState(() => _type = value ?? _type),
                ),
                const SizedBox(height: 14),
                if (options != null && options.societies.isEmpty)
                  NoticeBanner(
                    icon: Icons.lock_outline,
                    title: l.incidentReportNoSocieties,
                    tone: NoticeTone.warning,
                  )
                else if (options != null)
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _societyId,
                    decoration: InputDecoration(
                      labelText: l.incidentReportSociety,
                    ),
                    items: [
                      for (final s in options.societies)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text('${s.name} · ${s.code}'),
                        ),
                    ],
                    onChanged: (value) => setState(
                      () => _chooseSociety(
                        options.societies.firstWhere((s) => s.id == value),
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                if (options != null) ...[
                  Text(
                    l.incidentReportArea,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final d in options.districts)
                        FilterChip(
                          label: Text(d.name),
                          selected: _districts.contains(d.id),
                          onSelected: (on) => setState(
                            () => on
                                ? _districts.add(d.id)
                                : _districts.remove(d.id),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.incidentReportDistricts,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  controller: _description,
                  maxLength: 1000,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: l.incidentReportDescription,
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () async {
                    final store = DemoScope.read(context);
                    final day = await showDatePicker(
                      context: context,
                      initialDate: _startedAt,
                      firstDate: store.now.subtract(const Duration(days: 30)),
                      lastDate: store.now,
                    );
                    if (day == null || !context.mounted) return;
                    final time = await showTimePicker(
                      context: context,
                      initialTime: TimeOfDay.fromDateTime(_startedAt),
                    );
                    if (time == null) return;
                    final picked = DateTime(
                      day.year,
                      day.month,
                      day.day,
                      time.hour,
                      time.minute,
                    );
                    setState(
                      () => _startedAt = picked.isAfter(store.now)
                          ? store.now
                          : picked,
                    );
                  },
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text(
                    l.incidentReportStarted(l.accessDateTime(_startedAt)),
                  ),
                ),
                const SizedBox(height: 12),
                AccessBanner(
                  tone: AccessBannerTone.edit,
                  child: Text(l.incidentReportAudit),
                ),
                if (_missingDetails || _error != null) ...[
                  const SizedBox(height: 12),
                  NoticeBanner(
                    icon: Icons.error_outline,
                    title: _missingDetails ? l.incidentReportRequired : _error!,
                    tone: NoticeTone.error,
                  ),
                ],
              ],
            ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          onPressed: _opening ? null : () => Navigator.of(context).maybePop(),
          child: Text(l.commonCancel),
        ),
        primary: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _opening || options == null || options.societies.isEmpty
              ? null
              : _open,
          child: Text(
            _opening ? l.incidentReportOpening : l.incidentReportOpen,
          ),
        ),
      ),
    );
  }
}
