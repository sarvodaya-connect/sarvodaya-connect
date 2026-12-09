import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../incidents/assessment_queue.dart' show newClientMutationId;
import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../society_record/record_widgets.dart';
import '../theme/app_theme.dart';
import '../widgets/count_field.dart' show parseCount;
import '../widgets/state_views.dart';
import 'membership_palette.dart';
import 'monthly_membership_api.dart';

/// Issue #273 copy (V6 M06mm, M06mc, M06ms, M06mr, M06mrs, M06mrv), in
/// English for now. Sinhala and Tamil follow in #108, which moves these
/// strings into the catalogs; numbers and dates already follow the language.
abstract final class MembershipText {
  static const title = 'Monthly Membership';
  static const linkSubtitle = 'Members by age and gender, each month';
  static const reportingMonth = 'Reporting Month';
  static const thisMonth = 'This Month';
  // Sarvodaya's approved labels: Male and Female are members aged 18 and
  // over (anyone who has turned 18), then the 0–17 groups.
  static const male18 = 'Male';
  static const female18 = 'Female';
  static const maleUnder18 = 'Male 0–17';
  static const femaleUnder18 = 'Female 0–17';
  static const male18Short = 'Male';
  static const female18Short = 'Female';
  static const totalMembers = 'Total Members';
  static const totalCaps = 'Total Members';
  static const total = 'Total';
  static const countError = 'Enter a whole number from 0 to 100,000';
  static const excoTitle = 'Executive Committee Is Separate';
  static const excoBody =
      'The 25 Executive Committee seats are recorded in Exco members. They are not added to these membership totals.';
  static const cancel = 'Cancel';
  static const checkAgain = 'Check Again';
  static const submit = 'Submit';
  static const lockedAfterSend =
      'Once sent, the count is locked. Your SPC sees it straight away.';
  static const submitted = 'Submitted';
  static const corrected = 'Corrected';
  static const lockedNote = 'Locked. Ask your SPC to correct it.';
  static const requestCorrection = 'Request a Correction';
  static const backToSociety = 'Back to My Society';
  static const membershipSent = 'Membership Sent';
  static const notSubmittedTitle = 'Not Submitted Yet';
  static const notSubmittedBody =
      'The Society Officer has not sent this month’s count.';
  static const history = 'Earlier Months';
  static const firstSent = 'As First Sent';
  static const viewDetails = 'View Details and History';
  static const profileTitle = 'Before Monthly Reporting';
  static const profileNote =
      'Recorded without an age-by-gender split. No figures are guessed.';
  static const loadFailed = "Couldn't Load Monthly Membership";
  static const retry = 'Try Again';
  static const somethingWrong = 'Something went wrong. Try again.';
  // M06mr / M06mrs
  static const correctionTitle = 'Request a Correction';
  static const whichCount = 'Which Count Is Wrong?';
  static const chooseCount = 'Choose the count that is wrong';
  static const sentLabel = 'Sent';
  static const correctNumber = 'Correct Number';
  static const sameNumber = 'Enter a different number from the one sent';
  static const whyChange = 'Why Does It Need Changing?';
  static const newTotal = 'New Total';
  static const whoApproves = 'Who Approves This';
  static const sendToSpc = 'Send to SPC';
  static const correctionSentTitle = 'Correction Sent';
  static const correctionSentHeading = 'Correction Sent to Your SPC';
  static const correctionSentBody =
      'Your SPC will approve or decline it. You will get a notification either way.';
  static const correctionRequest = 'Correction Request';
  static const waitingForSpc = 'Waiting for SPC';
  static const done = 'Done';
  // M06mrv
  static const correctionsTitle = 'Membership Corrections';
  static const correctionsSubtitle = 'Counts your societies asked to change';
  static const noCorrections = 'Nothing to Review';
  static const noCorrectionsBody = 'Corrections from your societies show here.';
  static const reviewTitle = 'Membership Correction';
  static const countCol = 'Count';
  static const sentCol = 'Sent';
  static const correctedCol = 'Corrected';
  static const reason = 'Reason';
  static const onlyYou = 'Only You Can Approve This';
  static const decline = 'Decline';
  static const approve = 'Approve Correction';
  static const declineTitle = 'Decline This Correction?';
  static const declineReason = 'Tell the Society Officer Why';
  static const declineNeedsReason = 'Say why the correction is declined';
  static const approved = 'Correction approved';
  static const declined = 'Correction declined';

  static String countHeading(String month) =>
      'How Many Members at the End of $month?';
  static String submitCount(String month) => 'Submit $month Count';
  static String submitQuestion(String month) => 'Submit the $month Count?';
  static String lockNote(String month) =>
      'One update per month. After you submit, $month is locked. To change it, ask your SPC for a correction.';
  static String sentHeading(String month) => '$month Membership Sent';
  static String sentAt(String at) => 'Sent $at. Your SPC can see it now.';
  static String nextOpens(String next) =>
      'One update per month. $next opens on 1 $next.';
  static String previous(String total, String month, String change) =>
      'Calculated · $total in $month ($change)';
  static String members(String count) => '$count members';
  static String newTotalLine(String now, String was) =>
      '$now members (was $was)';
  static String approverNote(String month, String total) =>
      'Your SPC checks the correction. Until then, the $month count stays at $total.';
  static String charactersUsed(String used) =>
      'At least 10 characters · $used used';
  static String correctionLine(String group, String from, String to) =>
      '$group: $from → $to';
  static String totalChange(String from, String to, String at) =>
      'Total $from → $to · sent $at';
  static String asksToChange(String name, String month) =>
      '$name asks to change the $month count';
  static String sentBy(String at) => 'Society Officer · sent $at';
  static String approveNote(String month, String total) =>
      'Approving updates the $month count and the society’s member total. Declining keeps $total and tells the Society Officer why.';
  static String status(MembershipCorrectionStatus status) => switch (status) {
    MembershipCorrectionStatus.pending => waitingForSpc,
    MembershipCorrectionStatus.approved => 'Approved',
    MembershipCorrectionStatus.rejected => 'Declined',
  };
}

