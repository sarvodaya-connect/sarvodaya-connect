import Link from "next/link";

import type { GradeChangeRequest, SocietyHistoryCategory, SocietyHistoryEvent, UserRole } from "@sarvodaya-connect/api-contracts";

import { Pill } from "../ui/pill";
import { type DecideGradeRequest, GradeDecisionActions } from "./grade-decision";
import { ENGLISH } from "@/i18n/english";
import type { MessageKey } from "@/i18n/messages/en";
import { documentTypeLabel } from "../documents/document-labels";
import { actorName, recordDate } from "@/i18n/society-record";
import type { Translator } from "@/i18n/translate";
import type { RecordDocument } from "@/lib/society-record-api";
import { ROLE_LABELS } from "@/lib/society-record-format";
import surface from "@/components/dashboard/ui/surface.module.css";
import { apiText } from "@/lib/api-text";

function Empty({ children }: { children: string }) {
  return <p className={`mt-4 ${surface.card} px-5 py-8 text-center text-[12px] text-muted`}>{children}</p>;
}

/** Documents tab: every uploaded file, with Open and Download through short-lived links. */
export function DocumentsList({ documents, societyId, t = ENGLISH }: { documents: RecordDocument[]; societyId: string; t?: Translator }) {
  if (documents.length === 0) return <Empty>{t("rd.emptySociety")}</Empty>;
  return (
    <div className={`mt-4 overflow-x-auto ${surface.card}`}>
      <table className="w-full min-w-[720px] text-left text-[11px]">
        <thead className="bg-[#f6f7f4] text-[10px] text-muted">
          <tr>
            {(["rd.document", "rd.type", "rd.year", "au.uploaded", ""] as const).map((heading) => (
              <th className="px-4 py-2 font-medium" key={heading}>{heading && t(heading)}</th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-line-soft">
          {documents.map((document) => {
            const href = `/societies/${societyId}/documents/${document.id}/download`;
            const role = document.uploadedByRole;
            const actor = role && Object.hasOwn(ROLE_LABELS, role)
              ? actorName(t, { displayName: document.uploadedBy, role: role as UserRole })
              : role ? `${document.uploadedBy} (${role})` : document.uploadedBy;
            return (
              <tr key={document.id}>
                <td className="px-4 py-2.5">
                  <span className="block font-bold text-ink">{document.title}</span>
                  <span className="text-[10px] text-muted">{document.fileName}</span>
                </td>
                <td className="px-4 py-2.5 text-ink-soft">{documentTypeLabel(document.documentType, t)}</td>
                <td className="px-4 py-2.5 text-ink-soft">{document.financialYear?.label ?? "—"}</td>
                <td className="px-4 py-2.5 text-ink-soft">
                  {t("rd.dateBy", {
                    date: document.uploadedAt ? recordDate(t, document.uploadedAt) : "—",
                    actor,
                  })}
                </td>
                <td className="space-x-2 whitespace-nowrap px-4 py-2.5 text-right">
                  <a className="font-semibold text-brand-leaf underline underline-offset-2" href={href} rel="noopener" target="_blank">{t("rd.open")}</a>
                  <a className="font-semibold text-brand-leaf underline underline-offset-2" download={document.fileName} href={href}>{t("rd.download")}</a>
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

const STATUS: Record<GradeChangeRequest["status"], { label: MessageKey; tone: "fast-target" | "on-time" | "overdue" }> = {
  PENDING: { label: "sr.gr.waitingHq", tone: "fast-target" },
  APPROVED: { label: "sr.gr.approved", tone: "on-time" },
  REJECTED: { label: "sr.gr.rejected", tone: "overdue" },
};

const DECIDED: Record<string, MessageKey> = {
  approved: "sr.gr.decidedApproved",
  rejected: "sr.gr.decidedRejected",
};

/**
 * Grade tab: the open request and earlier requests with each decision.
 * `decide` is passed only for HQ, who alone can approve or reject.
 */
export function GradeRequestList({
  decide,
  decided,
  requests,
  t = ENGLISH,
}: {
  decide?: DecideGradeRequest;
  decided?: string;
  requests: GradeChangeRequest[];
  t?: Translator;
}) {
  if (requests.length === 0) return <Empty>{t("sr.gr.noneSent")}</Empty>;
  return (
    <>
    {decided && DECIDED[decided] && (
      <p className="mt-4 rounded-lg border border-[var(--success-ring)] bg-success-bg px-3 py-2 text-[11px] font-semibold text-success-text" role="status">
        {t(DECIDED[decided])}
      </p>
    )}
    <ul className="mt-4 space-y-3">
      {requests.map((request) => (
        <li className={`${surface.card} px-4 py-3`} key={request.id}>
          <div className="flex items-center justify-between gap-3">
            <p className="text-[13px] font-bold text-ink">
              {request.fromGrade ?? "–"} → {request.toGrade}
            </p>
            <Pill tone={STATUS[request.status].tone}>{t(STATUS[request.status].label)}</Pill>
          </div>
          <p className="mt-1 text-[11px] text-ink-soft">
            {t("sr.ov.sentBy", { actor: actorName(t, request.requestedBy), date: recordDate(t, request.requestedAt) })}
          </p>
          <p className="mt-1 rounded bg-[#f4f5f2] px-2 py-1 text-[11px] text-ink-soft">“{request.reason}”</p>
          {request.decidedAt && request.decidedBy && (
            <p className="mt-1.5 text-[11px] text-ink-soft">
              {t(request.status === "APPROVED" ? "sr.gr.approvedBy" : "sr.gr.rejectedBy", {
                name: request.decidedBy.displayName,
                date: recordDate(t, request.decidedAt),
              })}
              {request.decisionComment && ` · “${request.decisionComment}”`}
            </p>
          )}
          {decide && request.status === "PENDING" && <GradeDecisionActions decide={decide} request={request} />}
        </li>
      ))}
    </ul>
    </>
  );
}

const CATEGORIES: { label: MessageKey | "Exco"; value?: SocietyHistoryCategory }[] = [
  { label: "sr.hi.all" },
  { label: "sr.hi.society", value: "SOCIETY" },
  { label: "Exco", value: "EXCO" },
  { label: "sr.tab.workPlan", value: "WORK_PLAN" },
  { label: "sr.hi.annualSummary", value: "ANNUAL_SUMMARY" },
  { label: "sr.tab.grade", value: "GRADE" },
  { label: "nav.documents", value: "DOCUMENTS" },
];

/** History tab: every change with who made it and when (HQ's view of M06h). */
export function HistoryList({
  category,
  events,
  societyId,
  t = ENGLISH,
}: {
  category?: SocietyHistoryCategory;
  events: SocietyHistoryEvent[];
  societyId: string;
  t?: Translator;
}) {
  return (
    <>
      <nav aria-label={t("sr.hi.filter")} className="mt-4 flex flex-wrap gap-2">
        {CATEGORIES.map((item) => {
          const active = item.value === category;
          return (
            <Link
              aria-current={active ? "page" : undefined}
              className={`rounded-pill px-3 py-1.5 text-[11px] font-semibold ${
                active ? "bg-brand-forest text-white" : "border border-line bg-surface text-ink-soft hover:border-brand-leaf"
              }`}
              href={`/societies/${societyId}/history${item.value ? `?category=${item.value}` : ""}`}
              key={item.label}
            >
              {item.label === "Exco" ? "Exco" : t(item.label)}
            </Link>
          );
        })}
      </nav>
      {events.length === 0 ? (
        <Empty>{t("sr.hi.none")}</Empty>
      ) : (
        <ol className={`mt-4 ${surface.card} px-5 py-3`}>
          {events.map((event) => (
            <li className="relative border-l border-line py-2 pl-5" key={event.id}>
              <span aria-hidden="true" className={`absolute -left-[5px] top-3 size-2.5 rounded-full border-2 bg-surface ${event.category === "GRADE" ? "border-orange-changed" : "border-brand-forest"}`} />
              <p className="text-[12px] font-bold text-ink">{apiText(event.summary, t)}</p>
              <p className="text-[10px] text-muted">
                {actorName(t, event.actor)} · {recordDate(t, event.occurredAt)}
              </p>
            </li>
          ))}
        </ol>
      )}
      <p className="mt-2 text-center text-[10px] text-muted">{t("sr.hi.footer")}</p>
    </>
  );
}
