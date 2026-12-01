import Link from "next/link";

import type { SocietyCreationOptions } from "@sarvodaya-connect/api-contracts";

import { NoAccessState, secondaryButtonClass } from "@/components/dashboard/data-states";
import { CreateSocietyForm } from "@/components/dashboard/society-record/create-society-form";
import surface from "@/components/dashboard/ui/surface.module.css";
import { getT } from "@/i18n/server";
import { canCreateSocieties } from "@/lib/access";
import { getDesktopViewer } from "@/lib/current-viewer";
import { platformApi } from "@/lib/platform-api";

import { createSociety } from "../[id]/record-actions";

/**
 * V5 D05n / D05c: create a society record. HQ creates in any district; since
 * issue #272 a District Manager creates in their own district (V6 DM07),
 * where an SPC can be assigned. The API checks every rule again.
 */
export default async function NewSocietyPage() {
  const [viewer, t] = await Promise.all([getDesktopViewer(), getT()]);
  if (!canCreateSocieties(viewer)) return <NoAccessState heading="h1" t={t} />;
  const options: SocietyCreationOptions = await platformApi("/society-creation/options");
  const backHref = viewer.role === "HQ_ADMIN" ? "/societies" : "/my-societies";

  // V6 DM07a: a District Manager cannot create where no SPC could be assigned.
  const district = options.districts[0];
  if (!options.canSetGrade && (!district || options.districts.every((item) => item.coordinators === 0))) {
    const name = district?.nameEn ?? viewer.scopeLabel;
    return (
      <section className={`mt-4 ${surface.card}`}>
        <NoAccessState
          action={<Link className={secondaryButtonClass} href={backHref}>{t("err.back")}</Link>}
          description={t("sr.cr.noSpcBody", { district: name })}
          heading="h1"
          t={t}
          title={t("sr.cr.noSpcTitle", { district: name })}
        />
      </section>
    );
  }
  return <CreateSocietyForm action={createSociety} backHref={backHref} options={options} />;
}
