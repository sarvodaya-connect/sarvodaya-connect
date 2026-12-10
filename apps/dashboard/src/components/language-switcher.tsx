"use client";

import { useRouter } from "next/navigation";
import { useTransition } from "react";

import { setLocale } from "@/app/locale-actions";
import { LOCALE_NAMES } from "@/i18n/config";
import { useI18n } from "@/i18n/provider";

/**
 * Hidden while only one language is available. `tone="sidebar"` is the
 * version on the green sidebar, so every role can change language after
 * sign-in without opening Settings.
 */
export function LanguageSwitcher({ tone = "light" }: { tone?: "light" | "sidebar" }) {
  const { available, locale, t } = useI18n();
  const router = useRouter();
  const [pending, start] = useTransition();
  if (available.length < 2) return null;
  const sidebar = tone === "sidebar";
  return (
    <div
      aria-busy={pending || undefined}
      aria-label={t("language.choose")}
      className={sidebar ? "flex w-full rounded-[10px] bg-white/[0.08] p-1 ring-1 ring-white/10" : "inline-flex rounded-[10px] border border-line bg-surface p-1"}
      role="group"
    >
      {available.map((code) => {
        const current = locale === code;
        const look = sidebar
          ? current
            ? "bg-brand-mint font-semibold text-brand-forest"
            : "text-sidebar-text hover:bg-white/10 hover:text-white"
          : current
            ? "bg-brand-mint font-semibold text-brand-forest"
            : "text-ink-soft";
        return (
          <button
            aria-pressed={current}
            className={`rounded-lg px-2.5 py-1 text-xs focus-visible:outline-none focus-visible:ring-2 ${sidebar ? "flex-1 focus-visible:ring-white/70" : "focus-visible:ring-brand-leaf"} ${look}`}
            disabled={pending}
            key={code}
            lang={code}
            onClick={() =>
              start(async () => {
                await setLocale(code);
                // The server renders the page again in the new language, including <html lang>.
                router.refresh();
              })
            }
            type="button"
          >
            {LOCALE_NAMES[code]}
          </button>
        );
      })}
    </div>
  );
}
