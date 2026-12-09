import type { AssistantAnswer, AssistantReplyLanguage } from "@sarvodaya-connect/api-contracts";

/**
 * Demonstration mode only: fictional SarvoAI answers to the V5 example
 * questions, so every state can be shown without Amazon Bedrock. The page
 * labels them "Sample data". With demonstration mode off, every question goes
 * to the API (POST /assistant/questions).
 */
const asOf = () => new Date().toISOString();

const KURUNEGALA = {
  financialYears: ["FY 2025/26"],
  district: "Kurunegala",
  currency: "LKR" as const,
  societiesIncluded: 88,
  societiesExcluded: 10,
  excludedReason: "figures not added",
};

const PROFIT_ROWS: [string, string, number, number][] = [
  ["Pahala Kosgama SSS", "Kuliyapitiya East", 612400, 1884000],
  ["Giriulla SSS", "Narammala", 544900, 1402300],
  ["Nikaweratiya SSS", "Nikaweratiya", 498250, 1655700],
  ["Wariyapola North SSS", "Wariyapola", 471800, 1190400],
  ["Maho Ihala SSS", "Maho", 455100, 1322900],
  ["Polgahawela SSS", "Polgahawela", -38600, 962100],
];

export function demoAnswer(
  question: string,
  history: { role: string; text: string }[] = [],
  language: AssistantReplyLanguage = "en",
): AssistantAnswer {
  const q = question.toLowerCase();
  const earlier = history.map((turn) => turn.text.toLowerCase()).join(" ");
  const si = language === "si";

  if (/share capital|savings|loan|asset|cash|bank|කොටස්|ඉතුරුම්|ණය/.test(q)) {
    return {
      kind: "UNSUPPORTED",
      summary: si
        ? "Sarvodaya Connect හි සටහන් වන්නේ සෑම සමිතියකම වාර්ෂික මුළු ලාභය සහ මුළු වියදම් පමණි. කොටස් ප්‍රාග්ධනය, ඉතුරුම්, ණය, වත්කම් හෝ මුදල් ශේෂ සටහන් නොවන බැවින් එයට පිළිතුරු දිය නොහැක."
        : "Sarvodaya Connect records only each society’s total profit and total expenses for the year. Share capital, savings, loans, assets and cash balances are not recorded, so there is nothing to answer from.",
      options: si
        ? ["FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ සාමාන්‍ය ලාභය", "FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ මුළු වියදම්"]
        : ["Average profit in Kurunegala, FY 2025/26", "Total expenses in Kurunegala, FY 2025/26"],
      details: { recordsUsed: [] },
      dataAsOf: asOf(),
    };
  }
  if (/incident|emergency|disaster|flood|landslide|ආපදා|හදිසි|සිදුවීම්/.test(q)) {
    return {
      kind: "UNSUPPORTED",
      summary: si
        ? "හදිසි ආපදා හෝ සිදුවීම් (incidents) වාර්තා පරීක්ෂා කිරීමට දැනට SarvoAI හට ප්‍රවේශය නොමැත. සමිති තොරතුරු, විධායක කමිටුව, වාර්ෂික ලාභ/වියදම්, රෙජිස්ට්‍රාර් ලේඛන හෝ අනුමත ක්‍රියාකාරකම් ගැන අසන්න."
        : "SarvoAI does not currently have access to emergency or incident reports. You can ask about society profiles, Exco members, yearly total profit and expenses, Registrar uploads, or recent approved activities.",
      options: si
        ? ["Pahala Kosgama SSS හි සභාපතිවරයා කවුද?", "FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ සාමාන්‍ය ලාභය"]
        : ["Who is the president of Pahala Kosgama SSS?", "Average profit in Kurunegala, FY 2025/26"],
      details: { recordsUsed: [] },
      dataAsOf: asOf(),
    };
  }
  if (/\bbest\b|හොඳම/.test(q)) {
    return {
      kind: "CLARIFY",
      summary: si
        ? "“හොඳම” යන්නෙන් ඔබ අදහස් කරන්නේ කුමක්ද? එකක් තෝරන්න, නැතහොත් මූල්‍ය වර්ෂය සහ දිස්ත්‍රික්කය සමඟ ප්‍රශ්නය නැවත ලියන්න."
        : "What do you mean by “best”? Pick one, or rewrite the question with a year and a district.",
      options: si
        ? ["FY 2025/26 හි වැඩිම මුළු ලාභය", "A ශ්‍රේණියේ සමිති", "වසර පහක් පුරා LKR 100,000ට වැඩි ලාභය"]
        : ["Highest total profit in FY 2025/26", "Class A societies", "Profit above LKR 100,000 for five years"],
      details: { recordsUsed: [] },
      dataAsOf: asOf(),
    };
  }
  if (/activit|ක්‍රියාකාරකම්|වැඩසටහන්/.test(q)) {
    return {
      kind: "ANSWER",
      summary: si
        ? "Pahala Kosgama SSS (S-104233) හි මෑතකදී අනුමත කළ ක්‍රියාකාරකම් 2ක් සටහන් වී ඇත: 2026 ජනවාරි (Shramadana Road Clearing) සහ 2025 ඔක්තෝබර් (Youth Leadership Workshop). අනුමැතිය ලැබීම පමණින් එය සම්පූර්ණ වී ඇති බව තහවුරු නොවේ."
        : "Pahala Kosgama SSS (S-104233) has 2 recent approved activities recorded: Shramadana Road Clearing (2026-01) and Youth Leadership Workshop (2025-10). Approval does not establish completion.",
      options: [],
      table: {
        columns: ["Society", "Activity", "Plan Date"],
        rows: [
          ["Pahala Kosgama SSS (S-104233)", "Shramadana Road Clearing", "2026-01"],
          ["Pahala Kosgama SSS (S-104233)", "Youth Leadership Workshop", "2025-10"],
        ],
        totalRows: 2,
      },
      details: {
        recordsUsed: ["Society S-104233: recent approved work-plan activities"],
        calculation: "Most recently updated approved activities; approval does not establish completion or outcomes.",
      },
      dataAsOf: asOf(),
    };
  }
  if (q.includes("president") || q.includes("සභාපති")) {
    return {
      kind: "ANSWER",
      summary: si
        ? "Pahala Kosgama SSS (S-104233) හි වත්මන් සභාපතිවරයා A. Jayasekara වේ (පත් කළ දිනය: 14 Jun 2026)."
        : "The president of Pahala Kosgama SSS is A. Jayasekara.",
      options: [],
      table: { columns: ["Society", "Position", "Name", "Appointed"], rows: [["Pahala Kosgama SSS", "President", "A. Jayasekara", "14 Jun 2026"]], totalRows: 1 },
      details: { recordsUsed: ["Exco list · Pahala Kosgama SSS (S-104233)", "Society profile · Kurunegala, Kuliyapitiya East DS"], calculation: "Direct lookup of the President on the current Exco. Contact details and NICs are not shown." },
      dataAsOf: asOf(),
    };
  }
  if (q.includes("mannar") || q.includes("මන්නාරම")) {
    return {
      kind: "NO_MATCH",
      summary: si
        ? "FY 2025/26 සංඛ්‍යාලේඛන ලබා දුන් Mannar දිස්ත්‍රික්කයේ සමිති 15න් කිසිවකට LKR 1,000,000ට වැඩි මුළු ලාභයක් නොතිබුණි. සමිති 1ක් තවම සංඛ්‍යාලේඛන ලබා දී නොමැත."
        : "None of the 15 Mannar societies with FY 2025/26 figures had a total profit above LKR 1,000,000. One society has not added its figure.",
      options: si ? ["LKR 250,000ට වැඩි", "සියලුම දිස්ත්‍රික්ක", "මූල්‍ය වර්ෂය වෙනස් කරන්න"] : ["More than LKR 250,000", "All districts", "Change the year"],
      scope: { financialYears: ["FY 2025/26"], district: "Mannar", currency: "LKR", societiesIncluded: 15, societiesExcluded: 1, excludedReason: "not added" },
      details: { recordsUsed: ["Annual summary · total profit for the year, FY 2025/26 · Mannar"] },
      dataAsOf: asOf(),
    };
  }
  if (q.includes("mullaitivu") || q.includes("මුලතිව්")) {
    return {
      kind: "INCOMPLETE",
      summary: si
        ? "Mullaitivu දිස්ත්‍රික්කයේ සමිති 17න් සංඛ්‍යාලේඛන ලබා දී ඇත්තේ 6ක් පමණි. එය විශ්වාසදායක දිස්ත්‍රික් සාමාන්‍යයක් සඳහා ප්‍රමාණවත් නොවන බැවින් SarvoAI සාමාන්‍යයක් ලබා නොදේ. ඉදිරිපත් කළ සමිති 6යේ සාමාන්‍යය LKR 142,300 වේ — මෙය දිස්ත්‍රික් සාමාන්‍යය නොවේ."
        : "Only 6 of 17 societies have added their figures. That is too few for a reliable district average, so SarvoAI is not giving one. The 6 societies that did submit averaged LKR 142,300 — this is not the district average.",
      options: si ? ["ලබා නොදුන් සමිති 11 පෙන්වන්න", "ඒ වෙනුවට FY 2024/25 ගැන අසන්න"] : ["See the 11 not added", "Ask about FY 2024/25 instead"],
      scope: { financialYears: ["FY 2025/26"], district: "Mullaitivu", currency: "LKR", societiesIncluded: 6, societiesExcluded: 11, excludedReason: "not added" },
      details: { recordsUsed: ["Annual summary · total profit for the year, FY 2025/26 · Mullaitivu"] },
      dataAsOf: asOf(),
    };
  }
  if ((q.includes("highest") || q.includes("වැඩිම")) && (earlier.includes("average profit") || earlier.includes("සාමාන්‍ය") || earlier.includes("ලාභය"))) {
    return {
      kind: "ANSWER",
      summary: si
        ? "FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ වැඩිම මුළු ලාභය වාර්තා කළේ Pahala Kosgama SSS වේ: LKR 612,400."
        : "Pahala Kosgama SSS had the highest total profit: LKR 612,400.",
      options: [],
      scope: KURUNEGALA,
      table: { columns: ["Society", "DS Division", "Total Profit FY 2025/26 (LKR)"], rows: PROFIT_ROWS.slice(0, 5).map(([name, ds, profit]) => [name, ds, profit]), totalRows: 88 },
      details: { recordsUsed: ["Annual summary · total profit for the year, FY 2025/26 · the same 88 Kurunegala societies"], calculation: "Societies ordered by total profit for FY 2025/26, highest first." },
      dataAsOf: asOf(),
    };
  }
  if (q.includes("average") || q.includes("සාමාන්‍ය")) {
    return {
      kind: "ANSWER",
      summary: si
        ? "FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ සමිති 88ක සාමාන්‍ය වාර්ෂික මුළු ලාභය සමිතියකට LKR 298,400 වේ (සමිති 10ක සංඛ්‍යාලේඛන ලබා දී නොමැත)."
        : "The average total profit for the year was LKR 298,400 per society across 88 Kurunegala societies in FY 2025/26.",
      options: [],
      scope: KURUNEGALA,
      table: { columns: ["Society", "DS Division", "Total Profit FY 2025/26 (LKR)", "Total Expenses FY 2025/26 (LKR)"], rows: PROFIT_ROWS, totalRows: 88 },
      details: {
        recordsUsed: ["Annual summary · total profit for the year, entered by the Society Officer or SPC", "Society profile · district and status (98 active in Kurunegala)"],
        calculation: "LKR 26,259,200 combined profit ÷ 88 societies = LKR 298,400. Rounded to the nearest LKR 100. A society with a loss counts as a negative profit.",
      },
      dataAsOf: asOf(),
    };
  }
  if (/more than lkr 100,000|above lkr 100,000|100,000 profit|100,000/.test(q)) {
    if (!/each of the five years|in each|every year|සෑම වසරකම/.test(q + " " + earlier)) {
      return {
        kind: "CLARIFY",
        summary: si
          ? "පිළිතුරු දීමට පෙර — ඔබ අදහස් කරන්නේ කුමන අර්ථයද? “පසුගිය වසර පහ තුළ LKR 100,000ට වැඩි ලාභය” ආකාර තුනකින් ගණනය කළ හැක."
          : "Before I answer — which do you mean? “More than LKR 100,000 profit in the last five years” can be read in three ways.",
        options: si
          ? ["වසර පහේ සෑම වසරකම LKR 100,000ට වැඩි", "වසර පහෙන් අවම වශයෙන් එක් වසරක LKR 100,000ට වැඩි", "වසර පහම එකතු කළ විට LKR 100,000ට වැඩි"]
          : ["More than LKR 100,000 in each of the five years", "More than LKR 100,000 in at least one of the five years", "More than LKR 100,000 combined over the five years"],
        details: { recordsUsed: [] },
        dataAsOf: asOf(),
      };
    }
    return {
      kind: "ANSWER",
      summary: si
        ? "FY 2021/22 සිට FY 2025/26 දක්වා වසර පහේ සෑම වසරකම LKR 100,000ට වැඩි මුළු ලාභයක් ලැබූ සමිති 187ක් ඇත (සමිති 214ක වසරක හෝ වැඩි ගණනක සංඛ්‍යාලේඛන අඩු බැවින් ඇතුළත් කර නොමැත)."
        : "187 societies had a total profit above LKR 100,000 in each of the five years from FY 2021/22 to FY 2025/26.",
      options: [],
      scope: { financialYears: ["FY 2021/22", "FY 2022/23", "FY 2023/24", "FY 2024/25", "FY 2025/26"], currency: "LKR", societiesIncluded: 862, societiesExcluded: 214, excludedReason: "a year missing" },
      table: {
        columns: ["Society", "District", "FY 21/22", "FY 22/23", "FY 23/24", "FY 24/25", "FY 25/26"],
        rows: [
          ["Pahala Kosgama SSS", "Kurunegala", 402100, 455800, 511300, 580200, 612400],
          ["Haputale SSS", "Badulla", 188400, 204900, 176300, 231000, 249600],
          ["Giriulla SSS", "Kurunegala", 301200, 322000, 398500, 470100, 544900],
        ],
        totalRows: 187,
      },
      details: { recordsUsed: ["Annual summary · total profit for the year, FY 2021/22 to FY 2025/26"], calculation: "Societies above LKR 100,000 in every one of the five years. 214 societies are missing a figure for at least one year, so SarvoAI cannot say whether they qualify; they are not counted." },
      dataAsOf: asOf(),
    };
  }
  if (/not (submitted|added)|missing|ලබා දී නැති|අඩු/.test(q)) {
    return {
      kind: "ANSWER",
      summary: si
        ? "FY 2025/26 සඳහා මුළු ලාභය සහ මුළු වියදම් තවම ඉදිරිපත් කර නොමැති සමිති 108ක් ඇත (අවසන් දිනය: 30 Sep 2026)."
        : "108 societies have not submitted their total profit and total expenses for FY 2025/26. The due date was 30 Sep 2026.",
      options: [],
      scope: { financialYears: ["FY 2025/26"], societiesIncluded: 1076 },
      table: {
        columns: ["Society", "District", "Missing"],
        rows: [
          ["Mullaitivu Town SSS", "Mullaitivu", "Both figures"],
          ["Hangurankatha SSS", "Nuwara Eliya", "Total expenses"],
          ["Thambuttegama SSS", "Anuradhapura", "Both figures"],
        ],
        totalRows: 108,
      },
      details: { recordsUsed: ["Annual summary status · FY 2025/26 · all 25 districts, 1,076 active societies"] },
      dataAsOf: asOf(),
    };
  }
  return {
    kind: "UNSUPPORTED",
    summary: si
      ? "මෙම ආදර්ශන ප්‍රකාරය පිළිතුරු දෙන්නේ උදාහරණ ප්‍රශ්නවලට පමණි. ආදර්ශන ප්‍රකාරය අක්‍රිය කළ විට SarvoAI සමිති වාර්තාවලින් සෘජුවම පිළිතුරු සපයයි."
      : "This demonstration only answers the example questions. With demonstration mode off, SarvoAI answers from the society records.",
    options: si
      ? ["Pahala Kosgama SSS හි සභාපතිවරයා කවුද?", "FY 2025/26 සඳහා Kurunegala දිස්ත්‍රික්කයේ සාමාන්‍ය ලාභය කීයද?"]
      : ["Who is the president of Pahala Kosgama SSS?", "What was the average profit for societies in Kurunegala in FY 2025/26?"],
    details: { recordsUsed: [] },
    dataAsOf: asOf(),
  };
}
