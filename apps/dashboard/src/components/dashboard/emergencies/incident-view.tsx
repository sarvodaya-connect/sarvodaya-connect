import Link from "next/link";
import type { ReactNode } from "react";

import type {
  EmergencyActionState,
  EmergencyHelperStatus,
  EmergencyHelpOffer,
  EmergencyHistoryEntry,
  EmergencyIncidentSummary,
  EmergencyResponseAction,
  EmergencySituationReport,
  EmergencySocietyRow,
  EmergencySocietyState,
  EmergencyTotals,
} from "@sarvodaya-connect/api-contracts";

import { ENGLISH } from "@/i18n/english";
import { formatNumber, type Translator } from "@/i18n/translate";
import {
  actionStateLabel,
  areaLine,
  closedLine,
  dueLine,
  historyLabel,
  type IncidentTab,
  needLabel,
  needsLine,
  openedByLine,
  quantityLine,
  roadLabel,
  stateLabel,
} from "@/lib/emergency-format";
import { shortDateTime, shortRole } from "@/lib/home-format";

import { Icon } from "../icon";

/** Issue #108 phase 6: every component here takes the reader's translator; English by default. */
type WithT = { t?: Translator };

type Tone = "red" | "amber" | "green" | "blue" | "grey";
const badgeTone: Record<Tone, string> = {
  red: "bg-danger-bg text-danger-text",
  amber: "bg-warn-bg text-warn-text",
  green: "bg-success-bg text-success-text",
  blue: "bg-info-bg text-info-text",
  grey: "bg-[#f0f1ee] text-[#56615a]",
};

/** A status badge with a dot. Statuses are always badges, never bars. */
export function Badge({ tone, children }: { tone: Tone; children: ReactNode }) {
  return (
    <span className={`inline-flex items-center gap-1 whitespace-nowrap rounded-pill px-2 py-0.5 text-[10.5px] font-semibold ${badgeTone[tone]}`}>
      <span aria-hidden="true">●</span>
      {children}
    </span>
  );
}

const STATE_TONE: Record<EmergencySocietyState, Tone> = { SAFE: "green", AFFECTED: "amber", CRITICAL: "red", NOT_ASSESSED: "grey" };
const ACTION_TONE: Record<EmergencyActionState, Tone> = { NEEDED: "red", ASSIGNED: "blue", IN_PROGRESS: "amber", DELIVERED: "green" };

export function StateBadge({ state, t = ENGLISH }: { state: EmergencySocietyState } & WithT) {
  return <Badge tone={STATE_TONE[state]}>{stateLabel(state, t)}</Badge>;
}

export function ActionBadge({ state, t = ENGLISH }: { state: EmergencyActionState } & WithT) {
  return <Badge tone={ACTION_TONE[state]}>{actionStateLabel(state, t)}</Badge>;
}

export function HelperBadge({ status, t = ENGLISH }: { status: EmergencyHelperStatus } & WithT) {
  return <Badge tone={ACTION_TONE[status]}>{actionStateLabel(status, t)}</Badge>;
}

const linkClass = "font-semibold text-brand-forest underline underline-offset-2";
const eyebrowClass = "text-[10px] font-bold tracking-[0.08em] text-brand-forest";

/** A V5 card with an eyebrow and title. Cards in a row stretch to the same height. */
export function Card({ eyebrow, title, action, children, id }: { eyebrow: string; title: string; action?: ReactNode; children: ReactNode; id: string }) {
  return (
    <section aria-labelledby={id} className="flex min-w-0 flex-col gap-3 rounded-card border border-line bg-surface p-4">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className={eyebrowClass}>{eyebrow}</p>
          <h2 className="text-[15px] font-bold text-ink" id={id}>{title}</h2>
        </div>
        {action}
      </div>
      {children}
    </section>
  );
}

