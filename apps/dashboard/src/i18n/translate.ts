import { createElement, Fragment, type ReactNode } from "react";

import type { Locale } from "./config";
import type { MessageKey } from "./messages/en";

export type Messages = Record<MessageKey, string>;
type Values = Record<string, string | number>;
/** A key with `.one` and `.other` forms, such as "scope.societies". */
type PluralKey = MessageKey extends infer K ? (K extends `${infer Base}.other` ? Base : never) : never;

export interface Translator {
  (key: MessageKey, values?: Values): string;
  plural(key: PluralKey, count: number, values?: Values): string;
  /** A whole sentence with parts styled inside it, so a translation can move them. */
  rich(key: MessageKey, parts: Record<string, ReactNode>): ReactNode;
  locale: Locale;
}

const fill = (template: string, values: Values = {}) =>
  template.replace(/\{(\w+)\}/g, (match, name: string) => (name in values ? String(values[name]) : match));

const NUMBER_LOCALES: Record<Locale, string> = { en: "en-GB", si: "si-LK", ta: "ta-LK" };

/** Stored values stay as they are; only the display follows the language. */
export const localeTag = (locale: Locale) => NUMBER_LOCALES[locale];

export const formatNumber = (locale: Locale, value: number) => new Intl.NumberFormat(NUMBER_LOCALES[locale]).format(value);

/*
 * Sinhala dates are written here, not by Intl: Chrome ships without Sinhala
 * date data and falls back to English month names, while Node has it, so the
 * same date would read differently on the server and in the browser. These
 * are the Gregorian month names the catalogs already use (ජනවාරි …), in the
 * order Sinhala writes a date: year, month, day.
 */
const SI_MONTHS = ["ජනවාරි", "පෙබරවාරි", "මාර්තු", "අප්‍රේල්", "මැයි", "ජූනි", "ජූලි", "අගෝස්තු", "සැප්තැම්බර්", "ඔක්තෝබර්", "නොවැම්බර්", "දෙසැම්බර්"];
const SI_MONTHS_SHORT = ["ජන", "පෙබ", "මාර්තු", "අප්‍රේල්", "මැයි", "ජූනි", "ජූලි", "අගෝ", "සැප්", "ඔක්", "නොවැ", "දෙසැ"];
const SI_WEEKDAYS = ["ඉරිදා", "සඳුදා", "අඟහරුවාදා", "බදාදා", "බ්‍රහස්පතින්දා", "සිකුරාදා", "සෙනසුරාදා"];
const SI_WEEKDAYS_SHORT = ["ඉරි", "සඳු", "අඟ", "බදා", "බ්‍රහ", "සිකු", "සෙන"];

function sinhalaDate(value: Date, options: Intl.DateTimeFormatOptions): string {
  const { dateStyle, timeStyle, timeZone, hour12 } = options;
  const wanted = {
    year: options.year ?? (dateStyle ? "numeric" : undefined),
    month: options.month ?? (dateStyle === "short" ? "2-digit" : dateStyle === "long" || dateStyle === "full" ? "long" : dateStyle ? "short" : undefined),
    day: options.day ?? (dateStyle ? "numeric" : undefined),
    weekday: options.weekday ?? (dateStyle === "full" ? "long" : undefined),
    hour: options.hour ?? (timeStyle ? "2-digit" : undefined),
    minute: options.minute ?? (timeStyle ? "2-digit" : undefined),
  };
  const parts = Object.fromEntries(
    new Intl.DateTimeFormat("en-GB", { timeZone, year: "numeric", month: "numeric", day: "numeric", hour: "numeric", minute: "2-digit", hourCycle: "h23", weekday: "short" })
      .formatToParts(value)
      .map((part) => [part.type, part.value]),
  ) as Record<string, string>;
  const month = Number(parts.month) - 1;
  const weekday = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"].indexOf(parts.weekday!);
  const date = [
    wanted.year && parts.year,
    wanted.month && (wanted.month === "long" ? SI_MONTHS[month] : wanted.month === "short" || wanted.month === "narrow" ? SI_MONTHS_SHORT[month] : String(month + 1).padStart(wanted.month === "2-digit" ? 2 : 1, "0")),
    wanted.day && (wanted.day === "2-digit" ? parts.day!.padStart(2, "0") : String(Number(parts.day))),
  ].filter(Boolean);
  const text = [wanted.weekday && (wanted.weekday === "long" ? SI_WEEKDAYS[weekday] : SI_WEEKDAYS_SHORT[weekday]), date.join(wanted.month && /\d/.test(String(wanted.month)) ? "-" : " ")]
    .filter(Boolean)
    .join(", ");
  if (!wanted.hour) return text;
  const hour = Number(parts.hour);
  const twelve = hour12 ?? options.hourCycle === "h12";
  const minute = wanted.minute ? `.${parts.minute}` : "";
  const time = twelve ? `${hour < 12 ? "පෙ.ව." : "ප.ව."} ${hour % 12 || 12}${minute}` : `${String(hour).padStart(2, "0")}${minute}`;
  return text ? `${text}, ${time}` : time;
}

