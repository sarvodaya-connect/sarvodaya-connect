import { render, screen } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeEach, describe, expect, it, vi } from "vitest";

import type { SocietyCreationOptions, SocietyRecord, StaffOptions } from "@sarvodaya-connect/api-contracts";

import { canAssignStaff, canCreateSocieties } from "@/lib/access";

import { AssignStaffPanel } from "./assign-staff-panel";
import { CreateSocietyForm } from "./create-society-form";
import { CreateSocietyGuide } from "./create-society-guide";

/**
 * Issue #272: District Managers create and assign societies in their own
 * district. Every society, district and person here is fictional.
 */

vi.mock("next/link", () => ({
  default: ({ children, href, ...props }: { children: React.ReactNode; href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

const dmOptions: SocietyCreationOptions = {
  districts: [{ id: "kg", nameEn: "Kurunegala", code: "KG", coordinators: 2 }],
  canSetGrade: false,
  startingGrade: "C",
};

const viewer = (role: string, districtIds: "ALL" | string[] = []) => ({ role, districtIds }) as Parameters<typeof canAssignStaff>[0];

describe("who may create and assign", () => {
  it("lets HQ and District Managers create, and nobody else", () => {
    expect(canCreateSocieties({ role: "HQ_ADMIN" })).toBe(true);
    expect(canCreateSocieties({ role: "DISTRICT_MANAGER" })).toBe(true);
    for (const role of ["DEPUTY_DISTRICT_MANAGER", "PROGRAMME_COORDINATOR", "SYSTEM_ADMIN"] as const)
      expect(canCreateSocieties({ role })).toBe(false);
  });

  it("lets a District Manager assign staff in their own district only", () => {
    expect(canAssignStaff(viewer("HQ_ADMIN", "ALL"), "kg")).toBe(true);
    expect(canAssignStaff(viewer("DISTRICT_MANAGER", ["kg"]), "kg")).toBe(true);
    expect(canAssignStaff(viewer("DISTRICT_MANAGER", ["kg"]), "colombo")).toBe(false);
    expect(canAssignStaff(viewer("DEPUTY_DISTRICT_MANAGER", ["kg"]), "kg")).toBe(false);
  });
});

describe("V6 DM07: a District Manager creates a society", () => {
  beforeEach(() => vi.clearAllMocks());

  it("fixes the district, offers no grade and sends neither a choice nor a grade", async () => {
    const user = userEvent.setup();
    let sent: FormData | undefined;
    const action = vi.fn(async (_previous: unknown, form: FormData) => {
      sent = form;
      return {};
    });
    render(<CreateSocietyForm action={action} backHref="/my-societies" options={dmOptions} />);

    // The district is shown, not chosen.
    expect(screen.queryByRole("combobox", { name: /^District/ })).not.toBeInTheDocument();
    expect(screen.getByDisplayValue("Kurunegala")).toHaveAttribute("readonly");
    expect(screen.getByText("You create societies in your own district.")).toBeInTheDocument();
    // No grade choice: it starts at C for HQ to confirm.
    expect(screen.queryByRole("combobox", { name: /Starting Grade/ })).not.toBeInTheDocument();
    expect(screen.getByText("Grade C · Needs Strengthening")).toBeInTheDocument();
    expect(screen.getByText("New societies start at grade C. HQ confirms or changes the grade.")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "Cancel" })).toHaveAttribute("href", "/my-societies");

    await user.type(screen.getByLabelText(/Society Name/), "Fictional Wellawa Society");
    await user.type(screen.getByLabelText(/^S Number/), "S-777002");
    await user.type(screen.getByLabelText(/^DS Division/), "Fictional DS");
    await user.type(screen.getByLabelText(/^Address/), "Fictional Road");
    await user.type(screen.getByLabelText(/^Number of Members/), "80");
    await user.click(screen.getByRole("button", { name: "Save and Assign Staff" }));

    expect(action).toHaveBeenCalledTimes(1);
    expect(sent?.get("districtId")).toBe("kg");
    expect(sent?.has("grade")).toBe(false);
  });

  it("keeps HQ's form as it was: any district and a grade", () => {
    render(
      <CreateSocietyForm
        action={vi.fn(async () => ({}))}
        options={{ ...dmOptions, canSetGrade: true, districts: [...dmOptions.districts, { id: "cmb", nameEn: "Colombo", code: "CB", coordinators: 0 }] }}
      />,
    );
    expect(screen.getByRole("combobox", { name: /^District/ })).toBeInTheDocument();
    expect(screen.getByRole("combobox", { name: /Starting Grade/ })).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "Cancel" })).toHaveAttribute("href", "/societies");
  });
});

describe("assigning staff as a District Manager", () => {
  const record = { id: "s1", nameEn: "Fictional Society", societyCode: "S-1", district: { id: "kg", nameEn: "Kurunegala" } } as unknown as SocietyRecord;
  const options: StaffOptions = { districtManagers: [], deputies: [], coordinators: [], officers: [] };

  it("asks HQ to create a missing account instead of linking to HQ's accounts page", () => {
    render(<AssignStaffPanel action={vi.fn(async () => ({}))} canCreateAccounts={false} options={options} record={record} />);
    expect(screen.getByText(/Ask HQ to create the account, then come back\./)).toBeInTheDocument();
    expect(screen.queryByRole("link", { name: "Create an Account" })).not.toBeInTheDocument();
  });

  it("still links HQ to the accounts page", () => {
    render(<AssignStaffPanel action={vi.fn(async () => ({}))} options={options} record={record} />);
    expect(screen.getByRole("link", { name: "Create an Account" })).toHaveAttribute("href", "/accounts");
  });
});

describe("first-use guidance", () => {
  it("still hides after Got It when the browser blocks storage", async () => {
    const user = userEvent.setup();
    const blocked = () => {
      throw new Error("blocked");
    };
    const get = vi.spyOn(Storage.prototype, "getItem").mockImplementation(blocked);
    const set = vi.spyOn(Storage.prototype, "setItem").mockImplementation(blocked);
    render(<CreateSocietyGuide viewerId="blocked-1" />);
    await user.click(screen.getByRole("button", { name: "Got It" }));
    expect(screen.queryByRole("heading", { name: "New: Create and Assign Societies" })).not.toBeInTheDocument();
    get.mockRestore();
    set.mockRestore();
  });

  beforeEach(() => window.localStorage.clear());

  it("explains the steps once, then stays dismissed for that person", async () => {
    const user = userEvent.setup();
    const { unmount } = render(<CreateSocietyGuide district="Kurunegala" viewerId="dm-1" />);
    expect(screen.getByRole("heading", { name: "New: Create and Assign Societies" })).toBeInTheDocument();
    expect(screen.getByText(/You can now create societies in Kurunegala\./)).toBeInTheDocument();
    await user.click(screen.getByRole("button", { name: "Got It" }));
    expect(screen.queryByRole("heading", { name: "New: Create and Assign Societies" })).not.toBeInTheDocument();
    unmount();

    render(<CreateSocietyGuide district="Kurunegala" viewerId="dm-1" />);
    expect(screen.queryByRole("heading", { name: "New: Create and Assign Societies" })).not.toBeInTheDocument();
    // Someone else on the same browser still sees it.
    render(<CreateSocietyGuide viewerId="hq-1" />);
    expect(screen.getByText(/District Managers can now create societies in their own district too\./)).toBeInTheDocument();
  });
});
