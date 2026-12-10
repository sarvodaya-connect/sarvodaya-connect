import 'package:flutter/material.dart';

import '../l10n/activity_l10n.dart';
import '../l10n/l10n.dart';
import '../motion/app_motion.dart';
import '../theme/app_theme.dart';
import '../widgets/state_views.dart';
import 'activity_screens.dart';
import 'officer_view.dart';
import 'record_widgets.dart';
import 'sdg_widgets.dart';
import 'society_record_models.dart';
import '../classification/methodology.dart';

/// V5 M09 (list) and M09c (calendar): the year's activities with their SPC
/// status. Allocated costs are planning figures, not payments.
class WorkPlanView extends StatefulWidget {
  const WorkPlanView({
    super.key,
    required this.plan,
    required this.societyId,
    required this.societyName,
    required this.reload,
    this.spcName,
  });

  final WorkPlan plan;
  final String societyId;
  final String societyName;
  final String? spcName;
  final VoidCallback reload;

  @override
  State<WorkPlanView> createState() => _WorkPlanViewState();
}

class _WorkPlanViewState extends State<WorkPlanView> {
  var _calendar = false;
  int? _month;

  Future<void> _add() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ActivityWizardScreen(
          societyId: widget.societyId,
          societyName: widget.societyName,
          year: widget.plan.year,
          spcName: widget.spcName,
        ),
      ),
    );
    if (added == true) widget.reload();
  }

  Future<void> _open(WorkPlanActivity activity) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ActivityDetailScreen(
          activityId: activity.id,
          societyName: widget.societyName,
          spcName: widget.spcName,
        ),
      ),
    );
    widget.reload();
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final l = context.l10n;
    final approved = plan.count(ActivityStatus.approved);
    final waiting = plan.count(ActivityStatus.waitingForSpc);
    final sentBack = plan.count(ActivityStatus.sentBack);
    final officerView = isSocietyOfficerView(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l.wpTitle('${plan.year}'),
                style: RecordStyle.cardTitle,
              ),
            ),
            if (plan.canAddActivities && !officerView)
              FilledButton.icon(
                key: const ValueKey('workPlan.add'),
                style: compactFilledStyle,
                onPressed: _add,
                icon: const Icon(Icons.add, size: 16),
                label: Text(l.wpAdd),
              ),
          ],
        ),
        // The Society Officer's Add is larger and easier to tap: its own
        // full-width line, so long labels and large text still fit.
        if (plan.canAddActivities && officerView) ...[
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey('workPlan.add'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: _add,
            icon: const Icon(Icons.add, size: 24),
            label: Text(l.wpAdd),
          ),
        ],
        const SizedBox(height: 10),
        if (plan.activities.isEmpty)
          StateMessage(
            icon: Icons.event_note_outlined,
            title: l.wpEmptyTitle('${plan.year}'),
            message: l.wpEmptyBody,
            primaryLabel: plan.canAddActivities ? l.wpAddFirst : null,
            onPrimary: plan.canAddActivities ? _add : null,
          )
        else ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: false, label: Text(l.wpList)),
              ButtonSegment(value: true, label: Text(l.wpCalendar)),
            ],
            selected: {_calendar},
            onSelectionChanged: (value) =>
                setState(() => _calendar = value.first),
          ),
          const SizedBox(height: 10),
          if (!_calendar) ...[
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Figure(
                      label: l.wpPlanned,
                      value: l.countText(plan.activities.length),
                      note: [
                        l.wpApproved(l.countText(approved)),
                        if (waiting > 0) l.wpWaiting(l.countText(waiting)),
                        if (sentBack > 0) l.wpSentBack(l.countText(sentBack)),
                      ].join(' · '),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Figure(
                      label: l.wpAllocated,
                      value: l.lkr(plan.totalAllocated),
                      note: l.wpNotPayments,
                    ),
                  ),
                ],
              ),
            ),
            for (final month in {for (final a in plan.activities) a.month}) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
                child: Text(
                  l.monthName(month),
                  style: RecordStyle.sectionLabel.copyWith(
                    color: AppColors.pine,
                  ),
                ),
              ),
              RecordCard(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final (index, activity)
                      in plan.activities
                          .where((a) => a.month == month)
                          .indexed) ...[
                    if (index > 0) const Divider(height: 1),
                    _ActivityRow(
                      activity: activity,
                      onTap: () => _open(activity),
                    ),
                  ],
                ],
              ),
            ],
          ] else
            _Calendar(
              plan: plan,
              selected: _month,
              onSelect: (month) => setState(() => _month = month),
              onOpen: _open,
            ),
        ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.value, required this.note});

  final String label;
  final String value;
  final String note;

  @override
  Widget build(BuildContext context) => RecordCard(
    padding: const EdgeInsets.all(12),
    children: [
      Text(label, style: RecordStyle.label),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.ink,
          ),
        ),
      ),
      Text(note, style: RecordStyle.caption),
    ],
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.activity, required this.onTap});

  final WorkPlanActivity activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(activity.name, style: RecordStyle.value),
                  Text(
                    [
                      if (isSocietyOfficerView(context))
                        ?l.activitySectors(activity),
                      l.lkr(activity.allocatedCost),
                    ].join(' · '),
                    style: RecordStyle.caption,
                  ),
                  // Higher roles: the methodology's icons for the activity.
                  if (!isSocietyOfficerView(context)) ...[
                    const SizedBox(height: 6),
                    ClassificationStrip(ShownClassification.of(activity)),
                  ],
                  const SizedBox(height: 4),
                  ActivityStatusChip(activity),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 18, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

