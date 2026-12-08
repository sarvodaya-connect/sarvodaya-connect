import Link from "next/link";

import { ActivityDetails } from "@/components/dashboard/activities/activity-details";
import { ActivityReview, type ReviewKind } from "@/components/dashboard/activities/activity-review";
import { DevelopmentGoals } from "@/components/dashboard/activities/development-goals";
import { ApprovalRuleNotice } from "@/components/dashboard/activities/approval-notice";
import { NoAccessState, secondaryButtonClass } from "@/components/dashboard/data-states";
import { Pill } from "@/components/dashboard/ui/pill";
import { sentAt } from "@/i18n/activities";
import { getT } from "@/i18n/server";
import { actorName } from "@/i18n/society-record";
import { asSpc, getActivity, type ActivityDetail } from "@/lib/activities-api";
import { OTHER_ACTIVITY_REF } from "@/lib/activity-catalogue";

import { approveActivity, sendBackActivity } from "../actions";

/** Issue #275: catalogue activity, Other, or one recorded before the catalogue. */
function reviewKind(activity: ActivityDetail): ReviewKind {
  if (activity.catalogueRef && activity.applied) return { kind: "catalogue", ref: activity.catalogueRef, applied: activity.applied };
  if (activity.catalogueRef === OTHER_ACTIVITY_REF) return { kind: "other" };
  return { kind: "legacy" };
}

/** V5 SP07: review one activity, choose its UN SDGs and approve or send it back. */
export default async function ReviewActivityPage({ params }: PageProps<"/activities-to-approve/[id]">) {
  const { id } = await params;
  const [activity, t] = await Promise.all([getActivity(id, asSpc()), getT()]);
  const officer = activity.createdBy;
  const heading = (
    <div>
      <h1 className="text-[22px] font-bold text-ink">{activity.name}</h1>
      <p className="text-[12px] text-ink-soft">
        {activity.society.name}
        {officer ? ` · ${t("act.r.sentBy", { name: actorName(t, officer) })}` : ""}
        {sentAt(t, activity.submittedAt)}
      </p>
    </div>
  );

  const breadcrumb = (
    <nav aria-label={t("act.r.breadcrumb")} className="flex items-center gap-1.5 text-[11px] text-ink-soft">
      <Link className="text-brand-forest underline underline-offset-2" href="/activities-to-approve">{t("nav.activitiesToApprove")}</Link>
      <span aria-hidden>›</span>
      <span aria-current="page">{activity.name}</span>
    </nav>
  );

  if (activity.status !== "WAITING_FOR_SPC" || !activity.permissions.canReview) {
    const reviewer = activity.review?.by.displayName;
    const decided =
      activity.status === "APPROVED"
        ? reviewer
          ? t("act.r.approvedBy", { name: reviewer })
          : t("act.r.approved")
        : activity.status === "SENT_BACK"
          ? reviewer
            ? t("act.r.sentBackBy", { name: reviewer })
            : t("act.r.sentBack")
          : null;
    return (
      <>
        {breadcrumb}
        <div className="mt-3">{heading}</div>
        {decided ? (
          <section className="mt-4 rounded-card border border-line bg-surface p-4" role="status">
            <Pill tone={activity.status === "APPROVED" ? "verified" : "returned"}>
              {t(activity.status === "APPROVED" ? "act.status.APPROVED" : "act.status.SENT_BACK")}
            </Pill>
            <p className="mt-2 text-[12px] text-ink-soft">{decided}</p>
            {activity.review?.comment && <p className="mt-2 text-[12px] text-ink">“{activity.review.comment}”</p>}
          </section>
        ) : (
          <section className="mt-4 rounded-card border border-line bg-surface">
            <NoAccessState
              action={<Link className={secondaryButtonClass} href="/activities-to-approve">{t("act.r.backToActivities")}</Link>}
              description={t("act.r.noReviewBody")}
              t={t}
              title={t("act.r.noReviewTitle")}
            />
          </section>
        )}
        <ActivityDetails activity={activity} t={t} />
        <DevelopmentGoals activity={activity} t={t} />
      </>
    );
  }

  return (
    <>
      {breadcrumb}
      <div className="mt-3">
        <ApprovalRuleNotice t={t} />
      </div>
      <div className="mt-4">
        <ActivityReview
          key={activity.version}
          actions={{ approve: approveActivity.bind(null, activity.id, activity.version), sendBack: sendBackActivity.bind(null, activity.id) }}
          details={<ActivityDetails activity={activity} t={t} />}
          heading={heading}
          officerName={officer?.displayName ?? t("act.r.theOfficer")}
          review={reviewKind(activity)}
        />
      </div>
    </>
  );
}
