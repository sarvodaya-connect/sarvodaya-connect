"use client";

import Link from "next/link";
import { useActionState, useMemo, useRef, useState } from "react";

import type {
  EmergencyAssessmentInput,
  EmergencyHelpingCandidate,
  EmergencyImpact,
  EmergencyIncidentSummary,
  EmergencyNeed,
  EmergencyResponseAction,
  EmergencyRoadAccess,
  EmergencySocietyRef,
} from "@sarvodaya-connect/api-contracts";

import type { IncidentFormState } from "@/app/(dashboard)/emergencies/actions";
import { incidentTypeLabel, INCIDENT_TYPES, needLabel, NEEDS, ROAD_ACCESS, roadLabel, stateLabel } from "@/lib/emergency-format";
import { formatNumber } from "@/i18n/translate";
import { useI18n } from "@/i18n/provider";
import { parseCount } from "@/lib/count";
import { submitWithoutReset } from "@/lib/use-form-submit";

import { primaryButtonClass, secondaryButtonClass } from "../data-states";
import { Icon } from "../icon";
import { localInputValue } from "../district-access/access-controls";

const field =
  "mt-1 w-full rounded-input border border-line bg-surface px-3 py-2.5 text-[12.5px] text-ink outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring";
const labelClass = "block text-[12px] font-semibold text-ink";
const hint = "mt-1 block text-[11px] font-normal text-ink-soft";
const dangerButton =
  "inline-flex h-[38px] items-center justify-center gap-1.5 whitespace-nowrap rounded-button bg-danger-dot px-4 text-[13px] font-semibold text-white hover:bg-danger-text disabled:cursor-not-allowed disabled:bg-[#dfe3dd] disabled:text-[#9aa39d]";
const Required = () => <span className="text-danger-text">*</span>;

function FormError({ message }: { message?: string }) {
  if (!message) return null;
  return (
    <p className="rounded-lg border border-[#efc4bd] bg-danger-bg px-3 py-2 text-[12px] font-semibold text-danger-text" role="alert">
      {message}
    </p>
  );
}

/** Districts affected: several can be chosen (D30 "Districts affected", IR02 "Area affected"). */
function DistrictPicker({ districts, selected, onChange }: { districts: { id: string; name: string }[]; selected: string[]; onChange: (ids: string[]) => void }) {
  const { t } = useI18n();
  const names = districts.filter((d) => selected.includes(d.id)).map((d) => d.name);
  return (
    <details className="group relative">
      <summary className={`${field} flex cursor-pointer list-none items-center justify-between`}>
        <span className={names.length ? "" : "text-ink-soft"}>{names.length ? names.join(", ") : t("em.chooseDistricts")}</span>
        <Icon className="size-4 text-ink-soft" name="chevron" strokeWidth={2} />
      </summary>
      <fieldset className="absolute z-10 mt-1 max-h-60 w-full overflow-y-auto rounded-input border border-line bg-surface p-2 shadow-lg">
        <legend className="sr-only">{t("em.districtsAffected")}</legend>
        {districts.map((district) => (
          <label className="flex items-center gap-2 rounded px-2 py-1.5 text-[12.5px] text-ink hover:bg-brand-mint-soft" key={district.id}>
            <input
              checked={selected.includes(district.id)}
              name="districtIds"
              onChange={(event) => onChange(event.target.checked ? [...selected, district.id] : selected.filter((id) => id !== district.id))}
              type="checkbox"
              value={district.id}
            />
            {district.name}
          </label>
        ))}
      </fieldset>
    </details>
  );
}

/**
 * V5 D30 (HQ side panel) and IR02 / M48 (role dialog): open an incident.
 * The reporting society is one the user looks after; the API checks it again.
 */
