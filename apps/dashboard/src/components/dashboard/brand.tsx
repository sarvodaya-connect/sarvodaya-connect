"use client";

import Image from "next/image";

import { useI18n } from "@/i18n/provider";

type BrandProps = {
  compact?: boolean;
  inverse?: boolean;
  masthead?: boolean;
  sidebar?: boolean;
};

/** The logo, with the brand name (never translated) and a tagline in the chosen language. */
export function Brand({ compact = false, inverse = false, masthead = false, sidebar = false }: BrandProps) {
  const { t } = useI18n();
  const logoSrc = inverse
    ? "/brand/sarvodaya-connect-logo-white.png"
    : "/brand/sarvodaya-connect-logo.jpg";
  return (
    <div className={sidebar ? "flex w-full justify-center" : "flex items-center gap-3"}>
      <span className={`relative block shrink-0 overflow-hidden rounded-md ${inverse ? "bg-transparent" : "bg-white"} ${sidebar ? "h-[72px] w-full max-w-[190px]" : masthead ? "h-14 w-[148px] md:h-[68px] md:w-[178px]" : "h-11 w-[116px]"}`}>
        <Image
          alt="Sarvodaya Connect"
          className={inverse ? "object-contain" : "object-cover"}
          fill
          priority
          sizes={sidebar ? "208px" : masthead ? "178px" : "116px"}
          src={logoSrc}
        />
      </span>
      {!compact && !sidebar && (
        <span className="leading-tight">
          <strong
            className={`block text-sm font-semibold ${inverse ? "text-white" : "text-[#173b2a]"}`}
          >
            Sarvodaya Connect
          </strong>
          <span
            className={`text-[11px] ${inverse ? "text-[#c9ddcd]" : "text-[#6d7c72]"}`}
          >
            {t("brand.tagline")}
          </span>
        </span>
      )}
    </div>
  );
}
