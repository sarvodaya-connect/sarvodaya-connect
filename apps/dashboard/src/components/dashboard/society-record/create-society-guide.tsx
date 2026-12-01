"use client";

import { useSyncExternalStore } from "react";

import { useI18n } from "@/i18n/provider";

import { Icon } from "../icon";

const KEY = "sc_guide_create_societies_v1";

// Dismissals this session, so Got It works even where storage is blocked.
const dismissed = new Set<string>();

const read = (viewerId: string) => {
  if (dismissed.has(viewerId)) return true;
  try {
    return window.localStorage.getItem(`${KEY}:${viewerId}`) === "seen";
  } catch {
    // Storage can be blocked; the guide then simply shows.
    return false;
  }
};

const listeners = new Set<() => void>();
const subscribe = (listener: () => void) => {
  listeners.add(listener);
  return () => listeners.delete(listener);
};

/**
 * Issue #272: first-use guidance on creating and assigning societies, for HQ
 * and District Managers. Dismissed once per person on this browser; it is a
 * convenience only, so a cleared browser shows it again.
 */
export function CreateSocietyGuide({ viewerId, district }: { viewerId: string; district?: string }) {
  const { t } = useI18n();
  // Hidden while rendering on the server, so it never flashes for someone
  // who has already dismissed it.
  const seen = useSyncExternalStore(subscribe, () => read(viewerId), () => true);
  if (seen) return null;
  return (
    <section
      aria-labelledby="create-society-guide"
      className="flex flex-wrap items-start gap-3 rounded-xl border border-[var(--banner-edit-line)] bg-[var(--banner-edit-bg)] px-4 py-3 text-[12.5px] text-[var(--banner-edit-text)]"
    >
      <Icon className="mt-0.5 size-4 shrink-0" name="personAdd" strokeWidth={2} />
      <div className="min-w-[220px] flex-1">
        <h2 className="font-bold" id="create-society-guide">{t("guide.create.title")}</h2>
        <p className="mt-0.5">{district ? t("guide.create.bodyDm", { district }) : t("guide.create.bodyHq")}</p>
      </div>
      <button
        className="rounded-button border border-current px-3 py-1.5 text-[12px] font-semibold"
        onClick={() => {
          dismissed.add(viewerId);
          try {
            window.localStorage.setItem(`${KEY}:${viewerId}`, "seen");
          } catch {
            // Without storage it hides until the page is opened again.
          }
          listeners.forEach((listener) => listener());
        }}
        type="button"
      >
        {t("guide.dismiss")}
      </button>
    </section>
  );
}