export function OpenIncidentForm({
  action,
  societies,
  districts,
  variant,
  closeHref,
  openerLine,
  now,
}: {
  action: (state: IncidentFormState, form: FormData) => Promise<IncidentFormState>;
  societies: (EmergencySocietyRef & { districtId: string })[];
  districts: { id: string; name: string }[];
  variant: "hq" | "role";
  closeHref: string;
  /** "S. Karunaratne, SPC" */
  openerLine: string;
  now: Date;
}) {
  const { t } = useI18n();
  const [state, submit, pending] = useActionState(action, {});
  const [societyId, setSocietyId] = useState(societies.length === 1 ? societies[0]!.id : "");
  const society = societies.find((s) => s.id === societyId);
  const [areaIds, setAreaIds] = useState<string[]>(society ? [society.districtId] : []);
  const start = new Date(Math.floor(now.getTime() / 60_000) * 60_000);
  const chooseSociety = (id: string) => {
    setSocietyId(id);
    const districtId = societies.find((s) => s.id === id)?.districtId;
    // The reporting society's district is always part of the area.
    if (districtId && !areaIds.includes(districtId)) setAreaIds([...areaIds, districtId]);
  };

  const societyField = (
    <label className={labelClass}>
      {variant === "hq" ? t("em.reportingSociety") : t("em.societyReporting")} <Required />
      <select className={field} name="reportingSocietyId" onChange={(event) => chooseSociety(event.target.value)} required value={societyId}>
        <option value="">{t("em.chooseSociety")}</option>
        {societies.map((s) => (
          <option key={s.id} value={s.id}>
            {s.name} · {s.code}
          </option>
        ))}
      </select>
    </label>
  );
  const typeField = (
    <label className={labelClass}>
      {variant === "hq" ? t("em.type") : t("em.whatHappened")} <Required />
      <select className={field} defaultValue="FLOOD" name="type" required>
        {INCIDENT_TYPES.map((type) => (
          <option key={type} value={type}>{incidentTypeLabel(type, t)}</option>
        ))}
      </select>
    </label>
  );
  const areaField = (
    <div className={labelClass}>
      {variant === "hq" ? t("em.districtsAffected") : t("em.areaAffected")} <Required />
      <DistrictPicker districts={districts} onChange={setAreaIds} selected={areaIds} />
      {variant === "role" && <span className={hint}>{t("em.chooseAllDistricts")}</span>}
    </div>
  );

  return (
    <form className="flex flex-col gap-4" onSubmit={submitWithoutReset(submit)}>
      {variant === "role" && (
        <p className="flex gap-2.5 rounded-xl border border-[var(--banner-view-line)] bg-info-bg px-3.5 py-2.5 text-[12px] text-info-text">
          <Icon className="mt-0.5 size-4 shrink-0" name="help" />
          {t("em.roleIntro")}
        </p>
      )}
      {variant === "hq" ? (
        <>
          <div className="grid gap-3 sm:grid-cols-2">
            <label className={labelClass}>
              {t("em.incidentName")} <Required />
              <input className={field} maxLength={160} name="title" placeholder={t("em.incidentNamePlaceholder")} required type="text" />
            </label>
            {typeField}
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            {societyField}
            {areaField}
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            <label className={labelClass}>
              {t("em.starts")} <Required />
              <input className={field} defaultValue={localInputValue(start)} name="startedAt" required type="datetime-local" />
            </label>
            <label className={labelClass}>
              {t("em.assessmentsDue")} <Required />
              <input className={field} defaultValue={localInputValue(new Date(start.getTime() + 48 * 3_600_000))} name="assessmentsDueAt" required type="datetime-local" />
            </label>
          </div>
          <div className={labelClass}>
            {t("em.questions")}
            <p className={`${field} flex items-center justify-between bg-surface-muted`}>
              {t("em.standardQuestions")} <Icon className="size-3.5 text-ink-soft" name="lock" strokeWidth={2.2} />
            </p>
            <span className={hint}>{t("em.questionsTbc")}</span>
          </div>
          <label className={labelClass}>
            {t("em.messageOptional")}
            <input className={field} maxLength={1000} name="message" placeholder={t("em.messagePlaceholder")} type="text" />
          </label>
          <p className="flex gap-2.5 rounded-xl border border-[var(--banner-view-line)] bg-info-bg px-3.5 py-2.5 text-[12px] text-info-text">
            <Icon className="mt-0.5 size-4 shrink-0" name="bell" />
            <span>
              <strong className="block">{t("em.notifies")}</strong>
              {t("em.notifiesText")}
            </span>
          </p>
        </>
      ) : (
        <>
          <div className="grid gap-3 sm:grid-cols-2">
            {typeField}
            {societyField}
          </div>
          {areaField}
          <label className={labelClass}>
            {t("em.shortDescription")} <Required />
            <input className={field} maxLength={1000} name="description" placeholder={t("em.shortDescriptionPlaceholder")} required type="text" />
          </label>
          <label className={labelClass}>
            {t("em.started")} <Required />
            <input className={field} defaultValue={localInputValue(start)} name="startedAt" required type="datetime-local" />
            <span className={hint}>{t("em.openerRecorded", { opener: openerLine })}</span>
          </label>
        </>
      )}
      <p className="flex gap-2.5 rounded-xl border border-[var(--warn-ring)] bg-warn-bg px-3.5 py-2.5 text-[12px] text-warn-text">
        <Icon className="mt-0.5 size-4 shrink-0" name="help" />
        <span>
          <strong className="block">{t("em.disasterOnly")}</strong>
          {t("em.disasterOnlyText")}
        </span>
      </p>
      <FormError message={state.error} />
      <div className="flex gap-2.5">
        <Link className={secondaryButtonClass} href={closeHref}>{t("em.cancel")}</Link>
        <button className={dangerButton} disabled={pending || !societyId || !areaIds.length} type="submit">
          <Icon className="size-4" name="alert" strokeWidth={2} />
          {pending ? t("em.opening") : t("em.openIncidentButton")}
        </button>
      </div>
    </form>
  );
}

