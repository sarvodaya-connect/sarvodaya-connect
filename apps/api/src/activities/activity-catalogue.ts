import type {
  ActivityCategory,
  ActivityDimension,
} from '../generated/prisma/enums.js';

/**
 * Issue #275: the standard activity catalogue (Social Impact Tracking
 * Methodology v1.1, December 2026). The API keeps its own copy of
 * packages/api-contracts/src/activity-catalogue.ts because it is built and
 * packaged on its own; activity-catalogue.spec.ts checks the two match entry
 * by entry. Kept as one table, one activity per line:
 * reference | dimension | sectors | SDGs | name (as worded in the source).
 * Sectors and SDGs combine the source's primary and secondary columns.
 */
export const ACTIVITY_CATALOGUE_VERSION = '1.1';
export const OTHER_ACTIVITY_REF = 'OTHER';

export interface CatalogueActivity {
  ref: string;
  area: number;
  name: string;
  dimension: ActivityDimension;
  sectors: readonly ActivityCategory[];
  sdgs: readonly number[];
}

const AREAS = `
1|Shramadana And Community Participation
2|Health And Community Welfare
3|Community Infrastructure And Public Facilities
4|Rural Economic Development And Livelihoods
5|Education And Human Resource Development
6|Youth And Children's Development
7|Women's Empowerment
8|Spiritual, Religious And Cultural Development
9|Agricultural Development
10|Environmental Conservation
11|Disaster Management And Relief
12|Support For Vulnerable Groups
13|Leadership Development And Institutional Strengthening
14|Community Development Planning And Coordination
`;

