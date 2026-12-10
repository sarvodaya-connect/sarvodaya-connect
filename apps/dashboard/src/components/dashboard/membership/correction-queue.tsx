import type { MembershipCorrectionQueue, MembershipCorrectionQueueItem, MembershipCounts, MembershipFigures } from "@sarvodaya-connect/api-contracts";

import { EmptyState } from "@/components/dashboard/data-states";
import { Icon } from "@/components/dashboard/icon";
import { ENGLISH } from "@/i18n/english";
import { formatDate, formatNumber, type Translator } from "@/i18n/translate";

import { membershipCopy } from "./monthly-membership-copy";

const groups = (C: ReturnType<typeof membershipCopy>): { key: keyof MembershipCounts; label: string }[] => [
  { key: "male18Plus", label: C.male18 },
  { key: "female18Plus", label: C.female18 },
  { key: "maleUnder18", label: C.maleUnder18 },
  { key: "femaleUnder18", label: C.femaleUnder18 },
];

/** "December 2026" in the reader's language. */
export function monthLabel(t: Translator, month: string) {
  const [year, number] = month.split("-").map(Number) as [number, number];
  return formatDate(t.locale, new Date(Date.UTC(year, number - 1, 1)), { month: "long", year: "numeric", timeZone: "UTC" });
}

/** "November", for sentences. */
export function monthName(t: Translator, month: string) {
  const [year, number] = month.split("-").map(Number) as [number, number];
  return formatDate(t.locale, new Date(Date.UTC(year, number - 1, 1)), { month: "long", timeZone: "UTC" });
}

const when = (t: Translator, value: string) =>
  formatDate(t.locale, new Date(value), { day: "numeric", month: "short", year: "numeric", timeZone: "Asia/Colombo" });

const th = "px-3 py-2 text-left text-[11px] font-medium text-muted";
const td = "px-3 py-2 text-[12.5px] text-ink tabular-nums";

