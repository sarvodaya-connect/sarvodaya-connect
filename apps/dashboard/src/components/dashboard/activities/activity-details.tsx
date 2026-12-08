import { Icon } from "@/components/dashboard/icon";
import { activitySectors, dimensionName, lkr, whenLabel } from "@/i18n/activities";
import type { MessageKey } from "@/i18n/messages/en";
import { formatNumber, type Translator } from "@/i18n/translate";
import type { ActivityDetail } from "@/lib/activities-api";
import { OTHER_ACTIVITY_REF } from "@/lib/activity-catalogue";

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

export function ActivityDetails({ activity, t }: { activity: ActivityDetail; t: Translator }) {
  const count = (value: number | undefined | null) => (value == null ? "—" : formatNumber(t.locale, value));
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
        <Field label={t("act.col.sector")} value={activitySectors(t, activity)} />
        <Field label={t("act.f.dimension")} value={activity.dimension ? dimensionName(t, activity.dimension) : undefined} />
        <Field label={t("act.r.cost")} value={t("act.r.costPlanning", { amount: lkr(t, activity.allocatedCost) })} />
        <Field label={t("act.r.partners")} value={activity.partners} />
        <Field label={t("act.r.hours")} value={activity.volunteerHours == null ? undefined : count(activity.volunteerHours)} />
      </dl>
      {activity.resourcesNeeded && (
        <dl className="mt-4">
          <Field label={t("act.r.resources")} value={activity.resourcesNeeded} />
        </dl>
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
