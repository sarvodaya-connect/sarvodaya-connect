import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../l10n/record_l10n.dart';
import '../models/society.dart';
import '../models/user.dart';
import '../motion/app_motion.dart';
import '../society_admin/assign_staff_screen.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/street_map.dart';
import '../widgets/state_views.dart';
import '../economy/economic_profile_tab.dart';
import '../economy/economy_models.dart' show EconomicProfile;
import '../economy/economy_summary_card.dart';
import 'annual_summary_screen.dart';
import 'document_upload_screen.dart';
import 'work_plan_view.dart';
import 'edit_society_screen.dart';
import 'grade_change_request_screen.dart';
import 'grade_requests_screen.dart';
import 'exco_screens.dart';
import 'family_count.dart';
import 'officer_view.dart';
import '../membership/monthly_membership_screens.dart';
import 'membership_widgets.dart';
import 'record_widgets.dart';
import 'society_record_api.dart';
import 'society_record_models.dart';

/// The society record's tabs, in order. Callers name a tab instead of
/// counting, so a new tab cannot send a link to the wrong one.
abstract final class RecordTab {
  static const overview = 0;
  static const membersExco = 1;

  /// Issue #146.
  static const economy = 2;
  static const workPlan = 3;
  static const documents = 4;
  static const history = 5;
  static const count = 6;
}

/// M06 society detail (with M06v view only and M06fx summary not added).
/// Tabs: Overview, Members & Exco, Village Economic Profile, Work plan,
/// Documents and History.
class SocietyRecordScreen extends StatefulWidget {
  const SocietyRecordScreen({
    super.key,
    required this.societyId,
    this.showBack = true,
    this.initialTab = RecordTab.overview,
    this.tab,
    this.onTabChanged,
  });

  final String societyId;

  /// False when the record is the Society Officer's home tab.
  final bool showBack;

  /// Tab shown first, one of [RecordTab].
  final int initialTab;

  /// Society Officer shell: the tab the bottom bar asks for. When it changes
  /// the record moves to it; [onTabChanged] reports the officer's own tab
  /// changes, so the bottom bar can follow.
  final int? tab;
  final ValueChanged<int>? onTabChanged;

  @override
  State<SocietyRecordScreen> createState() => _SocietyRecordScreenState();
}

class _SocietyRecordScreenState extends State<SocietyRecordScreen> {
  SocietyRecord? _record;
  SocietyRecordException? _error;
  bool _loading = true;

