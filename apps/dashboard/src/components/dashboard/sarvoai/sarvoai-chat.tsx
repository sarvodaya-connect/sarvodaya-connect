"use client";

import Link from "next/link";
import { useEffect, useRef, useState, useTransition } from "react";

import type { AssistantAnswer, AssistantReplyLanguage, AssistantTurn } from "@sarvodaya-connect/api-contracts";

import { askSarvoAi, type SarvoAiResult } from "@/app/(dashboard)/sarvoai/actions";
import { primaryButtonClass, secondaryButtonClass } from "@/components/dashboard/data-states";
import { Icon } from "@/components/dashboard/icon";
import { Pill } from "@/components/dashboard/ui/pill";
import type { Locale } from "@/i18n/config";
import { useI18n } from "@/i18n/provider";
import { formatDate, formatDateTime, formatNumber, type Translator } from "@/i18n/translate";

import { SARVOAI_EXAMPLES, SARVOAI_NEVER, SARVOAI_USES } from "./examples";

type Turn = { id: number; question: string; language: AssistantReplyLanguage; result?: SarvoAiResult; stopped?: boolean };
type Recent = { question: string; at: string };

const REPLY_LANGUAGE_OPTIONS: readonly { code: AssistantReplyLanguage; label: string }[] = [
  { code: "en", label: "English" },
  { code: "si", label: "සිංහල" },
];

/** Defaults SarvoAI's reply language to the dashboard language when supported by SarvoAI. */
export function defaultReplyLanguage(locale: Locale): AssistantReplyLanguage {
  return locale === "si" ? "si" : "en";
}

function ReplyLanguageSelector({
  disabled,
  onChange,
  tone,
  value,
}: {
  disabled: boolean;
  onChange: (language: AssistantReplyLanguage) => void;
  tone: "dark" | "light";
  value: AssistantReplyLanguage;
}) {
  const { locale, t } = useI18n();
  const wrapperClass =
    tone === "dark"
      ? "inline-flex items-center rounded-full border border-white/25 bg-white/10 p-0.5"
      : "inline-flex items-center rounded-full border border-line bg-[#f4f5f1] p-0.5";
  return (
    <div aria-label={t("ai.replyLanguage")} className="inline-flex items-center gap-2" role="group">
      <span className={`text-[11px] font-medium ${tone === "dark" ? "text-white/80" : "text-muted"}`}>{t("ai.replyIn")}</span>
      <div className={wrapperClass}>
        {REPLY_LANGUAGE_OPTIONS.map((option) => {
          const active = value === option.code;
          const buttonClass =
            tone === "dark"
              ? active
                ? "bg-white text-brand-forest"
                : "text-white/90 hover:text-white"
              : active
                ? "bg-brand-forest text-white"
                : "text-ink-soft hover:text-ink";
          return (
            <button
              aria-pressed={active}
              className={`rounded-full px-2.5 py-0.5 text-[11px] font-semibold transition-colors ${buttonClass}`}
              disabled={disabled}
              key={option.code}
              lang={option.code}
              onClick={() => onChange(option.code)}
              type="button"
            >
              {option.label}
            </button>
          );
        })}
      </div>
      {/* SarvoAI answers in English or Sinhala only; Tamil answers need separate work (docs/localization.md). */}
      {locale === "ta" && <span className={`text-[11px] ${tone === "dark" ? "text-white/80" : "text-muted"}`}>{t("ai.noTamil")}</span>}
    </div>
  );
}

const RECENT_LIMIT = 5;
const recentKey = (viewerId: string) => `sarvoai.recent.${viewerId}`;

function readRecent(viewerId: string): Recent[] {
  try {
    const stored = JSON.parse(window.localStorage.getItem(recentKey(viewerId)) ?? "[]");
    return Array.isArray(stored) ? stored.slice(0, RECENT_LIMIT) : [];
  } catch {
    return [];
  }
}

function saveRecent(viewerId: string, question: string): Recent[] {
  const next = [{ question, at: new Date().toISOString() }, ...readRecent(viewerId).filter((item) => item.question !== question)].slice(0, RECENT_LIMIT);
  try {
    window.localStorage.setItem(recentKey(viewerId), JSON.stringify(next));
  } catch {
    // Private windows may refuse storage; the list is only a convenience.
  }
  return next;
}