/** V6 M06mrv: each group as sent and corrected, the changed rows highlighted, and the totals. */
export function CorrectionComparison({ now, proposed, t = ENGLISH }: { now: MembershipFigures; proposed: MembershipFigures; t?: Translator }) {
  const C = membershipCopy(t);
  const rows = [...groups(C).map((g) => ({ label: g.label, from: now[g.key], to: proposed[g.key], total: false })), { label: C.total, from: now.total, to: proposed.total, total: true }];
  return (
    <div className="overflow-x-auto rounded-lg border border-line-soft">
      <table className="w-full min-w-[360px]">
        <thead className="bg-[#f2f4f0]">
          <tr>
            <th className={th} scope="col">{C.colGroup}</th>
            <th className={th} scope="col">{C.colNow}</th>
            <th className={th} scope="col">{C.colProposed}</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-line-soft">
          {rows.map((row) => {
            const changed = row.from !== row.to;
            return (
              <tr className={`${changed || row.total ? "bg-warn-bg" : ""} ${row.total ? "font-bold" : ""}`} data-changed={changed ? "true" : undefined} key={row.label}>
                <th className={`${td} text-left font-medium`} scope="row">{row.label}</th>
                <td className={td}>{formatNumber(t.locale, row.from)}</td>
                <td className={`${td} ${changed ? "font-bold" : ""}`}>{formatNumber(t.locale, row.to)}</td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

/** A labelled bar per group with its number, so the chart is never the only way to read the figures. */
export function MembershipChart({ figures, t = ENGLISH }: { figures: MembershipFigures; t?: Translator }) {
  const C = membershipCopy(t);
  const largest = Math.max(1, ...groups(C).map((g) => figures[g.key]));
  return (
    <figure aria-label={C.chartLabel} className="flex flex-col gap-1.5">
      {groups(C).map((g) => (
        <div className="grid grid-cols-[120px_1fr_56px] items-center gap-2 text-[12px]" key={g.key}>
          <span className="text-ink-soft">{g.label}</span>
          <span aria-hidden className="h-2.5 overflow-hidden rounded bg-brand-mint">
            <span className="block h-full rounded bg-brand-leaf" style={{ width: `${(figures[g.key] / largest) * 100}%` }} />
          </span>
          <span className="text-right font-semibold tabular-nums text-ink">{formatNumber(t.locale, figures[g.key])}</span>
        </div>
      ))}
    </figure>
  );
}

function WaitingCard({ item, review, t }: { item: MembershipCorrectionQueueItem; review: React.ReactNode; t: Translator }) {
  const C = membershipCopy(t);
  const month = monthLabel(t, item.submission.month);
  return (
    <article aria-labelledby={`correction-${item.id}`} className="rounded-lg border border-line p-4">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div>
          <h3 className="text-[14px] font-bold text-ink" id={`correction-${item.id}`}>
            {item.society.name} · {month}
          </h3>
          <p className="text-[12.5px] font-semibold text-ink">{C.asks(item.requestedBy.name, monthName(t, item.submission.month))}</p>
          <p className="text-[11.5px] text-ink-soft">{C.requestedBy(item.requestedBy.name, when(t, item.requestedAt))}</p>
        </div>
        {review}
      </div>
      <blockquote className="mt-3 rounded-md bg-[#f4f5f1] px-3 py-2 text-[12.5px] text-ink">“{item.reason}”</blockquote>
      <div className="mt-3 grid gap-4 lg:grid-cols-[3fr_2fr]">
        <CorrectionComparison now={item.submission.current} proposed={item.figures} t={t} />
        <MembershipChart figures={item.figures} t={t} />
      </div>
      <p className="mt-3 rounded-lg border border-[#c3d5ea] bg-[#e6eef8] px-3 py-2 text-[12px] text-[#24476b]">
        <strong className="block">{C.onlyYou}</strong>
        {C.approveNote(monthName(t, item.submission.month), formatNumber(t.locale, item.submission.current.total))}
      </p>
      {item.submission.corrected && (
        <p className="mt-2 text-[11.5px] text-ink-soft">{C.originalNote(formatNumber(t.locale, item.submission.original.total))}</p>
      )}
    </article>
  );
}

/**
 * Confirms a decision only when the saved queue agrees with it: the correction
 * must no longer be waiting and must appear in recent decisions with the
 * matching status. Query strings alone never claim a decision was saved.
 */
export function verifiedDecision(
  queue: MembershipCorrectionQueue,
  approved: string | undefined,
  rejected: string | undefined,
): { id: string; kind: "approved" | "rejected" } | undefined {
  const candidate = approved
    ? { id: approved, kind: "approved" as const, status: "APPROVED" as const }
    : rejected
      ? { id: rejected, kind: "rejected" as const, status: "REJECTED" as const }
      : undefined;
  if (!candidate) return undefined;
  if (queue.waiting.some((item) => item.id === candidate.id)) return undefined;
  const saved = queue.decidedRecently.find((item) => item.id === candidate.id);
  if (!saved || saved.status !== candidate.status) return undefined;
  return { id: candidate.id, kind: candidate.kind };
}

/**
 * Issue #273 (V6 M06mrv): the SPC's waiting corrections, each with the
 * reason, the figures now and as proposed, and the decision buttons; then
 * recent decisions. [review] renders the buttons for one correction.
 */
export function CorrectionQueueView({
  queue,
  review,
  decided,
  t = ENGLISH,
}: {
  queue: MembershipCorrectionQueue;
  review: (item: MembershipCorrectionQueueItem) => React.ReactNode;
  decided?: { id: string; kind: "approved" | "rejected" };
  t?: Translator;
}) {
  const C = membershipCopy(t);
  const confirmed = decided
    ? verifiedDecision(
        queue,
        decided.kind === "approved" ? decided.id : undefined,
        decided.kind === "rejected" ? decided.id : undefined,
      )
    : undefined;
  return (
    <>
      <div>
        <h1 className="text-[22px] font-bold text-ink">{C.title}</h1>
        <p className="text-[12px] text-ink-soft">{C.subtitle}</p>
      </div>
      {confirmed && (
        <p
          className={`mt-4 flex items-center gap-2.5 rounded-card border px-4 py-2.5 text-[12px] ${confirmed.kind === "approved" ? "border-[#bcd9bd] bg-success-bg text-success-text" : "border-[#ead9a7] bg-warn-bg text-warn-text"}`}
          role="status"
        >
          <Icon className="size-4 shrink-0" name={confirmed.kind === "approved" ? "success" : "undo"} />
          <span>{confirmed.kind === "approved" ? C.approved : C.rejected}</span>
        </p>
      )}
      <p className="mt-3 text-[11.5px] text-ink-soft">{C.excoNote}</p>

      <section aria-labelledby="corrections-waiting" className="mt-4 rounded-card border border-line bg-surface p-4">
        <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{C.eyebrowWaiting}</p>
        <h2 className="text-[15px] font-bold text-ink" id="corrections-waiting">{C.waitingCount(formatNumber(t.locale, queue.waiting.length))}</h2>
        {queue.waiting.length === 0 ? (
          <div className="mt-3">
            <EmptyState description={C.emptyBody} icon="success" title={C.emptyTitle} />
          </div>
        ) : (
          <div className="mt-3 flex flex-col gap-3">
            {queue.waiting.map((item) => (
              <WaitingCard item={item} key={item.id} review={review(item)} t={t} />
            ))}
          </div>
        )}
      </section>

      <section aria-labelledby="corrections-decided" className="mt-4 rounded-card border border-line bg-surface p-4">
        <h2 className="text-[10px] font-bold tracking-[0.08em] text-brand-forest" id="corrections-decided">{C.eyebrowDecided}</h2>
        {queue.decidedRecently.length === 0 ? (
          <p className="mt-3 rounded-lg bg-[#f4f5f1] px-4 py-6 text-center text-[12px] text-muted">{C.noneDecided}</p>
        ) : (
          <div className="mt-3 overflow-x-auto rounded-lg border border-line-soft">
            <table aria-labelledby="corrections-decided" className="w-full min-w-[640px]">
              <thead className="bg-[#f2f4f0]">
                <tr>
                  {[C.colSociety, C.colMonth, C.colTotal, C.colDecision].map((heading) => (
                    <th className={th} key={heading} scope="col">{heading}</th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-line-soft">
                {queue.decidedRecently.map((item) => (
                  <tr key={item.id}>
                    <td className={td}>{item.society.name}</td>
                    <td className={td}>{monthLabel(t, item.submission.month)}</td>
                    <td className={td}>{formatNumber(t.locale, item.figures.total)}</td>
                    <td className={td}>
                      {C.status[item.status]}
                      {item.reviewedAt ? ` · ${when(t, item.reviewedAt)}` : ""}
                      {item.reviewComment ? ` · “${item.reviewComment}”` : ""}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
