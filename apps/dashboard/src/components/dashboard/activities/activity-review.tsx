"use client";

import { useState, useTransition } from "react";

import type { ActivityApprovalInput, ActivityCategory, ActivityDimension, AppliedClassification } from "@sarvodaya-connect/api-contracts";

import { categoryName, dimensionName } from "@/i18n/activities";
import { useI18n } from "@/i18n/provider";
import { catalogueActivity, SPC_CATEGORY_CODES } from "@/lib/activity-catalogue";
import { ACTIVITY_DIMENSIONS } from "@/lib/v5-constants";

import { ClassificationIcon, DimensionTag } from "../classification/classification";
import { SdgSelector } from "../sdg/sdg-selector";

type Decide = {
  approve: (input: ActivityApprovalInput) => Promise<{ error?: string; reload?: boolean }>;
  sendBack: (comment: string) => Promise<{ error?: string; reload?: boolean }>;
};

/**
 * Issue #275: how the activity is classified. A catalogue activity arrives
 * with its applied classification, which stays fixed; the SPC classifies
 * Other; activities from before the catalogue keep the SDG-only review.
 */
export type ReviewKind =
  | { kind: "catalogue"; ref: string; applied: AppliedClassification }
  | { kind: "other" }
  | { kind: "legacy" };

const buttonBase =
  "inline-flex items-center gap-2 rounded-button px-4 py-2.5 text-[13px] font-semibold disabled:cursor-not-allowed disabled:opacity-60";

/**
 * V5 SP07: the SPC chooses the UN SDGs and approves, or sends the activity
 * back with an optional note (M51b). Both buttons are off while one is saving.
 */