/** "Disaster response › INC-2026-09 › Response actions" */
export function Breadcrumb({ incident, page, t = ENGLISH }: { incident?: EmergencyIncidentSummary; page?: string } & WithT) {
  return (
    <nav aria-label={t("em.breadcrumb")} className="flex flex-wrap items-center gap-1.5 text-[12px] text-ink-soft">
      <Link className={linkClass} href="/emergencies">{t("em.title")}</Link>
      {incident && (
        <>
          <span aria-hidden="true">›</span>
          {page ? <Link className={linkClass} href={`/emergencies/${incident.id}`}>{incident.reference}</Link> : <span>{incident.reference}</span>}
        </>
      )}
      {page && (
        <>
          <span aria-hidden="true">›</span>
          <span>{page}</span>
        </>
      )}
    </nav>
  );
}

/** V5 D31 / IR01 header: name, reference, area, who opened it and the assessment deadline. */
export function IncidentHeader({ incident, actions, now, t = ENGLISH }: { incident: EmergencyIncidentSummary; actions?: ReactNode; now: Date } & WithT) {
  const live = incident.status !== "CLOSED";
  const due = dueLine(incident, now, t);
  const closed = closedLine(incident, t);
  return (
    <section
      aria-labelledby="incident-heading"
      className={`flex flex-wrap items-center gap-4 rounded-card border px-5 py-4 ${live ? "border-[var(--banner-incident-line)] border-l-4 border-l-danger-dot bg-[#fdf3f2]" : "border-line bg-surface"}`}
    >
      <span className={`grid size-10 shrink-0 place-items-center rounded-lg ${live ? "bg-danger-bg text-danger-text" : "bg-surface-muted text-ink-soft"}`}>
        <Icon className="size-5" name="alert" strokeWidth={2} />
      </span>
      <div className="min-w-0 flex-1">
        <h1 className="flex flex-wrap items-center gap-2 text-[20px] font-bold text-ink" id="incident-heading">
          {incident.title} · {incident.reference}
          {live ? <Badge tone="red">{t("em.live")}</Badge> : <Badge tone="grey">{t("em.tab.closed")}</Badge>}
        </h1>
        <p className="mt-0.5 text-[12px] text-ink-soft">
          {t("em.header", {
            area: areaLine(incident, t),
            societies: t.plural("em.societiesInArea", incident.societiesInArea),
            by: openedByLine(incident, t),
            at: shortDateTime(incident.openedAt, t),
          })}
          {due ? ` · ${due}` : ""}
        </p>
        {closed && <p className="mt-0.5 text-[12px] font-semibold text-ink">{t("em.closedBy", { closed })}</p>}
      </div>
      {actions && <div className="flex flex-wrap gap-2">{actions}</div>}
    </section>
  );
}

/** Tabs with counts, as links so each tab has its own address. */
export function IncidentTabs({ incidentId, current, counts, t = ENGLISH }: { incidentId: string; current: IncidentTab; counts: Record<Exclude<IncidentTab, "overview">, number> } & WithT) {
  const tabs: [IncidentTab, string, number | null][] = [
    ["overview", t("em.tabs.overview"), null],
    ["assessments", t("em.col.assessments"), counts.assessments],
    ["actions", t("em.tabs.actions"), counts.actions],
    ["reports", t("em.tabs.reports"), counts.reports],
  ];
  return (
    <nav aria-label={t("em.tabs.label")} className="flex gap-6 overflow-x-auto border-b border-line">
      {tabs.map(([tab, label, count]) => (
        <Link
          aria-current={tab === current ? "page" : undefined}
          className={`-mb-px flex items-center gap-1.5 whitespace-nowrap border-b-2 px-0.5 pb-2.5 text-[13px] ${tab === current ? "border-brand-forest font-bold text-ink" : "border-transparent text-ink-soft hover:text-ink"}`}
          href={tab === "overview" ? `/emergencies/${incidentId}` : `/emergencies/${incidentId}?tab=${tab}`}
          key={tab}
        >
          {label}
          {count !== null && <span className="rounded-pill bg-surface-muted px-1.5 text-[10px] font-semibold text-ink-soft">{count}</span>}
        </Link>
      ))}
    </nav>
  );
}

