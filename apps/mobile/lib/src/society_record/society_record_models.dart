import '../models/user.dart';
import 'activity_catalogue.dart';

export 'activity_catalogue.dart';

/// SC-65 V4 society record (Prototype v4, M06–M13). Mirrors
/// packages/api-contracts/src/society-record.ts. Annual figures are two
/// yearly totals only: no transactions, loans, savings or accounts.

UserRole? roleFromApi(Object? value) => switch (value) {
  'SOCIETY_OFFICER' => UserRole.societyOfficer,
  'PROGRAMME_COORDINATOR' => UserRole.programmeCoordinator,
  'DEPUTY_DISTRICT_MANAGER' => UserRole.deputyDistrictManager,
  'DISTRICT_MANAGER' => UserRole.districtManager,
  'HQ_ADMIN' => UserRole.hqAdmin,
  _ => null,
};

extension RecordRoleLabels on UserRole {
  /// The short labels the society record uses, e.g. "(SPC)" or "(DDM)".
  String get recordLabel => switch (this) {
    UserRole.societyOfficer => 'Society Officer',
    UserRole.programmeCoordinator => 'SPC',
    UserRole.deputyDistrictManager => 'DDM',
    UserRole.districtManager => 'DM',
    UserRole.hqAdmin => 'HQ',
  };
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.parse(value).toLocal() : null;

double? _amount(Object? value) => value is num ? value.toDouble() : null;

class ActorRef {
  const ActorRef(this.displayName, [this.role]);

  factory ActorRef.fromJson(Map<String, dynamic> json) => ActorRef(
    json['displayName'] as String? ?? 'Unknown User',
    roleFromApi(json['role']),
  );

  final String displayName;
  final UserRole? role;

  /// "N. Wijesinghe (Society Officer)"
  String get label =>
      role == null ? displayName : '$displayName (${role!.recordLabel})';
}

const gradeLabels = {
  'A': 'Strong',
  'B': 'Developing',
  'C': 'Needs Strengthening',
};

class FinancialYear {
  const FinancialYear({
    required this.startYear,
    required this.label,
    required this.startsOn,
    required this.endsOn,
  });

  factory FinancialYear.fromJson(Map<String, dynamic> json) => FinancialYear(
    startYear: json['startYear'] as int,
    label: json['label'] as String,
    startsOn: DateTime.parse(json['startsOn'] as String),
    endsOn: DateTime.parse(json['endsOn'] as String),
  );

  /// 1 April to 31 March (shown in the prototype; to be confirmed).
  factory FinancialYear.starting(int startYear) => FinancialYear(
    startYear: startYear,
    label:
        'FY $startYear/${((startYear + 1) % 100).toString().padLeft(2, '0')}',
    startsOn: DateTime(startYear, 4, 1),
    endsOn: DateTime(startYear + 1, 3, 31),
  );

  final int startYear;
  final String label;
  final DateTime startsOn;
  final DateTime endsOn;
}

class AmountChange {
  const AmountChange({
    required this.updatedAt,
    required this.updatedBy,
    this.previousValue,
  });

  factory AmountChange.fromJson(Map<String, dynamic> json) => AmountChange(
    updatedAt: _date(json['updatedAt'])!,
    updatedBy: ActorRef.fromJson(json['updatedBy'] as Map<String, dynamic>),
    previousValue: _amount(json['previousValue']),
  );

  final DateTime updatedAt;
  final ActorRef updatedBy;
  final double? previousValue;
}

class AuditReportFile {
  const AuditReportFile({
    required this.documentId,
    required this.fileName,
    required this.sizeBytes,
    required this.uploadedAt,
    required this.uploadedBy,
  });

  factory AuditReportFile.fromJson(Map<String, dynamic> json) =>
      AuditReportFile(
        documentId: json['documentId'] as String,
        fileName: json['fileName'] as String,
        sizeBytes: json['sizeBytes'] as int,
        uploadedAt: _date(json['uploadedAt'])!,
        uploadedBy: ActorRef.fromJson(
          json['uploadedBy'] as Map<String, dynamic>,
        ),
      );

  final String documentId;
  final String fileName;
  final int sizeBytes;
  final DateTime uploadedAt;
  final ActorRef uploadedBy;
}

class AnnualSummary {
  const AnnualSummary({
    required this.financialYear,
    this.totalProfit,
    this.totalExpenses,
    this.profitChange,
    this.expensesChange,
    this.auditReport,
  });

  factory AnnualSummary.fromJson(Map<String, dynamic> json) => AnnualSummary(
    financialYear: FinancialYear.fromJson(
      json['financialYear'] as Map<String, dynamic>,
    ),
    totalProfit: _amount(json['totalProfit']),
    totalExpenses: _amount(json['totalExpenses']),
    profitChange: json['profitChange'] == null
        ? null
        : AmountChange.fromJson(json['profitChange'] as Map<String, dynamic>),
    expensesChange: json['expensesChange'] == null
        ? null
        : AmountChange.fromJson(json['expensesChange'] as Map<String, dynamic>),
    auditReport: json['auditReport'] == null
        ? null
        : AuditReportFile.fromJson(json['auditReport'] as Map<String, dynamic>),
  );

  final FinancialYear financialYear;
  final double? totalProfit;
  final double? totalExpenses;
  final AmountChange? profitChange;
  final AmountChange? expensesChange;
  final AuditReportFile? auditReport;

  bool get figuresAdded => totalProfit != null && totalExpenses != null;
  bool get complete => figuresAdded && auditReport != null;

  /// The most recent change to either total.
  AmountChange? get lastChange {
    final changes = [?profitChange, ?expensesChange]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return changes.isEmpty ? null : changes.first;
  }
}

class AnnualSummaryResult {
  const AnnualSummaryResult({
    required this.financialYears,
    required this.summary,
  });