  /// Issue #163: the economic profile behind the Overview summary, loaded
  /// once and shared with the Village Economic Profile tab. Loaded apart from
  /// the record, so a failure here never hides the society record.
  EconomicProfile? _economy;
  SocietyRecordException? _economyError;
  bool _economyLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _loadEconomy();
    });
  }

  Future<void> _loadEconomy() async {
    if (_economyLoading) return;
    setState(() {
      _economyLoading = true;
      _economyError = null;
    });
    try {
      final profile = await DemoScope.read(context).economy
          .fetchProfile(widget.societyId);
      if (mounted) setState(() => _economy = profile);
    } on SocietyRecordException catch (error) {
      if (mounted) {
        setState(() {
          _economyError = error;
          // Ended access clears the figures instead of keeping them on show.
          if (error.status == 403 || error.status == 404) _economy = null;
        });
      }
    } finally {
      if (mounted) setState(() => _economyLoading = false);
    }
  }

  /// The tab reports each profile it loads, so the summary stays current.
  void _economyLoaded(EconomicProfile profile) {
    if (mounted) {
      setState(() {
        _economy = profile;
        _economyError = null;
      });
    }
  }

  /// The tab's own refresh was refused: the summary drops its figures too.
  void _economyAccessEnded(SocietyRecordException error) {
    if (mounted) {
      setState(() {
        _economy = null;
        _economyError = error;
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final record = await DemoScope.read(context).societyRecords
          .fetchRecord(widget.societyId);
      if (mounted) setState(() => _record = record);
    } on SocietyRecordException catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Opens a screen and reloads the record when it reports a saved change.
  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (changed == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final record = _record;
    final user = DemoScope.of(context).user!;
    return DefaultTabController(
      length: RecordTab.count,
      initialIndex: widget.tab ?? widget.initialTab,
      child: _RecordTabSync(
        tab: widget.tab,
        onChanged: widget.onTabChanged,
        child: Scaffold(
          appBar: AppBar(
            toolbarHeight: 58,
            automaticallyImplyLeading: widget.showBack,
            titleSpacing: widget.showBack ? 0 : 16,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record?.nameEn ?? l.recTitle,
                  style: RecordStyle.screenTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (record != null)
                  Text(
                    '${record.societyCode} · ${record.districtName}',
                    style: RecordStyle.screenSubtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
            actions: [
              if (record != null && record.permissions.canEdit)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: OutlinedButton.icon(
                    style: compactOutlinedStyle,
                    onPressed: () => _open(EditSocietyScreen(record: record)),
                    icon: const Icon(Icons.edit_outlined, size: 14),
                    label: Text(l.recEdit),
                  ),
                )
              else if (record != null)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Center(
                    child: RecordChip(l.recViewOnly, icon: Icons.lock_outline),
                  ),
                ),
            ],
            bottom: record == null
                ? null
                : PreferredSize(
                    preferredSize: const Size.fromHeight(40),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: AppColors.line),
                        ),
                      ),
                      child: TabBar(
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        labelPadding: EdgeInsets.symmetric(horizontal: 10),
                        labelColor: AppColors.ink,
                        unselectedLabelColor: AppColors.muted,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        unselectedLabelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        indicatorColor: AppColors.leaf,
                        indicatorWeight: 2.5,
                        dividerHeight: 0,
                        tabs: [
                          Tab(height: recordTabHeight, text: l.recTabOverview),
                          Tab(
                            height: recordTabHeight,
                            text: l.recTabMembersExco,
                          ),
                          Tab(height: recordTabHeight, text: l.recTabEconomy),
                          Tab(height: recordTabHeight, text: l.recTabWorkPlan),
                          Tab(height: recordTabHeight, text: l.recTabDocuments),
                          Tab(height: recordTabHeight, text: l.recTabHistory),
                        ],
                      ),
                    ),
                  ),
          ),
          body: _loading && record == null
              ? LoadingSkeleton(label: l.recLoading)
              : _error != null && record == null
              // The API answers 403 or 404 for a society outside the user's
              // scope; neither is shown as an error, and nothing is named.
              ? (_error!.status == 403 || _error!.status == 404)
                    ? NoAccessView(
                        title: l.recNoAccessSociety,
                        onBack: () => Navigator.maybePop(context),
                      )
                    : StateMessage(
                        icon: Icons.error_outline,
                        tone: StateTone.error,
                        isAlert: true,
                        title: l.recLoadError,
                        message: l.recNothingLost(l.recordError(_error!)),
                        primaryLabel: l.commonTryAgain,
                        onPrimary: _load,
                      )
              : Column(
                  children: [
                    ScopeBanner(record: record!, user: user),
                    Expanded(
                      child: TabBarView(
                        children: [
                          RefreshIndicator(
                            onRefresh: () =>
                                Future.wait([_load(), _loadEconomy()]),
                            child: _OverviewTab(
                              record: record,
                              open: _open,
                              economy: _economy,
                              economyError: _economyError,
                              economyLoading: _economyLoading,
                              reloadEconomy: _loadEconomy,
                            ),
                          ),
                          _ExcoTab(record: record, open: _open),
                          EconomicProfileTab(
                            societyId: record.id,
                            initialProfile: _economy,
                            sharedError: _economyError,
                            onLoaded: _economyLoaded,
                            onAccessEnded: _economyAccessEnded,
                          ),
                          _WorkPlanTab(record: record),
                          _DocumentsTab(record: record, open: _open),
                          _HistoryTab(societyId: record.id),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Height of each society record tab: a comfortable touch target (at least
/// 44 logical pixels), as in the V6 prototype.
const double recordTabHeight = 44;

const _gap = SizedBox(height: 10);

/// Issue #163: the Overview in the client's order. It summarises; viewing
/// and editing in detail stay in the other tabs and flows.
///
/// 1. Society information  2. Members  3. Address and location
/// 4. Office bearers  5. Grade  6. Annual financial summary
/// 7. Village Economic Profile
class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.record,
    required this.open,
    required this.economy,
    required this.economyError,
    required this.economyLoading,
    required this.reloadEconomy,
  });

  final SocietyRecord record;
  final Future<void> Function(Widget screen) open;
  final EconomicProfile? economy;
  final SocietyRecordException? economyError;
  final bool economyLoading;
  final VoidCallback reloadEconomy;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final permissions = record.permissions;
    final viewOnly = !permissions.canEdit;
    final summary = record.annualSummary;
    final now = DemoScope.of(context).now;
    final spc = record.staffWithRole(UserRole.programmeCoordinator);
    final officer = record.staffWithRole(UserRole.societyOfficer);
    final address = [
      [
        record.addressLine,
        if (record.dsDivision != null) '${record.dsDivision} DS',
      ].whereType<String>().join(', '),
      if (record.gnDivision != null) '${record.gnDivision} GN',
    ].where((part) => part.isNotEmpty).join(' · ');
    KeyValue staff(UserRole role) => KeyValue(
      role == UserRole.districtManager
          ? l.recRoleDistrictManager
          : role == UserRole.programmeCoordinator
          ? l.recAssignedSpc
          : l.recordRole(role),
      record.staffWithRole(role)?.displayName ?? l.recNotAssigned,
      missing: record.staffWithRole(role) == null,
    );
    void openTab(int tab) => DefaultTabController.of(context).animateTo(tab);

    return ListView(
      key: const PageStorageKey('record.overview'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      // The first sections enter once per society; refreshes and tab returns do not replay them.
      children: motionBlocks('record.${record.id}.overview', [
        // 1. Society information, with the staff responsible for it.
        RecordCard(
          key: const ValueKey('overview.society'),
          children: [
            Text(l.recSocietyName, style: RecordStyle.label),
            const SizedBox(height: 2),
            Text(record.nameEn, style: RecordStyle.value),
            if (record.nameLocal != null)
              Text(record.nameLocal!, style: RecordStyle.caption),
            const SizedBox(height: 12),
            KeyValueGrid([
              KeyValue(
                l.recSNumber,
                record.societyCode,
                trailing: const Icon(
                  Icons.lock_outline,
                  size: 12,
                  color: AppColors.muted,
                ),
              ),
              KeyValue(
                l.recLandline,
                record.landline ?? l.recNoLandline,
                missing: record.landline == null,
              ),
              // The full staff list stays with those who could see it before.
              if (viewOnly)
                KeyValue(
                  l.recAssignedSpc,
                  spc?.displayName ?? l.recNotAssigned,
                  missing: spc == null,
                )
              else
                for (final role in const [
                  UserRole.programmeCoordinator,
                  UserRole.societyOfficer,
                  UserRole.districtManager,
                  UserRole.deputyDistrictManager,
                ])
                  staff(role),
            ]),
            if (!viewOnly) ...[
              const SizedBox(height: 8),
              LockedNote(l.recAssignedByHq),
            ],
            // Issue #272: HQ, or the District Manager for this district, can
            // assign or change the staff, for example to finish later what
            // was left after creating the society.
            if (canAssignStaffHere(DemoScope.of(context).user, record)) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const ValueKey('overview.assignStaff'),
                // Through `open`, so the record reloads after a saved change.
                onPressed: () => open(
                  AssignStaffScreen(
                    societyId: record.id,
                    societyName: record.nameEn,
                  ),
                ),
                icon: const Icon(Icons.manage_accounts_outlined, size: 18),
                label: Text(
                  officer == null ? l.summAssignStaff : l.summChangeStaff,
                ),
              ),
            ],
          ],
        ),
        _gap,
        // 2. Members: the same card and figures as Members & Exco.
        KeyedSubtree(
          key: const ValueKey('overview.members'),
          child: MembershipCard(
            record: record,
            officerView: usesOfficerStyle(context),
            onMonthly: usesOfficerStyle(context)
                ? () => open(
                    MonthlyMembershipScreen(
                      api: DemoScope.of(context).monthlyMembership,
                      societyId: record.id,
                    ),
                  )
                : null,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const ValueKey('overview.openMembers'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => openTab(RecordTab.membersExco),
            child: Text(l.ovOpenMembers),
          ),
        ),
        // 3. Address and location (the map as before, for editors).
        RecordCard(
          key: const ValueKey('overview.address'),
          title: l.recAddressLocation,
          children: [
            Text(
              address.isEmpty ? l.recAddressNotRecorded : address,
              style: address.isEmpty
                  ? RecordStyle.body.copyWith(color: AppColors.muted)
                  : RecordStyle.body,
            ),
            if (!viewOnly &&
                record.latitude != null &&
                record.longitude != null) ...[
              const SizedBox(height: 10),
              SocietyStreetMap(
                height: 110,
                location: GeoLocation(
                  latitude: record.latitude!,
                  longitude: record.longitude!,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l.editCoordinates(
                  record.latitude!.toStringAsFixed(4),
                  record.longitude!.toStringAsFixed(4),
                ),
                style: RecordStyle.caption,
              ),
            ],
          ],
        ),
        _gap,
        // 4. Office bearers (the Members & Exco tab shows everyone).
        KeyedSubtree(
          key: const ValueKey('overview.officeBearers'),
          child: _OfficeBearersCard(record: record),
        ),
        _gap,
        // 5. Grade.
        KeyedSubtree(
          key: const ValueKey('overview.grade'),
          child: _GradeCard(record: record, open: open),
        ),
        _gap,
        // 6. Annual financial summary, with its year.
        KeyedSubtree(
          key: const ValueKey('overview.annual'),
          child: _AnnualSummaryCard(record: record, open: open),
        ),
        if (!summary.complete && viewOnly == false && officer == null) ...[
          // M06fx: a short status note under a summary not added yet.
          const SizedBox(height: 6),
          RecordCard(
            children: [
              KeyValueGrid([
                KeyValue(
                  l.recRoleSocietyOfficer,
                  l.recNotAssigned,
                  missing: true,
                ),
                KeyValue(
                  l.recLastUpdate,
                  record.lastChangeAt == null
                      ? l.recNoChanges
                      : l.recordWhen(record.lastChangeAt!, now),
                ),
              ]),
            ],
          ),
          const SizedBox(height: 6),
          Text(l.recSpcAddsFigures, style: RecordStyle.caption),
        ],
        _gap,
        // 7. Village Economic Profile.
        KeyedSubtree(
          key: const ValueKey('overview.economy'),
          child: EconomySummaryCard(
            profile: economy,
            error: economyError,
            loading: economyLoading,
            businessDescription: record.businessDescription,
            onRetry: reloadEconomy,
            onOpen: () => openTab(RecordTab.economy),
          ),
        ),
        if (viewOnly) ...[
          _gap,
          RecordNote(
            icon: Icons.lock_outline,
            message:
                permissions.viewOnlyReason ==
                    ViewOnlyReason.temporaryDistrictAccess
                ? l.recViewOnlyTemporary
                : l.recViewOnlyDm,
          ),
        ],
        if (record.lastChangeAt != null && record.lastChangeBy != null) ...[
          const SizedBox(height: 12),
          Text(
            l.recLastChangedBy(
              l.actor(record.lastChangeBy!),
              l.recordWhen(record.lastChangeAt!, now),
            ),
            style: RecordStyle.caption,
            textAlign: TextAlign.center,
          ),
        ],
      ]),
    );
  }
}

class _GradeCard extends StatelessWidget {
  const _GradeCard({required this.record, required this.open});

  final SocietyRecord record;
  final Future<void> Function(Widget screen) open;

  @override
  Widget build(BuildContext context) {
    final permissions = record.permissions;
    final l = context.l10n;
    final request = record.openGradeRequest;
    final now = DemoScope.of(context).now;
    return RecordCard(
      title: l.recGrade,
      // Sinhala's "set by headquarters" is long; it shortens rather than
      // pushing past the card's edge under large text.
      trailing: Flexible(child: LockedNote(l.recSetByHq)),
      children: [
        Row(
          children: [
            GradeBadge(record.grade),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.gradeFull(record.grade), style: RecordStyle.value),
                  if (record.gradeChangedAt != null)
                    Text(
                      l.recApprovedByHq(l.date(record.gradeChangedAt!)),
                      style: RecordStyle.caption,
                    )
                  else if (request == null)
                    Text(l.recNoOpenRequest, style: RecordStyle.caption),
                ],
              ),
            ),
          ],
        ),
        if (request != null) ...[
          const SizedBox(height: 10),
          Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => open(GradeRequestsScreen(record: record)),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF6DA),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFEFD98F)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.schedule,
                        size: 14,
                        color: AppColors.warning,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.recRequestWaiting(request.change),
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.warning,
                            ),
                          ),
                          Text(
                            l.recSentBy(
                              l.actor(request.requestedBy),
                              l.recordWhen(request.requestedAt, now),
                            ),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ] else if (record.gradeChangedAt != null) ...[
          const SizedBox(height: 4),
          Text(l.recNoOpenRequest, style: RecordStyle.caption),
        ],
        // M06q opens from the request box while one is waiting.
        if (request == null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (permissions.canRequestGradeChange)
                OutlinedButton(
                  style: compactOutlinedStyle,
                  onPressed: () =>
                      open(GradeChangeRequestScreen(record: record)),
                  child: Text(l.recRequestChange),
                ),
              TextButton(
                style: compactTextStyle,
                onPressed: () => open(GradeRequestsScreen(record: record)),
                child: Text(l.recEarlierRequests),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// M06 (2 of 2): the three office bearers and the Exco count.
class _OfficeBearersCard extends StatelessWidget {
  const _OfficeBearersCard({required this.record});

  final SocietyRecord record;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String bearer(String office) =>
        record.exco
            .where((member) => member.position == office)
            .firstOrNull
            ?.fullName ??
        l.recNotChosen;
    final status = record.excoStatus;
    final complete = status.complete;
    return RecordCard(
      title: l.recOfficeBearers,
      // The link wraps under large text in Sinhala and Tamil rather than
      // pushing past the card's edge.
      trailing: record.exco.isEmpty
          ? null
          : Flexible(
              child: InkWell(
                onTap: () =>
                    DefaultTabController.of(context)
                        .animateTo(RecordTab.membersExco),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        l.recAllMembers(record.exco.length),
                        style: RecordStyle.link,
                        textAlign: TextAlign.end,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: AppColors.leaf,
                    ),
                  ],
                ),
              ),
            ),
      children: [
        KeyValueGrid([
          KeyValue(l.recOfficePresident, bearer('President')),
          KeyValue(l.recOfficeSecretary, bearer('Secretary')),
          KeyValue(l.recOfficeTreasurer, bearer('Treasurer')),
          KeyValue(
            'Exco',
            complete ? l.recExcoComplete : l.excoShort(status),
            missing: !complete,
            trailing: complete
                ? const Icon(Icons.check, size: 13, color: AppColors.leaf)
                : null,
          ),
        ]),
      ],
    );
  }
}

