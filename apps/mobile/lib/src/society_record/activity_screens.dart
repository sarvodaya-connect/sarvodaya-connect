import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/activity_l10n.dart';
import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../l10n/record_l10n.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/count_field.dart';
import '../widgets/state_views.dart';
import '../incidents/assessment_queue.dart' show newClientMutationId;
import 'activity_picker.dart';
import 'record_widgets.dart';
import 'sdg_widgets.dart';
import 'society_record_api.dart';
import 'society_record_models.dart';
import '../classification/methodology.dart';
import 'officer_view.dart';

const _dense = InputDecoration(
  isDense: true,
  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
);

List<String> _stepTitles(AppLocalizations l) => [
  l.actStepDetails,
  l.actStepPeople,
  l.actStepResources,
  l.actStepCheck,
];

/// The next step's button: "Next: Participants".
String _nextLabel(AppLocalizations l, int step) => switch (step) {
  0 => l.actNextPeople,
  1 => l.actNextResources,
  _ => l.actNextCheck,
};

/// V5 M09a–M09d: the Society Officer plans an activity in four steps and
/// sends it to the SPC, who reviews its classification and approves it. Also
/// used to change an activity that is waiting or was sent back.
///
/// Issue #275: one searchable Activity name chooses a catalogue entry, which
/// supplies the title and classification, or Other, which needs a title and
/// a description of at least 10 characters.
class ActivityWizardScreen extends StatefulWidget {
  const ActivityWizardScreen({
    super.key,
    required this.societyId,
    required this.societyName,
    required this.year,
    this.spcName,
    this.existing,
  });

  final String societyId;
  final String societyName;
  final int year;
  final String? spcName;

  /// The activity being changed, or null for a new one.
  final WorkPlanActivity? existing;

  @override
  State<ActivityWizardScreen> createState() => _ActivityWizardScreenState();
}

class _ActivityWizardScreenState extends State<ActivityWizardScreen> {
  late final _existing = widget.existing;
  late final _name = TextEditingController(text: _existing?.name);
  late final _description = TextEditingController(text: _existing?.description);
  late final _dates = TextEditingController(text: _existing?.datesLabel);
  late final _cost = TextEditingController(
    text: _existing == null ? '' : formatAmount(_existing.allocatedCost),
  );
  late final _partners = TextEditingController(text: _existing?.partners);
  late final _resources = TextEditingController(
    text: _existing?.resourcesNeeded,
  );
  late final _hours = TextEditingController(
    text: _existing?.volunteerHours?.toString(),
  );
  late int _month = _existing?.month ?? 1;

  /// An activity from before the catalogue starts with nothing picked.
  late PickedActivity? _picked = switch (_existing) {
    final a? when a.catalogueEntry != null => PickedCatalogue(
      a.catalogueEntry!,
    ),
    final a? when a.isOther => const PickedOther(),
    _ => null,
  };
  bool get _isOther => _picked is PickedOther;
  late final _people = <String, int>{
    'female': _existing?.femaleParticipants ?? 0,
    'male': _existing?.maleParticipants ?? 0,
    'youth': _existing?.youthParticipants ?? 0,
    'households': _existing?.householdsBenefited ?? 0,
    'womenHeaded': _existing?.womenHeadedHouseholds ?? 0,
  };

  /// Issue #132: counts whose box does not hold a valid number right now.
  final _invalidCounts = <String>{};
  var _step = 0;
  var _attempted = false;
  var _saving = false;
  String? _error;
  ActivityDetail? _sent;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _description,
      _dates,
      _cost,
      _partners,
      _resources,
      _hours,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  double? get _costValue =>
      double.tryParse(_cost.text.replaceAll(',', '').trim());

  /// Plain-language problems with the current step, or empty when it is fine.
  List<String> _problems(int step) {
    final l = context.l10n;
    return switch (step) {
      0 => [
        if (_picked == null) l.actChooseActivity,
        if (_isOther && _name.text.trim().length < 3) l.actOtherTitleShort,
        if (_isOther && _description.text.trim().length < 10)
          l.actDescriptionShort,
      ],
      1 => [
        if (_invalidCounts.isNotEmpty) l.countFixBeforeNext,
        if (_people['youth']! > _people['female']! + _people['male']!)
          l.actYouthTooMany,
        if (_people['womenHeaded']! > _people['households']!)
          l.actWomenHeadedTooMany,
      ],
      2 => [if (_costValue == null || _costValue! < 0) l.actCostInvalid],
      _ => const [],
    };
  }

  void _next() {
    setState(() => _attempted = true);
    if (_problems(_step).isNotEmpty) return;
    setState(() {
      _attempted = false;
      _step += 1;
    });
  }

  /// Issue #277: one id for this new activity, the same on every retry.
  final _clientMutationId = newClientMutationId();

