import type { ActivityCategory, ActivityDimension } from "@sarvodaya-connect/api-contracts";

import type { MessageKey } from "@/i18n/messages/en";
import type { Translator } from "@/i18n/translate";
import {
  type ClassifiedSdg,
  type ClassifiedSector,
  dimensionColour,
  type ResolvedClassification,
  sdgColour,
  sectorColour,
  sectorNumber,
} from "@/lib/classification";
import { sdgName } from "@/lib/sdg";

import { CLASSIFICATION_GLYPHS, type GlyphName } from "./glyphs";

/*
 * The methodology's icons (Social Impact Tracking Methodology v1.1, page 2)
 * beside readable labels. A primary sector or SDG has the larger icon and
 * bold text, as in the PDF's activity mapping; secondary ones are smaller.
 * Screen readers hear "Primary" or "Secondary" before each.
 *
 * These have no hooks, so server pages and client components can both use
 * them; pass the page's translator.
 */

type Size = "sm" | "md" | "lg";
const ICON_PX: Record<Size, number> = { sm: 18, md: 24, lg: 32 };

export function dimensionLabel(t: Translator, dimension: ActivityDimension) {
  return t(`dimension.${dimension}` as MessageKey);
}

export function sectorLabel(t: Translator, code: ActivityCategory | string) {
  const number = sectorNumber(code);
  return number ? t(`sector.${number}` as MessageKey) : code;
}

export function sdgLabel(t: Translator | undefined, sdg: number) {
  if (sdg < 1 || sdg > 17) return t ? t("prog.sdgNumber", { number: sdg }) : `SDG ${sdg}`;
  return t ? t(`sdg.${sdg}` as MessageKey) : sdgName(sdg);
}

function Glyph({ name, size }: { name: GlyphName; size: number }) {
  return (
    <svg
      aria-hidden="true"
      fill="none"
      focusable="false"
      height={size}
      stroke="currentColor"
      strokeLinecap="round"
      strokeLinejoin="round"
      strokeWidth={size < 16 ? 2.3 : 1.9}
      viewBox="0 0 24 24"
      width={size}
    >
      {CLASSIFICATION_GLYPHS[name].map((d) => (
        <path d={d} key={d} />
      ))}
    </svg>
  );
}

/** The category's white icon on a circle of its colour. Decorative: always sits beside its label. */
export function ClassificationIcon({
  kind,
  code,
  size = 24,
  className = "",
}: {
  kind: "dimension" | "sector";
  code: ActivityDimension | ActivityCategory;
  size?: number;
  className?: string;
}) {
  const colour = kind === "dimension" ? dimensionColour(code as ActivityDimension) : sectorColour(code as ActivityCategory);
  const glyph = (kind === "sector" && code === "GOVERNANCE" ? "GOVERNANCE_SECTOR" : code) as GlyphName;
  return (
    <span
      aria-hidden="true"
      className={`inline-grid shrink-0 place-items-center rounded-full text-white ${className}`}
      data-category={`${kind}:${code}`}
      style={{ width: size, height: size, backgroundColor: colour }}
    >
      {glyph in CLASSIFICATION_GLYPHS ? <Glyph name={glyph} size={Math.round(size * 0.74)} /> : null}
    </span>
  );
}

/**
 * The methodology's numbered SDG badge: a square in the goal's official
 * colour. `lg` adds the small "SDG" above the number, as for a primary goal.
 */
export function SdgBadge({ sdg, size = "sm", className = "" }: { sdg: number; size?: Size | "xl"; className?: string }) {
  const px = { sm: 20, md: 28, lg: 36, xl: 56 }[size];
  return (
    <span
      aria-hidden="true"
      className={`inline-flex shrink-0 flex-col items-center justify-center rounded-[4px] font-bold leading-none text-white ${className}`}
      data-sdg={sdg}
      style={{ width: px, height: px, backgroundColor: sdgColour(sdg) }}
    >
      {(size === "lg" || size === "xl") && <span className={size === "xl" ? "text-[9px] tracking-[0.08em]" : "text-[7px] tracking-[0.06em]"}>SDG</span>}
      <span className={{ sm: "text-[10.5px]", md: "text-[13px]", lg: "text-[16px]", xl: "text-[24px]" }[size]}>{sdg}</span>
    </span>
  );
}

function RoleText({ primary, hasPrimary, t }: { primary: boolean; hasPrimary: boolean; t: Translator }) {
  if (!hasPrimary) return null;
  return <span className="sr-only">{primary ? t("cls.primary") : t("cls.secondary")}: </span>;
}

export function DimensionTag({ dimension, t, size = "md" }: { dimension: ActivityDimension; t: Translator; size?: Size }) {
  return (
    <span className="inline-flex items-center gap-2" data-testid="dimension-tag">
      <ClassificationIcon code={dimension} kind="dimension" size={ICON_PX[size]} />
      <span className={`font-semibold text-ink ${size === "sm" ? "text-[11.5px]" : "text-[12.5px]"}`}>{dimensionLabel(t, dimension)}</span>
    </span>
  );
}

export function SectorTag({
  code,
  t,
  primary = false,
  hasPrimary = false,
  size,
}: {
  code: ActivityCategory;
  t: Translator;
  primary?: boolean;
  /** Whether the list has a primary at all; only then is "Secondary" said. */
  hasPrimary?: boolean;
  size?: Size;
}) {
  const shown = size ?? (primary ? "md" : "sm");
  return (
    <span className="inline-flex items-center gap-1.5" data-primary={primary || undefined} data-testid="sector-tag">
      <ClassificationIcon code={code} kind="sector" size={ICON_PX[shown]} />
      <span className={primary ? "text-[12.5px] font-bold leading-snug text-ink" : "text-[11.5px] leading-snug text-ink-soft"}>
        <RoleText hasPrimary={hasPrimary} primary={primary} t={t} />
        {sectorLabel(t, code)}
      </span>
    </span>
  );
}

