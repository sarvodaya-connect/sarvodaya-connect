import { openIncident } from "@/app/(dashboard)/emergencies/actions";
import { getT } from "@/i18n/server";
import { SHORT_ROLE_LABELS, type DemoViewer } from "@/lib/access";
import { failureMessage, getReportOptions, type ReportOptions } from "@/lib/emergency-api";

import { secondaryButtonClass } from "../data-states";
import { OpenIncidentForm } from "./incident-forms";
import { Drawer, Modal } from "./incident-view";

/**
 * V5 D30 "Open an incident" (HQ side panel) and IR02 "Report an incident"
 * (SPC, DDM and DM dialog). The society list holds only the societies the
 * user looks after; HQ can search every society.
 */
export async function OpenIncidentPanel({ viewer, closeHref, search }: { viewer: DemoViewer; closeHref: string; search?: string }) {
  const isHq = viewer.role === "HQ_ADMIN";
  const t = await getT();
  let options: ReportOptions | null = null;
  let error: string | null = null;
  try {
    options = await getReportOptions(isHq ? search : undefined);
  } catch (failure) {
    error = failureMessage(failure, t);
  }
  const body = error ? (
    <p className="rounded-lg border border-[#efc4bd] bg-danger-bg px-3 py-2 text-[12px] font-semibold text-danger-text" role="alert">
      {error}
    </p>
  ) : !options?.societies.length && !search ? (
    <p className="rounded-lg bg-surface-muted px-3 py-3 text-[12.5px] text-ink-soft">
      {t("em.noSocietiesToReport")}
    </p>
  ) : (
    <>
      {isHq && (
        <form action="" className="mb-4 flex items-end gap-2" method="get">
          <input name="panel" type="hidden" value="open" />
          <label className="flex-1 text-[12px] font-semibold text-ink">
            {t("em.findReporting")}
            <input
              className="mt-1 w-full rounded-input border border-line bg-surface px-3 py-2.5 text-[12.5px] text-ink outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring"
              defaultValue={search}
              maxLength={150}
              name="q"
              placeholder={t("em.findPlaceholder")}
              type="search"
            />
          </label>
          <button className={secondaryButtonClass} type="submit">{t("em.find")}</button>
        </form>
      )}
      <OpenIncidentForm
        action={openIncident}
        closeHref={closeHref}
        districts={options!.districts}
        key={search ?? ""}
        now={new Date()}
        openerLine={`${viewer.displayName}, ${SHORT_ROLE_LABELS[viewer.role]}`}
        societies={options!.societies}
        variant={isHq ? "hq" : "role"}
      />
    </>
  );
  return isHq ? (
    <Drawer closeHref={closeHref} subtitle={t("em.openSubtitle")} t={t} title={t("em.openIncident")}>
      {body}
    </Drawer>
  ) : (
    <Modal closeHref={closeHref} subtitle={t("em.reportSubtitle")} t={t} title={t("em.reportIncident")}>
      {body}
    </Modal>
  );
}
