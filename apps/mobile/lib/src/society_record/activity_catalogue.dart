/// Issue #275: the standard activity catalogue (Social Impact Tracking
/// Methodology v1.1, December 2026). A copy of
/// packages/api-contracts/src/activity-catalogue.ts;
/// test/activity_catalogue_test.dart checks the two are the same.
///
/// `sectors` and `sdgs` combine the source's primary and secondary columns,
/// deduplicated. Sector codes are the API's (`ENVIRONMENT`).
library;

const activityCatalogueVersion = '1.1';

/// Chosen when the activity is not listed. The SPC classifies it on approval.
const otherActivityRef = 'OTHER';

class ProgrammeArea {
  const ProgrammeArea(this.number, this.name);
  final int number;
  final String name;
}

class CatalogueActivity {
  const CatalogueActivity({
    required this.ref,
    required this.area,
    required this.name,
    required this.dimension,
    required this.sectors,
    required this.sdgs,
  });

  /// Stable reference for recording, for example "10.1".
  final String ref;

  /// Programme area number (1–14).
  final int area;
  final String name;

  /// SOCIAL, ECONOMIC or GOVERNANCE.
  final String dimension;
  final List<String> sectors;
  final List<int> sdgs;
}

const programmeAreas = <ProgrammeArea>[
  ProgrammeArea(1, 'Shramadana And Community Participation'),
  ProgrammeArea(2, 'Health And Community Welfare'),
  ProgrammeArea(3, 'Community Infrastructure And Public Facilities'),
  ProgrammeArea(4, 'Rural Economic Development And Livelihoods'),
  ProgrammeArea(5, 'Education And Human Resource Development'),
  ProgrammeArea(6, 'Youth And Children\'s Development'),
  ProgrammeArea(7, 'Women\'s Empowerment'),
  ProgrammeArea(8, 'Spiritual, Religious And Cultural Development'),
  ProgrammeArea(9, 'Agricultural Development'),
  ProgrammeArea(10, 'Environmental Conservation'),
  ProgrammeArea(11, 'Disaster Management And Relief'),
  ProgrammeArea(12, 'Support For Vulnerable Groups'),
  ProgrammeArea(13, 'Leadership Development And Institutional Strengthening'),
  ProgrammeArea(14, 'Community Development Planning And Coordination'),
];