/// The four groups: Male and Female first, the 0–17 groups below, each with
/// its colour and icon (see [MembershipPalette]).
const membershipGroups = [
  (
    key: 'male18Plus',
    label: MembershipText.male18,
    color: MembershipPalette.male,
    icon: MembershipPalette.maleIcon,
  ),
  (
    key: 'female18Plus',
    label: MembershipText.female18,
    color: MembershipPalette.female,
    icon: MembershipPalette.femaleIcon,
  ),
  (
    key: 'maleUnder18',
    label: MembershipText.maleUnder18,
    color: MembershipPalette.maleYoung,
    icon: MembershipPalette.maleYoungIcon,
  ),
  (
    key: 'femaleUnder18',
    label: MembershipText.femaleUnder18,
    color: MembershipPalette.femaleYoung,
    icon: MembershipPalette.femaleYoungIcon,
  ),
];

int countOf(MembershipCounts c, String key) => switch (key) {
  'male18Plus' => c.male18Plus,
  'female18Plus' => c.female18Plus,
  'maleUnder18' => c.maleUnder18,
  _ => c.femaleUnder18,
};

MembershipCounts _withCount(MembershipCounts c, String key, int value) =>
    MembershipCounts(
      male18Plus: key == 'male18Plus' ? value : c.male18Plus,
      female18Plus: key == 'female18Plus' ? value : c.female18Plus,
      maleUnder18: key == 'maleUnder18' ? value : c.maleUnder18,
      femaleUnder18: key == 'femaleUnder18' ? value : c.femaleUnder18,
    );

/// A whole percentage of the total, 0 when there are no members.
int percentOf(int value, int total) =>
    total == 0 ? 0 : (value * 100 / total).round();

DateTime _monthDate(String month) => DateTime.utc(
  int.parse(month.substring(0, 4)),
  int.parse(month.substring(5, 7)),
);

String _format(BuildContext context, String pattern, DateTime date) {
  try {
    return DateFormat(pattern, context.l10n.localeName).format(date);
  } catch (_) {
    return DateFormat(pattern).format(date);
  }
}

/// "November 2026" in the chosen language.
String membershipMonthLabel(BuildContext context, String month) =>
    _format(context, 'MMMM y', _monthDate(month));

/// "November", for sentences.
String membershipMonthName(BuildContext context, String month) =>
    _format(context, 'MMMM', _monthDate(month));

String _nextMonth(String month) {
  final d = _monthDate(month);
  final next = DateTime.utc(d.year, d.month + 1);
  return '${next.year}-${next.month.toString().padLeft(2, '0')}';
}

String _signed(AppLocalizations l, int change) =>
    change == 0 ? '±0' : '${change > 0 ? '+' : '−'}${l.number(change.abs())}';

/// V6 M06mm/M06ms: a donut of the four groups with the total in the middle.
/// Its accessible name lists every value and its share.
class MembershipDonut extends StatelessWidget {
  const MembershipDonut({super.key, required this.counts, this.size = 104});

  final MembershipCounts counts;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final total = counts.total;
    final label = [
      for (final g in membershipGroups)
        '${g.label} ${l.number(countOf(counts, g.key))} (${percentOf(countOf(counts, g.key), total)}%)',
      '${MembershipText.total} ${l.number(total)}',
    ].join(', ');
    return Semantics(
      label: label,
      image: true,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DonutPainter([
            for (final g in membershipGroups)
              (countOf(counts, g.key).toDouble(), g.color),
          ]),
          child: Center(
            child: Text(
              l.number(total),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                color: AppColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices);
  final List<(double, Color)> slices;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.22;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final total = slices.fold<double>(0, (sum, s) => sum + s.$1);
    if (total == 0) {
      canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        paint..color = AppColors.line,
      );
      return;
    }
    var start = -math.pi / 2;
    for (final (value, color) in slices) {
      final sweep = value / total * math.pi * 2;
      canvas.drawArc(rect, start, sweep, false, paint..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.slices != slices;
}

/// A dot, the group and its number (and share).
class _LegendRow extends StatelessWidget {
  const _LegendRow({
    required this.label,
    required this.color,
    required this.value,
    this.icon,
  });
  final String label;
  final Color color;

  /// Null for a total row, which keeps the space so the numbers line up.
  final IconData? icon;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        if (icon case final icon?)
          MembershipBadge(icon: icon, color: color, size: 20)
        else
          const SizedBox(width: 20),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: AppColors.ink,
          ),
        ),
      ],
    ),
  );
}

/// Each group with "172 · 41%" (or just the number).
List<Widget> membershipLegend(
  BuildContext context,
  MembershipCounts counts, {
  bool percent = true,
}) {
  final l = context.l10n;
  return [
    for (final g in membershipGroups)
      _LegendRow(
        label: g.label,
        color: g.color,
        icon: g.icon,
        value: percent
            ? '${l.number(countOf(counts, g.key))} · ${percentOf(countOf(counts, g.key), counts.total)}%'
            : l.number(countOf(counts, g.key)),
      ),
  ];
}

enum _ChipTone { done, waiting, neutral }

class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.tone = _ChipTone.done, this.icon});
  final String label;
  final _ChipTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = switch (tone) {
      _ChipTone.done => (AppColors.forest, AppColors.navIndicator),
      _ChipTone.waiting => (AppColors.warning, AppColors.warningSoft),
      _ChipTone.neutral => (AppColors.inkSoft, AppColors.stateGrey),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// A blue information box with a bold title, as on the V6 frames.
class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.bannerTemporaryBg,
      border: Border.all(color: AppColors.bannerTemporaryLine),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AppColors.bannerTemporaryText,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          body,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.bannerTemporaryText,
          ),
        ),
      ],
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.line),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    ),
  );
}

