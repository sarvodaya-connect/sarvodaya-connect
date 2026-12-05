"use client";

import { useState, useTransition } from "react";

import { MEMBERSHIP_COPY as C } from "./monthly-membership-copy";

type Decide = (comment: string) => Promise<{ error?: string } | undefined>;

const buttonBase =
  "inline-flex items-center gap-2 rounded-button px-4 py-2.5 text-[13px] font-semibold disabled:cursor-not-allowed disabled:opacity-60";

/**
 * Issue #273 (V6 M06mrv): the SPC approves the correction, or rejects it with
 * a reason. Both buttons are off while one is saving, so one click is one
 * decision; the API also refuses a second decision.
 */
export function CorrectionReview({ approve, reject, label }: { approve: Decide; reject: Decide; label: string }) {
  const [error, setError] = useState<string>();
  const [pending, setPending] = useState<"approve" | "reject">();
  const [rejecting, setRejecting] = useState(false);
  const [comment, setComment] = useState("");
  const [, startTransition] = useTransition();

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

  const busy = pending !== undefined;
  return (
    <div className="flex flex-col gap-2">
      <div className="flex flex-wrap justify-end gap-2">
        <button
          className={`${buttonBase} border border-line bg-surface text-ink hover:border-brand-leaf`}
          disabled={busy}
          onClick={() => setRejecting(true)}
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
        <div aria-labelledby="reject-correction-title" aria-modal="true" className="fixed inset-0 z-40 flex items-center justify-center bg-[#1b2a22]/40 p-4" role="dialog">
          <div className="w-full max-w-md rounded-card bg-surface p-5 shadow-xl">
            <h2 className="text-[16px] font-bold text-ink" id="reject-correction-title">{C.rejectTitle}</h2>
            <p className="mt-1 text-[12px] text-ink-soft">{C.rejectBody}</p>
            <label className="mt-3 block text-[12px] font-semibold text-ink">
              {C.rejectReason}
              <textarea
                className="mt-1 w-full rounded-input border border-line px-3 py-2 text-[12px] font-normal outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring"
                disabled={busy}
                maxLength={500}
                onChange={(event) => setComment(event.target.value)}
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
              <button className={`${buttonBase} border border-line bg-surface text-ink`} disabled={busy} onClick={() => setRejecting(false)} type="button">
                {C.cancel}
              </button>
              <button className={`${buttonBase} bg-brand-action text-white hover:bg-brand-action-pressed`} disabled={busy} onClick={() => run("reject")} type="button">
                {pending === "reject" ? C.rejecting : C.reject}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