function Tile({ label, value, detail, tone = "ink" }: { label: string; value: string; detail: string; tone?: "ink" | "red" | "amber" }) {
  const colour = tone === "red" ? "text-danger-text" : tone === "amber" ? "text-[#a07a10]" : "text-ink";
  return (
    <div className="flex min-w-0 flex-col gap-1 rounded-card border border-line bg-surface px-4 py-3.5">
      <span className="text-[12px] text-ink-soft">{label}</span>
      <strong className={`text-[26px] font-bold leading-tight ${colour}`}>{value}</strong>
      <span className="truncate text-[11px] text-ink-soft">{detail}</span>
    </div>
  );
}

/** V5 D31 / IR01 tiles: numbers only. */
export function IncidentTiles({ totals, t = ENGLISH }: { totals: EmergencyTotals } & WithT) {
  const number = (value: number) => formatNumber(t.locale, value);
  return (
    <div className="grid items-stretch gap-3 sm:grid-cols-2 lg:grid-cols-5">
      <Tile detail={t("em.tile.critical", { count: number(totals.critical) })} label={t("em.tile.affected")} tone={totals.affected ? "red" : "ink"} value={number(totals.affected)} />
      <Tile detail={t("em.tile.people", { count: number(totals.people) })} label={t("em.tile.families")} value={number(totals.families)} />
      <Tile detail={t("em.tile.fromAssessments")} label={t("em.tile.houses")} value={`${number(totals.housesFully)} / ${number(totals.housesPartly)}`} />
      <Tile detail={t("em.tile.ofSocieties", { count: number(totals.societiesInArea) })} label={t("em.tile.notAssessed")} tone={totals.notAssessed ? "amber" : "ink"} value={number(totals.notAssessed)} />
      <Tile detail={t("em.tile.delivered", { count: number(totals.actionsDelivered) })} label={t("em.tabs.actions")} value={number(totals.actions)} />
    </div>
  );
}

const th = "px-3 py-2.5 text-left text-[11px] font-medium text-muted";
const td = "px-3 py-3 text-[12.5px] text-ink";

/** A bordered table that scrolls sideways on narrow screens. Headings that are `false` are left out. */
function IncidentTable({ headings, children }: { headings: (string | false)[]; children: ReactNode }) {
  return (
    <div className="overflow-x-auto rounded-lg border border-line">
      <table className="w-full border-collapse text-left">
        <thead className="bg-surface-muted">
          <tr>
            {headings.map((heading, index) => heading !== false && <th className={th} key={`${index}-${heading}`} scope="col">{heading}</th>)}
          </tr>
        </thead>
        <tbody className="divide-y divide-line-soft">{children}</tbody>
      </table>
    </div>
  );
}

/** V5 D31 / IR01 "Rapid assessments received". HQ sees houses and road; roles see the shorter table. */
export function AssessmentsTable({ rows, wide, incidentId, emptyText, t = ENGLISH }: { rows: EmergencySocietyRow[]; wide: boolean; incidentId: string; emptyText: string } & WithT) {
  if (!rows.length) return <p className="rounded-lg bg-surface-muted px-3 py-3 text-[12.5px] text-ink-soft">{emptyText}</p>;
  const number = (value: number) => formatNumber(t.locale, value);
  const headings = [t("em.col.society"), t("em.col.status"), t("em.col.familiesPeople"), wide && t("em.col.housesFullPart"), t("em.col.topNeeds"), wide && t("em.col.road"), t("em.col.lastReceived")];
  return (
    <IncidentTable headings={headings}>
          {rows.map((row) => (
            <tr key={row.society.id}>
              <td className={td}>
                <Link className={linkClass} href={`/societies/${row.society.id}`}>{row.society.name}</Link>
                <span className="block text-[11px] text-ink-soft">{row.society.districtName}</span>
              </td>
              <td className={td}><StateBadge state={row.state} t={t} /></td>
              <td className={td}>{row.families === null ? "—" : `${number(row.families)} / ${number(row.people ?? 0)}`}</td>
              {wide && <td className={td}>{row.housesFully === null ? "—" : `${number(row.housesFully)} / ${number(row.housesPartly ?? 0)}`}</td>}
              <td className={td}>{needsLine(row.needs, t)}</td>
              {wide && <td className={td}>{roadLabel(row.roadAccess ?? "UNKNOWN", t)}</td>}
              <td className={td}>
                {row.lastReceivedAt ? (
                  <>
                    {shortDateTime(row.lastReceivedAt, t)}
                    {row.updates > 1 && <span className="block text-[11px] text-ink-soft">{t("em.update", { number: number(row.updates) })}</span>}
                  </>
                ) : row.canAssess ? (
                  <Link className={linkClass} href={`/emergencies/${incidentId}?panel=assess&society=${row.society.id}`}>{t("em.submitAssessment")}</Link>
                ) : (
                  "—"
                )}
              </td>
            </tr>
          ))}
    </IncidentTable>
  );
}