/** A date in the language's own month names. */
export const formatDate = (locale: Locale, value: Date, options: Intl.DateTimeFormatOptions) =>
  locale === "si" ? sinhalaDate(value, options) : value.toLocaleDateString(NUMBER_LOCALES[locale], options);

/** A formatter for one set of options, used like Intl.DateTimeFormat but safe for Sinhala. */
export const dateFormatter = (locale: Locale, options: Intl.DateTimeFormatOptions) => ({
  format: (value: Date | number) => (locale === "si" ? sinhalaDate(new Date(value), options) : new Intl.DateTimeFormat(NUMBER_LOCALES[locale], options).format(value)),
});

/** Sri Lanka time, whatever the server's or browser's own time zone. */
export const SRI_LANKA_TIME_ZONE = "Asia/Colombo";

/** A date and time in the language's own words, in Sri Lanka time unless the options say otherwise. */
export const formatDateTime = (locale: Locale, value: Date | string, options: Intl.DateTimeFormatOptions = { dateStyle: "medium", timeStyle: "short" }) =>
  dateFormatter(locale, { timeZone: SRI_LANKA_TIME_ZONE, ...options }).format(typeof value === "string" ? new Date(value) : value);

const SI_LIST_WORD = { conjunction: "සහ", disjunction: "හෝ", unit: "" } as const;

/** "A, B and C" in the language's own words. Chrome has no Sinhala list data either. */
export function formatList(locale: Locale, items: string[], type: Intl.ListFormatType = "conjunction") {
  if (locale !== "si") return new Intl.ListFormat(NUMBER_LOCALES[locale], { type }).format(items);
  if (items.length < 2) return items.join("");
  const word = SI_LIST_WORD[type];
  return `${items.slice(0, -1).join(", ")}${word ? ` ${word} ` : ", "}${items.at(-1)}`;
}

/**
 * An amount in Sri Lankan rupees. "LKR" is an official code, so it stays in
 * Latin letters in every language; only the digits' grouping follows the language.
 */
export const formatCurrency = (locale: Locale, amount: number, { maximumFractionDigits = 2 }: { maximumFractionDigits?: number } = {}) =>
  `LKR ${new Intl.NumberFormat(NUMBER_LOCALES[locale], { maximumFractionDigits }).format(amount)}`;

/** Sri Lanka time, whatever the server's or browser's own time zone. */
export const SRI_LANKA_TIME_ZONE = "Asia/Colombo";

/** A date and time in the language's own words, in Sri Lanka time unless the options say otherwise. */
export const formatDateTime = (locale: Locale, value: Date | string, options: Intl.DateTimeFormatOptions = { dateStyle: "medium", timeStyle: "short" }) =>
  new Intl.DateTimeFormat(NUMBER_LOCALES[locale], { timeZone: SRI_LANKA_TIME_ZONE, ...options }).format(typeof value === "string" ? new Date(value) : value);

/**
 * An amount in Sri Lankan rupees. "LKR" is an official code, so it stays in
 * Latin letters in every language; only the digits' grouping follows the language.
 */
export const formatCurrency = (locale: Locale, amount: number, { maximumFractionDigits = 2 }: { maximumFractionDigits?: number } = {}) =>
  `LKR ${new Intl.NumberFormat(NUMBER_LOCALES[locale], { maximumFractionDigits }).format(amount)}`;

export function createTranslator(messages: Messages, locale: Locale): Translator {
  const t = ((key, values) => fill(messages[key], values)) as Translator;
  t.locale = locale;
  t.plural = (key, count, values) => {
    const form = new Intl.PluralRules(NUMBER_LOCALES[locale]).select(count) === "one" ? "one" : "other";
    return fill(messages[`${key}.${form}` as MessageKey], { count: formatNumber(locale, count), ...values });
  };
  t.rich = (key, parts) =>
    createElement(
      Fragment,
      null,
      ...messages[key].split(/(\{\w+\})/).map((piece, index) => {
        const name = /^\{(\w+)\}$/.exec(piece)?.[1];
        return createElement(Fragment, { key: index }, name && name in parts ? parts[name] : piece);
      }),
    );
  return t;
}
