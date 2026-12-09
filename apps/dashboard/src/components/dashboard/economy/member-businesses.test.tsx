import { render, screen, within } from "@testing-library/react";
import { describe, expect, it } from "vitest";

import type { MemberBusiness } from "@sarvodaya-connect/api-contracts";

import { ENGLISH } from "@/i18n/english";

import { MemberBusinesses } from "./member-businesses";

/** Issue #274 on the dashboard (read only). Every name and NIC is fictional. */
const business: MemberBusiness = {
  id: "mb-1",
  societyId: "soc-1",
  name: "Hema’s sweets",
  member: { name: "H. Fictional", nicMasked: "••••567V" },
  industry: "FOOD_PROCESSING",
  otherIndustry: null,
  products: ["SNACK_PACKETS", "OTHER"],
  otherProduct: "Kokis",
  description: "Sells at the Sunday fair.",
  status: "SEASONAL",
  closedAt: null,
  version: 2,
  createdBy: { name: "Fictional Officer", role: "SOCIETY_OFFICER" },
  updatedBy: null,
  createdAt: "2026-12-01T04:00:00Z",
  updatedAt: "2026-12-02T04:00:00Z",
};

describe("member businesses on the society record", () => {
  it("lists each business with its member, a masked NIC, industry, products and status", () => {
    render(<MemberBusinesses businesses={[business]} t={ENGLISH} />);
    const card = screen.getByTestId("member-business-mb-1");
    expect(within(card).getByRole("heading", { name: "Hema’s sweets" })).toBeInTheDocument();
    expect(within(card).getByText("H. Fictional · NIC ••••567V")).toBeInTheDocument();
    expect(within(card).getByText("Food Processing")).toBeInTheDocument();
    expect(within(card).getByText("Snack Packets, Kokis")).toBeInTheDocument();
    expect(within(card).getByText("Seasonal")).toBeInTheDocument();
    expect(within(card).getByText(/Updated .* by Fictional Officer/)).toBeInTheDocument();
    expect(screen.getByText("Information only: no sales, stock or accounts are kept.")).toBeInTheDocument();
  });

  it("names Other industries as the officer typed them", () => {
    render(<MemberBusinesses businesses={[{ ...business, industry: "OTHER", otherIndustry: "Bee keeping and honey", products: [] }]} t={ENGLISH} />);
    expect(screen.getByText("Bee keeping and honey")).toBeInTheDocument();
    expect(screen.getByText("No products or items chosen")).toBeInTheDocument();
  });

  it("shows an empty state", () => {
    render(<MemberBusinesses businesses={[]} t={ENGLISH} />);
    expect(screen.getByRole("heading", { name: "Member Businesses" })).toBeInTheDocument();
    expect(screen.getByText("No Member Businesses Yet")).toBeInTheDocument();
  });
});