/// M06 annual financial summary card, or M06fx when the year is incomplete.
class _AnnualSummaryCard extends StatelessWidget {
  const _AnnualSummaryCard({required this.record, required this.open});

  final SocietyRecord record;
  final Future<void> Function(Widget screen) open;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final summary = record.annualSummary;
    final permissions = record.permissions;
    final report = summary.auditReport;
    final figuresMissing = !summary.figuresAdded;
    final now = DemoScope.of(context).now;

    Widget tile(String label, double? value, {required bool profit}) =>
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 70),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
            decoration: BoxDecoration(
              color: value == null
                  ? AppColors.surface
                  : profit
                  ? const Color(0xFFEFF7F0)
                  : const Color(0xFFFFF8E8),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: value == null
                    ? AppColors.line
                    : profit
                    ? const Color(0xFFBFDCC6)
                    : const Color(0xFFEFD89A),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: RecordStyle.label),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value == null ? l.rdNotAddedYet : l.recordMoney(value),
                    style: TextStyle(
                      fontSize: value == null ? 13 : 16,
                      fontWeight: FontWeight.w800,
                      color: value == null
                          ? const Color(0xFF9AA39D)
                          : profit
                          ? AppColors.pine
                          : const Color(0xFF8A6400),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );

    return RecordCard(
      color: figuresMissing ? const Color(0xFFFFFCF2) : AppColors.surface,
      borderColor: figuresMissing ? const Color(0xFFEFD98F) : AppColors.line,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                l.rdAnnualCardTitle(summary.financialYear.label),
                style: RecordStyle.cardTitle,
              ),
            ),
            if (figuresMissing)
              RecordChip(l.rdNotAddedBadge, tone: ChipTone.warning)
            else if (permissions.canEditAnnualSummary)
              Semantics(
                button: true,
                label: l.rdEditFigures,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => open(AnnualSummaryScreen(record: record)),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.edit_outlined,
                          size: 13,
                          color: AppColors.leaf,
                        ),
                        const SizedBox(width: 3),
                        Text(l.recEdit, style: RecordStyle.link),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              tile(l.rdProfit, summary.totalProfit, profit: true),
              const SizedBox(width: 8),
              tile(l.rdExpenses, summary.totalExpenses, profit: false),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Icon(
              Icons.insert_drive_file_outlined,
              size: 18,
              color: AppColors.inkSoft,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.rdAuditCard(summary.financialYear.label),
                    style: RecordStyle.value,
                  ),
                  Text(
                    report == null
                        ? l.rdNotUploadedYet
                        : '${report.fileName.toLowerCase().endsWith('.pdf') ? 'PDF' : l.rdPhoto} · ${l.rdUploadedBy(l.recordWhen(report.uploadedAt, now), report.uploadedBy.displayName)}',
                    style: RecordStyle.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            report == null
                ? RecordChip(l.rdMissing, tone: ChipTone.danger)
                : RecordChip(l.roleAuditsUploaded, tone: ChipTone.success),
          ],
        ),
        if ((figuresMissing && permissions.canEditAnnualSummary) ||
            (report == null && permissions.canUploadAuditReport)) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (figuresMissing && permissions.canEditAnnualSummary)
                FilledButton.icon(
                  style: compactFilledStyle,
                  onPressed: () => open(AnnualSummaryScreen(record: record)),
                  icon: const Icon(Icons.add, size: 15),
                  label: Text(l.rdAddFigures),
                ),
              if (report == null && permissions.canUploadAuditReport)
                OutlinedButton.icon(
                  style: compactOutlinedStyle,
                  onPressed: () => open(
                    DocumentUploadScreen(
                      record: record,
                      documentType: 'AUDIT_REPORT',
                    ),
                  ),
                  icon: const Icon(Icons.upload_outlined, size: 15),
                  label: Text(l.rdUploadAudit),
                ),
            ],
          ),
        ],
        if (summary.lastChange != null) ...[
          const SizedBox(height: 10),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Text(
            l.rdLastUpdated(
              l.actor(summary.lastChange!.updatedBy),
              l.date(summary.lastChange!.updatedAt),
            ),
            style: RecordStyle.caption,
          ),
        ],
      ],
    );
  }
}

