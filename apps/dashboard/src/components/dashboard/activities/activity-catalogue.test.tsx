import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";

import { ActivityForm } from "./activity-form";
import { ActivityReview, type ApproveResult } from "./activity-review";

/**
 * Issue #275: the activity list on the desktop. Every society and person
 * here is fictional.
 */

vi.mock("next/navigation", () => ({ useRouter: () => ({ refresh: vi.fn() }) }));
vi.mock("next/link", () => ({
  default: ({
    children,
    href,
    ...props
  }: {
    children: React.ReactNode;
    href: string;
  }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

const renderForm = () => {
  let sent: FormData | undefined;
  const action = vi.fn(async (_previous: unknown, form: FormData) => {
    sent = form;
    return {};
  });
  const view = render(
    <ActivityForm
      action={action}
      societyId="s1"
      spcName="Fictional SPC"
      years={[2026]}
    />,
  );
  return { action, sent: () => sent, ...view };
};

const fillRequired = async () => {
  await userEvent.type(screen.getByLabelText(/Allocated Cost/), "5000");
};

describe("issue #275: choosing the activity", () => {
  it("finds an activity by typing, applies its classification and makes the description optional", async () => {
    const { action, sent } = renderForm();
    const picker = screen.getByRole("combobox", { name: /Activity Name/ });
    await userEvent.type(picker, "tree");
    const list = screen.getByRole("listbox");
    const options = within(list).getAllByRole("option");
    // The matching entry, then Other.
    expect(options.map((o) => o.textContent)).toEqual([
      expect.stringContaining(
        "10.1Organising Tree-Planting And Reforestation Campaigns",
      ),
      "Other: not in the list",
    ]);
    await userEvent.click(options[0]!);
    expect(picker).toHaveValue(
      "10.1 Organising Tree-Planting And Reforestation Campaigns",
    );
    const applied = screen.getByRole("status");
    expect(applied).toHaveTextContent(
      "Programme area 10 · Environmental Conservation",
    );
    expect(applied).toHaveTextContent("Social · Environment · SDG 13 and 15");
    expect(screen.getByLabelText("Description (Optional)")).not.toBeRequired();
    expect(screen.queryByLabelText(/Activity Title/)).not.toBeInTheDocument();
    await fillRequired();
    await userEvent.click(screen.getByRole("button", { name: "Send to SPC" }));
    expect(action).toHaveBeenCalledTimes(1);
    expect(sent()?.get("catalogueRef")).toBe("10.1");
    expect(sent()?.has("sector")).toBe(false);
    expect(sent()?.has("dimension")).toBe(false);
  });

  it("chooses with the keyboard", async () => {
    renderForm();
    const picker = screen.getByRole("combobox", { name: /Activity Name/ });
    await userEvent.type(picker, "women");
    await userEvent.keyboard("{ArrowDown}{Enter}");
    expect(picker).toHaveValue(
      "7.2 Promoting Women's Participation In Community Decision-Making",
    );
  });

  it("starts the highlight again when reopened, so Enter always chooses a shown option", async () => {
    renderForm();
    const picker = screen.getByRole("combobox", { name: /Activity Name/ });
    await userEvent.type(picker, "women");
    await userEvent.keyboard("{ArrowDown}{ArrowDown}{ArrowDown}{Enter}");
    expect(picker).toHaveValue("7.4 Conducting Skills Development And Awareness Programmes For Women");
    // Reopened, the list shows the chosen entry and Other.
    await userEvent.tab({ shift: true });
    await userEvent.click(picker);
    expect(picker.getAttribute("aria-activedescendant")).toBe(screen.getAllByRole("option")[0]!.id);
    await userEvent.keyboard("{Enter}");
    expect(picker).toHaveValue("7.4 Conducting Skills Development And Awareness Programmes For Women");
  });

  it("keeps the highlighted option in view while the arrow keys move it", async () => {
    const scroll = vi.fn();
    Element.prototype.scrollIntoView = scroll;
    renderForm();
    await userEvent.click(screen.getByRole("combobox", { name: /Activity Name/ }));
    scroll.mockClear();
    await userEvent.keyboard("{ArrowDown}{ArrowDown}");
    expect(scroll).toHaveBeenLastCalledWith({ block: "nearest" });
    expect(scroll.mock.contexts.at(-1)).toHaveTextContent("2.1");
  });

  it("Other needs a title and a description of at least 10 characters", async () => {
    const { action, sent } = renderForm();
    await userEvent.type(
      screen.getByRole("combobox", { name: /Activity Name/ }),
      "zzz",
    );
    expect(
      screen.getByText(
        "No activity in the list matches “zzz”. Choose Other to describe it.",
      ),
    ).toBeInTheDocument();
    await userEvent.click(
      screen.getByRole("option", { name: "Other: not in the list" }),
    );
    expect(
      screen.getByText(
        "The SPC classifies an activity that isn’t in the list when they approve it.",
      ),
    ).toBeInTheDocument();
    const title = screen.getByLabelText(/Activity Title/);
    const description = screen.getByLabelText(/^Description/);
    expect(title).toBeRequired();
    expect(description).toBeRequired();
    expect(description).toHaveAttribute("minLength", "10");
    await userEvent.type(title, "Fictional pond survey");
    await userEvent.type(description, "Fictional survey of the village pond.");
    await fillRequired();
    await userEvent.click(screen.getByRole("button", { name: "Send to SPC" }));
    expect(action).toHaveBeenCalledTimes(1);
    expect(sent()?.get("catalogueRef")).toBe("OTHER");
    expect(sent()?.get("name")).toBe("Fictional pond survey");
  });

  it("says to choose an activity and sends nothing until one is chosen", async () => {
    const { action } = renderForm();
    await fillRequired();
    await userEvent.click(screen.getByRole("button", { name: "Send to SPC" }));
    expect(screen.getByRole("alert")).toHaveTextContent(
      "Choose an activity from the list, or choose Other.",
    );
    expect(action).not.toHaveBeenCalled();
  });
});

describe("issue #275: the SPC's review", () => {
  const renderReview = (
    review: Parameters<typeof ActivityReview>[0]["review"],
    result: ApproveResult = {},
  ) => {
    const approve = vi.fn().mockResolvedValue(result);
    render(
      <ActivityReview
        actions={{ approve, sendBack: vi.fn().mockResolvedValue({}) }}
        activityName="Fictional activity"
        details={<p>Details</p>}
        heading={<h1>Fictional activity</h1>}
        officerName="Fictional Officer"
        review={review}
      />,
    );
    return approve;
  };

  /** Opens the check-and-approve dialog (SP07r). */
  const review = async () => {
    await userEvent.click(screen.getByRole("button", { name: "Review and Approve" }));
    return screen.getByRole("dialog", { name: "Approve Fictional activity?" });
  };

  it("keeps the applied classification fixed and adds the SPC's sectors and SDGs", async () => {
    const approve = renderReview({
      kind: "catalogue",
      ref: "10.1",
      applied: {
        dimension: "SOCIAL",
        categories: ["ENVIRONMENT"],
        sdgs: [15, 13],
      },
    });
    expect(
      screen.getByText(/Applied automatically from activity 10.1/),
    ).toBeInTheDocument();
    // The dimension is shown, not offered as a choice.
    expect(screen.queryByRole("radio")).not.toBeInTheDocument();
    expect(screen.queryByRole("group", { name: /Sarvodaya Dimensions/ })).not.toBeInTheDocument();
    const environment = screen.getByRole("checkbox", { name: /^Environment/ });
    expect(environment).toBeDisabled();
    expect(environment).toBeChecked();
    expect(
      screen.getByRole("button", { name: "SDG 15: Life on Land, selected" }),
    ).toBeDisabled();
    expect(
      screen.getByRole("button", { name: "SDG 13: Climate Action, selected" }),
    ).toBeDisabled();
    await userEvent.click(
      screen.getByRole("checkbox", { name: "Community Education" }),
    );
    await userEvent.click(
      screen.getByRole("button", { name: "SDG 4: Quality Education" }),
    );
    expect(screen.getAllByText(/Added by you/)).toHaveLength(2);
    // The dialog shows what the approval saves: the applied part and the additions.
    const dialog = await review();
    expect(within(dialog).getAllByRole("listitem").map((item) => item.textContent)).toEqual([
      "Social",
      "Community Education",
      "Environment",
    ]);
    for (const goal of ["SDG 4: Quality Education", "SDG 13: Climate Action", "SDG 15: Life on Land"]) {
      expect(dialog).toHaveTextContent(goal);
    }
    await userEvent.click(within(dialog).getByRole("button", { name: "Approve Activity" }));
    // Only the additions are sent; the API keeps the applied part.
    expect(approve).toHaveBeenCalledWith({
      categories: ["COMMUNITY_EDUCATION"],
      sdgs: [4],
    });
  });

  it("approves a catalogue activity with nothing added", async () => {
    const approve = renderReview({
      kind: "catalogue",
      ref: "2.1",
      applied: {
        dimension: "SOCIAL",
        categories: ["HEALTH_AND_NUTRITION"],
        sdgs: [3],
      },
    });
    const dialog = await review();
    await userEvent.click(within(dialog).getByRole("button", { name: "Approve Activity" }));
    expect(approve).toHaveBeenCalledWith({ categories: [], sdgs: [] });
  });

  it("requires reloading the activity after an approval conflict", async () => {
    const approve = renderReview({
      kind: "catalogue",
      ref: "2.1",
      applied: {
        dimension: "SOCIAL",
        categories: ["HEALTH_AND_NUTRITION"],
        sdgs: [3],
      },
    }, { kind: "stale", error: "Reload the activity before approving." });
    const dialog = await review();
    await userEvent.click(within(dialog).getByRole("button", { name: "Approve Activity" }));
    expect(approve).toHaveBeenCalledOnce();
    expect(within(dialog).getByRole("alert")).toHaveTextContent("nothing was approved");
    expect(within(dialog).getByRole("button", { name: "Reload Activity" })).toBeEnabled();
    expect(within(dialog).queryByRole("button", { name: /Approve Activity|Try Again/ })).not.toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Review and Approve" })).toBeDisabled();
  });

  it("Other: the SPC chooses one dimension and at least one sector and SDG", async () => {
    const approve = renderReview({ kind: "other" });
    expect(
      screen.getByText(/isn’t in the activity list, so nothing was applied/),
    ).toBeInTheDocument();
    const radios = screen.getAllByRole("radio");
    expect(radios).toHaveLength(3);
    for (const radio of radios) expect(radio).toBeRequired();
    await userEvent.click(screen.getByRole("button", { name: "Review and Approve" }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(await screen.findByText("Choose one dimension.", { selector: "#dimensions-error" })).toBeInTheDocument();
    expect(screen.getByText("Choose at least one Sarvodaya category.")).toBeInTheDocument();
    expect(screen.getByText("Choose at least one UN SDG to approve.")).toBeInTheDocument();
    // Only one dimension can be chosen: the second choice replaces the first.
    await userEvent.click(screen.getByRole("radio", { name: "Social" }));
    await userEvent.click(screen.getByRole("radio", { name: "Economic" }));
    expect(screen.getByRole("radio", { name: "Social" })).not.toBeChecked();
    await userEvent.click(screen.getByRole("checkbox", { name: "Economy" }));
    await userEvent.click(
      screen.getByRole("button", {
        name: "SDG 8: Decent Work and Economic Growth",
      }),
    );
    const dialog = await review();
    await userEvent.click(within(dialog).getByRole("button", { name: "Approve Activity" }));
    expect(approve).toHaveBeenCalledWith({
      dimensions: ["ECONOMIC"],
      categories: ["ECONOMY"],
      sdgs: [8],
    });
  });
});
