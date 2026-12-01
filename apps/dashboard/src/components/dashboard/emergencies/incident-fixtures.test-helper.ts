import type { EmergencyIncidentSummary, EmergencyTotals } from "@sarvodaya-connect/api-contracts";

/** Fictional incident data shared by the disaster response tests. */
export const now = new Date("2026-10-26T03:30:00Z"); // 9:00 a.m. in Sri Lanka
export const society = (id: string, name: string) => ({ id, name, code: `S-${id}`, districtName: "Kurunegala" });

export const incident: EmergencyIncidentSummary = {
  id: "inc-1",
  reference: "INC-2026-09",
  title: "Floods — North Western",
  type: "FLOOD",
  status: "ACTIVE",
  description: "",
  message: "",
  areaDistricts: [
    { id: "d1", name: "Kurunegala" },
    { id: "d2", name: "Puttalam" },
  ],
  reportingSociety: society("s1", "Pahala Kosgama SSS"),
  openedBy: { name: "N. Wijesinghe", role: "SOCIETY_OFFICER" },
  startedAt: "2026-10-25T00:40:00Z",
  openedAt: "2026-10-25T00:40:00Z",
  assessmentsDueAt: "2026-10-27T12:30:00Z",
  closedAt: null,
  closedBy: null,
  societiesInArea: 151,
  assessed: 96,
};

export const totals: EmergencyTotals = {
  societiesInArea: 151,
  assessed: 96,
  notAssessed: 55,
  affected: 38,
  critical: 4,
  families: 1240,
  people: 4610,
  housesFully: 36,
  housesPartly: 412,
  actions: 23,
  actionsDelivered: 9,
  byDistrict: [],
  needs: [],
};
