import 'motion/app_motion.dart';
import 'national/national_screens.dart';
import 'society_record/society_record_screen.dart';
import 'widgets/officer_nav_bar.dart';
import 'screens/live_societies_screen.dart';
import 'home/home_screens.dart';
import 'screens/notifications_screen.dart';
import 'district_access/district_access_screens.dart';
import 'incidents/incident_screens.dart';

import 'package:flutter/material.dart';

import 'screens/language_screen.dart';
import 'screens/more_screen.dart';
import 'screens/sign_in_screen.dart';
import 'screens/society_officer_home_screen.dart';
import 'screens/founder_welcome_screen.dart';
import 'society_setup/society_setup_screen.dart';
import 'screens/splash_screen.dart';
import 'l10n/l10n.dart';
import 'models/app_language.dart';
import 'state/demo_store.dart';
import 'auth/api_auth_service.dart';
import 'auth/cognito_auth.dart';
import 'theme/app_theme.dart';
import 'models/user.dart';

class SarvodayaConnectApp extends StatefulWidget {
  const SarvodayaConnectApp({super.key, this.store});

  /// Tests pass a store with no loading delay.
  final DemoStore? store;

  @override
  State<SarvodayaConnectApp> createState() => _SarvodayaConnectAppState();
}

class _SarvodayaConnectAppState extends State<SarvodayaConnectApp> {
  late final DemoStore _store = widget.store ?? DemoStore();

  @override
  Widget build(BuildContext context) {
    return DemoScope(
      store: _store,
      child: ListenableBuilder(
        listenable: _store,
        builder: (context, _) => MaterialApp(
          title: 'Sarvodaya Connect',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          locale: _store.selectedLanguage.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          builder: (context, child) => MotionScope(
            key: ValueKey((_store.user?.id, _store.activeRole)),
            child: _PhoneWidth(child: child!),
          ),
          home: const _Root(),
        ),
      ),
    );
  }
}

/// Keeps the phone layout readable on tablets by centring it at phone width.
class _PhoneWidth extends StatelessWidget {
  const _PhoneWidth({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: child,
        ),
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    // V5 PR 10: a release build without a valid https server address says so.
    final problem = DemoStore.demoMode
        ? null
        : IdentityApi.configurationProblem() ??
              CognitoSettings.configurationProblem();
    if (problem != null) return ConfigurationProblemScreen(message: problem);
    if (store.showSplash) return const SplashScreen();
    if (!store.languageChosen) return const LanguageScreen();
    if (store.user == null) return const SignInScreen();
    // Issue #270: after an interactive sign-in, the founder welcome first.
    if (store.founderWelcomePending) {
      return FounderWelcomeScreen(onDone: store.finishFounderWelcome);
    }
    // Issue #271: then first-sign-in setup, once, for a Society Officer.
    if (store.societySetupPending) {
      return SocietySetupScreen(societyId: store.user!.societyIds.first);
    }
    return const HomeShell();
  }
}

