import { render, screen } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

const { platformApi, getRegistrarTotals } = vi.hoisted(() => ({ platformApi: vi.fn(), getRegistrarTotals: vi.fn() }));

vi.mock("next/link", () => ({
  default: ({ children, href, ...props }: { children: React.ReactNode; href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));
vi.mock("@/lib/current-viewer", () => ({ getCurrentViewer: async () => ({ role: "DISTRICT_MANAGER" }) }));
vi.mock("@/lib/activities-api", () => ({ getRegistrarTotals }));
vi.mock("@/lib/platform-api", () => ({ isDemoMode: () => false, platformApi }));
vi.mock("@/i18n/server", async () => {
  const { en } = await import("@/i18n/messages/en");
  const { createTranslator } = await import("@/i18n/translate");
  return { getT: async () => createTranslator(en, "en") };
});

import DocumentsPage from "./page";

const SOCIETY = "22222222-2222-4222-8222-222222222222";
const props = (search: Record<string, string> = {}) => ({ params: Promise.resolve({}), searchParams: Promise.resolve(search) }) as never;

/** Issue #277: a document alert links to `/documents?society=:id`. Every id is fictional. */
describe("D11 Documents opened from an alert", () => {
  beforeEach(() => {
    platformApi.mockReset().mockResolvedValue({ data: [], meta: { totalItems: 45, totalPages: 3 } });
    getRegistrarTotals.mockReset().mockResolvedValue({
      financialYear: { label: "2025/26" },
      documentCounts: [],
      activeSocieties: 0,
      allFour: 0,
      byType: [],
    });
  });

  it("asks the API for that society's documents, and keeps the society on the next pages", async () => {
    render(await DocumentsPage(props({ society: SOCIETY, page: "2" })));
    expect(platformApi).toHaveBeenCalledWith(`/documents?page=2&pageSize=20&societyId=${SOCIETY}`);
    expect(screen.getByRole("status")).toHaveTextContent("Showing the documents of one society.");
    expect(screen.getByRole("link", { name: "Show All Documents" })).toHaveAttribute("href", "/documents");
    for (const link of screen.getAllByRole("link").filter((a) => /page=/.test(a.getAttribute("href") ?? ""))) {
      expect(link.getAttribute("href")).toContain(`society=${SOCIETY}`);
    }
  });

  it("ignores a society value that is not an id, and shows everything without one", async () => {
    render(await DocumentsPage(props({ society: "../../accounts" })));
    expect(platformApi).toHaveBeenCalledWith("/documents?page=1&pageSize=20");
    expect(screen.queryByText("Showing the documents of one society.")).not.toBeInTheDocument();
  });
});
