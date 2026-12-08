import Link from "next/link";

import type { ActivityQueueItem } from "@sarvodaya-connect/api-contracts";

import { ApprovalRuleNotice } from "@/components/dashboard/activities/approval-notice";
import { GoalsSummary } from "@/components/dashboard/activities/development-goals";
import { EmptyState } from "@/components/dashboard/data-states";
import { Icon } from "@/components/dashboard/icon";
import { SdgChips } from "@/components/dashboard/sdg/sdg-chip";
import { Pill } from "@/components/dashboard/ui/pill";
import { approvedLabel, monthYearShort, participantsLabel, sdgList, waitingStatus } from "@/i18n/activities";
import { getT } from "@/i18n/server";
import { formatNumber, type Translator } from "@/i18n/translate";
import { getActivityQueue } from "@/lib/activities-api";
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
      <div className="rounded-card border border-[#bcd9bd] bg-success-bg px-4 py-3 text-[12px] text-success-text" role="status">
        <div className="flex flex-wrap items-start justify-between gap-2">
          <p className="flex items-center gap-2.5">
            <Icon className="size-4 shrink-0" name="success" />
            <span>
              <strong>{t("act.q.approved", { activity: approved.name, society: approved.society.name })}</strong>{" "}
              {sdgList(t, approved.sdgs)}.{approved.sentBy ? ` ${t("act.q.notified", { name: approved.sentBy.displayName })}` : ""}
            </span>
          </p>
          <Link className="font-semibold text-brand-forest underline underline-offset-2" href={`/activities-to-approve/${approved.id}`}>
            {t("goals.viewDetails")}
          </Link>
        </div>
        <div className="mt-3 rounded-lg bg-surface/70 p-3 text-ink">
          <GoalsSummary classification={approved.classification} sdgs={approved.sdgs} t={t} />
        </div>
      </div>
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
const td = "px-3 py-3 text-[12px] text-ink";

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
    t("act.q.colParticipants"),
    t("act.col.status"),
  ];
  const approvedHeadings = [t("act.col.activity"), t("act.q.colSociety"), t("act.q.colApproved"), t("act.col.sdgs")];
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
          <div className="mt-3 overflow-x-auto rounded-lg border border-line-soft">
            <table className="w-full min-w-[760px]">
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
                    <td className={td}>
                      <Link className="font-semibold text-brand-forest underline underline-offset-2" href={`/activities-to-approve/${item.id}`}>
                        {item.name}
                      </Link>
                    </td>
                    <td className={td}>{item.society.name}</td>
                    <td className={td}>{item.sentBy?.displayName ?? "—"}</td>
                    <td className={td}>{monthYearShort(t, item)}</td>
                    <td className={td}>{participantsLabel(t, item)}</td>
                    <td className={td}><Pill tone="fast-target">{waitingStatus(t, item.submittedAt, now)}</Pill></td>
                    <td className={`${td} text-right`}>
                      <Link
                        className="inline-flex rounded-button border border-line bg-surface px-4 py-2 text-[12px] font-semibold text-ink hover:border-brand-leaf"
                        href={`/activities-to-approve/${item.id}`}
                      >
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
          <div className="mt-3 overflow-x-auto rounded-lg border border-line-soft">
            <table className="w-full min-w-[760px]">
              <thead className="bg-[#f2f4f0]">
                <tr>
                  {approvedHeadings.map((heading) => (
                    <th className={th} key={heading} scope="col">{heading}</th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-line-soft">
                {queue.approvedRecently.map((item) => (
                  <tr key={item.id}>
                    <td className={td}>{item.name}</td>
                    <td className={td}>{item.society.name}</td>
                    <td className={td}>{approvedLabel(t, item.approvedAt, now)}</td>
                    <td className={td}><SdgChips sdgs={item.sdgs} t={t} /></td>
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
