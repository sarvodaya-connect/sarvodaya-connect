import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import { beforeEach, describe, expect, it, vi } from "vitest";

import { notificationDestination } from "@/lib/notification-links";

/**
 * Issue #277: opening an alert. It is always marked read; a V2 destination is
 * checked as the signed-in user first; nothing ever leads to another site.
 * Every id here is fictional.
 */

class PlatformApiError extends Error {
  constructor(
    message: string,
    readonly status: number,
  ) {
    super(message);
  }
}
const api = vi.hoisted(() => ({ platformApi: vi.fn() }));
const cache = vi.hoisted(() => ({ revalidatePath: vi.fn() }));

vi.mock("next/navigation", () => ({
  redirect: (path: string) => {
    throw Object.assign(new Error("NEXT_REDIRECT"), { path });
  },
}));
vi.mock("next/cache", () => cache);
vi.mock("@/lib/current-viewer", () => ({ getCurrentViewer: async () => ({ role: "DISTRICT_MANAGER" }) }));
vi.mock("@/lib/platform-api", () => ({ platformApi: api.platformApi, PlatformApiError }));

const { openAlert, markAllAlertsRead } = await import("./actions");

const ALERT = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa";
const SOCIETY = "22222222-2222-4222-8222-222222222222";
const INCIDENT = "33333333-3333-4333-8333-333333333333";
const ACTIVITY = "11111111-1111-4111-8111-111111111111";

function open(link: string, id = ALERT) {
  const data = new FormData();
  data.set("id", id);
  data.set("link", link);
  return openAlert(data);
}

/** Answers the read request, and the record request with [record]. */
function answer(record: () => unknown) {
  api.platformApi.mockImplementation(async (path: string) => (path.startsWith("/notifications/") ? { read: true } : record()));
}

describe("issue #277: opening an alert", () => {
  beforeEach(() => vi.clearAllMocks());

  it.each([
    [`/activities-to-approve/${ACTIVITY}`, `/activities/${ACTIVITY}`],
    [`/societies/${SOCIETY}/work-plan`, `/societies/${SOCIETY}/record`],
    [`/documents?society=${SOCIETY}`, `/societies/${SOCIETY}/record`],
    [`/emergencies/${INCIDENT}?tab=actions`, `/emergencies/incidents/${INCIDENT}`],
    [`/societies/${SOCIETY}`, `/societies/${SOCIETY}/record`],
  ])("marks it read, checks the record, then opens %s", async (link, record) => {
    answer(() => ({}));
    await expect(open(link)).rejects.toMatchObject({ path: link });
    expect(api.platformApi).toHaveBeenCalledWith(`/notifications/${ALERT}/read`, { method: "POST" });
    expect(api.platformApi).toHaveBeenCalledWith(record);
    expect(cache.revalidatePath).toHaveBeenCalledWith("/", "layout");
  });

  it.each([
    ["no longer has access (403)", 403],
    ["the record is gone (404)", 404],
  ])("when the reader %s, it is still marked read and they return to Alerts with a message", async (_label, status) => {
    answer(() => {
      throw new PlatformApiError("Refused", status);
    });
    await expect(open(`/societies/${SOCIETY}`)).rejects.toMatchObject({ path: "/notifications?unavailable=1" });
    expect(api.platformApi).toHaveBeenCalledWith(`/notifications/${ALERT}/read`, { method: "POST" });
  });

  it("leaves other trouble (the API is down) to the page itself", async () => {
    answer(() => {
      throw new PlatformApiError("Unavailable", 503);
    });
    await expect(open(`/emergencies/${INCIDENT}`)).rejects.toMatchObject({ path: `/emergencies/${INCIDENT}` });
  });

  it("still opens an internal page outside the V2 matrix, without a record check", async () => {
    answer(() => ({}));
    await expect(open("/membership/corrections")).rejects.toMatchObject({ path: "/membership/corrections" });
    expect(api.platformApi).toHaveBeenCalledTimes(1);
  });

  it.each(["https://evil.example/x", "//evil.example/x", "/\\evil.example", "javascript:alert(1)", ""])(
    "never leaves the dashboard for %j",
    async (link) => {
      answer(() => ({}));
      await expect(open(link)).rejects.toMatchObject({ path: "/notifications" });
    },
  );

  it("does not call the API with an id that is not a notification id", async () => {
    answer(() => ({}));
    await expect(open(`/societies/${SOCIETY}`, "../../accounts")).rejects.toMatchObject({ path: `/societies/${SOCIETY}` });
    expect(api.platformApi).not.toHaveBeenCalledWith(expect.stringContaining("/notifications/"), expect.anything());
  });

  it("opening still works when marking read fails", async () => {
    api.platformApi.mockImplementation(async (path: string) => {
      if (path.startsWith("/notifications/")) throw new PlatformApiError("Unavailable", 503);
      return {};
    });
    await expect(open(`/societies/${SOCIETY}`)).rejects.toMatchObject({ path: `/societies/${SOCIETY}` });
  });

  it("mark all read asks the API once and refreshes the count everywhere", async () => {
    api.platformApi.mockResolvedValue({ updated: 3 });
    await markAllAlertsRead();
    expect(api.platformApi).toHaveBeenCalledWith("/notifications/read-all", { method: "POST" });
    expect(cache.revalidatePath).toHaveBeenCalledWith("/", "layout");
  });
});

describe("issue #277: where a link opens", () => {
  it("agrees with the shared cases the phone also uses", () => {
    // Tests run from apps/dashboard.
    const file = resolve(process.cwd(), "../../packages/api-contracts/test/notification-links.json");
    const { cases } = JSON.parse(readFileSync(file, "utf8")) as { cases: { link: string | null; kind: string | null }[] };
    expect(cases.length).toBeGreaterThan(10);
    for (const item of cases) expect([item.link, notificationDestination(item.link)?.kind ?? null]).toEqual([item.link, item.kind]);
  });
});