const _caps = TextStyle(
  fontSize: 10.5,
  fontWeight: FontWeight.w800,
  letterSpacing: 0.6,
  color: AppColors.muted,
);

class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      key: const ValueKey('membershipForm.error'),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.danger)),
    ),
  );
}

String _errorText(Object? error) => error is MembershipException
    ? error.message
    : MembershipText.somethingWrong;

/// V6 M06mm: the month. Not yet sent: the four counts, the worked-out total
/// with a donut, and the rules. Sent: the locked count (M06ms), any waiting
/// correction, and earlier months.
class MonthlyMembershipScreen extends StatefulWidget {
  const MonthlyMembershipScreen({
    super.key,
    required this.api,
    required this.societyId,
  });

  final MonthlyMembershipApi api;
  final String societyId;

  @override
  State<MonthlyMembershipScreen> createState() =>
      _MonthlyMembershipScreenState();
}

class _MonthlyMembershipScreenState extends State<MonthlyMembershipScreen> {
  static const _fieldKeys = [
    'male18Plus',
    'female18Plus',
    'maleUnder18',
    'femaleUnder18',
  ];
  late Future<MonthlyMembershipView> _view = widget.api.view(widget.societyId);
  final _fields = [for (var i = 0; i < 4; i++) TextEditingController()];

  /// Kept for retries of the same figures; a changed set is a new request.
  String _clientMutationId = newClientMutationId();
  String? _sentSignature;
  bool _tried = false;
  bool _sending = false;

