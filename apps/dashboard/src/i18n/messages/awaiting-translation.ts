import { en, type MessageKey } from "./en";

/**
 * English wording added after the last Sinhala and Tamil pass, waiting for the
 * final translation pass under issue #108. The si and ta catalogs show these
 * in English until then; i18n.test.tsx allows exactly these to match English.
 * Remove a key from here when it is translated.
 */
export const AWAITING_TRANSLATION = [
  "act.f.activity",
  "act.f.searchPlaceholder",
  "act.f.searchHint",
  "act.f.noMatch",
  "act.f.other",
  "act.f.otherTitle",
  "act.f.otherNote",
  "act.f.descriptionOptional",
  "act.f.chooseActivity",
  "act.f.otherTitleShort",
  "act.f.otherDescriptionShort",
  "act.f.appliedTitle",
  "act.f.appliedNote",
  "act.f.goesToReview",
  "act.f.area",
  "act.r.eyebrowClassify",
  "act.r.classification",
  "act.r.appliedHint",
  "act.r.otherHint",
  "act.r.legacyHint",
  "act.r.fixed",
  "act.r.addedByYou",
  "act.r.dimension",
  "act.r.sectors",
  "act.r.chooseDimension",
  "act.r.chooseSector",
  "act.r.reference",
  "act.r.notListed",
  "ntf.unavailableTitle",
  "ntf.unavailableBody",
  "ntf.docsOneSociety",
  "ntf.docsShowAll",
  "ntf.reminderRecent",
  "cls.classification",
  "cls.dimension",
  "cls.primary",
  "cls.secondary",
  "cls.primarySector",
  "cls.secondarySectors",
  "cls.sectors",
  "cls.primarySdg",
  "cls.secondarySdgs",
  "cls.sdgs",
  "cls.sectorNumber",
  "cls.otherToClassify",
  "home.yourWork",
  "home.waitingForYou.one",
  "home.waitingForYou.other",
  "act.q.figureWaiting",
] as const satisfies readonly MessageKey[];

type AwaitingKey = (typeof AWAITING_TRANSLATION)[number];

/** The English wording of the keys above, for the si and ta catalogs. */
export const awaitingInEnglish = Object.fromEntries(
  AWAITING_TRANSLATION.map((key) => [key, en[key]]),
) as Record<AwaitingKey, string>;
