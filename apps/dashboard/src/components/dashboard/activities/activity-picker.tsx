"use client";

import { useEffect, useId, useMemo, useState } from "react";

import {
  ACTIVITY_CATALOGUE,
  type CatalogueActivity,
  OTHER_ACTIVITY_REF,
  programmeArea,
} from "@/lib/activity-catalogue";

import { useI18n } from "@/i18n/provider";
import { catalogueClassification } from "@/lib/classification";

import { DimensionTag, SdgList, SectorList } from "../classification/classification";

const field =
  "mt-1 w-full rounded-input border border-line bg-surface px-3 py-2 text-[12px] font-normal text-ink outline-none focus:border-brand-leaf focus:ring-2 focus:ring-brand-mint-ring";

/** Lower case without accents or punctuation, for matching what people type. */
const fold = (text: string) =>
  text
    .toLowerCase()
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    // "Children's" matches "childrens" and "children".
    .replace(/['\u2019]/g, "")
    .replace(/[^a-z0-9.\s]/g, " ");

/**
 * Issue #275: catalogue entries matching the query by name, reference or
 * programme area. Every word must match somewhere.
 */
export function matchCatalogue(query: string): CatalogueActivity[] {
  const words = fold(query).split(/\s+/).filter(Boolean);
  if (!words.length) return [...ACTIVITY_CATALOGUE];
  return ACTIVITY_CATALOGUE.filter((entry) => {
    const area = programmeArea(entry.area)?.name ?? "";
    const haystack = fold(`${entry.ref} ${entry.name} ${area}`);
    return words.every((word) =>
      /^[\d.]+$/.test(word)
        ? entry.ref.startsWith(word) || haystack.includes(` ${word}`)
        : haystack.includes(word),
    );
  });
}

export type PickedActivity =
  { kind: "catalogue"; entry: CatalogueActivity } | { kind: "other" };

/**
 * Issue #275: one searchable Activity Name field. Typing filters the
 * catalogue; choosing an entry or Other sets the hidden `catalogueRef`.
 * Follows the ARIA combobox pattern: arrow keys move, Enter chooses, Escape
 * closes.
 */
export function ActivityPicker({
  labelId,
  onChange,
  value,
  invalid = false,
}: {
  /** The id of the visible "Activity Name" label. */
  labelId: string;
  onChange: (next: PickedActivity | undefined) => void;
  value?: PickedActivity;
  invalid?: boolean;
}) {
  const { t } = useI18n();
  const id = useId();
  const listId = `${id}-list`;
  const [query, setQuery] = useState(
    value?.kind === "catalogue" ? `${value.entry.ref} ${value.entry.name}` : "",
  );
  const [open, setOpen] = useState(false);
  const [active, setActive] = useState(0);
  const matches = useMemo(
    () => matchCatalogue(open ? query : ""),
    [open, query],
  );
  // The catalogue entries, then Other, always last.
  const options: PickedActivity[] = [
    ...matches.map((entry) => ({ kind: "catalogue" as const, entry })),
    { kind: "other" },
  ];
  const optionId = (index: number) => `${id}-option-${index}`;
  // Never past the options shown now: the list shrinks as the query changes.
  const current = Math.min(active, options.length - 1);

  // The highlighted option stays in view as the arrow keys move it (the
  // browser does not scroll to an aria-activedescendant target itself).
  useEffect(() => {
    if (!open) return;
    document
      .getElementById(optionId(current))
      ?.scrollIntoView?.({ block: "nearest" });
    // optionId only depends on the stable id.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [open, current]);

  function openList() {
    setActive(0);
    setOpen(true);
  }

  function choose(option: PickedActivity) {
    onChange(option);
    setActive(0);
    setQuery(
      option.kind === "catalogue"
        ? `${option.entry.ref} ${option.entry.name}`
        : t("act.f.other"),
    );
    setOpen(false);
  }

  function onKeyDown(event: React.KeyboardEvent<HTMLInputElement>) {
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault();
      if (!open) openList();
      const step = event.key === "ArrowDown" ? 1 : -1;
      setActive((open ? current + step + options.length : 0) % options.length);
    } else if (event.key === "Enter" && open) {
      event.preventDefault();
      const option = options[current];
      if (option) choose(option);
    } else if (event.key === "Escape") {
      setOpen(false);
    }
  }

  return (
    <div className="relative">
      <input
        aria-activedescendant={open ? optionId(current) : undefined}
        aria-autocomplete="list"
        aria-controls={listId}
        aria-describedby={`${id}-hint`}
        aria-expanded={open}
        aria-invalid={invalid || undefined}
        aria-labelledby={labelId}
        aria-required="true"
        autoComplete="off"
        className={field}
        id={id}
        onBlur={() => setOpen(false)}
        onChange={(event) => {
          setQuery(event.target.value);
          setActive(0);
          setOpen(true);
          if (value) onChange(undefined);
        }}
        onFocus={openList}
        onKeyDown={onKeyDown}
        placeholder={t("act.f.searchPlaceholder")}
        role="combobox"
        value={query}
      />
      <input
        name="catalogueRef"
        type="hidden"
        value={
          value
            ? value.kind === "other"
              ? OTHER_ACTIVITY_REF
              : value.entry.ref
            : ""
        }
      />
      <span
        className="mt-1 block text-[11px] font-normal text-muted"
        id={`${id}-hint`}
      >
        {t("act.f.searchHint")}
      </span>
      {open && (
        <ul
          aria-label={t("act.f.activity")}
          className="absolute z-30 mt-1 max-h-72 w-full overflow-auto rounded-lg border border-line bg-surface py-1 shadow-lg"
          id={listId}
          role="listbox"
        >
          {matches.length === 0 && (
            <li
              className="px-3 py-2 text-[12px] text-ink-soft"
              role="presentation"
            >
              {t("act.f.noMatch", { query: query.trim() })}
            </li>
          )}
          {options.map((option, index) => {
            const selected =
              value?.kind === option.kind &&
              (option.kind === "other" ||
                (value.kind === "catalogue" &&
                  value.entry.ref === option.entry.ref));
            return (
              <li
                aria-selected={selected}
                className={`cursor-pointer px-3 py-2 text-[12px] ${index === current ? "bg-brand-mint" : ""} ${option.kind === "other" ? "border-t border-line-soft font-semibold" : ""}`}
                id={optionId(index)}
                key={option.kind === "other" ? "other" : option.entry.ref}
                // Choose on mouse down, before the input's blur closes the list.
                onMouseDown={(event) => {
                  event.preventDefault();
                  choose(option);
                }}
                onMouseEnter={() => setActive(index)}
                role="option"
              >
                {option.kind === "other" ? (
                  t("act.f.other")
                ) : (
                  <>
                    <span className="mr-2 font-semibold text-brand-forest">
                      {option.entry.ref}
                    </span>
                    <span className="text-ink">{option.entry.name}</span>
                    <span className="block text-[10.5px] text-muted">
                      {programmeArea(option.entry.area)?.name}
                    </span>
                  </>
                )}
              </li>
            );
          })}
        </ul>
      )}
    </div>
  );
}

/** What a catalogue entry applies, shown read-only to the Society Officer. */
export function AppliedSummary({ entry }: { entry: CatalogueActivity }) {
  const { t } = useI18n();
  const area = programmeArea(entry.area);
  const classification = catalogueClassification(entry.ref);
  return (
    <div
      className="mt-2 rounded-lg border border-line bg-surface-muted px-3 py-2 text-[11.5px] text-ink-soft"
      role="status"
    >
      <p className="font-semibold text-ink">{t("act.f.appliedTitle")}</p>
      {area && (
        <p>{t("act.f.area", { number: area.number, name: area.name })}</p>
      )}
      <div className="mt-1.5 flex flex-wrap items-start gap-x-5 gap-y-2">
        <DimensionTag dimension={entry.dimension} size="sm" t={t} />
        <SectorList inline sectors={classification.sectors} t={t} />
        <SdgList sdgs={classification.sdgs} t={t} />
      </div>
      <p className="mt-1 text-muted">{t("act.f.appliedNote")}</p>
    </div>
  );
}
