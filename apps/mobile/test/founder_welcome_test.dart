import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/app.dart';
import 'package:sarvodaya_connect_mobile/src/data/demo_data.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/screens/founder_welcome_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Issue #270: the founder welcome after each interactive sign-in. The
/// accounts here are the fictional demonstration ones.

DemoStore _store() => DemoStore(
  loadDelay: Duration.zero,
  clock: () => demoNow,
  showSplash: false,
  languageChosen: true,
);

Future<void> _app(WidgetTester tester, DemoStore store) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SarvodayaConnectApp(store: store));
  await tester.pumpAndSettle();
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.tap(find.text('Use Demo Account'));
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
  // Long enough for sign-in, short of the welcome's hold.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Widget _alone(
  Widget screen, {
  String code = 'en',
  double textScale = 1,
  bool reduced = false,
}) => MaterialApp(
  theme: AppTheme.light(),
  locale: Locale(code),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: reduced,
    ),
    child: child!,
  ),
  home: screen,
);

void main() {
  group('when it appears', () {
    testWidgets('after an interactive sign-in, then the role home by itself', (
      tester,
    ) async {
      final store = _store();
      await _app(tester, store);
      await _signIn(tester);

      expect(find.byType(FounderWelcomeScreen), findsOneWidget);
      expect(find.byType(HomeShell), findsNothing);
      expect(
        find.bySemanticsLabel(
          'Watercolour portrait of Dr. A. T. Ariyaratne, founder of the '
          'Sarvodaya Shramadana Movement.',
        ),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(FounderWelcomeScreen.quotation.join('\n')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(FounderWelcomeScreen.signedName),
        findsOneWidget,
      );
      expect(find.text('Opening Sarvodaya Connect'), findsOneWidget);

      // Still there just before the hold ends, gone after it.
      await tester.pump(
        FounderWelcomeScreen.defaultHold - const Duration(milliseconds: 300),
      );
      expect(find.byType(FounderWelcomeScreen), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(FounderWelcomeScreen), findsNothing);
      expect(find.byType(HomeShell), findsOneWidget);
      expect(store.founderWelcomePending, isFalse);
    });

    testWidgets('a screen reader can use Skip', (tester) async {
      final handle = tester.ensureSemantics();
      var done = 0;
      await tester.pumpWidget(
        _alone(FounderWelcomeScreen(onDone: () => done++)),
      );
      await tester.pump();
      final skip = find.bySemanticsLabel(
        'Skip the welcome and open Sarvodaya Connect',
      );
      expect(
        tester.getSemantics(skip),
        matchesSemantics(
          label: 'Skip the welcome and open Sarvodaya Connect',
          isButton: true,
          hasTapAction: true,
        ),
      );
      // A screen reader's double-tap, not a finger on the button.
      tester.semantics.tap(
        find.semantics.byLabel('Skip the welcome and open Sarvodaya Connect'),
      );
      await tester.pump();
      expect(done, 1);
      handle.dispose();
    });

    testWidgets('Skip continues at once', (tester) async {
      final store = _store();
      await _app(tester, store);
      await _signIn(tester);
      await tester.tap(
        find.bySemanticsLabel('Skip the welcome and open Sarvodaya Connect'),
      );
      await tester.pump();
      expect(find.byType(FounderWelcomeScreen), findsNothing);
      expect(find.byType(HomeShell), findsOneWidget);
    });

    testWidgets('a failed sign-in does not show it', (tester) async {
      final store = _store();
      await _app(tester, store);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), DemoAccount.username);
      await tester.enterText(fields.at(1), 'not-the-password');
      await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
      await tester.pumpAndSettle();
      expect(find.byType(FounderWelcomeScreen), findsNothing);
      expect(store.founderWelcomePending, isFalse);
    });

    test('an existing session or a role change does not ask for it', () {
      final store = _store()..switchDemoRole(UserRole.programmeCoordinator);
      expect(store.user, isNotNull);
      expect(store.founderWelcomePending, isFalse);
    });

    test('signing in asks once; signing out forgets it', () async {
      final store = _store();
      expect(
        await store.signIn(DemoAccount.username, DemoAccount.password),
        isTrue,
      );
      expect(store.founderWelcomePending, isTrue);
      store.finishFounderWelcome();
      expect(store.founderWelcomePending, isFalse);

      await store.signIn(DemoAccount.username, DemoAccount.password);
      store.signOut();
      expect(store.founderWelcomePending, isFalse);
    });
  });

  group('the screen', () {
    testWidgets('continues once, whether by Skip or the hold', (tester) async {
      var done = 0;
      await tester.pumpWidget(
        _alone(FounderWelcomeScreen(onDone: () => done++)),
      );
      await tester.pump();
      await tester.tap(find.text('Skip'));
      await tester.pump(FounderWelcomeScreen.defaultHold * 2);
      expect(done, 1);
    });

    testWidgets('with reduced motion it still shows, then continues', (
      tester,
    ) async {
      var done = 0;
      await tester.pumpWidget(
        _alone(FounderWelcomeScreen(onDone: () => done++), reduced: true),
      );
      await tester.pump();
      expect(find.text('Opening Sarvodaya Connect'), findsOneWidget);
      // Nothing fades in: the portrait is fully drawn on the first frame.
      expect(find.byType(Opacity), findsNothing);
      expect(done, 0);
      await tester.pump(FounderWelcomeScreen.defaultHold);
      await tester.pump(const Duration(milliseconds: 50));
      expect(done, 1);
    });

    for (final code in ['si', 'ta']) {
      testWidgets('the status and Skip are in $code', (tester) async {
        await tester.pumpWidget(
          _alone(FounderWelcomeScreen(onDone: () {}), code: code),
        );
        await tester.pump();
        final l = lookupAppLocalizations(Locale(code));
        expect(find.text(l.founderOpening), findsOneWidget);
        expect(find.text(l.founderSkip), findsOneWidget);
        expect(find.text('Opening Sarvodaya Connect'), findsNothing);
        await tester.pump(FounderWelcomeScreen.defaultHold);
      });
    }

    for (final (label, size, scale) in [
      ('a small phone', const Size(320, 568), 1.0),
      ('a small phone with large text', const Size(320, 568), 2.0),
      ('a large phone with large text', const Size(430, 932), 2.0),
    ]) {
      for (final code in ['en', 'si', 'ta']) {
        testWidgets('fits $label in $code, with nothing cut off', (
          tester,
        ) async {
          tester.view.physicalSize = size * 3;
          tester.view.devicePixelRatio = 3;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            _alone(
              FounderWelcomeScreen(onDone: () {}),
              code: code,
              textScale: scale,
            ),
          );
          await tester.pump(const Duration(seconds: 3));
          expect(tester.takeException(), isNull);

          // The portrait and the quotation are drawn whole on the screen. At
          // normal text size everything fits without scrolling; with large
          // text the page may scroll, so each is scrolled into view first.
          final screen = Offset.zero & size;
          for (final asset in [
            'assets/founder/portrait-watercolour.webp',
            'assets/founder/quotation-sithumina.webp',
          ]) {
            final image = find.byWidgetPredicate(
              (widget) =>
                  widget is Image &&
                  widget.image is AssetImage &&
                  (widget.image as AssetImage).assetName == asset,
            );
            if (scale > 1) {
              await tester.ensureVisible(image);
              await tester.pump();
            }
            final rect = tester.getRect(image);
            expect(rect.width, greaterThan(150), reason: asset);
            expect(rect.height, greaterThan(100), reason: asset);
            expect(
              rect.left >= screen.left &&
                  rect.right <= screen.right &&
                  rect.top >= screen.top &&
                  rect.bottom <= screen.bottom,
              isTrue,
              reason: '$asset is not wholly on the screen: $rect',
            );
          }
          final skip = find.byType(TextButton);
          expect(tester.getSize(skip).height, greaterThanOrEqualTo(48));
          await tester.pump(FounderWelcomeScreen.defaultHold);
        });
      }
    }
  });
}