  ActivityInput get _input => ActivityInput(
    year: _existing?.year ?? widget.year,
    month: _month,
    clientMutationId: _existing == null ? _clientMutationId : null,
    catalogueRef: switch (_picked) {
      PickedCatalogue(:final entry) => entry.ref,
      PickedOther() => otherActivityRef,
      null => null,
    },
    name: switch (_picked) {
      PickedCatalogue(:final entry) => entry.name,
      _ => _name.text.trim(),
    },
    description: _description.text.trim(),
    allocatedCost: _costValue ?? 0,
    datesLabel: _dates.text,
    femaleParticipants: _people['female'],
    maleParticipants: _people['male'],
    youthParticipants: _people['youth'],
    householdsBenefited: _people['households'],
    womenHeadedHouseholds: _people['womenHeaded'],
    partners: _partners.text,
    resourcesNeeded: _resources.text,
    volunteerHours: int.tryParse(_hours.text.trim()),
  );

  Future<void> _send() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final api = DemoScope.read(context).societyRecords;
    try {
      final existing = _existing;
      final sent = existing == null
          ? await api.createActivity(widget.societyId, _input)
          : await api.updateActivity(widget.societyId, existing.id, _input);
      if (mounted) setState(() => _sent = sent);
    } on SocietyRecordException catch (error) {
      if (mounted) {
        final l = context.l10n;
        setState(
          () => _error = error.offline
              ? l.actOffline
              // The app wrote this failure itself, so it has a translation;
              // a message from the server stays as sent until phase 9.
              : error.failure != null
              ? l.actFailureKept(l.failure(error.failure!))
              : l.actServerError(error.message),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sent = _sent;
    if (sent != null) return _SentScreen(detail: sent, spcName: widget.spcName);
    final problems = _attempted ? _problems(_step) : const <String>[];
    final l = context.l10n;
    final titles = _stepTitles(l);
    return Scaffold(
      appBar: recordFormAppBar(
        context,
        title: _existing == null ? l.actNewTitle : l.actChangeTitle,
        subtitle: l.actWizardSubtitle(
          widget.societyName,
          '${_existing?.year ?? widget.year}',
        ),
        onClose: _saving ? () {} : null,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          Semantics(
            header: true,
            label: l.actStepSemantics('${_step + 1}', titles[_step]),
            excludeSemantics: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.actStepOf('${_step + 1}'),
                  style: RecordStyle.sectionLabel,
                ),
                const SizedBox(height: 2),
                Text(titles[_step], style: RecordStyle.screenTitle),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...switch (_step) {
            0 => _details(),
            1 => _participants(),
            2 => _resourcesStep(),
            _ => _check(),
          },
          for (final problem in problems) ...[
            const SizedBox(height: 8),
            RecordNote(
              icon: Icons.error_outline,
              tone: NoteTone.error,
              message: problem,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            RecordNote(
              icon: Icons.error_outline,
              tone: NoteTone.error,
              title: l.actNotSent,
              message: _error!,
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          onPressed: _saving
              ? null
              : _step == 0
              ? () => Navigator.of(context).maybePop()
              : () => setState(() {
                  // Going back keeps the last valid numbers.
                  _invalidCounts.clear();
                  _step -= 1;
                }),
          child: Text(_step == 0 ? l.commonCancel : l.commonBack),
        ),
        primary: FilledButton(
          onPressed: _saving ? null : (_step == 3 ? _send : _next),
          child: Text(
            _step == 3
                ? (_saving ? l.actSending : l.actSendToSpc)
                : _nextLabel(l, _step),
          ),
        ),
      ),
    );
  }

  Future<void> _pick() async {
    final picked = await Navigator.of(context).push<PickedActivity>(
      MaterialPageRoute(builder: (_) => const ActivityPickerScreen()),
    );
    if (picked != null && mounted) setState(() => _picked = picked);
  }

  List<Widget> _details() {
    final l = context.l10n;
    final picked = _picked;
    return [
      FieldLabel(l.actFieldActivity, required: true),
      Semantics(
        button: true,
        label: l.actFieldActivity,
        value: switch (picked) {
          PickedCatalogue(:final entry) => '${entry.ref} ${entry.name}',
          PickedOther() => l.actPickOther,
          null => l.actPickHint,
        },
        excludeSemantics: true,
        onTap: _saving ? null : _pick,
        child: InkWell(
          onTap: _saving ? null : _pick,
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: _dense.copyWith(
              suffixIcon: const Icon(Icons.search),
              hintText: l.actPickHint,
            ),
            isEmpty: picked == null,
            child: picked == null
                ? null
                : Text(switch (picked) {
                    PickedCatalogue(:final entry) =>
                      '${entry.ref} · ${entry.name}',
                    PickedOther() => l.actPickOther,
                  }, style: recordInputStyle),
          ),
        ),
      ),
      if (picked case PickedCatalogue(:final entry)) ...[
        const SizedBox(height: 8),
        AppliedSummary(entry: entry),
      ],
      if (_isOther) ...[
        const SizedBox(height: 6),
        Text(l.actPickOtherNote, style: RecordStyle.caption),
        const SizedBox(height: 12),
        FieldLabel(l.actFieldOtherTitle, required: true),
        TextField(
          controller: _name,
          maxLength: 150,
          style: recordInputStyle,
          decoration: _dense.copyWith(counterText: ''),
        ),
      ],
      const SizedBox(height: 12),
      _isOther
          ? FieldLabel(l.actFieldDescription, required: true)
          : FieldLabel(l.actFieldDescriptionOptional),
      TextField(
        controller: _description,
        maxLength: 1000,
        minLines: 3,
        maxLines: 6,
        style: recordInputStyle,
        decoration: _dense.copyWith(counterText: ''),
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) {
          final month = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FieldLabel(l.actFieldMonth, required: true),
              DropdownButtonFormField<int>(
                initialValue: _month,
                isExpanded: true,
                style: recordInputStyle,
                decoration: _dense,
                items: [
                  for (var m = 1; m <= 12; m++)
                    DropdownMenuItem(value: m, child: Text(l.monthName(m))),
                ],
                onChanged: (value) => setState(() => _month = value ?? _month),
              ),
            ],
          );
          final dates = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FieldLabel(l.actFieldDates),
              TextField(
                controller: _dates,
                maxLength: 60,
                style: recordInputStyle,
                decoration: _dense.copyWith(
                  hintText: l.actDatesHint,
                  counterText: '',
                ),
              ),
            ],
          );
          if (constraints.maxWidth < 330) {
            return Column(children: [month, const SizedBox(height: 12), dates]);
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: month),
              const SizedBox(width: 10),
              Expanded(child: dates),
            ],
          );
        },
      ),
    ];
  }

  List<Widget> _participants() {
    final l = context.l10n;
    return [
      Text(l.actPeopleIntro, style: RecordStyle.body),
      const SizedBox(height: 10),
      for (final (key, label, note) in [
        ('female', l.actFemale, l.actNoteMembers),
        ('male', l.actMale, l.actNoteMembers),
        ('youth', l.actYouth, l.actNoteIncluded),
        ('households', l.actHouseholds, l.actNoteFamilies),
        ('womenHeaded', l.actWomenHeaded, l.actNoteOfHouseholds),
      ])
        _Counter(
          label: label,
          note: note,
          value: _people[key]!,
          onChanged: (value) => setState(() {
            if (value == null) {
              _invalidCounts.add(key);
            } else {
              _invalidCounts.remove(key);
              _people[key] = value;
            }
          }),
        ),
      const SizedBox(height: 6),
      RecordCard(
        color: AppColors.mintSoft,
        padding: const EdgeInsets.all(12),
        children: [
          Text(
            l.actTotalParticipants(
              l.countText(_people['female']! + _people['male']!),
            ),
            style: RecordStyle.value,
          ),
          Text(
            l.actTotalNote(
              l.countText(_people['female']),
              l.countText(_people['male']),
            ),
            style: RecordStyle.caption,
          ),
        ],
      ),
      const SizedBox(height: 8),
      RecordNote(icon: Icons.info_outline, message: l.actSpcReviewsNote),
    ];
  }

  List<Widget> _resourcesStep() {
    final l = context.l10n;
    return [
      FieldLabel(l.actFieldCost, required: true),
      TextField(
        controller: _cost,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]')),
        ],
        style: recordInputStyle,
        decoration: _dense.copyWith(
          helperText: l.actCostHelp,
          helperStyle: RecordStyle.caption,
        ),
      ),
      const SizedBox(height: 12),
      FieldLabel(l.actFieldPartners),
      TextField(
        controller: _partners,
        maxLength: 500,
        style: recordInputStyle,
        decoration: _dense.copyWith(counterText: ''),
      ),
      const SizedBox(height: 12),
      FieldLabel(l.actFieldResources),
      TextField(
        controller: _resources,
        maxLength: 500,
        minLines: 2,
        maxLines: 4,
        style: recordInputStyle,
        decoration: _dense.copyWith(counterText: ''),
      ),
      const SizedBox(height: 12),
      FieldLabel(l.actFieldHours),
      TextField(
        controller: _hours,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: recordInputStyle,
        decoration: _dense,
      ),
    ];
  }

  List<Widget> _check() {
    final input = _input;
    final l = context.l10n;
    Widget section(String title, int step, List<KeyValue> values) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RecordCard(
        title: title,
        trailing: TextButton(
          onPressed: _saving ? null : () => setState(() => _step = step),
          child: Text(l.actChange),
        ),
        children: [KeyValueGrid(values)],
      ),
    );
    return [
      section(l.actStepDetails, 0, [
        KeyValue(l.actKvActivity, input.name),
        KeyValue(
          l.actKvWhen,
          [
            if (input.datesLabel?.trim().isNotEmpty ?? false)
              input.datesLabel!.trim(),
            l.monthYear(input.month, input.year),
          ].join(' · '),
        ),
        KeyValue(
          l.actKvReference,
          input.catalogueRef == otherActivityRef
              ? l.actNotListed
              : input.catalogueRef ?? '—',
        ),
        if (catalogueActivity(input.catalogueRef) case final entry?) ...[
          KeyValue(
            l.actFieldDimension,
            l.dimension(ActivityDimension.fromApi(entry.dimension)!),
          ),
          KeyValue(
            l.actFieldSector,
            entry.sectors.map(l.sectorCode).join(', '),
          ),
        ],
      ]),
      section(l.actStepPeople, 1, [
        KeyValue(l.actFemale, l.countText(input.femaleParticipants)),
        KeyValue(l.actMale, l.countText(input.maleParticipants)),
        KeyValue(l.actYouth, l.countText(input.youthParticipants)),
        KeyValue(l.actHouseholds, l.countText(input.householdsBenefited)),
        KeyValue(l.actWomenHeaded, l.countText(input.womenHeadedHouseholds)),
      ]),
      section(l.actStepResources, 2, [
        KeyValue(l.actKvCost, l.actCostPlanning(l.lkr(input.allocatedCost))),
        KeyValue(
          l.actKvPartners,
          (input.partners?.trim().isEmpty ?? true)
              ? '—'
              : input.partners!.trim(),
        ),
        KeyValue(l.actKvHours, l.countText(input.volunteerHours)),
      ]),
      RecordNote(
        icon: Icons.send_outlined,
        tone: NoteTone.success,
        message: l.actGoesToReview(
          widget.spcName == null ? l.actYourSpc : '${widget.spcName} (SPC)',
        ),
      ),
    ];
  }
}

