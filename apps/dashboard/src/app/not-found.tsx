import Link from "next/link";

import { Brand } from "@/components/dashboard/brand";
import { EmptyState, primaryButtonClass } from "@/components/dashboard/data-states";
import { getT } from "@/i18n/server";

export default async function NotFound() {
  const t = await getT();
  return (
    <main className="flex min-h-screen flex-col items-center justify-center bg-[#f4f5ef] px-6 py-12">
      <Brand />
      <section className="mt-8 w-full max-w-lg rounded-xl border border-[#dfe5dc] bg-white shadow-[0_8px_26px_rgba(24,56,35,0.04)]">
        <EmptyState
          action={
            <Link className={primaryButtonClass} href="/dashboard">
              {t("notFound.home")}
            </Link>
          }
          description={t("notFound.body")}
          icon="search"
          title={t("notFound.title")}
        />
      </section>
    </main>
  );
}
