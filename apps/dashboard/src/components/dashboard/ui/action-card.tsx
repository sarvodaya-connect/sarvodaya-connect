import Link from "next/link";
import type { CSSProperties, ReactNode } from "react";

import { Icon, type IconName } from "../icon";

/**
 * The SPC's colour accents, from the Society Officer's phone Home
 * (OfficerColours and AppColors in apps/mobile), so an action reads the same
 * on both.
 */
export const ACTION_COLOURS = {
  leaf: "#26744B",
  members: "#2C64A8",
  economy: "#B35C00",
  workPlan: "#6A47B0",
  business: "#00796B",
  danger: "#B3322B",
} as const;

export type ActionColour = keyof typeof ACTION_COLOURS;

/** A soft tint of the accent on white, for card backgrounds. */
export const tint = (colour: string, percent = 9) => `color-mix(in srgb, ${colour} ${percent}%, white)`;

/**
 * A large action tile as on the Society Officer's Home: a familiar icon in a
 * white circle, a short label, a soft tint of its colour. The main action is
 * filled. `badge` is a small count beside the label (decorative; the figure
 * itself is on the page).
 */
export function ActionCard({
  href,
  icon,
  label,
  colour,
  primary = false,
  badge,
  detail,
}: {
  href: string;
  icon: IconName;
  label: string;
  colour: ActionColour;
  primary?: boolean;
  badge?: ReactNode;
  detail?: string;
}) {
  const accent = ACTION_COLOURS[colour];
  const style: CSSProperties = primary
    ? { backgroundColor: accent, borderColor: accent, color: "#fff" }
    : { backgroundColor: tint(accent), borderColor: `color-mix(in srgb, ${accent} 35%, white)` };
  return (
    <Link
      className="group flex h-full min-h-[104px] flex-col items-center justify-center gap-2 rounded-[14px] border px-3 py-3.5 text-center transition-[transform,box-shadow] duration-150 hover:-translate-y-0.5 hover:shadow-[0_10px_24px_-14px_rgb(28_42_33/0.45)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-brand-leaf focus-visible:ring-offset-2 motion-reduce:transition-none motion-reduce:hover:translate-y-0"
      data-action-colour={colour}
      href={href}
      style={style}
    >
      <span
        aria-hidden="true"
        className="relative grid size-10 place-items-center rounded-full"
        style={{ backgroundColor: primary ? "rgb(255 255 255 / 0.18)" : "#fff", color: primary ? "#fff" : accent }}
      >
        <Icon className="size-5" name={icon} strokeWidth={2} />
        {badge !== undefined && (
          <span
            className="absolute -right-2.5 -top-1.5 min-w-5 rounded-full border-2 px-1 text-[10.5px] font-bold leading-4"
            style={primary ? { backgroundColor: "#fff", borderColor: accent, color: accent } : { backgroundColor: accent, borderColor: "#fff", color: "#fff" }}
          >
            {badge}
          </span>
        )}
      </span>
      <span className={`text-[12.5px] font-bold leading-tight ${primary ? "text-white" : "text-ink"}`}>{label}</span>
      {detail && (
        <span className={`text-[11px] leading-tight ${primary ? "text-white/85" : "text-ink-soft"}`}>
          <span className="sr-only">, </span>
          {detail}
        </span>
      )}
    </Link>
  );
}

/** A white section with a heading, holding action cards, as "Manage Your Society" on the phone. */
export function ActionSection({ id, title, label, children }: { id: string; title: string; label?: string; children: ReactNode }) {
  return (
    <nav aria-label={label} aria-labelledby={label ? undefined : id} className="rounded-2xl border border-line bg-surface p-4 shadow-[0_1px_2px_rgb(28_42_33/0.05)]">
      <h2 className="text-[15px] font-bold text-ink" id={id}>
        {title}
      </h2>
      <ul className="mt-3 grid grid-cols-2 gap-2.5 sm:grid-cols-3 lg:grid-cols-4 xl:grid-cols-7">{children}</ul>
    </nav>
  );
}