/** The API's limit for each assessment count (emergency.dto.ts MAX_COUNT). */
const MAX_COUNT = 1_000_000;

/**
 * − 6 + : whole numbers only, never below zero. Issue #132: the number can be
 * typed straight in. What was typed stays as typed; when it is not a valid
 * count the box says so and `onValidity(false)` lets the wizard hold Next.
 */
function Stepper({
  label,
  detail,
  value,
  onChange,
  onValidity,
}: {
  label: string;
  detail?: string;
  value: number;
  onChange: (value: number) => void;
  onValidity?: (valid: boolean) => void;
}) {
  const { t } = useI18n();
  const [text, setText] = useState(String(value));
  const invalid = parseCount(text, MAX_COUNT) === null;
  // A change from a button (or the parent) shows in the box.
  if (!invalid && parseCount(text, MAX_COUNT) !== value) setText(String(value));
  const typed = (raw: string) => {
    setText(raw);
    const parsed = parseCount(raw, MAX_COUNT);
    if (parsed !== null) onChange(parsed);
    onValidity?.(parsed !== null);
  };
  const step = (delta: number) => {
    const next = value + delta;
    if (next < 0 || next > MAX_COUNT) return;
    setText(String(next));
    onChange(next);
    onValidity?.(true);
  };
  const errorId = `${label.replace(/\W+/g, "-").toLowerCase()}-error`;
  return (
    <div className="rounded-lg border border-line px-3 py-2.5">
      <div className="flex items-center justify-between gap-3">
        <span>
          <strong className="block text-[12.5px] text-ink">{label}</strong>
          {detail && <span className="text-[11px] text-ink-soft">{detail}</span>}
        </span>
        <span className={`flex items-center rounded-input border ${invalid ? "border-danger-text" : "border-line"}`}>
          <button aria-label={t("em.fewer", { label })} className="grid size-9 place-items-center text-[16px] text-ink disabled:text-muted" disabled={invalid || value <= 0} onClick={() => step(-1)} type="button">−</button>
          <input
            aria-describedby={invalid ? errorId : undefined}
            aria-invalid={invalid}
            aria-label={label}
            className="w-20 border-x border-line py-1.5 text-center text-[13px] font-semibold text-ink outline-none"
            inputMode="numeric"
            onChange={(event) => typed(event.target.value)}
            onFocus={(event) => event.target.select()}
            value={text}
          />
          <button aria-label={t("em.more", { label })} className="grid size-9 place-items-center text-[16px] text-ink disabled:text-muted" disabled={invalid || value >= MAX_COUNT} onClick={() => step(1)} type="button">+</button>
        </span>
      </div>
      {invalid && (
        <p className="mt-1 text-right text-[11px] font-semibold text-danger-text" id={errorId} role="alert">
          {t("count.invalid", { max: formatNumber(t.locale, MAX_COUNT) })}
        </p>
      )}
    </div>
  );
}

type Answers = Omit<EmergencyAssessmentInput, "clientMutationId" | "societyId" | "confirmedWithPresident">;

const EMPTY: Answers = {
  impact: "AFFECTED",
  families: 0,
  people: 0,
  housesFully: 0,
  housesPartly: 0,
  injured: 0,
  displaced: 0,
  roadAccess: "UNKNOWN",
  needs: [],
  note: "",
};

/** SHA-256 of the file in base64, which storage checks on upload. */
async function sha256(file: File) {
  const digest = await crypto.subtle.digest("SHA-256", await file.arrayBuffer());
  let binary = "";
  for (const byte of new Uint8Array(digest)) binary += String.fromCharCode(byte);
  return btoa(binary);
}

