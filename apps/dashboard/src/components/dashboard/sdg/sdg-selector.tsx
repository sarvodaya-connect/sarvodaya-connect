"use client";

import { sdgTileLabel, sdgTitle } from "@/i18n/activities";
import { useI18n } from "@/i18n/provider";
import { formatNumber } from "@/i18n/translate";
import { sdgColour } from "@/lib/classification";
import { UN_SDGS } from "@/lib/sdg";

/**
 * V5 SP07: the 17 UN SDGs in order, 9 per row on desktop, as the Social
 * Impact Tracking Methodology's numbered badges in the official colours. A
 * chosen goal has a dark ring and a tick; every tile says its number and full
 * title and announces whether it is selected. The catalogue's primary goal is
 * marked Primary.
 */
export function SdgSelector({
  disabled = false,
  locked = [],
  name = "sdgs",
  onChange,
  primary,
  selected,
}: {
  disabled?: boolean;
  /** Issue #275: goals applied from the activity catalogue. Always chosen and cannot be removed. */
  locked?: readonly number[];
  name?: string;
  /** The goals the person chose, without the locked ones. */
  onChange: (next: number[]) => void;
  /** The catalogue's primary goal, one of the locked ones. */
  primary?: number;
  selected: number[];
}) {
  const { t } = useI18n();
  const toggle = (sdg: number) => {
    if (locked.includes(sdg)) return;
    onChange(
      selected.includes(sdg) ? selected.filter((value) => value !== sdg) : [...selected, sdg].sort((a, b) => a - b),
    );
  };
  const shown = [...new Set([...locked, ...selected])].sort((a, b) => a - b);
  return (
    <div>
      <ul aria-label={t("act.col.sdgs")} className="grid grid-cols-3 gap-x-3 gap-y-4 sm:grid-cols-5 lg:grid-cols-9">
        {UN_SDGS.map(({ number }) => {
          const isLocked = locked.includes(number);
          const isSelected = isLocked || selected.includes(number);
          return (
            <li key={number}>
              <button
                aria-label={sdgTileLabel(t, number, isSelected)}
                aria-pressed={isSelected}
                className="group flex w-full flex-col items-center gap-1.5 text-center disabled:cursor-not-allowed disabled:opacity-60"
                disabled={disabled || isLocked}
                onClick={() => toggle(number)}
                type="button"
              >
                <span
                  className={`relative block aspect-square w-full max-w-[84px] rounded-[6px] p-[3px] transition ${
                    isSelected ? "bg-[#1b2a22] shadow-[0_0_0_1px_#1b2a22]" : "bg-transparent group-hover:bg-line"
                  }`}
                >
                  <span
                    aria-hidden="true"
                    className="flex size-full flex-col items-center justify-center rounded-[3px] font-bold leading-none text-white"
                    data-sdg={number}
                    style={{ backgroundColor: sdgColour(number) }}
                  >
                    <span className="text-[9px] tracking-[0.08em] sm:text-[10px]">SDG</span>
                    <span className="text-[26px] sm:text-[30px]">{number}</span>
                  </span>
                  {isSelected && (
                    <span
                      aria-hidden
                      className="absolute -right-2 -top-2 inline-flex size-6 items-center justify-center rounded-full border-2 border-white bg-[#2f6b45] text-white"
                    >
                      <svg className="size-3.5" fill="none" stroke="currentColor" strokeWidth={3} viewBox="0 0 24 24">
                        <path d="m5 12 5 5L20 7" strokeLinecap="round" strokeLinejoin="round" />
                      </svg>
                    </span>
                  )}
                </span>
                <span className={`text-[11px] leading-tight ${isSelected ? "font-bold text-ink" : "text-ink-soft"}`}>
                  {t("act.s.tile", { number, title: sdgTitle(t, number) })}
                </span>
                {isLocked && (
                  <span className="text-[10px] font-semibold text-muted">
                    {number === primary ? `${t("cls.primary")} · ${t("act.r.fixed")}` : t("act.r.fixed")}
                  </span>
                )}
              </button>
            </li>
          );
        })}
      </ul>
      {shown.map((sdg) => (
        <input key={sdg} name={name} type="hidden" value={sdg} />
      ))}
      <div aria-live="polite" className="mt-4 rounded-lg bg-[#f4f5f1] px-3 py-2.5 text-[11px]">
        <p className="text-muted">{t("act.s.chosen", { count: formatNumber(t.locale, shown.length) })}</p>
        {shown.length === 0 ? (
          <p className="text-ink-soft">{t("act.s.none")}</p>
        ) : (
          shown.map((sdg) => (
            <p className="text-ink" key={sdg}>
              <strong>{t("prog.sdgNumber", { number: sdg })}</strong> · {sdgTitle(t, sdg)}
              {sdg === primary && <span className="text-muted"> · {t("cls.primary")}</span>}
              {!locked.includes(sdg) && locked.length > 0 && <span className="text-muted"> · {t("act.r.addedByYou")}</span>}
            </p>
          ))
        )}
      </div>
    </div>
  );
}
