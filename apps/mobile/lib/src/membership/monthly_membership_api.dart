import '../auth/api_auth_service.dart';
import '../auth/auth_service.dart';
import '../models/user.dart';

/// Issue #273 (V6 M06mm, M06mr): monthly membership by age and gender.
/// Mirrors packages/api-contracts/src/membership.ts. The API works out the
/// total and checks every rule again; the app only decides what to show.

class MembershipCounts {
  const MembershipCounts({
    required this.male18Plus,
    required this.female18Plus,
    required this.maleUnder18,
    required this.femaleUnder18,
  });

  final int male18Plus;
  final int female18Plus;
  final int maleUnder18;
  final int femaleUnder18;

  int get total => male18Plus + female18Plus + maleUnder18 + femaleUnder18;
  int get male => male18Plus + maleUnder18;
  int get female => female18Plus + femaleUnder18;
  int get adults => male18Plus + female18Plus;
  int get under18 => maleUnder18 + femaleUnder18;

  bool sameAs(MembershipCounts other) =>
      male18Plus == other.male18Plus &&
      female18Plus == other.female18Plus &&
      maleUnder18 == other.maleUnder18 &&
      femaleUnder18 == other.femaleUnder18;

  factory MembershipCounts.fromJson(Map<String, dynamic> json) =>
      MembershipCounts(
        male18Plus: (json['male18Plus'] as num).toInt(),
        female18Plus: (json['female18Plus'] as num).toInt(),
        maleUnder18: (json['maleUnder18'] as num).toInt(),
        femaleUnder18: (json['femaleUnder18'] as num).toInt(),
      );

  Map<String, dynamic> toJson() => {
    'male18Plus': male18Plus,
    'female18Plus': female18Plus,
    'maleUnder18': maleUnder18,
    'femaleUnder18': femaleUnder18,
  };
}

enum MembershipCorrectionStatus { pending, approved, rejected }

MembershipCorrectionStatus _status(String value) => switch (value) {
  'APPROVED' => MembershipCorrectionStatus.approved,
  'REJECTED' => MembershipCorrectionStatus.rejected,
  _ => MembershipCorrectionStatus.pending,
};

class MembershipCorrection {
  const MembershipCorrection({
    required this.id,
    required this.status,
    required this.figures,
    required this.reason,
    required this.requestedBy,
    required this.requestedAt,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewComment,
  });

  factory MembershipCorrection.fromJson(Map<String, dynamic> json) {
    final reviewed = json['reviewedAt'] as String?;
    return MembershipCorrection(
      id: json['id'] as String,
      status: _status(json['status'] as String),
      figures: MembershipCounts.fromJson(
        json['figures'] as Map<String, dynamic>,
      ),
      reason: json['reason'] as String? ?? '',
      requestedBy: _name(json['requestedBy']),
      requestedAt: DateTime.parse(json['requestedAt'] as String),
      reviewedBy: json['reviewedBy'] == null ? null : _name(json['reviewedBy']),
      reviewedAt: reviewed == null ? null : DateTime.parse(reviewed),
      reviewComment: json['reviewComment'] as String?,
    );
  }

  final String id;
  final MembershipCorrectionStatus status;
  final MembershipCounts figures;
  final String reason;
  final String requestedBy;
  final DateTime requestedAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewComment;
}

String _name(Object? actor) =>
    (actor as Map<String, dynamic>?)?['name'] as String? ?? '';

class MonthlySubmission {
  const MonthlySubmission({
    required this.id,
    required this.month,
    required this.original,
    required this.current,
    required this.corrected,
    required this.submittedBy,
    required this.submittedAt,
    required this.corrections,
    this.pendingCorrectionId,
    this.replayed = false,
  });

  factory MonthlySubmission.fromJson(Map<String, dynamic> json) =>
      MonthlySubmission(
        id: json['id'] as String,
        month: json['month'] as String,
        original: MembershipCounts.fromJson(
          json['original'] as Map<String, dynamic>,
        ),
        current: MembershipCounts.fromJson(
          json['current'] as Map<String, dynamic>,
        ),
        corrected: json['corrected'] == true,
        submittedBy: _name(json['submittedBy']),
        submittedAt: DateTime.parse(json['submittedAt'] as String),
        pendingCorrectionId: json['pendingCorrectionId'] as String?,
        corrections: [
          for (final row in json['corrections'] as List? ?? const [])
            MembershipCorrection.fromJson(row as Map<String, dynamic>),
        ],
        replayed: json['replayed'] == true,
      );

  /// "2026-12".
  final String month;
  final String id;

  /// As first submitted: never changed.
  final MembershipCounts original;

  /// After the newest approved correction, or the original.
  final MembershipCounts current;
  final bool corrected;
  final String submittedBy;
  final DateTime submittedAt;
  final String? pendingCorrectionId;

  /// Newest first.
  final List<MembershipCorrection> corrections;

  /// True when a retry returned the saved record.
  final bool replayed;

  MembershipCorrection? get pendingCorrection =>
      corrections.where((c) => c.id == pendingCorrectionId).firstOrNull;
}

