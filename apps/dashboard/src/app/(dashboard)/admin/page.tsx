import { NoAccessState } from "@/components/dashboard/data-states";
import { PlatformAdminScreen } from "@/components/dashboard/platform-admin";
import { getT } from "@/i18n/server";
import { getCurrentViewer } from "@/lib/current-viewer";

export default async function PlatformAdminPage() {
  const [viewer, t] = await Promise.all([getCurrentViewer(), getT()]);

  // No signed-in account has this role yet (the API has no System Administrator), so people see this.
  if (viewer.role !== "SYSTEM_ADMIN") {
    return <NoAccessState heading="h1" t={t} />;
  }

  return <PlatformAdminScreen />;
}
