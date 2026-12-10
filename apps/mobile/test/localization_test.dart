import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/officer_nav_bar.dart';
import 'package:sarvodaya_connect_mobile/src/app.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/language_preference.dart';
import 'package:sarvodaya_connect_mobile/src/models/app_language.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/screens/more_screen.dart';
import 'package:sarvodaya_connect_mobile/src/screens/notifications_screen.dart';
import 'package:sarvodaya_connect_mobile/src/screens/sign_in_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n_awaiting_translation.dart';
import 'test_helpers.dart';

/// Issue #108: the foundation. Everyone here is fictional.
Map<String, dynamic> _arb(String code) =>
    jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync())
        as Map<String, dynamic>;

Set<String> _keys(Map<String, dynamic> arb) =>
    arb.keys.where((key) => !key.startsWith('@')).toSet();

List<String> _placeholders(String text) =>
    {for (final m in RegExp(r'\{(\w+)[,}]').allMatches(text)) m.group(1)!}
        .toList()
      ..sort();

DemoStore _store({
  LanguagePreference? preference,
  List<AppLanguage>? languages,
  bool languageChosen = false,
}) => DemoStore(
  demo: true,
  loadDelay: Duration.zero,
  showSplash: false,
  languageChosen: languageChosen,
  languagePreference: preference,
  languages: languages,
);

Future<void> _pump(WidgetTester tester, DemoStore store) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SarvodayaConnectApp(store: store));
  await tester.pumpAndSettle();
}

/// Messages that are only an acronym kept in every language (see
/// docs/localization.md, "What stays untranslated").
const _acronymOnly = {
  'navExco',
  'officerSpc',
  'officerDm',
  // Only an acronym and placeholders, nothing to translate.
  'mbizNicLine',
  'membCorrectionLine',
  'incNeedNext',
};

