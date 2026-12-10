import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../l10n/l10n_format.dart';
import '../l10n/record_l10n.dart';
import '../motion/app_motion.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../widgets/count_field.dart' show parseCount;
import 'record_widgets.dart';
import 'society_record_api.dart';
import 'society_record_models.dart';

/// The family total's copy, in English for now. Sinhala and Tamil follow in
/// #108, which moves these strings into the catalogs; numbers already follow
/// the language.
final class FamilyText {
  const FamilyText(this._l);

  /// The text in the language the person chose (issue #108).
  factory FamilyText.of(BuildContext context) => FamilyText(context.l10n);

  final AppLocalizations _l;

  String get title => _l.famTitle;
  String get add => _l.famAdd;
  String get edit => _l.famEdit;
  String get editLabel => _l.famEditLabel;
  String get notEntered => _l.famNotEntered;
  String get note => _l.famNote;
  String get formTitle => _l.famFormTitle;
  String get fieldLabel => _l.famFieldLabel;
  String get fieldHelp => _l.famFieldHelp;
  String get required => _l.famRequired;
  String get format => _l.famFormat;
  String get saved => _l.famSaved;
  String get save => _l.famSave;
  String get cancel => _l.famCancel;
}

/// The largest family total the API accepts.
const maxFamilies = 1000000;

/// The society's family total on Members & Exco: one figure, no family
/// records, shown apart from the member counts. Not entered says so; it is
/// never shown as 0.
class FamilyCountCard extends StatelessWidget {
  const FamilyCountCard({super.key, required this.record, this.onEdit});

  final SocietyRecord record;

  /// Null for people who may only view the society.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final families = record.familyCount;
    final entered = families != null;
    return RecordCard(
      key: const ValueKey('families.card'),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: Color(0xFFFFF1DC),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.family_restroom,
                color: Color(0xFFB4610E),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      FamilyText.of(context).title,
                      style: RecordStyle.label,
                    ),
                  ),
                  Text(
                    families != null
                        ? l.number(families)
                        : FamilyText.of(context).notEntered,
                    key: const ValueKey('families.total'),
                    style: entered
                        ? const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          )
                        : RecordStyle.value.copyWith(
                            color: AppColors.muted,
                            fontWeight: FontWeight.w500,
                          ),
                  ),
                ],
              ),
            ),
            // Flexible: at larger text sizes the label wraps instead of
            // pushing the button off the card.
            if (onEdit != null)
              Flexible(
                child: entered
                    ? Semantics(
                        button: true,
                        label: FamilyText.of(context).editLabel,
                        // The button's own tap is excluded, so screen readers
                        // need it here to activate Edit.
                        onTap: onEdit,
                        // Its own node, not merged into the card's text.
                        container: true,
                        excludeSemantics: true,
                        child: TextButton.icon(
                          key: const ValueKey('families.edit'),
                          onPressed: onEdit,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 14),
                          label: Text(FamilyText.of(context).edit),
                        ),
                      )
                    : FilledButton.icon(
                        key: const ValueKey('families.add'),
                        onPressed: onEdit,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          tapTargetSize: MaterialTapTargetSize.padded,
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(FamilyText.of(context).add),
                      ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(FamilyText.of(context).note, style: RecordStyle.caption),
      ],
    );
  }
}

/// Enter or change the society's family total. Pops true once saved.
class EditFamiliesScreen extends StatefulWidget {
  const EditFamiliesScreen({super.key, required this.record});

  final SocietyRecord record;

  @override
  State<EditFamiliesScreen> createState() => _EditFamiliesScreenState();
}

class _EditFamiliesScreenState extends State<EditFamiliesScreen> {
  late final _families = TextEditingController(
    text: widget.record.familyCount?.toString() ?? '',
  );
  bool _submitted = false;
  bool _saving = false;
  String? _serverError;

  @override
  void initState() {
    super.initState();
    _families.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _families.dispose();
    super.dispose();
  }

  /// Empty is never saved: not entered stays distinct from 0, and a saved
  /// total can be changed but not blanked.
  String? get _error {
    final text = _families.text.trim();
    if (text.isEmpty) return FamilyText.of(context).required;
    if (parseCount(text, max: maxFamilies) == null) {
      return FamilyText.of(context).format;
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _submitted = true;
      _serverError = null;
    });
    if (_error != null) return;
    final families = parseCount(_families.text.trim(), max: maxFamilies)!;
    if (families == widget.record.familyCount) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _saving = true);
    final l = context.l10n;
    try {
      await DemoScope.read(context).societyRecords
          .updateRecord(widget.record.id, {'familyCount': families});
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(FamilyText.of(context).saved)));
      Navigator.of(context).pop(true);
    } on SocietyRecordException catch (error) {
      // Nothing was saved: the typed figure stays.
      if (mounted) {
        setState(() {
          _saving = false;
          _serverError = l.recStillHere(l.recordError(error));
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _submitted ? _error : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          FamilyText.of(context).formTitle,
          style: RecordStyle.screenTitle,
        ),
      ),
      body: MotionEntrance(
        id: 'families.${widget.record.id}',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            RecordNote(
              icon: Icons.family_restroom,
              message: FamilyText.of(context).note,
            ),
            const SizedBox(height: 14),
            FieldLabel(FamilyText.of(context).fieldLabel, required: true),
            TextField(
              key: const ValueKey('families.field'),
              controller: _families,
              enabled: !_saving,
              autofocus: true,
              keyboardType: TextInputType.number,
              style: recordInputStyle,
              decoration: changedDecoration(
                changed: false,
                helper: FamilyText.of(context).fieldHelp,
                error: error,
              ),
              onSubmitted: (_) => _save(),
            ),
            MotionSize(
              child: _serverError != null
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: RecordNote(
                        icon: Icons.error_outline,
                        tone: NoteTone.error,
                        message: _serverError!,
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: Text(FamilyText.of(context).cancel),
                ),
                MotionPress(
                  enabled: !_saving,
                  child: FilledButton(
                    key: const ValueKey('families.save'),
                    onPressed: _saving ? null : _save,
                    child: Text(FamilyText.of(context).save),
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