export function ActivityReview({
  actions,
  details,
  heading,
  initialSdgs = [],
  officerName,
  review = { kind: "legacy" },
}: {
  actions: Decide;
  details: React.ReactNode;
  heading: React.ReactNode;
  initialSdgs?: number[];
  officerName: string;
  review?: ReviewKind;
}) {
  const { t } = useI18n();
  const [reload, setReload] = useState(false);
  const [sdgs, setSdgs] = useState<number[]>(initialSdgs);
  const [categories, setCategories] = useState<ActivityCategory[]>([]);
  const [dimension, setDimension] = useState<ActivityDimension>();
  const lockedSdgs = review.kind === "catalogue" ? review.applied.sdgs : [];
  const lockedCategories = review.kind === "catalogue" ? review.applied.categories : [];
  // The methodology's primary sector and SDG: the catalogue entry's first ones.
  const entry = review.kind === "catalogue" ? catalogueActivity(review.ref) : undefined;
  const primarySector = entry && lockedCategories.includes(entry.sectors[0]!) ? entry.sectors[0] : undefined;
  const primarySdg = entry && lockedSdgs.includes(entry.sdgs[0]!) ? entry.sdgs[0] : undefined;
  const totalSdgs = new Set([...lockedSdgs, ...sdgs]).size;
  const [error, setError] = useState<string>();
  const [pending, setPending] = useState<"approve" | "send-back">();
  const [sendingBack, setSendingBack] = useState(false);
  const [comment, setComment] = useState("");
  const [, startTransition] = useTransition();

  /** What the API needs for this kind of activity, or the first thing missing. */
  function approval(): ActivityApprovalInput | string {
    if (review.kind === "catalogue") return { categories, sdgs };
    if (review.kind === "other") {
      if (!dimension) return t("act.r.chooseDimension");
      if (categories.length === 0) return t("act.r.chooseSector");
      if (sdgs.length === 0) return t("act.r.chooseOne");
      return { dimensions: [dimension], categories, sdgs };
    }
    return sdgs.length ? { sdgs } : t("act.r.chooseOne");
  }

  function run(kind: "approve" | "send-back") {
    setError(undefined);
    const input = kind === "approve" ? approval() : undefined;
    if (typeof input === "string") {
      setError(input);
      return;
    }
    setPending(kind);
    startTransition(async () => {
      const result = input ? await actions.approve(input) : await actions.sendBack(comment);
      setPending(undefined);
      if (result?.error) setError(result.error);
      if (result?.reload) setReload(true);
    });
  }

  const busy = pending !== undefined || reload;
  const approveLabel =
    pending === "approve" ? t("act.r.approving") : totalSdgs ? t.plural("act.r.approveWith", totalSdgs) : t("act.r.approve");

  return (
    <>
      <div className="flex flex-wrap items-start justify-between gap-3">
        {heading}
        <div className="flex flex-wrap gap-2">
        <button
          className={`${buttonBase} border border-line bg-surface text-ink hover:border-brand-leaf`}
          disabled={busy}
          onClick={() => setSendingBack(true)}
          type="button"
        >
          {t("act.r.sendBack")}
        </button>
        <button
          className={`${buttonBase} bg-brand-action text-white hover:bg-brand-action-pressed`}
          disabled={busy}
          onClick={() => run("approve")}
          type="button"
        >
          <svg aria-hidden className="size-4" fill="none" stroke="currentColor" strokeWidth={2} viewBox="0 0 24 24">
            <circle cx="12" cy="12" r="9" />
            <path d="m8 12 3 3 5-6" strokeLinecap="round" strokeLinejoin="round" />
          </svg>
          {approveLabel}
        </button>
        </div>
      </div>

      {error && (
        <p className="mt-3 rounded-lg border border-[#efc4bd] bg-danger-bg px-3 py-2 text-[12px] font-semibold text-danger-text" role="alert">
          {error}
          {reload && (
            <button className="ml-2 underline" onClick={() => globalThis.location.reload()} type="button">
              {t("n.tryAgain")}
            </button>
          )}
        </p>
      )}

      {sendingBack && (
        <div
          aria-labelledby="send-back-title"
          aria-modal="true"
          className="fixed inset-0 z-40 flex items-center justify-center bg-[#1b2a22]/40 p-4"
          role="dialog"
        >
          <div className="w-full max-w-md rounded-card bg-surface p-5 shadow-xl">
            <h2 className="text-[16px] font-bold text-ink" id="send-back-title">{t("act.r.sendBackTitle", { name: officerName })}</h2>
            <p className="mt-1 text-[12px] text-ink-soft">
              {t("act.r.sendBackBody")}
            </p>
            <label className="mt-3 block text-[12px] font-semibold text-ink">
              {t("act.r.whatChange")}
              <textarea
                className="mt-1 w-full rounded-input border border-line px-3 py-2 text-[12px] font-normal outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring"
                disabled={busy}
                maxLength={500}
                onChange={(event) => setComment(event.target.value)}
                rows={3}
                value={comment}
              />
            </label>
            <div className="mt-4 flex justify-end gap-2">
              <button
                className={`${buttonBase} border border-line bg-surface text-ink`}
                disabled={busy}
                onClick={() => setSendingBack(false)}
                type="button"
              >
                {t("sr.cancel")}
              </button>
              <button
                className={`${buttonBase} bg-brand-action text-white hover:bg-brand-action-pressed`}
                disabled={busy}
                onClick={() => run("send-back")}
                type="button"
              >
                {pending === "send-back" ? t("act.r.sendingBack") : t("act.r.sendBack")}
              </button>
            </div>
          </div>
        </div>
      )}

      {details}

      {review.kind === "legacy" ? (
        <section aria-labelledby="sdg-heading" className="mt-4 rounded-card border border-line bg-surface p-4">
          <div className="flex items-start justify-between gap-2">
            <div>
              <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{t("act.r.eyebrowChoose")}</p>
              <h2 className="text-[15px] font-bold text-ink" id="sdg-heading">{t("act.r.sdgs")}</h2>
            </div>
            <span className="rounded-full bg-[#e8f2e6] px-2.5 py-0.5 text-[10px] font-semibold text-brand-forest">{t("act.r.editable")}</span>
          </div>
          <p className="mb-4 mt-1 text-[12px] text-ink-soft">{t("act.r.legacyHint")}</p>
          <SdgSelector disabled={busy} onChange={setSdgs} selected={sdgs} />
        </section>
      ) : (
        <section aria-labelledby="classify-heading" className="mt-4 rounded-card border border-line bg-surface p-4">
          <p className="text-[10px] font-bold tracking-[0.08em] text-brand-forest">{t("act.r.eyebrowClassify")}</p>
          <h2 className="text-[15px] font-bold text-ink" id="classify-heading">{t("act.r.classification")}</h2>
          <p className="mt-1 text-[12px] text-ink-soft">
            {review.kind === "catalogue" ? t("act.r.appliedHint", { ref: review.ref }) : t("act.r.otherHint")}
          </p>

          <h3 className="mt-4 text-[13px] font-bold text-ink">{t("act.r.dimension")}</h3>
          {review.kind === "catalogue" ? (
            <p className="mt-2 inline-flex items-center gap-2 rounded-full border border-brand-forest bg-brand-mint py-1 pl-1 pr-4 text-[12px] font-semibold text-ink">
              <DimensionTag dimension={review.applied.dimension} t={t} />
              <span className="text-[10px] font-semibold text-muted">{t("act.r.fixed")}</span>
            </p>
          ) : (
            <fieldset className="mt-2 flex flex-wrap gap-2">
              <legend className="sr-only">{t("act.r.dimension")}</legend>
              {ACTIVITY_DIMENSIONS.map((value) => (
                <label
                  className="inline-flex items-center gap-2 rounded-full border border-line py-1 pl-3 pr-4 text-[12px] has-[:checked]:border-brand-forest has-[:checked]:bg-brand-mint"
                  key={value}
                >
                  <input checked={dimension === value} disabled={busy} name="dimension" onChange={() => setDimension(value)} required type="radio" value={value} />
                  <ClassificationIcon code={value} kind="dimension" size={22} />
                  {dimensionName(t, value)}
                </label>
              ))}
            </fieldset>
          )}

          <h3 className="mt-5 text-[13px] font-bold text-ink">{t("act.r.sectors")}</h3>
          <ul aria-label={t("act.r.sectors")} className="mt-2 flex flex-wrap gap-2">
            {SPC_CATEGORY_CODES.map((code) => {
              const fixed = lockedCategories.includes(code);
              const chosen = fixed || categories.includes(code);
              return (
                <li key={code}>
                  <button
                    aria-pressed={chosen}
                    className={`inline-flex items-center gap-1.5 rounded-full border py-1 pl-1 pr-3 text-[12px] disabled:cursor-not-allowed ${
                      chosen ? "border-brand-forest bg-brand-mint font-semibold text-ink" : "border-line text-ink-soft hover:border-brand-leaf"
                    } ${fixed ? "" : "disabled:opacity-60"}`}
                    disabled={busy || fixed}
                    onClick={() =>
                      setCategories((current) => (current.includes(code) ? current.filter((c) => c !== code) : [...current, code]))
                    }
                    type="button"
                  >
                    <ClassificationIcon code={code} kind="sector" size={22} />
                    {categoryName(t, code)}
                    {fixed ? (
                      <span className="text-[10px] font-semibold text-muted">
                        {code === primarySector ? `${t("cls.primary")} · ${t("act.r.fixed")}` : t("act.r.fixed")}
                      </span>
                    ) : (
                      chosen && review.kind === "catalogue" && <span className="text-[10px] font-semibold text-brand-forest">{t("act.r.addedByYou")}</span>
                    )}
                  </button>
                </li>
              );
            })}
          </ul>

          <h3 className="mb-3 mt-5 text-[13px] font-bold text-ink" id="sdg-heading">{t("act.r.sdgs")}</h3>
          <SdgSelector
            disabled={busy}
            locked={lockedSdgs}
            onChange={(next) => setSdgs(next.filter((sdg) => !lockedSdgs.includes(sdg)))}
            primary={primarySdg}
            selected={sdgs}
          />
        </section>
      )}
    </>
  );
}