void main() {
  final english = _arb('en');

  for (final code in ['si', 'ta']) {
    group('the $code catalog', () {
      final arb = _arb(code);

      test('has every English key and no others', () {
        // Issue #275: keys awaiting the #108 translation pass fall back to
        // English and are left out of the translations until then.
        expect(_keys(arb), _keys(english).difference(awaitingTranslation));
      });

      test('lists only keys that exist and are still untranslated', () {
        expect(_keys(english).containsAll(awaitingTranslation), isTrue);
        expect(_keys(arb).intersection(awaitingTranslation), isEmpty);
      });

      test('keeps each message\'s placeholders', () {
        for (final key in _keys(arb)) {
          expect(
            _placeholders(arb[key] as String),
            _placeholders(english[key] as String),
            reason: key,
          );
        }
      });

      test('does not leave a message in English', () {
        final same = _keys(arb).where(
          (key) => arb[key] == english[key] && !_acronymOnly.contains(key),
        );
        expect(same, isEmpty);
      });
    });
  }

  group('which languages the app offers', () {
    test('store builds offer English, Sinhala and Tamil', () {
      expect(availableLanguages(showDrafts: false), AppLanguage.values);
      expect(reviewedLanguages, {
        AppLanguage.english,
        AppLanguage.sinhala,
        AppLanguage.tamil,
      });
    });

    test('review builds also offer the drafts', () {
      expect(availableLanguages(showDrafts: true), AppLanguage.values);
    });

    test('with one language, first run does not ask', () {
      final store = _store(languages: const [AppLanguage.english]);
      expect(store.languageChosen, isTrue);
      expect(store.selectedLanguage, AppLanguage.english);
    });

    test('an unreviewed language cannot be chosen in a store build', () {
      final store = _store(languages: const [AppLanguage.english]);
      store.chooseLanguage(AppLanguage.tamil);
      expect(store.selectedLanguage, AppLanguage.english);
    });

    test('a saved draft falls back to English in a store build', () {
      final store = _store(
        preference: MemoryLanguagePreference(AppLanguage.sinhala),
        languages: const [AppLanguage.english],
      );
      expect(store.selectedLanguage, AppLanguage.english);
    });
  });

  group('the saved choice', () {
    test('comes back after a restart, and sign-out keeps it', () async {
      SharedPreferences.setMockInitialValues({});
      final first = _store(preference: await DeviceLanguagePreference.open());
      expect(first.languageChosen, isFalse);
      first.chooseLanguage(AppLanguage.tamil);
      first.signOut();
      expect(first.selectedLanguage, AppLanguage.tamil);

      final restarted = _store(
        preference: await DeviceLanguagePreference.open(),
      );
      expect(restarted.selectedLanguage, AppLanguage.tamil);
      expect(restarted.languageChosen, isTrue);
    });

    for (final language in AppLanguage.values) {
      test(
        'a store build keeps ${language.name} across sign-out and restart',
        () async {
          SharedPreferences.setMockInitialValues({});
          final storeLanguages = availableLanguages(showDrafts: false);
          final first = _store(
            preference: await DeviceLanguagePreference.open(),
            languages: storeLanguages,
          );
          first.chooseLanguage(language);
          first.signOut();
          expect(first.selectedLanguage, language);

          final restarted = _store(
            preference: await DeviceLanguagePreference.open(),
            languages: storeLanguages,
          );
          expect(restarted.selectedLanguage, language);
          expect(restarted.languageChosen, isTrue);
        },
      );
    }

    test('ignores an unknown saved value', () async {
      SharedPreferences.setMockInitialValues({'language': 'fr'});
      final store = _store(preference: await DeviceLanguagePreference.open());
      expect(store.selectedLanguage, AppLanguage.english);
      expect(store.languageChosen, isFalse);
    });
  });

  for (final (language, code, signIn, more, alerts) in [
    (AppLanguage.sinhala, 'si', 'පිවිසෙන්න', 'තවත්', 'ඇඟවීම්'),
    (AppLanguage.tamil, 'ta', 'உள்நுழைக', 'மேலும்', 'எச்சரிக்கைகள்'),
  ]) {
    group('in ${language.name}', () {
      testWidgets('sign-in, its validation and the locale follow', (
        tester,
      ) async {
        final store = _store(languageChosen: true)..chooseLanguage(language);
        await _pump(tester, store);
        expect(find.byType(SignInScreen), findsOneWidget);
        expect(
          Localizations.localeOf(tester.element(find.byType(SignInScreen))),
          Locale(code),
        );
        expect(find.text(signIn), findsWidgets);
        expect(find.text('Sign In'), findsNothing);
        await tester.tap(find.byType(FilledButton).first);
        await tester.pumpAndSettle();
        expect(find.text('Enter the username.'), findsNothing);
      });

      for (final role in UserRole.values) {
        testWidgets('the navigation for ${role.name} follows', (tester) async {
          final store = _store(languageChosen: true)
            ..chooseLanguage(language)
            ..switchDemoRole(role);
          await _pump(tester, store);
          final officer = find.byType(OfficerNavBar);
          final labels = officer.evaluate().isNotEmpty
              ? tester
                    .widget<OfficerNavBar>(officer)
                    .items
                    .map((item) => item.label)
              : tester
                    .widgetList<NavigationDestination>(
                      find.byType(NavigationDestination),
                    )
                    .map((destination) => destination.label);
          expect(
            labels,
            contains(
              role == UserRole.societyOfficer
                  ? lookupAppLocalizations(Locale(code)).navSettings
                  : more,
            ),
          );
          for (final english in [
            'Home',
            'Society',
            'Incident',
            'Work Plan',
            'More',
            'Overview',
            'Districts',
            'Societies',
            'Alerts',
            'Access',
          ]) {
            expect(labels, isNot(contains(english)));
          }
          if (role == UserRole.hqAdmin) expect(labels, contains(alerts));
        });
      }

      testWidgets('More follows and shows the choice in its own script', (
        tester,
      ) async {
        final store = _store(languageChosen: true)
          ..chooseLanguage(language)
          ..switchDemoRole(UserRole.hqAdmin);
        await _pump(tester, store);
        store.selectTab(4);
        await tester.pumpAndSettle();
        expect(find.byType(MoreScreen), findsOneWidget);
        expect(find.text(language.nativeLabel), findsOneWidget);
        expect(find.text('Help and HQ Contact'), findsNothing);
      });
    });
  }

  for (final (language, text) in [
    (AppLanguage.english, 'Ask SarvoAI'),
    (AppLanguage.sinhala, 'SarvoAI අසන්න'),
    (AppLanguage.tamil, 'SarvoAI-யிடம் கேளுங்கள்'),
  ]) {
    testWidgets('SarvoAI stays whole in ${language.name}', (tester) async {
      final store = _store(languageChosen: true)
        ..chooseLanguage(language)
        ..switchDemoRole(UserRole.hqAdmin);
      await _pump(tester, store);
      store.selectTab(4);
      await tester.pumpAndSettle();
      expect(find.text(text, findRichText: true), findsOneWidget);
    });
  }

  testWidgets(
    'language switches before and after sign-in and survives restart',
    (tester) async {
      final en = lookupAppLocalizations(const Locale('en'));
      final si = lookupAppLocalizations(const Locale('si'));
      final ta = lookupAppLocalizations(const Locale('ta'));
      SharedPreferences.setMockInitialValues({'language': 'en'});
      final store = _store(preference: await DeviceLanguagePreference.open())
        ..setDemoOptions(firstSignInSetup: true);
      await pumpApp(tester, store: store);

      final submit = find.byType(FilledButton);
      await tapVisible(tester, submit);
      expect(find.text(en.signInEnterUsername), findsOneWidget);
      final password = find.byType(TextFormField).last;
      await tester.enterText(password, 'fictional password');
      await tapVisible(tester, find.text('Language · English'));
      await tapVisible(tester, find.text(AppLanguage.sinhala.nativeLabel));
      expect(find.text(si.signInEnterUsername), findsOneWidget);
      expect(find.text(en.signInEnterUsername), findsNothing);
      expect(find.byTooltip(si.signInShowPassword), findsOneWidget);
      expect(
        tester.widget<TextFormField>(password).controller!.text,
        'fictional password',
      );

      await tapVisible(tester, find.text(si.signInDemoAction));
      await tester.tap(submit);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(si.founderSkip), findsOneWidget);
      await tester.tap(find.text(si.founderSkip));
      await tester.pumpAndSettle();
      expect(find.text(si.setupTitle), findsOneWidget);
      expect(find.text(si.setupConfirmTitle), findsOneWidget);
      await tapVisible(tester, find.text(si.setupConfirmYes));
      await tapVisible(tester, find.text(si.setupCodeCheck));
      expect(find.text(si.setupCodeEmpty), findsOneWidget);

      // Return as a demo officer with a completed setup to exercise Settings.
      store.switchDemoRole(UserRole.societyOfficer);
      await tester.pumpAndSettle();
      await tapVisible(tester, navTab(si.navSettings));
      await tapVisible(tester, find.text(si.moreLanguage));
      await tapVisible(tester, find.text(AppLanguage.tamil.nativeLabel));
      expect(find.byType(MoreScreen), findsOneWidget);
      expect(find.text(ta.moreSignOut), findsOneWidget);

      await tapVisible(tester, find.text(ta.moreHelp));
      expect(find.text(ta.moreHelpBody), findsOneWidget);
      await tapVisible(tester, find.text(ta.moreClose));

      await tapVisible(tester, find.text(ta.moreNotifications));
      final notifications = find.byType(NotificationsScreen);
      expect(notifications, findsOneWidget);
      expect(find.text(ta.ntfMarkAllRead), findsOneWidget);
      expect(
        Localizations.localeOf(tester.element(notifications)),
        const Locale('ta'),
      );
      await tapVisible(tester, find.byType(BackButton));
      await tapVisible(tester, find.text(ta.moreSignOut));
      expect(find.text(ta.signInTitle), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await (await SharedPreferences.getInstance()).reload();
      final restarted = _store(
        preference: await DeviceLanguagePreference.open(),
      );
      await pumpApp(tester, store: restarted);
      expect(find.text(ta.signInTitle), findsWidgets);

      await tapVisible(tester, find.text('${ta.moreLanguage} · தமிழ்'));
      await tapVisible(
        tester,
        find.widgetWithText(RadioListTile<AppLanguage>, 'English'),
      );
      expect(restarted.selectedLanguage, AppLanguage.english);
      expect(find.text(en.signInTitle), findsWidgets);
      expect(find.text(ta.signInTitle), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await (await SharedPreferences.getInstance()).reload();
      final reopened = _store(
        preference: await DeviceLanguagePreference.open(),
      );
      await pumpApp(tester, store: reopened);
      expect(find.text(en.signInTitle), findsWidgets);
      expect(reopened.languageChosen, isTrue);
    },
  );

  testWidgets('first run offers what the build allows, and continues', (
    tester,
  ) async {
    final store = _store();
    await _pump(tester, store);
    for (final language in AppLanguage.values) {
      expect(find.text(language.nativeLabel), findsWidgets);
    }
    await tester.tap(find.text('தமிழ்'));
    await tester.pumpAndSettle();
    expect(find.text('தொடரவும்'), findsOneWidget);
    await tester.tap(find.text('தொடரவும்'));
    await tester.pumpAndSettle();
    expect(store.selectedLanguage, AppLanguage.tamil);
    expect(find.text('உள்நுழைக'), findsWidgets);
  });

  for (final language in [AppLanguage.sinhala, AppLanguage.tamil]) {
    testWidgets('${language.name} lays out on a small phone with large text', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 568) * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = _store(languageChosen: true)
        ..chooseLanguage(language)
        ..switchDemoRole(UserRole.hqAdmin);
      await tester.pumpWidget(SarvodayaConnectApp(store: store));
      await tester.pumpAndSettle();
      store.selectTab(4);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  test('English is available for screens pumped without the delegates', () {
    expect(lookupAppLocalizations(const Locale('en')).navHome, 'Home');
  });
}