/// V5 M07 / M07s: the 25 Exco members, office bearers first. Tapping a
/// member opens M07v; people who may edit can change an office (M07o).
class _ExcoTab extends StatefulWidget {
  const _ExcoTab({required this.record, required this.open});

  final SocietyRecord record;
  final Future<void> Function(Widget screen) open;

  @override
  State<_ExcoTab> createState() => _ExcoTabState();
}

class _ExcoTabState extends State<_ExcoTab> {
  String _query = '';
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final record = widget.record;
    final members = [...record.exco]
      ..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));
    final canEdit = record.permissions.canEdit;
    // Sarvodaya's Society Officer changes: coloured figures, the family
    // total, a compact monthly link and the personal details note under the
    // Exco list. Other roles keep this tab as it was.
    final officerView = isSocietyOfficerView(context);
    final styled = usesOfficerStyle(context);
    void monthly() => widget.open(
      MonthlyMembershipScreen(
        api: DemoScope.of(context).monthlyMembership,
        societyId: record.id,
      ),
    );
    // Issue #143: the society's members come first, then the 25 Exco seats.
    final membership = motionBlocks('record.${record.id}.membersExco', [
      MembershipCard(
        record: record,
        // The SPC's card follows the officer's style.
        officerView: styled,
        // The officer updates these figures through Monthly Membership,
        // inside the card; other roles who may edit keep the Edit button.
        onEdit: canEdit && !officerView
            ? () => widget.open(EditMembershipScreen(record: record))
            : null,
        onMonthly: styled ? monthly : null,
      ),
      if (officerView) ...[
        const SizedBox(height: 10),
        FamilyCountCard(
          record: record,
          onEdit: canEdit
              ? () => widget.open(EditFamiliesScreen(record: record))
              : null,
        ),
      ],
      if (!styled) ...[
        const SizedBox(height: 10),
        // Issue #273 (V6 M06mm): the monthly submission and its history.
        MonthlyMembershipLink(onTap: monthly),
      ],
      const SizedBox(height: 18),
      Semantics(
        header: true,
        child: Text(l.memExcoSection, style: RecordStyle.sectionLabel),
      ),
      const SizedBox(height: 8),
    ]);
    if (members.isEmpty && !canEdit) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          ...membership,
          StateMessage(
            icon: Icons.groups_outlined,
            title: l.excoNoneTitle,
            message: l.excoNoneBody,
          ),
        ],
      );
    }
    final emptySeats = emptyExcoSeats(members);
    final query = _query.trim().toLowerCase();
    bool matches(ExcoMember m) =>
        query.isEmpty ||
        m.fullName.toLowerCase().contains(query) ||
        (m.profession ?? '').toLowerCase().contains(query);
    final others = members
        .where((m) => !m.isOfficeBearer && matches(m))
        .toList();
    final shownOthers = _showAll || query.isNotEmpty
        ? others
        : others.take(8).toList();
    // The API's completion: 25 seats, the seat groups and the three offices.
    final status = record.excoStatus;
    final complete = status.complete;
    final toFill = emptySeats.length;

    final personalNote = RecordNote(
      key: const ValueKey('exco.personalNote'),
      icon: Icons.shield_outlined,
      tone: NoteTone.success,
      message: l.excoPersonal(record.nameEn, l.excoAccessNote(record)),
    );

    Widget row(ExcoMember member, {String? office}) => InkWell(
      onTap: () =>
          widget.open(ExcoMemberScreen(record: record, member: member)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: AppColors.mint,
              child: Text(
                initialsOf(member.fullName),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.forest,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(member.fullName, style: RecordStyle.value),
                  Text(
                    [
                      if (member.dateOfBirth != null)
                        l.excoYears(
                          ageFrom(member.dateOfBirth!, DateTime.now()),
                        )
                      else if (member.age != null)
                        l.excoYears(member.age!),
                      if (member.profession != null) member.profession!,
                    ].join(' · '),
                    style: RecordStyle.caption,
                  ),
                ],
              ),
            ),
            if (office != null)
              // Longer Sinhala and Tamil labels scale down rather than overflow.
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RecordChip(l.office(office), tone: ChipTone.info),
                      if (canEdit)
                        TextButton(
                          onPressed: () => widget.open(
                            ChooseOfficeBearerScreen(
                              record: record,
                              office: office,
                            ),
                          ),
                          child: Text(l.excoChange),
                        ),
                    ],
                  ),
                ),
              )
            else
              const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );

    List<Widget> officeRow(String office) {
      final holder = members.where((m) => m.position == office).firstOrNull;
      if (holder != null) {
        return matches(holder) ? [row(holder, office: office)] : [];
      }
      return [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            l.excoOfficeNotChosen(l.office(office)),
            style: RecordStyle.value,
          ),
          trailing: canEdit
              ? TextButton(
                  onPressed: () => widget.open(
                    ChooseOfficeBearerScreen(record: record, office: office),
                  ),
                  child: Text(l.excoChoose),
                )
              : null,
        ),
      ];
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        ...membership,
        Row(
          children: [
            Expanded(
              child: Text(
                complete ? l.excoAllFilled : l.excoEntered(members.length),
                style: RecordStyle.cardTitle,
              ),
            ),
            RecordChip(
              complete
                  ? l.recExcoShortComplete
                  : toFill > 0
                  ? l.excoIncompleteToFill(toFill)
                  : l.excoIncomplete,
              tone: complete ? ChipTone.success : ChipTone.warning,
            ),
          ],
        ),
        if (!complete) ...[
          const SizedBox(height: 8),
          RecordNote(
            icon: Icons.info_outline,
            title: l.excoIncompleteTitle,
            // What is missing, in the API's words (seats, groups, offices).
            // Those sentences stay as the API sends them until phase 9.
            message: [
              ...status.problems,
              if (canEdit && toFill > 0)
                l.excoAddUnderEmpty
              else if (canEdit && status.missingOffices.isNotEmpty)
                l.excoChooseUnderOffices
              else if (!canEdit)
                l.excoOfficerCompletes,
            ].join(' '),
          ),
        ],
        if (!officerView) ...[const SizedBox(height: 10), personalNote],
        const SizedBox(height: 10),
        TextField(
          decoration: InputDecoration(
            hintText: l.excoSearch,
            prefixIcon: const Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 12),
        Text(l.excoOfficeBearersSection, style: RecordStyle.sectionLabel),
        const SizedBox(height: 6),
        RecordCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          children: [for (final office in officeBearers) ...officeRow(office)],
        ),
        const SizedBox(height: 12),
        Text(
          l.excoMembersSection(others.length),
          style: RecordStyle.sectionLabel,
        ),
        const SizedBox(height: 6),
        RecordCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          children: [
            if (others.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(l.excoNoMatch, style: RecordStyle.caption),
              ),
            for (final member in shownOthers) row(member),
          ],
        ),
        if (shownOthers.length < others.length)
          TextButton(
            onPressed: () => setState(() => _showAll = true),
            child: Text(l.excoShowAll(others.length)),
          ),
        if (canEdit && emptySeats.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            l.excoEmptySeats(emptySeats.length),
            style: RecordStyle.sectionLabel,
          ),
          const SizedBox(height: 6),
          RecordCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            children: [
              for (final seat in emptySeats)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    l.excoSeat(seat.seatNumber),
                    style: RecordStyle.value,
                  ),
                  subtitle: Text(
                    l.seatGroup(seat.seatType),
                    style: RecordStyle.caption,
                  ),
                  trailing: TextButton(
                    onPressed: () => widget.open(
                      ExcoMemberFormScreen(
                        record: record,
                        member: seat,
                        replace: true,
                      ),
                    ),
                    child: Text(
                      l.excoAdd,
                      semanticsLabel: l.excoAddToSeat(seat.seatNumber),
                    ),
                  ),
                ),
            ],
          ),
        ],
        // The Society Officer's personal details note sits under the list.
        if (officerView) ...[const SizedBox(height: 12), personalNote],
      ],
    );
  }
}