  factory AnnualSummaryResult.fromJson(Map<String, dynamic> json) =>
      AnnualSummaryResult(
        financialYears: (json['financialYears'] as List)
            .map((year) => FinancialYear.fromJson(year as Map<String, dynamic>))
            .toList(),
        summary: AnnualSummary.fromJson(
          json['summary'] as Map<String, dynamic>,
        ),
      );

  final List<FinancialYear> financialYears;
  final AnnualSummary summary;
}

enum GradeRequestStatus { pending, approved, rejected }

class GradeRequest {
  const GradeRequest({
    required this.id,
    required this.fromGrade,
    required this.toGrade,
    required this.reason,
    required this.status,
    required this.requestedBy,
    required this.requestedAt,
    this.decidedBy,
    this.decidedAt,
    this.decisionComment,
  });

  factory GradeRequest.fromJson(Map<String, dynamic> json) => GradeRequest(
    id: json['id'] as String,
    fromGrade: json['fromGrade'] as String?,
    toGrade: json['toGrade'] as String,
    reason: json['reason'] as String,
    status: switch (json['status']) {
      'APPROVED' => GradeRequestStatus.approved,
      'REJECTED' => GradeRequestStatus.rejected,
      _ => GradeRequestStatus.pending,
    },
    requestedBy: ActorRef.fromJson(json['requestedBy'] as Map<String, dynamic>),
    requestedAt: _date(json['requestedAt'])!,
    decidedBy: json['decidedBy'] == null
        ? null
        : ActorRef.fromJson(json['decidedBy'] as Map<String, dynamic>),
    decidedAt: _date(json['decidedAt']),
    decisionComment: json['decisionComment'] as String?,
  );

  final String id;
  final String? fromGrade;
  final String toGrade;
  final String reason;
  final GradeRequestStatus status;
  final ActorRef requestedBy;
  final DateTime requestedAt;
  final ActorRef? decidedBy;
  final DateTime? decidedAt;
  final String? decisionComment;

  String get change => '${fromGrade ?? '–'} → $toGrade';
}

class StaffMember {
  const StaffMember(
    this.role,
    this.displayName,
    this.accountStatus, {
    this.phone,
    this.email,
  });

  final UserRole? role;
  final String displayName;
  final String accountStatus;

  /// The SPC's contact details. The API sends them only to a Society Officer
  /// of this society; null for every other viewer and role.
  final String? phone;
  final String? email;

  /// The same person without contact details, as other viewers see them.
  StaffMember get withoutContact =>
      StaffMember(role, displayName, accountStatus);
}

enum ViewOnlyReason { districtManager, temporaryDistrictAccess }

class RecordPermissions {
  const RecordPermissions({
    this.canEdit = false,
    this.canRequestGradeChange = false,
    this.canEditAnnualSummary = false,
    this.canUploadAuditReport = false,
    this.canUploadDocuments = false,
    this.viewOnlyReason,
    this.viewOnlyUntil,
  });

  factory RecordPermissions.fromJson(Map<String, dynamic> json) =>
      RecordPermissions(
        canEdit: json['canEdit'] == true,
        canRequestGradeChange: json['canRequestGradeChange'] == true,
        canEditAnnualSummary: json['canEditAnnualSummary'] == true,
        canUploadAuditReport: json['canUploadAuditReport'] == true,
        canUploadDocuments: json['canUploadDocuments'] == true,
        viewOnlyReason: switch (json['viewOnlyReason']) {
          'DISTRICT_MANAGER' => ViewOnlyReason.districtManager,
          'TEMPORARY_DISTRICT_ACCESS' => ViewOnlyReason.temporaryDistrictAccess,
          _ => null,
        },
        viewOnlyUntil: _date(json['viewOnlyUntil']),
      );

  final bool canEdit;
  final bool canRequestGradeChange;
  final bool canEditAnnualSummary;
  final bool canUploadAuditReport;
  final bool canUploadDocuments;
  final ViewOnlyReason? viewOnlyReason;
  final DateTime? viewOnlyUntil;
}

/// The three Exco offices; every other seat holder is a "Member".
const officeBearers = ['President', 'Secretary', 'Treasurer'];

/// Every society's Exco has 25 seats. A new society starts with none: HQ
/// creates it, and its Society Officer enters the members one at a time.
const excoSeats = 25;

/// The seat groups and how many seats each has (the API checks the same).
const seatGroupLabels = {
  'CHILDREN': 'Children (7–14)',
  'YOUTH': 'Youth (15–25)',
  'MOTHERS': 'Mothers',
  'ORDINARY': 'Ordinary',
  'ELDERS_COUNCIL': "Elders' Council",
};

/// How many seats each group has.
const _seatGroupSizes = {
  'CHILDREN': 3,
  'YOUTH': 3,
  'MOTHERS': 3,
  'ORDINARY': 9,
  'ELDERS_COUNCIL': 7,
};

const _seatGroupNames = {
  'CHILDREN': "children's",
  'YOUTH': 'youth',
  'MOTHERS': "mothers'",
  'ORDINARY': 'ordinary',
  'ELDERS_COUNCIL': "elders' council",
};

/// Whether the Exco is complete, as the API reports it (`excoStatus`).
/// Complete means 25 seats each held by one member, the agreed groups and
/// exactly one President, Secretary and Treasurer. A partly entered or older
/// Exco is incomplete, with [problems] saying what is missing.
class ExcoStatus {
  const ExcoStatus({
    required this.filledSeats,
    required this.complete,
    this.missingOffices = const [],
    this.problems = const [],
  });

  factory ExcoStatus.fromJson(Map<String, dynamic> json) => ExcoStatus(
    filledSeats: (json['filledSeats'] as num?)?.toInt() ?? 0,
    complete: json['complete'] == true,
    missingOffices: [
      for (final office in (json['missingOffices'] as List?) ?? const [])
        office as String,
    ],
    problems: [
      for (final problem in (json['problems'] as List?) ?? const [])
        problem as String,
    ],
  );