/// A count with − and + buttons and a number field (M09b). Issue #132: the
/// number can be typed straight in; [onChanged] gets null while it is not a
/// valid count.
class _Counter extends StatelessWidget {
  const _Counter({
    required this.label,
    required this.note,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String note;
  final int value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RecordCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: RecordStyle.value),
                      Text(note, style: RecordStyle.caption),
                    ],
                  ),
                ),
              ),
              CountField(
                label: label,
                value: value,
                onChanged: onChanged,
                max: maxActivityCount,
                decreaseTooltip: l.actFewer(label).toLowerCase(),
                increaseTooltip: l.actMore(label).toLowerCase(),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The API's limit for each activity count (activities.dto.ts MAX_PEOPLE).
const maxActivityCount = 100000;

/// M09s: sent to the SPC.
class _SentScreen extends StatelessWidget {
  const _SentScreen({required this.detail, this.spcName});

  final ActivityDetail detail;
  final String? spcName;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: recordFormAppBar(
        context,
        title: l.actNewTitle,
        subtitle: detail.societyName,
        onClose: () => Navigator.of(context).pop(true),
      ),
      body: StateMessage(
        icon: Icons.check_circle_outline,
        title: l.actSentTitle,
        message: l.actSentBody(
          detail.activity.name,
          spcName == null ? l.actYourSpc : '$spcName (SPC)',
        ),
        primaryLabel: l.actBackToPlan,
        onPrimary: () => Navigator.of(context).pop(true),
      ),
    );
  }
}

