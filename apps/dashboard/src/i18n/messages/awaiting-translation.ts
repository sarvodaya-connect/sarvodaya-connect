import { en, type MessageKey } from "./en";

/**
 * English wording added after the last Sinhala and Tamil pass, waiting for the
 * final translation pass under issue #108. The si and ta catalogs show these
 * in English until then; i18n.test.tsx allows exactly these to match English.
 * Remove a key from here when it is translated.
 */
export const AWAITING_TRANSLATION: readonly MessageKey[] = [];

type AwaitingKey = MessageKey;

/** The English wording of the keys above, for the si and ta catalogs. */
export const awaitingInEnglish = Object.fromEntries(
  AWAITING_TRANSLATION.map((key) => [key, en[key]]),
) as Partial<Record<AwaitingKey, string>>;