  /// The API's rules, for demonstration data (which has no server) and an
  /// older server that does not send `excoStatus`.
  factory ExcoStatus.of(List<ExcoMember> exco) {
    final seated = [
      for (final member in exco)
        if (member.seatNumber >= 1 && member.seatNumber <= excoSeats) member,
    ];
    final filled = {for (final member in seated) member.seatNumber}.length;
    final toFill = excoSeats - filled;
    final problems = <String>[
      if (filled == 0)
        'No Exco members have been entered yet.'
      else if (toFill > 0)
        '$toFill of $excoSeats ${toFill == 1 ? 'seat is' : 'seats are'} still to fill.',
      if (seated.length > filled)
        'More than one active member holds the same seat.',
    ];
    for (final MapEntry(key: group, value: size) in _seatGroupSizes.entries) {
      final total = seated.where((member) => member.seatType == group).length;
      if (total > size || (toFill <= 0 && total != size)) {
        problems.add(
          '$total ${_seatGroupNames[group]} seats are recorded; the Exco has $size.',
        );
      }
    }
    final missing = <String>[];
    for (final office in officeBearers) {
      final holders = seated
          .where(
            (member) =>
                member.position.trim().toLowerCase() == office.toLowerCase(),
          )
          .length;
      if (holders == 0) missing.add(office);
      if (holders > 1) {
        problems.add('$holders members are recorded as $office; choose one.');
      }
    }
    if (missing.isNotEmpty && filled > 0) {
      problems.add('No ${_orList(missing)} chosen yet.');
    }
    return ExcoStatus(
      filledSeats: filled,
      complete: problems.isEmpty && missing.isEmpty,
      missingOffices: missing,
      problems: problems,
    );
  }

  final int filledSeats;
  final bool complete;
  final List<String> missingOffices;
  final List<String> problems;

  int get toFill => excoSeats - filledSeats;

  /// "Exco not entered yet", "12 of 25", "no Treasurer" or "Complete".
  String get shortLabel => complete
      ? 'Complete'
      : filledSeats == 0
      ? 'Not Entered Yet'
      : toFill > 0
      ? '$filledSeats of $excoSeats'
      : missingOffices.isNotEmpty
      ? 'No ${missingOffices.join(', ')}'
      : 'Needs Checking';
}

/// Why the API would refuse to save these seats, or null when it would
/// accept them (demonstration data has no server, so it checks the same
/// rules). A partly entered Exco, or 25 seats without an office bearer, saves.
String? excoSaveProblem(List<Map<String, Object?>> seats) {
  final numbers = <int>{};
  final groups = <String, int>{};
  for (final seat in seats) {
    final number = seat['seatNumber'] as int? ?? 0;
    if (number < 1 || number > excoSeats) return 'Seats are numbered 1 to 25';
    if (!numbers.add(number)) return 'Each seat can have only one member';
    final group = seat['seatType'] as String? ?? 'ORDINARY';
    groups[group] = (groups[group] ?? 0) + 1;
  }
  for (final MapEntry(key: group, value: size) in _seatGroupSizes.entries) {
    final total = groups[group] ?? 0;
    if (total > size) {
      return 'Council can have only $size ${_seatGroupNames[group]} seats';
    }
    if (seats.length == excoSeats && total != size) {
      return 'Council must contain $size ${_seatGroupNames[group]} seats';
    }
  }
  for (final office in officeBearers) {
    final holders = seats
        .where(
          (seat) =>
              (seat['position'] as String? ?? '').trim().toLowerCase() ==
              office.toLowerCase(),
        )
        .length;
    if (holders > 1) return 'Choose only one $office';
  }
  return null;
}

/// "President, Secretary or Treasurer"
String _orList(List<String> items) => items.length == 1
    ? items.single
    : '${items.sublist(0, items.length - 1).join(', ')} or ${items.last}';

/// A new Exco's seat groups in seat order, as on the dashboard.
final List<String> _newExcoSeatGroups = [
  for (final (group, seats) in const [
    ('ORDINARY', 9),
    ('ELDERS_COUNCIL', 7),
    ('MOTHERS', 3),
    ('YOUTH', 3),
    ('CHILDREN', 3),
  ])
    for (var i = 0; i < seats; i++) group,
];

/// The seats not filled yet, each with a group that still has room, so
/// filling one never goes over a group's number of seats. Each is an empty
/// [ExcoMember] (no id) for the add form.
List<ExcoMember> emptyExcoSeats(List<ExcoMember> exco) {
  final room = <String, int>{};
  for (final group in _newExcoSeatGroups) {
    room[group] = (room[group] ?? 0) + 1;
  }
  for (final member in exco) {
    room[member.seatType] = (room[member.seatType] ?? 0) - 1;
  }
  final taken = {for (final member in exco) member.seatNumber};
  return [
    for (var seat = 1; seat <= excoSeats; seat++)
      if (!taken.contains(seat))
        () {
          final preferred = _newExcoSeatGroups[seat - 1];
          final group = (room[preferred] ?? 0) > 0
              ? preferred
              : _newExcoSeatGroups.firstWhere(
                  (type) => (room[type] ?? 0) > 0,
                  orElse: () => preferred,
                );
          room[group] = (room[group] ?? 0) - 1;
          return ExcoMember(
            id: '',
            seatNumber: seat,
            fullName: '',
            position: 'Member',
            seatType: group,
          );
        }(),
  ];
}

class ExcoMember {
  const ExcoMember({
    required this.id,
    required this.seatNumber,
    required this.fullName,
    required this.position,
    this.seatType = 'ORDINARY',
    this.age,
    this.dateOfBirth,
    this.profession,
    this.addressLine,
    this.phone,
    this.email,
    this.appointedOn,
    this.nicMasked,
  });