/// Loads one activity with the standard loading, error and no-access states.
class _ActivityLoader extends StatefulWidget {
  const _ActivityLoader({required this.activityId, required this.builder});

  final String activityId;
  final Widget Function(
    BuildContext context,
    ActivityDetail detail,
    VoidCallback reload,
  )
  builder;

  @override
  State<_ActivityLoader> createState() => _ActivityLoaderState();
}

class _ActivityLoaderState extends State<_ActivityLoader> {
  ActivityDetail? _detail;
  SocietyRecordException? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _detail = null;
      _error = null;
    });
    try {
      final detail = await DemoScope.read(context).societyRecords
          .fetchActivity(widget.activityId);
      if (mounted) setState(() => _detail = detail);
    } on SocietyRecordException catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final l = context.l10n;
    if (error != null) {
      if (error.status == 404 || error.status == 403) {
        return NoAccessView(
          title: l.actNoAccessTitle,
          message: l.actNoAccessBody,
          backLabel: l.commonBack,
          onBack: () => Navigator.of(context).maybePop(),
        );
      }
      return StateMessage(
        icon: Icons.error_outline,
        tone: StateTone.error,
        isAlert: true,
        title: l.actLoadFailed,
        message: l.actNothingChanged(l.recordError(error)),
        primaryLabel: l.commonTryAgain,
        onPrimary: _load,
      );
    }
    final detail = _detail;
    if (detail == null) {
      return LoadingSkeleton(label: l.actLoading);
    }
    return widget.builder(context, detail, _load);
  }
}

/// Activity summary and participants, view only (M09d, M51).
class ActivityDetailsCards extends StatelessWidget {
  const ActivityDetailsCards({super.key, required this.detail});

  final ActivityDetail detail;

