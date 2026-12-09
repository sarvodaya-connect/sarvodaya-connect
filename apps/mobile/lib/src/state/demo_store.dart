import '../economy/demo_economy_api.dart';
import '../economy/economy_api.dart';
import '../economy/member_business_api.dart';
import '../membership/monthly_membership_api.dart';
import '../home/home_api.dart';
import '../national/demo_national_api.dart';
import '../national/national_api.dart';
import '../society_admin/create_guide_preference.dart';
import '../society_admin/society_admin_api.dart'
    show DemoSocietyAdminApi, HttpSocietyAdminApi, SocietyAdminApi;
import '../sarvoai/sarvoai_api.dart';
import '../district_access/district_access_api.dart';
import '../incidents/demo_incident_api.dart';
import '../drafts/draft_store.dart';
import '../incidents/assessment_queue.dart';
import '../incidents/incident_cache.dart';
import '../incidents/incident_api.dart';
import '../incidents/nearby_help_api.dart';
import '../society_setup/location_service.dart';
import '../society_setup/society_setup_api.dart';
import '../society_record/demo_society_record_api.dart';
import '../society_record/document_picker.dart';
import '../society_record/society_record_api.dart';

import 'dart:async' show unawaited;

import '../auth/api_auth_service.dart';
import '../auth/cognito_auth.dart';
import '../models/activity_draft.dart';
import '../models/activity_report_data.dart';
import '../validation/activity_validators.dart';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter/widgets.dart';

import '../auth/auth_service.dart';
import '../auth/demo_auth_service.dart';
import '../data/demo_data.dart';
import '../format.dart';
import '../l10n/language_preference.dart';
import '../models/app_language.dart';
import '../models/audit.dart';
import '../models/committee.dart';
import '../models/document.dart';
import '../models/notification.dart';
import '../models/profile_draft.dart';
import '../models/society.dart';
import '../models/submission.dart';
import '../models/user.dart';
import '../services/demo_document_upload_service.dart';
import '../services/document_upload_service.dart';
import '../validation/validators.dart';

/// Thrown when the demo is in offline mode and an action needs the network.
class OfflineException implements Exception {
  const OfflineException();
}

/// Thrown when the demo is set to simulate a general loading error.
class DemoLoadException implements Exception {
  const DemoLoadException();
}

/// Officer's unsent replacement for one Council seat. Kept separate from the
/// approved Council so draft values never change the official record.
class CouncilReplacementDraft {
  const CouncilReplacementDraft({
    required this.memberId,
    required this.fullName,
    required this.phone,
    required this.seatType,
    this.age,
    required this.startDate,
  });

  final String memberId;
  final String fullName;
  final String phone;
  final CouncilSeatType seatType;
  final int? age;
  final DateTime startDate;
}

/// Shared app state. SC_DEMO_MODE selects fictional UI data or authenticated
/// local API identity and society entry flows; feature modules keep their own adapters.
class DemoStore extends ChangeNotifier {
  DemoStore({
    this.loadDelay = const Duration(milliseconds: 700),
    DateTime Function()? clock,
    AuthService? authService,
    DocumentUploadService? uploadService,
    SocietyRecordApi? societyRecordApi,
    NationalApi? nationalApi,
    SocietyAdminApi? societyAdminApi,
    SarvoAiApi? sarvoAiApi,
    HomeApi? homeApi,
    DistrictAccessApi? districtAccessApi,
    IncidentApi? incidentApi,
    NearbyHelpApi? nearbyHelpApi,
    SocietySetupApi? societySetupApi,
    LocationService? locationService,
    QueueStorage? assessmentStorage,
    DraftStorage? draftStorage,
    IncidentCacheStorage? incidentCacheStorage,
    EconomyApi? economyApi,
    MemberBusinessApi? memberBusinessApi,
    MonthlyMembershipApi? monthlyMembershipApi,
    DocumentPicker? documentPicker,
    this.showSplash = true,
    this.languageChosen = false,
    bool? demo,
    IdentityApi? identityApi,
    LanguagePreference? languagePreference,
    CreateGuidePreference? createGuidePreference,
    List<AppLanguage>? languages,
  }) : _languagePreference = languagePreference ?? MemoryLanguagePreference(),
       createGuide = createGuidePreference ?? MemoryCreateGuidePreference(),
       languages = languages ?? availableLanguages(),
       isDemo = demo ?? demoMode,
       identityApi = identityApi ?? IdentityApi(),
       _clock = clock ?? DateTime.now {
    this.identityApi.onUnauthorized = signOut;
    _restoreLanguage();
    _authService =
        authService ??
        (isDemo
            ? DemoAuthService(isOnline: () => !offline)
            : ApiAuthService(this.identityApi, cognito: _cognitoClient()));
    societyRecords =
        societyRecordApi ??
        (isDemo
            ? DemoSocietyRecordApi(
                user: () => _user,
                clock: _clock,
                delay: loadDelay,
                isOnline: () => !offline,
              )
            : HttpSocietyRecordApi(this.identityApi));
    national =
        nationalApi ??
        (isDemo
            ? DemoNationalApi(
                user: () => _user,
                delay: loadDelay,
                clock: _clock,
              )
            : HttpNationalApi(this.identityApi));
    societyAdmin =
        societyAdminApi ??
        (isDemo
            ? DemoSocietyAdminApi(
                isHq: () => _user?.primaryRole == UserRole.hqAdmin,
              )
            : HttpSocietyAdminApi(this.identityApi));
    sarvoAi =
        sarvoAiApi ??
        (isDemo
            ? DemoSarvoAiApi(user: () => _user, delay: loadDelay)
            : HttpSarvoAiApi(this.identityApi));
    home =
        homeApi ??
        (isDemo
            ? DemoHomeApi(
                user: () => _user,
                clock: _clock,
                delay: loadDelay,
                failing: () => failLoads,
                empty: () => emptyRecords,
              )
            : HttpHomeApi(this.identityApi));
    districtAccess =
        districtAccessApi ??
        (isDemo
            ? DemoDistrictAccessApi(clock: _clock)
            : HttpDistrictAccessApi(this.identityApi));
    incidents =
        incidentApi ??
        (isDemo
            ? DemoIncidentApi(clock: _clock, isOnline: () => !offline)
            : HttpIncidentApi(this.identityApi));
    // Issue #276: nearby incidents and offers of help for Society Officers.
    nearbyHelp =
        nearbyHelpApi ??
        (isDemo
            ? DemoNearbyHelpApi(clock: _clock, isOnline: () => !offline)
            : HttpNearbyHelpApi(this.identityApi, () => _user?.id));
    // Issue #271: first-sign-in setup and the one-off location capture.
    societySetup =
        societySetupApi ??
        (isDemo
            ? DemoSocietySetupApi(clock: _clock, isOnline: () => !offline)
            : HttpSocietySetupApi(this.identityApi));
    location =
        locationService ??
        (isDemo
            ? DemoLocationService(denied: () => locationPermissionDenied)
            : const GeolocatorLocationService());
    // Issue #125: each account's saved assessments. Demonstration mode keeps
    // them in memory; a real build encrypts them on the phone.
    assessments = AssessmentQueue(
      storage:
          assessmentStorage ??
          (isDemo ? MemoryQueueStorage() : EncryptedFileQueueStorage()),
      accountId: () => _user?.id,
      api: () => incidents,
      clock: _clock,
    );
    // Issue #127: unfinished society forms, per account and society.
    drafts = DraftStore(
      storage:
          draftStorage ??
          (isDemo ? MemoryDraftStorage() : EncryptedFileDraftStorage()),
      user: () => _user,
      clock: _clock,
    );
    // Issue #126: the last incidents each account loaded, for offline reading.
    incidentCache = IncidentCache(
      storage:
          incidentCacheStorage ??
          (isDemo
              ? MemoryIncidentCacheStorage()
              : EncryptedFileIncidentCacheStorage()),
      user: () => _user,
      clock: _clock,
    );
    economy =
        economyApi ??
        (isDemo
            ? DemoEconomyApi(
                user: () => _user,
                clock: _clock,
                delay: loadDelay,
                isOnline: () => !offline,
              )
            : HttpEconomyApi(this.identityApi));
    memberBusinesses =
        memberBusinessApi ??
        (isDemo
            ? DemoMemberBusinessApi(user: () => _user, clock: _clock)
            : HttpMemberBusinessApi(this.identityApi));
    monthlyMembership =
        monthlyMembershipApi ??
        (isDemo
            ? DemoMonthlyMembershipApi(
                user: () => _user,
                clock: _clock,
                onNewestFigures: (societyId, counts) {
                  final records = societyRecords;
                  if (records is DemoSocietyRecordApi) {
                    records.applyMonthlyFigures(
                      societyId,
                      female: counts.female,
                      male: counts.male,
                      under18: counts.under18,
                    );
                  }
                },
              )
            : HttpMonthlyMembershipApi(this.identityApi));
    this.documentPicker =
        documentPicker ??
        (isDemo ? const DemoDocumentPicker() : const DeviceDocumentPicker());
    _uploadService =
        uploadService ??
        DemoDocumentUploadService(
          isOnline: () => !offline,
          shouldFail: _consumeUploadFailure,
          clock: _clock,
        );
  }

