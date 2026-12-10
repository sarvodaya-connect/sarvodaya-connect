import type { Translator } from "@/i18n/translate";

import { SdgList, SdgTag } from "../classification/classification";

/**
 * A UN SDG as the methodology's numbered badge in the official colour, with
 * its full title. With `t` the title is in the reader's language; screens
 * still in English (phase 5 of issue #108) leave it out.
 */
export function SdgChip({ sdg, t }: { sdg: number; t?: Translator }) {
  return (
    // `relative` keeps the screen-reader text inside a table's scroll area,
    // so it cannot widen the page on a phone.
    <span className="relative inline-flex">
      <SdgTag sdg={sdg} t={t} />
    </span>
  );
}

/** Goals without a primary, in the order given. Use SdgList with a resolved classification to show the primary. */
export function SdgChips({ sdgs, t }: { sdgs: number[]; t?: Translator }) {
  return <SdgList sdgs={sdgs.map((sdg) => ({ sdg, primary: false }))} t={t} />;
}
