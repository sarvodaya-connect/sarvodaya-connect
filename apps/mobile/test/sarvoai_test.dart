import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarvodaya_connect_mobile/src/auth/api_auth_service.dart';
import 'package:sarvodaya_connect_mobile/src/models/app_language.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/sarvoai/sarvoai_api.dart';
import 'package:sarvodaya_connect_mobile/src/sarvoai/sarvoai_screen.dart';
import 'package:sarvodaya_connect_mobile/src/screens/more_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Records what was asked and answers with [reply].
class _FakeApi implements SarvoAiApi {
  _FakeApi(this.reply);

  Future<SarvoAiAnswer> Function(String question, {String? language}) reply;
  final asked = <(String, List<({String role, String text})>, String?)>[];

  @override
  Future<SarvoAiAnswer> ask(
    String question, {
    List<({String role, String text})> history = const [],
    String? language,
  }) {
    asked.add((question, history, language));
    return reply(question, language: language);
  }
}

Future<DemoStore> _pump(
  WidgetTester tester,
  Widget home, {
  UserRole role = UserRole.hqAdmin,
  AppLanguage appLanguage = AppLanguage.english,
  SarvoAiApi? api,
  Size size = const Size(390, 1600),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = DemoStore(
    loadDelay: Duration.zero,
    clock: () => demoNow,
    sarvoAiApi: api,
    languages: AppLanguage.values,
  )
    ..chooseLanguage(appLanguage)
    ..switchDemoRole(role);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> _ask(WidgetTester tester, String question) async {
  await tester.enterText(find.byType(TextField), question);
  await tester.tap(find.byTooltip('Ask'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('M80 shows what SarvoAI uses and the example questions', (
    tester,
  ) async {
    await _pump(tester, const SarvoAiScreen());
    expect(find.text('Collective Wisdom. Intelligent Impact.'), findsOneWidget);
    expect(find.text('Try Asking'), findsOneWidget);
    expect(
      find.textContaining('never share capital, savings, loans'),
      findsOneWidget,
    );
  });

  testWidgets(
    'M81–M84 shows a small spinner, then the answer with its sources',
    (tester) async {
      final pending = Completer<SarvoAiAnswer>();
      final api = _FakeApi((_, {language}) => pending.future);
      await _pump(tester, const SarvoAiScreen(), api: api);
      await tester.enterText(
        find.byType(TextField),
        'Average profit in Kurunegala?',
      );
      await tester.tap(find.byTooltip('Ask'));
      await tester.pump();

      expect(find.text('Working on it…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.text('Stop'), findsOneWidget);

      pending.complete(demoSarvoAiAnswer('average profit in Kurunegala'));
      await tester.pumpAndSettle();
      expect(find.textContaining('LKR 298,400 per society'), findsOneWidget);
      expect(find.text('88 societies included'), findsOneWidget);
      expect(find.text('10 excluded · figures not added'), findsOneWidget);
      expect(find.text('612,400'), findsOneWidget);
      expect(find.text('Sample data'), findsOneWidget);

      await tester.tap(find.text('View details'));
      await tester.pumpAndSettle();
      expect(find.text('How Was This Answered?'), findsOneWidget);
      expect(
        find.textContaining('Annual summary · total profit'),
        findsOneWidget,
      );
      expect(find.textContaining('not counted as zero'), findsOneWidget);
      expect(find.textContaining('LKR 26,259,200 ÷ 88'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('M85 sends the earlier answer with a follow-up', (tester) async {
    final api = _FakeApi(
      (question, {language}) async => demoSarvoAiAnswer(
        question,
        earlier: 'average profit',
        language: language ?? 'en',
      ),
    );
    await _pump(tester, const SarvoAiScreen(), api: api);
    await _ask(tester, 'What was the average profit in Kurunegala?');
    await _ask(tester, 'Which of these had the highest profit?');
    expect(find.textContaining('had the highest total profit'), findsOneWidget);
    expect(api.asked.last.$2.map((turn) => turn.role), ['user', 'assistant']);
    expect(
      api.asked.last.$2.first.text,
      'What was the average profit in Kurunegala?',
    );
    expect(api.asked.last.$3, 'en');
  });

  testWidgets('M86 asks which meaning, and a choice asks again', (
    tester,
  ) async {
    final api = _FakeApi(
      (question, {language}) async =>
          demoSarvoAiAnswer(question, language: language ?? 'en'),
    );
    await _pump(tester, const SarvoAiScreen(), api: api);
    await _ask(
      tester,
      'Which societies had more than LKR 100,000 profit in the last five years?',
    );
    expect(find.textContaining('Which do you mean?'), findsOneWidget);
    await tester.tap(
      find.text('More than LKR 100,000 combined over the five years'),
    );
    await tester.pumpAndSettle();
    expect(
      api.asked.last.$1,
      'More than LKR 100,000 combined over the five years',
    );
  });

  for (final (question, title) in [
    ('Mannar above LKR 1,000,000?', 'No Societies Match'),
    ('Average in Mullaitivu?', 'Only 6 of 17 societies have added figures'),
    ('Which are the best societies?', 'What do you mean by “best”?'),
    ('Total share capital in Kurunegala?', 'SarvoAI Can’t Answer This'),
  ]) {
    testWidgets('M87–M89 shows “$title”', (tester) async {
      await _pump(
        tester,
        const SarvoAiScreen(),
        api: _FakeApi(
          (q, {language}) async =>
              demoSarvoAiAnswer(q, language: language ?? 'en'),
        ),
      );
      await _ask(tester, question);
      expect(find.textContaining(title.split('.').first), findsOneWidget);
    });
  }

  testWidgets('M89 keeps the question and tries again after an error', (
    tester,
  ) async {
    var calls = 0;
    final api = _FakeApi((question, {language}) async {
      calls++;
      if (calls == 1) {
        throw const SarvoAiException(
          'SarvoAI isn’t available right now.',
          status: 503,
        );
      }
      return demoSarvoAiAnswer('Who is the president of Pahala Kosgama SSS?');
    });
    await _pump(tester, const SarvoAiScreen(), api: api);
    await _ask(tester, 'Who is the president of Pahala Kosgama SSS?');
    expect(find.text('SarvoAI Isn’t Available Right Now'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('is A. Jayasekara'), findsOneWidget);
    expect(calls, 2);
  });

  testWidgets('explains the monthly spending limit and offers no retry', (
    tester,
  ) async {
    const message =
        'SarvoAI has reached its spending limit for this month. It will be available again on 1 December 2026 (5:30 a.m. Sri Lanka time).';
    await _pump(
      tester,
      const SarvoAiScreen(),
      api: _FakeApi(
        (_, {language}) async => throw const SarvoAiException(message, status: 429),
      ),
    );
    await _ask(tester, 'Average profit in Kurunegala?');
    expect(find.text('SarvoAI Has Reached This Month’s Limit'), findsOneWidget);
    expect(find.text(message), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('explains a spending review pause and offers no retry', (
    tester,
  ) async {
    const message =
        'SarvoAI is paused until its spending settings have been reviewed. Society records are not affected, and you can still find the figures in Reports.';
    await _pump(
      tester,
      const SarvoAiScreen(),
      api: _FakeApi(
        (_, {language}) async => throw const SarvoAiException(message, status: 503),
      ),
    );
    await _ask(tester, 'Average profit in Kurunegala?');
    expect(find.text('SarvoAI is paused'), findsOneWidget);
    expect(find.text(message), findsOneWidget);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('stops waiting and lets HQ ask again', (tester) async {
    await _pump(
      tester,
      const SarvoAiScreen(),
      api: _FakeApi((_, {language}) => Completer<SarvoAiAnswer>().future),
    );
    await tester.enterText(find.byType(TextField), 'Average profit?');
    await tester.tap(find.byTooltip('Ask'));
    await tester.pump();
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(
      find.text('Stopped. Nothing from this question is shown.'),
      findsOneWidget,
    );
    expect(find.byType(TextField), findsOneWidget);
  });

  for (final role in [
    UserRole.societyOfficer,
    UserRole.programmeCoordinator,
    UserRole.deputyDistrictManager,
    UserRole.districtManager,
  ]) {
    testWidgets('M89f tells ${role.name} that SarvoAI is for HQ only', (
      tester,
    ) async {
      await _pump(tester, const SarvoAiScreen(), role: role);
      expect(find.text('SarvoAI Is for HQ Only'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    test(
      'the demonstration API refuses ${role.name} like the server',
      () async {
        final store = DemoStore(loadDelay: Duration.zero)..switchDemoRole(role);
        await expectLater(
          store.sarvoAi.ask('Average profit?'),
          throwsA(
            isA<SarvoAiException>().having((e) => e.status, 'status', 403),
          ),
        );
      },
    );
  }

  testWidgets('a refusal from the API also shows the no-access screen', (
    tester,
  ) async {
    await _pump(
      tester,
      const SarvoAiScreen(),
      api: _FakeApi(
        (_, {language}) async =>
            throw const SarvoAiException('SarvoAI Is for HQ Only', status: 403),
      ),
    );
    await _ask(tester, 'Average profit?');
    expect(find.text('SarvoAI Is for HQ Only'), findsOneWidget);
  });

  testWidgets('M17 offers Ask SarvoAI to HQ only', (tester) async {
    await _pump(tester, const MoreScreen());
    expect(find.text('Ask SarvoAI'), findsOneWidget);
    await tester.tap(find.text('Ask SarvoAI'));
    await tester.pumpAndSettle();
    expect(find.text('Try Asking'), findsOneWidget);
  });

  testWidgets('M17 has no SarvoAI for a DM', (tester) async {
    await _pump(tester, const MoreScreen(), role: UserRole.districtManager);
    expect(find.text('Ask SarvoAI'), findsNothing);
    expect(find.text('Help and HQ Contact'), findsOneWidget);
    expect(find.text('Back to the sign-in screen'), findsOneWidget);
  });

  testWidgets('the answer lays out without overflow on a small phone', (
    tester,
  ) async {
    await _pump(
      tester,
      const SarvoAiScreen(),
      api: _FakeApi(
        (q, {language}) async =>
            demoSarvoAiAnswer(q, language: language ?? 'en'),
      ),
      size: const Size(320, 568),
    );
    await _ask(tester, 'Average profit in Kurunegala?');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'defaults reply language to app language when supported (si, en) and falls back to en for ta',
    (tester) async {
      expect(defaultSarvoAiLanguage(AppLanguage.english), SarvoAiLanguage.english);
      expect(defaultSarvoAiLanguage(AppLanguage.sinhala), SarvoAiLanguage.sinhala);
      expect(defaultSarvoAiLanguage(AppLanguage.tamil), SarvoAiLanguage.english);

      final sinhalaApi = _FakeApi(
        (q, {language}) async =>
            demoSarvoAiAnswer(q, language: language ?? 'en'),
      );
      await _pump(
        tester,
        const SarvoAiScreen(),
        appLanguage: AppLanguage.sinhala,
        api: sinhalaApi,
      );
      await _ask(tester, 'Kurunegala average profit කීයද?');
      expect(sinhalaApi.asked.single.$3, 'si');
      expect(find.textContaining('සාමාන්‍ය වාර්ෂික මුළු ලාභය'), findsOneWidget);

      final tamilApi = _FakeApi(
        (q, {language}) async =>
            demoSarvoAiAnswer(q, language: language ?? 'en'),
      );
      await _pump(
        tester,
        const SarvoAiScreen(),
        appLanguage: AppLanguage.tamil,
        api: tamilApi,
      );
      await _ask(tester, 'Average profit in Kurunegala?');
      expect(tamilApi.asked.single.$3, 'en');
    },
  );

  testWidgets(
    'chat language override leaves app language unchanged and applies to follow-up replies',
    (tester) async {
      final api = _FakeApi(
        (q, {language}) async => demoSarvoAiAnswer(
          q,
          earlier: 'average profit',
          language: language ?? 'en',
        ),
      );
      final store = await _pump(
        tester,
        const SarvoAiScreen(),
        appLanguage: AppLanguage.english,
        api: api,
      );

      expect(store.selectedLanguage, AppLanguage.english);
      await tester.tap(find.text('සිංහල'));
      await tester.pumpAndSettle();
      expect(store.selectedLanguage, AppLanguage.english);

      await _ask(tester, 'What was the average profit in Kurunegala?');
      expect(api.asked[0].$3, 'si');
      expect(find.textContaining('LKR 298,400'), findsOneWidget);

      // Follow-up in the same conversation keeps Sinhala selected.
      await _ask(tester, 'Which society had the highest profit?');
      expect(api.asked[1].$3, 'si');
      expect(api.asked[1].$2.map((turn) => turn.role), ['user', 'assistant']);
      expect(find.textContaining('Pahala Kosgama SSS'), findsWidgets);

      // Switching back to English inside the conversation applies to the next follow-up.
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      await _ask(tester, 'Who is the president of Pahala Kosgama SSS?');
      expect(api.asked[2].$3, 'en');
      expect(find.textContaining('is A. Jayasekara'), findsOneWidget);
      expect(store.selectedLanguage, AppLanguage.english);
    },
  );

  testWidgets(
    'Sinhala replies including societies, activities, incidents and clarifications render without overflow on a small phone',
    (tester) async {
      await _pump(
        tester,
        const SarvoAiScreen(),
        appLanguage: AppLanguage.sinhala,
        api: _FakeApi(
          (q, {language}) async =>
              demoSarvoAiAnswer(q, language: language ?? 'en'),
        ),
        size: const Size(320, 568),
      );
      await _ask(tester, 'Pahala Kosgama SSS හි recent activities මොනවාද?');
      expect(find.textContaining('S-104233'), findsWidgets);
      expect(tester.takeException(), isNull);

      await _ask(tester, 'Kurunegala flood incident වාර්තා පෙන්වන්න');
      expect(find.textContaining('හදිසි ආපදා'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _ask(tester, 'LKR 100,000 profit පසුගිය වසර පහ');
      expect(find.textContaining('ඔබ අදහස් කරන්නේ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'HttpSarvoAiApi sends language when specified and omits it for older callers',
    () async {
      final bodies = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
        return http.Response(
          jsonEncode({
            'kind': 'ANSWER',
            'summary': 'පිළිතුර සූදානම්.',
            'options': <String>[],
            'details': {'recordsUsed': <String>[]},
            'dataAsOf': '2026-11-03T04:35:00.000Z',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final api = HttpSarvoAiApi(
        IdentityApi(baseUrl: 'https://api.example.invalid/api/v1', client: client)
          ..token = 'session',
      );

      final sinhala = await api.ask(
        'Kurunegala profit?',
        history: const [(role: 'user', text: 'Earlier')],
        language: 'si',
      );
      expect(sinhala.summary, 'පිළිතුර සූදානම්.');
      expect(bodies[0]['language'], 'si');

      await api.ask('Average profit?');
      expect(bodies[1].containsKey('language'), isFalse);
    },
  );
}
