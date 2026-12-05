import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../incidents/assessment_queue.dart' show newClientMutationId;
import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../society_record/record_widgets.dart';
import '../theme/app_theme.dart';
import '../widgets/count_field.dart' show parseCount;
import '../widgets/state_views.dart';
import 'monthly_membership_api.dart';

/// Issue #273 copy, in English for now. Sinhala and Tamil follow in #108,
/// which moves these strings into the catalogs; numbers and dates already
/// follow the chosen language.
abstract final class MembershipText {
  static const title = 'Monthly membership';
  static const reportingMonth = 'Reporting month';
  static const submitted = 'Submitted';
  static const notSubmitted = 'Not submitted yet';
  static const corrected = 'Corrected';
  static const correctionWaiting = 'Correction waiting for the SPC';
  static const male18 = 'Male 18+';
  static const female18 = 'Female 18+';
  static const maleUnder18 = 'Male under 18';
  static const femaleUnder18 = 'Female under 18';
  static const total = 'Total members';
  static const totalHint = 'Worked out from the four counts.';
  static const exco = 'Executive Committee';
  static const excoNote =
      'Exco seats are counted separately and are not part of the members.';
  static const history = 'Earlier months';
  static const noHistory = 'No months submitted yet.';
  static const profileTitle = 'Before monthly reporting';
  static const profileNote =
      'Recorded without an age-by-gender split. No figures are guessed.';
  static const askCorrection = 'Ask for a correction';
  static const correctionTitle = 'Correct membership';
  static const reason = 'Why are the figures changing?';
  static const reasonHint = 'For example: two members were counted twice';
  static const reasonRequired = 'Say why, in a few words';
  static const check = 'Check and submit';
  static const checkTitle = 'Check the figures';
  static const back = 'Change';
  static const send = 'Submit';
  static const sendCorrection = 'Send to SPC';
  static const countError = 'Enter a whole number from 0 to 100,000';
  static const sameFigures =
      'These are the current figures. Change at least one.';
  static const doneSubmitted = 'Membership submitted';
  static const doneCorrection = 'Correction sent to your SPC';
  static const original = 'As submitted';
  static const current = 'Counted now';
  static const corrections = 'Corrections';
  static const viewDetails = 'View details and history';
  static const loadFailed = "Couldn't load monthly membership";
  static const retry = 'Try again';

  static String submitMonth(String month) => 'Submit $month';
  static String submittedBy(String name, String at) =>
      'Submitted by $name on $at';
  static String chartLabel(String group, String count) => '$group: $count';
  static String excoSeats(String count) => '$count active seats';
  static String status(MembershipCorrectionStatus status) => switch (status) {
    MembershipCorrectionStatus.pending => 'Waiting for the SPC',
    MembershipCorrectionStatus.approved => 'Approved',
    MembershipCorrectionStatus.rejected => 'Not approved',
  };
}

/// "December 2026" in the chosen language.
String membershipMonthLabel(BuildContext context, String month) {
  final date = DateTime.utc(
    int.parse(month.substring(0, 4)),
    int.parse(month.substring(5, 7)),
  );
  try {
    return DateFormat('MMMM y', context.l10n.localeName).format(date);
  } catch (_) {
    return DateFormat('MMMM y').format(date);
  }
}