// One entry per line, as in the shared copy.
// dart format off
const activityCatalogue = <CatalogueActivity>[
  CatalogueActivity(ref: '1.1', area: 1, name: 'Cleaning Wells, Drains, Roads And Public Areas Through Shramadana Campaigns', dimension: 'SOCIAL', sectors: ['HOUSING_AND_INFRASTRUCTURE', 'HEALTH_AND_NUTRITION'], sdgs: [6, 3, 11]),
  CatalogueActivity(ref: '1.2', area: 1, name: 'Cleaning And Maintaining Temples, Schools, Preschools And Other Community Institutions', dimension: 'SOCIAL', sectors: ['HOUSING_AND_INFRASTRUCTURE'], sdgs: [11, 4]),
  CatalogueActivity(ref: '2.1', area: 2, name: 'Organising Blood Donation Campaigns And Medical Clinics', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION'], sdgs: [3]),
  CatalogueActivity(ref: '2.2', area: 2, name: 'Conducting Health Awareness Programmes', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION', 'COMMUNITY_EDUCATION'], sdgs: [3]),
  CatalogueActivity(ref: '2.3', area: 2, name: 'Providing Counselling Services And Awareness Sessions On Social Issues', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION', 'COMMUNITY_EDUCATION'], sdgs: [3]),
  CatalogueActivity(ref: '2.4', area: 2, name: 'Promoting Sanitation And Preventive Healthcare', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION'], sdgs: [3, 6]),
  CatalogueActivity(ref: '3.1', area: 3, name: 'Constructing, Improving And Renovating Community Infrastructure', dimension: 'SOCIAL', sectors: ['HOUSING_AND_INFRASTRUCTURE'], sdgs: [9, 11]),
  CatalogueActivity(ref: '3.2', area: 3, name: 'Developing And Maintaining Playgrounds, Libraries, Schools And Public Spaces', dimension: 'SOCIAL', sectors: ['HOUSING_AND_INFRASTRUCTURE', 'COMMUNITY_EDUCATION', 'CHILD_WELLBEING'], sdgs: [11, 4]),
  CatalogueActivity(ref: '4.1', area: 4, name: 'Promoting Self-Employment And Income-Generating Activities', dimension: 'ECONOMIC', sectors: ['ECONOMY'], sdgs: [8, 1]),
  CatalogueActivity(ref: '4.2', area: 4, name: 'Providing Vocational And Skills Training', dimension: 'ECONOMIC', sectors: ['ECONOMY', 'COMMUNITY_EDUCATION'], sdgs: [4, 8]),
  CatalogueActivity(ref: '4.3', area: 4, name: 'Facilitating Access To Equipment And Resources For Self-Employment', dimension: 'ECONOMIC', sectors: ['ECONOMY'], sdgs: [8, 1]),
  CatalogueActivity(ref: '4.4', area: 4, name: 'Promoting Savings Groups, Small-Scale Financial Assistance And Entrepreneurship', dimension: 'ECONOMIC', sectors: ['ECONOMY'], sdgs: [8, 1]),
  CatalogueActivity(ref: '5.1', area: 5, name: 'Establishing And Maintaining Community Libraries', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'HOUSING_AND_INFRASTRUCTURE'], sdgs: [4]),
  CatalogueActivity(ref: '5.2', area: 5, name: 'Providing Books, Stationery And Educational Materials To Schoolchildren', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'CHILD_WELLBEING'], sdgs: [4]),
  CatalogueActivity(ref: '5.3', area: 5, name: 'Supporting Preschools And Early Childhood Development', dimension: 'SOCIAL', sectors: ['CHILD_WELLBEING', 'COMMUNITY_EDUCATION'], sdgs: [4]),
  CatalogueActivity(ref: '5.4', area: 5, name: 'Awarding Scholarships And Educational Assistance To Deserving Students', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'CHILD_WELLBEING'], sdgs: [4]),
  CatalogueActivity(ref: '5.5', area: 5, name: 'Organising Educational Camps And Training Programmes', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION'], sdgs: [4]),
  CatalogueActivity(ref: '5.6', area: 5, name: 'Conducting Programmes To Develop Knowledge, Skills And Attitudes', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION'], sdgs: [4]),
  CatalogueActivity(ref: '6.1', area: 6, name: 'Establishing And Strengthening Youth And Children\'s Groups', dimension: 'SOCIAL', sectors: ['CHILD_WELLBEING', 'GOVERNANCE'], sdgs: [16]),
  CatalogueActivity(ref: '6.2', area: 6, name: 'Organising Leadership And Personality Development Programmes And Youth Camps', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'CHILD_WELLBEING'], sdgs: [4]),
  CatalogueActivity(ref: '6.3', area: 6, name: 'Conducting Sports, Recreational And Talent Development Activities', dimension: 'SOCIAL', sectors: ['CHILD_WELLBEING', 'CULTURE'], sdgs: [3]),
  CatalogueActivity(ref: '6.4', area: 6, name: 'Encouraging Children\'s Participation In Community Development', dimension: 'SOCIAL', sectors: ['CHILD_WELLBEING', 'GOVERNANCE'], sdgs: [16]),
  CatalogueActivity(ref: '7.1', area: 7, name: 'Conducting Leadership And Capacity-Building Programmes For Women', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'GOVERNANCE'], sdgs: [5]),
  CatalogueActivity(ref: '7.2', area: 7, name: 'Promoting Women\'s Participation In Community Decision-Making', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE'], sdgs: [5, 16]),
  CatalogueActivity(ref: '7.3', area: 7, name: 'Supporting Women\'s Self-Help Groups And Entrepreneurship', dimension: 'ECONOMIC', sectors: ['ECONOMY'], sdgs: [5, 8, 1]),
  CatalogueActivity(ref: '7.4', area: 7, name: 'Conducting Skills Development And Awareness Programmes For Women', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'ECONOMY'], sdgs: [5, 4]),
  CatalogueActivity(ref: '8.1', area: 8, name: 'Organising Sil Observance Programmes, Pilgrimages, Dansal, Dana (Almsgiving) And Bodhi Pooja Ceremonies', dimension: 'SOCIAL', sectors: ['SPIRITUAL_DEVELOPMENT', 'CULTURE'], sdgs: [3, 11]),
  CatalogueActivity(ref: '8.2', area: 8, name: 'Celebrating The Sinhala And Tamil New Year, Vesak And Other Religious And Cultural Occasions', dimension: 'SOCIAL', sectors: ['CULTURE', 'SPIRITUAL_DEVELOPMENT'], sdgs: [11, 16]),
  CatalogueActivity(ref: '8.3', area: 8, name: 'Organising Cultural Events, Including Bakthi Gee Programmes And Traditional Festivals', dimension: 'SOCIAL', sectors: ['CULTURE', 'SPIRITUAL_DEVELOPMENT'], sdgs: [11]),
  CatalogueActivity(ref: '8.4', area: 8, name: 'Promoting Religious Harmony And Mutual Understanding Among Communities', dimension: 'SOCIAL', sectors: ['SPIRITUAL_DEVELOPMENT', 'CULTURE'], sdgs: [16, 10]),
  CatalogueActivity(ref: '9.1', area: 9, name: 'Providing Paddy Seeds And Fertiliser At Concessionary Rates', dimension: 'ECONOMIC', sectors: ['AGRICULTURE', 'ECONOMY'], sdgs: [2]),
  CatalogueActivity(ref: '9.2', area: 9, name: 'Supporting Home Gardening And Organic Farming', dimension: 'ECONOMIC', sectors: ['AGRICULTURE', 'HEALTH_AND_NUTRITION', 'ENVIRONMENT'], sdgs: [2]),
  CatalogueActivity(ref: '9.3', area: 9, name: 'Conducting Agricultural Awareness And Training Programmes', dimension: 'ECONOMIC', sectors: ['AGRICULTURE', 'COMMUNITY_EDUCATION'], sdgs: [2]),
  CatalogueActivity(ref: '9.4', area: 9, name: 'Promoting Sustainable Agriculture And Food Security', dimension: 'ECONOMIC', sectors: ['AGRICULTURE', 'ENVIRONMENT', 'HEALTH_AND_NUTRITION'], sdgs: [2]),
  CatalogueActivity(ref: '10.1', area: 10, name: 'Organising Tree-Planting And Reforestation Campaigns', dimension: 'SOCIAL', sectors: ['ENVIRONMENT'], sdgs: [15, 13]),
  CatalogueActivity(ref: '10.2', area: 10, name: 'Conducting Environmental Awareness Programmes', dimension: 'SOCIAL', sectors: ['ENVIRONMENT', 'COMMUNITY_EDUCATION'], sdgs: [12, 13]),
  CatalogueActivity(ref: '10.3', area: 10, name: 'Promoting Waste Management And Recycling', dimension: 'SOCIAL', sectors: ['ENVIRONMENT', 'HEALTH_AND_NUTRITION'], sdgs: [12, 11]),
  CatalogueActivity(ref: '10.4', area: 10, name: 'Cleaning Riverbanks, Coastal Areas And Other Natural Environments', dimension: 'SOCIAL', sectors: ['ENVIRONMENT'], sdgs: [15, 6, 14]),
  CatalogueActivity(ref: '11.1', area: 11, name: 'Conducting Disaster Preparedness And Awareness Programmes', dimension: 'SOCIAL', sectors: ['COMMUNITY_EDUCATION', 'ENVIRONMENT'], sdgs: [13, 11]),
  CatalogueActivity(ref: '11.2', area: 11, name: 'Providing Emergency Assistance To Communities Affected By Floods, Landslides And Other Disasters', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION', 'HOUSING_AND_INFRASTRUCTURE'], sdgs: [1, 11]),
  CatalogueActivity(ref: '11.3', area: 11, name: 'Distributing Essential Supplies To Affected Families', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION'], sdgs: [1, 2]),
  CatalogueActivity(ref: '11.4', area: 11, name: 'Supporting Post-Disaster Rehabilitation And Recovery', dimension: 'SOCIAL', sectors: ['HOUSING_AND_INFRASTRUCTURE', 'ECONOMY'], sdgs: [11, 1]),
  CatalogueActivity(ref: '12.1', area: 12, name: 'Assisting Low-Income Families And Economically Disadvantaged Communities', dimension: 'ECONOMIC', sectors: ['ECONOMY'], sdgs: [1, 10]),
  CatalogueActivity(ref: '12.2', area: 12, name: 'Supporting Older Persons, Persons With Disabilities And Orphaned Children', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION', 'CHILD_WELLBEING'], sdgs: [10, 1]),
  CatalogueActivity(ref: '12.3', area: 12, name: 'Organising Welfare Programmes And Distributing Essential Supplies', dimension: 'SOCIAL', sectors: ['HEALTH_AND_NUTRITION', 'ECONOMY'], sdgs: [1, 2]),
  CatalogueActivity(ref: '13.1', area: 13, name: 'Conducting Leadership Training For Executive Committee Members And Office Bearers', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE', 'COMMUNITY_EDUCATION'], sdgs: [16]),
  CatalogueActivity(ref: '13.2', area: 13, name: 'Providing Training In Organisational Management, Financial Management And Record-Keeping', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE', 'COMMUNITY_EDUCATION'], sdgs: [16]),
  CatalogueActivity(ref: '13.3', area: 13, name: 'Strengthening The Administrative Capacity Of Shramadana Societies', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE'], sdgs: [16]),
  CatalogueActivity(ref: '13.4', area: 13, name: 'Promoting Transparency, Accountability And Active Membership', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE'], sdgs: [16]),
  CatalogueActivity(ref: '14.1', area: 14, name: 'Coordinating With Government Institutions, Local Authorities, NGOs And Development Partners', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE'], sdgs: [17, 16]),
  CatalogueActivity(ref: '14.2', area: 14, name: 'Mobilising Local Resources And Building Partnerships For Development', dimension: 'GOVERNANCE', sectors: ['GOVERNANCE', 'ECONOMY'], sdgs: [17]),
];
// dart format on

CatalogueActivity? catalogueActivity(String? ref) {
  if (ref == null) return null;
  for (final entry in activityCatalogue) {
    if (entry.ref == ref) return entry;
  }
  return null;
}

ProgrammeArea? programmeArea(int number) {
  for (final area in programmeAreas) {
    if (area.number == number) return area;
  }
  return null;
}

String _fold(String text) => text
    .toLowerCase()
    .replaceAll(RegExp("['\u2019]"), '')
    .replaceAll(RegExp(r'[^a-z0-9.\s]'), ' ');

/// Catalogue entries matching [query] by name, reference or programme area.
/// Every word must match somewhere; a number matches the reference.
List<CatalogueActivity> matchCatalogue(String query) {
  final words = _fold(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  if (words.isEmpty) return activityCatalogue;
  return [
    for (final entry in activityCatalogue)
      if (words.every((word) {
        final haystack = _fold(
          '${entry.ref} ${entry.name} ${programmeArea(entry.area)?.name ?? ''}',
        );
        return RegExp(r'^[\d.]+$').hasMatch(word)
            ? entry.ref.startsWith(word) || haystack.contains(' $word')
            : haystack.contains(word);
      }))
        entry,
  ];
}

/// The 10 sector codes, in the same order as `sarvodayaSectors` (labels).
const sectorCodes = [
  'COMMUNITY_EDUCATION',
  'CHILD_WELLBEING',
  'CULTURE',
  'ECONOMY',
  'GOVERNANCE',
  'HEALTH_AND_NUTRITION',
  'HOUSING_AND_INFRASTRUCTURE',
  'SPIRITUAL_DEVELOPMENT',
  'AGRICULTURE',
  'ENVIRONMENT',
];
