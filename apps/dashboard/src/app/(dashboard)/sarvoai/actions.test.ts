import { beforeEach, describe, expect, it, vi } from "vitest";

const { getCurrentViewer, isDemoMode, platformApi } = vi.hoisted(() => ({
  getCurrentViewer: vi.fn(),
  isDemoMode: vi.fn(),
  platformApi: vi.fn(),
}));

vi.mock("@/lib/current-viewer", () => ({ getCurrentViewer }));
vi.mock("@/lib/platform-api", () => ({
  getCurrentViewer,
  isDemoMode,
  platformApi,
  PlatformApiError: class PlatformApiError extends Error {
    constructor(
      public status: number,
      message: string,
    ) {
      super(message);
    }
  },
}));

import { askSarvoAi } from "./actions";

describe("askSarvoAi action", () => {
  beforeEach(() => {
    getCurrentViewer.mockReset().mockResolvedValue({ id: "hq-1" });
    isDemoMode.mockReset().mockReturnValue(false);
    platformApi.mockReset().mockResolvedValue({
      kind: "ANSWER",
      summary: "Done.",
      options: [],
      details: { recordsUsed: [] },
      dataAsOf: "2026-11-03T04:35:00.000Z",
    });
  });

  it("passes the selected reply language to POST /assistant/questions", async () => {
    const result = await askSarvoAi(
      "Kurunegala societies profit?",
      [{ role: "user", text: "Earlier" }],
      "si",
    );

    expect(result.ok).toBe(true);
    expect(platformApi).toHaveBeenCalledWith("/assistant/questions", {
      method: "POST",
      body: JSON.stringify({
        question: "Kurunegala societies profit?",
        history: [{ role: "user", text: "Earlier" }],
        language: "si",
      }),
    });
  });

  it("omits language when older callers do not pass one", async () => {
    const result = await askSarvoAi("Average profit in Kurunegala?");

    expect(result.ok).toBe(true);
    expect(platformApi).toHaveBeenCalledWith("/assistant/questions", {
      method: "POST",
      body: JSON.stringify({
        question: "Average profit in Kurunegala?",
        history: [],
      }),
    });
  });
});