  @override
  Widget build(BuildContext context) {
    final activity = detail.activity;
    final sentBy = activity.createdBy;
    final submitted = activity.submittedAt;
    final l = context.l10n;
    // Roles above the Society Officer see the classification with the
    // methodology's icons; the officer's screen stays as it is.
    final icons = !isSocietyOfficerView(context);
    final classification = ShownClassification.of(activity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RecordCard(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(activity.name, style: RecordStyle.cardTitle),
                ),
                const SizedBox(width: 8),
                // A long Sinhala or Tamil status wraps instead of running off
                // a small screen.
                Flexible(child: ActivityStatusChip(activity)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                detail.societyName,
                if (sentBy != null) l.actSentBy(l.actor(sentBy)),
                if (submitted != null) l.dateTime(submitted),
              ].join(' · '),
              style: RecordStyle.caption,
            ),
            if (activity.description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(activity.description, style: RecordStyle.body),
            ],
            const SizedBox(height: 10),
            KeyValueGrid([
              KeyValue(l.actKvWhen, l.activityWhen(activity)),
              if (activity.catalogueRef != null)
                KeyValue(
                  l.actKvReference,
                  activity.isOther ? l.actNotListed : activity.catalogueRef!,
                ),
              if (!icons) ...[
                KeyValue(l.actFieldSector, l.activitySectors(activity) ?? '—'),
                KeyValue(
                  l.actFieldDimension,
                  activity.dimension == null
                      ? '—'
                      : l.dimension(activity.dimension!),
                ),
              ],
              KeyValue(
                l.actKvCost,
                l.actCostPlanning(l.lkr(activity.allocatedCost)),
              ),
              if (activity.partners != null)
                KeyValue(l.actKvPartners, activity.partners!),
              if (activity.volunteerHours != null)
                KeyValue(l.actKvHours, l.countText(activity.volunteerHours)),
            ]),
            if (icons && !classification.isEmpty) ...[
              const Divider(height: 22),
              ClassificationSummary(classification),
            ],
          ],
        ),
        const SizedBox(height: 10),
        RecordCard(
          title: l.actStepPeople,
          children: [
            KeyValueGrid([
              KeyValue(l.actFemale, l.countText(activity.femaleParticipants)),
              KeyValue(l.actMale, l.countText(activity.maleParticipants)),
              KeyValue(l.actYouth, l.countText(activity.youthParticipants)),
              KeyValue(
                l.actHouseholds,
                l.countText(activity.householdsBenefited),
              ),
              KeyValue(
                l.actWomenHeaded,
                l.countText(activity.womenHeadedHouseholds),
              ),
            ]),
          ],
        ),
      ],
    );
  }
}

/// M09 activity: what the Society Officer sent, its SPC status and, when it
/// is waiting or was sent back, a way to change it.
class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({
    super.key,
    required this.activityId,
    required this.societyName,
    this.spcName,
  });

  final String activityId;
  final String societyName;
  final String? spcName;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.l10n.actKvActivity)),
    body: _ActivityLoader(
      activityId: activityId,
      builder: (context, detail, reload) {
        final activity = detail.activity;
        final l = context.l10n;
        return ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            if (activity.status == ActivityStatus.sentBack) ...[
              RecordNote(
                icon: Icons.undo,
                tone: NoteTone.warning,
                title: l.actSentBackBy(
                  activity.reviewedBy == null
                      ? l.actTheSpc
                      : l.actor(activity.reviewedBy!),
                ),
                message: activity.reviewComment ?? l.actChangeAndResend,
              ),
              const SizedBox(height: 10),
            ],
            if (activity.status == ActivityStatus.approved &&
                isSocietyOfficerView(context)) ...[
              RecordCard(
                title: l.actSdgsChosen,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final sdg in activity.sdgs) SdgChip(sdg)],
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            ActivityDetailsCards(detail: detail),
            if (detail.canEdit) ...[
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => ActivityWizardScreen(
                        societyId: detail.societyId,
                        societyName: societyName,
                        year: activity.year,
                        spcName: spcName,
                        existing: activity,
                      ),
                    ),
                  );
                  if (changed == true) reload();
                },
                child: Text(
                  activity.status == ActivityStatus.sentBack
                      ? l.actChangeSendAgain
                      : l.actChangeTitle,
                ),
              ),
            ],
          ],
        );
      },
    ),
  );
}

/// V5 M50: the SPC's activities waiting for approval and recent approvals.
class ActivitiesToApproveScreen extends StatefulWidget {
  const ActivitiesToApproveScreen({super.key});

  @override
  State<ActivitiesToApproveScreen> createState() =>
      _ActivitiesToApproveScreenState();
}