/// The society profile's figures from before monthly reporting. Never split
/// by age and gender.
class ProfileMembership {
  const ProfileMembership({this.total, this.female, this.male, this.under18});

  factory ProfileMembership.fromJson(Map<String, dynamic> json) =>
      ProfileMembership(
        total: (json['total'] as num?)?.toInt(),
        female: (json['female'] as num?)?.toInt(),
        male: (json['male'] as num?)?.toInt(),
        under18: (json['under18'] as num?)?.toInt(),
      );

  final int? total;
  final int? female;
  final int? male;
  final int? under18;
}

class MonthlyMembershipView {
  const MonthlyMembershipView({
    required this.societyId,
    required this.societyName,
    required this.reportingMonth,
    required this.monthsOpen,
    required this.submissions,
    required this.profile,
    required this.excoSeats,
    required this.canSubmit,
    required this.canRequestCorrection,
    this.current,
  });

  factory MonthlyMembershipView.fromJson(Map<String, dynamic> json) {
    final society = json['society'] as Map<String, dynamic>;
    final permissions = json['permissions'] as Map<String, dynamic>? ?? {};
    final current = json['current'] as Map<String, dynamic>?;
    return MonthlyMembershipView(
      societyId: society['id'] as String,
      societyName: society['name'] as String? ?? '',
      reportingMonth: json['reportingMonth'] as String,
      current: current == null ? null : MonthlySubmission.fromJson(current),
      monthsOpen: [
        for (final m in json['monthsOpen'] as List? ?? const []) m as String,
      ],
      submissions: [
        for (final row in json['submissions'] as List? ?? const [])
          MonthlySubmission.fromJson(row as Map<String, dynamic>),
      ],
      profile: ProfileMembership.fromJson(
        json['profile'] as Map<String, dynamic>? ?? const {},
      ),
      excoSeats:
          ((json['executiveCommittee'] as Map<String, dynamic>?)?['activeSeats']
                  as num?)
              ?.toInt() ??
          0,
      canSubmit: permissions['canSubmit'] == true,
      canRequestCorrection: permissions['canRequestCorrection'] == true,
    );
  }

  final String societyId;
  final String societyName;
  final String reportingMonth;
  final MonthlySubmission? current;
  final List<String> monthsOpen;
  final List<MonthlySubmission> submissions;
  final ProfileMembership profile;
  final int excoSeats;
  final bool canSubmit;
  final bool canRequestCorrection;
}

class MembershipException implements Exception {
  const MembershipException(this.message, {this.status, this.offline = false});

  final String message;
  final int? status;
  final bool offline;

  /// Already submitted for the month, or a correction is already waiting.
  bool get isConflict => status == 409;

  @override
  String toString() => message;
}

abstract interface class MonthlyMembershipApi {
  Future<MonthlyMembershipView> view(String societyId);
  Future<MonthlySubmission> submit(
    String societyId, {
    required String month,
    required MembershipCounts counts,
    required String clientMutationId,
  });
  Future<MonthlySubmission> requestCorrection(
    String submissionId, {
    required MembershipCounts counts,
    required String reason,
    required String clientMutationId,
  });
}

class HttpMonthlyMembershipApi implements MonthlyMembershipApi {
  HttpMonthlyMembershipApi(this._api);
  final IdentityApi _api;

  Future<Map<String, dynamic>> _call(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    try {
      return await _api.request(path, method: method, body: body)
          as Map<String, dynamic>;
    } on IdentityError catch (error) {
      throw MembershipException(error.message, status: error.status);
    } on AuthNetworkException {
      throw const MembershipException(
        "You're offline or the server did not answer. Your figures are kept; try again.",
        offline: true,
      );
    } on AuthServiceException {
      throw const MembershipException(
        'Something went wrong on the server. Try again.',
        status: 500,
      );
    }
  }

  @override
  Future<MonthlyMembershipView> view(String societyId) async =>
      MonthlyMembershipView.fromJson(
        await _call('/societies/$societyId/membership/monthly'),
      );

  @override
  Future<MonthlySubmission> submit(
    String societyId, {
    required String month,
    required MembershipCounts counts,
    required String clientMutationId,
  }) async => MonthlySubmission.fromJson(
    await _call(
      '/societies/$societyId/membership/monthly',
      method: 'POST',
      body: {
        'month': month,
        ...counts.toJson(),
        'clientMutationId': clientMutationId,
      },
    ),
  );

  @override
  Future<MonthlySubmission> requestCorrection(
    String submissionId, {
    required MembershipCounts counts,
    required String reason,
    required String clientMutationId,
  }) async => MonthlySubmission.fromJson(
    await _call(
      '/membership/monthly/$submissionId/corrections',
      method: 'POST',
      body: {
        ...counts.toJson(),
        'reason': reason.trim(),
        'clientMutationId': clientMutationId,
      },
    ),
  );
}

/// "2026-12" for the month the clock is in, in Sri Lanka.
String reportingMonthAt(DateTime now) {
  final local = now.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${local.year}-${local.month.toString().padLeft(2, '0')}';
}

