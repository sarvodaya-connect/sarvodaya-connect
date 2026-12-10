import Link from "next/link";

import type {
  EmergencyHelpingCandidate,
  EmergencyIncidentDetail,
  EmergencySituationReport,
  EmergencySocietyPage,
} from "@sarvodaya-connect/api-contracts";

import { NoAccessState, primaryButtonClass, secondaryButtonClass } from "@/components/dashboard/data-states";
import { AddNeedForm, AssessmentWizard, AssignHelpersForm, PrintReportButton, ReportPicker } from "@/components/dashboard/emergencies/incident-forms";
import {
  ActionsBoard,
  ActionsSummary,
  AssessmentsTable,
  Breadcrumb,
  ByDistrictTable,
  Card,
  Drawer,
  HelpOffersList,
  HistoryList,
  IncidentHeader,
  IncidentTabs,
  IncidentTiles,
  Modal,
  Notice,
  RulesBanner,
  SituationReportDocument,
  SocietiesHelping,
  UrgentNeeds,
} from "@/components/dashboard/emergencies/incident-view";
import { Icon } from "@/components/dashboard/icon";
import { getT } from "@/i18n/server";
import { formatNumber } from "@/i18n/translate";
import { SHORT_ROLE_LABELS } from "@/lib/access";
import { getDesktopViewer } from "@/lib/current-viewer";
import { failureMessage, getHelpingCandidates, getIncident, getIncidentSocieties, getSituationReport, isNotFound } from "@/lib/emergency-api";
import { incidentTab, isUuid, needLabel, quantityLine, stateLabel } from "@/lib/emergency-format";
import { shortDateTime } from "@/lib/home-format";

import {
  addNeed,
  assignHelpers,
  closeIncident,
  completeEvidenceUpload,
  createSituationReport,
  sendAssessment,
  sendReminders,
  startEvidenceUpload,
} from "../actions";

function first(value: string | string[] | undefined) {
  return Array.isArray(value) ? value[0] : value;
}

const STATES = ["ALL", "NOT_ASSESSED", "CRITICAL", "AFFECTED", "SAFE"] as const;

const dangerOutline =
  "inline-flex h-[38px] items-center justify-center rounded-button border border-[var(--banner-incident-line)] bg-surface px-4 text-[13px] font-semibold text-danger-text hover:bg-danger-bg";

/**
 * V5 D31 (HQ) and IR01 (SPC, DDM, DM): a live incident, with the tabs D31–D33
 * and the panels IR03 (`?panel=assess`), IR04 (`?panel=close`), D32
 * (`?panel=assign&action=<id>`, `?panel=need`). The API returns only what the
 * user's scope covers and says what they may do.
 */
