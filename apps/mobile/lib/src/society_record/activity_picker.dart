import 'package:flutter/material.dart';

import '../l10n/activity_l10n.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'record_widgets.dart';
import 'society_record_models.dart';

/// Issue #275: what the Society Officer picked: a catalogue entry or Other.
sealed class PickedActivity {
  const PickedActivity();
}

class PickedCatalogue extends PickedActivity {
  const PickedCatalogue(this.entry);
  final CatalogueActivity entry;
}

class PickedOther extends PickedActivity {
  const PickedOther();
}

/// Issue #275: the searchable Activity name list. Typing filters the 51
/// catalogue activities by name, reference or programme area; Other is
/// always last. Pops with the choice.
class ActivityPickerScreen extends StatefulWidget {
  const ActivityPickerScreen({super.key});

  @override
  State<ActivityPickerScreen> createState() => _ActivityPickerScreenState();
}

class _ActivityPickerScreenState extends State<ActivityPickerScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final query = _search.text.trim();
    final matches = matchCatalogue(query);
    return Scaffold(
      appBar: AppBar(title: Text(l.actPickTitle)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            child: TextField(
              controller: _search,
              autofocus: true,
              textInputAction: TextInputAction.search,
              style: recordInputStyle,
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search),
                labelText: l.actPickSearch,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (matches.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      l.actPickNoMatch(query),
                      style: RecordStyle.body,
                    ),
                  ),
                for (final entry in matches)
                  ListTile(
                    leading: SizedBox(
                      width: 40,
                      child: Text(
                        entry.ref,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.forest,
                        ),
                      ),
                    ),
                    title: Text(entry.name),
                    subtitle: Text(programmeArea(entry.area)?.name ?? ''),
                    onTap: () =>
                        Navigator.of(context).pop(PickedCatalogue(entry)),
                  ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.edit_note),
                  title: Text(
                    l.actPickOther,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(l.actPickOtherNote),
                  onTap: () => Navigator.of(context).pop(const PickedOther()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What a catalogue entry applies, read-only for the Society Officer.
class AppliedSummary extends StatelessWidget {
  const AppliedSummary({super.key, required this.entry});
  final CatalogueActivity entry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final area = programmeArea(entry.area);
    final sdgs = [...entry.sdgs]..sort();
    return RecordCard(
      color: AppColors.mintSoft,
      padding: const EdgeInsets.all(12),
      children: [
        Text(l.actAppliedTitle, style: RecordStyle.value),
        if (area != null)
          Text(
            l.actProgrammeArea('${area.number}', area.name),
            style: RecordStyle.caption,
          ),
        const SizedBox(height: 4),
        Text(
          [
            l.dimension(ActivityDimension.fromApi(entry.dimension)!),
            entry.sectors.map(l.sectorCode).join(', '),
            sdgs.map((n) => 'SDG $n').join(', '),
          ].join(' · '),
          style: RecordStyle.body,
        ),
        const SizedBox(height: 4),
        Text(l.actAppliedNote, style: RecordStyle.caption),
      ],
    );
  }
}