/// Loads one tab's data with the standard loading, error and empty states.
class _AsyncTab<T> extends StatefulWidget {
  const _AsyncTab({
    super.key,
    required this.load,
    required this.builder,
    required this.loadingLabel,
    required this.errorTitle,
    required this.motionId,
  });

  final Future<T> Function(SocietyRecordApi api) load;

  /// Stable entrance id: the loaded content enters once, not on refresh.
  final String motionId;
  final Widget Function(BuildContext context, T data, VoidCallback reload)
  builder;
  final String loadingLabel;
  final String errorTitle;

  @override
  State<_AsyncTab<T>> createState() => _AsyncTabState<T>();
}

class _AsyncTabState<T> extends State<_AsyncTab<T>>
    with AutomaticKeepAliveClientMixin {
  T? _data;
  SocietyRecordException? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await widget.load(DemoScope.read(context).societyRecords);
      if (mounted) setState(() => _data = data);
    } on SocietyRecordException catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = context.l10n;
    if (_error != null) {
      return StateMessage(
        icon: Icons.error_outline,
        tone: StateTone.error,
        isAlert: true,
        title: widget.errorTitle,
        message: l.recNothingLost(l.recordError(_error!)),
        primaryLabel: l.commonTryAgain,
        onPrimary: _load,
      );
    }
    final data = _data;
    if (data == null) return LoadingSkeleton(label: widget.loadingLabel);
    return MotionEntrance(
      id: widget.motionId,
      child: RefreshIndicator(
        onRefresh: _load,
        child: widget.builder(context, data, _load),
      ),
    );
  }
}

