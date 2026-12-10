import { describe, expect, it } from "vitest";

import { CLASSIFICATION_GLYPHS } from "@/components/dashboard/classification/glyphs";

import { ACTIVITY_CATALOGUE, SPC_CATEGORY_CODES } from "./activity-catalogue";
import { catalogueClassification, DIMENSION_COLOURS, resolveClassification, SECTOR_COLOURS, sectorCodeFromLabel, sectorNumber } from "./classification";
import { SDG_COLOURS } from "./sdg";

describe("the methodology legend (Social Impact Tracking Methodology v1.1, page 2)", () => {
  it("gives each dimension and sector the PDF's colour", () => {
    expect(DIMENSION_COLOURS).toEqual({ SOCIAL: "#2F6690", ECONOMIC: "#B86E14", GOVERNANCE: "#5B3F8F" });
    expect(SPC_CATEGORY_CODES.map((code) => [sectorNumber(code), SECTOR_COLOURS[code]])).toEqual([
      [1, "#2B6CB0"],
      [2, "#D97A1F"],
      [3, "#B0306F"],
      [4, "#2E7D4F"],
      [5, "#4C3A8C"],
      [6, "#C0392B"],
      [7, "#4A5568"],
      [8, "#B7791F"],
      [9, "#5A8F29"],
      [10, "#1F7A72"],
    ]);
  });

  it("uses the official UN colours for the 17 SDG badges", () => {
    expect(Object.keys(SDG_COLOURS)).toHaveLength(17);
    expect(SDG_COLOURS[4]).toBe("#C5192D");
    expect(SDG_COLOURS[13]).toBe("#3F7E44");
  });

  it("has an icon for every dimension and sector, with Governance's two kept apart", () => {
    for (const code of [...Object.keys(DIMENSION_COLOURS), ...SPC_CATEGORY_CODES.filter((code) => code !== "GOVERNANCE"), "GOVERNANCE_SECTOR"]) {
      expect(CLASSIFICATION_GLYPHS[code as keyof typeof CLASSIFICATION_GLYPHS]?.length, code).toBeGreaterThan(0);
    }
    expect(CLASSIFICATION_GLYPHS.GOVERNANCE).not.toEqual(CLASSIFICATION_GLYPHS.GOVERNANCE_SECTOR);
  });

  it("reads sectors recorded before the catalogue", () => {
    expect(sectorCodeFromLabel("Health and nutrition")).toBe("HEALTH_AND_NUTRITION");
    expect(sectorCodeFromLabel("ENVIRONMENT")).toBe("ENVIRONMENT");
    expect(sectorCodeFromLabel("Something else")).toBeUndefined();
  });
});

