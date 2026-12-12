import '../auth/api_auth_service.dart';
import '../auth/auth_service.dart';
import '../models/app_language.dart';
import '../models/user.dart';

typedef Json = Map<String, dynamic>;

/// Reply languages supported by SarvoAI. Requests that omit `language` default
/// to English (`en`) on the API so older clients keep working unchanged.
enum SarvoAiLanguage { english, sinhala }

extension SarvoAiLanguageDetails on SarvoAiLanguage {
  String get code => switch (this) {
    SarvoAiLanguage.english => 'en',
    SarvoAiLanguage.sinhala => 'si',
  };

  String get label => switch (this) {
    SarvoAiLanguage.english => 'English',
    SarvoAiLanguage.sinhala => 'සිංහල',
  };
}

/// Defaults SarvoAI replies to the app's current language when supported.
SarvoAiLanguage defaultSarvoAiLanguage(AppLanguage appLanguage) =>
    appLanguage == AppLanguage.sinhala
    ? SarvoAiLanguage.sinhala
    : SarvoAiLanguage.english;

/// SarvoAI answer kinds from the API (PR #74, `packages/api-contracts`).
enum AnswerKind { answer, clarify, noMatch, incomplete, unsupported }

AnswerKind _kind(String value) => switch (value) {
  'CLARIFY' => AnswerKind.clarify,
  'NO_MATCH' => AnswerKind.noMatch,
  'INCOMPLETE' => AnswerKind.incomplete,
  'UNSUPPORTED' => AnswerKind.unsupported,
  _ => AnswerKind.answer,
};

class AnswerScope {
  const AnswerScope({
    this.financialYears = const [],
    this.district,
    this.currency,
    this.included,
    this.excluded,
    this.excludedReason,
  });

  factory AnswerScope.fromJson(Json json) => AnswerScope(
    financialYears: [
      for (final year in (json['financialYears'] as List?) ?? const [])
        year as String,
    ],
    district: json['district'] as String?,
    currency: json['currency'] as String?,
    included: (json['societiesIncluded'] as num?)?.toInt(),
    excluded: (json['societiesExcluded'] as num?)?.toInt(),
    excludedReason: json['excludedReason'] as String?,
  );

  final List<String> financialYears;
  final String? district;
  final String? currency;
  final int? included;
  final int? excluded;
  final String? excludedReason;
}

class AnswerTable {
  const AnswerTable(this.columns, this.rows, this.totalRows);

  factory AnswerTable.fromJson(Json json) => AnswerTable(
    [for (final column in json['columns'] as List) column as String],
    [
      for (final row in json['rows'] as List)
        [for (final cell in row as List) cell as Object?],
    ],
    (json['totalRows'] as num).toInt(),
  );

  final List<String> columns;
  final List<List<Object?>> rows;
  final int totalRows;
}

/// One SarvoAI answer. Figures, the table and the sources come from the
/// records the API read, never from the model's own words.
class SarvoAiAnswer {
  const SarvoAiAnswer({
    required this.kind,
    required this.summary,
    this.options = const [],
    this.scope,
    this.table,
    this.recordsUsed = const [],
    this.calculation,
    required this.dataAsOf,
    this.sample = false,
  });

  factory SarvoAiAnswer.fromJson(Json json) {
    final details = (json['details'] as Json?) ?? const {};
    return SarvoAiAnswer(
      kind: _kind(json['kind'] as String),
      summary: json['summary'] as String,
      options: [
        for (final option in (json['options'] as List?) ?? const [])
          option as String,
      ],
      scope: json['scope'] == null
          ? null
          : AnswerScope.fromJson(json['scope'] as Json),
      table: json['table'] == null
          ? null
          : AnswerTable.fromJson(json['table'] as Json),
      recordsUsed: [
        for (final record in (details['recordsUsed'] as List?) ?? const [])
          record as String,
      ],
      calculation: details['calculation'] as String?,
      dataAsOf: DateTime.parse(json['dataAsOf'] as String),
    );
  }