export function SdgTag({
  sdg,
  t,
  primary = false,
  hasPrimary = false,
  size,
}: {
  sdg: number;
  t?: Translator;
  primary?: boolean;
  hasPrimary?: boolean;
  size?: Size;
}) {
  const shown = size ?? (primary ? "lg" : "sm");
  return (
    <span className="inline-flex items-center gap-1.5" data-primary={primary || undefined} data-testid="sdg-tag">
      <SdgBadge sdg={sdg} size={shown} />
      <span className={primary ? "text-[12.5px] font-bold leading-snug text-ink" : "text-[11.5px] leading-snug text-ink-soft"}>
        {t && <RoleText hasPrimary={hasPrimary} primary={primary} t={t} />}
        <span className="sr-only">{t ? t("prog.sdgNumber", { number: sdg }) : `SDG ${sdg}`}: </span>
        {sdgLabel(t, sdg)}
      </span>
    </span>
  );
}

const Dash = () => <span className="text-muted">—</span>;

/** Sectors, primary first: for table cells and short summaries. */
export function SectorList({
  sectors,
  t,
  inline = false,
  fallback,
}: {
  sectors: readonly ClassifiedSector[];
  t: Translator;
  inline?: boolean;
  /** Recorded legacy sector text to show when no methodology sector code resolved. */
  fallback?: string;
}) {
  if (sectors.length === 0) return fallback ? <span className="text-[12px] text-ink-soft">{fallback}</span> : <Dash />;
  const hasPrimary = sectors.some((sector) => sector.primary);
  return (
    <ul className={`relative ${inline ? "flex flex-wrap items-center gap-x-3 gap-y-1.5" : "flex flex-col items-start gap-1.5"}`}>
      {sectors.map((sector) => (
        <li key={sector.code}>
          <SectorTag code={sector.code} hasPrimary={hasPrimary} primary={sector.primary} t={t} />
        </li>
      ))}
    </ul>
  );
}

/** UN SDGs, primary first, as the methodology's numbered badges. */
export function SdgList({ sdgs, t, inline = true }: { sdgs: readonly ClassifiedSdg[]; t?: Translator; inline?: boolean }) {
  if (sdgs.length === 0) return <Dash />;
  const hasPrimary = sdgs.some((goal) => goal.primary);
  return (
    <ul className={`relative ${inline ? "flex flex-wrap items-center gap-x-3 gap-y-1.5" : "flex flex-col items-start gap-1.5"}`}>
      {sdgs.map((goal) => (
        <li key={goal.sdg}>
          <SdgTag hasPrimary={hasPrimary} primary={goal.primary} sdg={goal.sdg} t={t} />
        </li>
      ))}
    </ul>
  );
}

function Group({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="min-w-0">
      <dt className="text-[10.5px] font-bold tracking-[0.06em] text-muted">{label}</dt>
      <dd className="mt-1.5">{children}</dd>
    </div>
  );
}

/**
 * An activity's whole classification in the methodology's columns: Dimension,
 * Primary Sector, Secondary Sectors, Primary SDG, Secondary SDGs. Without a
 * primary (Other, and SDGs chosen before the catalogue) the lists read
 * "Sectors" and "UN SDGs".
 */
export function ClassificationPanel({
  classification,
  t,
  className = "",
  stacked = false,
}: {
  classification: ResolvedClassification;
  t: Translator;
  className?: string;
  /** One group per row, for narrow columns. */
  stacked?: boolean;
}) {
  const { dimension, sectors, fallbackSector, sdgs } = classification;
  const primarySector = sectors.find((sector) => sector.primary);
  const primarySdg = sdgs.find((goal) => goal.primary);
  return (
    <dl className={`grid gap-x-6 gap-y-4 ${stacked ? "grid-cols-1" : "sm:grid-cols-2 lg:grid-cols-5"} ${className}`} data-testid="classification-panel">
      <Group label={t("cls.dimension")}>{dimension ? <DimensionTag dimension={dimension} t={t} /> : <Dash />}</Group>
      {primarySector ? (
        <>
          <Group label={t("cls.primarySector")}>
            <SectorTag code={primarySector.code} primary size="md" t={t} />
          </Group>
          <Group label={t("cls.secondarySectors")}>
            <SectorList sectors={sectors.filter((sector) => !sector.primary)} t={t} />
          </Group>
        </>
      ) : (
        <div className={stacked ? "" : "lg:col-span-2"}>
          <Group label={t("cls.sectors")}>
            <SectorList fallback={fallbackSector} inline sectors={sectors} t={t} />
          </Group>
        </div>
      )}
      {primarySdg ? (
        <>
          <Group label={t("cls.primarySdg")}>
            <SdgTag primary sdg={primarySdg.sdg} t={t} />
          </Group>
          <Group label={t("cls.secondarySdgs")}>
            <SdgList inline={false} sdgs={sdgs.filter((goal) => !goal.primary)} t={t} />
          </Group>
        </>
      ) : (
        <div className={stacked ? "" : "sm:col-span-2 lg:col-span-2"}>
          <Group label={t("cls.sdgs")}>
            <SdgList sdgs={sdgs} t={t} />
          </Group>
        </div>
      )}
    </dl>
  );
}