describe("primary and secondary classifications", () => {
  it("takes a catalogue activity's primary sector and SDG from its catalogue entry", () => {
    // 1.1: Housing and Infrastructure, then Health and Nutrition; SDG 6, then 3 and 11.
    expect(catalogueClassification("1.1")).toEqual({
      dimension: "SOCIAL",
      sectors: [
        { code: "HOUSING_AND_INFRASTRUCTURE", primary: true },
        { code: "HEALTH_AND_NUTRITION", primary: false },
      ],
      sdgs: [
        { sdg: 6, primary: true },
        { sdg: 3, primary: false },
        { sdg: 11, primary: false },
      ],
    });
  });

  it("puts the primary first and keeps what the SPC added, as secondary, without changing the lists", () => {
    const resolved = resolveClassification({
      catalogueRef: "1.1",
      applied: { dimension: "SOCIAL", categories: ["HOUSING_AND_INFRASTRUCTURE", "HEALTH_AND_NUTRITION"], sdgs: [6, 3, 11] },
      // As saved on approval: sorted, with the SPC's additions.
      classification: { dimensions: ["SOCIAL"], categories: ["ENVIRONMENT", "HEALTH_AND_NUTRITION", "HOUSING_AND_INFRASTRUCTURE"] },
      sdgs: [3, 6, 11, 13],
    });
    expect(resolved.sectors).toEqual([
      { code: "HOUSING_AND_INFRASTRUCTURE", primary: true },
      { code: "HEALTH_AND_NUTRITION", primary: false },
      { code: "ENVIRONMENT", primary: false },
    ]);
    expect(resolved.sdgs).toEqual([
      { sdg: 6, primary: true },
      { sdg: 3, primary: false },
      { sdg: 11, primary: false },
      { sdg: 13, primary: false },
    ]);
  });

  it("marks no primary for Other, whose sectors and SDGs the SPC chose", () => {
    const resolved = resolveClassification({
      catalogueRef: "OTHER",
      classification: { dimensions: ["ECONOMIC"], categories: ["ECONOMY", "AGRICULTURE"] },
      sdgs: [8, 2],
    });
    expect(resolved.dimension).toBe("ECONOMIC");
    expect(resolved.sectors.every((sector) => !sector.primary)).toBe(true);
    expect(resolved.sdgs).toEqual([
      { sdg: 2, primary: false },
      { sdg: 8, primary: false },
    ]);
  });

  it("treats an older activity's one recorded sector as its primary, and its SDGs as one list", () => {
    const resolved = resolveClassification({ sector: "Agriculture", dimension: "ECONOMIC", sdgs: [15, 2] });
    expect(resolved.sectors).toEqual([{ code: "AGRICULTURE", primary: true }]);
    expect(resolved.sdgs.map((goal) => goal.primary)).toEqual([false, false]);
  });

  it("keeps the legacy sector primary when SPC categories add more sectors", () => {
    const resolved = resolveClassification({
      sector: "Agriculture",
      dimension: "ECONOMIC",
      classification: { dimensions: ["ECONOMIC"], categories: ["ENVIRONMENT", "AGRICULTURE"] },
      sdgs: [2, 15],
    });
    expect(resolved.sectors).toEqual([
      { code: "AGRICULTURE", primary: true },
      { code: "ENVIRONMENT", primary: false },
    ]);
    expect(resolved.fallbackSector).toBeUndefined();
  });

  it("preserves unrecognised legacy sector text when no sector code resolves", () => {
    expect(resolveClassification({ sector: "Disaster relief", dimension: "SOCIAL" })).toEqual({
      dimension: "SOCIAL",
      sectors: [],
      fallbackSector: "Disaster relief",
      sdgs: [],
    });
    expect(resolveClassification({ sector: "10 · Environment", dimension: "SOCIAL" })).toEqual({
      dimension: "SOCIAL",
      sectors: [],
      fallbackSector: "10 · Environment",
      sdgs: [],
    });
    expect(
      resolveClassification({
        sector: "Disaster relief",
        classification: { dimensions: ["SOCIAL"], categories: ["ENVIRONMENT"] },
      }),
    ).toEqual({
      dimension: "SOCIAL",
      sectors: [{ code: "ENVIRONMENT", primary: false }],
      sdgs: [],
    });
  });

  it("agrees with the PDF's primary columns for every catalogue activity", () => {
    // Checked against pages 3–9 when this was written; the catalogue lists the primary first.
    for (const entry of ACTIVITY_CATALOGUE) {
      const resolved = catalogueClassification(entry.ref);
      expect(resolved.sectors.filter((sector) => sector.primary).map((sector) => sector.code), entry.ref).toEqual([entry.sectors[0]]);
      expect(resolved.sdgs.filter((goal) => goal.primary).map((goal) => goal.sdg), entry.ref).toEqual([entry.sdgs[0]]);
      expect(resolved.sectors).toHaveLength(entry.sectors.length);
      expect(resolved.sdgs).toHaveLength(entry.sdgs.length);
    }
    // Spot checks from the PDF: 8.1 Spiritual Development / SDG 3; 4.2 Economy / SDG 4.
    expect(catalogueClassification("8.1").sectors[0]).toEqual({ code: "SPIRITUAL_DEVELOPMENT", primary: true });
    expect(catalogueClassification("8.1").sdgs[0]).toEqual({ sdg: 3, primary: true });
    expect(catalogueClassification("4.2").sdgs[0]).toEqual({ sdg: 4, primary: true });
  });
});