function when(value: string, t: Translator) {
  const date = new Date(value);
  const today = new Date();
  const days = Math.floor((today.setHours(0, 0, 0, 0) - new Date(value).setHours(0, 0, 0, 0)) / 86_400_000);
  if (days === 0) return t("home.today");
  if (days === 1) return t("ai.yesterday");
  return formatDate(t.locale, date, { day: "numeric", month: "short" });
}

const format = (value: string | number | null, t: Translator) =>
  value === null ? "—" : typeof value === "number" ? formatNumber(t.locale, value) : value;

const societies = (count: number, t: Translator) => t.plural("ai.societies", count, { count: formatNumber(t.locale, count) });

/** The badges under an answer: year, district, currency, included and left out. */
function ScopeChips({ answer }: { answer: AssistantAnswer }) {
  const { t } = useI18n();
  const scope = answer.scope;
  if (!scope) return null;
  const chip = "rounded-full px-2.5 py-0.5 text-[11px] font-semibold";
  return (
    <ul aria-label={t("ai.covers")} className="mt-2 flex flex-wrap gap-1.5">
      {scope.financialYears.length > 0 && (
        <li className={`${chip} bg-[#e5eef8] text-[#315d88]`}>
          {scope.financialYears.length > 2 ? `${scope.financialYears[0]} – ${scope.financialYears.at(-1)}` : scope.financialYears.join(", ")}
        </li>
      )}
      <li className={`${chip} bg-[#e6f0e7] text-[#26744b]`}>{scope.district ? t("acc.scope.district", { district: scope.district }) : t("ai.allDistricts")}</li>
      {scope.currency && <li className={`${chip} bg-[#f0f1ee] text-ink-soft`}>{scope.currency}</li>}
      {scope.societiesIncluded !== undefined && (
        <li className={`${chip} bg-[#e6f0e7] text-[#26744b]`}>{t("ai.included", { societies: societies(scope.societiesIncluded, t) })}</li>
      )}
      {scope.societiesExcluded ? (
        <li className={`${chip} bg-[#fff5d9] text-[#7a5a00]`}>
          {t("ai.excludedCount", { count: formatNumber(t.locale, scope.societiesExcluded) })}{scope.excludedReason ? ` · ${scope.excludedReason}` : ""}
        </li>
      ) : null}
    </ul>
  );
}