/// Shown instead of the app when a release build is misconfigured, so it
/// never signs in against the wrong server.
class ConfigurationProblemScreen extends StatelessWidget {
  const ConfigurationProblemScreen({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.settings_outlined,
                size: 40,
                color: AppColors.muted,
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.configTitle,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.localeName == 'en'
                    ? message
                    : context.l10n.configBody,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Role-aware five-destination navigation for SC-39.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const homeTab = 0;
  static const societyTab = 1;

  /// Returns to the shell and opens a tab, for example after a submission.
  static void openTab(BuildContext context, int tab) {
    DemoScope.read(context).selectTab(tab);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Returns to the shell and opens the signed-in user's society record on
  /// [recordTab]. A Society Officer's record sits behind its bottom-bar
  /// tabs; other roles open their Society tab, as before.
  static void openSocietyRecord(BuildContext context, int recordTab) {
    final store = DemoScope.read(context);
    final user = store.user;
    if (store.activeRole == UserRole.societyOfficer &&
        user != null &&
        user.societyIds.length == 1) {
      OfficerTabs.openRecord(store, recordTab);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      openTab(context, societyTab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoScope.of(context);
    final role = store.activeRole;
    final user = store.user;
    // V5 PR 10: a Society Officer with one society gets the V5 bar (Home,
    // Society, Incident, Exco, Work plan, More) in demo mode too; the V3
    // Submit/Requests journey no longer matches the prototype.
    final officerSocietyId =
        role == UserRole.societyOfficer &&
            user != null &&
            user.societyIds.length == 1
        ? user.societyIds.single
        : null;
    if (officerSocietyId != null) {
      return _OfficerShell(
        key: ValueKey((user?.id, role)),
        societyId: officerSocietyId,
      );
    }
    final configuration = _configuration(
      context.l10n,
      role,
      store.selectedTab,
      officerSocietyId,
    );
    // A tab remembered from another role may not exist in this tab set.
    final tab = store.selectedTab.clamp(0, configuration.pages.length - 1);
    final styledItems = _styledNavItems(context.l10n, role);
    return Scaffold(
      // Recreate per-user home state and notification buttons on account or
      // role changes; cached home responses must not follow another user.
      body: IndexedStack(
        key: ValueKey((user?.id, role)),
        index: tab,
        children: [
          for (final (index, page) in configuration.pages.indexed)
            TickerMode(enabled: index == tab, child: page),
        ],
      ),
      // The SPC's bar in the Society Officer's style: the same three tabs
      // with labels and colours. Other roles keep the V5 icon-only bar.
      bottomNavigationBar: styledItems != null
          ? OfficerNavBar(
              selectedIndex: tab,
              onSelected: store.selectTab,
              items: styledItems,
            )
          : DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: AppColors.headerLine)),
              ),
              child: NavigationBar(
                animationDuration: AppMotion.duration(context, AppMotion.state),
                selectedIndex: tab,
                onDestinationSelected: store.selectTab,
                destinations: configuration.destinations,
              ),
            ),
    );
  }

  /// The labelled, coloured bar for the SPC, DDM, DM and HQ, with each
  /// role's own V5 tabs in the same order; null for roles that keep the
  /// V5 bar.
  static List<OfficerNavItem>? _styledNavItems(
    AppLocalizations l10n,
    UserRole role,
  ) {
    final home = OfficerNavItem(
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: l10n.navHome,
      colour: AppColors.leaf,
    );
    final alerts = OfficerNavItem(
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications_rounded,
      label: l10n.navAlerts,
      colour: OfficerColours.economy,
    );
    final more = OfficerNavItem(
      icon: Icons.menu_rounded,
      selectedIcon: Icons.menu_open_rounded,
      label: l10n.navMore,
      colour: OfficerColours.settings,
    );
    return switch (role) {
      UserRole.programmeCoordinator ||
      UserRole.deputyDistrictManager => [home, alerts, more],
      // V5 Nav (DM): Home, Societies, Access, Alerts and More.
      UserRole.districtManager => [
        home,
        OfficerNavItem(
          icon: Icons.apartment_outlined,
          selectedIcon: Icons.apartment_rounded,
          label: l10n.navSocieties,
          colour: OfficerColours.members,
        ),
        OfficerNavItem(
          icon: Icons.key_outlined,
          selectedIcon: Icons.key_rounded,
          label: l10n.navAccess,
          colour: OfficerColours.workPlan,
        ),
        alerts,
        more,
      ],
      // V5 HQ tabs: Overview, Districts, Societies, Alerts, More.
      UserRole.hqAdmin => [
        OfficerNavItem(
          icon: Icons.grid_view_outlined,
          selectedIcon: Icons.grid_view_rounded,
          label: l10n.navOverview,
          colour: AppColors.leaf,
        ),
        OfficerNavItem(
          icon: Icons.map_outlined,
          selectedIcon: Icons.map_rounded,
          label: l10n.navDistricts,
          colour: OfficerColours.members,
        ),
        OfficerNavItem(
          icon: Icons.apartment_outlined,
          selectedIcon: Icons.apartment_rounded,
          label: l10n.navSocieties,
          colour: OfficerColours.societyBusiness,
        ),
        alerts,
        more,
      ],
      _ => null,
    };
  }

  static _ShellConfiguration _configuration(
    AppLocalizations l10n,
    UserRole role,
    int selectedTab,
    String? officerSocietyId,
  ) => switch (role) {
    // A Society Officer with no society, or several, has no V5 frame (To
    // Confirm): their society list, the Incident button and More.
    UserRole.societyOfficer => _ShellConfiguration(
      pages: [
        const LiveSocietiesScreen(),
        selectedTab == 1 ? const IncidentsScreen() : const SizedBox.shrink(),
        const MoreScreen(),
      ],
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.home_outlined),
          selectedIcon: const Icon(Icons.home),
          label: l10n.navHome,
        ),
        _incidentDestination(l10n),
        NavigationDestination(
          icon: const Icon(Icons.menu),
          selectedIcon: const Icon(Icons.menu_open),
          label: l10n.navMore,
        ),
      ],
    ),
    // V5 HQ tabs: Overview, Districts, Societies, Alerts, More.
    UserRole.hqAdmin => _ShellConfiguration(
      pages: [
        const NationalDashboardScreen(),
        const DistrictsScreen(),
        const NationalSocietiesScreen(asTab: true),
        const NotificationsScreen(),
        const MoreScreen(),
      ],
      destinations: [
        NavigationDestination(
          icon: const Icon(Icons.grid_view_outlined),
          selectedIcon: const Icon(Icons.grid_view),
          label: l10n.navOverview,
          tooltip: l10n.navOverview,
        ),
        NavigationDestination(
          icon: const Icon(Icons.bar_chart_outlined),
          selectedIcon: const Icon(Icons.bar_chart),
          label: l10n.navDistricts,
          tooltip: l10n.navDistricts,
        ),
        NavigationDestination(
          icon: const Icon(Icons.list_alt_outlined),
          selectedIcon: const Icon(Icons.list_alt),
          label: l10n.navSocieties,
          tooltip: l10n.navSocieties,
        ),
        NavigationDestination(
          icon: const Icon(Icons.notifications_outlined),
          selectedIcon: const Icon(Icons.notifications),
          label: l10n.navAlerts,
          tooltip: l10n.navAlerts,
        ),
        _moreDestination(l10n),
      ],
    ),
    // V5 Nav: SPC and DDM have Home, Alerts and More; incidents open from
    // the home (M40) and More.
    UserRole.programmeCoordinator ||
    UserRole.deputyDistrictManager => _ShellConfiguration(
      pages: const [RoleHomeScreen(), NotificationsScreen(), MoreScreen()],
      destinations: [
        _homeDestination(l10n),
        NavigationDestination(
          icon: const Icon(Icons.notifications_outlined),
          selectedIcon: const Icon(Icons.notifications),
          label: l10n.navAlerts,
          tooltip: l10n.navAlerts,
        ),
        _moreDestination(l10n),
      ],
    ),
    // V5 Nav (DM): Home, Societies, Access, Alerts and More.
    UserRole.districtManager => _ShellConfiguration(
      pages: const [
        RoleHomeScreen(),
        DistrictSocietiesScreen(),
        DistrictAccessScreen(),
        NotificationsScreen(),
        MoreScreen(),
      ],
      destinations: [
        _homeDestination(l10n),
        NavigationDestination(
          icon: const Icon(Icons.list_alt_outlined),
          selectedIcon: const Icon(Icons.list_alt),
          label: l10n.navSocieties,
          tooltip: l10n.navSocieties,
        ),
        NavigationDestination(
          icon: const Icon(Icons.key_outlined),
          selectedIcon: const Icon(Icons.key),
          label: l10n.navAccess,
          tooltip: l10n.navAccess,
        ),
        NavigationDestination(
          icon: const Icon(Icons.notifications_outlined),
          selectedIcon: const Icon(Icons.notifications),
          label: l10n.navAlerts,
          tooltip: l10n.navAlerts,
        ),
        _moreDestination(l10n),
      ],
    ),
  };
}

