import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import '../models/society.dart';
import '../state/demo_store.dart';
import '../theme/app_theme.dart';
import '../validation/validators.dart';
import '../widgets/section_card.dart';
import '../widgets/street_map.dart';
import '../widgets/state_views.dart';

/// "Place Pin Manually": tap the street map (the drawn demonstration map when
/// Mapbox is not set up) or type coordinates.
/// Returns the chosen [GeoLocation], or null if the officer cancels.
class ManualPinScreen extends StatefulWidget {
  const ManualPinScreen({super.key, this.initial});

  final GeoLocation? initial;

  @override
  State<ManualPinScreen> createState() => _ManualPinScreenState();
}

class _ManualPinScreenState extends State<ManualPinScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _latitude = TextEditingController(
    text: widget.initial?.latitude.toStringAsFixed(4) ?? '',
  );
  late final _longitude = TextEditingController(
    text: widget.initial?.longitude.toStringAsFixed(4) ?? '',
  );
  late GeoLocation? _pin = widget.initial;

  @override
  void dispose() {
    _latitude.dispose();
    _longitude.dispose();
    super.dispose();
  }

  void _placeAt(GeoLocation location) {
    setState(() {
      _pin = location;
      _latitude.text = location.latitude.toStringAsFixed(4);
      _longitude.text = location.longitude.toStringAsFixed(4);
    });
  }

  void _onCoordinatesChanged(String _) {
    final latitude = double.tryParse(_latitude.text.trim());
    final longitude = double.tryParse(_longitude.text.trim());
    setState(() {
      _pin = latitude == null || longitude == null
          ? null
          : GeoLocation(latitude: latitude, longitude: longitude);
    });
  }

  void _confirm() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      GeoLocation(
        latitude: double.parse(_latitude.text.trim()),
        longitude: double.parse(_longitude.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.pinTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            NoticeBanner(
              icon: Icons.touch_app_outlined,
              title: context.l10n.pinTapMap,
              // Only the demonstration's drawn map is "around the fictional
              // society"; a store build shows a real street map.
              message:
                  MapboxConfig.usable(MapboxConfig.token) || !DemoStore.demoMode
                  ? context.l10n.pinOrType
                  : context.l10n.pinOrTypeDemo,
            ),
            const SizedBox(height: 12),
            SocietyStreetMap(
              location: _pin,
              height: 240,
              onPick: _placeAt,
              pickOnDrawnMap: true,
              semanticLabel: context.l10n.pinMapLabel,
            ),
            const SizedBox(height: 12),
            SectionCard(
              title: context.l10n.pinCoordinates,
              children: [
                TextFormField(
                  controller: _latitude,
                  decoration: InputDecoration(
                    labelText: context.l10n.pinLatitude,
                    hintText: '7.4672',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: _onCoordinatesChanged,
                  validator: (v) => Validators.latitude(v, context.l10n),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _longitude,
                  decoration: InputDecoration(
                    labelText: context.l10n.pinLongitude,
                    hintText: '80.0412',
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: _onCoordinatesChanged,
                  validator: (v) => Validators.longitude(v, context.l10n),
                ),
                const SizedBox(height: 8),
                Text(
                  _pin == null
                      ? context.l10n.pinNone
                      : context.l10n.pinAt(_pin!.label),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        secondary: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonCancel),
        ),
        primary: FilledButton(
          onPressed: _confirm,
          child: Text(context.l10n.pinUse),
        ),
      ),
    );
  }
}
