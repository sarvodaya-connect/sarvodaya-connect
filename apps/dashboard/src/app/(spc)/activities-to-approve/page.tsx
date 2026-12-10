import Link from "next/link";

import type { ActivityQueueItem } from "@sarvodaya-connect/api-contracts";

import { ApprovalRuleNotice } from "@/components/dashboard/activities/approval-notice";
import { DimensionTag, SdgList, SectorList } from "@/components/dashboard/classification/classification";
import { EmptyState } from "@/components/dashboard/data-states";
import { Icon, type IconName } from "@/components/dashboard/icon";
import { ACTION_COLOURS, type ActionColour, tint } from "@/components/dashboard/ui/action-card";
import { Pill } from "@/components/dashboard/ui/pill";
import { approvedLabel, monthYearShort, participantsLabel, sdgList, waitingStatus } from "@/i18n/activities";
import { getT } from "@/i18n/server";
import { formatNumber, type Translator } from "@/i18n/translate";
import { getActivityQueue } from "@/lib/activities-api";
import { OTHER_ACTIVITY_REF } from "@/lib/activity-catalogue";
import { resolveClassification } from "@/lib/classification";
import { isDemoMode } from "@/lib/platform-api";

function first(value: string | string[] | undefined) {
  return Array.isArray(value) ? value[0] : value;
}

function DecisionBanner({
  queue,
  approvedId,
  sentBackId,
  t,
}: {
  queue: { approvedRecently: ActivityQueueItem[] };
  approvedId?: string;
  sentBackId?: string;
  t: Translator;
}) {
  const approved = approvedId && queue.approvedRecently.find((item) => item.id === approvedId);
  if (approved) {
    return (
      <p className="flex items-center gap-2.5 rounded-card border border-[#bcd9bd] bg-success-bg px-4 py-2.5 text-[12px] text-success-text" role="status">
        <Icon className="size-4 shrink-0" name="success" />
        <span>
          <strong>{t("act.q.approved", { activity: approved.name, society: approved.society.name })}</strong>{" "}
          {sdgList(t, approved.sdgs)}.{approved.sentBy ? ` ${t("act.q.notified", { name: approved.sentBy.displayName })}` : ""}
        </span>
      </p>
    );
  }
  if (sentBackId) {
    return (
      <p className="flex items-center gap-2.5 rounded-card border border-[#ead9a7] bg-warn-bg px-4 py-2.5 text-[12px] text-warn-text" role="status">
        <Icon className="size-4 shrink-0" name="undo" />
        <span>{t("act.q.sentBack")}</span>
      </p>
    );
  }
  return null;
}

const th = "px-3 py-2.5 text-left text-[11px] font-medium text-muted";
const td = "px-3 py-3 align-top text-[12px] text-ink";

/** A summary figure with its icon in a soft tint, as the SPC home's figures. */
function Figure({ colour, icon, label, value, detail }: { colour: ActionColour; icon: IconName; label: string; value: string; detail?: string }) {
  const accent = ACTION_COLOURS[colour];
  return (
    <li className="flex min-w-0 items-center gap-3 rounded-2xl border border-line bg-surface p-4">
      <span aria-hidden="true" className="grid size-10 shrink-0 place-items-center rounded-xl" style={{ backgroundColor: tint(accent, 12), color: accent }}>
        <Icon className="size-5" name={icon} strokeWidth={2} />
      </span>
      <span className="min-w-0">
        <span className="block text-[12px] font-semibold text-ink-soft">{label}</span>
        <strong className="block text-[24px] font-bold leading-tight text-ink">{value}</strong>
        {detail && <span className="block truncate text-[11px] text-muted">{detail}</span>}
      </span>
    </li>
  );
}

/** What the catalogue applied: the dimension and the primary sector, or "Other" for the SPC to classify. */
function Classification({ item, t }: { item: ActivityQueueItem; t: Translator }) {
  if (item.catalogueRef === OTHER_ACTIVITY_REF) {
    return (
      <span className="inline-flex rounded-full border border-[#efdda5] bg-warn-bg px-2 py-0.5 text-[10.5px] font-semibold text-warn-text">
        {t("cls.otherToClassify")}
      </span>
    );
  }
  const classification = resolveClassification(item);
  if (!classification.dimension && classification.sectors.length === 0 && !classification.fallbackSector) return <span className="text-muted">—</span>;
  // The primary sector is enough to sort the queue by; the review page shows the rest.
  const primary = classification.sectors.filter((sector) => sector.primary);
  return (
    <span className="flex flex-col items-start gap-1.5">
      {classification.dimension && <DimensionTag dimension={classification.dimension} size="sm" t={t} />}
      {(classification.sectors.length > 0 || classification.fallbackSector) && (
        <SectorList fallback={classification.fallbackSector} sectors={primary.length ? primary : classification.sectors} t={t} />
      )}
    </span>
  );
}