class _WorkPlanTab extends StatelessWidget {
  const _WorkPlanTab({required this.record});

  final SocietyRecord record;

  @override
  Widget build(BuildContext context) => _AsyncTab<WorkPlan>(
    motionId: 'record.${record.id}.workPlan',
    load: (api) => api.fetchWorkPlan(record.id),
    loadingLabel: context.l10n.wpLoading,
    errorTitle: context.l10n.wpLoadFailed,
    builder: (context, plan, reload) => WorkPlanView(
      plan: plan,
      societyId: record.id,
      societyName: record.nameEn,
      spcName: record.staff
          .where((member) => member.role == UserRole.programmeCoordinator)
          .firstOrNull
          ?.displayName,
      reload: reload,
    ),
  );
}

/// M13 documents: the four annual Registrar documents for the year, then
/// every society file.
class _DocumentsTab extends StatelessWidget {
  const _DocumentsTab({required this.record, required this.open});

  final SocietyRecord record;
  final Future<void> Function(Widget screen) open;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final now = DemoScope.of(context).now;
    final canUpload = uploadableDocumentTypes(record.permissions).isNotEmpty;
    return _AsyncTab<(RegistrarDocuments, List<RecordDocument>)>(
      motionId: 'record.${record.id}.documents',
      load: (api) async => (
        await api.fetchRegistrarDocuments(record.id),
        await api.fetchDocuments(record.id),
      ),
      loadingLabel: l.rdLoadingDocs,
      errorTitle: l.rdDocumentsError,
      builder: (context, data, reload) {
        final (registrar, documents) = data;
        final annualIds = {
          for (final document in registrar.documents.values) ?document?.id,
        };
        final others = documents
            .where((d) => !annualIds.contains(d.id))
            .toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            if (canUpload) ...[
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  style: compactFilledStyle,
                  onPressed: () async {
                    await open(DocumentUploadScreen(record: record));
                    reload();
                  },
                  icon: const Icon(Icons.upload_outlined, size: 15),
                  label: Text(l.rdUpload),
                ),
              ),
              const SizedBox(height: 8),
            ],
            RecordCard(
              color: const Color(0xFFF3F8F3),
              children: [
                Text(
                  l.rdAnnualDocs(registrar.yearLabel),
                  style: RecordStyle.cardTitle,
                ),
                Text(
                  l.rdUploadedCount(
                    l.number(registrar.submitted),
                    l.number(registrarDocumentTypes.length),
                  ),
                  style: RecordStyle.caption,
                ),
                const SizedBox(height: 8),
                for (final (index, type) in registrarDocumentTypes.indexed)
                  _RegistrarRow(
                    number: index + 1,
                    type: type,
                    document: registrar.documents[type],
                    now: now,
                    onUpload:
                        canUpload &&
                            uploadableDocumentTypes(record.permissions)
                                .contains(type)
                        ? () async {
                            await open(
                              DocumentUploadScreen(
                                record: record,
                                documentType: type,
                                financialYear: registrar.startYear,
                              ),
                            );
                            reload();
                          }
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(l.rdAll, style: RecordStyle.sectionLabel),
            const SizedBox(height: 6),
            if (others.isEmpty)
              Text(l.rdNoOthers, style: RecordStyle.body)
            else
              RecordCard(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final (index, document) in others.indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Icon(
                            document.documentType == 'ACTIVITY_EVIDENCE'
                                ? Icons.photo_outlined
                                : Icons.insert_drive_file_outlined,
                            size: 18,
                            color: AppColors.inkSoft,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(document.title, style: RecordStyle.value),
                                Text(
                                  [
                                    document.financialYearLabel ??
                                        l.documentType(document.documentType),
                                    if (document.uploadedAt != null)
                                      l.date(document.uploadedAt!),
                                  ].join(' · '),
                                  style: RecordStyle.caption,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            const SizedBox(height: 10),
            Text(
              l.rdPrivateDocs,
              style: RecordStyle.caption,
              textAlign: TextAlign.center,
            ),
          ],
        );
      },
    );
  }
}

/// One of the four Registrar documents: uploaded with who and when, or
/// "Not submitted".
class _RegistrarRow extends StatelessWidget {
  const _RegistrarRow({
    required this.number,
    required this.type,
    required this.document,
    required this.now,
    this.onUpload,
  });