class _ShellConfiguration {
  const _ShellConfiguration({required this.pages, required this.destinations});

  final List<Widget> pages;
  final List<NavigationDestination> destinations;
}

/// V5 Nav: the red "Incident" button for disaster response (M40–M49).
NavigationDestination _incidentDestination(AppLocalizations l10n) =>
    NavigationDestination(
      icon: const _IncidentIcon(),
      selectedIcon: const _IncidentIcon(),
      label: l10n.navIncident,
      tooltip: l10n.navIncident,
    );

class _IncidentIcon extends StatelessWidget {
  const _IncidentIcon();

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 30,
    decoration: BoxDecoration(
      color: AppColors.danger,
      borderRadius: BorderRadius.circular(9),
    ),
    child: const Icon(
      Icons.warning_amber_rounded,
      color: Colors.white,
      size: 20,
    ),
  );
}

NavigationDestination _homeDestination(AppLocalizations l10n) =>
    NavigationDestination(
      icon: const Icon(Icons.home_outlined),
      selectedIcon: const Icon(Icons.home),
      label: l10n.navHome,
    );

NavigationDestination _moreDestination(AppLocalizations l10n) =>
    NavigationDestination(
      icon: const Icon(Icons.menu),
      selectedIcon: const Icon(Icons.menu_open),
      label: l10n.navMore,
    );