class _ActivitiesToApproveScreenState extends State<ActivitiesToApproveScreen> {
  ActivityQueue? _queue;
  SocietyRecordException? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final queue = await DemoScope.read(context).societyRecords
          .fetchActivityQueue();
      if (mounted) setState(() => _queue = queue);
    } on SocietyRecordException catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<void> _review(ActivityQueueItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ActivityReviewScreen(
          activityId: item.id,
          waitingAfter: (_queue?.waiting.length ?? 1) - 1,
        ),
      ),
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final queue = _queue;
    final error = _error;
    final now = DemoScope.of(context).now;
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.actQueueTitle, style: RecordStyle.screenTitle),
            if (queue != null)
              Text(
                l.actQueueSubtitle(
                  queue.societyCount,
                  l.countText(queue.waiting.length),
                ),
                style: RecordStyle.screenSubtitle,
              ),
          ],
        ),
      ),
      body: error != null
          ? (error.status == 403
                ? NoAccessView(
                    title: l.actOnlySpcTitle,
                    message: l.actOnlySpcBody,
                    backLabel: l.commonBack,
                    onBack: () => Navigator.of(context).maybePop(),
                  )
                : StateMessage(
                    icon: Icons.error_outline,
                    tone: StateTone.error,
                    isAlert: true,
                    title: l.actQueueLoadFailed,
                    message: l.actNothingChanged(l.recordError(error)),
                    primaryLabel: l.commonTryAgain,
                    onPrimary: _load,
                  ))
          : queue == null
          ? LoadingSkeleton(label: l.actQueueLoading)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                children: [
                  // The count up front; the app bar already names the scope.
                  _QueueCount(waiting: queue.waiting.length),
                  // Nothing waiting: the count card above already says so.
                  if (queue.waiting.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(l.actWaitingForYou, style: RecordStyle.sectionLabel),
                    const SizedBox(height: 8),
                  ],
                  if (queue.waiting.isNotEmpty)
                    for (final item in queue.waiting) ...[
                      _QueueCard(
                        item: item,
                        waiting: _waitingLabel(l, item.submittedAt, now),
                        now: now,
                        onReview: () => _review(item),
                      ),
                      const SizedBox(height: 10),
                    ],
                  const SizedBox(height: 6),
                  Text(l.actApprovedRecently, style: RecordStyle.sectionLabel),
                  const SizedBox(height: 8),
                  if (queue.approvedRecently.isEmpty)
                    Text(l.actNoneApproved, style: RecordStyle.body)
                  else
                    RecordCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        for (final (index, item)
                            in queue.approvedRecently.indexed) ...[
                          if (index > 0) const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: AppColors.leaf,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.name,
                                        style: RecordStyle.value,
                                      ),
                                    ),
                                  ],
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(left: 26),
                                  child: Text(
                                    [
                                      item.societyName,
                                      if (item.approvedAt != null)
                                        l.actApprovedOn(
                                          l.date(item.approvedAt!),
                                        ),
                                    ].join(' · '),
                                    style: RecordStyle.caption,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Padding(
                                  padding: const EdgeInsets.only(left: 26),
                                  child: ClassificationStrip(
                                    ShownClassification.ofQueueItem(item),
                                    sdgNames: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  const SizedBox(height: 12),
                  Text(
                    l.actRuleCaption,
                    style: RecordStyle.caption,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
    );
  }
}

/// "3 Waiting for You": what needs the SPC, in one glance.
class _QueueCount extends StatelessWidget {
  const _QueueCount({required this.waiting});

  final int waiting;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final busy = waiting > 0;
    final colour = busy ? AppColors.warning : AppColors.leaf;
    return Container(
      key: const ValueKey('queue.count'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: busy ? AppColors.warningSoft : const Color(0xFFE4EFE5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              busy ? Icons.pending_actions_rounded : Icons.task_alt_rounded,
              color: colour,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              busy ? l.homeActivitiesToApprove(waiting) : l.actNothingWaiting,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: busy ? AppColors.ink : colour,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// M50: one waiting activity, what it is classified as and a clear Review.
class _QueueCard extends StatelessWidget {
  const _QueueCard({
    required this.item,
    required this.waiting,
    required this.now,
    required this.onReview,
  });

  final ActivityQueueItem item;
  final String waiting;
  final DateTime now;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final classification = ShownClassification.ofQueueItem(item);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        key: ValueKey('queue.item.${item.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: onReview,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(item.name, style: RecordStyle.cardTitle),
                  ),
                  const SizedBox(width: 8),
                  RecordChip(waiting, tone: ChipTone.warning),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.apartment_rounded,
                    size: 15,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      [
                        item.societyName,
                        ?item.sentBy?.displayName,
                        if (item.submittedAt != null)
                          l.actSentWhen(l.recordWhen(item.submittedAt!, now)),
                      ].join(' · '),
                      style: RecordStyle.caption,
                    ),
                  ),
                ],
              ),
              if (!classification.isEmpty) ...[
                const SizedBox(height: 10),
                ClassificationStrip(classification),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: ValueKey('queue.review.${item.id}'),
                  onPressed: onReview,
                  icon: const Icon(Icons.fact_check_outlined, size: 18),
                  label: Text(l.actReviewTitle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "New" for today, otherwise "2 days".
String _waitingLabel(AppLocalizations l, DateTime? submittedAt, DateTime now) {
  if (submittedAt == null) return l.actWaiting;
  final days = now.difference(submittedAt).inDays;
  return days <= 0 ? l.actNew : l.actDays(days);
}

/// V5 M51 (choose the UN SDGs and approve), M51b (send back) and M52
/// (approved).
class ActivityReviewScreen extends StatefulWidget {
  const ActivityReviewScreen({
    super.key,
    required this.activityId,
    this.waitingAfter = 0,
  });

  final String activityId;

  /// How many activities stay waiting after this one, for "Next activity".
  final int waitingAfter;

  @override
  State<ActivityReviewScreen> createState() => _ActivityReviewScreenState();
}

class _ActivityReviewScreenState extends State<ActivityReviewScreen> {
  /// The SPC's own choices: additions for a catalogue activity, the whole
  /// classification for Other, the SDGs for an older activity (issue #275).
  var _sdgs = <int>[];
  var _categories = <String>[];
  ActivityDimension? _dimension;
  var _saving = false;
  String? _error;
  ActivityDetail? _approved;
  bool _needsReload = false;

  /// What to send, or the first thing missing.
  Object _approval(ActivityDetail detail) {
    final activity = detail.activity;
    final l = context.l10n;
    if (activity.catalogueEntry != null) {
      return ActivityApproval(
        reviewedVersion: detail.version,
        categories: _categories,
        sdgs: _sdgs,
      );
    }
    if (activity.isOther) {
      if (_dimension == null) return l.actChooseDimension;
      if (_categories.isEmpty) return l.actChooseSector;
      if (_sdgs.isEmpty) return l.actChooseOne;
      return ActivityApproval(
        reviewedVersion: detail.version,
        dimensions: [_dimension!],
        categories: _categories,
        sdgs: _sdgs,
      );
    }
    return _sdgs.isEmpty
        ? l.actChooseOne
        : ActivityApproval(reviewedVersion: detail.version, sdgs: _sdgs);
  }

  Future<void> _approve(ActivityDetail detail) async {
    final approval = _approval(detail);
    if (approval is String) {
      setState(() => _error = approval);
      // The note sits below the goals, often off screen; say it by the buttons too.
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(approval)));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final approved = await DemoScope.read(context).societyRecords
          .approveActivity(detail.activity.id, approval as ActivityApproval);
      if (mounted) setState(() => _approved = approved);
    } on SocietyRecordException catch (error) {
      if (mounted) {
        setState(() {
          _error = context.l10n.recordError(error);
          _needsReload = error.status == 409;
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendBack(ActivityDetail detail) async {
    final officer =
        detail.activity.createdBy?.displayName ?? context.l10n.actTheOfficer;
    final comment = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _SendBackSheet(officer: officer),
    );
    if (comment == null || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await DemoScope.read(context).societyRecords
          .sendBackActivity(detail.activity.id, comment: comment);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.actSentBackTo(officer))),
      );
      Navigator.of(context).pop();
    } on SocietyRecordException catch (error) {
      if (mounted) setState(() => _error = context.l10n.recordError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Issue #275: a catalogue activity's applied classification, fixed, with
  /// the SPC's additions; or Other, which the SPC classifies.
  Widget _classification(WorkPlanActivity activity) {
    final l = context.l10n;
    final entry = activity.catalogueEntry;
    final lockedSdgs = activity.appliedSdgs;
    final lockedSectors = activity.appliedCategories;
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(text, style: RecordStyle.value),
    );
    return RecordCard(
      title: l.actReviewClassification,
      children: [
        Text(
          entry != null
              ? l.actReviewAppliedHint(entry.ref)
              : l.actReviewOtherHint,
          style: RecordStyle.caption,
        ),
        label(l.actFieldDimension),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (entry != null)
              ChoiceChip(
                avatar: MethodologyIcon(
                  dimensionStyle(entry.dimension),
                  size: 22,
                ),
                label: Text(
                  '${l.dimension(ActivityDimension.fromApi(entry.dimension)!)} · ${l.actFixed}',
                ),
                selected: true,
                onSelected: null,
              )
            else
              for (final dimension in ActivityDimension.values)
                ChoiceChip(
                  key: ValueKey('review.dimension.${dimension.api}'),
                  avatar: MethodologyIcon(
                    dimensionStyle(dimension.api),
                    size: 22,
                  ),
                  label: Text(l.dimension(dimension)),
                  selected: _dimension == dimension,
                  onSelected: _saving || _needsReload
                      ? null
                      : (_) => setState(() {
                          _dimension = dimension;
                          _error = null;
                        }),
                ),
          ],
        ),
        label(l.actReviewSectors),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final code in sectorCodes)
              FilterChip(
                key: ValueKey('review.sector.$code'),
                avatar: MethodologyIcon(sectorStyle(code), size: 22),
                // The icon stands in for the tick, so the chip keeps its size.
                showCheckmark: false,
                label: Text(
                  lockedSectors.contains(code)
                      ? '${l.sectorCode(code)} · ${l.actFixed}'
                      : entry != null && _categories.contains(code)
                      ? '${l.sectorCode(code)} · ${l.actAddedByYou}'
                      : l.sectorCode(code),
                ),
                selected:
                    lockedSectors.contains(code) || _categories.contains(code),
                onSelected:
                    _saving || _needsReload || lockedSectors.contains(code)
                    ? null
                    : (on) => setState(() {
                        _categories = on
                            ? [..._categories, code]
                            : (_categories.where((c) => c != code).toList());
                        _error = null;
                      }),
              ),
          ],
        ),
        label(l.actSdgs),
        SdgGrid(
          selected: _sdgs,
          locked: lockedSdgs,
          enabled: !_saving && !_needsReload,
          onChanged: (sdgs) => setState(() {
            _sdgs = sdgs;
            _error = null;
          }),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final approved = _approved;
    if (approved != null) {
      return _ApprovedScreen(
        detail: approved,
        waitingAfter: widget.waitingAfter,
      );
    }
    final l = context.l10n;
    return _ActivityLoader(
      activityId: widget.activityId,
      builder: (context, detail, reload) => Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.actReviewTitle, style: RecordStyle.screenTitle),
              Text(detail.societyName, style: RecordStyle.screenSubtitle),
            ],
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          children: [
            ActivityDetailsCards(detail: detail),
            const SizedBox(height: 10),
            if (!detail.canReview)
              RecordNote(
                icon: Icons.lock_outline,
                message: detail.activity.status == ActivityStatus.waitingForSpc
                    ? l.actOnlyThisSpc
                    : l.actNoLongerWaiting,
              )
            else if (detail.activity.catalogueEntry != null ||
                detail.activity.isOther)
              _classification(detail.activity)
            else
              RecordCard(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            text: l.actSdgs,
                            children: const [
                              TextSpan(
                                text: ' *',
                                style: TextStyle(color: AppColors.danger),
                              ),
                            ],
                          ),
                          style: RecordStyle.cardTitle,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          l.actTapGoals(l.countText(_sdgs.length)),
                          textAlign: TextAlign.end,
                          style: RecordStyle.caption,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SdgGrid(
                    selected: _sdgs,
                    enabled: !_saving && !_needsReload,
                    onChanged: (sdgs) => setState(() {
                      _sdgs = sdgs;
                      _error = null;
                    }),
                  ),
                ],
              ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              RecordNote(
                icon: Icons.error_outline,
                tone: NoteTone.error,
                message: _error!,
              ),
            ],
          ],
        ),
        bottomNavigationBar: _needsReload
            ? BottomActionBar(
                primary: FilledButton(
                  onPressed: () {
                    setState(() {
                      _needsReload = false;
                      _error = null;
                      _sdgs = [];
                      _categories = [];
                      _dimension = null;
                    });
                    reload();
                  },
                  child: Text(l.commonTryAgain),
                ),
              )
            : detail.canReview
            ? BottomActionBar(
                secondary: OutlinedButton(
                  onPressed: _saving ? null : () => _sendBack(detail),
                  child: Text(l.actSendBack),
                ),
                primary: FilledButton.icon(
                  onPressed: _saving ? null : () => _approve(detail),
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: Text(_saving ? l.actSaving : l.actApprove),
                ),
              )
            : null,
      ),
    );
  }
}

