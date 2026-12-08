import Link from "next/link";

import type { WorkPlanActivity, WorkPlanOverview as WorkPlan } from "@sarvodaya-connect/api-contracts";

import { activitySectors, lkr, monthName } from "@/i18n/activities";
import { ENGLISH } from "@/i18n/english";
import { actorName, recordDate } from "@/i18n/society-record";
import { formatNumber, type Translator } from "@/i18n/translate";

import { Icon } from "../icon";
import { SdgChips } from "../sdg/sdg-chip";
import { Pill } from "../ui/pill";
import surface from "@/components/dashboard/ui/surface.module.css";

const MONTH_NUMBERS = Array.from({ length: 12 }, (_, index) => index + 1);

/** V5 statuses: only approved activities count in the dashboards. */
export function ActivityStatusPill({ activity, t = ENGLISH }: { activity: Pick<WorkPlanActivity, "status">; t?: Translator }) {
  if (activity.status === "APPROVED") return <Pill tone="verified">{t("act.status.APPROVED")}</Pill>;
  if (activity.status === "SENT_BACK") return <Pill tone="returned">{t("act.status.SENT_BACK")}</Pill>;
  return <Pill tone="fast-target">{t("act.status.WAITING_FOR_SPC")}</Pill>;
}

/** D05w: the society's planned activities by month. Planning figures only. */
export function WorkPlanOverview({ plan, societyId, t = ENGLISH }: { plan: WorkPlan; societyId: string; t?: Translator }) {
  const perMonth = MONTH_NUMBERS.map((month) => plan.activities.filter((activity) => activity.month === month).length);
  const count = (value: number) => formatNumber(t.locale, value);
  const headings = [
    t("act.col.month"),
    t("act.col.activity"),
    t("act.col.description"),
    t("act.col.sector"),
    t("act.col.status"),
    t("act.col.sdgs"),
    t("act.col.allocated"),
  ];
  return (
    <>
      <div className="mt-4 flex flex-wrap items-center gap-3">
        <div className="flex min-w-[280px] flex-1 items-start gap-2.5 rounded-card border border-dashed border-[#ead9a7] bg-warn-bg px-4 py-3 text-[11px] text-warn-text">
          <Icon className="mt-0.5 size-4 shrink-0" name="clipboard" />
          <div>
            <p className="font-bold">{t("act.planningOnly")}</p>
            <p>{t("act.planningOnlyBody")}</p>
          </div>
        </div>
        {plan.permissions?.canAddActivities && (
          <Link
            className="inline-flex items-center gap-2 rounded-button bg-brand-action px-4 py-2.5 text-[12px] font-semibold text-white hover:bg-brand-action-pressed"
            href={`/societies/${societyId}/work-plan/new?year=${plan.year}`}
          >
            {t("act.add")}
          </Link>
        )}
      </div>
      {plan.counts && plan.activities.length > 0 && (
        <p className="mt-3 text-[12px] text-ink-soft">
          {t.rich("act.counts", {
            planned: <strong className="text-ink">{count(plan.counts.planned)}</strong>,
            approved: count(plan.counts.approved),
            waiting: count(plan.counts.waiting),
            sentBack: plan.counts.sentBack ? t("act.countsSentBack", { count: count(plan.counts.sentBack) }) : "",
          })}
        </p>
      )}

      <ol aria-label={t("act.perMonth", { year: plan.year })} className={`mt-3 grid grid-cols-6 gap-2 ${surface.card} p-3 md:grid-cols-12`}>
        {MONTH_NUMBERS.map((month, index) => (
          <li
            className={`rounded-lg px-2 py-1.5 text-center ${perMonth[index] ? "bg-brand-mint text-brand-forest" : "bg-[#f4f5f2] text-[#a3aba5]"}`}
            key={month}
          >
            <span className="block text-[10px] font-semibold">{monthName(t, month, "short")}</span>
            <span className="block text-[12px] font-bold">{perMonth[index] ? count(perMonth[index]) : "–"}</span>
          </li>
        ))}
      </ol>

      {plan.activities.length === 0 ? (
        <p className={`mt-3 ${surface.card} px-5 py-8 text-center text-[12px] text-muted`}>
          {t("act.noneYet", { year: plan.year })}
        </p>
      ) : (
        <div className={`mt-3 overflow-x-auto ${surface.card}`}>
          <table className="w-full min-w-[980px] text-left text-[11px]">
            <thead className="bg-[#f6f7f4] text-[10px] text-muted">
              <tr>
                {headings.map((heading) => (
                  <th className="px-4 py-2 font-medium" key={heading}>{heading}</th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-line-soft">
              {plan.activities.map((activity) => (
                <tr key={activity.id}>
                  <td className="px-4 py-2.5 text-ink-soft">{monthName(t, activity.month, "short")}</td>
                  <td className="px-4 py-2.5 font-bold text-ink">
                    <Link
                      className="text-brand-forest underline underline-offset-2"
                      href={`/societies/${societyId}/work-plan/${activity.id}`}
                      prefetch={false}
                    >
                      {activity.name}
                    </Link>
                    {activity.datesLabel && <span className="block text-[10px] font-normal text-muted">{activity.datesLabel}</span>}
                  </td>
                  <td className="px-4 py-2.5 text-ink-soft">{activity.description}</td>
                  <td className="px-4 py-2.5 text-ink-soft">{activitySectors(t, activity) ?? "—"}</td>
                  <td className="px-4 py-2.5"><ActivityStatusPill activity={activity} t={t} /></td>
                  <td className="px-4 py-2.5"><SdgChips sdgs={activity.sdgs ?? []} t={t} /></td>
                  <td className="px-4 py-2.5 font-bold text-ink">{count(activity.allocatedCost)}</td>
                </tr>
              ))}
            </tbody>
          </table>
          <div className="flex flex-wrap justify-between gap-2 border-t border-line-soft px-4 py-2.5 text-[10px]">
            <span className="text-muted">
              {plan.lastChange ? t("act.lastChanged", { name: actorName(t, plan.lastChange.by), date: recordDate(t, plan.lastChange.at) }) : ""}
            </span>
            <span className="font-bold text-ink">{t("act.totalAllocated", { amount: lkr(t, plan.totalAllocated) })}</span>
          </div>
        </div>
      )}
    </>
  );
}
