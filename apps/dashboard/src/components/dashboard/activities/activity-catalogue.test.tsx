import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { describe, expect, it, vi } from "vitest";

import { ActivityForm } from "./activity-form";
import { ActivityReview } from "./activity-review";

/**
 * Issue #275: the activity list on the desktop. Every society and person
 * here is fictional.
 */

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
      "Other: Not in the List",
    ]);
    await userEvent.click(options[0]!);
    expect(picker).toHaveValue(
      "10.1 Organising Tree-Planting And Reforestation Campaigns",
    );
    const applied = screen.getByRole("status");
    expect(applied).toHaveTextContent(
      "Programme Area 10 · Environmental Conservation",
    );
    // The methodology's icons, primary first: 10.1 is Social, Environment, SDG 15 then 13.
    expect(within(applied).getByTestId("dimension-tag")).toHaveTextContent("Social");
    expect(within(applied).getAllByTestId("sector-tag").map((tag) => tag.textContent)).toEqual(["Primary: Environment"]);
    expect(within(applied).getAllByTestId("sdg-tag").map((tag) => tag.textContent)).toEqual([
      "SDG15Primary: SDG 15: Life on Land",
      "13Secondary: SDG 13: Climate Action",
    ]);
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
      screen.getByRole("option", { name: "Other: Not in the List" }),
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
    result: { error?: string; reload?: boolean } = {},
  ) => {
    const approve = vi.fn().mockResolvedValue(result);
    render(
      <ActivityReview
        actions={{ approve, sendBack: vi.fn().mockResolvedValue({}) }}
        details={<p>Details</p>}
        heading={<h1>Fictional activity</h1>}
        officerName="Fictional Officer"
        review={review}
      />,
    );
    return approve;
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
    expect(screen.queryByRole("radio")).not.toBeInTheDocument();
    const environment = screen.getByRole("button", { name: /^Environment/ });
    expect(environment).toBeDisabled();
    expect(environment).toHaveAttribute("aria-pressed", "true");
    expect(
      screen.getByRole("button", { name: "SDG 15: Life on Land, selected" }),
    ).toBeDisabled();
    expect(
      screen.getByRole("button", { name: "SDG 13: Climate Action, selected" }),
    ).toBeDisabled();
    // The methodology's icons, with 10.1's primary sector and SDG marked.
    expect(environment).toHaveTextContent("EnvironmentPrimary · Fixed");
    expect(
      environment.querySelector('[data-category="sector:ENVIRONMENT"]'),
    ).toHaveStyle({ backgroundColor: "#1F7A72" });
    expect(screen.getByText("Social").closest("p")).toHaveTextContent(
      "SocialFixed",
    );
    expect(
      screen.getByRole("button", { name: "SDG 15: Life on Land, selected" }),
    ).toHaveTextContent("Primary · Fixed");
    expect(
      screen.getByRole("button", { name: "SDG 13: Climate Action, selected" }),
    ).not.toHaveTextContent("Primary");
    await userEvent.click(
      screen.getByRole("button", { name: "Community Education" }),
    );
    await userEvent.click(
      screen.getByRole("button", { name: "SDG 4: Quality Education" }),
    );
    expect(screen.getAllByText(/Added by You/)).toHaveLength(2);
    await userEvent.click(
      screen.getByRole("button", { name: /Approve with 3 SDGs/ }),
    );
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
    await userEvent.click(
      screen.getByRole("button", { name: /Approve with 1 SDG/ }),
    );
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
    }, { error: "Reload the activity before approving.", reload: true });
    const submit = screen.getByRole("button", { name: /Approve with 1 SDG/ });
    await userEvent.click(submit);
    expect(approve).toHaveBeenCalledOnce();
    expect(screen.getByRole("alert")).toHaveTextContent("Reload the activity");
    expect(screen.getByRole("button", { name: "Try Again" })).toBeEnabled();
    expect(submit).toBeDisabled();
  });

  it("Other: the SPC chooses one dimension and at least one sector and SDG", async () => {
    const approve = renderReview({ kind: "other" });
    expect(
      screen.getByText(/isn’t in the activity list, so nothing was applied/),
    ).toBeInTheDocument();
    for (const radio of screen.getAllByRole("radio")) expect(radio).toBeRequired();
    await userEvent.click(screen.getByRole("button", { name: "Approve" }));
    expect(screen.getByRole("alert")).toHaveTextContent(
      "Choose one dimension.",
    );
    await userEvent.click(screen.getByRole("radio", { name: "Economic" }));
    await userEvent.click(screen.getByRole("button", { name: "Approve" }));
    expect(screen.getByRole("alert")).toHaveTextContent(
      "Choose at least one sector.",
    );
    await userEvent.click(screen.getByRole("button", { name: "Economy" }));
    await userEvent.click(screen.getByRole("button", { name: "Approve" }));
    expect(screen.getByRole("alert")).toHaveTextContent(
      "Choose at least one UN SDG to approve.",
    );
    await userEvent.click(
      screen.getByRole("button", {
        name: "SDG 8: Decent Work and Economic Growth",
      }),
    );
    await userEvent.click(
      screen.getByRole("button", { name: /Approve with 1 SDG/ }),
    );
    expect(approve).toHaveBeenCalledWith({
      dimensions: ["ECONOMIC"],
      categories: ["ECONOMY"],
      sdgs: [8],
    });
  });
});