  final AnswerKind kind;
  final String summary;
  final List<String> options;
  final AnswerScope? scope;
  final AnswerTable? table;
  final List<String> recordsUsed;
  final String? calculation;
  final DateTime dataAsOf;

  /// Demonstration mode only: the answer is fictional sample data.
  final bool sample;
}

/// A refused or failed question. [status] is the HTTP status (0 offline).
class SarvoAiException implements Exception {
  const SarvoAiException(this.message, {this.status = 0});

  final String message;
  final int status;

  @override
  String toString() => message;
}

/// SarvoAI on the phone (M80–M89). The API allows HQ only and answers only
/// from society profiles, Exco lists, yearly total profit and expenses, and
/// which yearly figures were submitted.
abstract interface class SarvoAiApi {
  Future<SarvoAiAnswer> ask(
    String question, {
    List<({String role, String text})> history,
    String? language,
  });
}

class HttpSarvoAiApi implements SarvoAiApi {
  HttpSarvoAiApi(this.api);

  final IdentityApi api;

  @override
  Future<SarvoAiAnswer> ask(
    String question, {
    List<({String role, String text})> history = const [],
    String? language,
  }) async {
    try {
      final data = await api.request(
        '/assistant/questions',
        method: 'POST',
        body: {
          'question': question,
          'history': [
            for (final turn
                in history.length > 10
                    ? history.sublist(history.length - 10)
                    : history)
              {'role': turn.role, 'text': turn.text},
          ],
          'language': ?language,
        },
      );
      return SarvoAiAnswer.fromJson(data as Json);
    } on IdentityError catch (error) {
      throw SarvoAiException(error.message, status: error.status);
    } on AuthNetworkException {
      throw const SarvoAiException(
        'The server did not answer. Check your connection and try again.',
      );
    } on AuthServiceException {
      throw const SarvoAiException(
        'SarvoAI isn’t available right now.',
        status: 503,
      );
    }
  }
}

/// Demonstration mode only: fictional answers to the V5 example questions,
/// labelled "sample data" on screen. Like the server, it refuses every role
/// but HQ.
class DemoSarvoAiApi implements SarvoAiApi {
  DemoSarvoAiApi({
    required this.user,
    this.delay = const Duration(milliseconds: 600),
  });

  final AuthenticatedUser? Function() user;
  final Duration delay;

