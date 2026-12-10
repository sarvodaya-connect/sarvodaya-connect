import Link from "next/link";

import type { ActivityDetail } from "@/lib/activities-api";

import { ActivityReview, type ReviewKind } from "@/components/dashboard/activities/activity-review";
import { ApprovalRuleNotice } from "@/components/dashboard/activities/approval-notice";
import { ClassificationPanel } from "@/components/dashboard/classification/classification";
import { NoAccessState, secondaryButtonClass } from "@/components/dashboard/data-states";
import { Icon } from "@/components/dashboard/icon";
import { Pill } from "@/components/dashboard/ui/pill";
import { lkr, sentAt, whenLabel } from "@/i18n/activities";
import type { MessageKey } from "@/i18n/messages/en";
import { getT } from "@/i18n/server";
import { actorName } from "@/i18n/society-record";
import { formatNumber, type Translator } from "@/i18n/translate";
import { getActivity } from "@/lib/activities-api";
import { OTHER_ACTIVITY_REF } from "@/lib/activity-catalogue";
import { resolveClassification } from "@/lib/classification";

import { approveActivity, sendBackActivity } from "../actions";

function Field({ label, value }: { label: string; value?: string | number | null }) {
  return (
    <div>
      <dt className="text-[11px] text-muted">{label}</dt>
      <dd className="text-[13px] font-semibold text-ink">{value ?? "—"}</dd>
    </div>
  );
}

const PEOPLE: { key: keyof ActivityDetail; label: MessageKey; note: MessageKey }[] = [
  { key: "femaleParticipants", label: "act.p.female", note: "act.p.membersNote" },
  { key: "maleParticipants", label: "act.p.male", note: "act.p.membersNote" },
  { key: "youthParticipants", label: "act.p.youth", note: "act.p.includedAbove" },
  { key: "householdsBenefited", label: "act.p.households", note: "act.p.familiesNote" },
  { key: "womenHeadedHouseholds", label: "act.p.womenHeaded", note: "act.p.ofHouseholds" },
];

/** Issue #275: catalogue activity, Other, or one recorded before the catalogue. */
function reviewKind(activity: ActivityDetail): ReviewKind {
  if (activity.catalogueRef && activity.applied) return { kind: "catalogue", ref: activity.catalogueRef, applied: activity.applied };
  if (activity.catalogueRef === OTHER_ACTIVITY_REF) return { kind: "other" };
  return { kind: "legacy" };
}

/**
 * `showClassification` is off while the SPC reviews a catalogue or Other
 * activity: the Classification section below shows it, with what they add.
 * An older activity's review chooses SDGs only, so its sector shows here.
 */
function ActivityDetails({ activity, t, showClassification = true }: { activity: ActivityDetail; t: Translator; showClassification?: boolean }) {
  const count = (value: number | undefined | null) => (value == null ? "—" : formatNumber(t.locale, value));
  const classification = resolveClassification(activity);
  const classified = Boolean(classification.dimension || classification.sectors.length || classification.fallbackSector || classification.sdgs.length);
  return (
    <section aria-labelledby="details-heading" className="mt-4 rounded-card border border-line bg-surface p-4">
      <div className="flex items-start justify-between gap-2">
        <div>
          <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{t("act.r.eyebrowDetails")}</p>
          <h2 className="text-[15px] font-bold text-ink" id="details-heading">{t("act.r.details")}</h2>
        </div>
        <span className="inline-flex items-center gap-1 rounded-full bg-[#eef1ec] px-2.5 py-0.5 text-[10px] font-semibold text-ink-soft">
          <Icon className="size-3" name="lock" /> {t("sr.viewOnly")}
        </span>
      </div>
      {activity.description && <p className="mt-3 text-[13px] text-ink">{activity.description}</p>}
      <dl className="mt-4 grid gap-4 sm:grid-cols-3">
        {activity.catalogueRef && (
          <Field
            label={t("act.r.reference")}
            value={activity.catalogueRef === OTHER_ACTIVITY_REF ? t("act.r.notListed") : activity.catalogueRef}
          />
        )}
        <Field label={t("act.q.colWhen")} value={whenLabel(t, activity)} />
        <Field label={t("act.r.cost")} value={t("act.r.costPlanning", { amount: lkr(t, activity.allocatedCost) })} />
        <Field label={t("act.r.partners")} value={activity.partners} />
        <Field label={t("act.r.hours")} value={activity.volunteerHours == null ? undefined : count(activity.volunteerHours)} />
      </dl>
      {activity.resourcesNeeded && (
        <dl className="mt-4">
          <Field label={t("act.r.resources")} value={activity.resourcesNeeded} />
        </dl>
      )}
      {showClassification && classified && (
        <>
          <h3 className="mt-5 border-t border-line-soft pt-4 text-[13px] font-bold text-ink">{t("cls.classification")}</h3>
          <ClassificationPanel classification={classification} className="mt-3" t={t} />
        </>
      )}
      <h3 className="mt-5 border-t border-line-soft pt-4 text-[13px] font-bold text-ink">{t("act.r.people")}</h3>
      <ul className="mt-3 grid auto-rows-fr gap-3 sm:grid-cols-2 lg:grid-cols-5">
        {PEOPLE.map(({ key, label, note }) => (
          <li className="flex h-full flex-col rounded-lg border border-line px-3 py-2.5" key={key}>
            <span className="text-[11px] text-ink-soft">{t(label)}</span>
            <span className="text-[22px] font-bold text-ink">{count(activity[key] as number | undefined)}</span>
            <span className="mt-auto text-[10px] text-muted">{t(note)}</span>
          </li>
        ))}
      </ul>
    </section>
  );
}

/** V5 SP07: review one activity, choose its UN SDGs and approve or send it back. */
export default async function ReviewActivityPage({ params }: PageProps<"/activities-to-approve/[id]">) {
  const { id } = await params;
  const [activity, t] = await Promise.all([getActivity(id), getT()]);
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
          details={<ActivityDetails activity={activity} showClassification={reviewKind(activity).kind === "legacy"} t={t} />}
          heading={heading}
          officerName={officer?.displayName ?? t("act.r.theOfficer")}
          review={reviewKind(activity)}
        />
      </div>
    </>
  );
}