/** V5 SP06 (and SP08 after an approval): the SPC's waiting activities and recent approvals. */
export default async function ActivitiesToApprovePage({ searchParams }: PageProps<"/activities-to-approve">) {
  const params = await searchParams;
  const [queue, t] = await Promise.all([getActivityQueue(), getT()]);
  const now = new Date();
  const waitingHeadings = [
    t("act.col.activity"),
    t("act.q.colSociety"),
    t("act.q.colSentBy"),
    t("act.q.colWhen"),
    t("cls.classification"),
    t("act.q.colParticipants"),
    t("act.col.status"),
  ];
  const approvedHeadings = [t("act.col.activity"), t("act.q.colSociety"), t("act.q.colApproved"), t("act.r.sectors"), t("act.col.sdgs")];
  return (
    <>
      <div className="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h1 className="text-[22px] font-bold text-ink">{t("nav.activitiesToApprove")}</h1>
          <p className="text-[12px] text-ink-soft">
            {t.plural("act.q.waitingFrom", queue.societyCount, { waiting: formatNumber(t.locale, queue.waiting.length) })}
          </p>
        </div>
        {isDemoMode() && <Pill tone="preview">{t("act.demo")}</Pill>}
      </div>

      <ul aria-label={t("home.keyFigures")} className="mt-4 grid gap-3 sm:grid-cols-3">
        <Figure
          colour={queue.waiting.length ? "economy" : "leaf"}
          detail={queue.waiting.length ? t("home.approveDetail") : t("home.noneWaiting")}
          icon="clock"
          label={t("act.q.figureWaiting")}
          value={formatNumber(t.locale, queue.waiting.length)}
        />
        <Figure colour="leaf" icon="success" label={t("act.q.approvedTitle")} value={formatNumber(t.locale, queue.approvedRecently.length)} />
        <Figure colour="members" icon="society" label={t("home.assignedSocieties")} value={formatNumber(t.locale, queue.societyCount)} />
      </ul>

      <div className="mt-4 space-y-3">
        <DecisionBanner approvedId={first(params.approved)} queue={queue} sentBackId={first(params.sentBack)} t={t} />
        <ApprovalRuleNotice t={t} />
      </div>

      <section aria-labelledby="waiting-heading" className="mt-4 rounded-card border border-line bg-surface p-4">
        <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{t("act.q.eyebrowWaiting")}</p>
        <h2 className="text-[15px] font-bold text-ink" id="waiting-heading">{t("act.q.waitingCount", { count: formatNumber(t.locale, queue.waiting.length) })}</h2>
        {queue.waiting.length === 0 ? (
          <div className="mt-3">
            <EmptyState
              description={t("act.q.emptyBody")}
              icon="success"
              title={t("act.q.emptyTitle")}
            />
          </div>
        ) : (
          <div className="relative mt-3 overflow-x-auto rounded-lg border border-line-soft">
            <table className="w-full min-w-[920px]">
              <thead className="bg-[#f2f4f0]">
                <tr>
                  {waitingHeadings.map((heading) => (
                    <th className={th} key={heading} scope="col">{heading}</th>
                  ))}
                  <th className={th}><span className="sr-only">{t("act.q.review")}</span></th>
                </tr>
              </thead>
              <tbody className="divide-y divide-line-soft">
                {queue.waiting.map((item) => (
                  <tr key={item.id}>
                    <td className={`${td} max-w-[280px]`}>
                      <Link className="font-semibold text-brand-forest underline underline-offset-2" href={`/activities-to-approve/${item.id}`}>
                        {item.name}
                      </Link>
                      {item.catalogueRef && item.catalogueRef !== OTHER_ACTIVITY_REF && (
                        <span className="mt-1 block text-[10.5px] text-muted">{t("act.r.reference")} {item.catalogueRef}</span>
                      )}
                    </td>
                    <td className={td}>{item.society.name}</td>
                    <td className={td}>{item.sentBy?.displayName ?? "—"}</td>
                    <td className={td}>{monthYearShort(t, item)}</td>
                    <td className={td}><Classification item={item} t={t} /></td>
                    <td className={td}>{participantsLabel(t, item)}</td>
                    <td className={td}><Pill tone="fast-target">{waitingStatus(t, item.submittedAt, now)}</Pill></td>
                    <td className={`${td} text-right`}>
                      <Link
                        className="inline-flex items-center gap-1.5 whitespace-nowrap rounded-button bg-brand-action px-4 py-2 text-[12px] font-semibold text-white hover:bg-brand-action-pressed focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-leaf focus-visible:ring-offset-2"
                        href={`/activities-to-approve/${item.id}`}
                      >
                        <Icon className="size-4" name="review" strokeWidth={2} />
                        {t("act.q.review")}<span className="sr-only">: {item.name}</span>
                      </Link>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section aria-labelledby="approved-heading" className="mt-4 rounded-card border border-line bg-surface p-4">
        <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{t("act.q.eyebrowApproved")}</p>
        <h2 className="text-[15px] font-bold text-ink" id="approved-heading">{t("act.q.approvedTitle")}</h2>
        {queue.approvedRecently.length === 0 ? (
          <p className="mt-3 rounded-lg bg-[#f4f5f1] px-4 py-6 text-center text-[12px] text-muted">
            {t("act.q.noneApproved")}
          </p>
        ) : (
          <div className="relative mt-3 overflow-x-auto rounded-lg border border-line-soft">
            <table className="w-full min-w-[860px]">
              <thead className="bg-[#f2f4f0]">
                <tr>
                  {approvedHeadings.map((heading) => (
                    <th className={th} key={heading} scope="col">{heading}</th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-line-soft">
                {queue.approvedRecently.map((item) => {
                  const classification = resolveClassification(item);
                  return (
                    <tr key={item.id}>
                      <td className={`${td} max-w-[260px]`}>{item.name}</td>
                      <td className={td}>{item.society.name}</td>
                      <td className={td}>{approvedLabel(t, item.approvedAt, now)}</td>
                      <td className={td}><SectorList fallback={classification.fallbackSector} sectors={classification.sectors} t={t} /></td>
                      <td className={td}><SdgList inline={false} sdgs={classification.sdgs} t={t} /></td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