  factory ExcoMember.fromJson(Map<String, dynamic> json) => ExcoMember(
    id: json['id'] as String,
    seatNumber: json['seatNumber'] as int? ?? 0,
    fullName: json['fullName'] as String,
    position: json['position'] as String,
    seatType: json['seatType'] as String? ?? 'ORDINARY',
    age: json['age'] as int?,
    dateOfBirth: DateTime.tryParse(json['dateOfBirth'] as String? ?? ''),
    profession: json['profession'] as String?,
    addressLine: json['addressLine'] as String?,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    appointedOn: json['appointedOn'] as String?,
    nicMasked: json['nicMasked'] as String?,
  );

  final String id;
  final int seatNumber;
  final String fullName;
  final String position;

  /// The seat group the API requires (3 children, 3 youth, 3 mothers, 9
  /// ordinary, 7 elders' council). It stays with the seat when replacing.
  final String seatType;
  final int? age;
  final DateTime? dateOfBirth;
  final String? profession;
  final String? addressLine;
  final String? phone;
  final String? email;
  final String? appointedOn;
  final String? nicMasked;

  bool get isOfficeBearer => officeBearers.contains(position);

  /// A seat nobody fills yet (see [emptyExcoSeats]).
  bool get isEmptySeat => id.isEmpty;

  /// The seat as the council update expects it: the filled seats (0–25) are
  /// saved together, and a seat left out stays empty.
  Map<String, Object?> toCouncilJson() => {
    'seatNumber': seatNumber,
    'fullName': fullName,
    'position': position,
    'seatType': seatType,
    if (dateOfBirth != null)
      'dateOfBirth': dateOfBirth!.toIso8601String().substring(0, 10),
    if (dateOfBirth == null && age != null) 'age': age,
    if (profession != null) 'profession': profession,
    if (addressLine != null) 'addressLine': addressLine,
    if (phone != null) 'phone': phone,
    if (email != null) 'email': email,
    if (appointedOn != null) 'appointedOn': appointedOn,
    'isActive': true,
    'isPrimaryContact': position == 'President',
  };

  ExcoMember copyWith({String? position}) => ExcoMember(
    id: id,
    seatNumber: seatNumber,
    fullName: fullName,
    position: position ?? this.position,
    seatType: seatType,
    age: age,
    dateOfBirth: dateOfBirth,
    profession: profession,
    addressLine: addressLine,
    phone: phone,
    email: email,
    appointedOn: appointedOn,
    nicMasked: nicMasked,
  );
}

class SocietyRecord {
  const SocietyRecord({
    required this.id,
    required this.societyCode,
    required this.nameEn,
    required this.districtName,
    required this.annualSummary,
    required this.permissions,
    this.districtId,
    this.nameLocal,
    this.memberCount,
    this.femaleMembers,
    this.maleMembers,
    this.under18Members,
    this.membershipUpdatedAt,
    this.familyCount,
    this.landline,
    this.addressLine,
    this.dsDivision,
    this.gnDivision,
    this.latitude,
    this.longitude,
    this.businessDescription,
    this.grade,
    this.gradeChangedAt,
    this.gradeChangedBy,
    this.openGradeRequest,
    this.staff = const [],
    this.exco = const [],
    this.lastChangeAt,
    this.lastChangeBy,
    this.reportedExcoStatus,
  });

  factory SocietyRecord.fromJson(Map<String, dynamic> json) {
    final address = (json['address'] as Map?) ?? const {};
    final location = json['location'] as Map?;
    final lastChange = json['lastChange'] as Map<String, dynamic>?;
    return SocietyRecord(
      id: json['id'] as String,
      societyCode: json['societyCode'] as String,
      nameEn: json['nameEn'] as String,
      nameLocal: json['nameLocal'] as String?,
      districtName: (json['district'] as Map)['nameEn'] as String,
      districtId: (json['district'] as Map)['id'] as String?,
      memberCount: json['memberCount'] as int?,
      femaleMembers: json['femaleMembers'] as int?,
      maleMembers: json['maleMembers'] as int?,
      under18Members: json['under18Members'] as int?,
      membershipUpdatedAt: switch (json['membershipUpdatedAt']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      familyCount: json['familyCount'] as int?,
      landline: json['landline'] as String?,
      addressLine: address['addressLine'] as String?,
      dsDivision: address['dsDivision'] as String?,
      gnDivision: address['gnDivision'] as String?,
      latitude: _amount(location?['latitude']),
      longitude: _amount(location?['longitude']),
      businessDescription: json['businessDescription'] as String?,
      grade: json['grade'] as String?,
      gradeChangedAt: _date(json['gradeChangedAt']),
      gradeChangedBy: json['gradeChangedBy'] == null
          ? null
          : ActorRef.fromJson(json['gradeChangedBy'] as Map<String, dynamic>),
      openGradeRequest: json['openGradeRequest'] == null
          ? null
          : GradeRequest.fromJson(
              json['openGradeRequest'] as Map<String, dynamic>,
            ),
      staff: ((json['staff'] as List?) ?? const [])
          .map(
            (row) => StaffMember(
              roleFromApi(row['role']),
              row['displayName'] as String,
              row['accountStatus'] as String,
              phone: row['phone'] as String?,
              email: row['email'] as String?,
            ),
          )
          .toList(),
      exco: ((json['committee'] as List?) ?? const [])
          .where((row) => row['isActive'] != false)
          .map((row) => ExcoMember.fromJson(row as Map<String, dynamic>))
          .toList(),
      reportedExcoStatus: json['excoStatus'] is Map<String, dynamic>
          ? ExcoStatus.fromJson(json['excoStatus'] as Map<String, dynamic>)
          : null,
      annualSummary: AnnualSummary.fromJson(
        json['annualSummary'] as Map<String, dynamic>,
      ),
      permissions: RecordPermissions.fromJson(
        json['permissions'] as Map<String, dynamic>,
      ),
      lastChangeAt: _date(lastChange?['at']),
      lastChangeBy: lastChange == null
          ? null
          : ActorRef.fromJson(lastChange['by'] as Map<String, dynamic>),
    );
  }

  final String id;
  final String societyCode;
  final String nameEn;
  final String? nameLocal;
  final String districtName;

  /// Issue #272: decides whether the District Manager may assign staff here.
  final String? districtId;
  final int? memberCount;

  /// Issue #141: both null until the split is entered (an older record may
  /// still have a total). Once entered, [memberCount] is their sum.
  final int? femaleMembers;
  final int? maleMembers;

  bool get hasMemberSplit => femaleMembers != null && maleMembers != null;

  /// Issue #143: members younger than 18, a part of [memberCount] (never
  /// added to it). Null until entered.
  final int? under18Members;

  /// Issue #143: when the total, female, male or under 18s last changed.
  /// Other profile and Exco edits leave it alone. Null until first saved.
  final DateTime? membershipUpdatedAt;

  /// The society's total number of families: one figure, no family records.
  /// Null until entered; 0 is an entered figure. Separate from every member
  /// count.
  final int? familyCount;
  final String? landline;
  final String? addressLine;
  final String? dsDivision;
  final String? gnDivision;
  final double? latitude;
  final double? longitude;
  final String? businessDescription;
  final String? grade;
  final DateTime? gradeChangedAt;
  final ActorRef? gradeChangedBy;
  final GradeRequest? openGradeRequest;
  final List<StaffMember> staff;
  final List<ExcoMember> exco;

  /// `excoStatus` as the server sent it, if it did.
  final ExcoStatus? reportedExcoStatus;

  /// The API's completion for this Exco; worked out with the same rules when
  /// the server did not send it (demonstration data).
  ExcoStatus get excoStatus => reportedExcoStatus ?? ExcoStatus.of(exco);
  final AnnualSummary annualSummary;
  final RecordPermissions permissions;
  final DateTime? lastChangeAt;
  final ActorRef? lastChangeBy;

  StaffMember? staffWithRole(UserRole role) {
    for (final member in staff) {
      if (member.role == role) return member;
    }
    return null;
  }
}

class SocietyListItem {
  const SocietyListItem(
    this.id,
    this.societyCode,
    this.nameEn,
    this.districtName,
  );