/// The Society Officer's shell: Home, Members, Economic Profile, Work Plan,
/// Disaster and Settings, with Settings at the far right. Members, Economic
/// Profile and Work Plan are tabs of the one society record, as is Society
/// Overview (opened from the Home card), so the bottom bar follows the
/// record's own tabs. The system back button retraces the tabs.
class _OfficerShell extends StatelessWidget {
  const _OfficerShell({super.key, required this.societyId});

  final String societyId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = DemoScope.of(context);
    final tab = store.selectedTab.clamp(0, OfficerTabs.overview);
    final page = switch (tab) {
      OfficerTabs.home => 0,
      OfficerTabs.disaster => 2,
      OfficerTabs.settings => 3,
      _ => 1,
    };
    return PopScope(
      canPop: tab == OfficerTabs.home || !store.canGoBackTab,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) store.backTab();
      },
      child: Scaffold(
        body: IndexedStack(
          index: page,
          children: [
            TickerMode(
              enabled: page == 0,
              child: SocietyOfficerHomeScreen(societyId: societyId),
            ),
            TickerMode(
              enabled: page == 1,
              child: SocietyRecordScreen(
                // A new version reloads the record and its tabs' data.
                key: ValueKey(store.officerRecordVersion),
                societyId: societyId,
                showBack: false,
                tab: store.officerRecordTab,
                onTabChanged: (recordTab) =>
                    OfficerTabs.openRecord(store, recordTab),
              ),
            ),
            TickerMode(
              enabled: page == 2,
              child: page == 2
                  ? const IncidentsScreen()
                  : const SizedBox.shrink(),
            ),
            TickerMode(enabled: page == 3, child: const MoreScreen()),
          ],
        ),
        bottomNavigationBar: OfficerNavBar(
          selectedIndex: tab == OfficerTabs.overview ? null : tab,
          onSelected: (index) => OfficerTabs.open(store, index),
          items: [
            OfficerNavItem(
              icon: Icons.home_outlined,
              selectedIcon: Icons.home_rounded,
              label: l10n.navHome,
              colour: AppColors.leaf,
            ),
            OfficerNavItem(
              icon: Icons.groups_outlined,
              selectedIcon: Icons.groups_rounded,
              label: l10n.recMembers,
              colour: OfficerColours.members,
            ),
            OfficerNavItem(
              icon: Icons.storefront_outlined,
              selectedIcon: Icons.storefront_rounded,
              label: l10n.navEconomy,
              colour: OfficerColours.economy,
            ),
            OfficerNavItem(
              icon: Icons.event_note_outlined,
              selectedIcon: Icons.event_note_rounded,
              label: l10n.navWorkPlan,
              colour: OfficerColours.workPlan,
            ),
            OfficerNavItem(
              icon: Icons.warning_amber_rounded,
              selectedIcon: Icons.warning_rounded,
              label: l10n.navDisaster,
              colour: AppColors.danger,
              alert: true,
            ),
            OfficerNavItem(
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings_rounded,
              label: l10n.navSettings,
              colour: OfficerColours.settings,
            ),
          ],
        ),
      ),
    );
  }
}