/// V6 M06mm: the reporting month, whether it is submitted, the figures as a
/// labelled chart with readable numbers, Exco seats apart, and earlier months.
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
  late Future<MonthlyMembershipView> _view = widget.api.view(widget.societyId);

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: recordFormAppBar(context, title: MembershipText.title),
      body: FutureBuilder<MonthlyMembershipView>(
        future: _view,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            return StateMessage(
              key: const ValueKey('membershipMonthly.error'),
              icon: Icons.cloud_off_outlined,
              title: MembershipText.loadFailed,
              message: error is MembershipException
                  ? error.message
                  : 'Something went wrong. Try again.',
              tone: StateTone.error,
              isAlert: true,
              primaryLabel: MembershipText.retry,
              onPrimary: _reload,
            );
          }
          final view = snapshot.data;
          if (view == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: _body(context, view),
          );
        },
      ),
    );
  }

  Widget _body(BuildContext context, MonthlyMembershipView view) {
    final l = context.l10n;
    final current = view.current;
    final month = membershipMonthLabel(context, view.reportingMonth);
    final earlier = view.submissions
        .where((s) => s.month != view.reportingMonth)
        .toList();
    final late = view.monthsOpen
        .where((m) => m != view.reportingMonth)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
      children: [
        RecordCard(
          key: const ValueKey('membershipMonthly.current'),
          title: MembershipText.reportingMonth,
          trailing: _Badge(
            current == null
                ? MembershipText.notSubmitted
                : MembershipText.submitted,
            done: current != null,
          ),
          children: [
            Text(
              month,
              key: const ValueKey('membershipMonthly.month'),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 10),
            if (current != null) ...[
              Text(
                MembershipText.submittedBy(
                  current.submittedBy,
                  l.savedAt(current.submittedAt),
                ),
                style: RecordStyle.caption,
              ),
              const SizedBox(height: 12),
              MembershipFiguresView(counts: current.current),
              if (current.corrected) ...[
                const SizedBox(height: 8),
                const _Badge(MembershipText.corrected, done: true),
              ],
              const SizedBox(height: 12),
              _correctionAction(view, current),
              const SizedBox(height: 4),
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
            ] else if (view.canSubmit &&
                view.monthsOpen.contains(view.reportingMonth))
              FilledButton(
                key: const ValueKey('membershipMonthly.submit'),
                onPressed: () => _open(
                  MembershipFormScreen.submit(
                    api: widget.api,
                    societyId: view.societyId,
                    month: view.reportingMonth,
                  ),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(MembershipText.submitMonth(month)),
              )
            else
              const Text(
                MembershipText.notSubmitted,
                style: RecordStyle.caption,
              ),
          ],
        ),
        for (final m in late) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            key: ValueKey('membershipMonthly.submit.$m'),
            onPressed: () => _open(
              MembershipFormScreen.submit(
                api: widget.api,
                societyId: view.societyId,
                month: m,
              ),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(
              MembershipText.submitMonth(membershipMonthLabel(context, m)),
            ),
          ),
        ],
        const SizedBox(height: 14),
        RecordCard(
          key: const ValueKey('membershipMonthly.exco'),
          title: MembershipText.exco,
          children: [
            Text(
              MembershipText.excoSeats(l.number(view.excoSeats)),
              style: RecordStyle.value,
            ),
            const SizedBox(height: 4),
            const Text(MembershipText.excoNote, style: RecordStyle.caption),
          ],
        ),
        const SizedBox(height: 18),
        Semantics(
          header: true,
          child: const Text(
            MembershipText.history,
            style: RecordStyle.sectionLabel,
          ),
        ),
        const SizedBox(height: 8),
        if (earlier.isEmpty)
          const Text(MembershipText.noHistory, style: RecordStyle.caption)
        else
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
        if (view.submissions.isEmpty && view.profile.total != null) ...[
          const SizedBox(height: 14),
          _ProfileCard(profile: view.profile),
        ],
      ],
    );
  }

  Widget _correctionAction(
    MonthlyMembershipView view,
    MonthlySubmission current,
  ) {
    if (current.pendingCorrectionId != null) {
      return const NoticeLine(MembershipText.correctionWaiting);
    }
    if (!view.canRequestCorrection) return const SizedBox.shrink();
    return OutlinedButton(
      key: const ValueKey('membershipMonthly.correct'),
      onPressed: () => _open(
        MembershipFormScreen.correction(api: widget.api, submission: current),
      ),
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
      child: const Text(MembershipText.askCorrection),
    );
  }
}

/// The four counts as a labelled bar chart, each bar with its number, then
/// the total. Screen readers hear each group and its count.
class MembershipFiguresView extends StatelessWidget {
  const MembershipFiguresView({super.key, required this.counts});

