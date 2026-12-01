import { AssignStaffPanel, AssignStaffUnavailable } from "@/components/dashboard/society-record/assign-staff-panel";
import { EditSocietyPanel } from "@/components/dashboard/society-record/edit-society-panel";
import { RecordOverview } from "@/components/dashboard/society-record/record-overview";
import { getT } from "@/i18n/server";
import { canAssignStaff } from "@/lib/access";
import { getDesktopViewer } from "@/lib/current-viewer";
import { isTransientPlatformError } from "@/lib/platform-api";
import { getSocietyRecord, getStaffOptions, getWorkPlan } from "@/lib/society-record-api";

import { assignStaff, updateSocietyRecord } from "./record-actions";

/**
 * D05 / D05m overview, with the D05e edit panel (`?panel=edit`) and the D05a
 * staff panel (`?panel=assign`): HQ, and since issue #272 the District
 * Manager for the society's district. The API checks the district again.
 */
export async function RecordOverviewPage({ id, panel, saved }: { id: string; panel?: string; saved?: boolean }) {
  const [viewer, t, record] = await Promise.all([getDesktopViewer(), getT(), getSocietyRecord(id)]);
  const isHq = viewer.role === "HQ_ADMIN";
  const canAssign = canAssignStaff(viewer, record.district.id);
  const [plan, staffOptions] = await Promise.all([
    getWorkPlan(id).catch(() => null),
    // A busy API keeps the overview and offers a retry; a refusal still goes to the error page.
    panel === "assign" && canAssign
      ? getStaffOptions(id).catch((error: unknown) => {
          if (isTransientPlatformError(error)) return "unavailable" as const;
          throw error;
        })
      : null,
  ]);
  return (
    <>
      {saved && (
        <p className="mt-4 rounded-card border border-[#c6e2cd] bg-success-bg px-4 py-2.5 text-[12px] font-semibold text-success-text" role="status">
          {t("sr.saved")}
        </p>
      )}
      <RecordOverview canAssign={canAssign} record={record} t={t} workPlan={plan} />
      {panel === "edit" && record.permissions.canEdit && (
        <EditSocietyPanel action={updateSocietyRecord.bind(null, id)} hqName={viewer.displayName} record={record} />
      )}
      {staffOptions === "unavailable" && <AssignStaffUnavailable record={record} />}
      {staffOptions && staffOptions !== "unavailable" && <AssignStaffPanel action={assignStaff.bind(null, id)} canCreateAccounts={isHq} options={staffOptions} record={record} />}
    </>
  );
}
