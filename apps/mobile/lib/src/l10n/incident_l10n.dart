import '../incidents/incident_api.dart';
import '../incidents/incident_format.dart' as english;
import 'generated/app_localizations.dart';
import 'l10n_format.dart';

/// Issue #108: disaster response codes as words in the chosen language. The
/// codes themselves (FLOOD, DRINKING_WATER, …) stay as the API sends them.
extension IncidentL10n on AppLocalizations {
  /// A count as the incident screens show it: English keeps its plain
  /// digits ("1200"), as before; Sinhala and Tamil use their own grouping.
  String count(int value) => localeName == 'en' ? '$value' : number(value);

  /// "Mon 27 Oct, 6:00 p.m. · 1 day 9 hours left": the assessment deadline
  /// as words, never a bar. English keeps the exact text it showed before.
  String? dueLine(IncidentSummary incident, DateTime now) {
    if (localeName == 'en') return english.dueLine(incident, now);
    final due = incident.assessmentsDueAt;
    if (due == null) return null;
    final left = accessTimeLeft(due, now);
    return '${accessEndsAt(due)} · ${left == accessEnded ? incDeadlinePassed : left}';
  }

  String incidentTypeLabel(String? code) => switch (code) {
    'FLOOD' => incidentTypeFlood,
    'LANDSLIDE' => incidentTypeLandslide,
    'CYCLONE' => incidentTypeCyclone,
    'DROUGHT' => incidentTypeDrought,
    'FIRE' => incidentTypeFire,
    'PUBLIC_HEALTH' => incidentTypeHealth,
    'OTHER' => incidentTypeOther,
    _ => incTitle,
  };

  /// A need the app does not know stays as sent.
  String needLabel(String code) => switch (code) {
    'DRINKING_WATER' => incNeedWater,
    'DRY_RATIONS' => incNeedRations,
    'TEMPORARY_SHELTER' => incNeedShelter,
    'MEDICAL_HELP' => incNeedMedical,
    'CLOTHING' => incNeedClothing,
    'VOLUNTEERS' => incNeedVolunteers,
    'OTHER' => incNeedOther,
    _ => code,
  };

  String roadLabel(String code) => switch (code) {
    'OPEN' => incRoadOpen,
    'PARTLY_BLOCKED' => incRoadPartly,
    'CUT_OFF' => incRoadCutOff,
    _ => incRoadUnknown,
  };

  String impactLabel(String code) => switch (code) {
    'SAFE' => incImpactSafe,
    'AFFECTED' => incImpactAffected,
    _ => incImpactCritical,
  };

  String helperStatusLabel(HelperStatus status) => switch (status) {
    HelperStatus.assigned => incidentAssigned,
    HelperStatus.inProgress => incidentInProgress,
    HelperStatus.delivered => incDelivered,
  };
}