export function ByDistrictTable({ totals, t = ENGLISH }: { totals: EmergencyTotals } & WithT) {
  const number = (value: number) => formatNumber(t.locale, value);
  return (
    <IncidentTable headings={[t("em.col.district"), t("em.col.inArea"), t("em.state.AFFECTED"), t("em.state.NOT_ASSESSED")]}>
          {totals.byDistrict.map((row) => (
            <tr key={row.districtId}>
              <td className={td}>{row.name}</td>
              <td className={td}>{number(row.inArea)}</td>
              <td className={td}>{number(row.affected)}</td>
              <td className={td}>{number(row.notAssessed)}</td>
            </tr>
          ))}
    </IncidentTable>
  );
}

/** V5 D31 "Urgent needs": a ranked list, never bars. */
export function UrgentNeeds({ totals, t = ENGLISH }: { totals: EmergencyTotals } & WithT) {
  if (!totals.needs.length) return <p className="text-[12.5px] text-ink-soft">{t("em.noUrgentNeeds")}</p>;
  return (
    <ul className="flex flex-col gap-1.5">
      {totals.needs.map((row, index) => (
        <li className="flex items-center justify-between text-[12.5px]" key={row.need}>
          <strong className="text-ink">{needLabel(row.need, t)}</strong>
          <span className="font-semibold text-ink">{index === 0 ? t.plural("em.societies", row.societies) : formatNumber(t.locale, row.societies)}</span>
        </li>
      ))}
    </ul>
  );
}

/** V5 D31 "Societies helping": each society in need with its helpers. */
export function SocietiesHelping({ actions, incidentId, t = ENGLISH }: { actions: EmergencyResponseAction[]; incidentId: string } & WithT) {
  const byTarget = new Map<string, Set<string>>();
  for (const action of actions) {
    if (!action.forSociety || !action.helpers.length) continue;
    const helpers = byTarget.get(action.forSociety.name) ?? new Set<string>();
    action.helpers.forEach((helper) => helpers.add(helper.society.name.replace(/ SSS$/, "")));
    byTarget.set(action.forSociety.name, helpers);
  }
  const helping = new Set(actions.flatMap((a) => a.helpers.map((h) => h.society.id))).size;
  return (
    <>
      {byTarget.size ? (
        <ul className="flex flex-col gap-1 text-[12.5px] text-ink">
          {[...byTarget].slice(0, 6).map(([target, helpers]) => (
            <li key={target}>
              <strong>{target}</strong> ← {[...helpers].join(", ")}
            </li>
          ))}
        </ul>
      ) : (
        <p className="text-[12.5px] text-ink-soft">{t("em.noHelpers")}</p>
      )}
      <p className="text-[12px] text-ink-soft">{t.plural("em.helping", helping)}</p>
      <Link className={`${linkClass} text-[12.5px]`} href={`/emergencies/${incidentId}?tab=actions`}>{t("em.tabs.actions")}</Link>
    </>
  );
}

/** "Pahala Kosgama SSS ← Bingiriya SSS · 12 of 40" */
function actionLine(action: EmergencyResponseAction, t: Translator) {
  const number = (value: number) => formatNumber(t.locale, value);
  const target = action.forSociety?.name ?? t("em.col.society");
  if (!action.helpers.length) return `${target} · ${t("em.noHelperYet")}`;
  const helpers = action.helpers.map((h) => h.society.name).join(", ");
  const progress = action.state === "IN_PROGRESS" ? ` · ${t("em.progress", { delivered: number(action.delivered), quantity: number(action.quantity) })}` : "";
  return `${target} ← ${helpers}${progress}`;
}