const PHOTO_TYPES = ["application/pdf", "image/jpeg", "image/png"];
const MAX_PHOTO_BYTES = 10_000_000;

/**
 * V5 IR03 (and the phone's M41–M43): a rapid assessment, one question at a
 * time, then "Check and send". The answers stay on this screen until they are
 * sent; nothing is saved for later or sent offline. Counts only.
 */
export function AssessmentWizard({
  incident,
  societies,
  initialSocietyId,
  closeHref,
  send,
  startUpload,
  completeUpload,
}: {
  incident: EmergencyIncidentSummary;
  societies: EmergencySocietyRef[];
  initialSocietyId?: string;
  closeHref: string;
  send: (incidentId: string, input: EmergencyAssessmentInput) => Promise<{ id?: string; error?: string }>;
  startUpload: (
    assessmentId: string,
    file: { contentType: string; sizeBytes: number; checksumSha256: string },
  ) => Promise<{ error?: string; evidenceId?: string; upload?: { url: string; headers: Record<string, string> } }>;
  completeUpload: (evidenceId: string) => Promise<{ error?: string }>;
}) {
  const [societyId, setSocietyId] = useState(
    societies.some((s) => s.id === initialSocietyId) ? initialSocietyId! : societies.length === 1 ? societies[0]!.id : "",
  );
  const [answers, setAnswers] = useState<Answers>(EMPTY);
  const [photos, setPhotos] = useState<File[]>([]);
  const [step, setStep] = useState(0);
  const [confirmed, setConfirmed] = useState(false);
  const [error, setError] = useState<string>();
  const [status, setStatus] = useState<string>();
  const [sent, setSent] = useState<{ photos: number; failed: number }>();
  // One id per assessment, so sending again after a dropped connection is safe.
  const [clientMutationId] = useState(() => crypto.randomUUID());
  const fileInput = useRef<HTMLInputElement>(null);
  const set = <K extends keyof Answers>(key: K, value: Answers[K]) => setAnswers((current) => ({ ...current, [key]: value }));
  // Issue #132: counts whose box does not hold a valid number right now.
  const [invalidCounts, setInvalidCounts] = useState<string[]>([]);
  const markCount = (key: string, ok: boolean) =>
    setInvalidCounts((current) => (ok ? current.filter((k) => k !== key) : current.includes(key) ? current : [...current, key]));
  const { t } = useI18n();
  const society = societies.find((s) => s.id === societyId);

  const questions = useMemo(
    () => [
      {
        title: t("em.q.impact"),
        help: t("em.q.impactHelp"),
        body: (
          <div className="grid gap-2 sm:grid-cols-3">
            {(["SAFE", "AFFECTED", "CRITICAL"] as EmergencyImpact[]).map((impact) => (
              <label className={`flex cursor-pointer items-center gap-2 rounded-lg border px-3 py-2.5 text-[12.5px] ${answers.impact === impact ? "border-brand-leaf bg-brand-mint-soft font-semibold" : "border-line"}`} key={impact}>
                <input checked={answers.impact === impact} name="impact" onChange={() => set("impact", impact)} type="radio" />
                {stateLabel(impact, t)}
              </label>
            ))}
          </div>
        ),
      },
      { title: t("em.q.families"), help: t("em.q.familiesHelp"), body: <Stepper label={t("em.familiesAffected")} onChange={(v) => set("families", v)} onValidity={(ok) => markCount("families", ok)} value={answers.families} /> },
      { title: t("em.q.people"), help: t("em.q.peopleHelp"), body: <Stepper label={t("em.peopleAffected")} onChange={(v) => set("people", v)} onValidity={(ok) => markCount("people", ok)} value={answers.people} /> },
      { title: t("em.q.injured"), help: t("em.q.injuredHelp"), body: <Stepper label={t("em.injured")} onChange={(v) => set("injured", v)} onValidity={(ok) => markCount("injured", ok)} value={answers.injured} /> },
      {
        title: t("em.q.houses"),
        help: t("em.q.housesHelp"),
        body: (
          <div className="grid gap-2">
            <Stepper detail={t("em.fullyDamagedHelp")} label={t("em.fullyDamaged")} onChange={(v) => set("housesFully", v)} onValidity={(ok) => markCount("housesFully", ok)} value={answers.housesFully} />
            <Stepper detail={t("em.partlyDamagedHelp")} label={t("em.partlyDamaged")} onChange={(v) => set("housesPartly", v)} onValidity={(ok) => markCount("housesPartly", ok)} value={answers.housesPartly} />
          </div>
        ),
      },
      { title: t("em.q.displaced"), help: t("em.q.displacedHelp"), body: <Stepper label={t("em.inSafetyCentres")} onChange={(v) => set("displaced", v)} onValidity={(ok) => markCount("displaced", ok)} value={answers.displaced} /> },
      {
        title: t("em.q.road"),
        help: t("em.q.roadHelp"),
        body: (
          <div className="grid gap-2 sm:grid-cols-2">
            {ROAD_ACCESS.map((road: EmergencyRoadAccess) => (
              <label className={`flex cursor-pointer items-center gap-2 rounded-lg border px-3 py-2.5 text-[12.5px] ${answers.roadAccess === road ? "border-brand-leaf bg-brand-mint-soft font-semibold" : "border-line"}`} key={road}>
                <input checked={answers.roadAccess === road} name="roadAccess" onChange={() => set("roadAccess", road)} type="radio" />
                {roadLabel(road, t)}
              </label>
            ))}
          </div>
        ),
      },
      {
        title: t("em.q.needs"),
        help: t("em.q.needsHelp"),
        body: (
          <div className="grid gap-2 sm:grid-cols-2">
            {NEEDS.map((need: EmergencyNeed) => (
              <label className={`flex cursor-pointer items-center gap-2 rounded-lg border px-3 py-2.5 text-[12.5px] ${answers.needs.includes(need) ? "border-brand-leaf bg-brand-mint-soft font-semibold" : "border-line"}`} key={need}>
                <input
                  checked={answers.needs.includes(need)}
                  onChange={(event) => set("needs", event.target.checked ? [...answers.needs, need] : answers.needs.filter((n) => n !== need))}
                  type="checkbox"
                />
                {needLabel(need, t)}
              </label>
            ))}
          </div>
        ),
      },
      {
        title: t("em.q.photos"),
        help: t("em.q.photosHelp"),
        body: (
          <div className="flex flex-col gap-2">
            <input
              accept={PHOTO_TYPES.join(",")}
              className="text-[12.5px]"
              multiple
              onChange={(event) => {
                const chosen = [...(event.target.files ?? [])];
                const bad = chosen.find((file) => !PHOTO_TYPES.includes(file.type) || file.size > MAX_PHOTO_BYTES);
                if (bad) {
                  setError(t("em.photoTypeError"));
                  event.target.value = "";
                  return;
                }
                setError(undefined);
                setPhotos(chosen.slice(0, 10));
              }}
              ref={fileInput}
              type="file"
            />
            <span className="text-[11.5px] text-ink-soft">{photos.length ? t("em.chosen", { count: formatNumber(t.locale, photos.length) }) : t("em.noneChosen")}</span>
          </div>
        ),
      },
      { title: t("em.q.note"), help: t("em.q.noteHelp"), body: null },
    ],
    [answers, photos.length, t],
  );

  if (sent) {
    return (
      <div className="flex flex-col items-center gap-3 py-6 text-center" role="status">
        <span className="grid size-12 place-items-center rounded-full bg-success-bg text-success-text">
          <Icon className="size-6" name="success" strokeWidth={2} />
        </span>
        <h3 className="text-[16px] font-bold text-ink">{t("em.sent")}</h3>
        <p className="text-[12.5px] text-ink-soft">
          {t("em.sentText", { society: society?.name ?? "", reference: incident.reference })}
          {sent.photos ? ` ${t.plural("em.photosAdded", sent.photos)}` : ""}
          {sent.failed ? ` ${t.plural("em.photosFailed", sent.failed)}` : ""}
        </p>
        <Link className={primaryButtonClass} href={closeHref}>{t("em.done")}</Link>
      </div>
    );
  }

  async function sendNow() {
    if (!society) return setError(t("em.chooseTheSociety"));
    setError(undefined);
    setStatus(t("em.sending"));
    const result = await send(incident.id, { ...answers, clientMutationId, societyId: society.id, confirmedWithPresident: confirmed });
    if (result.error || !result.id) {
      setStatus(undefined);
      return setError(result.error ?? t("em.sendFailed"));
    }
    let uploaded = 0;
    let failed = 0;
    for (const [index, file] of photos.entries()) {
      setStatus(t("em.addingPhoto", { index: formatNumber(t.locale, index + 1), total: formatNumber(t.locale, photos.length) }));
      try {
        const started = await startUpload(result.id, { contentType: file.type, sizeBytes: file.size, checksumSha256: await sha256(file) });
        if (started.error || !started.upload || !started.evidenceId) throw new Error(started.error);
        const put = await fetch(started.upload.url, { method: "PUT", headers: started.upload.headers, body: file });
        if (!put.ok) throw new Error("upload");
        const done = await completeUpload(started.evidenceId);
        if (done.error) throw new Error(done.error);
        uploaded++;
      } catch {
        failed++;
      }
    }
    setStatus(undefined);
    setSent({ photos: uploaded, failed });
  }

  const reviewing = step === questions.length;
  const question = questions[step];
  return (
    <div className="flex flex-col gap-4">
      <label className={labelClass}>
        {t("em.col.society")} <Required />
        <select className={field} disabled={step > 0} onChange={(event) => setSocietyId(event.target.value)} value={societyId}>
          <option value="">{t("em.chooseSociety")}</option>
          {societies.map((s) => (
            <option key={s.id} value={s.id}>{s.name} · {s.code}</option>
          ))}
        </select>
        <span className={hint}>{t("em.societiesYouLookAfter")}</span>
      </label>

      {reviewing ? (
        <>
          <h3 className="text-[15px] font-bold text-ink">{t("em.checkBeforeSending")}</h3>
          <dl className="divide-y divide-line-soft rounded-lg border border-line text-[12.5px]">
            {[
              [t("em.r.whatHappened"), incidentTypeLabel(incident.type, t)],
              [t("em.col.society"), stateLabel(answers.impact, t)],
              [t("em.familiesAffected"), formatNumber(t.locale, answers.families)],
              [t("em.peopleAffected"), formatNumber(t.locale, answers.people)],
              [t("em.r.housesDamaged"), `${formatNumber(t.locale, answers.housesFully)} / ${formatNumber(t.locale, answers.housesPartly)}`],
              [t("em.injured"), formatNumber(t.locale, answers.injured)],
              [t("em.inSafetyCentres"), formatNumber(t.locale, answers.displaced)],
              [t("em.r.road"), roadLabel(answers.roadAccess, t)],
              [t("em.r.needs"), answers.needs.map((n) => needLabel(n, t)).join(", ") || t("em.none")],
              [t("em.r.photos"), formatNumber(t.locale, photos.length)],
            ].map(([label, value]) => (
              <div className="flex justify-between gap-3 px-3 py-2.5" key={String(label)}>
                <dt className="text-ink-soft">{label}</dt>
                <dd className="text-right font-semibold text-ink">{value}</dd>
              </div>
            ))}
          </dl>
          <p className="flex gap-2.5 rounded-xl border border-[var(--warn-ring)] bg-warn-bg px-3.5 py-2.5 text-[12px] text-warn-text">
            <Icon className="mt-0.5 size-4 shrink-0" name="help" />
            {t("em.countsOnly")}
          </p>
          <label className="flex items-center gap-2 text-[12.5px] text-ink">
            <input checked={confirmed} onChange={(event) => setConfirmed(event.target.checked)} type="checkbox" />
            {t("em.checkedWithPresident")}
          </label>
        </>
      ) : (
        <>
          <p className="text-[10.5px] font-bold tracking-[0.08em] text-brand-forest">{t("em.questionOf", { number: formatNumber(t.locale, step + 1), total: formatNumber(t.locale, questions.length) })}</p>
          <h3 className="text-[16px] font-bold text-ink">{question!.title}</h3>
          <p className="-mt-2 text-[12px] text-ink-soft">{question!.help}</p>
          {question!.body}
          <label className={labelClass}>
            {t("em.noteOptional")}
            <input className={field} maxLength={1000} onChange={(event) => set("note", event.target.value)} placeholder={t("em.notePlaceholder")} type="text" value={answers.note} />
          </label>
        </>
      )}

      <p className="flex gap-2.5 rounded-xl border border-line bg-surface-muted px-3.5 py-2.5 text-[12px] text-ink-soft">
        <Icon className="mt-0.5 size-4 shrink-0" name="help" />
        {t("em.wizardNote")}
      </p>
      <FormError message={error} />
      {status && <p className="text-[12px] font-semibold text-ink-soft" role="status">{status}</p>}
      <div className="flex gap-2.5">
        {step === 0 ? (
          <Link className={secondaryButtonClass} href={closeHref}>{t("em.cancel")}</Link>
        ) : (
          <button
            className={secondaryButtonClass}
            disabled={!!status}
            onClick={() => {
              // Going back keeps the last valid numbers.
              setInvalidCounts([]);
              setError(undefined);
              setStep(step - 1);
            }}
            type="button"
          >
            {t("em.back")}
          </button>
        )}
        {reviewing ? (
          <button className={primaryButtonClass} disabled={!!status} onClick={sendNow} type="button">{t("em.sendAssessment")}</button>
        ) : (
          <button
            className={primaryButtonClass}
            disabled={!societyId}
            onClick={() => {
              if (invalidCounts.length) {
                setError(t("count.fixBeforeNext"));
                return;
              }
              setError(undefined);
              setStep(step + 1);
            }}
            type="button"
          >
            {step === questions.length - 1 ? t("em.checkAnswers") : t("em.nextQuestion")}
          </button>
        )}
      </div>
    </div>
  );
}