  final String id;
  final String societyCode;
  final String nameEn;
  final String districtName;
}

class HistoryEvent {
  const HistoryEvent({
    required this.id,
    required this.category,
    required this.summary,
    required this.actor,
    required this.occurredAt,
  });

  factory HistoryEvent.fromJson(Map<String, dynamic> json) => HistoryEvent(
    id: json['id'] as String,
    category: json['category'] as String,
    summary: json['summary'] as String,
    actor: ActorRef.fromJson(json['actor'] as Map<String, dynamic>),
    occurredAt: _date(json['occurredAt'])!,
  );

  final String id;
  final String category;
  final String summary;
  final ActorRef actor;
  final DateTime occurredAt;
}

class RecordDocument {
  const RecordDocument({
    required this.id,
    required this.documentType,
    required this.title,
    required this.fileName,
    required this.sizeBytes,
    required this.uploadedBy,
    this.uploadedByRole,
    this.uploadedAt,
    this.financialYearLabel,
  });

  factory RecordDocument.fromJson(Map<String, dynamic> json) => RecordDocument(
    id: json['id'] as String,
    documentType: json['documentType'] as String,
    title: json['title'] as String,
    fileName: json['fileName'] as String,
    sizeBytes: json['sizeBytes'] as int,
    uploadedBy: json['uploadedBy'] as String,
    uploadedByRole: roleFromApi(json['uploadedByRole']),
    uploadedAt: _date(json['uploadedAt']),
    financialYearLabel: (json['financialYear'] as Map?)?['label'] as String?,
  );

  final String id;
  final String documentType;
  final String title;
  final String fileName;
  final int sizeBytes;
  final String uploadedBy;
  final UserRole? uploadedByRole;
  final DateTime? uploadedAt;
  final String? financialYearLabel;
}

/// The 17 UN Sustainable Development Goals in official order (V5 M51). The
/// SPC chooses them when approving an activity; the number is what is saved.
const sdgTitles = [
  'No Poverty',
  'Zero Hunger',
  'Good Health and Well-Being',
  'Quality Education',
  'Gender Equality',
  'Clean Water and Sanitation',
  'Affordable and Clean Energy',
  'Decent Work and Economic Growth',
  'Industry, Innovation and Infrastructure',
  'Reduced Inequalities',
  'Sustainable Cities and Communities',
  'Responsible Consumption and Production',
  'Climate Action',
  'Life Below Water',
  'Life on Land',
  'Peace, Justice and Strong Institutions',
  'Partnerships for the Goals',
];

String sdgTitle(int sdg) =>
    sdg >= 1 && sdg <= sdgTitles.length ? sdgTitles[sdg - 1] : 'SDG $sdg';

/// "SDG 6, 15"
String sdgShortList(List<int> sdgs) => 'SDG ${sdgs.join(', ')}';

/// Official icon shipped in assets/sdg (source: docs/sdg-icons.md).
String sdgAsset(int sdg) =>
    'assets/sdg/sdg-${sdg.toString().padLeft(2, '0')}.jpg';

/// Waiting for the SPC until approved (with UN SDGs) or sent back. Only
/// approved activities count in the dashboards.
enum ActivityStatus {
  waitingForSpc('WAITING_FOR_SPC', 'Waiting for SPC'),
  sentBack('SENT_BACK', 'Sent Back'),
  approved('APPROVED', 'Approved');

  const ActivityStatus(this.api, this.label);
  final String api;
  final String label;