  final int number;
  final String type;
  final RegistrarDocument? document;
  final DateTime now;
  final VoidCallback? onUpload;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final document = this.document;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: document != null ? const Color(0xFFE4F1E6) : AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: AppColors.mint,
            child: Text(
              l.number(number),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.forest,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.documentType(type), style: RecordStyle.value),
                Text(
                  document == null
                      ? l.rdSubmitted
                      : [
                          '${document.fileName} · ${l.recordFileSize(document.sizeBytes)}',
                          l.rdUploadedBy(
                            l.recordWhen(document.uploadedAt, now),
                            l.actor(document.uploadedBy),
                          ),
                          if (!document.canOpen) l.rdOnlyDmHq,
                        ].join('\n'),
                  style: RecordStyle.caption,
                ),
                if (document == null && onUpload != null)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                    ),
                    onPressed: onUpload,
                    child: Text(l.rdUpload),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          document != null
              ? RecordChip(l.roleAuditsUploaded, tone: ChipTone.success)
              : RecordChip(l.rdSubmitted, tone: ChipTone.danger),
        ],
      ),
    );
  }
}

/// The history filters: the API's category, and its label in the language.
List<(String?, String)> _historyFilters(AppLocalizations l) => [
  (null, l.recHistoryAll),
  ('SOCIETY', l.recHistorySociety),
  ('EXCO', l.navExco),
  ('WORK_PLAN', l.recTabWorkPlan),
  ('ANNUAL_SUMMARY', l.recHistoryAnnual),
  ('GRADE', l.recGrade),
];