const ACTIVITIES = `
1.1|SOCIAL|HOUSING_AND_INFRASTRUCTURE,HEALTH_AND_NUTRITION|6,3,11|Cleaning Wells, Drains, Roads And Public Areas Through Shramadana Campaigns
1.2|SOCIAL|HOUSING_AND_INFRASTRUCTURE|11,4|Cleaning And Maintaining Temples, Schools, Preschools And Other Community Institutions
2.1|SOCIAL|HEALTH_AND_NUTRITION|3|Organising Blood Donation Campaigns And Medical Clinics
2.2|SOCIAL|HEALTH_AND_NUTRITION,COMMUNITY_EDUCATION|3|Conducting Health Awareness Programmes
2.3|SOCIAL|HEALTH_AND_NUTRITION,COMMUNITY_EDUCATION|3|Providing Counselling Services And Awareness Sessions On Social Issues
2.4|SOCIAL|HEALTH_AND_NUTRITION|3,6|Promoting Sanitation And Preventive Healthcare
3.1|SOCIAL|HOUSING_AND_INFRASTRUCTURE|9,11|Constructing, Improving And Renovating Community Infrastructure
3.2|SOCIAL|HOUSING_AND_INFRASTRUCTURE,COMMUNITY_EDUCATION,CHILD_WELLBEING|11,4|Developing And Maintaining Playgrounds, Libraries, Schools And Public Spaces
4.1|ECONOMIC|ECONOMY|8,1|Promoting Self-Employment And Income-Generating Activities
4.2|ECONOMIC|ECONOMY,COMMUNITY_EDUCATION|4,8|Providing Vocational And Skills Training
4.3|ECONOMIC|ECONOMY|8,1|Facilitating Access To Equipment And Resources For Self-Employment
4.4|ECONOMIC|ECONOMY|8,1|Promoting Savings Groups, Small-Scale Financial Assistance And Entrepreneurship
5.1|SOCIAL|COMMUNITY_EDUCATION,HOUSING_AND_INFRASTRUCTURE|4|Establishing And Maintaining Community Libraries
5.2|SOCIAL|COMMUNITY_EDUCATION,CHILD_WELLBEING|4|Providing Books, Stationery And Educational Materials To Schoolchildren
5.3|SOCIAL|CHILD_WELLBEING,COMMUNITY_EDUCATION|4|Supporting Preschools And Early Childhood Development
5.4|SOCIAL|COMMUNITY_EDUCATION,CHILD_WELLBEING|4|Awarding Scholarships And Educational Assistance To Deserving Students
5.5|SOCIAL|COMMUNITY_EDUCATION|4|Organising Educational Camps And Training Programmes
5.6|SOCIAL|COMMUNITY_EDUCATION|4|Conducting Programmes To Develop Knowledge, Skills And Attitudes
6.1|SOCIAL|CHILD_WELLBEING,GOVERNANCE|16|Establishing And Strengthening Youth And Children's Groups
6.2|SOCIAL|COMMUNITY_EDUCATION,CHILD_WELLBEING|4|Organising Leadership And Personality Development Programmes And Youth Camps
6.3|SOCIAL|CHILD_WELLBEING,CULTURE|3|Conducting Sports, Recreational And Talent Development Activities
6.4|SOCIAL|CHILD_WELLBEING,GOVERNANCE|16|Encouraging Children's Participation In Community Development
7.1|SOCIAL|COMMUNITY_EDUCATION,GOVERNANCE|5|Conducting Leadership And Capacity-Building Programmes For Women
7.2|GOVERNANCE|GOVERNANCE|5,16|Promoting Women's Participation In Community Decision-Making
7.3|ECONOMIC|ECONOMY|5,8,1|Supporting Women's Self-Help Groups And Entrepreneurship
7.4|SOCIAL|COMMUNITY_EDUCATION,ECONOMY|5,4|Conducting Skills Development And Awareness Programmes For Women
8.1|SOCIAL|SPIRITUAL_DEVELOPMENT,CULTURE|3,11|Organising Sil Observance Programmes, Pilgrimages, Dansal, Dana (Almsgiving) And Bodhi Pooja Ceremonies
8.2|SOCIAL|CULTURE,SPIRITUAL_DEVELOPMENT|11,16|Celebrating The Sinhala And Tamil New Year, Vesak And Other Religious And Cultural Occasions
8.3|SOCIAL|CULTURE,SPIRITUAL_DEVELOPMENT|11|Organising Cultural Events, Including Bakthi Gee Programmes And Traditional Festivals
8.4|SOCIAL|SPIRITUAL_DEVELOPMENT,CULTURE|16,10|Promoting Religious Harmony And Mutual Understanding Among Communities
9.1|ECONOMIC|AGRICULTURE,ECONOMY|2|Providing Paddy Seeds And Fertiliser At Concessionary Rates
9.2|ECONOMIC|AGRICULTURE,HEALTH_AND_NUTRITION,ENVIRONMENT|2|Supporting Home Gardening And Organic Farming
9.3|ECONOMIC|AGRICULTURE,COMMUNITY_EDUCATION|2|Conducting Agricultural Awareness And Training Programmes
9.4|ECONOMIC|AGRICULTURE,ENVIRONMENT,HEALTH_AND_NUTRITION|2|Promoting Sustainable Agriculture And Food Security
10.1|SOCIAL|ENVIRONMENT|15,13|Organising Tree-Planting And Reforestation Campaigns
10.2|SOCIAL|ENVIRONMENT,COMMUNITY_EDUCATION|12,13|Conducting Environmental Awareness Programmes
10.3|SOCIAL|ENVIRONMENT,HEALTH_AND_NUTRITION|12,11|Promoting Waste Management And Recycling
10.4|SOCIAL|ENVIRONMENT|15,6,14|Cleaning Riverbanks, Coastal Areas And Other Natural Environments
11.1|SOCIAL|COMMUNITY_EDUCATION,ENVIRONMENT|13,11|Conducting Disaster Preparedness And Awareness Programmes
11.2|SOCIAL|HEALTH_AND_NUTRITION,HOUSING_AND_INFRASTRUCTURE|1,11|Providing Emergency Assistance To Communities Affected By Floods, Landslides And Other Disasters
11.3|SOCIAL|HEALTH_AND_NUTRITION|1,2|Distributing Essential Supplies To Affected Families
11.4|SOCIAL|HOUSING_AND_INFRASTRUCTURE,ECONOMY|11,1|Supporting Post-Disaster Rehabilitation And Recovery
12.1|ECONOMIC|ECONOMY|1,10|Assisting Low-Income Families And Economically Disadvantaged Communities
12.2|SOCIAL|HEALTH_AND_NUTRITION,CHILD_WELLBEING|10,1|Supporting Older Persons, Persons With Disabilities And Orphaned Children
12.3|SOCIAL|HEALTH_AND_NUTRITION,ECONOMY|1,2|Organising Welfare Programmes And Distributing Essential Supplies
13.1|GOVERNANCE|GOVERNANCE,COMMUNITY_EDUCATION|16|Conducting Leadership Training For Executive Committee Members And Office Bearers
13.2|GOVERNANCE|GOVERNANCE,COMMUNITY_EDUCATION|16|Providing Training In Organisational Management, Financial Management And Record-Keeping
13.3|GOVERNANCE|GOVERNANCE|16|Strengthening The Administrative Capacity Of Shramadana Societies
13.4|GOVERNANCE|GOVERNANCE|16|Promoting Transparency, Accountability And Active Membership
14.1|GOVERNANCE|GOVERNANCE|17,16|Coordinating With Government Institutions, Local Authorities, NGOs And Development Partners
14.2|GOVERNANCE|GOVERNANCE,ECONOMY|17|Mobilising Local Resources And Building Partnerships For Development
`;

const lines = (table: string) => table.trim().split('\n');

export const PROGRAMME_AREAS: readonly { number: number; name: string }[] =
  lines(AREAS).map((line) => {
    const [number, name] = line.split('|');
    return { number: Number(number), name: name! };
  });

export const ACTIVITY_CATALOGUE: readonly CatalogueActivity[] = lines(
  ACTIVITIES,
).map((line) => {
  const [ref, dimension, sectors, sdgs, name] = line.split('|') as [
    string,
    ActivityDimension,
    string,
    string,
    string,
  ];
  return {
    ref,
    area: Number(ref.split('.')[0]),
    name,
    dimension,
    sectors: sectors.split(',') as ActivityCategory[],
    sdgs: sdgs.split(',').map(Number),
  };
});

const BY_REF = new Map(ACTIVITY_CATALOGUE.map((entry) => [entry.ref, entry]));

export function catalogueActivity(ref: string | null | undefined) {
  return ref ? BY_REF.get(ref) : undefined;
}