  static ActivityStatus fromApi(Object? value) => ActivityStatus.values
      .firstWhere((status) => status.api == value, orElse: () => approved);
}

enum ActivityDimension {
  social('SOCIAL', 'Social'),
  economic('ECONOMIC', 'Economic'),
  governance('GOVERNANCE', 'Governance');

  const ActivityDimension(this.api, this.label);
  final String api;
  final String label;

  static ActivityDimension? fromApi(Object? value) => ActivityDimension.values
      .where((dimension) => dimension.api == value)
      .firstOrNull;
}

/// The 10 Sarvodaya sectors (V5 M09a). To be confirmed with Sarvodaya.
const sarvodayaSectors = [
  'Community education',
  'Child wellbeing',
  'Culture',
  'Economy',
  'Governance',
  'Health and nutrition',
  'Housing and infrastructure',
  'Spiritual development',
  'Agriculture',
  'Environment',
];

const monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

int? _int(Object? value) => value is num ? value.toInt() : null;

/// M09a–M09c: what the Society Officer sends to the SPC.
///
/// Issue #275: [catalogueRef] is a catalogue reference ("10.1"), which
/// supplies the name and classification, or `OTHER`, which sends [name] and
/// [description]. Without it (an activity from before the catalogue being
/// changed) the earlier [sector] and [dimension] are sent.
class ActivityInput {
  const ActivityInput({
    required this.year,
    required this.month,
    required this.name,
    required this.description,
    required this.allocatedCost,
    this.clientMutationId,
    this.catalogueRef,
    this.sector,
    this.dimension,
    this.datesLabel,
    this.femaleParticipants,
    this.maleParticipants,
    this.youthParticipants,
    this.householdsBenefited,
    this.womenHeadedHouseholds,
    this.partners,
    this.resourcesNeeded,
    this.volunteerHours,
  });

  final int year;
  final int month;

  /// Issue #277: made once per new activity, the same on a retry, so a
  /// doubled submit saves and notifies once. Not sent when changing one.
  final String? clientMutationId;
  final String? catalogueRef;
  final String name;
  final String description;
  final String? sector;
  final ActivityDimension? dimension;
  final double allocatedCost;
  final String? datesLabel;
  final int? femaleParticipants;
  final int? maleParticipants;
  final int? youthParticipants;
  final int? householdsBenefited;
  final int? womenHeadedHouseholds;
  final String? partners;
  final String? resourcesNeeded;
  final int? volunteerHours;

  /// Female plus male; youth are counted inside these.
  int get totalParticipants =>
      (femaleParticipants ?? 0) + (maleParticipants ?? 0);

  Map<String, Object> toJson() => {
    'year': year,
    'month': month,
    'clientMutationId': ?clientMutationId,
    ...switch (catalogueRef) {
      null => {
        'name': name,
        'description': description,
        'sector': sector ?? sarvodayaSectors.first,
        'dimension': (dimension ?? ActivityDimension.social).api,
      },
      final ref => {
        'catalogueRef': ref,
        if (ref == otherActivityRef) 'name': name.trim(),
        if (description.trim().isNotEmpty) 'description': description.trim(),
      },
    },
    'allocatedCost': allocatedCost,
    if (datesLabel?.trim().isNotEmpty ?? false)
      'datesLabel': datesLabel!.trim(),
    'femaleParticipants': ?femaleParticipants,
    'maleParticipants': ?maleParticipants,
    'youthParticipants': ?youthParticipants,
    'householdsBenefited': ?householdsBenefited,
    'womenHeadedHouseholds': ?womenHeadedHouseholds,
    if (partners?.trim().isNotEmpty ?? false) 'partners': partners!.trim(),
    if (resourcesNeeded?.trim().isNotEmpty ?? false)
      'resourcesNeeded': resourcesNeeded!.trim(),
    'volunteerHours': ?volunteerHours,
  };
}

class WorkPlanActivity {
  const WorkPlanActivity({
    required this.month,
    required this.name,
    required this.allocatedCost,
    this.id = '',
    this.year = 0,
    this.description = '',
    this.sector,
    this.datesLabel,
    this.status = ActivityStatus.approved,
    this.dimension,
    this.sdgs = const [],
    this.catalogueRef,
    this.appliedCategories = const [],
    this.appliedSdgs = const [],
    this.categories = const [],
    this.femaleParticipants,
    this.maleParticipants,
    this.youthParticipants,
    this.householdsBenefited,
    this.womenHeadedHouseholds,
    this.partners,
    this.resourcesNeeded,
    this.volunteerHours,
    this.createdBy,
    this.submittedAt,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewComment,
  });

  factory WorkPlanActivity.fromJson(Map<String, dynamic> json) {
    final review = json['review'] as Map<String, dynamic>?;
    return WorkPlanActivity(
      id: json['id'] as String,
      year: json['year'] as int,
      month: json['month'] as int,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      allocatedCost: (json['allocatedCost'] as num).toDouble(),
      sector: json['sector'] as String?,
      datesLabel: json['datesLabel'] as String?,
      status: ActivityStatus.fromApi(json['status']),
      dimension: ActivityDimension.fromApi(json['dimension']),
      sdgs: [for (final sdg in json['sdgs'] as List? ?? const []) sdg as int],
      catalogueRef: json['catalogueRef'] as String?,
      appliedCategories: [
        for (final code
            in (json['applied'] as Map?)?['categories'] as List? ?? const [])
          code as String,
      ],
      appliedSdgs: [
        for (final sdg
            in (json['applied'] as Map?)?['sdgs'] as List? ?? const [])
          sdg as int,
      ],
      categories: [
        for (final code
            in (json['classification'] as Map?)?['categories'] as List? ??
                const [])
          code as String,
      ],
      femaleParticipants: _int(json['femaleParticipants']),
      maleParticipants: _int(json['maleParticipants']),
      youthParticipants: _int(json['youthParticipants']),
      householdsBenefited: _int(json['householdsBenefited']),
      womenHeadedHouseholds: _int(json['womenHeadedHouseholds']),
      partners: json['partners'] as String?,
      resourcesNeeded: json['resourcesNeeded'] as String?,
      volunteerHours: _int(json['volunteerHours']),
      createdBy: json['createdBy'] == null
          ? null
          : ActorRef.fromJson(json['createdBy'] as Map<String, dynamic>),
      submittedAt: _date(json['submittedAt']),
      reviewedBy: review == null
          ? null
          : ActorRef.fromJson(review['by'] as Map<String, dynamic>),
      reviewedAt: review == null ? null : _date(review['at']),
      reviewComment: review?['comment'] as String?,
    );
  }