  /// Fictional demonstration data. On by default in debug builds and tests;
  /// off by default in release builds (V5 PR 10), so a store build never
  /// shows sample data unless it is built with --dart-define=SC_DEMO_MODE=true.
  static const demoMode = bool.fromEnvironment(
    'SC_DEMO_MODE',
    defaultValue: !kReleaseMode,
  );

  /// Whether this store is a demonstration: [demoMode], unless a test says
  /// otherwise. When false, the user comes only from the authenticated account
  /// and the demonstration tools do nothing.
  final bool isDemo;
  final IdentityApi identityApi;
  final Duration loadDelay;
  final DateTime Function() _clock;
  late final AuthService _authService;
  late final DocumentUploadService _uploadService;

  /// SC-65 society record (M06–M13): API-backed, or fictional in demo mode.
  late final SocietyRecordApi societyRecords;

  /// V5 PR 5 HQ National Dashboard (M05h, M61–M69): HQ only on the server.
  late final NationalApi national;

  /// HQ creates a society and assigns its staff (V5 D05n, D05a): HQ only on
  /// the server.
  late final SocietyAdminApi societyAdmin;

  /// V5 PR 9 SarvoAI (M80–M89): HQ only on the server.
  late final SarvoAiApi sarvoAi;

  /// V5 M05s / M05d / M05m: SPC, DDM and DM homes from `GET /home` (PR 6 API).
  late final HomeApi home;

  /// V5 PR 7 temporary district access (M30–M32).
  late final DistrictAccessApi districtAccess;

  /// V5 PR 8 disaster response (M40–M49). Sent online only.
  late final IncidentApi incidents;
  late final NearbyHelpApi nearbyHelp;
  late final SocietySetupApi societySetup;
  late final LocationService location;

  /// Issue #125: rapid assessments saved on this phone until the API has them.
  late final AssessmentQueue assessments;

  /// Issue #127: the signed-in account's unfinished society forms.
  late final DraftStore drafts;

  /// Issue #126: the signed-in account's last loaded incidents, shown with a
  /// "saved" notice when the phone is offline or the server does not answer.
  late final IncidentCache incidentCache;

  /// Issue #146 Village Economic Profile (#145 API): only the assigned
  /// Society Officer writes on the server.
  late final EconomyApi economy;

  /// Issue #274 (V6 M06pm): businesses run by society members. Only the
  /// assigned Society Officer adds and changes them on the server.
  late final MemberBusinessApi memberBusinesses;

  /// Issue #273 (V6 M06mm, M06mr): monthly membership by age and gender.
  /// Only the society's Society Officer submits on the server.
  late final MonthlyMembershipApi monthlyMembership;

  /// Chooses the audit report file to upload (M13a).
  late final DocumentPicker documentPicker;

  DateTime get now => _clock();

  // Demo switches, shown in the "Demo options" sheet.
  bool offline = false;
  bool failLoads = false;
  bool emptyTracker = false;

  /// Demo: the phone has refused location access, so "Use my location" shows
  /// the permission-denied state. No real permission is ever requested.
  bool locationPermissionDenied = false;

  /// Demo: a society with no records yet, so the document library, audit and
  /// notification screens show their empty states.
  bool emptyRecords = false;

  /// Demo: the demo account signs in as a Society Officer who has not done
  /// first-sign-in setup yet (issue #271).
  bool firstSignInSetup = false;

  /// Demo: the next document upload stops part-way, so the failed-upload and
  /// retry states can be shown. It switches itself off after one failure.
  bool failNextUpload = false;

  bool _consumeUploadFailure() {
    if (!failNextUpload) return false;
    failNextUpload = false;
    return true;
  }

  // M01-M04 first-run and authentication state.
  bool showSplash;
  bool languageChosen;
  AppLanguage selectedLanguage = AppLanguage.english;

  /// What this build offers. Unreviewed drafts stay out of store builds.
  final List<AppLanguage> languages;
  final LanguagePreference _languagePreference;

  /// Issue #272: who has dismissed the create-and-assign guidance here.
  final CreateGuidePreference createGuide;

  /// Restores a saved language this build still offers. With only one language
  /// to offer, there is nothing to ask on first run.
  void _restoreLanguage() {
    final saved = _languagePreference.load();
    if (saved != null && languages.contains(saved)) {
      selectedLanguage = saved;
      languageChosen = true;
    } else if (languages.length == 1) {
      selectedLanguage = languages.single;
      languageChosen = true;
    }
  }

