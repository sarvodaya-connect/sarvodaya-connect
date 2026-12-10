"use client";

import { useI18n } from "@/i18n/provider";

/** V5 ST01: a loading line, never a progress bar. */
export default function DisasterResponseLoading() {
  const { t } = useI18n();
  return (
    <div className="rounded-card border border-line bg-surface p-8 text-[12.5px] text-ink-soft" role="status">
      {t("em.loading")}
    </div>
  );
}