/** V5 IR01 "Assigned by HQ": what is being done for the user's societies. */
export function ActionsSummary({ actions, t = ENGLISH }: { actions: EmergencyResponseAction[] } & WithT) {
  return (
    <>
      {actions.length ? (
        <ul className="flex flex-col divide-y divide-line-soft border-t border-line-soft">
          {actions.slice(0, 5).map((action) => (
            <li className="flex items-start justify-between gap-3 py-2.5" key={action.id}>
              <span className="min-w-0 text-[12px] text-ink-soft">
                <strong className="block text-[13px] text-ink">{action.title} · {quantityLine(action.quantity, action.unit, t)}</strong>
                {actionLine(action, t)}
              </span>
              <ActionBadge state={action.state} t={t} />
            </li>
          ))}
        </ul>
      ) : (
        <p className="text-[12.5px] text-ink-soft">{t("em.noActionsYours")}</p>
      )}
      <p className="text-[11.5px] text-ink-soft">{t("em.actionsRule")}</p>
    </>
  );
}

export function HistoryList({ history, t = ENGLISH }: { history: EmergencyHistoryEntry[] } & WithT) {
  if (!history.length) return <p className="text-[12.5px] text-ink-soft">{t("em.nothingYet")}</p>;
  return (
    <ul className="flex flex-col gap-3">
      {history.map((entry, index) => (
        <li key={`${entry.at}-${index}`}>
          <strong className="block text-[12.5px] text-ink">
            {historyLabel(entry.action, t)}
            {entry.societyName ? ` · ${entry.societyName}` : entry.action === "INCIDENT_OPENED" ? ` · ${t("em.history.areaNotified")}` : ""}
          </strong>
          <span className="text-[11px] text-ink-soft">
            {entry.actorName ?? t("em.someone")}
            {entry.actorRole ? ` (${shortRole(entry.actorRole, t)})` : ""} · {shortDateTime(entry.at, t)}
          </span>
        </li>
      ))}
    </ul>
  );
}

const BOARD: EmergencyActionState[] = ["NEEDED", "ASSIGNED", "IN_PROGRESS", "DELIVERED"];

/** V5 D32 board: one column per state, a card per need. Badges and numbers, never bars. */
export function ActionsBoard({ actions, incidentId, canAssign, t = ENGLISH }: { actions: EmergencyResponseAction[]; incidentId: string; canAssign: boolean } & WithT) {
  const number = (value: number) => formatNumber(t.locale, value);
  return (
    <div className="grid items-stretch gap-3 md:grid-cols-2 xl:grid-cols-4">
      {BOARD.map((state) => {
        const cards = actions.filter((action) => action.state === state);
        return (
          <section aria-label={actionStateLabel(state, t)} className="flex flex-col gap-2.5 rounded-card bg-surface-muted p-2.5" key={state}>
            <h2 className="flex items-center justify-between px-1 text-[13px] font-bold text-ink">
              {actionStateLabel(state, t)} <span className="text-[12px] font-semibold text-ink-soft">{cards.length}</span>
            </h2>
            {cards.length ? (
              cards.map((action) => (
                <article className="flex flex-col gap-2 rounded-lg border border-line bg-surface p-3" key={action.id}>
                  <span className="w-fit rounded-pill bg-info-bg px-2 py-0.5 text-[10.5px] font-semibold text-info-text">{needLabel(action.need, t)}</span>
                  <strong className="text-[13px] text-ink">{action.forSociety?.name ?? t("em.col.society")}</strong>
                  <span className="text-[11.5px] text-ink-soft">
                    {quantityLine(action.quantity, action.unit, t)} {[needLabel(action.need), needLabel(action.need, t)].some((label) => label.toLowerCase() === action.title.toLowerCase()) ? "" : `${action.title} `}·{" "}
                    {action.helpers.length ? t("em.helpingList", { names: action.helpers.map((h) => h.society.name).join(", ") }) : t("em.noHelperYet")}
                  </span>
                  {action.helpers.length > 0 && (
                    <ul className="flex flex-col gap-1">
                      {action.helpers.map((helper) => (
                        <li className="flex items-center justify-between gap-2 text-[11.5px] text-ink" key={helper.id}>
                          <span>{helper.society.name} · {t("em.progress", { delivered: number(helper.deliveredQuantity), quantity: number(helper.quantity) })}</span>
                          <HelperBadge status={helper.status} t={t} />
                        </li>
                      ))}
                    </ul>
                  )}
                  {action.dueAt && <span className="text-[11px] text-ink-soft">{t("em.deliverBy", { at: shortDateTime(action.dueAt, t) })}</span>}
                  {canAssign && (
                    <Link
                      className="inline-flex h-9 w-fit items-center rounded-button bg-brand-action px-3.5 text-[12.5px] font-semibold text-white hover:bg-brand-action-pressed"
                      href={`/emergencies/${incidentId}?tab=actions&panel=assign&action=${action.id}`}
                    >
                      {action.helpers.length ? t("em.addHelpers") : t("em.assignHelpers")}
                    </Link>
                  )}
                </article>
              ))
            ) : (
              <p className="px-1 text-[12px] text-ink-soft">{t("em.none")}</p>
            )}
          </section>
        );
      })}
    </div>
  );
}

