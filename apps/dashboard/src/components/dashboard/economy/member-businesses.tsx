import type { MemberBusiness } from "@sarvodaya-connect/api-contracts";

import { EmptyState } from "@/components/dashboard/data-states";
import { Eyebrow } from "@/components/dashboard/national/parts";
import { Pill } from "@/components/dashboard/ui/pill";
import type { Translator } from "@/i18n/translate";
import { BUSINESS_STATUS_TONE, industryLabel, productLabel, statusLabel, whenLabel } from "@/lib/economy-format";
import surface from "@/components/dashboard/ui/surface.module.css";

/**
 * Issue #274 copy, in English for now. Sinhala and Tamil follow in #108;
 * industry, product and status names already come from the catalogs.
 */
export const MEMBER_BUSINESS_COPY = {
  title: "Member Businesses",
  intro: "Businesses run by individual members, kept apart from the society’s own businesses. The Society Officer adds them on the phone.",
  emptyTitle: "No Member Businesses Yet",
  emptyBody: "Businesses run by individual members show here once the Society Officer adds them.",
  nic: (masked: string) => `NIC ${masked}`,
  noProducts: "No products or items chosen",
  infoOnly: "Information only: no sales, stock or accounts are kept.",
  updated: (when: string, name: string) => `Updated ${when} by ${name}`,
} as const;

const C = MEMBER_BUSINESS_COPY;

function MemberBusinessCard({ business, t }: { business: MemberBusiness; t: Translator }) {
  const updater = business.updatedBy ?? business.createdBy;
  const products = business.products.map((code) => productLabel(code, t, code === "OTHER" ? business.otherProduct : null));
  return (
    <li className={`flex h-full flex-col ${surface.card} p-4`} data-testid={`member-business-${business.id}`}>
      <div className="flex flex-wrap items-start justify-between gap-2">
        <div className="min-w-0">
          <Eyebrow>{industryLabel(business.industry, t, business.otherIndustry)}</Eyebrow>
          <h4 className="text-[15px] font-bold text-ink">{business.name}</h4>
        </div>
        <Pill tone={BUSINESS_STATUS_TONE[business.status]}>{statusLabel(business.status, t)}</Pill>
      </div>
      {/* Only the masked NIC is shown; the full NIC needs the recorded reveal. */}
      <p className="mt-1 text-[12px] text-ink-soft">
        {business.member.name} · {C.nic(business.member.nicMasked)}
      </p>
      <p className="mt-1 text-[12px] text-ink">{products.length ? products.join(", ") : C.noProducts}</p>
      {business.description && <p className="mt-1 text-[12px] text-ink-soft">{business.description}</p>}
      <p className="mt-auto pt-3 text-[10.5px] text-muted">{C.updated(whenLabel(business.updatedAt, t), updater.name)}</p>
    </li>
  );
}

/** Issue #274 (V6 M06pm, read only on the dashboard). */
export function MemberBusinesses({ businesses, t }: { businesses: MemberBusiness[]; t: Translator }) {
  return (
    <section aria-labelledby="economy-member-businesses">
      <h3 className="text-[14px] font-bold text-ink" id="economy-member-businesses">{C.title}</h3>
      <p className="text-[11.5px] text-ink-soft">{C.intro}</p>
      {businesses.length === 0 ? (
        <div className={`mt-2 ${surface.card}`}>
          <EmptyState description={C.emptyBody} title={C.emptyTitle} />
        </div>
      ) : (
        <ul className="mt-2 grid auto-rows-fr gap-3 md:grid-cols-2 xl:grid-cols-3">
          {businesses.map((business) => (
            <MemberBusinessCard business={business} key={business.id} t={t} />
          ))}
        </ul>
      )}
      <p className="mt-2 text-[10.5px] text-muted">{C.infoOnly}</p>
    </section>
  );
}