  final MembershipCounts counts;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final rows = [
      (MembershipText.male18, counts.male18Plus, AppColors.pine),
      (MembershipText.female18, counts.female18Plus, AppColors.leaf),
      (MembershipText.maleUnder18, counts.maleUnder18, AppColors.forest),
      (MembershipText.femaleUnder18, counts.femaleUnder18, AppColors.action),
    ];
    final largest = rows.fold<int>(1, (m, r) => r.$2 > m ? r.$2 : m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, value, color) in rows)
          Semantics(
            label: MembershipText.chartLabel(label, l.number(value)),
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(label, style: RecordStyle.label)),
                      Text(
                        l.number(value),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      height: 10,
                      color: AppColors.mint,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: value / largest,
                        child: Container(color: color),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const Divider(height: 18),
        Row(
          children: [
            const Expanded(
              child: Text(MembershipText.total, style: RecordStyle.label),
            ),
            Text(
              l.number(counts.total),
              key: const ValueKey('membership.monthlyTotal'),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class NoticeLine extends StatelessWidget {
  const NoticeLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.warningSoft,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      text,
      style: const TextStyle(color: AppColors.warning, fontSize: 13),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge(this.label, {required this.done});
  final String label;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: done ? AppColors.navIndicator : AppColors.stateGrey,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: done ? AppColors.forest : AppColors.inkSoft,
      ),
    ),
  );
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
            '${l.number(submission.current.total)} members',
            if (submission.corrected) MembershipText.corrected,
            if (submission.pendingCorrectionId != null)
              MembershipText.correctionWaiting,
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

/// One month: the figures counted now, the original if it was corrected,
/// and every correction with its decision (M06mr history).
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
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
        children: [
          RecordCard(
            title: MembershipText.current,
            children: [MembershipFiguresView(counts: s.current)],
          ),
          if (s.corrected) ...[
            const SizedBox(height: 12),
            RecordCard(
              key: const ValueKey('membershipDetail.original'),
              title: MembershipText.original,
              children: [MembershipFiguresView(counts: s.original)],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            MembershipText.submittedBy(s.submittedBy, l.savedAt(s.submittedAt)),
            style: RecordStyle.caption,
          ),
          if (s.corrections.isNotEmpty) ...[
            const SizedBox(height: 18),
            Semantics(
              header: true,
              child: const Text(
                MembershipText.corrections,
                style: RecordStyle.sectionLabel,
              ),
            ),
            const SizedBox(height: 8),
            for (final c in s.corrections)
              RecordCard(
                key: ValueKey('membershipDetail.correction.${c.id}'),
                title: MembershipText.status(c.status),
                children: [
                  Text(
                    '${l.number(c.figures.total)} members · ${c.requestedBy}, ${l.savedAt(c.requestedAt)}',
                    style: RecordStyle.caption,
                  ),
                  const SizedBox(height: 8),
                  KeyValueGrid([
                    KeyValue(
                      MembershipText.male18,
                      l.number(c.figures.male18Plus),
                    ),
                    KeyValue(
                      MembershipText.female18,
                      l.number(c.figures.female18Plus),
                    ),
                    KeyValue(
                      MembershipText.maleUnder18,
                      l.number(c.figures.maleUnder18),
                    ),
                    KeyValue(
                      MembershipText.femaleUnder18,
                      l.number(c.figures.femaleUnder18),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text('“${c.reason}”', style: RecordStyle.value),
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
                    builder: (_) => MembershipFormScreen.correction(
                      api: api,
                      submission: s,
                    ),
                  ),
                );
                if (done == true && context.mounted) {
                  Navigator.of(context).pop(true);
                }
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(MembershipText.askCorrection),
            ),
          ],
        ],
      ),
    );
  }
}

/// M06mm (submit a month) and M06mr (ask for a correction): the four counts,
/// the worked-out total, then a check step before anything is sent. The
/// request keeps one ID across retries, so a retry never saves twice.
class MembershipFormScreen extends StatefulWidget {
  const MembershipFormScreen.submit({
    super.key,
    required this.api,
    required String this.societyId,
    required String this.month,
  }) : submission = null;

  const MembershipFormScreen.correction({
    super.key,
    required this.api,
    required MonthlySubmission this.submission,
  }) : societyId = null,
       month = null;

  final MonthlyMembershipApi api;
  final String? societyId;
  final String? month;
  final MonthlySubmission? submission;

  bool get isCorrection => submission != null;

  @override
  State<MembershipFormScreen> createState() => _MembershipFormScreenState();
}

class _MembershipFormScreenState extends State<MembershipFormScreen> {
  static const _max = 100000;
  late final _start = widget.submission?.current;
  late final _fields = [
    TextEditingController(text: _start?.male18Plus.toString() ?? ''),
    TextEditingController(text: _start?.female18Plus.toString() ?? ''),
    TextEditingController(text: _start?.maleUnder18.toString() ?? ''),
    TextEditingController(text: _start?.femaleUnder18.toString() ?? ''),
  ];
  final _reason = TextEditingController();
  String _clientMutationId = newClientMutationId();
  String? _sentPayloadSignature;
  bool _checking = false;
  bool _tried = false;
  bool _sending = false;
  String? _error;
  MonthlySubmission? _done;

  @override
  void initState() {
    super.initState();
    for (final c in [..._fields, _reason]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [..._fields, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  MembershipCounts? get _counts {
    final values = [for (final c in _fields) parseCount(c.text, max: _max)];
    if (values.contains(null)) return null;
    return MembershipCounts(
      male18Plus: values[0]!,
      female18Plus: values[1]!,
      maleUnder18: values[2]!,
      femaleUnder18: values[3]!,
    );
  }

  String? get _formError {
    final counts = _counts;
    if (counts == null) return MembershipText.countError;
    if (widget.isCorrection) {
      if (counts.sameAs(widget.submission!.current)) {
        return MembershipText.sameFigures;
      }
      if (_reason.text.trim().length < 3) return MembershipText.reasonRequired;
    }
    return null;
  }

  String get _monthLabel =>
      membershipMonthLabel(context, widget.month ?? widget.submission!.month);

  String _payloadSignature(MembershipCounts counts) => [
    counts.male18Plus,
    counts.female18Plus,
    counts.maleUnder18,
    counts.femaleUnder18,
    if (widget.isCorrection) _reason.text.trim(),
  ].join('|');

  Future<void> _send() async {
    if (_sending) return;
    final counts = _counts!;
    final signature = _payloadSignature(counts);
    if (_sentPayloadSignature != null && _sentPayloadSignature != signature) {
      _clientMutationId = newClientMutationId();
    }
    _sentPayloadSignature = signature;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final result = widget.isCorrection
          ? await widget.api.requestCorrection(
              widget.submission!.id,
              counts: counts,
              reason: _reason.text,
              clientMutationId: _clientMutationId,
            )
          : await widget.api.submit(
              widget.societyId!,
              month: widget.month!,
              counts: counts,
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
    final title = widget.isCorrection
        ? MembershipText.correctionTitle
        : MembershipText.submitMonth(_monthLabel);
    return PopScope(
      canPop: _done == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_done != null);
      },
      child: Scaffold(
        appBar: recordFormAppBar(
          context,
          title: title,
          subtitle: widget.isCorrection ? _monthLabel : MembershipText.title,
          onClose: () => Navigator.of(context).pop(_done != null),
        ),
        body: _done != null
            ? _confirmation(context)
            : _checking
            ? _check(context)
            : _form(context),
        bottomNavigationBar: _done != null ? null : _actions(),
      ),
    );
  }

  Widget _actions() {
    if (_checking) {
      return BottomActionBar(
        secondary: OutlinedButton(
          key: const ValueKey('membershipForm.back'),
          onPressed: _sending ? null : () => setState(() => _checking = false),
          child: const Text(MembershipText.back),
        ),
        primary: FilledButton(
          key: const ValueKey('membershipForm.send'),
          onPressed: _sending ? null : _send,
          child: Text(
            widget.isCorrection
                ? MembershipText.sendCorrection
                : MembershipText.send,
          ),
        ),
      );
    }
    return BottomActionBar(
      primary: FilledButton(
        key: const ValueKey('membershipForm.check'),
        onPressed: () => setState(() {
          _tried = true;
          if (_formError == null) _checking = true;
        }),
        child: const Text(MembershipText.check),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final l = context.l10n;
    final counts = _counts;
    final labels = [
      MembershipText.male18,
      MembershipText.female18,
      MembershipText.maleUnder18,
      MembershipText.femaleUnder18,
    ];
    const keys = ['male18Plus', 'female18Plus', 'maleUnder18', 'femaleUnder18'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      children: [
        for (var i = 0; i < 4; i++) ...[
          TextField(
            key: ValueKey('membershipForm.${keys[i]}'),
            controller: _fields[i],
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: labels[i],
              errorText:
                  _tried && parseCount(_fields[i].text, max: _max) == null
                  ? MembershipText.countError
                  : null,
            ),
          ),
          const SizedBox(height: 12),
        ],
        Semantics(
          liveRegion: true,
          child: Row(
            children: [
              const Expanded(
                child: Text(MembershipText.total, style: RecordStyle.label),
              ),
              Text(
                counts == null ? '—' : l.number(counts.total),
                key: const ValueKey('membershipForm.total'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
        ),
        const Text(MembershipText.totalHint, style: RecordStyle.caption),
        const SizedBox(height: 6),
        const Text(MembershipText.excoNote, style: RecordStyle.caption),
        if (widget.isCorrection) ...[
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('membershipForm.reason'),
            controller: _reason,
            maxLength: 500,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: MembershipText.reason,
              hintText: MembershipText.reasonHint,
              errorText: _tried && _reason.text.trim().length < 3
                  ? MembershipText.reasonRequired
                  : null,
            ),
          ),
        ],
        if (_tried && _formError == MembershipText.sameFigures) ...[
          const SizedBox(height: 8),
          const NoticeLine(MembershipText.sameFigures),
        ],
      ],
    );
  }

  Widget _check(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
    children: [
      Text(
        MembershipText.checkTitle,
        style: RecordStyle.screenTitle.copyWith(fontSize: 18),
      ),
      const SizedBox(height: 4),
      Text(
        '${MembershipText.reportingMonth}: $_monthLabel',
        key: const ValueKey('membershipForm.checkMonth'),
        style: RecordStyle.caption,
      ),
      const SizedBox(height: 12),
      RecordCard(children: [MembershipFiguresView(counts: _counts!)]),
      if (widget.isCorrection) ...[
        const SizedBox(height: 10),
        Text('“${_reason.text.trim()}”', style: RecordStyle.value),
      ],
      if (_error != null) ...[
        const SizedBox(height: 12),
        Semantics(
          liveRegion: true,
          child: Container(
            key: const ValueKey('membershipForm.error'),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _confirmation(BuildContext context) => StateMessage(
    key: const ValueKey('membershipForm.done'),
    icon: Icons.check_circle_outline,
    tone: StateTone.success,
    title: widget.isCorrection
        ? MembershipText.doneCorrection
        : MembershipText.doneSubmitted,
    // A correction counts only once the SPC approves it, so the figures
    // shown are the ones sent.
    message: '$_monthLabel · ${context.l10n.number(_counts!.total)} members',
    primaryLabel: context.l10n.commonClose,
    onPrimary: () => Navigator.of(context).pop(true),
  );
}

/// The way in from Members & Exco, under the society's members.
class MonthlyMembershipLink extends StatelessWidget {
  const MonthlyMembershipLink({super.key, required this.onTap});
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
      key: const ValueKey('membership.monthly'),
      minTileHeight: 56,
      leading: const Icon(Icons.calendar_month_outlined),
      title: const Text(MembershipText.title),
      subtitle: const Text('Members by age and gender, each month'),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}