/** V5 D32: choose the societies that will help with a need and what each provides. */
export function AssignHelpersForm({
  action,
  need,
  candidates,
  incidentId,
  now,
}: {
  action: (state: IncidentFormState, form: FormData) => Promise<IncidentFormState>;
  need: EmergencyResponseAction;
  candidates: EmergencyHelpingCandidate[];
  incidentId: string;
  now: Date;
}) {
  const { t } = useI18n();
  const [state, submit, pending] = useActionState(action, {});
  const [chosen, setChosen] = useState<string[]>([]);
  const already = new Set(need.helpers.map((h) => h.society.id));
  const options = candidates.filter((c) => !already.has(c.society.id));
  const due = need.dueAt ? new Date(need.dueAt) : new Date(now.getTime() + 24 * 3_600_000);
  return (
    <form className="flex flex-col gap-4" onSubmit={submitWithoutReset(submit)}>
      <input name="incidentId" type="hidden" value={incidentId} />
      <input name="actionId" type="hidden" value={need.id} />
      <fieldset className="flex flex-col gap-1">
        <legend className={labelClass}>{t("em.helpersLegend")} <Required /></legend>
        {options.length ? (
          <ul className="mt-1 divide-y divide-line-soft rounded-lg border border-line">
            {options.map((candidate) => {
              const id = candidate.society.id;
              const on = chosen.includes(id);
              const affected = candidate.state === "AFFECTED" || candidate.state === "CRITICAL";
              return (
                <li className="flex items-center gap-3 px-3 py-2.5" key={id}>
                  <input
                    aria-label={candidate.society.name}
                    checked={on}
                    name="helper"
                    onChange={(event) => setChosen(event.target.checked ? [...chosen, id] : chosen.filter((c) => c !== id))}
                    type="checkbox"
                    value={id}
                  />
                  <span className="min-w-0 flex-1">
                    <strong className="block text-[12.5px] text-ink">{candidate.society.name}</strong>
                    <span className={`text-[11px] ${affected ? "text-danger-text" : "text-ink-soft"}`}>
                      {candidate.society.districtName} · {affected ? t("em.cand.affected") : candidate.state === "SAFE" ? t("em.cand.notAffected") : t("em.cand.notAssessed")}
                      {candidate.distanceKm !== null ? ` · ${t("em.kmAway", { km: formatNumber(t.locale, candidate.distanceKm) })}` : ""}
                    </span>
                  </span>
                  {on && (
                    <label className="text-right text-[11px] text-ink-soft">
                      {t("em.provides")}
                      <input
                        className="mt-0.5 block w-24 rounded-input border border-line px-2 py-1.5 text-right text-[12.5px] text-ink"
                        defaultValue={Math.max(1, need.quantity - need.helpers.reduce((sum, h) => sum + h.quantity, 0))}
                        min={1}
                        name={`quantity-${id}`}
                        required
                        type="number"
                      />
                      <span>{need.unit}</span>
                    </label>
                  )}
                </li>
              );
            })}
          </ul>
        ) : (
          <p className="rounded-lg bg-surface-muted px-3 py-3 text-[12.5px] text-ink-soft">{t("em.noCandidates")}</p>
        )}
      </fieldset>
      <label className={labelClass}>
        {t("em.deliverByLabel")} <Required />
        <input className={field} defaultValue={localInputValue(due)} name="dueAt" required type="datetime-local" />
      </label>
      <label className={labelClass}>
        {t("em.noteToHelpers")}
        <input className={field} maxLength={1000} name="note" placeholder={t("em.noteToHelpersPlaceholder")} type="text" />
      </label>
      <p className="flex gap-2.5 rounded-xl border border-[#c6e2cd] bg-success-bg px-3.5 py-2.5 text-[12px] text-success-text">
        <Icon className="mt-0.5 size-4 shrink-0" name="clock" />
        {t("em.assignNotice", { society: need.forSociety?.name ?? t("em.theSocietyInNeed") })}
      </p>
      <FormError message={state.error} />
      <div className="flex gap-2.5">
        <Link className={secondaryButtonClass} href={`/emergencies/${incidentId}?tab=actions`}>{t("em.cancel")}</Link>
        <button className={primaryButtonClass} disabled={pending || !chosen.length} type="submit">
          {pending ? t("em.assigning") : chosen.length ? t.plural("em.assignCount", chosen.length) : t("em.assignNone")}
        </button>
      </div>
    </form>
  );
}

