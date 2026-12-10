import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/demo_incident_api.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/incident_format.dart'
    as english;
import 'package:sarvodaya_connect_mobile/src/incidents/incident_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/incident_l10n.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n_format.dart';
import 'package:sarvodaya_connect_mobile/src/models/app_language.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/sarvoai/sarvoai_api.dart';
import 'package:sarvodaya_connect_mobile/src/sarvoai/sarvoai_screen.dart';
import 'package:sarvodaya_connect_mobile/src/screens/manual_pin_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';
import 'package:sarvodaya_connect_mobile/src/validation/validators.dart';

import 'test_helpers.dart';

/// Issue #108 PR 3: disaster response, SarvoAI, the manual pin and API
/// errors in Sinhala and Tamil. Every society, person and incident here is
/// fictional. The Sinhala and Tamil are unreviewed drafts.

Map<String, String> _arb(String code) {
  final json = jsonDecode(
    File('lib/l10n/app_$code.arb').readAsStringSync(),
  ) as Map<String, dynamic>;
  return {
    for (final entry in json.entries)
      if (!entry.key.startsWith('@')) entry.key: entry.value as String,
  };
}

/// Every English catalog string that Sinhala and Tamil translate. None may
/// be on screen in those languages: one would mean a missed conversion.
final Set<String> _english = () {
  final en = _arb('en');
  final si = _arb('si');
  final ta = _arb('ta');
  return {
    for (final MapEntry(:key, :value) in en.entries)
      if (si[key] != value && ta[key] != value && !value.contains('{')) value,
  };
}();

void _expectNoEnglish(WidgetTester tester, String where) {
  final shown = <String>{
    for (final text in tester.widgetList<Text>(find.byType(Text)))
      text.data ?? text.textSpan?.toPlainText() ?? '',
  };
  final leaks = shown.intersection(_english);
  expect(leaks, isEmpty, reason: 'English left on $where');
}

Future<DemoStore> _pump(
  WidgetTester tester,
  Widget home, {
  required String code,
  UserRole role = UserRole.societyOfficer,
}) async {
  tester.view.physicalSize = const Size(412 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = DemoStore(
    loadDelay: Duration.zero,
    clock: () => demoNow,
    incidentApi: DemoIncidentApi(clock: () => demoNow),
    languages: AppLanguage.values,
  )..switchDemoRole(role);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(code),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

void main() {
  for (final code in ['si', 'ta']) {
    final l = lookupAppLocalizations(Locale(code));

    testWidgets('rapid assessment, check and sent screens ($code)', (
      tester,
    ) async {
      final api = DemoIncidentApi(clock: () => demoNow);
      final detail = await api.detail('incident-demo');
      await _pump(
        tester,
        RapidAssessmentScreen(
          incident: detail.incident,
          societies: detail.assessableSocieties,
        ),
        code: code,
      );
      expect(find.text(l.incQImpact), findsOneWidget);
      _expectNoEnglish(tester, 'question 1');
      await _tap(tester, find.text(l.impactLabel('CRITICAL')));
      for (var step = 2; step <= 10; step++) {
        await _tap(tester, find.text(l.incNext));
        _expectNoEnglish(tester, 'question $step');
      }
      await _tap(tester, find.text(l.incCheckAnswers));
      expect(find.text(l.incCheckBeforeSending), findsWidgets);
      _expectNoEnglish(tester, 'the check screen');
      await _tap(tester, find.text(l.incSendAssessment));
      expect(find.text(l.incAssessmentSent), findsOneWidget);
      _expectNoEnglish(tester, 'the sent screen');
    });

    testWidgets('incident list and live incident ($code)', (tester) async {
      await _pump(tester, const IncidentsScreen(), code: code);
      _expectNoEnglish(tester, 'the incident list');
      await _pump(
        tester,
        const IncidentScreen(incidentId: 'incident-demo'),
        code: code,
      );
      _expectNoEnglish(tester, 'the incident');
    });

    testWidgets('nearby incidents for another society ($code)', (tester) async {
      await _pump(tester, const NearbyIncidentsScreen(), code: code);
      expect(find.text(l.nbTitle), findsWidgets);
      _expectNoEnglish(tester, 'nearby incidents');
    });

    testWidgets('SarvoAI welcome for HQ ($code)', (tester) async {
      await _pump(
        tester,
        const SarvoAiScreen(),
        code: code,
        role: UserRole.hqAdmin,
      );
      expect(find.text(l.sarvoTryAsking), findsOneWidget);
      expect(find.text(l.sarvoExampleAverage), findsOneWidget);
      _expectNoEnglish(tester, 'SarvoAI');
    });

    testWidgets('manual pin and its coordinate checks ($code)', (tester) async {
      await _pump(tester, const ManualPinScreen(), code: code);
      expect(find.text(l.pinTitle), findsOneWidget);
      _expectNoEnglish(tester, 'the manual pin');
      await _tap(tester, find.text(l.pinUse));
      expect(find.text(l.valLatitudeRequired), findsOneWidget);
      expect(find.text(l.valLongitudeRequired), findsOneWidget);
    });

    test('API errors follow the structured code ($code)', () {
      const said = 'Incident not found';
      expect(l.apiError(said, status: 404), l.apiErrNotFound);
      expect(l.apiError(said, status: 403), l.apiErrForbidden);
      expect(l.apiError(said, status: 409), l.apiErrConflict);
      expect(l.apiError(said, status: 500), l.errorServer);
      expect(l.apiError(said, offline: true), l.errorOffline);
      expect(
        l.apiError(said, status: 404, client: ClientFailure.unreachable),
        l.errorUnreachable,
      );
      expect(
        Validators.latitude('12.5', l),
        l.valLatitudeOutside('5.8', '10.0'),
      );
    });
  }

  for (final code in ['en', 'si', 'ta']) {
    final l = lookupAppLocalizations(Locale(code));

    test('every example question has a demonstration answer ($code)', () {
      for (final question in [
        l.sarvoExamplePresident,
        l.sarvoExampleAverage,
        l.sarvoExampleFiveYears,
        l.sarvoExampleNotSubmitted,
      ]) {
        final answer = demoSarvoAiAnswer(question);
        expect(answer.kind, isNot(AnswerKind.unsupported), reason: question);
      }
    });

    test('the assessment deadline is in the chosen language ($code)', () async {
      final incident = (await DemoIncidentApi(
        clock: () => demoNow,
      ).detail('incident-demo')).incident;
      final line = l.dueLine(incident, demoNow);
      if (code == 'en') {
        expect(line, english.dueLine(incident, demoNow));
      } else if (line != null) {
        expect(line, isNot(contains('left')));
        expect(line, isNot(contains('deadline passed')));
        expect(
          l.dueLine(
            incident,
            incident.assessmentsDueAt!.add(const Duration(days: 1)),
          ),
          endsWith(l.incDeadlinePassed),
        );
      }
    });
  }

  test('the English check knows the strings it looks for', () {
    expect(_english, containsAll(['Send Assessment', 'Incidents Near You']));
    expect(_english, isNot(contains('SarvoAI')));
  });

  test('English keeps the server and validator wording exactly', () {
    final en = lookupAppLocalizations(const Locale('en'));
    expect(
      en.apiError('Incident not found', status: 404),
      'Incident not found',
    );
    expect(Validators.latitude('12.5', en), Validators.latitude('12.5'));
    expect(Validators.longitude('', en), Validators.longitude(''));
  });
}
