"use client";

import Link from "next/link";
import { useActionState, useEffect, useState } from "react";

import { monthName } from "@/i18n/activities";
import type { MessageKey } from "@/i18n/messages/en";
import { useI18n } from "@/i18n/provider";

import type { RecordFormResult } from "@/app/(dashboard)/societies/[id]/record-actions";
import { submitWithoutReset } from "@/lib/use-form-submit";

import { primaryButtonClass, secondaryButtonClass } from "../data-states";
import { ActivityPicker, AppliedSummary, type PickedActivity } from "./activity-picker";

const field =
  "mt-1 w-full rounded-input border border-line bg-surface px-3 py-2 text-[12px] font-normal text-ink outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring";
const label = "block text-[12px] font-semibold text-ink";
const required = <span className="text-danger-text">*</span>;

const PEOPLE: readonly (readonly [string, MessageKey, MessageKey])[] = [
  ["femaleParticipants", "act.p.female", "act.p.membersNote"],
  ["maleParticipants", "act.p.male", "act.p.membersNote"],
  ["youthParticipants", "act.p.youth", "act.p.includedAbove"],
  ["householdsBenefited", "act.p.households", "act.p.familiesNote"],
  ["womenHeadedHouseholds", "act.p.womenHeaded", "act.p.ofHouseholds"],
];

const MONTH_NUMBERS = Array.from({ length: 12 }, (_, index) => index + 1);

/**
 * V5 M09a–M09c on the desktop: details, participants, then resources and
 * partners. Issue #275: one searchable Activity Name chooses a catalogue
 * entry, which supplies the title and classification, or Other, which needs
 * a title and description. The SPC reviews the classification on approval.
 */
export function ActivityForm({
  action,
  societyId,
  spcName,
  years,
}: {
  action: (previous: RecordFormResult, form: FormData) => Promise<RecordFormResult>;
  societyId: string;
  spcName?: string;
  years: number[];
}) {
  const [state, submit, pending] = useActionState(action, {});
  const { t } = useI18n();
  const [picked, setPicked] = useState<PickedActivity>();
  const [pickError, setPickError] = useState(false);
  // Issue #277: one id for this activity, the same on a retry.
  const [mutationId, setMutationId] = useState("");
  useEffect(() => setMutationId(crypto.randomUUID()), []);
  const isOther = picked?.kind === "other";
  const back = `/societies/${societyId}/work-plan`;
  const send = submitWithoutReset(submit);
  return (
    <form
      className="mt-4 space-y-4"
      onSubmit={(event) => {
        if (!picked) {
          event.preventDefault();
          setPickError(true);
          return;
        }
        send(event);
      }}
    >
      <input name="clientMutationId" type="hidden" value={mutationId} />
      <section className="rounded-card border border-line bg-surface p-4">
        <h3 className="text-[14px] font-bold text-ink">{t("act.f.step1")}</h3>
        <div className="mt-3 grid gap-3 md:grid-cols-2">
          <div className={label}>
            <span id={`${societyId}-activity-label`}>
              {t("act.f.activity")} {required}
            </span>
            <ActivityPicker
              invalid={pickError}
              labelId={`${societyId}-activity-label`}
              onChange={(next) => {
                setPicked(next);
                if (next) setPickError(false);
              }}
              value={picked}
            />
            {pickError && (
              <span className="mt-1 block text-[11px] font-semibold text-danger-text" role="alert">
                {t("act.f.chooseActivity")}
              </span>
            )}
            {picked?.kind === "catalogue" && <AppliedSummary entry={picked.entry} />}
            {isOther && <span className="mt-1 block text-[11px] font-normal text-muted">{t("act.f.otherNote")}</span>}
          </div>
          <div className="grid grid-cols-2 gap-3">
            <label className={label}>
              {t("act.f.year")} {required}
              <select className={field} defaultValue={years[0]} name="year">
                {years.map((year) => <option key={year} value={year}>{year}</option>)}
              </select>
            </label>
            <label className={label}>
              {t("act.f.month")} {required}
              <select className={field} name="month" required>
                {MONTH_NUMBERS.map((month) => <option key={month} value={month}>{monthName(t, month)}</option>)}
              </select>
            </label>
          </div>
          {isOther && (
            <label className={`${label} md:col-span-2`}>
              {t("act.f.otherTitle")} {required}
              <input className={field} maxLength={150} minLength={3} name="name" required />
            </label>
          )}
          <label className={`${label} md:col-span-2`}>
            {isOther ? (
              <>
                {t("act.col.description")} {required}
              </>
            ) : (
              t("act.f.descriptionOptional")
            )}
            <textarea className={field} maxLength={1000} minLength={isOther ? 10 : undefined} name="description" required={isOther} rows={3} />
          </label>
          <label className={label}>
            {t("act.f.dates")}
            <input className={field} maxLength={60} name="datesLabel" placeholder={t("act.f.datesExample")} />
          </label>
        </div>
      </section>

      <section className="rounded-card border border-line bg-surface p-4">
        <h3 className="text-[14px] font-bold text-ink">{t("act.f.step2")}</h3>
        <p className="mt-1 text-[12px] text-ink-soft">{t("act.f.step2Hint")}</p>
        <div className="mt-3 grid auto-rows-fr gap-3 sm:grid-cols-2 lg:grid-cols-5">
          {PEOPLE.map(([name, title, note]) => (
            <label className="flex h-full flex-col rounded-lg border border-line p-3 text-[12px] font-semibold text-ink" key={name}>
              {t(title)}
              <input className={field} inputMode="numeric" min={0} name={name} type="number" />
              <span className="mt-auto pt-1 text-[10px] font-normal text-muted">{t(note)}</span>
            </label>
          ))}
        </div>
      </section>

      <section className="rounded-card border border-line bg-surface p-4">
        <h3 className="text-[14px] font-bold text-ink">{t("act.f.step3")}</h3>
        <div className="mt-3 grid gap-3 md:grid-cols-2">
          <label className={label}>
            {t("act.f.cost")} {required}
            <input className={field} inputMode="decimal" name="allocatedCost" required />
            <span className="mt-1 block text-[11px] font-normal text-muted">{t("act.f.costHint")}</span>
          </label>
          <label className={label}>
            {t("act.f.hours")}
            <input className={field} inputMode="numeric" min={0} name="volunteerHours" type="number" />
          </label>
          <label className={label}>
            {t("act.f.partners")}
            <input className={field} maxLength={500} name="partners" />
          </label>
          <label className={label}>
            {t("act.f.resources")}
            <input className={field} maxLength={500} name="resourcesNeeded" />
          </label>
        </div>
      </section>

      <p className="rounded-card border border-[#cfe2cf] bg-[#e8f2e6] px-4 py-3 text-[12px] text-ink-soft">
        {t.rich("act.f.goesToReview", { spc: spcName ? <strong className="text-ink">{spcName} (SPC)</strong> : t("act.f.theSpc") })}
      </p>
      {state.error && (
        <p className="rounded-lg border border-[#efc4bd] bg-danger-bg px-3 py-2 text-[12px] font-semibold text-danger-text" role="alert">
          {state.error}
        </p>
      )}
      <div className="flex justify-end gap-2.5">
        <Link className={secondaryButtonClass} href={back}>{t("sr.cancel")}</Link>
        <button className={primaryButtonClass} disabled={pending} type="submit">
          {pending ? t("rq.sending") : t("act.f.send")}
        </button>
      </div>
    </form>
  );
}
