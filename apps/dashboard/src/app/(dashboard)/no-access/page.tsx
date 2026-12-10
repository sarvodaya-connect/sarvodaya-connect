import { redirect } from "next/navigation";

import { RolePageNoAccess } from "@/components/dashboard/district-access/no-access-views";
import type { MessageKey } from "@/i18n/messages/en";
import { getT } from "@/i18n/server";
import type { DashboardRole } from "@/lib/access";
import { getDesktopViewer } from "@/lib/current-viewer";

const ROLE_NAME: Partial<Record<DashboardRole, MessageKey>> = {
  DISTRICT_MANAGER: "role.districtManager",
  DEPUTY_DISTRICT_MANAGER: "role.deputyDistrictManager",
  PROGRAMME_COORDINATOR: "role.spc",
};

/** V5 M69d on the desktop: where SPCs, DDMs and DMs land when they follow a link to an HQ page. */
export default async function NoAccessPage({ searchParams }: PageProps<"/no-access">) {
  const [viewer, t] = await Promise.all([getDesktopViewer(), getT()]);
  if (viewer.role === "HQ_ADMIN") redirect("/dashboard");
  const { page } = await searchParams;
  const role = ROLE_NAME[viewer.role];
  // A district's name is stored data and stays as it is; a count of societies is translated.
  const scope = /^\d+ societ(y|ies)$/i.test(viewer.scopeLabel) ? t.plural("scope.societies", viewer.societyIds?.length ?? Number.parseInt(viewer.scopeLabel, 10)) : viewer.scopeLabel;
  return (
    <RolePageNoAccess
      name={viewer.displayName}
      page={page === "sarvoai" ? "sarvoai" : "hq"}
      roleLabel={role ? t(role) : viewer.roleLabel}
      scope={scope}
      t={t}
    />
  );
}