/// M51b: what should change (optional).
class _SendBackSheet extends StatefulWidget {
  const _SendBackSheet({required this.officer});

  final String officer;

  @override
  State<_SendBackSheet> createState() => _SendBackSheetState();
}

class _SendBackSheetState extends State<_SendBackSheet> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.actSendBackTitle(widget.officer),
            style: RecordStyle.screenTitle,
          ),
          const SizedBox(height: 6),
          Text(l.actSendBackBody, style: RecordStyle.body),
          const SizedBox(height: 12),
          FieldLabel(l.actWhatChange),
          TextField(
            controller: _comment,
            maxLength: 500,
            minLines: 3,
            maxLines: 5,
            style: recordInputStyle,
            decoration: _dense.copyWith(counterText: ''),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l.commonCancel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(_comment.text),
                  child: Text(l.actSendBack),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// M52: approved, with the saved classification and goals.
class _ApprovedScreen extends StatelessWidget {
  const _ApprovedScreen({required this.detail, required this.waitingAfter});

  final ActivityDetail detail;
  final int waitingAfter;

  @override
  Widget build(BuildContext context) {
    final activity = detail.activity;
    final officer = activity.createdBy?.displayName;
    final l = context.l10n;
    final sectors = l.activitySectors(activity);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.actReviewTitle, style: RecordStyle.screenTitle),
            Text(detail.societyName, style: RecordStyle.screenSubtitle),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
        children: [
          const Icon(
            Icons.check_circle_outline,
            size: 56,
            color: AppColors.leaf,
          ),
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Text(
              l.actApprovedTitle,
              textAlign: TextAlign.center,
              style: RecordStyle.screenTitle,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            officer == null
                ? l.actApprovedBody(activity.name, detail.societyName)
                : l.actApprovedBodyNotified(
                    activity.name,
                    detail.societyName,
                    officer,
                  ),
            textAlign: TextAlign.center,
            style: RecordStyle.body,
          ),
          const SizedBox(height: 16),
          // Issue #171: the classification the server saved, not the taps made.
          if (activity.dimension != null || sectors != null) ...[
            KeyValueGrid([
              if (activity.dimension case final dimension?)
                KeyValue(l.actFieldDimension, l.dimension(dimension)),
              if (sectors != null) KeyValue(l.actReviewSectors, sectors),
            ]),
            const SizedBox(height: 16),
          ],
          for (final sdg in activity.sdgs)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: Image.asset(sdgAsset(sdg), width: 44, height: 44),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'SDG $sdg · ${l.sdg(sdg)}',
                      style: RecordStyle.value,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: waitingAfter > 0
            ? OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.actNextActivity(l.countText(waitingAfter))),
              )
            : null,
        primary: FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.actDone),
        ),
      ),
    );
  }
}