String previousMonthOf(String month) {
  final year = int.parse(month.substring(0, 4));
  final number = int.parse(month.substring(5, 7));
  return number == 1
      ? '${year - 1}-12'
      : '$year-${(number - 1).toString().padLeft(2, '0')}';
}

/// Demonstration data: a fictional society that submitted last month and
/// still has this month to do. Everything stays in memory for the session.
/// Only the society's assigned Society Officer can submit or ask for a
/// correction, matching the server rules.
class DemoMonthlyMembershipApi implements MonthlyMembershipApi {
  DemoMonthlyMembershipApi({required this.user, required this.clock});

  final AuthenticatedUser? Function() user;
  final DateTime Function() clock;
  final _bySociety = <String, List<MonthlySubmission>>{};
  final _seen = <String, MonthlySubmission>{};

  bool _isAssignedOfficer(String societyId) {
    final current = user();
    return current != null &&
        current.roles.contains(UserRole.societyOfficer) &&
        current.societyIds.contains(societyId);
  }

  void _assertAssignedOfficer(String societyId) {
    if (!_isAssignedOfficer(societyId)) {
      throw const MembershipException(
        'Only the assigned Society Officer can submit or correct monthly membership',
        status: 403,
      );
    }
  }

  List<MonthlySubmission> _rows(String societyId) =>
      _bySociety.putIfAbsent(societyId, () {
        final last = previousMonthOf(reportingMonthAt(clock()));
        const counts = MembershipCounts(
          male18Plus: 52,
          female18Plus: 68,
          maleUnder18: 21,
          femaleUnder18: 24,
        );
        return [
          MonthlySubmission(
            id: 'demo-$societyId-$last',
            month: last,
            original: counts,
            current: counts,
            corrected: false,
            submittedBy: 'N. Sample',
            submittedAt: clock().subtract(const Duration(days: 28)),
            corrections: const [],
          ),
        ];
      });

  @override
  Future<MonthlyMembershipView> view(String societyId) async {
    final rows = _rows(societyId)..sort((a, b) => b.month.compareTo(a.month));
    final month = reportingMonthAt(clock());
    final canManage = _isAssignedOfficer(societyId);
    final open = canManage
        ? [
            month,
            previousMonthOf(month),
          ].where((m) => !rows.any((r) => r.month == m)).toList()
        : const <String>[];
    return MonthlyMembershipView(
      societyId: societyId,
      societyName: 'Sample Village Society',
      reportingMonth: month,
      current: rows.where((r) => r.month == month).firstOrNull,
      monthsOpen: open,
      submissions: List.unmodifiable(rows),
      profile: const ProfileMembership(
        total: 165,
        female: 92,
        male: 73,
        under18: 45,
      ),
      excoSeats: 9,
      canSubmit: canManage && open.isNotEmpty,
      canRequestCorrection: canManage,
    );
  }

  @override
  Future<MonthlySubmission> submit(
    String societyId, {
    required String month,
    required MembershipCounts counts,
    required String clientMutationId,
  }) async {
    _assertAssignedOfficer(societyId);
    final seen = _seen[clientMutationId];
    if (seen != null) return seen;
    final rows = _rows(societyId);
    if (rows.any((r) => r.month == month)) {
      throw const MembershipException(
        'This month was already submitted. Ask for a correction instead.',
        status: 409,
      );
    }
    final row = MonthlySubmission(
      id: 'demo-$societyId-$month',
      month: month,
      original: counts,
      current: counts,
      corrected: false,
      submittedBy: 'You',
      submittedAt: clock(),
      corrections: const [],
    );
    rows.add(row);
    return _seen[clientMutationId] = row;
  }

  @override
  Future<MonthlySubmission> requestCorrection(
    String submissionId, {
    required MembershipCounts counts,
    required String reason,
    required String clientMutationId,
  }) async {
    for (final entry in _bySociety.entries) {
      final rows = entry.value;
      final index = rows.indexWhere((r) => r.id == submissionId);
      if (index < 0) continue;
      _assertAssignedOfficer(entry.key);
      final seen = _seen[clientMutationId];
      if (seen != null) return seen;
      final row = rows[index];
      if (row.pendingCorrectionId != null) {
        throw const MembershipException(
          'A correction for this month is already waiting for the SPC',
          status: 409,
        );
      }
      final correction = MembershipCorrection(
        id: 'correction-${_seen.length + 1}',
        status: MembershipCorrectionStatus.pending,
        figures: counts,
        reason: reason.trim(),
        requestedBy: 'You',
        requestedAt: clock(),
      );
      final updated = MonthlySubmission(
        id: row.id,
        month: row.month,
        original: row.original,
        current: row.current,
        corrected: row.corrected,
        submittedBy: row.submittedBy,
        submittedAt: row.submittedAt,
        pendingCorrectionId: correction.id,
        corrections: [correction, ...row.corrections],
      );
      rows[index] = updated;
      return _seen[clientMutationId] = updated;
    }
    throw const MembershipException('Submission not found', status: 404);
  }
}
