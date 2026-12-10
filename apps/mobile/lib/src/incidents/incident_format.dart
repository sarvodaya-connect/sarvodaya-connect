import '../district_access/access_format.dart';
import 'incident_api.dart';

/// V5 PR 8: words for disaster response on the phone.
// The codes, in the order the screens offer them. Their words are in
// IncidentL10n (lib/src/l10n/incident_l10n.dart), issue #108.
const incidentTypeCodes = [
  'FLOOD',
  'LANDSLIDE',
  'CYCLONE',
  'DROUGHT',
  'FIRE',
  'PUBLIC_HEALTH',
  'OTHER',
];

const needCodes = [
  'DRINKING_WATER',
  'DRY_RATIONS',
  'TEMPORARY_SHELTER',
  'MEDICAL_HELP',
  'CLOTHING',
  'VOLUNTEERS',
  'OTHER',
];

const roadCodes = ['OPEN', 'PARTLY_BLOCKED', 'CUT_OFF', 'UNKNOWN'];

const impactCodes = ['SAFE', 'AFFECTED', 'CRITICAL'];

const roleLabels = {
  'HQ_ADMIN': 'HQ',
  'DISTRICT_MANAGER': 'DM',
  'DEPUTY_DISTRICT_MANAGER': 'DDM',
  'PROGRAMME_COORDINATOR': 'SPC',
  'SOCIETY_OFFICER': 'Society Officer',
};

/// "N. Wijesinghe (Society Officer)"
String openedByLine(IncidentSummary incident) {
  final role = roleLabels[incident.openedByRole];
  return '${incident.openedByName ?? 'Someone'}${role == null ? '' : ' ($role)'}';
}

/// "Mon 27 Oct, 6:00 p.m. · 1 day 9 hours left": the deadline as words, never a bar.
String? dueLine(IncidentSummary incident, DateTime now) {
  final due = incident.assessmentsDueAt;
  if (due == null) return null;
  final left = accessTimeLeft(due, now);
  return '${accessEnds(due)} · ${left == 'Ended' ? 'deadline passed' : left}';
}

/// "200 L", "40 packs"
String quantityLine(int quantity, String unit) =>
    unit.isEmpty ? '$quantity' : '$quantity $unit';

/// "1,240": counts with thousands separators.
String grouped(int value) {
  final digits = value.toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return out.toString();
}
