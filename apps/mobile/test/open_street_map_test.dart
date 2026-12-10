import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/models/society.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/map_preview.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/open_street_map.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/street_map.dart';

/// App Review 2.1.0: a store build never shows the drawn demonstration map.
/// Without a Mapbox token it uses OpenFreeMap's street map, the source the
/// HQ map already uses. Coordinates here are fictional.

const _kandy = GeoLocation(latitude: 7.2906, longitude: 80.6337);

Future<void> _pump(WidgetTester tester, Widget map, {String code = 'en'}) =>
    tester.pumpWidget(
      MaterialApp(
        locale: Locale(code),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(body: SizedBox(width: 360, child: map)),
      ),
    );

void main() {
  testWidgets(
    'a store build without a token uses OpenFreeMap, not the drawn map',
    (tester) async {
      await _pump(
        tester,
        const SocietyStreetMap(location: _kandy, token: '', drawnMap: false),
      );
      expect(find.byType(OpenFreeMapSocietyMap), findsOneWidget);
      expect(find.byType(MapPreview), findsNothing);
    },
  );

  testWidgets('the demonstration keeps its drawn map', (tester) async {
    await _pump(tester, const SocietyStreetMap(location: _kandy, token: ''));
    expect(find.byType(MapPreview), findsOneWidget);
    expect(find.byType(OpenFreeMapSocietyMap), findsNothing);
  });

  for (final code in ['en', 'si', 'ta']) {
    testWidgets('says when the map cannot load, and retries ($code)', (
      tester,
    ) async {
      final l = lookupAppLocalizations(Locale(code));
      var answers = 0;
      await _pump(
        tester,
        OpenFreeMapSocietyMap(
          location: _kandy,
          checkBasemap: () async {
            answers++;
            return false;
          },
        ),
        code: code,
      );
      expect(find.text(l.nationalMapLoading), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text(l.nationalMapErrorTitle), findsOneWidget);
      expect(find.text(l.errorOffline), findsOneWidget);
      expect(find.byType(MapPreview), findsNothing);
      await tester.tap(find.text(l.nationalMapRetry));
      await tester.pumpAndSettle();
      expect(answers, 2);
    });
  }
}