  /// True right after this screen sent the count: shows M06ms.
  bool _justSent = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final c in _fields) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in _fields) {
      c.dispose();
    }
    super.dispose();
  }

  void _reload() {
    // A block body: setState must not be given a closure that returns the Future.
    setState(() {
      _view = widget.api.view(widget.societyId);
    });
  }

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => screen));
    if (changed == true && mounted) _reload();
  }

  MembershipCounts? get _counts {
    final values = [for (final c in _fields) parseCount(c.text, max: 100000)];
    if (values.contains(null)) return null;
    return MembershipCounts(
      male18Plus: values[0]!,
      female18Plus: values[1]!,
      maleUnder18: values[2]!,
      femaleUnder18: values[3]!,
    );
  }

  /// M06mc: the figures in a sheet before anything is sent.
  Future<void> _confirm(MonthlyMembershipView view) async {
    setState(() => _tried = true);
    final counts = _counts;
    if (counts == null) return;
    final month = membershipMonthName(context, view.reportingMonth);
    final send = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _ConfirmSheet(
        title: MembershipText.submitQuestion(month),
        subtitle:
            '${view.societyName} · ${MembershipText.members(context.l10n.number(counts.total))}',
        counts: counts,
      ),
    );
    if (send == true && mounted) await _send(view, counts);
  }

  Future<void> _send(
    MonthlyMembershipView view,
    MembershipCounts counts,
  ) async {
    if (_sending) return;
    final signature = counts.toJson().values.join('|');
    if (_sentSignature != null && _sentSignature != signature) {
      _clientMutationId = newClientMutationId();
    }
    _sentSignature = signature;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.api.submit(
        widget.societyId,
        month: view.reportingMonth,
        counts: counts,
        clientMutationId: _clientMutationId,
      );
      if (!mounted) return;
      setState(() {
        _justSent = true;
        _view = widget.api.view(widget.societyId);
      });
    } on MembershipException catch (error) {
      // The figures stay in the boxes; a retry sends the same ID.
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MonthlyMembershipView>(
      future: _view,
      builder: (context, snapshot) {
        final view = snapshot.data;
        final entering = view != null && view.current == null && view.canSubmit;
        final sentNow = view?.current != null && _justSent;
        final subtitle = view == null
            ? null
            : [
                if (!sentNow) view.societyName,
                membershipMonthLabel(context, view.reportingMonth),
              ].join(' · ');
        return PopScope(
          canPop: !_justSent,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) Navigator.of(context).pop(true);
          },
          child: Scaffold(
            appBar: recordFormAppBar(
              context,
              title: sentNow
                  ? MembershipText.membershipSent
                  : MembershipText.title,
              subtitle: subtitle,
              onClose: () => Navigator.of(context).pop(_justSent),
            ),
            body: snapshot.hasError
                ? StateMessage(
                    key: const ValueKey('membershipMonthly.error'),
                    icon: Icons.cloud_off_outlined,
                    title: MembershipText.loadFailed,
                    message: _errorText(snapshot.error),
                    tone: StateTone.error,
                    isAlert: true,
                    primaryLabel: MembershipText.retry,
                    onPrimary: _reload,
                  )
                : view == null
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: () async => _reload(),
                    child: entering
                        ? _entry(context, view)
                        : _submitted(context, view),
                  ),
            bottomNavigationBar: view == null
                ? null
                : entering
                ? BottomActionBar(
                    secondary: OutlinedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: const Text(MembershipText.cancel),
                    ),
                    primary: FilledButton(
                      key: const ValueKey('membershipMonthly.submit'),
                      onPressed: _sending ? null : () => _confirm(view),
                      child: Text(
                        MembershipText.submitCount(
                          membershipMonthName(context, view.reportingMonth),
                        ),
                      ),
                    ),
                  )
                : sentNow
                ? BottomActionBar(
                    primary: FilledButton(
                      key: const ValueKey('membershipMonthly.back'),
                      onPressed: () => Navigator.of(context).pop(true),
                      child: const Text(MembershipText.backToSociety),
                    ),
                  )
                : null,
          ),
        );
      },
    );
  }

  /// M06mm.
  Widget _entry(BuildContext context, MonthlyMembershipView view) {
    final l = context.l10n;
    final monthName = membershipMonthName(context, view.reportingMonth);
    final counts = _counts;
    final previous = view.submissions
        .where((s) => s.month == previousMonthOf(view.reportingMonth))
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        _Panel(
          key: const ValueKey('membershipMonthly.current'),
          children: [
            Row(
              children: [
                const Icon(Icons.calendar_today_outlined, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        MembershipText.reportingMonth,
                        style: RecordStyle.caption,
                      ),
                      Text(
                        membershipMonthLabel(context, view.reportingMonth),
                        key: const ValueKey('membershipMonthly.month'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
                const _Chip(
                  MembershipText.thisMonth,
                  tone: _ChipTone.neutral,
                  icon: Icons.lock_outline,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          MembershipText.countHeading(monthName),
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(height: 14),
        for (var row = 0; row < 2; row++) ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _countField(row * 2)),
              const SizedBox(width: 12),
              Expanded(child: _countField(row * 2 + 1)),
            ],
          ),
          const SizedBox(height: 12),
        ],
        _Panel(
          key: const ValueKey('membershipMonthly.totalCard'),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(MembershipText.totalCaps, style: _caps),
                      const SizedBox(height: 4),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          counts == null ? '—' : l.number(counts.total),
                          key: const ValueKey('membershipForm.total'),
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      if (previous != null && counts != null)
                        Text(
                          MembershipText.previous(
                            l.number(previous.current.total),
                            membershipMonthName(context, previous.month),
                            _signed(l, counts.total - previous.current.total),
                          ),
                          key: const ValueKey('membershipForm.previous'),
                          style: RecordStyle.caption,
                        ),
                    ],
                  ),
                ),
                if (counts != null) MembershipDonut(counts: counts),
              ],
            ),
            if (counts != null) ...[
              const SizedBox(height: 10),
              ...membershipLegend(context, counts),
            ],
          ],
        ),
        if (_error != null) ...[const SizedBox(height: 12), _ErrorBox(_error!)],
        const SizedBox(height: 12),
        _InfoBox(
          title: MembershipText.reportingMonth,
          body: MembershipText.lockNote(monthName),
        ),
        const SizedBox(height: 10),
        const _InfoBox(
          title: MembershipText.excoTitle,
          body: MembershipText.excoBody,
        ),
      ],
    );
  }

  Widget _countField(int i) {
    final g = membershipGroups[i];
    final invalid = _tried && parseCount(_fields[i].text, max: 100000) == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MembershipBadge(icon: g.icon, color: g.color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                g.label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Text('*', style: TextStyle(color: AppColors.danger)),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          key: ValueKey('membershipForm.${_fieldKeys[i]}'),
          controller: _fields[i],
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: '0',
            // A light wash of the group's colour, matching the chart.
            filled: true,
            fillColor: g.color.withValues(alpha: 0.10),
            errorText: invalid ? MembershipText.countError : null,
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }

  /// M06ms (and later visits): the locked count, any waiting correction,
  /// and earlier months.
  Widget _submitted(BuildContext context, MonthlyMembershipView view) {
    final l = context.l10n;
    final current = view.current;
    final monthName = membershipMonthName(context, view.reportingMonth);
    final earlier = view.submissions
        .where((s) => s.month != view.reportingMonth)
        .toList();
    final pending = current?.pendingCorrection;
    final next = membershipMonthName(context, _nextMonth(view.reportingMonth));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        if (current == null)
          _Panel(
            key: const ValueKey('membershipMonthly.current'),
            children: [
              Text(
                membershipMonthLabel(context, view.reportingMonth),
                key: const ValueKey('membershipMonthly.month'),
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              const _Chip(
                MembershipText.notSubmittedTitle,
                tone: _ChipTone.neutral,
              ),
              const SizedBox(height: 8),
              const Text(
                MembershipText.notSubmittedBody,
                style: RecordStyle.body,
              ),
            ],
          )
        else ...[
          if (_justSent) ...[
            Center(
              child: Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(
                  color: AppColors.navIndicator,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  size: 36,
                  color: AppColors.forest,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              MembershipText.sentHeading(monthName),
              key: const ValueKey('membershipMonthly.sentHeading'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              MembershipText.sentAt(l.savedAt(current.submittedAt)),
              textAlign: TextAlign.center,
              style: RecordStyle.body,
            ),
            const SizedBox(height: 16),
          ],
          _SubmissionCard(
            key: const ValueKey('membershipMonthly.current'),
            submission: current,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey('membershipMonthly.currentDetails'),
              onPressed: () => _open(
                MembershipDetailScreen(
                  api: widget.api,
                  submission: current,
                  canRequestCorrection: view.canRequestCorrection,
                ),
              ),
              icon: const Icon(Icons.history, size: 18),
              label: const Text(MembershipText.viewDetails),
            ),
          ),
          if (pending != null) ...[
            const SizedBox(height: 12),
            _CorrectionCard(submission: current, correction: pending),
          ],
          const SizedBox(height: 14),
          if (view.canRequestCorrection && pending == null)
            OutlinedButton(
              key: const ValueKey('membershipMonthly.correct'),
              onPressed: () => _open(
                CorrectionRequestScreen(api: widget.api, submission: current),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(MembershipText.requestCorrection),
            ),
          const SizedBox(height: 8),
          Text(
            MembershipText.nextOpens(next),
            textAlign: TextAlign.center,
            style: RecordStyle.caption,
          ),
        ],
        if (earlier.isNotEmpty) ...[
          const SizedBox(height: 20),
          Semantics(
            header: true,
            child: const Text(MembershipText.history, style: _caps),
          ),
          const SizedBox(height: 8),
          for (final s in earlier)
            _HistoryRow(
              submission: s,
              onTap: () => _open(
                MembershipDetailScreen(
                  api: widget.api,
                  submission: s,
                  canRequestCorrection: view.canRequestCorrection,
                ),
              ),
            ),
        ],
        if (view.submissions.isEmpty && view.profile.total != null) ...[
          const SizedBox(height: 14),
          _ProfileCard(profile: view.profile),
        ],
        const SizedBox(height: 14),
        const _InfoBox(
          title: MembershipText.excoTitle,
          body: MembershipText.excoBody,
        ),
      ],
    );
  }
}

/// M06mc: "Submit the November count?" with each figure and the total.
class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({
    required this.title,
    required this.subtitle,
    required this.counts,
  });
  final String title;
  final String subtitle;
  final MembershipCounts counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget row(String label, int value, {bool bold = false}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.w800 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            l.number(value),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          key: const ValueKey('membershipForm.confirm'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(subtitle, style: RecordStyle.body),
            const SizedBox(height: 10),
            for (final g in membershipGroups)
              row(g.label, countOf(counts, g.key)),
            row(MembershipText.total, counts.total, bold: true),
            const SizedBox(height: 12),
            const Text(MembershipText.lockedAfterSend, style: RecordStyle.body),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(MembershipText.checkAgain),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    key: const ValueKey('membershipForm.send'),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text(MembershipText.submit),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The month's count with a donut, Submitted or Corrected, and the lock.
class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({super.key, required this.submission});
  final MonthlySubmission submission;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final counts = submission.current;
    return _Panel(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                membershipMonthLabel(context, submission.month),
                style: _caps,
              ),
            ),
            _Chip(
              submission.corrected
                  ? MembershipText.corrected
                  : MembershipText.submitted,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            MembershipDonut(counts: counts, size: 96),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                children: membershipLegend(context, counts, percent: false),
              ),
            ),
          ],
        ),
        const Divider(height: 26),
        Row(
          children: [
            const Expanded(
              child: Text(
                MembershipText.totalMembers,
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              l.number(counts.total),
              key: const ValueKey('membership.monthlyTotal'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const Row(
          children: [
            Icon(Icons.lock_outline, size: 14, color: AppColors.muted),
            SizedBox(width: 6),
            Expanded(
              child: Text(
                MembershipText.lockedNote,
                style: RecordStyle.caption,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The groups whose number differs, as "Female, under 18: 26 → 28".
List<String> _changedLines(
  BuildContext context,
  MembershipCounts from,
  MembershipCounts to,
) {
  final l = context.l10n;
  return [
    for (final g in membershipGroups)
      if (countOf(from, g.key) != countOf(to, g.key))
        MembershipText.correctionLine(
          g.label,
          l.number(countOf(from, g.key)),
          l.number(countOf(to, g.key)),
        ),
  ];
}

/// M06mrs: the correction as it waits for the SPC.
class _CorrectionCard extends StatelessWidget {
  const _CorrectionCard({required this.submission, required this.correction});
  final MonthlySubmission submission;
  final MembershipCorrection correction;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return _Panel(
      key: const ValueKey('membershipMonthly.pending'),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(MembershipText.correctionRequest, style: _caps),
            ),
            _Chip(
              MembershipText.status(correction.status),
              tone: correction.status == MembershipCorrectionStatus.pending
                  ? _ChipTone.waiting
                  : _ChipTone.done,
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final line in _changedLines(
          context,
          submission.current,
          correction.figures,
        ))
          Text(line, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(
          MembershipText.totalChange(
            l.number(submission.current.total),
            l.number(correction.figures.total),
            l.savedAt(correction.requestedAt),
          ),
          style: RecordStyle.caption,
        ),
        const SizedBox(height: 4),
        Text('“${correction.reason}”', style: RecordStyle.body),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.submission, required this.onTap});
  final MonthlySubmission submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ListTile(
        key: ValueKey('membershipMonthly.history.${submission.month}'),
        minTileHeight: 56,
        onTap: onTap,
        title: Text(membershipMonthLabel(context, submission.month)),
        subtitle: Text(
          [
            MembershipText.members(l.number(submission.current.total)),
            if (submission.corrected) MembershipText.corrected,
            if (submission.pendingCorrectionId != null)
              MembershipText.waitingForSpc,
          ].join(' · '),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});
  final ProfileMembership profile;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    String count(int? v) => v == null ? l.memNotEntered : l.number(v);
    return RecordCard(
      key: const ValueKey('membershipMonthly.profile'),
      title: MembershipText.profileTitle,
      children: [
        KeyValueGrid([
          KeyValue(l.editTotal, count(profile.total)),
          KeyValue(
            l.editFemale,
            count(profile.female),
            missing: profile.female == null,
          ),
          KeyValue(
            l.editMale,
            count(profile.male),
            missing: profile.male == null,
          ),
        ]),
        const SizedBox(height: 8),
        const Text(MembershipText.profileNote, style: RecordStyle.caption),
      ],
    );
  }
}

/// An earlier month: the count now, the original if it was corrected, and
/// every correction with its decision.
class MembershipDetailScreen extends StatelessWidget {
  const MembershipDetailScreen({
    super.key,
    required this.api,
    required this.submission,
    required this.canRequestCorrection,
  });

  final MonthlyMembershipApi api;
  final MonthlySubmission submission;
  final bool canRequestCorrection;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final s = submission;
    return Scaffold(
      appBar: recordFormAppBar(
        context,
        title: membershipMonthLabel(context, s.month),
        subtitle: MembershipText.title,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          _SubmissionCard(submission: s),
          if (s.corrected) ...[
            const SizedBox(height: 12),
            _Panel(
              key: const ValueKey('membershipDetail.original'),
              children: [
                const Text(MembershipText.firstSent, style: _caps),
                const SizedBox(height: 8),
                ...membershipLegend(context, s.original, percent: false),
                const Divider(height: 18),
                _LegendRow(
                  label: MembershipText.totalMembers,
                  color: Colors.transparent,
                  value: l.number(s.original.total),
                ),
              ],
            ),
          ],
          for (final c in s.corrections) ...[
            const SizedBox(height: 12),
            _Panel(
              key: ValueKey('membershipDetail.correction.${c.id}'),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        MembershipText.correctionRequest,
                        style: _caps,
                      ),
                    ),
                    _Chip(
                      MembershipText.status(c.status),
                      tone: switch (c.status) {
                        MembershipCorrectionStatus.pending => _ChipTone.waiting,
                        MembershipCorrectionStatus.approved => _ChipTone.done,
                        MembershipCorrectionStatus.rejected =>
                          _ChipTone.neutral,
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${MembershipText.members(l.number(c.figures.total))} · ${c.requestedBy}, ${l.savedAt(c.requestedAt)}',
                  style: RecordStyle.caption,
                ),
                const SizedBox(height: 8),
                ...membershipLegend(context, c.figures, percent: false),
                const SizedBox(height: 6),
                Text('“${c.reason}”', style: RecordStyle.body),
                if (c.reviewedBy != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    [
                      '${c.reviewedBy}, ${l.savedAt(c.reviewedAt!)}',
                      if (c.reviewComment?.isNotEmpty == true)
                        '“${c.reviewComment}”',
                    ].join(': '),
                    style: RecordStyle.caption,
                  ),
                ],
              ],
            ),
          ],
          if (canRequestCorrection && s.pendingCorrectionId == null) ...[
            const SizedBox(height: 16),
            OutlinedButton(
              key: const ValueKey('membershipDetail.correct'),
              onPressed: () async {
                final done = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) =>
                        CorrectionRequestScreen(api: api, submission: s),
                  ),
                );
                if (done == true && context.mounted) {
                  Navigator.of(context).pop(true);
                }
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(MembershipText.requestCorrection),
            ),
          ],
        ],
      ),
    );
  }
}