/** V5 D44 / M84: "How was this answered?" — what was read, what was left out and how it was worked out. */
function HowAnswered({ answer, onClose, question, sample }: { answer: AssistantAnswer; onClose: () => void; question: string; sample: boolean }) {
  const closeRef = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    closeRef.current?.focus();
    const onKey = (event: KeyboardEvent) => event.key === "Escape" && onClose();
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [onClose]);
  const { t } = useI18n();
  const scope = answer.scope;
  const rows: [string, string][] = [
    ...(scope?.financialYears.length ? [[t("ai.row.year"), scope.financialYears.join(", ")] as [string, string]] : []),
    [t("acc.district"), scope?.district ?? (scope ? t("ai.allDistricts") : "—")],
    ...(scope?.currency ? [[t("ai.row.currency"), t("ai.row.currencyValue")] as [string, string]] : []),
    [t("ai.row.records"), answer.details.recordsUsed.length ? answer.details.recordsUsed.join("; ") : t("ai.row.noRecords")],
    ...(scope?.societiesIncluded !== undefined ? [[t("ai.row.included"), societies(scope.societiesIncluded, t)] as [string, string]] : []),
    ...(scope?.societiesExcluded
      ? [[t("ai.row.excluded"), t("ai.row.excludedValue", { societies: societies(scope.societiesExcluded, t), reason: scope.excludedReason ? ` (${scope.excludedReason})` : "" })] as [string, string]]
      : []),
    [t("ai.row.asOf"), formatDateTime(t.locale, answer.dataAsOf)],
  ];
  return (
    <div className="fixed inset-0 z-50 flex justify-end bg-black/30" onClick={onClose} role="presentation">
      <section
        aria-labelledby="how-answered-title"
        aria-modal="true"
        className="h-full w-full max-w-[420px] overflow-y-auto bg-surface p-5 shadow-xl"
        onClick={(event) => event.stopPropagation()}
        role="dialog"
      >
        <div className="flex items-start justify-between gap-3">
          <div>
            <h2 className="text-[17px] font-bold text-ink" id="how-answered-title">{t("ai.how")}</h2>
            <p className="mt-0.5 text-[12px] text-muted">{question}</p>
            <p className="mt-2 flex gap-1.5">
              {sample && <Pill tone="preview">{t("ai.sample")}</Pill>}
              <Pill tone="inactive">{t("ai.hqOnly")}</Pill>
            </p>
          </div>
          <button aria-label={t("acc.close")} className="rounded p-1 text-ink-soft hover:bg-[#f0f1ee]" onClick={onClose} ref={closeRef} type="button">
            <Icon className="size-5" name="close" />
          </button>
        </div>
        <dl className="mt-4 divide-y divide-line-soft border-y border-line-soft text-[12px]">
          {rows.map(([label, value]) => (
            <div className="grid grid-cols-[130px_1fr] gap-3 py-2.5" key={label}>
              <dt className="text-muted">{label}</dt>
              <dd className="text-ink">{value}</dd>
            </div>
          ))}
        </dl>
        {Boolean(answer.details.sources?.length) && (
          <div className="mt-4 text-[12px]">
            <h3 className="font-bold text-ink">{t("ai.sources")}</h3>
            <ul className="mt-2 space-y-2">
              {answer.details.sources?.filter((source) => /^\/(?:societies\/[0-9a-f-]{36}(?:\/(?:documents|exco|work-plan|grade))?|requests|reviews)$/i.test(source.href)).map((source) => (
                <li key={source.href}>
                  <Link className="text-brand-leaf underline" href={source.href} prefetch={false}>{source.label}</Link>
                  {source.updatedAt && <span className="mt-0.5 block text-muted">{t("ai.recordUpdated", { at: formatDateTime(t.locale, source.updatedAt) })}</span>}
                </li>
              ))}
            </ul>
          </div>
        )}
        {answer.details.calculation && (
          <div className="mt-4 rounded-lg bg-[#eef6ef] p-3 text-[12px] text-ink">
            <p className="font-bold">{t("ai.calculation")}</p>
            <p className="mt-1">{answer.details.calculation}</p>
          </div>
        )}
        <p className="mt-4 flex gap-2 rounded-lg border border-line bg-[#f4f5f1] p-3 text-[11px] text-ink-soft">
          <Icon className="mt-0.5 size-3.5 shrink-0" name="help" />
          {t("ai.onlyTotals")}
        </p>
      </section>
    </div>
  );
}

