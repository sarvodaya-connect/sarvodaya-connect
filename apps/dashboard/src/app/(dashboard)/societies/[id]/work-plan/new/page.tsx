import Link from "next/link";
import { notFound } from "next/navigation";

import { ActivityForm } from "@/components/dashboard/activities/activity-form";
import { NoAccessState, secondaryButtonClass } from "@/components/dashboard/data-states";
import { getT } from "@/i18n/server";
import { getSocietyRecord, getWorkPlan } from "@/lib/society-record-api";
import { isSocietyRecordId } from "@/lib/society-record-format";

import { createActivity } from "../../record-actions";
import surface from "@/components/dashboard/ui/surface.module.css";

/** V5 D05w "Add activity" (M09a–M09c on the desktop). */
export default async function NewActivityPage({ params }: PageProps<"/societies/[id]/work-plan/new">) {
  const { id } = await params;
  if (!isSocietyRecordId(id)) notFound();
  const [record, plan, t] = await Promise.all([getSocietyRecord(id), getWorkPlan(id), getT()]);
  if (!plan.permissions?.canAddActivities) {
    return (
      <section className={`mt-4 ${surface.card}`}>
        <NoAccessState
          action={<Link className={secondaryButtonClass} href={`/societies/${id}/work-plan`}>{t("act.backToPlan")}</Link>}
          description={t("act.noAddBody")}
          t={t}
          title={t("act.noAddTitle")}
        />
      </section>
    );
  }
  const thisYear = new Date().getFullYear();
  const years = [...new Set([plan.year, thisYear, thisYear + 1])].sort((a, b) => b - a);
  const spc = record.staff.find((member) => member.role === "PROGRAMME_COORDINATOR");
  return (
    <>
      <h2 className="mt-4 text-[17px] font-bold text-ink">{t("act.newTitle")}</h2>
      <p className="text-[12px] text-ink-soft">{t("act.newSubtitle", { society: record.nameEn })}</p>
      <ActivityForm action={createActivity.bind(null, id)} societyId={id} spcName={spc?.displayName} years={years} />
    </>
  );
}