  final String id;
  final int year;
  final int month;
  final String name;
  final String description;
  final double allocatedCost;
  final String? sector;
  final String? datesLabel;
  final ActivityStatus status;
  final ActivityDimension? dimension;
  final List<int> sdgs;

  /// Issue #275: the catalogue reference ("10.1") or `OTHER`; null for an
  /// activity recorded before the catalogue.
  final String? catalogueRef;

  /// What the catalogue applied (sector codes and SDGs). Fixed.
  final List<String> appliedCategories;
  final List<int> appliedSdgs;

  /// The final sector codes once approved with a classification.
  final List<String> categories;

  CatalogueActivity? get catalogueEntry => catalogueActivity(catalogueRef);
  bool get isOther => catalogueRef == otherActivityRef;

  final int? femaleParticipants;
  final int? maleParticipants;
  final int? youthParticipants;
  final int? householdsBenefited;
  final int? womenHeadedHouseholds;
  final String? partners;
  final String? resourcesNeeded;
  final int? volunteerHours;
  final ActorRef? createdBy;
  final DateTime? submittedAt;
  final ActorRef? reviewedBy;
  final DateTime? reviewedAt;
  final String? reviewComment;

  int get totalParticipants =>
      (femaleParticipants ?? 0) + (maleParticipants ?? 0);

  /// "12–14 Sep · September 2027"
  String get whenLabel {
    final month = '${monthNames[this.month - 1]} $year';
    return datesLabel == null ? month : '$datesLabel · $month';
  }

  ActivityInput toInput() => ActivityInput(
    year: year,
    month: month,
    catalogueRef: catalogueRef,
    name: name,
    description: description,
    sector: sector,
    dimension: dimension,
    allocatedCost: allocatedCost,
    datesLabel: datesLabel,
    femaleParticipants: femaleParticipants,
    maleParticipants: maleParticipants,
    youthParticipants: youthParticipants,
    householdsBenefited: householdsBenefited,
    womenHeadedHouseholds: womenHeadedHouseholds,
    partners: partners,
    resourcesNeeded: resourcesNeeded,
    volunteerHours: volunteerHours,
  );
}

class WorkPlan {
  const WorkPlan(
    this.year,
    this.activities,
    this.totalAllocated, {
    this.canAddActivities = false,
  });

  factory WorkPlan.fromJson(Map<String, dynamic> json) => WorkPlan(
    json['year'] as int,
    (json['activities'] as List)
        .map((row) => WorkPlanActivity.fromJson(row as Map<String, dynamic>))
        .toList(),
    (json['totalAllocated'] as num).toDouble(),
    canAddActivities:
        (json['permissions'] as Map?)?['canAddActivities'] as bool? ?? false,
  );

  final int year;
  final List<WorkPlanActivity> activities;
  final double totalAllocated;
  final bool canAddActivities;

  int count(ActivityStatus status) =>
      activities.where((activity) => activity.status == status).length;
}

/// SP07 / M51: one activity with its society and what the viewer may do.
class ActivityDetail {
  const ActivityDetail({
    required this.activity,
    required this.societyId,
    required this.societyName,
    required this.canEdit,
    required this.canReview,
    this.version,
  });

  factory ActivityDetail.fromJson(Map<String, dynamic> json) {
    final society = json['society'] as Map<String, dynamic>;
    final permissions = json['permissions'] as Map<String, dynamic>;
    return ActivityDetail(
      activity: WorkPlanActivity.fromJson(json),
      societyId: society['id'] as String,
      societyName: society['name'] as String,
      canEdit: permissions['canEdit'] as bool? ?? false,
      canReview: permissions['canReview'] as bool? ?? false,
      version: json['version'] as String?,
    );
  }

  final WorkPlanActivity activity;
  final String societyId;
  final String societyName;
  final bool canEdit;
  final bool canReview;
  final String? version;
}

/// SP07 / M51: what the SPC approves with. Issue #275: for a catalogue
/// activity [categories] and [sdgs] only add to what was applied; for Other
/// they and one [dimensions] entry are the SPC's classification; an older
/// activity sends [sdgs] only.
class ActivityApproval {
  const ActivityApproval({
    this.reviewedVersion,
    this.dimensions = const [],
    this.categories = const [],
    this.sdgs = const [],
  });

  final String? reviewedVersion;
  final List<ActivityDimension> dimensions;
  final List<String> categories;
  final List<int> sdgs;

  Map<String, Object> toJson() => {
    'reviewedVersion': ?reviewedVersion,
    if (dimensions.isNotEmpty)
      'dimensions': [for (final d in dimensions) d.api],
    if (categories.isNotEmpty) 'categories': categories,
    if (sdgs.isNotEmpty) 'sdgs': sdgs,
  };
}

/// M50: one row of the SPC's queue or recently approved list.
class ActivityQueueItem {
  const ActivityQueueItem({
    required this.id,
    required this.name,
    required this.status,
    required this.year,
    required this.month,
    required this.societyId,
    required this.societyName,
    required this.totalParticipants,
    this.sentBy,
    this.submittedAt,
    this.householdsBenefited,
    this.sdgs = const [],
    this.approvedAt,
    this.catalogueRef,
    this.dimension,
    this.categories = const [],
  });