/// V6 M06mr: choose the one count that is wrong, type the correct number and
/// why (at least 10 characters), see the new total, then send it to the SPC.
/// M06mrs confirms it. One request ID is kept across retries.
class CorrectionRequestScreen extends StatefulWidget {
  const CorrectionRequestScreen({
    super.key,
    required this.api,
    required this.submission,
  });

  final MonthlyMembershipApi api;
  final MonthlySubmission submission;

  @override
  State<CorrectionRequestScreen> createState() =>
      _CorrectionRequestScreenState();
}

class _CorrectionRequestScreenState extends State<CorrectionRequestScreen> {
  static const _shortLabels = [
    MembershipText.male18Short,
    MembershipText.female18Short,
    MembershipText.maleUnder18,
    MembershipText.femaleUnder18,
  ];
  final _number = TextEditingController();
  final _reason = TextEditingController();

  /// Kept for retries of the same request; a changed one gets a new ID.
  String _clientMutationId = newClientMutationId();
  String? _sentSignature;
  String? _group;
  bool _tried = false;
  bool _sending = false;
  String? _error;
  MonthlySubmission? _done;

  @override
  void initState() {
    super.initState();
    for (final c in [_number, _reason]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    _number.dispose();
    _reason.dispose();
    super.dispose();
  }

  MembershipCounts get _sent => widget.submission.current;

  int? get _value => parseCount(_number.text, max: 100000);

  String? get _numberError {
    if (_group == null) return null;
    final value = _value;
    if (value == null) return MembershipText.countError;
    if (value == countOf(_sent, _group!)) return MembershipText.sameNumber;
    return null;
  }

  MembershipCounts? get _corrected => _group == null || _numberError != null
      ? null
      : _withCount(_sent, _group!, _value!);

  bool get _reasonOk => _reason.text.trim().length >= 10;

  Future<void> _send() async {
    setState(() => _tried = true);
    final corrected = _corrected;
    if (corrected == null || !_reasonOk || _sending) return;
    final signature = [
      ...corrected.toJson().values,
      _reason.text.trim(),
    ].join('|');
    if (_sentSignature != null && _sentSignature != signature) {
      _clientMutationId = newClientMutationId();
    }
    _sentSignature = signature;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = await widget.api.requestCorrection(
        widget.submission.id,
        counts: corrected,
        reason: _reason.text,
        clientMutationId: _clientMutationId,
      );
      if (mounted) setState(() => _done = result);
    } on MembershipException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = _done;
    return PopScope(
      canPop: done == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(true);
      },
      child: Scaffold(
        appBar: recordFormAppBar(
          context,
          title: done != null
              ? MembershipText.correctionSentTitle
              : MembershipText.correctionTitle,
          subtitle: membershipMonthLabel(context, widget.submission.month),
          onClose: () => Navigator.of(context).pop(done != null),
        ),
        body: done != null ? _sentView() : _form(context),
        bottomNavigationBar: done != null
            ? BottomActionBar(
                primary: FilledButton(
                  key: const ValueKey('membershipCorrection.done'),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text(MembershipText.done),
                ),
              )
            : BottomActionBar(
                secondary: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text(MembershipText.cancel),
                ),
                primary: FilledButton(
                  key: const ValueKey('membershipCorrection.send'),
                  onPressed: _sending ? null : _send,
                  child: const Text(MembershipText.sendToSpc),
                ),
              ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final l = context.l10n;
    final month = membershipMonthName(context, widget.submission.month);
    final corrected = _corrected;
    final group = _group;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        const Text(
          MembershipText.whichCount,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < 4; i++)
              ChoiceChip(
                key: ValueKey(
                  'membershipCorrection.group.${membershipGroups[i].key}',
                ),
                label: Text(_shortLabels[i]),
                selected: group == membershipGroups[i].key,
                onSelected: (_) =>
                    setState(() => _group = membershipGroups[i].key),
              ),
          ],
        ),
        if (_tried && group == null) ...[
          const SizedBox(height: 6),
          const Text(
            MembershipText.chooseCount,
            style: TextStyle(color: AppColors.danger, fontSize: 12.5),
          ),
        ],
        if (group != null) ...[
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: InputDecorator(
                  key: const ValueKey('membershipCorrection.sent'),
                  decoration: const InputDecoration(
                    labelText: MembershipText.sentLabel,
                    enabled: false,
                  ),
                  child: Text(l.number(countOf(_sent, group))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const ValueKey('membershipCorrection.number'),
                  controller: _number,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: '${MembershipText.correctNumber} *',
                    errorText:
                        (_tried || _number.text.isNotEmpty) &&
                            _numberError != null
                        ? _numberError
                        : null,
                    errorMaxLines: 2,
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        TextField(
          key: const ValueKey('membershipCorrection.reason'),
          controller: _reason,
          maxLength: 500,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: '${MembershipText.whyChange} *',
            helperText: MembershipText.charactersUsed(
              l.number(_reason.text.trim().length),
            ),
            // The count stays visible in the error, as the frame shows it.
            errorText: _tried && !_reasonOk
                ? MembershipText.charactersUsed(
                    l.number(_reason.text.trim().length),
                  )
                : null,
            counterText: '',
          ),
        ),
        if (corrected != null) ...[
          const SizedBox(height: 12),
          _Panel(
            key: const ValueKey('membershipCorrection.newTotal'),
            children: [
              const Text(MembershipText.newTotal, style: _caps),
              const SizedBox(height: 4),
              Text(
                MembershipText.newTotalLine(
                  l.number(corrected.total),
                  l.number(_sent.total),
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ],
        if (_error != null) ...[const SizedBox(height: 12), _ErrorBox(_error!)],
        const SizedBox(height: 12),
        _InfoBox(
          title: MembershipText.whoApproves,
          body: MembershipText.approverNote(month, l.number(_sent.total)),
        ),
      ],
    );
  }

  /// M06mrs.
  Widget _sentView() {
    final pending = _done!.pendingCorrection;
    return ListView(
      key: const ValueKey('membershipCorrection.sentView'),
      padding: const EdgeInsets.fromLTRB(16, 32, 16, 24),
      children: [
        Center(
          child: Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: AppColors.bannerTemporaryBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.send_outlined,
              size: 32,
              color: AppColors.bannerTemporaryText,
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          MembershipText.correctionSentHeading,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          MembershipText.correctionSentBody,
          textAlign: TextAlign.center,
          style: RecordStyle.body,
        ),
        const SizedBox(height: 16),
        if (pending != null)
          _CorrectionCard(submission: widget.submission, correction: pending),
      ],
    );
  }
}

class _LinkCard extends StatelessWidget {
  const _LinkCard({
    required this.tileKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final Key tileKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.line),
      borderRadius: BorderRadius.circular(10),
    ),
    child: ListTile(
      key: tileKey,
      minTileHeight: 56,
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}

/// The way in from Members & Exco, under the society's members.
///
/// [compact] is the Society Officer's version: one line with the members
/// icon, still a 48 px touch target. Other roles keep the two-line card.
class MonthlyMembershipLink extends StatelessWidget {
  const MonthlyMembershipLink({
    super.key,
    required this.onTap,
    this.compact = false,
  });
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!compact) {
      return _LinkCard(
        tileKey: const ValueKey('membership.monthly'),
        icon: Icons.calendar_month_outlined,
        title: MembershipText.title,
        subtitle: MembershipText.linkSubtitle,
        onTap: onTap,
      );
    }
    return Semantics(
      button: true,
      label: '${MembershipText.title}. ${MembershipText.linkSubtitle}',
      // The InkWell's own tap is excluded below, so screen readers need it
      // here to activate the link.
      onTap: onTap,
      // Its own node, so the label and action are not merged into the list.
      container: true,
      excludeSemantics: true,
      child: Material(
        color: AppColors.mintSoft,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: AppColors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('membership.monthly'),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.groups_outlined,
                    size: 20,
                    color: AppColors.action,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      MembershipText.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.muted,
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

/// The SPC's way in from their home: corrections waiting for review.
class MembershipCorrectionsLink extends StatelessWidget {
  const MembershipCorrectionsLink({super.key, required this.api});
  final MonthlyMembershipApi api;

  @override
  Widget build(BuildContext context) => _LinkCard(
    tileKey: const ValueKey('membership.corrections'),
    icon: Icons.fact_check_outlined,
    title: MembershipText.correctionsTitle,
    subtitle: MembershipText.correctionsSubtitle,
    onTap: () => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MembershipCorrectionsScreen(api: api),
      ),
    ),
  );
}

/// The SPC's waiting corrections; each opens M06mrv.
class MembershipCorrectionsScreen extends StatefulWidget {
  const MembershipCorrectionsScreen({super.key, required this.api});
  final MonthlyMembershipApi api;

  @override
  State<MembershipCorrectionsScreen> createState() =>
      _MembershipCorrectionsScreenState();
}

class _MembershipCorrectionsScreenState
    extends State<MembershipCorrectionsScreen> {
  late Future<CorrectionQueue> _queue = widget.api.corrections();

  void _reload() {
    setState(() {
      _queue = widget.api.corrections();
    });
  }

  Future<void> _review(CorrectionQueueItem item) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CorrectionReviewScreen(api: widget.api, item: item),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: recordFormAppBar(context, title: MembershipText.correctionsTitle),
      body: FutureBuilder<CorrectionQueue>(
        future: _queue,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return StateMessage(
              icon: Icons.cloud_off_outlined,
              title: MembershipText.loadFailed,
              message: _errorText(snapshot.error),
              tone: StateTone.error,
              primaryLabel: MembershipText.retry,
              onPrimary: _reload,
            );
          }
          final queue = snapshot.data;
          if (queue == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (queue.waiting.isEmpty) {
            return const StateMessage(
              icon: Icons.task_alt,
              tone: StateTone.success,
              title: MembershipText.noCorrections,
              message: MembershipText.noCorrectionsBody,
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              for (final item in queue.waiting)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: AppColors.line),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ListTile(
                    key: ValueKey('membershipQueue.${item.correction.id}'),
                    minTileHeight: 64,
                    title: Text(item.societyName),
                    subtitle: Text(
                      [
                        membershipMonthLabel(context, item.submission.month),
                        '${l.number(item.submission.current.total)} → ${l.number(item.correction.figures.total)}',
                        item.correction.requestedBy,
                      ].join(' · '),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _review(item),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// V6 M06mrv: the SPC sees what was sent and the correction side by side,
/// with the changed rows highlighted, then approves or declines with a reason.
class CorrectionReviewScreen extends StatefulWidget {
  const CorrectionReviewScreen({
    super.key,
    required this.api,
    required this.item,
  });

  final MonthlyMembershipApi api;
  final CorrectionQueueItem item;

  @override
  State<CorrectionReviewScreen> createState() => _CorrectionReviewScreenState();
}

class _CorrectionReviewScreenState extends State<CorrectionReviewScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _decide({String? decline}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final id = widget.item.correction.id;
      if (decline == null) {
        await widget.api.approveCorrection(id);
      } else {
        await widget.api.rejectCorrection(id, comment: decline);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            decline == null ? MembershipText.approved : MembershipText.declined,
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on MembershipException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askDecline() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _DeclineDialog(),
    );
    if (reason != null && mounted) await _decide(decline: reason);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final item = widget.item;
    final sent = item.submission.current;
    final corrected = item.correction.figures;
    final month = membershipMonthName(context, item.submission.month);
    TableRow row(String label, int a, int b, {bool total = false}) {
      final changed = a != b;
      Widget cell(String text, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: bold || total ? FontWeight.w800 : FontWeight.w400,
          ),
        ),
      );
      return TableRow(
        key: changed && !total
            ? ValueKey('membershipReview.changed.$label')
            : null,
        decoration: changed || total
            ? const BoxDecoration(color: AppColors.warningSoft)
            : null,
        children: [
          cell(label),
          cell(l.number(a)),
          cell(l.number(b), bold: changed),
        ],
      );
    }

    return Scaffold(
      appBar: recordFormAppBar(
        context,
        title: MembershipText.reviewTitle,
        subtitle: '${item.societyName} · ${item.correction.requestedBy}',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            MembershipText.asksToChange(item.correction.requestedBy, month),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            MembershipText.sentBy(l.savedAt(item.correction.requestedAt)),
            style: RecordStyle.caption,
          ),
          const SizedBox(height: 14),
          _Panel(
            key: const ValueKey('membershipReview.table'),
            children: [
              Table(
                columnWidths: const {
                  0: FlexColumnWidth(3),
                  1: FlexColumnWidth(1.3),
                  2: FlexColumnWidth(1.7),
                },
                children: [
                  const TableRow(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(6),
                        child: Text(MembershipText.countCol, style: _caps),
                      ),
                      Padding(
                        padding: EdgeInsets.all(6),
                        child: Text(MembershipText.sentCol, style: _caps),
                      ),
                      Padding(
                        padding: EdgeInsets.all(6),
                        child: Text(MembershipText.correctedCol, style: _caps),
                      ),
                    ],
                  ),
                  for (final g in membershipGroups)
                    row(
                      g.label,
                      countOf(sent, g.key),
                      countOf(corrected, g.key),
                    ),
                  row(
                    MembershipText.total,
                    sent.total,
                    corrected.total,
                    total: true,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(MembershipText.reason, style: _caps),
          const SizedBox(height: 4),
          Text(item.correction.reason, style: const TextStyle(fontSize: 14)),
          if (_error != null) ...[
            const SizedBox(height: 12),
            _ErrorBox(_error!),
          ],
          const SizedBox(height: 14),
          _InfoBox(
            title: MembershipText.onlyYou,
            body: MembershipText.approveNote(month, l.number(sent.total)),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          key: const ValueKey('membershipReview.decline'),
          onPressed: _busy ? null : _askDecline,
          child: const Text(MembershipText.decline),
        ),
        primary: FilledButton(
          key: const ValueKey('membershipReview.approve'),
          onPressed: _busy ? null : _decide,
          child: const Text(MembershipText.approve),
        ),
      ),
    );
  }
}

class _DeclineDialog extends StatefulWidget {
  const _DeclineDialog();

  @override
  State<_DeclineDialog> createState() => _DeclineDialogState();
}

class _DeclineDialogState extends State<_DeclineDialog> {
  final _reason = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(MembershipText.declineTitle),
    content: TextField(
      key: const ValueKey('membershipReview.declineReason'),
      controller: _reason,
      maxLength: 500,
      maxLines: 3,
      decoration: InputDecoration(
        labelText: MembershipText.declineReason,
        errorText: _tried && _reason.text.trim().isEmpty
            ? MembershipText.declineNeedsReason
            : null,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text(MembershipText.cancel),
      ),
      FilledButton(
        key: const ValueKey('membershipReview.declineSend'),
        onPressed: () {
          if (_reason.text.trim().isEmpty) {
            setState(() => _tried = true);
            return;
          }
          Navigator.of(context).pop(_reason.text.trim());
        },
        child: const Text(MembershipText.decline),
      ),
    ],
  );
}