  void finishSplash() {
    showSplash = false;
    notifyListeners();
  }

  void chooseLanguage(AppLanguage language) {
    if (!languages.contains(language)) return;
    selectedLanguage = language;
    languageChosen = true;
    _languagePreference.save(language);
    notifyListeners();
  }

  /// Increases whenever a demo option changes, so screens can reload and show the new state.
  int optionsVersion = 0;

  int _selectedTab = 0;
  int get selectedTab => _selectedTab;

  /// Society Officer shell: the society record tab showing behind Members,
  /// Economic Profile, Work Plan and Society Overview (0 is Overview).
  int _officerRecordTab = 0;
  int get officerRecordTab => _officerRecordTab;

  /// Bumped when Home changes the officer's society (a workflow it opened
  /// has closed), so the society record behind the bottom tabs reloads.
  int _officerRecordVersion = 0;
  int get officerRecordVersion => _officerRecordVersion;

  void officerRecordChanged() {
    _officerRecordVersion++;
    notifyListeners();
  }

  /// Where the system back button returns to, most recent last.
  final List<(int, int)> _tabTrail = [];
  bool get canGoBackTab => _tabTrail.isNotEmpty;

  /// Opens a bottom-bar tab; [recordTab] also moves the officer's society
  /// record to that tab, so the bar and the record's own tabs agree.
  void selectTab(int tab, {int? recordTab}) {
    final record = recordTab ?? _officerRecordTab;
    if (tab == _selectedTab && record == _officerRecordTab) return;
    _tabTrail.add((_selectedTab, _officerRecordTab));
    if (_tabTrail.length > 30) _tabTrail.removeAt(0);
    _selectedTab = tab;
    _officerRecordTab = record;
    notifyListeners();
  }

  /// Back to the tab shown before, as the system back button does. False
  /// when there is nowhere to go back to.
  bool backTab() {
    if (_tabTrail.isEmpty) return false;
    final (tab, record) = _tabTrail.removeLast();
    _selectedTab = tab;
    _officerRecordTab = record;
    notifyListeners();
    return true;
  }

  void _resetTabs() {
    _selectedTab = 0;
    _officerRecordTab = 0;
    _tabTrail.clear();
  }

  AuthenticatedUser? _user;
  AuthenticatedUser? get user => _user;
  UserRole get activeRole => _user?.primaryRole ?? UserRole.societyOfficer;

  /// Changes the fictional signed-in user so every role home can be reviewed
  /// without using real accounts. This control is exposed only in Demo options,
  /// and does nothing outside a demonstration.
  void switchDemoRole(UserRole role) {
    if (!isDemo) return;
    _user = switch (role) {
      UserRole.societyOfficer => demoOfficer,
      UserRole.programmeCoordinator => demoSpc,
      UserRole.deputyDistrictManager => demoDdm,
      UserRole.districtManager => demoDistrictManager,
      UserRole.hqAdmin => demoHqAdmin,
    };
    _resetTabs();
    notifyListeners();
  }

  SocietyDetails _society = demoSociety;

  /// The approved society record. Drafts never change it directly.
  SocietyDetails get society => _society;

  /// Version of the approved record. It increases when the District Centre
  /// (simulated in the demo) saves a newer version.
  int recordVersion = 1;
  DateTime? recordUpdatedAt;
  String? recordUpdatedBy;

  final List<CommitteeMember> _council = List.of(demoCouncil);
  List<CommitteeMember> get council => List.unmodifiable(_council);

  /// Members replaced after approval, kept as history.
  final List<CommitteeMember> _councilHistory = [];
  List<CommitteeMember> get councilHistory =>
      List.unmodifiable(_councilHistory);

  CouncilReplacementDraft? _draft;
  CouncilReplacementDraft? get draft => _draft;

  final List<SocietyDocument> _documents = List.of(demoDocuments);
  List<SocietyDocument> get documents => List.unmodifiable(_documents);

  /// Documents uploaded for the pending Council update (status Draft).
  List<SocietyDocument> get draftDocuments => _documents
      .where((document) => document.status == DocumentStatus.draft)
      .toList();

  final List<SocietySubmission> _submissions = List.of(demoSubmissionHistory);
  List<SocietySubmission> get submissions =>
      emptyTracker ? const [] : List.unmodifiable(_submissions.reversed);

  int _nextReference = 143;

  /// The Council update the demo journey is about, once it has been submitted.
  SocietySubmission? get councilSubmission {
    for (final submission in _submissions.reversed) {
      if (submission.type == SubmissionType.councilUpdate) return submission;
    }
    return null;
  }

  SocietySubmission? submissionById(String id) {
    for (final submission in _submissions) {
      if (submission.id == id) return submission;
    }
    return null;
  }

  CommitteeMember? memberById(String id) {
    for (final member in _council) {
      if (member.id == id) return member;
    }
    return null;
  }

  /// Seats filled for each seat type.
  Map<CouncilSeatType, int> get seatsFilled {
    final counts = {for (final type in CouncilSeatType.values) type: 0};
    for (final member in _council) {
      counts[member.seatType] = counts[member.seatType]! + 1;
    }
    return counts;
  }

  int get totalSeats =>
      CouncilSeatType.values.fold(0, (sum, type) => sum + type.seatCount);

  /// True while a change to this member is waiting for the District Centre.
  bool hasPendingChange(String memberId) {
    if (_draft?.memberId == memberId) return true;
    final submission = councilSubmission;
    return submission != null &&
        submission.status != SubmissionStatus.approved &&
        submission.status != SubmissionStatus.rejected &&
        submission.changes.any(
          (change) => change.field.startsWith('$memberId.'),
        );
  }

  /// Simulates fetching data for a screen, including the loading, offline and error states.
  Future<void> load() async {
    await Future<void>.delayed(loadDelay);
    if (offline) throw const OfflineException();
    if (failLoads) throw const DemoLoadException();
  }

  /// Signs in through an injected identity provider. Never stores the password.
  Future<bool> signIn(String username, String password) async {
    await Future<void>.delayed(loadDelay);
    if (failLoads) throw const AuthServiceException();
    try {
      final session = await _authService.signIn(
        username: username,
        password: password,
      );
      if (session == null) return false;
      _startNotificationSession();
      _user = isDemo && firstSignInSetup && _isOfficer(session.user)
          ? session.user.withSocietySetupPending(true)
          : session.user;
      // Issue #270: only an interactive sign-in shows the founder welcome.
      founderWelcomePending = true;
      notifyListeners();
      return true;
    } on AuthNetworkException {
      throw const OfflineException();
    } on AuthServiceException {
      rethrow;
    }
  }