  @override
  Future<SarvoAiAnswer> ask(
    String question, {
    List<({String role, String text})> history = const [],
    String? language,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (user()?.roles.contains(UserRole.hqAdmin) != true) {
      throw const SarvoAiException('SarvoAI is for HQ only', status: 403);
    }
    return demoSarvoAiAnswer(
      question,
      earlier: history.map((turn) => turn.text).join(' '),
      language: language ?? 'en',
    );
  }
}

SarvoAiAnswer demoSarvoAiAnswer(
  String question, {
  String earlier = '',
  String language = 'en',
}) {
  final q = question.toLowerCase();
  final prev = earlier.toLowerCase();
  final si = language == 'si';
  final now = DateTime.now();
  const kurunegala = AnswerScope(
    financialYears: ['FY 2025/26'],
    district: 'Kurunegala',
    currency: 'LKR',
    included: 88,
    excluded: 10,
    excludedReason: 'figures not added',
  );
  const profits = [
    ['Pahala Kosgama SSS', 'Kuliyapitiya East DS', 612400],
    ['Giriulla SSS', 'Narammala DS', 544900],
    ['Nikaweratiya SSS', 'Nikaweratiya DS', 498250],
    ['Wariyapola North SSS', 'Wariyapola DS', 471800],
    ['Maho Ihala SSS', 'Maho DS', 455100],
  ];
  if (RegExp(r'share capital|savings|loan|asset|cash|bank|කොටස්|ඉතුරුම්|ණය')
      .hasMatch(q)) {
    return SarvoAiAnswer(
      kind: AnswerKind.unsupported,
      summary: si
          ? 'Sarvodaya Connect හි සටහන් වන්නේ වාර්ෂික මුළු ලාභය සහ මුළු වියදම් පමණි. කොටස් ප්‍රාග්ධනය, ඉතුරුම්, ණය, වත්කම් හෝ මුදල් ශේෂ සටහන් නොවන බැවින් පිළිතුරු දිය නොහැක.'
          : 'Only yearly total profit and total expenses are recorded. Share capital, savings, loans, assets and cash are not, so there is nothing to answer from.',
      options: si
          ? const ['FY 2025/26 Kurunegala සාමාන්‍ය ලාභය']
          : const ['Average profit in Kurunegala'],
      dataAsOf: now,
      sample: true,
    );
  }
  if (RegExp(r'incident|emergency|disaster|flood|landslide|ආපදා|හදිසි|සිදුවීම්')
      .hasMatch(q)) {
    return SarvoAiAnswer(
      kind: AnswerKind.unsupported,
      summary: si
          ? 'හදිසි ආපදා හෝ සිදුවීම් (incidents) වාර්තා පරීක්ෂා කිරීමට දැනට SarvoAI හට ප්‍රවේශය නොමැත. සමිති තොරතුරු, විධායක කමිටුව, වාර්ෂික ලාභ/වියදම් හෝ අනුමත ක්‍රියාකාරකම් ගැන අසන්න.'
          : 'SarvoAI does not currently have access to emergency or incident reports. Ask about societies, Exco, yearly profit and expenses, or approved activities.',
      options: si
          ? const ['Pahala Kosgama SSS සභාපති කවුද?']
          : const ['Who is the president of Pahala Kosgama SSS?'],
      dataAsOf: now,
      sample: true,
    );
  }
  if (RegExp(r'\bbest\b|හොඳම').hasMatch(q)) {
    return SarvoAiAnswer(
      kind: AnswerKind.clarify,
      summary: si
          ? '“හොඳම” යන්නෙන් ඔබ අදහස් කරන්නේ කුමක්ද? එකක් තෝරන්න, නැතහොත් මූල්‍ය වර්ෂය සහ දිස්ත්‍රික්කය එකතු කරන්න.'
          : 'What do you mean by “best”? Pick one, or add a year and a district.',
      options: si
          ? const [
              'FY 2025/26 වැඩිම ලාභය',
              'A ශ්‍රේණියේ සමිති',
              'වසර පහක් LKR 100,000ට වැඩි',
            ]
          : const [
              'Highest profit FY 2025/26',
              'Class A societies',
              'Above LKR 100,000 for five years',
            ],
      dataAsOf: now,
      sample: true,
    );
  }
  if (RegExp(r'activit|ක්‍රියාකාරකම්|වැඩසටහන්').hasMatch(q)) {
    return SarvoAiAnswer(
      kind: AnswerKind.answer,
      summary: si
          ? 'Pahala Kosgama SSS (S-104233) හි මෑත අනුමත ක්‍රියාකාරකම් 2ක් ඇත: Shramadana Road Clearing (2026-01) සහ Youth Leadership Workshop (2025-10).'
          : 'Pahala Kosgama SSS (S-104233) has 2 recent approved activities: Shramadana Road Clearing (2026-01) and Youth Leadership Workshop (2025-10).',
      table: const AnswerTable(
        ['Society', 'Activity', 'Plan Date'],
        [
          [
            'Pahala Kosgama SSS (S-104233)',
            'Shramadana Road Clearing',
            '2026-01',
          ],
          [
            'Pahala Kosgama SSS (S-104233)',
            'Youth Leadership Workshop',
            '2025-10',
          ],
        ],
        2,
      ),
      recordsUsed: const [
        'Society S-104233: recent approved work-plan activities',
      ],
      calculation: 'Most recently updated approved activities; approval does not establish completion.',
      dataAsOf: now,
      sample: true,
    );
  }
  // The example questions in every interface language (issue #108).
  if (q.contains('president') || q.contains('සභාපති') || q.contains('தலைவர்')) {
    return SarvoAiAnswer(
      kind: AnswerKind.answer,
      summary: si
          ? 'Pahala Kosgama SSS (S-104233) හි වත්මන් සභාපතිවරයා A. Jayasekara වේ (පත් කළ දිනය: 14 Jun 2026).'
          : 'The president of Pahala Kosgama SSS is A. Jayasekara.',
      table: const AnswerTable(
        ['Society', 'Position', 'Name', 'Appointed'],
        [
          ['Pahala Kosgama SSS', 'President', 'A. Jayasekara', '14 Jun 2026'],
        ],
        1,
      ),
      recordsUsed: const ['Exco list · Pahala Kosgama SSS (S-104233)'],
      calculation: 'Direct lookup of the President on the current Exco. Phone, address and NIC are not shown.',
      dataAsOf: now,
      sample: true,
    );
  }
  if (q.contains('mannar') || q.contains('මන්නාරම')) {
    return SarvoAiAnswer(
      kind: AnswerKind.noMatch,
      summary: si
          ? 'FY 2025/26 සංඛ්‍යාලේඛන ලබා දුන් Mannar දිස්ත්‍රික්කයේ සමිති 15න් කිසිවකට LKR 1,000,000ට වැඩි මුළු ලාභයක් නොතිබුණි. සමිති 1ක් තවම සංඛ්‍යාලේඛන ලබා දී නොමැත.'
          : 'None of the 15 Mannar societies with FY 2025/26 figures had a total profit above LKR 1,000,000. 1 has not added its figure.',
      options: si
          ? const ['LKR 250,000ට වැඩි', 'සියලුම දිස්ත්‍රික්ක']
          : const ['Above LKR 250,000', 'All districts'],
      scope: const AnswerScope(
        financialYears: ['FY 2025/26'],
        district: 'Mannar',
        currency: 'LKR',
        included: 15,
        excluded: 1,
        excludedReason: 'not added',
      ),
      recordsUsed: const ['Annual summary · total profit, FY 2025/26 · Mannar'],
      dataAsOf: now,
      sample: true,
    );
  }
  if (q.contains('mullaitivu') || q.contains('මුලතිව්')) {
    return SarvoAiAnswer(
      kind: AnswerKind.incomplete,
      summary: si
          ? 'Mullaitivu සමිති 17න් සංඛ්‍යාලේඛන ලබා දී ඇත්තේ 6ක් පමණි. එය දිස්ත්‍රික් සාමාන්‍යයක් සඳහා ප්‍රමාණවත් නොවේ. ඉදිරිපත් කළ 6යේ සාමාන්‍යය LKR 142,300 වේ — මෙය දිස්ත්‍රික් සාමාන්‍යය නොවේ.'
          : 'Only 6 of 17 societies have added figures. Too few for a reliable district average, so none is given. The 6 that submitted averaged LKR 142,300 — not the district average.',
      options: si
          ? const ['ලබා නොදුන් සමිති 11 පෙන්වන්න']
          : const ['See the 11 not added'],
      scope: const AnswerScope(
        financialYears: ['FY 2025/26'],
        district: 'Mullaitivu',
        currency: 'LKR',
        included: 6,
        excluded: 11,
        excludedReason: 'not added',
      ),
      recordsUsed: const [
        'Annual summary · total profit, FY 2025/26 · Mullaitivu',
      ],
      dataAsOf: now,
      sample: true,
    );
  }
  if ((q.contains('highest') || q.contains('වැඩිම')) &&
      (prev.contains('average') ||
          prev.contains('සාමාන්‍ය') ||
          prev.contains('ලාභය'))) {
    return SarvoAiAnswer(
      kind: AnswerKind.answer,
      summary: si
          ? 'FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ වැඩිම මුළු ලාභය වාර්තා කළේ Pahala Kosgama SSS වේ: LKR 612,400.'
          : 'Pahala Kosgama SSS had the highest total profit: LKR 612,400.',
      scope: kurunegala,
      table: const AnswerTable(
        ['Society', 'DS Division', 'Total Profit FY 2025/26 (LKR)'],
        profits,
        88,
      ),
      recordsUsed: const [
        'Annual summary · total profit, FY 2025/26 · the same 88 societies',
      ],
      dataAsOf: now,
      sample: true,
    );
  }
  if (q.contains('average') || q.contains('සාමාන්‍ය') || q.contains('சராசரி')) {
    return SarvoAiAnswer(
      kind: AnswerKind.answer,
      summary: si
          ? 'FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ සමිති 88ක සාමාන්‍ය වාර්ෂික මුළු ලාභය සමිතියකට LKR 298,400 වේ (සමිති 10ක් ඇතුළත් නොවේ).'
          : 'Average total profit was LKR 298,400 per society across 88 Kurunegala societies in FY 2025/26.',
      scope: kurunegala,
      table: const AnswerTable(
        ['Society', 'DS Division', 'Total Profit FY 2025/26 (LKR)'],
        profits,
        88,
      ),
      recordsUsed: const [
        'Annual summary · total profit for the year',
        'Society profile · Kurunegala, 98 active',
      ],
      calculation: 'LKR 26,259,200 ÷ 88 = LKR 298,400 · rounded to LKR 100',
      dataAsOf: now,
      sample: true,
    );
  }
  if (RegExp(r'100,000').hasMatch(q) &&
      !RegExp(r'each|every|at least|combined|සෑම|එක් වසරක|එකතු').hasMatch(q)) {
    return SarvoAiAnswer(
      kind: AnswerKind.clarify,
      summary: si
          ? 'ඔබ අදහස් කරන්නේ කුමන අර්ථයද? “පසුගිය වසර පහ තුළ LKR 100,000ට වැඩි ලාභය” ආකාර තුනකින් ගණනය කළ හැක.'
          : 'Which do you mean? “More than LKR 100,000 profit in the last five years” can be read in three ways.',
      options: si
          ? const [
              'සෑම වසරකම LKR 100,000ට වැඩි',
              'එක් වසරක හෝ LKR 100,000ට වැඩි',
              'වසර පහම එකතු කළ විට LKR 100,000ට වැඩි',
            ]
          : const [
              'More than LKR 100,000 in each of the five years',
              'More than LKR 100,000 in at least one of the five years',
              'More than LKR 100,000 combined over the five years',
            ],
      dataAsOf: now,
      sample: true,
    );
  }
  if (RegExp(
    r'not (submitted|added)|missing|ලබා දී නැති|අඩු|ඉදිරිපත් නොකළ|சமர்ப்பிக்காத',
  ).hasMatch(q)) {
    return SarvoAiAnswer(
      kind: AnswerKind.answer,
      summary: si
          ? 'FY 2025/26 සඳහා මුළු ලාභය සහ මුළු වියදම් තවම ඉදිරිපත් කර නොමැති සමිති 108ක් ඇත.'
          : '108 societies have not submitted their FY 2025/26 profit and expenses.',
      scope: const AnswerScope(financialYears: ['FY 2025/26'], included: 1076),
      recordsUsed: const [
        'Annual summary status · FY 2025/26 · all 25 districts, 1,076 active',
      ],
      dataAsOf: now,
      sample: true,
    );
  }
  return SarvoAiAnswer(
    kind: AnswerKind.unsupported,
    summary: si
        ? 'මෙම ආදර්ශනය පිළිතුරු දෙන්නේ උදාහරණ ප්‍රශ්නවලට පමණි.'
        : 'This demonstration only answers the example questions.',
    options: si
        ? const ['Pahala Kosgama SSS සභාපති කවුද?']
        : const ['Who is the president of Pahala Kosgama SSS?'],
    dataAsOf: now,
    sample: true,
  );
}
