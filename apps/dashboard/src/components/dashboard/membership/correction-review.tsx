"use client";

import { useCallback, useEffect, useId, useRef, useState, useTransition } from "react";

import { useI18n } from "@/i18n/provider";

import { membershipCopy } from "./monthly-membership-copy";

type Decide = (comment: string) => Promise<{ error?: string } | undefined>;

const buttonBase =
  "inline-flex items-center gap-2 rounded-button px-4 py-2.5 text-[13px] font-semibold disabled:cursor-not-allowed disabled:opacity-60";

/**
 * Issue #273 (V6 M06mrv): the SPC approves the correction, or rejects it with
 * a reason. Both buttons are off while one is saving, so one click is one
 * decision; the API also refuses a second decision. The rejection prompt uses
 * a native modal dialog so focus stays inside, background buttons are inert,
 * Escape closes it and focus returns to the Reject button.
 */
export function CorrectionReview({ approve, reject, label }: { approve: Decide; reject: Decide; label: string }) {
  const { t } = useI18n();
  const C = membershipCopy(t);
  const [error, setError] = useState<string>();
  const [pending, setPending] = useState<"approve" | "reject">();
  const [rejecting, setRejecting] = useState(false);
  const [comment, setComment] = useState("");
  const [, startTransition] = useTransition();
  const titleId = useId();
  const dialogRef = useRef<HTMLDialogElement>(null);
  const triggerRef = useRef<HTMLButtonElement>(null);
  const textareaRef = useRef<HTMLTextAreaElement>(null);

  const busy = pending !== undefined;

  const closeDialog = useCallback(() => {
    setRejecting(false);
    setError(undefined);
    const element = dialogRef.current;
    if (element?.open) {
      if (typeof element.close === "function") element.close();
      else element.removeAttribute("open");
    }
    triggerRef.current?.focus();
  }, []);

  useEffect(() => {
    const element = dialogRef.current;
    if (!element || !rejecting) return;
    if (!element.open) {
      if (typeof element.showModal === "function") element.showModal();
      else element.setAttribute("open", "");
    }
    textareaRef.current?.focus();
  }, [rejecting]);

  function run(kind: "approve" | "reject") {
    setError(undefined);
    if (kind === "reject" && !comment.trim()) {
      setError(C.rejectNeedsReason);
      return;
    }
    setPending(kind);
    startTransition(async () => {
      const result = kind === "approve" ? await approve("") : await reject(comment);
      setPending(undefined);
      if (result?.error) setError(result.error);
    });
  }

  return (
    <div className="flex flex-col gap-2">
      <div className="flex flex-wrap justify-end gap-2">
        <button
          className={`${buttonBase} border border-line bg-surface text-ink hover:border-brand-leaf`}
          disabled={busy}
          onClick={() => {
            setError(undefined);
            setRejecting(true);
          }}
          ref={triggerRef}
          type="button"
        >
          {C.reject}
          <span className="sr-only">: {label}</span>
        </button>
        <button
          className={`${buttonBase} bg-brand-action text-white hover:bg-brand-action-pressed`}
          disabled={busy}
          onClick={() => run("approve")}
          type="button"
        >
          {pending === "approve" ? C.approving : C.approve}
          <span className="sr-only">: {label}</span>
        </button>
      </div>
      {error && !rejecting && (
        <p className="rounded-lg border border-[#efc4bd] bg-danger-bg px-3 py-2 text-[12px] font-semibold text-danger-text" role="alert">
          {error}
        </p>
      )}
      {rejecting && (
        <dialog
          aria-labelledby={titleId}
          aria-modal="true"
          className="m-auto w-full max-w-md rounded-card border-0 bg-surface p-5 shadow-xl backdrop:bg-[#1b2a22]/40"
          onCancel={(event) => {
            event.preventDefault();
            if (!busy) closeDialog();
          }}
          onClick={(event) => {
            if (!busy && event.target === event.currentTarget) closeDialog();
          }}
          onKeyDown={(event) => {
            if (event.key === "Escape") {
              event.preventDefault();
              if (!busy) closeDialog();
              return;
            }
            if (event.key !== "Tab") return;
            const focusable = Array.from(
              event.currentTarget.querySelectorAll<HTMLElement>("textarea:not([disabled]), button:not([disabled])"),
            );
            if (focusable.length === 0) return;
            const first = focusable[0]!;
            const last = focusable[focusable.length - 1]!;
            if (event.shiftKey && document.activeElement === first) {
              event.preventDefault();
              last.focus();
            } else if (!event.shiftKey && document.activeElement === last) {
              event.preventDefault();
              first.focus();
            }
          }}
          ref={dialogRef}
        >
          <h2 className="text-[16px] font-bold text-ink" id={titleId}>{C.rejectTitle}</h2>
          <p className="mt-1 text-[12px] text-ink-soft">{C.rejectBody}</p>
          <label className="mt-3 block text-[12px] font-semibold text-ink">
            {C.rejectReason}
            <textarea
              className="mt-1 w-full rounded-input border border-line px-3 py-2 text-[12px] font-normal outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring"
              disabled={busy}
              maxLength={500}
              onChange={(event) => setComment(event.target.value)}
              ref={textareaRef}
              rows={3}
              value={comment}
            />
          </label>
          {error && (
            <p className="mt-2 text-[12px] font-semibold text-danger-text" role="alert">
              {error}
            </p>
          )}
          <div className="mt-4 flex justify-end gap-2">
            <button className={`${buttonBase} border border-line bg-surface text-ink`} disabled={busy} onClick={closeDialog} type="button">
              {C.cancel}
            </button>
            <button className={`${buttonBase} bg-brand-action text-white hover:bg-brand-action-pressed`} disabled={busy} onClick={() => run("reject")} type="button">
              {pending === "reject" ? C.rejecting : C.reject}
            </button>
          </div>
        </dialog>
      )}
    </div>
  );
}
