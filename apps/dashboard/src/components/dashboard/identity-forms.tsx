"use client";
import { useRouter } from "next/navigation";
import { useActionState, useEffect, useId, useRef, useState } from "react";
import type { ScopeOptions, UserRole } from "@sarvodaya-connect/api-contracts";
import {
  createAccount,
  deleteAccount,
  disableAccount,
  login,
  setAccountPassword,
  updateAccount,
  type FormResult,
} from "@/app/identity-actions";
import { DELETE_CONFIRMATION, ROLE_LABELS, roleLabel } from "@/lib/accounts";
import type { MessageKey } from "@/i18n/messages/en";
import { LanguageSwitcher } from "@/components/language-switcher";
import { useI18n } from "@/i18n/provider";
import { SIGN_IN_ERROR_KEYS, suggestUsername } from "@/lib/sign-in-messages";

import { primaryButtonClass, secondaryButtonClass } from "./data-states";
import { Icon } from "./icon";

const inputClass =
  "h-10 w-full rounded-[10px] border border-line bg-surface px-3 text-[13px] text-ink outline-none focus:border-brand-leaf focus:ring-3 focus:ring-brand-mint aria-[invalid=true]:border-danger-dot";
const labelClass = "block text-xs font-semibold text-ink";

function Required() {
  return <span aria-hidden="true" className="text-danger-dot"> *</span>;
}

/** Password box with a show/hide eye (V5 D01, D16i, D16t). */
function PasswordInput({
  autoComplete,
  hideLabel,
  invalid,
  name,
  showLabel,
  ...props
}: {
  autoComplete: string;
  hideLabel?: string;
  invalid?: boolean;
  name: string;
  showLabel?: string;
} & React.InputHTMLAttributes<HTMLInputElement>) {
  const [visible, setVisible] = useState(false);
  const { t } = useI18n();
  return (
    <span className="relative block">
      <input
        {...props}
        aria-invalid={invalid || undefined}
        autoComplete={autoComplete}
        className={`${inputClass} pr-10`}
        name={name}
        required
        type={visible ? "text" : "password"}
      />
      <button
        aria-label={visible ? (hideLabel ?? t("signIn.hidePassword")) : (showLabel ?? t("signIn.showPassword"))}
        aria-pressed={visible}
        className="absolute right-2 top-1/2 grid size-7 -translate-y-1/2 place-items-center rounded-md text-ink-soft hover:bg-brand-mint-soft focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-leaf"
        onClick={() => setVisible((value) => !value)}
        type="button"
      >
        <Icon className="size-4" name={visible ? "close" : "eye"} strokeWidth={2} />
      </button>
    </span>
  );
}

function Message({ result }: { result: FormResult }) {
  if (result.error)
    return (
      <p className="flex gap-2.5 rounded-xl border border-[var(--banner-incident-line)] bg-[var(--banner-incident-bg)] px-3.5 py-2.5 text-[12.5px] text-[var(--banner-incident-text)]" role="alert">
        <Icon className="mt-0.5 size-4 shrink-0" name="error" strokeWidth={2} />
        {result.error}
      </p>
    );
  if (result.success)
    return (
      <p className="flex gap-2.5 rounded-xl border border-[var(--banner-edit-line)] bg-[var(--banner-edit-bg)] px-3.5 py-2.5 text-[12.5px] text-[var(--banner-edit-text)]" role="status">
        <Icon className="mt-0.5 size-4 shrink-0" name="success" strokeWidth={2} />
        {result.success}
      </p>
    );
  return null;
}