  /// Issue #270: the founder welcome is due after this sign-in. A restored
  /// session, a token refresh or a failed sign-in leaves it false.
  bool founderWelcomePending = false;

  static bool _isOfficer(AuthenticatedUser user) =>
      user.roles.contains(UserRole.societyOfficer);

  /// Issue #271: a Society Officer who has not finished first-sign-in setup
  /// sees it before Home, after the founder welcome. The society is their
  /// assigned one.
  bool get societySetupPending {
    final user = _user;
    return user != null &&
        _isOfficer(user) &&
        user.societySetupPending &&
        user.societyIds.isNotEmpty;
  }

  /// Setup is finished: go on to Home, and never show it again.
  void finishSocietySetup() {
    final user = _user;
    if (user == null || !user.societySetupPending) return;
    _user = user.withSocietySetupPending(false);
    // The demo remembers it too, as the API does: the next sign-in skips setup.
    firstSignInSetup = false;
    _resetTabs();
    notifyListeners();
  }

  /// The founder welcome has finished or was skipped: continue to the signed-in
  /// role's destination (first-sign-in setup first, issue #271).
  void finishFounderWelcome() {
    if (!founderWelcomePending) return;
    founderWelcomePending = false;
    notifyListeners();
  }

  Future<void> refreshIdentity() async {
    if (isDemo || identityApi.token == null) return;
    final data = await identityApi.request('/identity/me');
    _user = AuthenticatedUser.fromJson(data as Map<String, dynamic>);
    notifyListeners();
  }

  /// Cognito in release builds (and when AUTH_PROVIDER=cognito); null for the API's local sign-in.
  static CognitoClient? _cognitoClient() {
    final settings = CognitoSettings.fromEnvironment();
    return settings == null ? null : CognitoClient(settings);
  }

  void signOut() {
    final auth = _authService;
    if (auth is ApiAuthService) {
      // Ends the Cognito or local session on the server, then forgets the tokens.
      unawaited(auth.signOut());
    }
    identityApi.token = null;
    _user = null;
    founderWelcomePending = false;
    // The saved assessments stay encrypted on the phone for this account;
    // nothing of them is kept in memory for the next person to sign in.
    assessments.forget();
    _resetTabs();
    _startNotificationSession();
    notifyListeners();
  }

  void setDemoOptions({
    bool? offline,
    bool? failLoads,
    bool? emptyTracker,
    bool? locationPermissionDenied,
    bool? emptyRecords,
    bool? failNextUpload,
    bool? firstSignInSetup,
  }) {
    if (!isDemo) return;
    this.firstSignInSetup = firstSignInSetup ?? this.firstSignInSetup;
    this.offline = offline ?? this.offline;
    this.failLoads = failLoads ?? this.failLoads;
    this.emptyTracker = emptyTracker ?? this.emptyTracker;
    this.locationPermissionDenied =
        locationPermissionDenied ?? this.locationPermissionDenied;
    this.emptyRecords = emptyRecords ?? this.emptyRecords;
    this.failNextUpload = failNextUpload ?? this.failNextUpload;
    optionsVersion++;
    notifyListeners();
  }

  /// SC-54: record a validated fictional activity in the existing tracker.
  /// No remote API is called in the current demo-only Flutter application.
  String submitActivityReport(ActivityDraft draft) {
    if (_user == null || activeRole != UserRole.societyOfficer) {
      throw StateError('Only a Society Officer can submit an activity.');
    }
    if (offline) {
      throw StateError('You are offline. Your draft has been preserved.');
    }
    if (ActivityValidators.all(draft, today: now).isNotEmpty) {
      throw StateError('Correct the activity fields before submission.');
    }
    final instant = now;
    final reference =
        'SUB-${instant.year}-${(_nextReference++).toString().padLeft(4, '0')}';
    _submissions.add(
      SocietySubmission(
        id: 'sub-activity-${instant.microsecondsSinceEpoch}-$reference',
        reference: reference,
        societyId: society.id,
        type: SubmissionType.activityReport,
        title: draft.title.trim(),
        activityReport: ActivityReportData.fromDraft(draft),
        submittedBy: _user!.displayName,
        status: SubmissionStatus.submitted,
        submittedAt: instant,
        updatedAt: instant,
        timeline: [
          TimelineEvent(
            status: SubmissionStatus.draft,
            title: 'Draft started',
            at: instant,
          ),
          TimelineEvent(
            status: SubmissionStatus.submitted,
            title: 'Submitted to District Manager',
            at: instant,
          ),
        ],
      ),
    );
    notifyListeners();
    return reference;
  }

  void saveDraft(CouncilReplacementDraft draft) {
    _draft = draft;
    notifyListeners();
  }

  void discardDraft() {
    _draft = null;
    _documents.removeWhere(
      (document) => document.status == DocumentStatus.draft,
    );
    notifyListeners();
  }

  /// Adds an uploaded file as a Draft document attached to the pending update.
  SocietyDocument addDraftDocument({
    required DocumentType type,
    required String fileName,
    required String contentType,
    required int sizeBytes,
  }) {
    final document = SocietyDocument(
      id: 'doc-draft-${_documents.length + 1}',
      societyId: society.id,
      documentType: type,
      fileName: fileName,
      contentType: contentType,
      sizeBytes: sizeBytes,
      status: DocumentStatus.draft,
      uploadedBy: _user?.displayName ?? demoOfficer.displayName,
      uploadedAt: now,
    );
    _documents.add(document);
    notifyListeners();
    return document;
  }

  void removeDocument(String id) {
    _documents.removeWhere(
      (document) =>
          document.id == id && document.status == DocumentStatus.draft,
    );
    notifyListeners();
  }

  // ----- Document library and uploads (SC-47, M13) -----

  static final _seededDocumentIds = {
    for (final document in demoDocuments) document.id,
  };

  /// Documents shown in the library, newest first. With the "no records yet"
  /// demo option, only files uploaded during this session are shown.
  List<SocietyDocument> get libraryDocuments {
    final visible = emptyRecords
        ? _documents.where((d) => !_seededDocumentIds.contains(d.id))
        : _documents;
    return visible.toList()
      ..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
  }

  /// True while uploads are attached to the officer's unsent Council update.
  bool get uploadsAttachToCouncilDraft =>
      _draft != null && councilSubmission?.isLocked != true;

  final List<FailedUpload> _failedUploads = [];

  /// Files that did not reach the library, kept so they can be retried.
  List<FailedUpload> get failedUploads => List.unmodifiable(_failedUploads);

  final Set<String> _retryingUploads = {};
  bool isRetrying(String failedUploadId) =>
      _retryingUploads.contains(failedUploadId);

  int _nextFailedUploadId = 1;