/** V5 D32 "Needed": HQ records what a society needs. Items, people or tasks only. */
export function AddNeedForm({
  action,
  incidentId,
  societies,
}: {
  action: (state: IncidentFormState, form: FormData) => Promise<IncidentFormState>;
  incidentId: string;
  societies: EmergencySocietyRef[];
}) {
  const { t } = useI18n();
  const [state, submit, pending] = useActionState(action, {});
  const [need, setNeed] = useState<EmergencyNeed>("DRINKING_WATER");
  // The suggested "What" is the need's name in the reader's language; HQ can change it.
  const [title, setTitle] = useState(() => needLabel("DRINKING_WATER", t));
  return (
    <form className="flex flex-col gap-4" onSubmit={submitWithoutReset(submit)}>
      <input name="incidentId" type="hidden" value={incidentId} />
      <label className={labelClass}>
        {t("em.forSociety")} <Required />
        <select className={field} defaultValue="" name="societyId" required>
          <option value="">{t("em.chooseSociety")}</option>
          {societies.map((s) => (
            <option key={s.id} value={s.id}>{s.name} · {s.districtName}</option>
          ))}
        </select>
      </label>
      <div className="grid gap-3 sm:grid-cols-2">
        <label className={labelClass}>
          {t("em.need")} <Required />
          <select
            className={field}
            name="need"
            onChange={(event) => {
              const value = event.target.value as EmergencyNeed;
              if (title === needLabel(need, t)) setTitle(needLabel(value, t));
              setNeed(value);
            }}
            value={need}
          >
            {NEEDS.map((value) => (
              <option key={value} value={value}>{needLabel(value, t)}</option>
            ))}
          </select>
        </label>
        <label className={labelClass}>
          {t("em.what")} <Required />
          <input className={field} maxLength={160} name="title" onChange={(event) => setTitle(event.target.value)} required type="text" value={title} />
        </label>
      </div>
      <div className="grid gap-3 sm:grid-cols-2">
        <label className={labelClass}>
          {t("em.quantity")} <Required />
          <input className={field} min={1} name="quantity" required type="number" />
        </label>
        <label className={labelClass}>
          {t("em.unit")}
          <input className={field} maxLength={30} name="unit" placeholder={t("em.unitPlaceholder")} type="text" />
        </label>
      </div>
      <label className={labelClass}>
        {t("em.neededByOptional")}
        <input className={field} name="dueAt" type="datetime-local" />
      </label>
      <FormError message={state.error} />
      <div className="flex gap-2.5">
        <Link className={secondaryButtonClass} href={`/emergencies/${incidentId}?tab=actions`}>{t("em.cancel")}</Link>
        <button className={primaryButtonClass} disabled={pending} type="submit">{pending ? t("em.adding") : t("em.addNeedButton")}</button>
      </div>
    </form>
  );
}

/** V5 D33 "Download PDF": the browser's print dialog, which saves the report as a PDF. */
export function PrintReportButton() {
  const { t } = useI18n();
  return (
    <button className={primaryButtonClass} onClick={() => window.print()} type="button">
      <Icon className="size-4" name="document" strokeWidth={2} />
      {t("em.downloadPdf")}
    </button>
  );
}

/** V5 D33 report picker: choosing a number opens that report. */
export function ReportPicker({ incidentId, reports, current }: { incidentId: string; reports: { id: string; number: number; asOf: string; label: string }[]; current?: string }) {
  const { t } = useI18n();
  return (
    <label className="text-[12px] font-semibold text-ink">
      {t("em.report")}
      <select
        className={`${field} min-w-[240px]`}
        onChange={(event) => window.location.assign(`/emergencies/${incidentId}?tab=reports&report=${event.target.value}`)}
        value={current}
      >
        {reports.map((report) => (
          <option key={report.id} value={report.id}>{t("em.reportNo", { number: report.number, label: report.label })}</option>
        ))}
      </select>
    </label>
  );
}

