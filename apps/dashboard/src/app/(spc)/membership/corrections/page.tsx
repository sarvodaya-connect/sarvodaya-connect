import { CorrectionQueueView } from "@/components/dashboard/membership/correction-queue";
import { CorrectionReview } from "@/components/dashboard/membership/correction-review";
import { getT } from "@/i18n/server";
import { getMembershipCorrections } from "@/lib/membership-api";

import { approveCorrection, rejectCorrection } from "./actions";

function first(value: string | string[] | undefined) {
  return Array.isArray(value) ? value[0] : value;
}

/** Issue #273 (V6 M06mrv): the assigned SPC reviews membership corrections. The API refuses other roles. */
export default async function MembershipCorrectionsPage({ searchParams }: PageProps<"/membership/corrections">) {
  const params = await searchParams;
  const [queue, t] = await Promise.all([getMembershipCorrections(), getT()]);
  const approved = first(params.approved);
  const rejected = first(params.rejected);
  return (
    <CorrectionQueueView
      decided={approved ? { id: approved, kind: "approved" } : rejected ? { id: rejected, kind: "rejected" } : undefined}
      queue={queue}
      review={(item) => (
        <CorrectionReview
          approve={approveCorrection.bind(null, item.id)}
          label={`${item.society.name}, ${item.submission.month}`}
          reject={rejectCorrection.bind(null, item.id)}
        />
      )}
      t={t}
    />
  );
}