/**
 * Issue #276 (V6 M44h): help societies offered on their own from the phone.
 * It counts as soon as it is made, and is listed apart from the helpers HQ
 * assigned above.
 */
export function HelpOffersList({ offers, t = ENGLISH }: { offers: EmergencyHelpOffer[] } & WithT) {
  return (
    <section aria-labelledby="help-offers-heading" className="flex flex-col gap-3 rounded-card border border-line bg-surface p-4">
      <div>
        <h2 className="text-[15px] font-bold text-ink" id="help-offers-heading">
          {t("em.offers.title")} <span className="text-[12px] font-semibold text-ink-soft">{formatNumber(t.locale, offers.length)}</span>
        </h2>
        <p className="text-[12px] text-ink-soft">{t("em.offers.intro")}</p>
      </div>
      {offers.length ? (
        <ul className="flex flex-col divide-y divide-line">
          {offers.map((offer) => (
            <li className="flex flex-wrap items-start justify-between gap-2 py-2.5 first:pt-0 last:pb-0" key={offer.id}>
              <div className="flex min-w-0 flex-col gap-0.5">
                <strong className="text-[13px] text-ink">{offer.society.name}</strong>
                <span className="text-[12px] text-ink-soft">
                  {[
                    offer.requestTitle ? t("em.offers.answers", { title: offer.requestTitle }) : needLabel(offer.need, t),
                    offer.quantity != null ? quantityLine(offer.quantity, offer.unit, t) : null,
                    `${offer.offeredBy.name ?? t("home.societyOfficer")} · ${shortDateTime(offer.offeredAt, t)}`,
                  ]
                    .filter(Boolean)
                    .join(" · ")}
                </span>
                {offer.note && <span className="text-[12px] text-ink [overflow-wrap:anywhere]">{offer.note}</span>}
              </div>
              <span className="w-fit shrink-0 rounded-pill bg-success-bg px-2 py-0.5 text-[10.5px] font-semibold text-success-text">{t("em.offers.badge")}</span>
            </li>
          ))}
        </ul>
      ) : (
        <p className="text-[12px] text-ink-soft">{t("em.offers.none")}</p>
      )}
    </section>
  );
}

/**
 * V5 D33 / M47: a numbered situation report, laid out for printing to PDF.
 * Counts only: no names of affected people or other personal details.
 */