  /// Sends a chosen file through the [DocumentUploadService] and records it in
  /// the library. While a Council update is being prepared the file is attached
  /// to it as a Draft; otherwise it waits for the District Centre's review.
  ///
  /// Throws [DocumentUploadException] when the upload fails. The file is then
  /// kept in [failedUploads] so the officer can retry it.
  Future<SocietyDocument> uploadDocument({
    required DocumentType type,
    required String fileName,
    required String contentType,
    required int sizeBytes,
  }) async {
    final DocumentUploadReceipt receipt;
    try {
      receipt = await _uploadService.upload(
        DocumentUploadRequest(
          societyId: society.id,
          documentType: type,
          fileName: fileName,
          contentType: contentType,
          sizeBytes: sizeBytes,
        ),
      );
    } on DocumentUploadException catch (error) {
      _recordFailedUpload(
        type: type,
        fileName: fileName,
        contentType: contentType,
        sizeBytes: sizeBytes,
        reason: error.message,
      );
      rethrow;
    }
    _failedUploads.removeWhere(
      (failed) => failed.fileName == fileName && failed.documentType == type,
    );
    final document = SocietyDocument(
      id: receipt.documentId,
      societyId: society.id,
      documentType: type,
      fileName: fileName,
      contentType: contentType,
      sizeBytes: sizeBytes,
      status: uploadsAttachToCouncilDraft
          ? DocumentStatus.draft
          : DocumentStatus.submitted,
      uploadedBy: _user?.displayName ?? demoOfficer.displayName,
      uploadedAt: receipt.receivedAt,
    );
    _documents.add(document);
    notifyListeners();
    return document;
  }

  /// Tries a failed upload again from the library.
  Future<SocietyDocument> retryFailedUpload(String id) async {
    final failed = _failedUploads.firstWhere((upload) => upload.id == id);
    _retryingUploads.add(id);
    notifyListeners();
    try {
      await Future<void>.delayed(loadDelay);
      return await uploadDocument(
        type: failed.documentType,
        fileName: failed.fileName,
        contentType: failed.contentType,
        sizeBytes: failed.sizeBytes,
      );
    } finally {
      _retryingUploads.remove(id);
      notifyListeners();
    }
  }

  void removeFailedUpload(String id) {
    _failedUploads.removeWhere((upload) => upload.id == id);
    notifyListeners();
  }

  void _recordFailedUpload({
    required DocumentType type,
    required String fileName,
    required String contentType,
    required int sizeBytes,
    required String reason,
  }) {
    final index = _failedUploads.indexWhere(
      (failed) => failed.fileName == fileName && failed.documentType == type,
    );
    final upload = FailedUpload(
      id: index < 0
          ? 'upload-failed-${_nextFailedUploadId++}'
          : _failedUploads[index].id,
      documentType: type,
      fileName: fileName,
      contentType: contentType,
      sizeBytes: sizeBytes,
      reason: reason,
      failedAt: now,
    );
    if (index < 0) {
      _failedUploads.add(upload);
    } else {
      _failedUploads[index] = upload;
    }
    notifyListeners();
  }

  // ----- Annual audit (SC-47, M12) -----

  /// The latest audit report uploaded for the current financial year.
  SocietyDocument? get currentAuditReport {
    final reports =
        _documents
            .where(
              (document) =>
                  document.documentType == DocumentType.auditReport &&
                  document.uploadedAt.isAfter(demoAuditYearEnd),
            )
            .toList()
          ..sort((a, b) => b.uploadedAt.compareTo(a.uploadedAt));
    return reports.firstOrNull;
  }

  /// FY 2025/26 audit. The report steps follow the document library, so
  /// uploading the audit report completes them.
  AnnualAudit get currentAudit {
    final report = currentAuditReport;
    final today = DateTime(now.year, now.month, now.day);
    final pastDue = today.isAfter(demoAuditDueOn);
    final reviewStatus = switch (report?.status) {
      null || DocumentStatus.draft => AuditItemStatus.notStarted,
      DocumentStatus.submitted => AuditItemStatus.inProgress,
      DocumentStatus.approved => AuditItemStatus.complete,
      DocumentStatus.rejected => AuditItemStatus.overdue,
    };
    return AnnualAudit(
      id: 'audit-fy-2025-26',
      financialYear: 'FY 2025/26',
      dueOn: demoAuditDueOn,
      reportDocumentId: report?.id,
      status: switch (report?.status) {
        DocumentStatus.approved => AuditStatus.approved,
        DocumentStatus.submitted => AuditStatus.underReview,
        _ => pastDue ? AuditStatus.overdue : AuditStatus.due,
      },
      items: [
        ...demoAuditCompletedSteps,
        AuditChecklistItem(
          id: 'audit-2026-signed',
          title: 'Audit report signed by the auditor',
          description: report == null
              ? 'Waiting for the auditor to sign the report'
              : 'Signed copy received',
          status: report == null
              ? AuditItemStatus.inProgress
              : AuditItemStatus.complete,
          completedOn: report?.uploadedAt,
        ),
        AuditChecklistItem(
          id: 'audit-2026-uploaded',
          title: 'Audit report uploaded',
          description: report == null
              ? 'Due ${formatDate(demoAuditDueOn)}'
              : report.fileName,
          status: report != null
              ? AuditItemStatus.complete
              : pastDue
              ? AuditItemStatus.overdue
              : AuditItemStatus.notStarted,
          completedOn: report?.uploadedAt,
          dueOn: demoAuditDueOn,
        ),
        AuditChecklistItem(
          id: 'audit-2026-district',
          title: 'Checked by the District Centre',
          description: switch (reviewStatus) {
            AuditItemStatus.complete => 'Approved by $demoReviewerOffice',
            AuditItemStatus.inProgress => 'With $demoReviewerOffice for review',
            AuditItemStatus.overdue => 'Returned. Upload a corrected report',
            AuditItemStatus.notStarted =>
              report == null
                  ? 'Starts after the report is uploaded'
                  : 'Sent with your Council update',
          },
          status: reviewStatus,
        ),
      ],
    );
  }

  /// Audits for the audit screen, newest first.
  List<AnnualAudit> get audits =>
      emptyRecords ? const [] : [currentAudit, demoPreviousAudit];

  // ----- Notifications (SC-47, M16) -----

  // Demonstration mode starts with fictional notifications; otherwise they
  // are the signed-in user's own, loaded from the API (V5 M16).
  late final List<AppNotification> _notifications = isDemo
      ? demoNotifications(now)
      : <AppNotification>[];

  /// Set when the last API load failed; the screen offers to try again.
  String? notificationsError;

  /// All of the user's unread notifications, from the API. The list holds only
  /// the newest page, so it can have fewer than this.
  int? _serverUnreadCount;
  Future<void>? _notificationsLoading;

  /// Increases whenever the signed-in session changes. A request remembers the
  /// session it started in, and its result counts only while that is current.
  int _notificationSession = 0;