/** V5 D01 / D01e: dashboard sign-in. */
export function SignInForm() {
  const [state, action, pending] = useActionState(login, {});
  const { t } = useI18n();
  const errorKey = state.error ? SIGN_IN_ERROR_KEYS[state.error] : undefined;
  const error = errorKey ? t(errorKey) : state.error;
  return (
    <div className="w-full max-w-[400px]">
      <div className="mb-6 flex min-h-[34px] justify-end">
        <LanguageSwitcher />
      </div>
      <form action={action} className="space-y-4">
        <div>
          <h1 className="text-[26px] font-bold text-ink">{t("signIn.title")}</h1>
          <p className="mt-1 text-[13px] leading-5 text-ink-soft">{t("signIn.subtitle")}</p>
        </div>
        {error && <Message result={{ error }} />}
        <label className={labelClass}>
          {t("signIn.username")}
          <Required />
          <span className="relative mt-1.5 block">
            <input
              aria-invalid={error ? true : undefined}
              autoComplete="username"
              autoCapitalize="none"
              className={`${inputClass} pr-10`}
              defaultValue={state.username}
              key={state.username}
              name="username"
              required
            />
            <Icon className="pointer-events-none absolute right-3 top-1/2 size-4 -translate-y-1/2 text-ink-soft" name="user" strokeWidth={2} />
          </span>
        </label>
        <label className={labelClass}>
          {t("signIn.password")}
          <Required />
          <span className="mt-1.5 block">
            <PasswordInput
              autoComplete="current-password"
              hideLabel={t("signIn.hidePassword")}
              invalid={Boolean(error)}
              name="password"
              showLabel={t("signIn.showPassword")}
            />
          </span>
        </label>
        <button className={`${primaryButtonClass} h-11 w-full`} disabled={pending} type="submit">
          {pending ? t("signIn.waiting") : t("signIn.button")}
        </button>
        <div className="flex gap-2.5 rounded-xl border border-[#c3d5ea] bg-[#e6eef8] px-3.5 py-2.5 text-xs text-[#24476b]">
          <Icon className="mt-0.5 size-4 shrink-0" name="phone" strokeWidth={2} />
          <p>
            <strong className="block">{t("signIn.officerTitle")}</strong>
            {t("signIn.officerBody")}
          </p>
        </div>
        <div className="text-xs text-ink-soft">
          {t("signIn.forgot")} ·{" "}
          <details className="inline">
            <summary className="inline cursor-pointer list-none text-brand-action underline underline-offset-2">{t("signIn.privacy")}</summary>
            <p className="mt-2 leading-5 text-ink-body">{t("signIn.privacyBody")}</p>
          </details>
        </div>
      </form>
    </div>
  );
}


/** What the Scope field asks for, by role (V5 D16i hint under Scope). */
const SCOPE_HINTS: Record<UserRole, MessageKey> = {
  SOCIETY_OFFICER: "acc.hint.SOCIETY_OFFICER",
  PROGRAMME_COORDINATOR: "acc.hint.PROGRAMME_COORDINATOR",
  DEPUTY_DISTRICT_MANAGER: "acc.hint.DEPUTY_DISTRICT_MANAGER",
  DISTRICT_MANAGER: "acc.hint.DISTRICT_MANAGER",
  HQ_ADMIN: "acc.hint.HQ_ADMIN",
};

/**
 * Role and its scope (V5 D16i): a Society Officer has one society, an SPC or
 * DDM has societies in one district, a DM has a district and HQ is national.
 * The API checks the same rules.
 */