export function SituationReportDocument({ report, t: tr = ENGLISH }: { report: EmergencySituationReport } & WithT) {
  const number = (value: number) => formatNumber(tr.locale, value);
  const { snapshot, incident } = report;
  const t = snapshot.totals;
  const asOf = shortDateTime(report.asOf, tr);
  return (
    <article className="situation-report mx-auto flex w-full max-w-[840px] flex-col gap-4 rounded-card border border-line bg-surface px-6 py-8 md:px-10" id="situation-report">
      <header className="flex items-center gap-5 border-b-2 border-danger-dot pb-4">
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img alt="Sarvodaya Connect" className="h-10 w-auto" src="/brand/sarvodaya-connect-wordmark.png" />
        <div>
          <p className="text-[10.5px] font-bold tracking-[0.08em] text-danger-text">
            {tr("em.report.heading", { number: report.number, at: asOf })}
          </p>
          <h2 className="text-[18px] font-bold text-ink">{incident.title} ({incident.reference})</h2>
          <p className="text-[12px] text-ink-soft">{areaLine(incident, tr)}</p>
        </div>
      </header>
      <h3 className="text-[13px] font-bold text-ink">{tr("em.report.summary")}</h3>
      <div className="grid items-stretch gap-3 sm:grid-cols-4">
        {[
          [number(t.affected), tr("em.report.societiesAffected")],
          [number(t.people), tr("em.report.peopleAffected")],
          [`${number(t.housesFully)} / ${number(t.housesPartly)}`, tr("em.report.housesFullPart")],
          [number(t.notAssessed), tr("em.report.notAssessed")],
        ].map(([value, label]) => (
          <div className="rounded-lg border border-line px-3 py-2.5" key={label}>
            <strong className="block text-[16px] text-ink">{value}</strong>
            <span className="text-[11px] text-ink-soft">{label}</span>
          </div>
        ))}
      </div>
      {report.summary && <p className="whitespace-pre-wrap text-[12.5px] text-ink">{report.summary}</p>}
      <h3 className="text-[13px] font-bold text-ink">{tr("em.report.byDistrict")}</h3>
      <IncidentTable
        headings={(["em.col.district", "em.col.inArea", "em.state.AFFECTED", "em.state.CRITICAL", "em.col.families", "em.col.people", "em.col.housesFullPart", "em.state.NOT_ASSESSED"] as const).map((key) => tr(key))}
      >
            {snapshot.byDistrict.map((row) => (
              <tr key={row.districtId}>
                <td className={td}>{row.name}</td>
                <td className={td}>{number(row.inArea)}</td>
                <td className={td}>{number(row.affected)}</td>
                <td className={td}>{number(row.critical)}</td>
                <td className={td}>{number(row.families)}</td>
                <td className={td}>{number(row.people)}</td>
                <td className={td}>{number(row.housesFully)} / {number(row.housesPartly)}</td>
                <td className={td}>{number(row.notAssessed)}</td>
              </tr>
            ))}
            <tr className="font-bold">
              <td className={td}>{tr("em.total")}</td>
              <td className={td}>{number(t.societiesInArea)}</td>
              <td className={td}>{number(t.affected)}</td>
              <td className={td}>{number(t.critical)}</td>
              <td className={td}>{number(t.families)}</td>
              <td className={td}>{number(t.people)}</td>
              <td className={td}>{number(t.housesFully)} / {number(t.housesPartly)}</td>
              <td className={td}>{number(t.notAssessed)}</td>
            </tr>
      </IncidentTable>
      <h3 className="text-[13px] font-bold text-ink">{tr("em.report.actions")}</h3>
      {snapshot.items.length ? (
        <IncidentTable headings={[tr("em.col.item"), tr("em.action.NEEDED"), tr("em.action.DELIVERED"), tr("em.col.helpingSocieties")]}>
              {snapshot.items.map((item) => (
                <tr key={`${item.need}-${item.title}-${item.unit}`}>
                  <td className={td}>{item.title}</td>
                  <td className={td}>{quantityLine(item.needed, item.unit, tr)}</td>
                  <td className={td}>{quantityLine(item.delivered, item.unit, tr)}</td>
                  <td className={td}>{number(item.helpingSocieties)}</td>
                </tr>
              ))}
        </IncidentTable>
      ) : (
        <p className="text-[12.5px] text-ink-soft">{tr("em.report.noActions")}</p>
      )}
      <h3 className="text-[13px] font-bold text-ink">{tr("em.report.gaps")}</h3>
      <p className="text-[12.5px] text-ink">
        {t.notAssessed ? tr.plural("em.report.notSent", t.notAssessed) : tr("em.report.allSent")}{" "}
        {tr.plural("em.report.helpers", snapshot.helpingSocieties, { helped: tr.plural("em.report.helped", snapshot.helpedSocieties) })}
      </p>
      <p className="border-t border-line-soft pt-3 text-[11px] text-muted">{tr("em.report.footer", { by: report.createdBy ?? "HQ" })}</p>
    </article>
  );
}