  /// Forgets the last session's notifications and abandons any load in progress,
  /// so the next account can neither see its results nor share its request.
  void _startNotificationSession() {
    _notificationSession++;
    _notificationsLoading = null;
    if (isDemo) return;
    _notifications.clear();
    _serverUnreadCount = null;
    notificationsError = null;
    notificationFilter = null;
  }

  /// Loads the signed-in user's notifications from the API (not in demo mode).
  /// Calls made in the same session while one is in progress share it.
  /// Issue #277: the topic filter, as on the dashboard's Alerts page (one of
  /// [notificationFilters], or null for all). The unread count is always
  /// for everything.
  String? notificationFilter;
  static const notificationFilters = [
    'grades',
    'incidents',
    'access',
    'records',
    'activities',
  ];

  Future<void> setNotificationFilter(String? filter) {
    if (filter == notificationFilter) return Future.value();
    notificationFilter = filter;
    _notificationsLoading = null;
    notifyListeners();
    return loadNotifications();
  }

  Future<void> loadNotifications() {
    final session = _notificationSession;
    return _notificationsLoading ??= _loadNotifications(session)
        .whenComplete(() {
          if (session == _notificationSession) _notificationsLoading = null;
        });
  }

  Future<void> _loadNotifications(int session) async {
    if (isDemo) return;
    List<AppNotification>? loaded;
    int? unreadCount;
    final filter = notificationFilter;
    try {
      final data = await identityApi.request(
        '/notifications?pageSize=50${filter == null ? '' : '&filter=$filter'}',
      );
      loaded = [
        for (final row in (data['data'] as List).cast<Map<String, dynamic>>())
          AppNotification.fromApi(row),
      ];
      unreadCount = (data['meta']?['unreadCount'] as num?)?.toInt();
    } catch (_) {
      loaded = null;
    }
    // The account changed while this was on its way: neither its notifications
    // nor its failure belong to whoever is signed in now.
    if (session != _notificationSession) return;
    // The same for a filter the person has since changed: neither its list
    // nor its failure may replace what the current filter shows.
    if (filter != notificationFilter) return;
    if (loaded == null) {
      notificationsError = 'We couldn’t load your notifications. Check the connection and try again.';
    } else {
      _notifications
        ..clear()
        ..addAll(loaded);
      _serverUnreadCount = unreadCount;
      notificationsError = null;
    }
    notifyListeners();
  }

  /// Notifications, newest first.
  List<AppNotification> get notifications {
    if (emptyRecords) return const [];
    return _notifications.toList()
      ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
  }

  int get unreadNotificationCount =>
      _serverUnreadCount ??
      notifications.where((notification) => !notification.read).length;