/// M09c: twelve month tiles with the allocation and number of activities.
class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.plan,
    required this.selected,
    required this.onSelect,
    required this.onOpen,
  });

  final WorkPlan plan;
  final int? selected;
  final ValueChanged<int> onSelect;
  final ValueChanged<WorkPlanActivity> onOpen;

  @override
  Widget build(BuildContext context) {
    final chosen = selected;
    final l = context.l10n;
    final inMonth = chosen == null
        ? const <WorkPlanActivity>[]
        : plan.activities.where((a) => a.month == chosen).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${plan.year}',
          textAlign: TextAlign.center,
          style: RecordStyle.cardTitle,
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth < 300 ? 3 : 4;
            final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var month = 1; month <= 12; month++)
                  SizedBox(
                    width: width,
                    child: _MonthTile(
                      month: month,
                      activities: plan.activities
                          .where((a) => a.month == month)
                          .toList(),
                      selected: chosen == month,
                      onTap: () => onSelect(month),
                    ),
                  ),
              ],
            );
          },
        ),
        // Appears at full size at once; only the space opens smoothly.
        MotionSize(
          child: chosen != null
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: RecordCard(
                    title: l.monthName(chosen),
                    trailing: Text(
                      l.wpActivities(inMonth.length),
                      style: RecordStyle.caption,
                    ),
                    children: [
                      if (inMonth.isEmpty)
                        Text(l.wpNothingPlannedDot, style: RecordStyle.body),
                      for (final activity in inMonth)
                        InkWell(
                          onTap: () => onOpen(activity),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        activity.name,
                                        style: RecordStyle.value,
                                      ),
                                      Text(
                                        [
                                          ?activity.datesLabel,
                                          if (isSocietyOfficerView(context))
                                            ?l.activitySectors(activity),
                                        ].join(' · '),
                                        style: RecordStyle.caption,
                                      ),
                                      if (!isSocietyOfficerView(context)) ...[
                                        const SizedBox(height: 4),
                                        ClassificationStrip(
                                          ShownClassification.of(activity),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Text(
                                  l.lkr(activity.allocatedCost),
                                  style: RecordStyle.value,
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 10),
        Text(
          l.wpCalendarNote(
            l.lkr(plan.totalAllocated),
            l.countText(plan.activities.length),
          ),
          style: RecordStyle.caption,
        ),
      ],
    );
  }
}

class _MonthTile extends StatelessWidget {
  const _MonthTile({
    required this.month,
    required this.activities,
    required this.selected,
    required this.onTap,
  });

  final int month;
  final List<WorkPlanActivity> activities;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final total = activities.fold<double>(0, (sum, a) => sum + a.allocatedCost);
    final planned = activities.isNotEmpty;
    final l = context.l10n;
    final name = l.monthShort(month);
    return Semantics(
      button: true,
      selected: selected,
      label: planned
          ? l.wpMonthPlanned(
              name,
              l.wpActivities(activities.length),
              l.lkr(total),
            )
          : l.wpMonthNothing(name),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        // The selected border changes over the shared selection time.
        child: AnimatedContainer(
          duration: AppMotion.duration(context, AppMotion.state),
          curve: AppMotion.curve,
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: planned ? AppColors.mintSoft : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.pine : AppColors.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: RecordStyle.value),
              Text(
                planned ? l.lkr(total) : l.wpNothingPlanned,
                style: RecordStyle.caption,
              ),
              if (planned)
                Text(
                  l.wpActivities(activities.length),
                  style: RecordStyle.caption.copyWith(
                    color: AppColors.pine,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