export default async function IncidentPage({ params, searchParams }: PageProps<"/emergencies/[id]">) {
  const [viewer, t] = await Promise.all([getDesktopViewer(), getT()]);
  const number = (value: number) => formatNumber(t.locale, value);
  const { id } = await params;
  const query = await searchParams;
  const tab = incidentTab(first(query.tab));
  const panel = first(query.panel);
  const now = new Date();
  const back = <Link className={secondaryButtonClass} href="/emergencies">{t("em.backToList")}</Link>;
  const noAccess = <NoAccessState action={back} description={t("em.noAccessText")} heading="h1" t={t} title={t("em.noAccessTitle")} />;
  if (!isUuid(id)) return noAccess;

  let detail: EmergencyIncidentDetail;
  try {
    detail = await getIncident(id);
  } catch (error) {
    if (isNotFound(error)) return noAccess;
    return (
      <section className="rounded-card border border-[#efc4bd] bg-surface p-6" role="alert">
        <h1 className="text-[15px] font-bold text-ink">{t("em.loadOneFailed")}</h1>
        <p className="mt-1 text-[12.5px] text-ink-soft">{failureMessage(error, t)}</p>
        <Link className="mt-3 inline-block text-[12.5px] font-semibold text-brand-forest underline underline-offset-2" href={`/emergencies/${id}`}>{t("em.tryAgain")}</Link>
      </section>
    );
  }
  const { incident, permissions, totals } = detail;
  const isHq = viewer.role === "HQ_ADMIN";
  const base = `/emergencies/${id}`;
  const tabHref = tab === "overview" ? base : `${base}?tab=${tab}`;

  const state = STATES.some((value) => value === first(query.state)) ? first(query.state)! : "ALL";
  const page = Math.max(1, Math.min(1000, Number(first(query.page)) || 1));
  const reportId = first(query.report);
  const actionId = first(query.action);
  const [societies, report, candidates] = await Promise.all([
    tab === "assessments" ? getIncidentSocieties(id, state, page).catch(() => null) : Promise.resolve<EmergencySocietyPage | null>(null),
    tab === "reports" && detail.reports.length
      ? getSituationReport(isUuid(reportId) ? reportId : detail.reports[0]!.id).catch(() => null)
      : Promise.resolve<EmergencySituationReport | null>(null),
    panel === "assign" && isUuid(actionId) && permissions.canAssign ? getHelpingCandidates(actionId).catch(() => null) : Promise.resolve<EmergencyHelpingCandidate[] | null>(null),
  ]);
  const need = detail.actions.find((action) => action.id === actionId);

  const headerActions = (
    <>
      {isHq ? (
        <Link className={secondaryButtonClass} href={`${base}?tab=reports`}>
          <Icon className="size-4" name="document" strokeWidth={2} />
          {t("em.situationReport")}
        </Link>
      ) : (
        permissions.canAssess && (
          <Link className={primaryButtonClass} href={`${tabHref}${tab === "overview" ? "?" : "&"}panel=assess`}>
            <Icon className="size-4" name="clipboard" strokeWidth={2} />
            {t("em.submitRapid")}
          </Link>
        )
      )}
      {permissions.canClose && <Link className={dangerOutline} href={`${tabHref}${tab === "overview" ? "?" : "&"}panel=close`}>{t("em.closeIncident")}</Link>}
    </>
  );

  return (
    <div className="flex flex-col gap-4">
      <Breadcrumb
        incident={incident}
        page={tab === "actions" ? t("em.tabs.actions") : tab === "reports" ? t("em.tabs.reports") : tab === "assessments" ? t("em.col.assessments") : undefined}
        t={t}
      />
      <IncidentHeader actions={headerActions} incident={incident} now={now} t={t} />
      {!isHq && <RulesBanner t={t} />}

      {first(query.opened) && <Notice tone="success">{t("em.n.opened")}</Notice>}
      {first(query.closed) && <Notice tone="success">{t("em.n.closed")}</Notice>}
      {first(query.closeFailed) && <Notice tone="error">{t("em.n.closeFailed")}</Notice>}
      {first(query.reminded) && <Notice tone="success">{t("em.n.reminded")}</Notice>}
      {first(query.remindedRecently) && (
        <p className="rounded-card border border-[var(--warn-ring)] bg-warn-bg px-4 py-2.5 text-[12px] font-semibold text-warn-text" role="status">
          {t("ntf.reminderRecent")}
        </p>
      )}
      {first(query.remindFailed) && <Notice tone="error">{t("em.n.remindFailed")}</Notice>}
      {first(query.added) && <Notice tone="success">{t("em.n.added")}</Notice>}
      {first(query.assigned) && <Notice tone="success">{t("em.n.assigned")}</Notice>}
      {first(query.reportFailed) && <Notice tone="error">{t("em.n.reportFailed")}</Notice>}

      <IncidentTabs counts={{ assessments: totals.assessed, actions: totals.actions, reports: detail.reports.length }} current={tab} incidentId={id} t={t} />

      {tab === "overview" && (
        <>
          <IncidentTiles t={t} totals={totals} />
          <div className="grid items-stretch gap-4 lg:grid-cols-[1.7fr_1fr]">
            <Card
              action={<Link className="text-[12px] font-semibold text-brand-forest underline underline-offset-2" href={`${base}?tab=assessments`}>{t("em.allCount", { count: number(totals.assessed) })}</Link>}
              eyebrow={t("em.col.assessments")}
              id="assessments-heading"
              title={t("em.card.assessments")}
            >
              <AssessmentsTable
                emptyText={isHq ? t("em.noAssessments") : t("em.noAssessmentsYours")}
                incidentId={id}
                rows={detail.recentAssessments}
                t={t}
                wide={isHq}
              />
            </Card>
            <div className="flex min-w-0 flex-col gap-4">
              {isHq ? (
                <>
                  <Card eyebrow={t("em.col.area")} id="district-heading" title={t("em.card.byDistrict")}>
                    <ByDistrictTable t={t} totals={totals} />
                  </Card>
                  <Card eyebrow={t("em.card.fromAssessments")} id="needs-heading" title={t("em.card.urgentNeeds")}>
                    <UrgentNeeds t={t} totals={totals} />
                  </Card>
                  <Card eyebrow={t("em.card.coordination")} id="helping-heading" title={t("em.card.helping")}>
                    <SocietiesHelping actions={detail.actions} incidentId={id} t={t} />
                  </Card>
                </>
              ) : (
                <>
                  <Card
                    action={
                      <span className="inline-flex items-center gap-1 rounded-pill bg-brand-forest px-2 py-0.5 text-[10.5px] font-semibold text-white">
                        <Icon className="size-3" name="lock" strokeWidth={2.2} />
                        {t("em.card.hqDecides")}
                      </span>
                    }
                    eyebrow={t("em.tabs.actions")}
                    id="actions-heading"
                    title={t("em.card.assignedByHq")}
                  >
                    <ActionsSummary actions={detail.actions} t={t} />
                  </Card>
                  <Card eyebrow={t("em.card.history")} id="history-heading" title={t("em.card.incidentHistory")}>
                    <HistoryList history={detail.history} t={t} />
                  </Card>
                </>
              )}
            </div>
          </div>
          {isHq && (
            <Card eyebrow={t("em.card.history")} id="history-heading" title={t("em.card.incidentHistory")}>
              <HistoryList history={detail.history} t={t} />
            </Card>
          )}
        </>
      )}

      {tab === "assessments" && (
        <section aria-labelledby="all-assessments" className="flex flex-col gap-3 rounded-card border border-line bg-surface p-4">
          <div className="flex flex-wrap items-start justify-between gap-3">
            <div>
              <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{t("em.col.assessments")}</p>
              <h2 className="text-[15px] font-bold text-ink" id="all-assessments">
                {isHq ? t("em.societiesInAreaCount", { count: number(totals.societiesInArea) }) : t("em.yourSocietiesInArea")}
              </h2>
              <p className="text-[12px] text-ink-soft">
                {t("em.assessedLine", { assessed: number(totals.assessed), notAssessed: number(totals.notAssessed) })}
                {detail.lastReminderAt ? ` · ${t("em.lastReminder", { at: shortDateTime(detail.lastReminderAt, t) })}` : ""}
              </p>
            </div>
            {permissions.canReport && incident.status !== "CLOSED" && totals.notAssessed > 0 && (
              <form action={sendReminders}>
                <input name="incidentId" type="hidden" value={id} />
                <button className={secondaryButtonClass} type="submit">
                  <Icon className="size-4" name="bell" strokeWidth={2} />
                  {t.plural("em.remind", totals.notAssessed)}
                </button>
              </form>
            )}
          </div>
          <nav aria-label={t("em.filterByStatus")} className="flex flex-wrap gap-2">
            {STATES.map((value) => (
              <Link
                aria-current={value === state ? "page" : undefined}
                className={`rounded-pill border px-3 py-1 text-[12px] font-semibold ${value === state ? "border-brand-forest bg-brand-forest text-white" : "border-line text-ink hover:bg-brand-mint-soft"}`}
                href={`${base}?tab=assessments${value === "ALL" ? "" : `&state=${value}`}`}
                key={value}
              >
                {value === "ALL" ? t("em.filter.ALL") : stateLabel(value, t)}
              </Link>
            ))}
          </nav>
          {societies ? (
            <>
              <AssessmentsTable emptyText={t("em.noMatch")} incidentId={id} rows={societies.data} t={t} wide />
              {societies.meta.totalPages > 1 && (
                <nav aria-label={t("em.pages")} className="flex items-center justify-between text-[12px] text-ink-soft">
                  <span>
                    {t("em.pageOf", { page: number(societies.meta.page), pages: number(societies.meta.totalPages), count: number(societies.meta.totalItems) })}
                  </span>
                  <span className="flex gap-2">
                    {page > 1 && <Link className={secondaryButtonClass} href={`${base}?tab=assessments&state=${state}&page=${page - 1}`}>{t("em.previous")}</Link>}
                    {page < societies.meta.totalPages && <Link className={secondaryButtonClass} href={`${base}?tab=assessments&state=${state}&page=${page + 1}`}>{t("em.next")}</Link>}
                  </span>
                </nav>
              )}
            </>
          ) : (
            <Notice tone="error">{t("em.societiesFailed")}</Notice>
          )}
        </section>
      )}

      {tab === "actions" && (
        <>
          <div className="flex flex-wrap items-center justify-between gap-3">
            <p className="flex flex-1 items-start gap-2.5 rounded-xl border border-[var(--warn-ring)] bg-warn-bg px-3.5 py-2.5 text-[12px] text-warn-text">
              <Icon className="mt-0.5 size-4 shrink-0" name="help" />
              <span>
                <strong className="block">{t("em.itemsOnly")}</strong>
                {t("em.itemsOnlyText")}
                {!isHq && ` ${t("em.itemsOnlyRoles")}`}
              </span>
            </p>
            {permissions.canAssign && (
              <Link className={primaryButtonClass} href={`${base}?tab=actions&panel=need`}>
                <Icon className="size-4" name="list" strokeWidth={2} />
                {t("em.addNeed")}
              </Link>
            )}
          </div>
          <ActionsBoard actions={detail.actions} canAssign={permissions.canAssign} incidentId={id} t={t} />
          <HelpOffersList offers={detail.helpOffers ?? []} t={t} />
        </>
      )}

      {tab === "reports" && (
        <>
          <div className="flex flex-wrap items-end gap-2.5 print:hidden">
            {detail.reports.length > 0 && (
              <ReportPicker
                current={report?.id}
                incidentId={id}
                reports={detail.reports.map((r) => ({ ...r, label: shortDateTime(r.asOf, t) }))}
              />
            )}
            {permissions.canReport && (
              <form action={createSituationReport} className="flex flex-wrap items-end gap-2.5">
                <input name="incidentId" type="hidden" value={id} />
                <label className="text-[12px] font-semibold text-ink">
                  {t("em.summaryOptional")}
                  <input
                    className="mt-1 block w-[320px] max-w-full rounded-input border border-line bg-surface px-3 py-2.5 text-[12.5px] text-ink"
                    maxLength={4000}
                    name="summary"
                    placeholder={t("em.summaryPlaceholder")}
                    type="text"
                  />
                </label>
                <button className={secondaryButtonClass} type="submit">
                  <Icon className="size-4" name="refresh" strokeWidth={2} />
                  {detail.reports.length ? t("em.refreshReport") : t("em.firstReport")}
                </button>
              </form>
            )}
            {report && <PrintReportButton />}
          </div>
          {report ? (
            <SituationReportDocument report={report} t={t} />
          ) : detail.reports.length ? (
            <Notice tone="error">{t("em.reportLoadFailed")}</Notice>
          ) : (
            <section className="rounded-card border border-line bg-surface p-8 text-center" role="status">
              <h2 className="text-[15px] font-bold text-ink">{t("em.noReports")}</h2>
              <p className="mt-1 text-[12.5px] text-ink-soft">{permissions.canReport ? t("em.noReportsCan") : t("em.noReportsHq")}</p>
            </section>
          )}
        </>
      )}

      {panel === "assess" && permissions.canAssess && (
        <Drawer closeHref={tabHref} subtitle={`${incident.reference} · ${incident.title}`} t={t} title={t("em.rapidAssessment")}>
          <AssessmentWizard
            closeHref={tabHref}
            completeUpload={completeEvidenceUpload}
            incident={incident}
            initialSocietyId={first(query.society)}
            send={sendAssessment}
            societies={detail.assessableSocieties}
            startUpload={startEvidenceUpload}
          />
        </Drawer>
      )}

      {panel === "close" && permissions.canClose && (
        <Modal closeHref={tabHref} t={t} title={t("em.closeTitle", { reference: incident.reference })}>
          <form action={closeIncident} className="flex flex-col gap-4">
            <input name="incidentId" type="hidden" value={id} />
            <p className="text-[13px] text-ink">
              {t("em.closeOpened", { title: incident.title, at: shortDateTime(incident.openedAt, t), name: incident.openedBy.name ?? t("em.someone") })}
            </p>
            <p className="flex gap-2.5 rounded-xl border border-[var(--warn-ring)] bg-warn-bg px-3.5 py-2.5 text-[12px] text-warn-text">
              <Icon className="mt-0.5 size-4 shrink-0" name="alert" />
              <span>
                <strong className="block">{t("em.afterClosing")}</strong>
                {t("em.afterClosingText")}
              </span>
            </p>
            <p className="text-[12px] text-ink-soft">{t("em.closeRecorded", { name: viewer.displayName, role: SHORT_ROLE_LABELS[viewer.role] })}</p>
            <div className="flex justify-end gap-2.5">
              <Link className={secondaryButtonClass} href={tabHref}>{t("em.keepOpen")}</Link>
              <button className="inline-flex h-[38px] items-center rounded-button bg-danger-dot px-4 text-[13px] font-semibold text-white hover:bg-danger-text" type="submit">
                {t("em.closeIncident")}
              </button>
            </div>
          </form>
        </Modal>
      )}

      {panel === "assign" && permissions.canAssign && (
        <Drawer
          closeHref={`${base}?tab=actions`}
          subtitle={
            need
              ? t("em.needSubtitle", {
                  need: t.locale === "en" ? needLabel(need.need, t).toLowerCase() : needLabel(need.need, t),
                  quantity: quantityLine(need.quantity, need.unit, t),
                  society: need.forSociety?.name ?? t("em.aSociety"),
                  district: need.forSociety?.districtName ?? "",
                })
              : undefined
          }
          t={t}
          title={t("em.assignTitle")}
        >
          {need && candidates ? (
            <AssignHelpersForm action={assignHelpers} candidates={candidates} incidentId={id} need={need} now={now} />
          ) : (
            <Notice tone="error">{t("em.needNotFound")}</Notice>
          )}
        </Drawer>
      )}

      {panel === "need" && permissions.canAssign && (
        <Drawer closeHref={`${base}?tab=actions`} subtitle={`${incident.reference} · ${incident.title}`} t={t} title={t("em.addNeed")}>
          <AddNeedForm action={addNeed} incidentId={id} societies={detail.assessableSocieties} />
        </Drawer>
      )}
    </div>
  );
}