  void markNotificationRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index < 0 || _notifications[index].read) return;
    _notifications[index] = _notifications[index].markedRead();
    final total = _serverUnreadCount;
    if (total != null && total > 0) _serverUnreadCount = total - 1;
    notifyListeners();
    if (!isDemo) {
      identityApi
          .request('/notifications/$id/read', method: 'POST')
          .catchError((_) => null);
    }
  }

  void markAllNotificationsRead() {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].markedRead();
    }
    if (_serverUnreadCount != null) _serverUnreadCount = 0;
    notifyListeners();
    if (!isDemo) {
      identityApi
          .request('/notifications/read-all', method: 'POST')
          .catchError((_) => null);
    }
  }

  void _notify({
    required NotificationKind kind,
    required String title,
    required String message,
    String? submissionId,
  }) {
    _notifications.add(
      AppNotification(
        id: 'note-${_notifications.length + 1}',
        kind: kind,
        title: title,
        message: message,
        receivedAt: now,
        target: submissionId == null
            ? NotificationTarget.none
            : NotificationTarget.submission,
        targetId: submissionId,
      ),
    );
  }

  /// The changes the District Manager will see for the current draft.
  /// Only fields whose value differs from the approved record are included.
  List<SubmissionChange> draftChanges() {
    final draft = _draft;
    if (draft == null) return const [];
    final outgoing = memberById(draft.memberId);
    final role = outgoing?.position ?? 'Council member';
    final startDate = formatDate(draft.startDate);
    final previousStart = outgoing?.appointedOn == null
        ? null
        : formatDate(outgoing!.appointedOn!);
    return [
      SubmissionChange(
        field: '${draft.memberId}.fullName',
        label: '$role name',
        previousValue: outgoing?.fullName,
        proposedValue: draft.fullName,
      ),
      if (Validators.normalisePhone(draft.phone) !=
          Validators.normalisePhone(outgoing?.phone ?? ''))
        SubmissionChange(
          field: '${draft.memberId}.phone',
          label: '$role phone',
          previousValue: outgoing?.phone,
          proposedValue: draft.phone,
        ),
      if (draft.seatType != outgoing?.seatType)
        SubmissionChange(
          field: '${draft.memberId}.seatType',
          label: 'Seat type',
          previousValue: outgoing?.seatType.label,
          proposedValue: draft.seatType.label,
        ),
      if (draft.age != null && draft.age != outgoing?.age)
        SubmissionChange(
          field: '${draft.memberId}.age',
          label: 'Age',
          previousValue: outgoing?.age?.toString(),
          proposedValue: draft.age.toString(),
        ),
      if (startDate != previousStart)
        SubmissionChange(
          field: '${draft.memberId}.appointedOn',
          label: '$role start date',
          previousValue: previousStart,
          proposedValue: startDate,
        ),
    ];
  }

  // ----- Society profile editing (SC-25 M04) -----

  /// Fictional coordinates returned by "Use my location" in the demo.
  static const demoDeviceLocation = GeoLocation(
    latitude: 7.4675,
    longitude: 80.0419,
  );

  ProfileEditDraft? _profileDraft;
  ProfileEditDraft? get profileDraft => _profileDraft;

  ProfileValues get approvedProfile => ProfileValues.fromSociety(_society);

  /// True when the saved profile draft was started from an older record version.
  bool get profileDraftOutdated =>
      _profileDraft != null && _profileDraft!.baseVersion != recordVersion;

  /// The profile update waiting for review, if any.
  SocietySubmission? get pendingProfileSubmission {
    for (final submission in _submissions.reversed) {
      if (submission.type == SubmissionType.profileUpdate &&
          submission.isLocked) {
        return submission;
      }
    }
    return null;
  }

  /// Saves the edits as a draft on the phone. Throws [ConflictingUpdateException]
  /// when [baseVersion] is older than the approved record, so an outdated draft
  /// can never silently replace newer data.
  void saveProfileDraft({
    required ProfileValues values,
    required ProfileValues base,
    required int baseVersion,
    required LocationSource locationSource,
  }) {
    if (baseVersion != recordVersion) throw const ConflictingUpdateException();
    _profileDraft = ProfileEditDraft(
      values: values,
      base: base,
      baseVersion: baseVersion,
      locationSource: locationSource,
      savedAt: now,
    );
    notifyListeners();
  }

  void discardProfileDraft() {
    _profileDraft = null;
    notifyListeners();
  }

  /// Rebases [values] (started from [base]) onto the latest approved record.
  /// Fields the officer did not change take the newer approved value; fields the
  /// officer changed keep the officer's value. Returns the rebased values and the
  /// fields that were changed both by the officer and in the newer record.
  ({ProfileValues values, List<String> bothChanged}) rebaseProfile(
    ProfileValues values,
    ProfileValues base,
  ) {
    final latest = approvedProfile;
    final officerChanged = values.changedFieldsComparedTo(base).toSet();
    final recordChanged = latest.changedFieldsComparedTo(base).toSet();
    final rebased = ProfileValues(
      addressLine: officerChanged.contains(ProfileField.address)
          ? values.addressLine
          : latest.addressLine,
      village: officerChanged.contains(ProfileField.village)
          ? values.village
          : latest.village,
      phone: officerChanged.contains(ProfileField.phone)
          ? values.phone
          : latest.phone,
      email: officerChanged.contains(ProfileField.email)
          ? values.email
          : latest.email,
      location: officerChanged.contains(ProfileField.location)
          ? values.location
          : latest.location,
    );
    return (
      values: rebased,
      bothChanged: officerChanged.intersection(recordChanged).toList(),
    );
  }

  /// "Reload Record" for a saved draft: keeps the officer's edits on top of the
  /// newer approved record. Returns fields that need the officer's attention.
  List<String> reloadProfileDraft() {
    final draft = _profileDraft;
    if (draft == null) return const [];
    final result = rebaseProfile(draft.values, draft.base);
    _profileDraft = ProfileEditDraft(
      values: result.values,
      base: approvedProfile,
      baseVersion: recordVersion,
      locationSource: draft.locationSource,
      savedAt: now,
    );
    notifyListeners();
    return result.bothChanged;
  }

  /// Fields that differ between the draft and the approved record.
  List<SubmissionChange> profileDraftChanges() {
    final draft = _profileDraft;
    if (draft == null) return const [];
    final approved = approvedProfile;
    return [
      for (final field in draft.values.changedFieldsComparedTo(approved))
        SubmissionChange(
          field: 'society.${field.toLowerCase().replaceAll(' ', '_')}',
          label: field,
          previousValue: approved.valueOf(field),
          proposedValue: draft.values.valueOf(field) ?? '',
        ),
    ];
  }

  /// Sends the profile draft to the District Manager. The approved record is not
  /// changed until the update is approved.
  Future<SocietySubmission> submitProfileUpdate() async {
    final draft = _profileDraft;
    if (draft == null) throw StateError('There is no profile draft to submit.');
    if (draft.baseVersion != recordVersion) {
      throw const ConflictingUpdateException();
    }
    await Future<void>.delayed(loadDelay);
    if (offline) throw const OfflineException();
    final submittedAt = now;
    final reference =
        'SUB-2026-${(_nextReference++).toString().padLeft(4, '0')}';
    final submission = SocietySubmission(
      id: 'sub-profile-$reference',
      reference: reference,
      societyId: society.id,
      type: SubmissionType.profileUpdate,
      title: 'Society profile update',
      submittedBy: _user?.displayName ?? demoOfficer.displayName,
      status: SubmissionStatus.submitted,
      changes: profileDraftChanges(),
      submittedAt: submittedAt,
      updatedAt: submittedAt,
      timeline: [
        TimelineEvent(
          status: SubmissionStatus.draft,
          title: 'Draft started',
          at: draft.savedAt,
        ),
        TimelineEvent(
          status: SubmissionStatus.submitted,
          title: 'Submitted to District Manager',
          at: submittedAt,
          detail: 'Awaiting review by the $demoReviewerOffice',
        ),
      ],
    );
    _submissions.add(submission);
    _profileDraft = null;
    notifyListeners();
    return submission;
  }

  /// Demo: the District Centre saves a newer version of the society record
  /// (here, a corrected society phone number) while the officer has a draft open.
  void demoNewerRecord() {
    if (!isDemo) return;
    final nextPhone = recordVersion.isOdd
        ? '+94 00 000 0011'
        : '+94 00 000 0012';
    _society = _society.copyWith(
      contacts: [
        for (final contact in _society.contacts)
          contact.label == 'Society phone'
              ? SocietyContact(
                  id: contact.id,
                  label: contact.label,
                  phone: nextPhone,
                  isPrimary: contact.isPrimary,
                )
              : contact,
      ],
      updatedAt: now,
    );
    recordVersion++;
    recordUpdatedAt = now;
    recordUpdatedBy = demoReviewerName;
    optionsVersion++;
    notifyListeners();
  }

  /// Sends the draft to the District Manager. Throws [OfflineException] when offline;
  /// the draft is kept on the phone in that case.
  Future<SocietySubmission> submitCouncilUpdate() async {
    if (_draft == null) throw StateError('There is no draft to submit.');
    await Future<void>.delayed(loadDelay);
    if (offline) throw const OfflineException();
    final submittedAt = now;
    final reference =
        'SUB-2026-${(_nextReference++).toString().padLeft(4, '0')}';
    final attached = [
      for (final document in draftDocuments)
        SocietyDocument(
          id: document.id,
          societyId: document.societyId,
          documentType: document.documentType,
          fileName: document.fileName,
          contentType: document.contentType,
          sizeBytes: document.sizeBytes,
          status: DocumentStatus.submitted,
          uploadedBy: document.uploadedBy,
          uploadedAt: document.uploadedAt,
          submissionReference: reference,
        ),
    ];
    final submission = SocietySubmission(
      id: 'sub-council-$reference',
      reference: reference,
      societyId: society.id,
      type: SubmissionType.councilUpdate,
      title: 'Council update',
      submittedBy: _user?.displayName ?? demoOfficer.displayName,
      status: SubmissionStatus.submitted,
      changes: draftChanges(),
      documents: attached,
      submittedAt: submittedAt,
      updatedAt: submittedAt,
      timeline: [
        TimelineEvent(
          status: SubmissionStatus.draft,
          title: 'Draft started',
          at: submittedAt,
        ),
        TimelineEvent(
          status: SubmissionStatus.submitted,
          title: 'Submitted to District Manager',
          at: submittedAt,
          detail: 'Awaiting review by the $demoReviewerOffice',
        ),
      ],
    );
    _documents
      ..removeWhere((document) => document.status == DocumentStatus.draft)
      ..addAll(attached);
    _submissions.add(submission);
    notifyListeners();
    return submission;
  }

  // ----- Demonstration of the District Manager's side (reviews happen on the web dashboard) -----

  void demoStartReview(String id) {
    _update(
      id,
      (submission) => submission.copyWith(
        status: SubmissionStatus.underReview,
        reviewStartedAt: now,
        reviewerDisplayName: demoReviewerName,
        updatedAt: now,
        timeline: [
          ...submission.timeline,
          TimelineEvent(
            status: SubmissionStatus.underReview,
            title: 'Under Review',
            at: now,
            actor: demoReviewerName,
          ),
        ],
      ),
    );
  }

  /// Returns the start-date field, as in the AGM demo script.
  void demoRequestChanges(String id) {
    const comment = 'Start date must match the AGM minutes (28 Sep 2026).';
    _notify(
      kind: NotificationKind.returned,
      title:
          '${submissionById(id)?.title ?? 'Update'} returned · 1 field to fix',
      message: '$demoReviewerName: $comment',
      submissionId: id,
    );
    _update(id, (submission) {
      // The demo script returns the start date; fall back to the first change.
      final field =
          submission.changes
              .where((change) => change.field.endsWith('.appointedOn'))
              .firstOrNull
              ?.field ??
          submission.changes.first.field;
      return submission.copyWith(
        status: SubmissionStatus.changesRequested,
        correctionStatus: CorrectionStatus.required,
        updatedAt: now,
        changes: [
          for (final change in submission.changes)
            change.field == field
                ? change.copyWith(correctionStatus: CorrectionStatus.required)
                : change,
        ],
        reviews: [
          ...submission.reviews,
          ReviewRecord(
            id: 'rev-${submission.reviews.length + 1}',
            reviewerUserId: 'user-demo-dm',
            reviewerDisplayName: demoReviewerName,
            decision: ReviewDecision.changesRequested,
            comment: comment,
            field: field,
            decidedAt: now,
          ),
        ],
        timeline: [
          ...submission.timeline,
          TimelineEvent(
            status: SubmissionStatus.changesRequested,
            title: 'Changes Requested',
            at: now,
            actor: demoReviewerName,
            detail: 'Treasurer start date: $comment',
          ),
        ],
      );
    });
  }

  void demoApprove(String id) {
    const comment = 'Council update approved. Thank you.';
    final submission = submissionById(id);
    if (submission == null) return;
    _notify(
      kind: NotificationKind.approved,
      title: '${submission.title} approved',
      message: '$demoReviewerName: $comment',
      submissionId: id,
    );
    _update(
      id,
      (submission) => submission.copyWith(
        status: SubmissionStatus.approved,
        updatedAt: now,
        reviews: [
          ...submission.reviews,
          ReviewRecord(
            id: 'rev-${submission.reviews.length + 1}',
            reviewerUserId: 'user-demo-dm',
            reviewerDisplayName: demoReviewerName,
            decision: ReviewDecision.approved,
            comment: comment,
            decidedAt: now,
          ),
        ],
        timeline: [
          ...submission.timeline,
          TimelineEvent(
            status: SubmissionStatus.approved,
            title: 'Approved',
            at: now,
            actor: demoReviewerName,
            detail: comment,
          ),
        ],
      ),
    );
    _applyApprovedReplacement();
  }

  // ----- Officer's correction loop -----

  void correctField(String id, String field, String value) {
    _update(
      id,
      (submission) => submission.copyWith(
        updatedAt: now,
        changes: [
          for (final change in submission.changes)
            change.field == field
                ? change.copyWith(
                    correctionStatus: CorrectionStatus.corrected,
                    correctedValue: value,
                  )
                : change,
        ],
      ),
    );
  }

  Future<void> resubmit(String id) async {
    await Future<void>.delayed(loadDelay);
    if (offline) throw const OfflineException();
    _update(
      id,
      (submission) => submission.copyWith(
        status: SubmissionStatus.resubmitted,
        correctionStatus: CorrectionStatus.corrected,
        updatedAt: now,
        timeline: [
          ...submission.timeline,
          TimelineEvent(
            status: SubmissionStatus.resubmitted,
            title: 'Resubmitted',
            at: now,
            detail:
                'Corrected: ${submission.changes.where((c) => c.correctionStatus == CorrectionStatus.required || c.correctedValue != null).map((c) => '${c.label} ${c.previousValue ?? ''} → ${c.currentValue}').join(', ')}',
          ),
        ],
      ),
    );
  }

  void _applyApprovedReplacement() {
    final draft = _draft;
    if (draft == null) return;
    final index = _council.indexWhere((member) => member.id == draft.memberId);
    if (index < 0) return;
    final outgoing = _council[index];
    final submission = councilSubmission;
    final startChange = submission?.changes.where(
      (change) => change.field.endsWith('.appointedOn'),
    );
    final correctedStart = startChange != null && startChange.isNotEmpty
        ? startChange.first.correctedValue
        : null;
    final startDate = correctedStart != null
        ? _parseDisplayDate(correctedStart) ?? draft.startDate
        : draft.startDate;
    _councilHistory.add(
      CommitteeMember(
        id: outgoing.id,
        fullName: outgoing.fullName,
        position: outgoing.position,
        seatType: outgoing.seatType,
        phone: outgoing.phone,
        email: outgoing.email,
        appointedOn: outgoing.appointedOn,
        endedOn: startDate,
        isActive: false,
      ),
    );
    _council[index] = CommitteeMember(
      id: '${outgoing.id}-new',
      fullName: draft.fullName,
      position: outgoing.position,
      seatType: draft.seatType,
      phone: draft.phone,
      age: draft.age,
      appointedOn: startDate,
      isActive: true,
      isPrimaryContact: outgoing.isPrimaryContact,
    );
    _draft = null;
  }

  void _update(
    String id,
    SocietySubmission Function(SocietySubmission) change,
  ) {
    final index = _submissions.indexWhere((submission) => submission.id == id);
    if (index < 0) return;
    _submissions[index] = change(_submissions[index]);
    notifyListeners();
  }

  static DateTime? _parseDisplayDate(String value) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final parts = value.split(' ');
    if (parts.length != 3) return null;
    final day = int.tryParse(parts[0]);
    final month = months.indexOf(parts[1]) + 1;
    final year = int.tryParse(parts[2]);
    if (day == null || month == 0 || year == null) return null;
    return DateTime(year, month, day);
  }
}

/// Makes the [DemoStore] available to every screen.
class DemoScope extends InheritedNotifier<DemoStore> {
  const DemoScope({super.key, required DemoStore store, required super.child})
    : super(notifier: store);

  static DemoStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<DemoScope>();
    assert(scope != null, 'DemoScope not found above this widget.');
    return scope!.notifier!;
  }

  /// Reads the store without rebuilding when it changes (for callbacks).
  static DemoStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<DemoScope>();
    assert(scope != null, 'DemoScope not found above this widget.');
    return scope!.notifier!;
  }
}