function RoleScopeFields({
  initial,
  options,
}: {
  initial?: { role: UserRole; districtId: string | null; societyIds: string[] };
  options: ScopeOptions;
}) {
  const { t } = useI18n();
  const [role, setRole] = useState<UserRole>(initial?.role ?? "SOCIETY_OFFICER");
  const [districtId, setDistrictId] = useState(initial?.districtId ?? "");
  const societies = options.societies.filter((society) => society.districtId === districtId);
  const assigned = new Set(initial?.societyIds ?? []);
  return (
    <>
      <label className={labelClass}>
        {t("acc.col.role")}<Required />
        <select
          className={`${inputClass} mt-1.5`}
          name="role"
          onChange={(event) => setRole(event.target.value as UserRole)}
          value={role}
        >
          {(Object.keys(ROLE_LABELS) as UserRole[]).map((value) => (
            <option key={value} value={value}>{roleLabel(value, t)}</option>
          ))}
        </select>
      </label>
      <div className="text-xs font-semibold text-ink">
        {role === "HQ_ADMIN" ? (
          <>
            <span>{t("acc.col.scope")}</span>
            <p className="mt-1.5 flex h-10 items-center rounded-[10px] border border-line bg-surface-muted px-3 text-[13px] font-normal">{t("scope.national")}</p>
          </>
        ) : (
          <label className="block">
            {role === "DISTRICT_MANAGER" ? t("acc.col.scope") : t("acc.district")}<Required />
            <select
              className={`${inputClass} mt-1.5`}
              name="districtId"
              onChange={(event) => setDistrictId(event.target.value)}
              required
              value={districtId}
            >
              <option value="">{t("acc.chooseDistrict")}</option>
              {options.districts.map((district) => (
                <option key={district.id} value={district.id}>
                  {role === "DISTRICT_MANAGER" ? t("acc.scope.district", { district: district.nameEn }) : district.nameEn}
                </option>
              ))}
            </select>
          </label>
        )}
        <p className="mt-1 text-[11px] font-normal text-ink-soft">{t(SCOPE_HINTS[role])}</p>
      </div>
      {role === "SOCIETY_OFFICER" && (
        <label className={`${labelClass} sm:col-span-2`}>
          {t("acc.society")}<Required />
          <select
            className={`${inputClass} mt-1.5`}
            defaultValue={initial?.role === "SOCIETY_OFFICER" ? initial.societyIds[0] : ""}
            disabled={!districtId}
            name="societyIds"
            required
          >
            <option value="">{districtId ? t("acc.chooseSociety") : t("acc.chooseDistrictFirst")}</option>
            {societies.map((society) => (
              <option key={society.id} value={society.id}>{society.nameEn} · {society.societyCode}</option>
            ))}
          </select>
        </label>
      )}
      {(role === "PROGRAMME_COORDINATOR" || role === "DEPUTY_DISTRICT_MANAGER") && (
        <fieldset className="sm:col-span-2">
          <legend className={labelClass}>{t("acc.assignedSocieties")}<Required /></legend>
          {districtId ? (
            <div className="mt-1.5 grid max-h-44 gap-1 overflow-y-auto rounded-[10px] border border-line p-2 sm:grid-cols-2">
              {societies.length ? (
                societies.map((society) => (
                  <label className="flex items-center gap-2 rounded-md px-2 py-1 text-[12.5px] hover:bg-brand-mint-soft" key={society.id}>
                    <input defaultChecked={assigned.has(society.id)} name="societyIds" type="checkbox" value={society.id} />
                    {society.nameEn} · {society.societyCode}
                  </label>
                ))
              ) : (
                <p className="px-2 py-1 text-xs text-ink-soft">{t("acc.noSocietiesInDistrict")}</p>
              )}
            </div>
          ) : (
            <p className="mt-1.5 text-xs text-ink-soft">{t("acc.chooseDistrictFirstHint")}</p>
          )}
        </fieldset>
      )}
    </>
  );
}