/// M06h change history: every change with who made it and when.
class _HistoryTab extends StatefulWidget {
  const _HistoryTab({required this.societyId});

  final String societyId;

  @override
  State<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<_HistoryTab> {
  String? _category;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final now = DemoScope.of(context).now;
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            children: [
              for (final (value, label) in _historyFilters(l))
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _category == value,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    shape: const StadiumBorder(),
                    side: BorderSide(
                      color: _category == value
                          ? AppColors.forest
                          : AppColors.line,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: _category == value
                          ? Colors.white
                          : AppColors.inkSoft,
                    ),
                    onSelected: (_) => setState(() => _category = value),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: _AsyncTab<List<HistoryEvent>>(
            key: ValueKey(_category),
            motionId: 'record.${widget.societyId}.history.$_category',
            load: (api) =>
                api.fetchHistory(widget.societyId, category: _category),
            loadingLabel: l.recHistoryLoading,
            errorTitle: l.recHistoryError,
            builder: (context, events, _) => ListView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              children: [
                if (events.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Text(
                      l.recHistoryNone,
                      textAlign: TextAlign.center,
                      style: RecordStyle.body,
                    ),
                  )
                else
                  RecordCard(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    children: [
                      for (final (index, event) in events.indexed)
                        RecordTimelineEntry(
                          // The API writes the summary, so it stays as sent.
                          title: event.summary,
                          detail:
                              '${l.actor(event.actor)} · ${l.recordWhen(event.occurredAt, now)}',
                          ringColor: event.category == 'GRADE'
                              ? AppColors.orangeChanged
                              : AppColors.forest,
                          last: index == events.length - 1,
                        ),
                    ],
                  ),
                const SizedBox(height: 10),
                Text(
                  l.recHistoryFooter,
                  style: RecordStyle.caption,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Issue #272: HQ assigns staff anywhere; a District Manager only in their
/// own district. The server checks again.
bool canAssignStaffHere(AuthenticatedUser? user, SocietyRecord record) {
  if (user == null) return false;
  if (user.roles.contains(UserRole.hqAdmin)) return true;
  return user.roles.contains(UserRole.districtManager) &&
      record.districtId != null &&
      user.districtIds.contains(record.districtId);
}

/// Keeps the record's tabs and the Society Officer's bottom bar in step:
/// moves to [tab] when the bar changes it, and reports the officer's own
/// tab changes through [onChanged].
class _RecordTabSync extends StatefulWidget {
  const _RecordTabSync({
    required this.tab,
    required this.onChanged,
    required this.child,
  });

  final int? tab;
  final ValueChanged<int>? onChanged;
  final Widget child;

  @override
  State<_RecordTabSync> createState() => _RecordTabSyncState();
}

class _RecordTabSyncState extends State<_RecordTabSync> {
  TabController? _controller;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = DefaultTabController.of(context);
    if (controller == _controller) return;
    _controller?.removeListener(_changed);
    _controller = controller..addListener(_changed);
  }

  @override
  void didUpdateWidget(_RecordTabSync oldWidget) {
    super.didUpdateWidget(oldWidget);
    final tab = widget.tab;
    final controller = _controller;
    // Only a new request moves the tabs: a rebuild for another reason (a
    // load finishing mid-animation) must not undo the officer's own choice.
    if (tab == null || tab == oldWidget.tab) return;
    if (controller == null || controller.index == tab) return;
    // Offscreen (another bottom tab is showing) there is nothing to animate.
    if (TickerMode.valuesOf(context).enabled) {
      controller.animateTo(tab);
    } else {
      controller.index = tab;
    }
  }

  void _changed() {
    final controller = _controller!;
    if (controller.indexIsChanging || controller.index == widget.tab) return;
    widget.onChanged?.call(controller.index);
  }

  @override
  void dispose() {
    _controller?.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
