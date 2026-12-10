"use client";

import { ErrorState } from "@/components/dashboard/data-states";
import { useI18n } from "@/i18n/provider";

export default function DisasterResponseError({ reset }: { error: Error; reset: () => void }) {
  const { t } = useI18n();
  return <ErrorState description={t("em.loadError")} heading="h1" onRetry={reset} t={t} />;
}
