import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../motion/app_motion.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../l10n/record_l10n.dart';
import '../society_record/record_widgets.dart';
import '../society_record/society_record_api.dart';
import '../society_record/society_record_models.dart';
import '../society_record/society_record_screen.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/masthead.dart';
import '../widgets/state_views.dart';
import '../economy/business_screens.dart';
import '../economy/economy_models.dart';
import '../economy/member_business_api.dart';
import '../economy/member_business_screens.dart';
import '../incidents/incident_screens.dart';
import '../membership/monthly_membership_screens.dart';
import '../models/user.dart';
import '../society_record/activity_screens.dart';
import '../society_record/document_upload_screen.dart';

/// Number of Exco seats a society fills.
const _excoSeats = 25;

/// The Society Officer's bottom-bar tabs, left to right, with Settings at
/// the far right. Members, Economic Profile and Work Plan are tabs of the
/// society record; Society Overview (opened from the Home card) is the same
/// record with no tab of its own.
abstract final class OfficerTabs {
  static const home = 0;
  static const members = 1;
  static const economy = 2;
  static const workPlan = 3;
  static const disaster = 4;
  static const settings = 5;
  static const overview = 6;

  /// The record tab behind a bottom-bar tab, or null for one with none.
  static int? recordTabOf(int tab) => switch (tab) {
    members => RecordTab.membersExco,
    economy => RecordTab.economy,
    workPlan => RecordTab.workPlan,
    overview => RecordTab.overview,
    _ => null,
  };

  /// The bottom-bar tab that shows a record tab; Overview, Documents and
  /// History have none.
  static int ofRecordTab(int recordTab) => switch (recordTab) {
    RecordTab.membersExco => members,
    RecordTab.economy => economy,
    RecordTab.workPlan => workPlan,
    _ => overview,
  };

  /// Opens a bottom-bar tab (and its record tab).
  static void open(DemoStore store, int tab) =>
      store.selectTab(tab, recordTab: recordTabOf(tab));

  /// Opens the society record on [recordTab], highlighting its bottom tab.
  static void openRecord(DemoStore store, int recordTab) =>
      store.selectTab(ofRecordTab(recordTab), recordTab: recordTab);
}

/// One colour per Society Officer tab and Home action, so each is easy to
/// find again.
abstract final class OfficerColours {
  static const members = Color(0xFF2C64A8);
  static const economy = Color(0xFFB35C00);
  static const workPlan = Color(0xFF6A47B0);
  static const settings = Color(0xFF51606A);
  static const societyBusiness = Color(0xFF00796B);
  static const memberBusiness = Color(0xFFAD3A6E);
}

/// M05 · Home: Society Officer (Prototype v4). Their one society at a glance —
/// grade, members, Exco and plan — with shortcuts to update its records and
/// the sync status. Data comes from the SC-65 society record API.
class SocietyOfficerHomeScreen extends StatefulWidget {
  const SocietyOfficerHomeScreen({super.key, required this.societyId});

  final String societyId;

  @override
  State<SocietyOfficerHomeScreen> createState() => _OfficerHomeState();
}