/** A side panel over the page (D30, D32, IR03). Closing goes back to the page underneath. */
export function Drawer({ title, subtitle, closeHref, children, t = ENGLISH }: { title: string; subtitle?: ReactNode; closeHref: string; children: ReactNode } & WithT) {
  return (
    <div className="fixed inset-0 z-40 flex justify-end">
      <Link aria-label={t("em.close")} className="absolute inset-0 bg-[#1b261f]/45" href={closeHref} />
      <aside aria-labelledby="drawer-heading" aria-modal="true" className="relative h-full w-full max-w-[560px] overflow-y-auto bg-surface px-6 py-5 shadow-2xl" role="dialog">
        <div className="mb-4 flex items-start justify-between gap-3">
          <div>
            <h2 className="text-[18px] font-bold text-ink" id="drawer-heading">{title}</h2>
            {subtitle && <p className="text-[12px] text-ink-soft">{subtitle}</p>}
          </div>
          <Link aria-label={t("em.close")} className="grid size-8 place-items-center rounded-lg text-ink hover:bg-brand-mint-soft" href={closeHref}>
            <Icon className="size-4" name="close" strokeWidth={2} />
          </Link>
        </div>
        {children}
      </aside>
    </div>
  );
}

/** A centred dialog over the page (IR02, IR04). */
export function Modal({ title, subtitle, closeHref, children, t = ENGLISH }: { title: string; subtitle?: ReactNode; closeHref: string; children: ReactNode } & WithT) {
  return (
    <div className="fixed inset-0 z-40 grid place-items-center overflow-y-auto px-4 py-8">
      <Link aria-label={t("em.close")} className="fixed inset-0 bg-[#1b261f]/45" href={closeHref} />
      <section aria-labelledby="modal-heading" aria-modal="true" className="relative w-full max-w-[560px] rounded-card bg-surface px-6 py-5 shadow-2xl" role="dialog">
        <div className="mb-4 flex items-start justify-between gap-3">
          <div>
            <h2 className="text-[18px] font-bold text-ink" id="modal-heading">{title}</h2>
            {subtitle && <p className="text-[12px] text-ink-soft">{subtitle}</p>}
          </div>
          <Link aria-label={t("em.close")} className="grid size-8 place-items-center rounded-lg text-ink hover:bg-brand-mint-soft" href={closeHref}>
            <Icon className="size-4" name="close" strokeWidth={2} />
          </Link>
        </div>
        {children}
      </section>
    </div>
  );
}

/** A one-line result after an action ("Incident opened", "Reminder sent"). */
export function Notice({ tone, children }: { tone: "success" | "error"; children: ReactNode }) {
  return tone === "success" ? (
    <p className="rounded-card border border-[#c6e2cd] bg-success-bg px-4 py-2.5 text-[12px] font-semibold text-success-text" role="status">{children}</p>
  ) : (
    <p className="rounded-card border border-[#efc4bd] bg-danger-bg px-4 py-2.5 text-[12px] font-semibold text-danger-text" role="alert">{children}</p>
  );
}

/** V5 IR01 rule banner: what every signed-in user may do here. */
export function RulesBanner({ t = ENGLISH }: WithT) {
  return (
    <p className="flex items-center gap-2.5 rounded-xl border border-[var(--banner-edit-line)] bg-[var(--banner-edit-bg)] px-3.5 py-2.5 text-[12.5px] text-[var(--banner-edit-text)]">
      <Icon className="size-4 shrink-0" name="shield" strokeWidth={2} />
      {t("em.rules")}
    </p>
  );
}