function AnswerCard({
  answer,
  language,
  onAsk,
  onDetails,
  onRefine,
  sample,
}: {
  answer: AssistantAnswer;
  language: AssistantReplyLanguage;
  onAsk: (text: string) => void;
  onDetails: () => void;
  onRefine: () => void;
  sample: boolean;
}) {
  const { t } = useI18n();
  const [choice, setChoice] = useState(0);
  const [copied, setCopied] = useState(false);
  const optionChips = (label?: string) =>
    answer.options.length > 0 && (
      <div className="mt-3">
        {label && <p className="mb-1.5 text-[12px] font-semibold text-ink">{label}</p>}
        <div className="flex flex-wrap gap-1.5">
          {answer.options.map((option) => (
            <button className="rounded-full border border-line bg-surface px-3 py-1 text-[12px] leading-relaxed text-ink hover:border-brand-forest" key={option} lang={language} onClick={() => onAsk(option)} type="button">
              {option}
            </button>
          ))}
        </div>
      </div>
    );

  if (answer.kind === "CLARIFY") {
    // V5 D46 "Which do you mean?" (choices to pick) and D48 unclear question (chips).
    const isChoice = answer.options.length >= 2 && answer.options.length <= 4 && /which do you mean|කුමන අර්ථයද/i.test(answer.summary);
    return (
      <div className="rounded-card border border-line bg-surface p-4">
        <p className="flex items-start gap-2 text-[13px] leading-relaxed text-ink" lang={language}>
          <Icon className="mt-0.5 size-4 shrink-0 text-[#315d88]" name="help" />
          <span>{answer.summary}</span>
        </p>
        {isChoice ? (
          <>
            <fieldset className="mt-3 space-y-2">
              <legend className="sr-only">{t("ai.whichMean")}</legend>
              {answer.options.map((option, index) => (
                <label
                  className={`flex cursor-pointer items-center gap-3 rounded-lg border px-3 py-2.5 text-[12px] font-semibold leading-relaxed text-ink ${index === choice ? "border-brand-forest bg-[#eef6ef]" : "border-line"}`}
                  key={option}
                  lang={language}
                >
                  <input checked={index === choice} className="accent-[var(--brand-forest)]" name="clarify" onChange={() => setChoice(index)} type="radio" />
                  {option}
                </label>
              ))}
            </fieldset>
            <div className="mt-3 flex flex-wrap gap-2">
              <button className={primaryButtonClass} onClick={() => onAsk(answer.options[choice]!)} type="button">
                <Icon className="size-4" name="check" />
                {t("ai.answerWithThis")}
              </button>
              <button className={secondaryButtonClass} onClick={onRefine} type="button">{t("ai.rewrite")}</button>
            </div>
          </>
        ) : (
          optionChips()
        )}
      </div>
    );
  }

  const tone =
    answer.kind === "INCOMPLETE"
      ? { box: "border-[#ecd9a0] bg-[#fffaf0]", icon: "alert" as const, iconTone: "text-[#8a6100]", title: undefined }
      : answer.kind === "NO_MATCH"
        ? { box: "border-line bg-surface", icon: "search" as const, iconTone: "text-brand-forest", title: t("ai.noMatch") }
        : answer.kind === "UNSUPPORTED"
          ? { box: "border-line bg-surface", icon: "help" as const, iconTone: "text-ink-soft", title: t("ai.cannotAnswer") }
          : null;

  if (tone) {
    return (
      <div className={`rounded-card border p-4 ${tone.box}`}>
        <div className="flex items-start gap-3">
          <span className={`mt-0.5 grid size-8 shrink-0 place-items-center rounded-full bg-[#f0f1ee] ${tone.iconTone}`}>
            <Icon className="size-4" name={tone.icon} />
          </span>
          <div className="min-w-0">
            {tone.title && <p className="text-[14px] font-bold text-ink">{tone.title}</p>}
            <p className={`text-[13px] leading-relaxed ${answer.kind === "INCOMPLETE" ? "font-semibold" : ""} text-ink`} lang={language}>{answer.summary}</p>
            <ScopeChips answer={answer} />
            {sample && <p className="mt-2"><Pill tone="preview">{t("ai.sample")}</Pill></p>}
            {optionChips(answer.kind === "NO_MATCH" ? t("ai.tryInstead") : answer.kind === "UNSUPPORTED" ? t("ai.youCouldAsk") : undefined)}
            {answer.kind !== "UNSUPPORTED" && answer.details.recordsUsed.length > 0 && (
              <button className="mt-3 flex items-center gap-1 text-[12px] font-semibold text-brand-forest" onClick={onDetails} type="button">
                <Icon className="size-3.5" name="help" />
                {t("ai.how")}
              </button>
            )}
          </div>
        </div>
      </div>
    );
  }

  const table = answer.table;
  return (
    <div className="rounded-card border border-line bg-surface p-4">
      <p className="text-[14px] leading-relaxed text-ink" lang={language}>{answer.summary}</p>
      <ScopeChips answer={answer} />
      {answer.scope?.societiesIncluded !== undefined && (
        <ul className="mt-3 grid auto-rows-fr gap-2 sm:grid-cols-2">
          <li className="flex h-full flex-col rounded-tile border border-[#cfe3d3] bg-[#eef6ef] px-3 py-2">
            <span className="text-[11px] text-brand-forest">{t("ai.row.included")}</span>
            <strong className="text-[20px] text-ink">{societies(answer.scope.societiesIncluded, t)}</strong>
            <span className="text-[10px] text-muted">{answer.scope.financialYears.join(", ")}</span>
          </li>
          <li className={`flex h-full flex-col rounded-tile border px-3 py-2 ${answer.scope.societiesExcluded ? "border-[#ecd9a0] bg-[#fffaf0]" : "border-line bg-surface"}`}>
            <span className="text-[11px] text-[#8a6100]">{t("ai.notIncluded")}</span>
            <strong className="text-[20px] text-ink">{societies(answer.scope.societiesExcluded ?? 0, t)}</strong>
            <span className="text-[10px] text-muted">{answer.scope.excludedReason ?? t("ai.noneLeftOut")}</span>
          </li>
        </ul>
      )}
      {table && table.rows.length > 0 && (
        <div className="mt-3 overflow-x-auto rounded-lg border border-line-soft">
          <table className="w-full text-left text-[12px]">
            <caption className="sr-only">{t("ai.tableCaption")}</caption>
            <thead className="bg-[#f2f4f0] text-[11px] text-muted">
              <tr>{table.columns.map((column) => <th className="px-3 py-2 font-medium" key={column} scope="col">{column}</th>)}</tr>
            </thead>
            <tbody className="divide-y divide-line-soft">
              {table.rows.map((row, index) => (
                <tr key={index}>
                  {row.map((cell, cellIndex) => (
                    <td className={`px-3 py-2 ${cellIndex === 0 ? "font-semibold text-ink" : "text-ink-soft"} ${typeof cell === "number" && cell < 0 ? "text-[#a8312a]" : ""}`} key={cellIndex}>
                      {format(cell, t)}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
          <p className="border-t border-line-soft px-3 py-2 text-[11px] text-muted">
            {t("ai.showing", { shown: formatNumber(t.locale, table.rows.length), total: formatNumber(t.locale, table.totalRows) })}
          </p>
        </div>
      )}
      <div className="mt-3 flex flex-wrap items-center gap-4 text-[12px]">
        <button className="flex items-center gap-1 font-semibold text-brand-forest" onClick={onDetails} type="button">
          <Icon className="size-3.5" name="help" />
          {t("ai.how")}
        </button>
        <button className="text-ink-soft hover:text-ink" onClick={onRefine} type="button">{t("ai.refine")}</button>
        <button
          className="text-ink-soft hover:text-ink"
          onClick={() => {
            void navigator.clipboard?.writeText(answer.summary).then(() => setCopied(true));
          }}
          type="button"
        >
          {copied ? t("ai.copied") : t("ai.copy")}
        </button>
        {sample && <span className="ml-auto"><Pill tone="preview">{t("ai.sample")}</Pill></span>}
      </div>
    </div>
  );
}

function Failure({ onRetry, result }: { onRetry: () => void; result: Extract<SarvoAiResult, { ok: false }> }) {
  const { t } = useI18n();
  // The API writes these in English, with dates; other languages show them marked as English (docs/localization.md).
  const apiMessage = <p className="text-[12px] text-ink-soft" lang="en">{result.message}</p>;
  if (result.status === 403) {
    return (
      <div className="rounded-card border border-line bg-surface p-4" role="alert">
        <p className="text-[14px] font-bold text-ink">{t("ai.f.hqOnly")}</p>
        <p className="text-[12px] text-ink-soft">{t("ai.f.hqOnlyBody")}</p>
      </div>
    );
  }
  if (result.status === 429) {
    // The API's own wording, with the date SarvoAI is available again (issue #96).
    return (
      <div className="rounded-card border border-[#ecd9a0] bg-[#fffaf0] p-4" role="alert">
        <p className="text-[14px] font-bold text-ink">{t("ai.f.limit")}</p>
        {apiMessage}
        <div className="mt-3">
          <Link className={secondaryButtonClass} href="/reports">{t("ai.f.openReports")}</Link>
        </div>
      </div>
    );
  }
  if (result.status === 503 && /paused/i.test(result.message)) {
    // Asking again cannot help until the spending settings are reviewed (issue #96).
    return (
      <div className="rounded-card border border-[#ecd9a0] bg-[#fffaf0] p-4" role="alert">
        <p className="text-[14px] font-bold text-ink">{t("ai.f.paused")}</p>
        {apiMessage}
        <div className="mt-3">
          <Link className={secondaryButtonClass} href="/reports">{t("ai.f.openReports")}</Link>
        </div>
      </div>
    );
  }
  if (result.status === 400) {
    return (
      <div className="rounded-card border border-line bg-surface p-4" role="alert">
        <p className="text-[13px] text-ink">{result.message}</p>
      </div>
    );
  }
  return (
    <div className="rounded-card border border-[#f0cfcb] bg-surface p-4" role="alert">
      <div className="flex items-start gap-3">
        <span className="grid size-8 shrink-0 place-items-center rounded-full bg-danger-bg text-danger-text">
          <Icon className="size-4" name="error" />
        </span>
        <div>
          <p className="text-[14px] font-bold text-ink">{t("ai.f.unavailable")}</p>
          <p className="text-[12px] text-ink-soft">
            {result.status === 503 && /switched on/i.test(result.message) ? t("ai.f.off") : t("ai.f.kept")}
          </p>
          <div className="mt-3 flex flex-wrap gap-2">
            <button className={primaryButtonClass} onClick={onRetry} type="button">
              <Icon className="size-4" name="refresh" />
              {t("n.tryAgain")}
            </button>
            <Link className={secondaryButtonClass} href="/reports">{t("ai.f.openReports")}</Link>
          </div>
        </div>
      </div>
    </div>
  );
}

function Mark() {
  return (
    <span aria-hidden className="grid size-8 shrink-0 place-items-center rounded-full bg-brand-forest text-[#f3c44e]">
      <Icon className="size-4" name="sparkle" />
    </span>
  );
}

/** V5 D40–D49f: SarvoAI for HQ. Every question goes to the API, which allows HQ only. */
export function SarvoAiChat({ demo, initialQuestion, viewerId, viewerInitials }: { demo: boolean; initialQuestion?: string; viewerId: string; viewerInitials: string }) {
  const { locale, t } = useI18n();
  const [overrideLanguage, setOverrideLanguage] = useState<AssistantReplyLanguage | null>(null);
  const replyLanguage: AssistantReplyLanguage = overrideLanguage ?? defaultReplyLanguage(locale);
  const [turns, setTurns] = useState<Turn[]>([]);
  const [input, setInput] = useState("");
  const [recent, setRecent] = useState<Recent[]>([]);
  const [details, setDetails] = useState<{ answer: AssistantAnswer; question: string; sample: boolean } | null>(null);
  const [, startTransition] = useTransition();
  const nextId = useRef(1);
  const inputRef = useRef<HTMLInputElement>(null);
  const started = useRef(false);

  useEffect(() => setRecent(readRecent(viewerId)), [viewerId]);

  // The last question is still waiting for its answer (and was not stopped).
  const working = Boolean(turns.at(-1) && !turns.at(-1)!.result && !turns.at(-1)!.stopped);

  const history = (upTo: Turn[]): AssistantTurn[] =>
    upTo.flatMap((turn) =>
      turn.result?.ok ? [{ role: "user" as const, text: turn.question }, { role: "assistant" as const, text: turn.result.answer.summary }] : [],
    );

  function ask(text: string, base = turns, language = replyLanguage) {
    const question = text.trim();
    if (question.length < 3 || working) return;
    const id = nextId.current++;
    const earlier = history(base);
    setTurns([...base, { id, question, language }]);
    setInput("");
    setRecent(saveRecent(viewerId, question));
    startTransition(async () => {
      const result = await askSarvoAi(question, earlier, language);
      setTurns((current) => current.map((turn) => (turn.id === id && !turn.stopped ? { ...turn, result } : turn)));
    });
  }

  useEffect(() => {
    if (initialQuestion && !started.current) {
      started.current = true;
      ask(initialQuestion, [], replyLanguage);
    }
    // Run once for a question passed from the D02 bar.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [initialQuestion]);

  const edit = (question: string) => {
    setInput(question);
    inputRef.current?.focus();
  };

  const askBox = (placeholder: string, big = false) => (
    <form
      className={`flex items-center gap-2 rounded-card border bg-surface ${big ? "px-4 py-2.5" : "px-3 py-2"} ${input ? "border-brand-forest" : "border-line"}`}
      onSubmit={(event) => {
        event.preventDefault();
        ask(input);
      }}
    >
      <Icon className="size-4 shrink-0 text-[#c58a00]" name="sparkle" />
      <label className="sr-only" htmlFor="sarvoai-question">{t("shell.ask", { brand: "SarvoAI" })}</label>
      <input
        className="min-w-0 flex-1 bg-transparent text-[13px] text-ink outline-none placeholder:text-muted"
        disabled={Boolean(working)}
        id="sarvoai-question"
        maxLength={500}
        onChange={(event) => setInput(event.target.value)}
        placeholder={working ? t("ai.waiting") : placeholder}
        ref={inputRef}
        value={input}
      />
      {working ? (
        <button
          className={secondaryButtonClass}
          onClick={() => setTurns((current) => current.map((turn, index) => (index === current.length - 1 ? { ...turn, stopped: true } : turn)))}
          type="button"
        >
          <span aria-hidden className="size-2.5 rounded-sm border-2 border-current" />
          {t("ai.stop")}
        </button>
      ) : (
        <button className={primaryButtonClass} disabled={input.trim().length < 3} type="submit">
          <Icon className="size-4" name="mail" />
          {t("n.ask")}
        </button>
      )}
    </form>
  );

  const side = (
    <aside className="flex flex-col gap-4">
      <section aria-labelledby="try-asking" className="rounded-card border border-line bg-surface p-4">
        <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest" id="try-asking">{t("ai.tryAsking")}</p>
        <ul className="mt-2 divide-y divide-line-soft">
          {SARVOAI_EXAMPLES.map((example) => (
            <li key={example.question}>
              <button className="flex w-full items-start gap-3 py-2.5 text-left text-[12px] text-ink hover:text-brand-forest" disabled={Boolean(working)} onClick={() => ask(t(example.question))} type="button">
                <span aria-hidden className={`grid size-7 shrink-0 place-items-center rounded-md ${example.tone}`}><Icon className="size-3.5" name={example.icon} /></span>
                {t(example.question)}
              </button>
            </li>
          ))}
        </ul>
      </section>
      <section aria-labelledby="sarvoai-uses" className="rounded-card border border-line bg-surface p-4">
        <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest" id="sarvoai-uses">{t("ai.uses")}</p>
        <ul className="mt-2 space-y-1.5 text-[12px] text-ink">
          {SARVOAI_USES.map((item) => (
            <li className="flex items-center gap-2" key={item}><Icon className="size-3.5 text-brand-forest" name="success" />{t(item)}</li>
          ))}
        </ul>
        <p className="mt-3 rounded-lg bg-[#f2f4f0] p-2.5 text-[11px] text-ink-soft"><strong className="block text-ink">{t("ai.never")}</strong>{t(SARVOAI_NEVER)}</p>
      </section>
      <section aria-labelledby="recent-questions" className="rounded-card border border-line bg-surface p-4">
        <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest" id="recent-questions">{t("ai.recent")}</p>
        {recent.length === 0 ? (
          <p className="mt-2 text-[12px] text-muted">{t("ai.recentEmpty")}</p>
        ) : (
          <ul className="mt-2 divide-y divide-line-soft">
            {recent.map((item) => (
              <li key={item.question}>
                <button className="flex w-full items-start justify-between gap-3 py-2.5 text-left text-[12px] text-ink hover:text-brand-forest" disabled={Boolean(working)} onClick={() => ask(item.question)} type="button">
                  <span className="line-clamp-2">{item.question}</span>
                  <span className="shrink-0 text-[11px] text-muted">{when(item.at, t)}</span>
                </button>
              </li>
            ))}
          </ul>
        )}
      </section>
    </aside>
  );

  return (
    <div className="grid gap-4 xl:grid-cols-[minmax(0,1fr)_320px]">
      {turns.length === 0 ? (
        <div className="flex flex-col gap-4">
          <section className="relative overflow-hidden rounded-card bg-brand-forest p-6 text-white">
            <div className="flex flex-wrap items-start justify-between gap-3">
              <div className="flex items-start gap-3">
                <Icon className="mt-1 size-6 text-[#f3c44e]" name="sparkle" />
                <div>
                  <h1 className="text-[26px] font-light">Sarvo <span className="text-[#f0a040]">AI</span></h1>
                  <p className="text-[13px] font-semibold">{t("ai.tagline")}</p>
                  <p className="text-[12px] text-white/80">{t("ai.intro")}</p>
                </div>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <ReplyLanguageSelector disabled={working} onChange={setOverrideLanguage} tone="dark" value={replyLanguage} />
                <span className="flex items-center gap-1 rounded-full bg-white/15 px-2.5 py-1 text-[11px] font-semibold"><Icon className="size-3" name="lock" />{t("ai.hqOnly")}</span>
              </div>
            </div>
            <div className="mt-4 text-ink">{askBox(t("ai.placeholder"), true)}</div>
            <p className="mt-2 text-[11px] text-white/80">{t("ai.onlyRecords")}</p>
          </section>
          <div className="flex items-baseline justify-between">
            <h2 className="text-[14px] font-bold text-ink">{t("ai.examples")}</h2>
            {demo && <span className="text-[11px] text-muted">{t("ai.demoNote")}</span>}
          </div>
          <ul className="grid auto-rows-fr gap-3 sm:grid-cols-2 xl:grid-cols-4">
            {SARVOAI_EXAMPLES.map((example) => (
              <li key={example.question}>
                <button className="flex h-full w-full flex-col items-start rounded-card border border-line bg-surface p-4 text-left hover:border-brand-forest" onClick={() => ask(t(example.question))} type="button">
                  <span aria-hidden className={`grid size-8 place-items-center rounded-md ${example.tone}`}><Icon className="size-4" name={example.icon} /></span>
                  <strong className="mt-3 text-[13px] text-ink">{t(example.title)}</strong>
                  <span className="mt-1 text-[11px] text-muted">“{t(example.question)}”</span>
                </button>
              </li>
            ))}
          </ul>
          <p className="flex gap-2 rounded-card border border-line bg-surface p-3 text-[12px] text-ink-soft">
            <Icon className="mt-0.5 size-4 shrink-0" name="help" />
            <span>
              <strong className="block text-ink">{t("ai.canCannot")}</strong>
              {t.rich("ai.canCannotBody", { profit: <strong>{t("ai.totalProfit")}</strong>, expenses: <strong>{t("ai.totalExpenses")}</strong> })}
            </span>
          </p>
        </div>
      ) : (
        <section aria-label={t("ai.conversation")} className="flex min-h-[560px] flex-col rounded-card border border-line bg-surface">
          <header className="flex flex-wrap items-center justify-between gap-2 border-b border-line-soft px-4 py-3">
            <p className="flex items-center gap-2 text-[14px] font-bold text-ink">
              <Mark />
              Sarvo<span className="-ml-2 text-[#f0a040]">AI</span>
              <Pill tone="inactive">{t("ai.hqOnly")}</Pill>
            </p>
            <div className="flex flex-wrap items-center gap-2">
              <ReplyLanguageSelector disabled={working} onChange={setOverrideLanguage} tone="light" value={replyLanguage} />
              <button className={secondaryButtonClass} disabled={Boolean(working)} onClick={() => setTurns([])} type="button">
                <span aria-hidden className="text-[15px] leading-none">+</span>
                {t("ai.newQuestion")}
              </button>
            </div>
          </header>
          <ol aria-live="polite" className="flex-1 space-y-5 overflow-y-auto px-4 py-4">
            {turns.map((turn, index) => (
              <li className="space-y-3" key={turn.id}>
                <div className="flex flex-col items-end gap-1">
                  <div className="flex items-start gap-2">
                    <p className="max-w-[560px] rounded-card bg-brand-forest px-4 py-2.5 text-[13px] text-white">{turn.question}</p>
                    <span aria-hidden className="grid size-7 place-items-center rounded-full bg-[#eef0eb] text-[10px] font-bold text-ink-soft">{viewerInitials}</span>
                  </div>
                  <button className="mr-9 text-[11px] text-muted hover:text-ink" onClick={() => edit(turn.question)} type="button">{t("ai.editQuestion")}</button>
                </div>
                <div className="flex items-start gap-3">
                  <Mark />
                  <div className="min-w-0 flex-1">
                    {turn.stopped ? (
                      <p className="rounded-card border border-line px-4 py-3 text-[12px] text-muted">{t("ai.stopped")}</p>
                    ) : !turn.result ? (
                      <div className="rounded-card border border-line px-4 py-3" role="status">
                        <p className="flex items-center gap-2 text-[12px] font-semibold text-brand-forest">
                          <span aria-hidden className="size-3.5 animate-spin rounded-full border-2 border-brand-forest border-t-transparent" />
                          {t("ai.working")}
                        </p>
                        <p className="mt-1 text-[12px] text-ink-soft">{t("ai.workingBody")}</p>
                      </div>
                    ) : turn.result.ok ? (
                      <AnswerCard
                        answer={turn.result.answer}
                        language={turn.language}
                        onAsk={(text) => ask(text, turns.slice(0, index + 1))}
                        onDetails={() => turn.result?.ok && setDetails({ answer: turn.result.answer, question: turn.question, sample: turn.result.sample })}
                        onRefine={() => edit(turn.question)}
                        sample={turn.result.sample}
                      />
                    ) : (
                      <Failure onRetry={() => ask(turn.question, turns.slice(0, index))} result={turn.result} />
                    )}
                  </div>
                </div>
              </li>
            ))}
          </ol>
          <div className="border-t border-line-soft p-4">
            {askBox(t("ai.followUp"))}
            <p className="mt-2 text-[11px] text-muted">{t("ai.onlyRecords")}</p>
          </div>
        </section>
      )}
      {side}
      {details && <HowAnswered answer={details.answer} onClose={() => setDetails(null)} question={details.question} sample={details.sample} />}
    </div>
  );
}
