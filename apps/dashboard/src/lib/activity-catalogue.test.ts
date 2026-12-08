import { describe, expect, it } from "vitest";

import { ACTIVITY_CATEGORIES } from "../../../../packages/api-contracts/src/activities";

import * as shared from "../../../../packages/api-contracts/src/activity-catalogue";
import { matchCatalogue } from "@/components/dashboard/activities/activity-picker";

import * as local from "./activity-catalogue";

describe("issue #275: the activity catalogue on the dashboard", () => {
  it("uses the shared catalogue, and its sector codes match the contract's", () => {
    expect(local.ACTIVITY_CATALOGUE).toBe(shared.ACTIVITY_CATALOGUE);
    expect(local.ACTIVITY_CATALOGUE).toHaveLength(51);
    expect(local.SPC_CATEGORY_CODES).toEqual(ACTIVITY_CATEGORIES);
  });

  it("finds activities by name, reference and programme area", () => {
    expect(matchCatalogue("tree").map((a) => a.ref)).toEqual(["10.1"]);
    expect(matchCatalogue("10.1").map((a) => a.ref)).toEqual(["10.1"]);
    expect(matchCatalogue("women").map((a) => a.ref)).toEqual([
      "7.1",
      "7.2",
      "7.3",
      "7.4",
    ]);
    expect(matchCatalogue("disaster management").map((a) => a.ref)).toEqual([
      "11.1",
      "11.2",
      "11.3",
      "11.4",
    ]);
    expect(matchCatalogue("childrens groups").map((a) => a.ref)).toEqual([
      "6.1",
    ]);
    expect(matchCatalogue("")).toHaveLength(51);
    expect(matchCatalogue("nothing like this")).toEqual([]);
  });
});