class _OfficerHomeState extends State<SocietyOfficerHomeScreen> {
  SocietyRecord? _record;
  WorkPlan? _plan;
  EconomicProfile? _economy;
  MemberBusinessList? _memberBusinesses;
  DateTime? _syncedAt;
  SocietyRecordException? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final store = DemoScope.read(context);
    final api = store.societyRecords;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final record = await api.fetchRecord(widget.societyId);
      WorkPlan? plan;
      try {
        plan = await api.fetchWorkPlan(widget.societyId);
      } on SocietyRecordException {
        // The plan tile shows a dash; the rest of the home still works.
      }
      if (!mounted) return;
      setState(() {
        _record = record;
        _plan = plan;
        _syncedAt = DateTime.now();
      });
      // Not awaited: Home shows now, and the business actions use their
      // fallback (the Economic Profile tab) until these arrive.
      _loadBusinessPermissions(store);
    } on SocietyRecordException catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens a workflow screen, then refreshes the home when it closes.
  /// Opens a workflow screen. When it closes, Home and the society record
  /// behind the bottom tabs both reload, so neither shows stale data.
  Future<void> _push(Widget screen) async {
    final store = DemoScope.read(context);
    await Navigator.of(context)
        .push<Object?>(MaterialPageRoute(builder: (_) => screen));
    if (!mounted) return;
    store.officerRecordChanged();
    await _load();
  }

  /// Whether the business actions are allowed, loaded apart from the rest of
  /// Home so a slow economy service never holds Home back.
  Future<void> _loadBusinessPermissions(DemoStore store) async {
    EconomicProfile? economy;
    MemberBusinessList? members;
    await Future.wait([
      () async {
        try {
          economy = await store.economy.fetchProfile(widget.societyId);
        } on Exception {
          // Add Society Business then opens the Economic Profile tab.
        }
      }(),
      () async {
        try {
          members = await store.memberBusinesses.list(widget.societyId);
        } on Exception {
          // Add Member Business then opens the Economic Profile tab.
        }
      }(),
    ]);
    if (!mounted) return;
    setState(() {
      _economy = economy;
      _memberBusinesses = members;
    });
  }

  static bool _canAddSocietyBusiness(EconomicProfile profile) =>
      profile.canManage && profile.businesses.length < maxSocietyBusinesses;

  /// Add Society Business, with the Economic Profile tab's own rules: only
  /// someone who manages the profile, and only below the business limit.
  /// Without the profile (not loaded yet, or failed), open the tab instead.
  VoidCallback? _addSocietyBusiness(DemoStore store) {
    final profile = _economy;
    if (profile == null) {
      return () => OfficerTabs.open(store, OfficerTabs.economy);
    }
    if (!_canAddSocietyBusiness(profile)) return null;
    return () => _openSocietyBusinessForm(store);
  }

  /// Reads the profile again first: a business added on the Economic
  /// Profile tab since Home loaded must be among the form's known
  /// businesses, or a retried save could take it for the new one.
  Future<void> _openSocietyBusinessForm(DemoStore store) async {
    EconomicProfile profile;
    try {
      profile = await store.economy.fetchProfile(widget.societyId);
    } on Exception {
      if (mounted) OfficerTabs.open(store, OfficerTabs.economy);
      return;
    }
    if (!mounted) return;
    setState(() => _economy = profile);
    if (!_canAddSocietyBusiness(profile)) return;
    await _push(
      BusinessFormScreen(
        societyId: widget.societyId,
        societyName: profile.societyName,
        existingIds: {for (final b in profile.businesses) b.id},
      ),
    );
  }

  /// Add Member Business, for someone who manages member businesses here.
  VoidCallback? _addMemberBusiness(DemoStore store, String societyId) {
    final list = _memberBusinesses;
    if (list == null) {
      return () => OfficerTabs.open(store, OfficerTabs.economy);
    }
    if (!list.canManage) return null;
    return () => _push(
      MemberBusinessFormScreen(
        api: store.memberBusinesses,
        societyId: societyId,
      ),
    );
  }

  /// Reloads the incident card too (it keeps its own data).
  int _incidentVersion = 0;

  Future<void> _refresh() {
    setState(() => _incidentVersion++);
    return _load();
  }

  Future<void> _reportDisaster() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ReportIncidentScreen()),
    );
    if (id == null || !mounted) return;
    // As the Disaster tab does: show the new incident on Home, then open it.
    setState(() => _incidentVersion++);
    await openIncident(context, id);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final store = DemoScope.of(context);
    final user = store.user!;
    final record = _record;
    final header = [
      MotionEntrance(
        id: 'officer.header',
        child: HomeMasthead(
          name: user.displayName,
          subtitle: [l.recRoleSocietyOfficer, ?record?.nameEn].join(' · '),
        ),
      ),
    ];
    if (record == null) {
      // Nothing to scroll yet: the header above the loading or error state.
      return Scaffold(
        body: Column(
          children: [
            ...header,
            Expanded(child: _state()),
          ],
        ),
      );
    }
    // The header is the first part of the page, so it scrolls away with it.
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            ...header,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _body(record),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _state() {
    final l = context.l10n;
    if (_error != null) {
      return StateMessage(
        icon: Icons.cloud_off_outlined,
        title: l.officerLoadError,
        message: l.recordError(_error!),
        primaryLabel: l.commonTryAgain,
        onPrimary: _load,
      );
    }
    return Center(
      child: Semantics(
        label: l.officerLoading,
        child: const CircularProgressIndicator(),
      ),
    );
  }

  List<Widget> _body(SocietyRecord record) {
    final l = context.l10n;
    final store = DemoScope.of(context);
    final plan = _plan;
    final summary = record.annualSummary;
    final permissions = record.permissions;
    final spc = record.staffWithRole(UserRole.programmeCoordinator);
    void overview() => OfficerTabs.openRecord(store, RecordTab.overview);
    return [
      if (_loading)
        Row(
          children: [
            const SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(l.officerRefreshing),
          ],
        ),
      // V5 M40: the live incident and what HQ has arranged for this society.
      IncidentHomeSection(
        key: ValueKey(_incidentVersion),
        societyId: widget.societyId,
      ),
      MotionEntrance(
        id: 'officer.summary',
        order: 2,
        child: _SocietySummaryCard(
          record: record,
          plan: plan,
          syncedAt: _syncedAt,
          onOpen: overview,
          onRequest: overview,
        ),
      ),
      const SizedBox(height: 14),
      MotionEntrance(
        id: 'officer.actions',
        order: 3,
        child: _ManageSection(
          title: l.officerManageSociety,
          child: _QuickActions(
            actions: [
              _QuickAction(
                icon: Icons.add_rounded,
                label: l.officerAddActivity,
                colour: AppColors.leaf,
                filled: true,
                // Without the plan the year is unknown: open Work Plan.
                onTap: plan == null
                    ? () => OfficerTabs.open(store, OfficerTabs.workPlan)
                    : plan.canAddActivities
                    ? () => _push(
                        ActivityWizardScreen(
                          societyId: record.id,
                          societyName: record.nameEn,
                          year: plan.year,
                          spcName: spc?.displayName,
                        ),
                      )
                    : null,
              ),
              _QuickAction(
                icon: Icons.groups_rounded,
                label: l.officerUpdateMembers,
                colour: OfficerColours.members,
                onTap: () => _push(
                  MonthlyMembershipScreen(
                    api: store.monthlyMembership,
                    societyId: record.id,
                  ),
                ),
              ),
              _QuickAction(
                icon: Icons.upload_file_rounded,
                label: l.officerAddAudit,
                colour: OfficerColours.economy,
                onTap: permissions.canUploadAuditReport
                    ? () => _push(
                        DocumentUploadScreen(
                          record: record,
                          documentType: 'AUDIT_REPORT',
                        ),
                      )
                    : null,
              ),
              _QuickAction(
                icon: Icons.warning_amber_rounded,
                label: l.officerReportDisaster,
                colour: AppColors.danger,
                onTap: _reportDisaster,
              ),
              _QuickAction(
                key: const ValueKey('officer.addSocietyBusiness'),
                icon: Icons.add_business_rounded,
                label: l.officerAddSocietyBusiness,
                colour: OfficerColours.societyBusiness,
                onTap: _addSocietyBusiness(store),
              ),
              _QuickAction(
                key: const ValueKey('officer.addMemberBusiness'),
                icon: Icons.work_rounded,
                label: l.officerAddMemberBusiness,
                colour: OfficerColours.memberBusiness,
                onTap: _addMemberBusiness(store, record.id),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      MotionEntrance(
        id: 'officer.audit',
        order: 4,
        child: _LinkCard(
          title: l.officerSummaryAudit(summary.financialYear.label),
          subtitle: [
            summary.totalProfit != null && summary.totalExpenses != null
                ? l.officerFiguresAdded
                : l.officerFiguresMissing,
            summary.auditReport != null
                ? l.officerAuditUploaded
                : l.officerAuditMissing,
          ].join(' · '),
          attention:
              summary.totalProfit == null ||
              summary.totalExpenses == null ||
              summary.auditReport == null,
          onTap: overview,
        ),
      ),
      // Issue #276 (V6 M44n): incidents in the district, to offer help.
      const MotionEntrance(
        id: 'officer.nearby',
        order: 5,
        child: NearbyIncidentsLink(),
      ),
    ];
  }
}

/// Prototype M05 type scale (compact phone scale, as in the record screens).
abstract final class _HomeStyle {
  static const name = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w800,
    color: AppColors.ink,
  );
  static const meta = TextStyle(fontSize: 11.5, color: AppColors.muted);
  static const statLabel = TextStyle(fontSize: 11, color: AppColors.muted);
  static const statValue = TextStyle(
    fontSize: 21,
    fontWeight: FontWeight.w800,
    color: AppColors.pine,
    height: 1.15,
  );
  static const tileTitle = TextStyle(
    fontSize: 13.5,
    fontWeight: FontWeight.w700,
    color: AppColors.ink,
  );
  static const tileSubtitle = TextStyle(
    fontSize: 11,
    color: AppColors.muted,
    height: 1.35,
  );
}

class _SocietySummaryCard extends StatelessWidget {
  const _SocietySummaryCard({
    required this.record,
    required this.plan,
    required this.syncedAt,
    required this.onOpen,
    required this.onRequest,
  });

  final SocietyRecord record;
  final WorkPlan? plan;
  final DateTime? syncedAt;

  /// Opens Society Overview; the grade request and call links keep their own.
  final VoidCallback onOpen;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final request = record.openGradeRequest;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Semantics(
          hint: l.officerOpenOverview,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(record.nameEn, style: _HomeStyle.name),
                          ),
                          if (record.nameLocal != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              record.nameLocal!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ],
                          const SizedBox(height: 2),
                          // Says where the card leads (it opens the record).
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  l.officerSocietyOverview,
                                  style: _HomeStyle.meta.copyWith(
                                    color: AppColors.leaf,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: AppColors.leaf,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GradeBadge(record.grade, size: 30),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _Stat(
                        label: l.recMembers,
                        value: record.memberCount == null
                            ? '—'
                            : l.localeName == 'en'
                            ? record.memberCount.toString()
                            : l.number(record.memberCount!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Stat(
                        label: 'Exco',
                        value: '${record.exco.length}/$_excoSeats',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Stat(
                        label: plan == null
                            ? l.recTabWorkPlan
                            : l.officerPlanYear('${plan!.year}'),
                        value: plan?.activities.length.toString() ?? '—',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _StaffRows(record: record),
                if (request != null) ...[
                  const SizedBox(height: 12),
                  _GradeRequestBanner(request: request, onTap: onRequest),
                ],
                if (syncedAt != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.cloud_done_outlined,
                        size: 15,
                        color: AppColors.leaf,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l.officerSynced(
                            l.recordWhen(syncedAt!, DateTime.now()),
                          ),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.leaf,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Who looks after the society: the assigned SPC, how to reach them, and
/// the DM. The API sends the SPC's phone and email only to this
/// society's own officer; anything missing says so.
class _StaffRows extends StatelessWidget {
  const _StaffRows({required this.record});

  final SocietyRecord record;

  Future<void> _launch(BuildContext context, Uri uri, String fallback) async {
    var opened = false;
    try {
      opened = await launchUrl(uri);
    } on Exception {
      opened = false;
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(fallback)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final spc = record.staffWithRole(UserRole.programmeCoordinator);
    final dm = record.staffWithRole(UserRole.districtManager);
    final phone = spc?.phone;
    final email = spc?.email;
    final contactActions = [
      if (phone != null)
        _ContactButton(
          icon: Icons.call_rounded,
          tooltip: l.officerCallSpc(spc!.displayName),
          onPressed: () => _launch(
            context,
            Uri(scheme: 'tel', path: phone.replaceAll(' ', '')),
            l.officerCallFailed(phone),
          ),
        ),
      if (email != null)
        _ContactButton(
          icon: Icons.mail_outline_rounded,
          tooltip: l.officerEmailSpc(spc!.displayName),
          onPressed: () =>
              _launch(context, Uri(scheme: 'mailto', path: email), email),
        ),
    ];
    // Icons, labels and values in aligned columns; every row the height of
    // a touch target, so the spacing is even with or without buttons.
    TableRow row({
      required IconData icon,
      required Color colour,
      required String label,
      required String? value,
      required String empty,
      List<Widget> actions = const [],
    }) => TableRow(
      children: [
        Icon(icon, size: 17, color: colour),
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.inkSoft,
            ),
          ),
        ),
        Text(
          value ?? empty,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.3,
            color: value == null ? AppColors.muted : AppColors.ink,
            fontStyle: value == null ? FontStyle.italic : null,
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(mainAxisSize: MainAxisSize.min, children: actions),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8F4),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Table(
        key: const ValueKey('officer.staff'),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: const {
          0: FixedColumnWidth(26),
          1: IntrinsicColumnWidth(),
          2: FlexColumnWidth(),
          3: IntrinsicColumnWidth(),
        },
        children: [
          row(
            icon: Icons.support_agent_rounded,
            colour: OfficerColours.members,
            label: l.officerSpc,
            value: spc?.displayName,
            empty: l.recNotAssigned,
          ),
          row(
            icon: Icons.call_rounded,
            colour: AppColors.leaf,
            label: l.officerSpcContact,
            // Phone and email on their own lines, so neither breaks mid-way.
            value: [?phone, ?email].join('\n').ifEmpty,
            empty: spc == null ? l.recNotAssigned : l.officerNoContact,
            actions: contactActions,
          ),
          row(
            icon: Icons.badge_outlined,
            colour: OfficerColours.workPlan,
            label: l.officerDm,
            value: dm?.displayName,
            empty: l.recNotAssigned,
          ),
        ],
      ),
    );
  }
}

extension on String {
  String? get ifEmpty => isEmpty ? null : this;
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    padding: EdgeInsets.zero,
    icon: Icon(icon, size: 18, color: AppColors.leaf),
    onPressed: onPressed,
  );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 8, 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _HomeStyle.statLabel,
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: _HomeStyle.statValue),
          ),
        ],
      ),
    ),
  );
}

/// "Grade change B → A requested by S. Karunaratne. Waiting for HQ."
class _GradeRequestBanner extends StatelessWidget {
  const _GradeRequestBanner({required this.request, required this.onTap});

  final GradeRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFFFF4D6),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: Color(0xFFF0D98A)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 1),
              child: Icon(Icons.schedule, size: 13, color: AppColors.warning),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: styledSpans(
                    context.l10n.officerGradeRequest(
                      '${request.fromGrade ?? '–'} → ${request.toGrade}',
                      request.requestedBy.displayName,
                      styledSlot,
                    ),
                    TextSpan(
                      text: context.l10n.officerWaitingHq,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.warning,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Manage Your Society": a white section with its heading and actions.
class _ManageSection extends StatelessWidget {
  const _ManageSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('officer.manage'),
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

/// Home's actions, three to a row, or two when the labels need the room
/// (small phones, larger text).
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.actions});

  final List<_QuickAction> actions;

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

/// A Home action: a coloured tile with a familiar icon and a short label.
/// Without [onTap] it is shown dimmed, for people who may not do it.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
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

  /// The main action (Add Activity) is filled, as in M05.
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

/// Full-width card row that opens another screen.
class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.attention = false,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool attention;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: AppColors.line),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _HomeStyle.tileTitle),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: _HomeStyle.tileSubtitle.copyWith(
                      color: attention ? AppColors.warning : AppColors.muted,
                      fontWeight: attention ? FontWeight.w600 : null,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    ),
  );
}