  factory ActivityQueueItem.fromJson(Map<String, dynamic> json) {
    final society = json['society'] as Map<String, dynamic>;
    final applied = json['applied'] as Map?;
    final classification = json['classification'] as Map?;
    return ActivityQueueItem(
      id: json['id'] as String,
      name: json['name'] as String,
      status: ActivityStatus.fromApi(json['status']),
      year: json['year'] as int,
      month: json['month'] as int,
      societyId: society['id'] as String,
      societyName: society['name'] as String,
      totalParticipants: _int(json['totalParticipants']) ?? 0,
      sentBy: json['sentBy'] == null
          ? null
          : ActorRef.fromJson(json['sentBy'] as Map<String, dynamic>),
      submittedAt: _date(json['submittedAt']),
      householdsBenefited: _int(json['householdsBenefited']),
      sdgs: [for (final sdg in json['sdgs'] as List? ?? const []) sdg as int],
      approvedAt: _date(json['approvedAt']),
      catalogueRef: json['catalogueRef'] as String?,
      // The SPC's classification once given, otherwise what was applied.
      dimension:
          (classification?['dimensions'] as List?)?.firstOrNull as String? ??
          applied?['dimension'] as String?,
      categories: [
        for (final code
            in (classification?['categories'] ?? applied?['categories'])
                    as List? ??
                const [])
          code as String,
      ],
    );
  }

  final String id;
  final String name;
  final ActivityStatus status;
  final int year;
  final int month;
  final String societyId;
  final String societyName;
  final int totalParticipants;
  final ActorRef? sentBy;
  final DateTime? submittedAt;
  final int? householdsBenefited;
  final List<int> sdgs;
  final DateTime? approvedAt;

  /// Issue #275 fields, for the methodology icons on M50.
  final String? catalogueRef;

  /// SOCIAL, ECONOMIC or GOVERNANCE.
  final String? dimension;

  /// Sector codes.
  final List<String> categories;
}

class ActivityQueue {
  const ActivityQueue({
    required this.waiting,
    required this.approvedRecently,
    required this.societyCount,
  });

  factory ActivityQueue.fromJson(Map<String, dynamic> json) => ActivityQueue(
    waiting: [
      for (final row in json['waiting'] as List)
        ActivityQueueItem.fromJson(row as Map<String, dynamic>),
    ],
    approvedRecently: [
      for (final row in json['approvedRecently'] as List)
        ActivityQueueItem.fromJson(row as Map<String, dynamic>),
    ],
    societyCount: json['societyCount'] as int? ?? 0,
  );

  final List<ActivityQueueItem> waiting;
  final List<ActivityQueueItem> approvedRecently;
  final int societyCount;
}

/// The four annual documents to the Registrar, in V5 order.
const registrarDocumentTypes = [
  'AUDIT_REPORT',
  'AGM_MINUTES',
  'OFFICE_BEARER_LIST',
  'MEMBERS_LIST',
];

const documentTypeLabels = {
  'AUDIT_REPORT': 'Audit Report',
  'AGM_MINUTES': 'AGM Minutes',
  'OFFICE_BEARER_LIST': 'Office-Bearer List',
  'MEMBERS_LIST': 'Signed Members List',
  'REGISTRATION': 'Registration',
  'ACTIVITY_EVIDENCE': 'Activity Evidence',
  'FINANCE': 'Finance Document',
  'OTHER': 'Other Document',
};

class RegistrarDocument {
  const RegistrarDocument({
    required this.id,
    required this.fileName,
    required this.sizeBytes,
    required this.version,
    required this.uploadedAt,
    required this.uploadedBy,
    required this.canOpen,
  });

  factory RegistrarDocument.fromJson(Map<String, dynamic> json) =>
      RegistrarDocument(
        id: json['id'] as String,
        fileName: json['fileName'] as String,
        sizeBytes: json['sizeBytes'] as int,
        version: json['version'] as int? ?? 1,
        uploadedAt: _date(json['uploadedAt'])!,
        uploadedBy: ActorRef.fromJson(
          json['uploadedBy'] as Map<String, dynamic>,
        ),
        canOpen: json['canOpen'] as bool? ?? true,
      );

  final String id;
  final String fileName;
  final int sizeBytes;
  final int version;
  final DateTime uploadedAt;
  final ActorRef uploadedBy;
  final bool canOpen;
}

/// M13 "Annual documents · 2026 — 4 of 4 uploaded".
class RegistrarDocuments {
  const RegistrarDocuments({
    required this.startYear,
    required this.yearLabel,
    required this.documents,
  });

  factory RegistrarDocuments.fromJson(Map<String, dynamic> json) {
    final year = json['financialYear'] as Map<String, dynamic>;
    return RegistrarDocuments(
      startYear: year['startYear'] as int,
      yearLabel: year['label'] as String,
      documents: {
        for (final row in json['documents'] as List)
          row['documentType'] as String: row['document'] == null
              ? null
              : RegistrarDocument.fromJson(
                  row['document'] as Map<String, dynamic>,
                ),
      },
    );
  }

  final int startYear;
  final String yearLabel;

  /// Keyed by document type; null when that document is missing.
  final Map<String, RegistrarDocument?> documents;

  int get submitted => documents.values.whereType<RegistrarDocument>().length;
  int get missing => registrarDocumentTypes.length - submitted;
}

/// A file chosen for upload (M13a): PDF, JPG or PNG, up to 10 MB.
class PickedDocument {
  const PickedDocument({
    required this.name,
    required this.bytes,
    required this.contentType,
  });

  final String name;
  final List<int> bytes;
  final String contentType;

  int get sizeBytes => bytes.length;
}
