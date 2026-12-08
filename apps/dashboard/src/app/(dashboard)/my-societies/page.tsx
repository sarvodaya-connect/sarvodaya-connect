import { randomUUID } from "node:crypto";
import { redirect } from "next/navigation";

import { RecheckOnReturn } from "@/components/dashboard/district-access/recheck-on-return";

import Link from "next/link";

import { primaryButtonClass } from "@/components/dashboard/data-states";
import { Icon } from "@/components/dashboard/icon";
import { MySocieties } from "@/components/dashboard/role-home/my-societies";
import { CreateSocietyGuide } from "@/components/dashboard/society-record/create-society-guide";
import { getT } from "@/i18n/server";
import { getDesktopViewer } from "@/lib/current-viewer";
import { getHomeSocieties } from "@/lib/home-api";
import { parseSocietyFilters } from "@/lib/home-format";

/** V5 SP02 / DD03 / DM02. HQ uses the national society directory instead. */
export default async function MySocietiesPage({ searchParams }: PageProps<"/my-societies">) {
  const viewer = await getDesktopViewer();
  if (viewer.role === "HQ_ADMIN") redirect("/societies");
  const filters = parseSocietyFilters(await searchParams);
  // DD07: a DDM whose temporary access has ended goes back to their own societies.
  let list;
  try {
    list = await getHomeSocieties(filters);
  } catch (error) {
    if (filters.scope !== "DISTRICT" || !(error instanceof Error) || !/ended/i.test(error.message)) throw error;
    redirect("/my-societies");
  }
  const t = await getT();
  // Issue #272 (V6 DM07): a District Manager creates societies in their district.
  const isDm = viewer.role === "DISTRICT_MANAGER";
  const page = (
    <MySocieties
      actions={
        isDm ? (
          <Link className={primaryButtonClass} href="/societies/new">
            <Icon className="size-4" name="personAdd" strokeWidth={2} />
            {t("s.create")}
          </Link>
        ) : undefined
      }
      filters={filters}
      guide={isDm ? <CreateSocietyGuide district={list.district?.name ?? viewer.scopeLabel} viewerId={viewer.id} /> : undefined}
      list={list}
      role={viewer.role === "SYSTEM_ADMIN" ? undefined : viewer.role}
      t={t}
    />
  );
  // DD04: the district view exists only while temporary access lasts, so a copy
  // brought back with the browser's Back button is checked again first.
  return list.scope === "DISTRICT" ? <RecheckOnReturn token={randomUUID()}>{page}</RecheckOnReturn> : page;
}