/** V5 D16i: side panel where HQ creates an account with a permanent password. */
export function CreateAccountDrawer({ options }: { options: ScopeOptions }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const form = useRef<HTMLFormElement>(null);
  const titleId = useId();
  const { t } = useI18n();
  const [state, action, pending] = useActionState(createAccount, {});
  const [formVersion, setFormVersion] = useState(0);
  const [username, setUsername] = useState("");
  const [usernameEdited, setUsernameEdited] = useState(false);
  const [mismatch, setMismatch] = useState(false);
  useEffect(() => {
    if (!state.success) return;
    // Never leave a typed password in the page after the account is created.
    form.current?.reset();
    setUsername("");
    setUsernameEdited(false);
    setFormVersion((version) => version + 1);
  }, [state]);

  const close = () => dialog.current?.close();

  return (
    <>
      <button className={primaryButtonClass} onClick={() => dialog.current?.showModal()} type="button">
        <Icon className="size-4" name="user" strokeWidth={2} />
        {t("acc.create")}
      </button>
      <dialog
        aria-labelledby={titleId}
        className="fixed inset-y-0 right-0 m-0 ml-auto h-dvh max-h-none w-full max-w-[560px] overflow-y-auto bg-surface p-0 shadow-[-12px_0_40px_rgba(0,0,0,0.18)] backdrop:bg-[rgba(28,42,33,0.35)]"
        ref={dialog}
      >
        <form
          action={action}
          className="grid grid-cols-1 gap-x-3.5 gap-y-4 p-6 sm:grid-cols-2"
          onSubmit={(event) => {
            const data = new FormData(event.currentTarget);
            const differ = data.get("password") !== data.get("confirmPassword");
            setMismatch(differ);
            if (differ) event.preventDefault();
          }}
          ref={form}
        >
          <div className="flex items-start justify-between gap-4 sm:col-span-2">
            <div>
              <h2 className="text-lg font-bold text-ink" id={titleId}>{t("acc.createTitle")}</h2>
              <p className="text-xs text-ink-soft">{t("acc.createSubtitle")}</p>
            </div>
            <button aria-label={t("acc.close")} className="grid size-8 place-items-center rounded-lg text-ink hover:bg-brand-mint-soft" onClick={close} type="button">
              <Icon className="size-4" name="close" strokeWidth={2} />
            </button>
          </div>
          <label className={labelClass}>
            {t("acc.fullName")}<Required />
            <input
              className={`${inputClass} mt-1.5`}
              maxLength={150}
              minLength={2}
              name="displayName"
              onChange={(event) => {
                if (!usernameEdited) setUsername(suggestUsername(event.target.value));
              }}
              required
            />
          </label>
          <label className={labelClass}>
            {t("signIn.username")}<Required />
            <input
              aria-describedby={`${titleId}-username`}
              autoCapitalize="none"
              className={`${inputClass} mt-1.5`}
              name="username"
              onChange={(event) => {
                setUsernameEdited(true);
                setUsername(event.target.value.toLowerCase());
              }}
              pattern="[a-z0-9][a-z0-9._\-]{2,99}"
              required
              value={username}
            />
            <span className="mt-1 block text-[11px] font-normal text-ink-soft" id={`${titleId}-username`}>{t("acc.usernameHint")}</span>
          </label>
          <label className={labelClass}>
            {t("acc.mobile")}<Required />
            <input autoComplete="off" className={`${inputClass} mt-1.5`} inputMode="tel" maxLength={30} minLength={7} name="phone" required />
          </label>
          <label className={labelClass}>
            {t("acc.emailOptional")}
            <input autoComplete="off" className={`${inputClass} mt-1.5`} name="email" type="email" />
          </label>
          <RoleScopeFields key={formVersion} options={options} />
          <label className={labelClass}>
            {t("signIn.password")}<Required />
            <span className="mt-1.5 block">
              <PasswordInput autoComplete="new-password" invalid={mismatch} maxLength={128} minLength={10} name="password" />
            </span>
            <span className="mt-1 block text-[11px] font-semibold">{t("acc.permanentPassword")}</span>
          </label>
          <label className={labelClass}>
            {t("acc.repeatPassword")}<Required />
            <span className="mt-1.5 block">
              <PasswordInput autoComplete="new-password" invalid={mismatch} maxLength={128} minLength={10} name="confirmPassword" />
            </span>
            {mismatch && <span className="mt-1 block text-[11px] text-danger-dot" role="alert">{t("acc.mismatch")}</span>}
          </label>
          <p className="flex items-center justify-between gap-3 rounded-xl border border-dashed border-[#e2b33a] bg-[#fff8e1] px-3.5 py-2.5 text-xs text-[#5c4300] sm:col-span-2">
            <span>{t("acc.passwordRules")}</span>
            <strong className="shrink-0">{t("acc.toConfirm")}</strong>
          </p>
          <p className="flex gap-2.5 rounded-xl border border-[var(--banner-edit-line)] bg-[var(--banner-edit-bg)] px-3.5 py-2.5 text-xs text-[var(--banner-edit-text)] sm:col-span-2">
            <Icon className="mt-0.5 size-4 shrink-0" name="lock" strokeWidth={2} />
            {t("acc.giveCredentials")}
          </p>
          <div className="sm:col-span-2">
            <Message result={state} />
          </div>
          <div className="flex gap-2.5 sm:col-span-2">
            <button className={secondaryButtonClass} onClick={close} type="button">{t("acc.cancel")}</button>
            <button className={primaryButtonClass} disabled={pending} type="submit">
              <Icon className="size-4" name="user" strokeWidth={2} />
              {pending ? t("acc.creating") : t("acc.create")}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}

/** V5 D16t: HQ sets a replacement password for one account. */
export function SetPasswordDialog({
  account,
}: {
  account: { id: string; displayName: string; username: string; scopeLabel: string };
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const form = useRef<HTMLFormElement>(null);
  const titleId = useId();
  const { t } = useI18n();
  const [state, action, pending] = useActionState(setAccountPassword, {});
  const [mismatch, setMismatch] = useState(false);

  useEffect(() => {
    if (state.success) form.current?.reset();
  }, [state]);

  return (
    <>
      <button
        aria-label={t("acc.setPasswordFor", { name: account.displayName })}
        className={`${secondaryButtonClass} px-3.5`}
        onClick={() => dialog.current?.showModal()}
        type="button"
      >
        {t("acc.setNewPassword")}
      </button>
      <dialog
        aria-labelledby={titleId}
        className="m-auto w-[min(520px,calc(100vw-32px))] rounded-2xl bg-surface p-0 shadow-[0_20px_60px_rgba(0,0,0,0.25)] backdrop:bg-[rgba(28,42,33,0.35)]"
        ref={dialog}
      >
        <form
          action={action}
          className="space-y-4 p-6"
          onSubmit={(event) => {
            const data = new FormData(event.currentTarget);
            const differ = data.get("password") !== data.get("confirmPassword");
            setMismatch(differ);
            if (differ) event.preventDefault();
          }}
          ref={form}
        >
          <input name="id" type="hidden" value={account.id} />
          <div className="flex flex-col items-center gap-2 text-center">
            <span aria-hidden="true" className="grid size-11 place-items-center rounded-full bg-state-mint text-brand-forest">
              <Icon className="size-5" name="key" strokeWidth={2} />
            </span>
            <h2 className="text-lg font-bold text-ink" id={titleId}>{t("acc.setPasswordTitle", { name: account.displayName })}</h2>
            <p className="text-xs text-ink-soft">
              {account.scopeLabel} · {t("acc.usernameLower")} <strong className="text-ink">{account.username}</strong>
            </p>
          </div>
          <label className={labelClass}>
            {t("acc.newPassword")}<Required />
            <span className="mt-1.5 block">
              <PasswordInput autoComplete="new-password" invalid={mismatch} maxLength={128} minLength={10} name="password" />
            </span>
          </label>
          <label className={labelClass}>
            {t("acc.repeatNewPassword")}<Required />
            <span className="mt-1.5 block">
              <PasswordInput autoComplete="new-password" invalid={mismatch} maxLength={128} minLength={10} name="confirmPassword" />
            </span>
            {mismatch && <span className="mt-1 block text-[11px] text-danger-dot" role="alert">{t("acc.mismatch")}</span>}
          </label>
          <p className="flex gap-2.5 rounded-xl border border-[#efdda5] bg-[#fff8e1] px-3.5 py-2.5 text-xs text-[#5c4300]">
            <Icon className="mt-0.5 size-4 shrink-0" name="alert" strokeWidth={2} />
            <span>
              <strong className="block">{t("acc.replaces")}</strong>
              {t("acc.replacesBody", { name: account.displayName })}
            </span>
          </p>
          <Message result={state} />
          <div className="flex justify-end gap-2.5">
            <button className={secondaryButtonClass} onClick={() => dialog.current?.close()} type="button">
              {state.success ? t("acc.close") : t("acc.cancel")}
            </button>
            {!state.success && (
              <button className={primaryButtonClass} disabled={pending} type="submit">
                <Icon className="size-4" name="key" strokeWidth={2} />
                {pending ? t("acc.setting") : t("acc.setPassword")}
              </button>
            )}
          </div>
        </form>
      </dialog>
    </>
  );
}

type ManagedAccount = {
  id: string;
  displayName: string;
  username: string;
  phone: string;
  email?: string | null;
  role: UserRole;
  districtId: string | null;
  societyIds: string[];
  scopeLabel: string;
};

/** HQ changes a person's role or scope. Not a V5 frame; added at Sarvodaya's request. */
export function ChangeRoleDialog({
  account,
  options,
}: {
  account: ManagedAccount;
  options: ScopeOptions;
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const { t } = useI18n();
  const [state, action, pending] = useActionState(updateAccount, {});
  return (
    <>
      <button
        aria-label={t("acc.changeRoleAria", { name: account.displayName })}
        className={`${secondaryButtonClass} px-3.5`}
        onClick={() => dialog.current?.showModal()}
        type="button"
      >
        {t("acc.changeRole")}
      </button>
      <dialog
        aria-labelledby={titleId}
        className="m-auto w-[min(620px,calc(100vw-32px))] rounded-2xl bg-surface p-0 text-left shadow-[0_20px_60px_rgba(0,0,0,0.25)] backdrop:bg-[rgba(28,42,33,0.35)]"
        ref={dialog}
      >
        <form action={action} className="grid grid-cols-1 gap-x-3.5 gap-y-4 p-6 sm:grid-cols-2">
          <input name="id" type="hidden" value={account.id} />
          <input name="displayName" type="hidden" value={account.displayName} />
          <input name="username" type="hidden" value={account.username} />
          <input name="phone" type="hidden" value={account.phone} />
          <input name="email" type="hidden" value={account.email ?? ""} />
          <div className="sm:col-span-2">
            <h2 className="text-lg font-bold text-ink" id={titleId}>{t("acc.changeRoleFor", { name: account.displayName })}</h2>
            <p className="text-xs text-ink-soft">
              {t("acc.now", { scope: account.scopeLabel })} · {t("acc.usernameLower")} <strong className="text-ink">{account.username}</strong>
            </p>
          </div>
          <RoleScopeFields
            initial={{ role: account.role, districtId: account.districtId, societyIds: account.societyIds }}
            // Redrawn from the saved account after a change, so the fields never show stale values.
            key={`${account.role}:${account.districtId}:${account.societyIds.join(",")}:${String(state.success)}`}
            options={options}
          />
          <p className="flex gap-2.5 rounded-xl border border-[#efdda5] bg-[#fff8e1] px-3.5 py-2.5 text-xs text-[#5c4300] sm:col-span-2">
            <Icon className="mt-0.5 size-4 shrink-0" name="alert" strokeWidth={2} />
            <span>
              <strong className="block">{t("acc.signedOut")}</strong>
              {t("acc.signedOutBody")}
            </span>
          </p>
          <div className="sm:col-span-2">
            <Message result={state} />
          </div>
          <div className="flex justify-end gap-2.5 sm:col-span-2">
            <button className={secondaryButtonClass} onClick={() => dialog.current?.close()} type="button">
              {state.success ? t("acc.close") : t("acc.cancel")}
            </button>
            {!state.success && (
              <button className={primaryButtonClass} disabled={pending} type="submit">
                {pending ? t("acc.saving") : t("acc.saveRole")}
              </button>
            )}
          </div>
        </form>
      </dialog>
    </>
  );
}

/** HQ disables an account. Not a V5 frame; added at Sarvodaya's request. */
export function DisableAccountDialog({ account }: { account: Pick<ManagedAccount, "id" | "displayName" | "username"> }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const { t } = useI18n();
  const [state, action, pending] = useActionState(disableAccount, {});
  return (
    <>
      <button
        aria-label={t("acc.disableFor", { name: account.displayName })}
        className={`${secondaryButtonClass} px-3.5 text-danger-text`}
        onClick={() => dialog.current?.showModal()}
        type="button"
      >
        {t("acc.disable")}
      </button>
      <dialog
        aria-labelledby={titleId}
        className="m-auto w-[min(480px,calc(100vw-32px))] rounded-2xl bg-surface p-0 text-left shadow-[0_20px_60px_rgba(0,0,0,0.25)] backdrop:bg-[rgba(28,42,33,0.35)]"
        ref={dialog}
      >
        <form action={action} className="space-y-4 p-6">
          <input name="id" type="hidden" value={account.id} />
          <div className="flex flex-col items-center gap-2 text-center">
            <span aria-hidden="true" className="grid size-11 place-items-center rounded-full bg-state-danger text-danger-dot">
              <Icon className="size-5" name="lock" strokeWidth={2} />
            </span>
            <h2 className="text-lg font-bold text-ink" id={titleId}>{t("acc.disableTitle", { name: account.displayName })}</h2>
            <p className="text-xs text-ink-soft">{t("acc.usernameLower")} <strong className="text-ink">{account.username}</strong></p>
          </div>
          <p className="rounded-xl border border-[var(--banner-incident-line)] bg-[var(--banner-incident-bg)] px-3.5 py-2.5 text-xs text-[var(--banner-incident-text)]">
            {t("acc.disableBody")}
          </p>
          <Message result={state} />
          <div className="flex justify-end gap-2.5">
            <button className={secondaryButtonClass} onClick={() => dialog.current?.close()} type="button">
              {state.success ? t("acc.close") : t("acc.cancel")}
            </button>
            {!state.success && (
              <button
                className={`${primaryButtonClass} border-danger-dot bg-danger-dot hover:bg-[#8a241d]`}
                disabled={pending}
                type="submit"
              >
                {pending ? t("acc.disabling") : t("acc.disableAccount")}
              </button>
            )}
          </div>
        </form>
      </dialog>
    </>
  );
}

type DeletableAccount = Pick<ManagedAccount, "id" | "displayName" | "username"> & { scopeLabel: string };

/**
 * Administration "Delete Account": a confirmation that names the account and
 * says what happens, and only lets HQ go ahead after typing "delete". The API
 * enforces the same rules; this dialog only makes the choice deliberate.
 */
export function DeleteAccountDialog({ account }: { account: DeletableAccount }) {
  const dialog = useRef<HTMLDialogElement>(null);
  const router = useRouter();
  // Each opening gets a fresh form: nothing typed, no earlier result.
  const [attempt, setAttempt] = useState(0);
  const deleted = useRef(false);
  const busy = useRef(false);
  const titleId = useId();
  const descriptionId = useId();
  const { t } = useI18n();

  return (
    <>
      <button
        aria-label={t("acc.deleteFor", { name: account.displayName })}
        className={`${secondaryButtonClass} px-3.5 text-danger-text`}
        onClick={() => {
          setAttempt((value) => value + 1);
          dialog.current?.showModal();
        }}
        type="button"
      >
        {t("acc.delete")}
      </button>
      <dialog
        aria-describedby={descriptionId}
        aria-labelledby={titleId}
        className="m-auto w-[min(500px,calc(100vw-32px))] rounded-2xl bg-surface p-0 text-left shadow-[0_20px_60px_rgba(0,0,0,0.25)] backdrop:bg-[rgba(28,42,33,0.35)]"
        onCancel={(event) => {
          // Escape does not close the dialog while the deletion is being sent.
          if (busy.current) event.preventDefault();
        }}
        // Once deleted, closing the dialog in any way refreshes the list without the row.
        onClose={() => {
          if (deleted.current) router.refresh();
        }}
        ref={dialog}
      >
        <DeleteAccountForm
          account={account}
          close={() => dialog.current?.close()}
          descriptionId={descriptionId}
          key={attempt}
          onBusy={(value) => {
            busy.current = value;
          }}
          onDeleted={() => {
            deleted.current = true;
          }}
          titleId={titleId}
        />
      </dialog>
    </>
  );
}

function DeleteAccountForm({
  account,
  close,
  descriptionId,
  onBusy,
  onDeleted,
  titleId,
}: {
  account: DeletableAccount;
  close: () => void;
  descriptionId: string;
  onBusy: (busy: boolean) => void;
  onDeleted: () => void;
  titleId: string;
}) {
  const inputId = useId();
  const { t } = useI18n();
  const [typed, setTyped] = useState("");
  const [state, action, pending] = useActionState(deleteAccount, {});
  const deleted = Boolean(state.success);
  const matches = typed === DELETE_CONFIRMATION;
  useEffect(() => {
    onBusy(pending);
  }, [onBusy, pending]);
  useEffect(() => {
    if (deleted) onDeleted();
  }, [deleted, onDeleted]);

  return (
    <form action={action} className="space-y-4 p-6">
      <input name="id" type="hidden" value={account.id} />
      <div className="flex flex-col items-center gap-2 text-center">
        <span aria-hidden="true" className="grid size-11 place-items-center rounded-full bg-state-danger text-danger-dot">
          <Icon className="size-5" name="alert" strokeWidth={2} />
        </span>
        <h2 className="text-lg font-bold text-ink" id={titleId}>{t("acc.deleteTitle", { name: account.displayName })}</h2>
        <p className="text-xs text-ink-soft">
          {t("acc.usernameLower")} <strong className="text-ink">{account.username}</strong> · {account.scopeLabel}
        </p>
      </div>
      <div
        className="rounded-xl border border-[var(--banner-incident-line)] bg-[var(--banner-incident-bg)] px-3.5 py-2.5 text-xs text-[var(--banner-incident-text)]"
        id={descriptionId}
      >
        <p className="font-semibold">{t("acc.cannotUndo")}</p>
        <ul className="mt-1.5 list-disc space-y-1 pl-4">
          <li>{t("acc.deleteEffect1")}</li>
          <li>{t("acc.deleteEffect2")}</li>
          <li>{t("acc.deleteEffect3")}</li>
        </ul>
        <p className="mt-1.5">{t("acc.deleteInstead")}</p>
      </div>
      {!deleted && (
        <div className="space-y-1.5">
          <label className={labelClass} htmlFor={inputId}>
            {t.rich("acc.typeToConfirm", { word: <strong className="font-mono" lang="en">{DELETE_CONFIRMATION}</strong> })}
          </label>
          <input
            autoCapitalize="off"
            autoComplete="off"
            autoCorrect="off"
            className={inputClass}
            id={inputId}
            name="confirmation"
            onChange={(event) => setTyped(event.target.value)}
            readOnly={pending}
            spellCheck={false}
            value={typed}
          />
        </div>
      )}
      <div aria-live="polite">
        <Message result={state} />
      </div>
      <div className="flex justify-end gap-2.5">
        <button className={secondaryButtonClass} disabled={pending} onClick={close} type="button">
          {deleted ? t("acc.close") : t("acc.cancel")}
        </button>
        {!deleted && (
          <button
            className={`${primaryButtonClass} border-danger-dot bg-danger-dot hover:bg-[#8a241d] disabled:cursor-not-allowed disabled:opacity-50`}
            disabled={!matches || pending}
            type="submit"
          >
            {pending ? t("acc.deleting") : t("acc.deleteAccount")}
          </button>
        )}
      </div>
    </form>
  );
}
