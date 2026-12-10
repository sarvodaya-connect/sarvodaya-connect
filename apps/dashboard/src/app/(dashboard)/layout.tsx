import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { RoleAlerts, type RoleAlert } from "@/components/dashboard/emergencies/role-alerts";
import { getT } from "@/i18n/server";
import type { MessageKey } from "@/i18n/messages/en";
import type { DashboardRole } from "@/lib/access";
import { getDesktopViewer } from "@/lib/current-viewer";
import { getUnreadAlertCount } from "@/lib/national-api";
import { isDemoMode, platformApi } from "@/lib/platform-api";

import { switchDemoViewer } from "./actions";
import { openNotification } from "./emergencies/actions";
import { currentPreview, PREVIEW_CHOICES } from "@/lib/demo-preview";

type AlertPage = { data: RoleAlert[]; meta: { unreadCount: number } };

/** Each previewed role's full name, in the chosen language. */
const ROLE_NAME: Partial<Record<DashboardRole, MessageKey>> = {
  HQ_ADMIN: "role.hqAdministrator",
  DISTRICT_MANAGER: "role.districtManager",
  DEPUTY_DISTRICT_MANAGER: "role.deputyDistrictManager",
  PROGRAMME_COORDINATOR: "role.spc",
};

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  // HQ pages also check the role themselves; SPCs, DDMs and DMs reach only their own pages (middleware.ts).
  const viewer = await getDesktopViewer();
  // V5 IR05: SPCs, DDMs and DMs see their own notifications from the API under the bell.
  // HQ's bell links to the Alerts page (D19) with the unread count from the API.
  const isHq = viewer.role === "HQ_ADMIN";
  const t = await getT();
  const [roleAlerts, unreadCount] = await Promise.all([
    !isHq && !isDemoMode() ? (platformApi("/notifications?pageSize=8") as Promise<AlertPage>).catch(() => null) : undefined,
    isHq ? getUnreadAlertCount() : 0,
  ]);

  return (
    <DashboardShell
      alerts={
        roleAlerts === undefined ? undefined : (
          <RoleAlerts alerts={roleAlerts?.data ?? null} open={openNotification} unreadCount={roleAlerts?.meta.unreadCount ?? 0} />
        )
      }
      preview={
        // Demonstration mode only: look at the dashboard as each desktop role.
        isDemoMode()
          ? {
              action: switchDemoViewer,
              current: (await currentPreview()).id,
              options: PREVIEW_CHOICES.map((choice) => {
                const key = ROLE_NAME[choice.viewer.role];
                return { id: choice.id, label: key ? t(key) : choice.viewer.roleLabel };
              }),
            }
          : undefined
      }
      unreadCount={unreadCount}
      viewer={viewer}
    >
      {children}
    </DashboardShell>
  );
}
