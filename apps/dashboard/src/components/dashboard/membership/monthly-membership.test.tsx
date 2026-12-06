import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import { beforeAll, describe, expect, it, vi } from "vitest";

import type { MembershipCorrectionQueue, MembershipCorrectionQueueItem, MembershipFigures } from "@sarvodaya-connect/api-contracts";

import { CorrectionQueueView, monthLabel, verifiedDecision } from "./correction-queue";
import { CorrectionReview } from "./correction-review";
import { ENGLISH } from "@/i18n/english";

beforeAll(() => {
  HTMLDialogElement.prototype.showModal ??= function (this: HTMLDialogElement) {
    this.setAttribute("open", "");
  };
  HTMLDialogElement.prototype.close ??= function (this: HTMLDialogElement) {
    this.removeAttribute("open");
  };
});

/** Issue #273 (V6 M06mrv) on the dashboard. Every society, person and figure is fictional. */

const figures = (m18: number, f18: number, mU: number, fU: number): MembershipFigures => ({
  male18Plus: m18,
  female18Plus: f18,
  maleUnder18: mU,
  femaleUnder18: fU,
  total: m18 + f18 + mU + fU,
  male: m18 + mU,
  female: f18 + fU,
  adults: m18 + f18,
  under18: mU + fU,
});

const submission = {
  id: "sub-1",
  month: "2026-11",
  original: figures(40, 52, 18, 20),
  current: figures(40, 52, 18, 20),
  corrected: false,
  submittedBy: { name: "Fictional Officer", role: "SOCIETY_OFFICER" },
  submittedAt: "2026-11-03T04:00:00Z",
  pendingCorrectionId: "c1",
  corrections: [],
};

const waiting: MembershipCorrectionQueueItem = {
  id: "c1",
  status: "PENDING",
  figures: figures(39, 51, 18, 20),
  reason: "Two members were counted twice",
  requestedBy: { name: "Fictional Officer", role: "SOCIETY_OFFICER" },
  requestedAt: "2026-12-04T04:00:00Z",
  reviewedBy: null,
  reviewedAt: null,
  reviewComment: null,
  society: { id: "soc-1", name: "Fictional Village Society" },
  submission,
};

const queue: MembershipCorrectionQueue = {
  waiting: [waiting],
  decidedRecently: [
    {
      ...waiting,
      id: "c0",
      status: "REJECTED",
      figures: figures(1, 1, 1, 1),
      reviewedBy: { name: "Fictional SPC", role: "PROGRAMME_COORDINATOR" },
      reviewedAt: "2026-12-01T04:00:00Z",
      reviewComment: "These do not match the register",
      society: { id: "soc-2", name: "Fictional Hill Society" },
    },
  ],
};

describe("membership corrections for the SPC (M06mrv)", () => {
  it("shows the reason, the figures now and as proposed, and the change", () => {
    render(<CorrectionQueueView queue={queue} review={() => <button type="button">Review</button>} />);
    const card = screen.getByRole("article", { name: "Fictional Village Society · November 2026" });
    expect(within(card).getByText("“Two members were counted twice”")).toBeInTheDocument();
    expect(within(card).getByText("Requested by Fictional Officer on 4 Dec 2026")).toBeInTheDocument();
    expect(within(card).getByText("Fictional Officer asks to change the November count")).toBeInTheDocument();
    const male = within(card).getByRole("row", { name: /Male, 18 and over/ });
    expect(within(male).getAllByRole("cell").map((cell) => cell.textContent)).toEqual(["40", "39"]);
    // Changed rows are highlighted; unchanged ones are not.
    expect(male).toHaveAttribute("data-changed", "true");
    expect(within(card).getByRole("row", { name: /Male, under 18/ })).not.toHaveAttribute("data-changed");
    const total = within(card).getByRole("row", { name: /^Total/ });
    expect(within(total).getAllByRole("cell").map((cell) => cell.textContent)).toEqual(["130", "128"]);
    expect(within(card).getByText(/Declining keeps 130/)).toBeInTheDocument();
    // The chart is labelled and every bar has its number.
    expect(within(card).getByRole("figure", { name: "Members by age and gender" })).toHaveTextContent("Female, 18 and over51");
    expect(screen.getByText(/Executive Committee seats are counted separately/)).toBeInTheDocument();
  });

  it("lists recent decisions with the reason given and a persistent heading label", () => {
    render(<CorrectionQueueView queue={queue} review={() => null} />);
    const table = screen.getByRole("table", { name: "DECIDED RECENTLY" });
    const row = within(table).getByRole("row", { name: /Fictional Hill Society/ });
    expect(row).toHaveTextContent("Declined · 1 Dec 2026 · “These do not match the register”");
    expect(document.getElementById("corrections-decided")).toHaveTextContent("DECIDED RECENTLY");
  });

  it("says so when nothing is waiting", () => {
    render(<CorrectionQueueView queue={{ waiting: [], decidedRecently: [] }} review={() => null} />);
    expect(screen.getByText("Nothing to review")).toBeInTheDocument();
    expect(screen.getByText("No corrections decided yet.")).toBeInTheDocument();
    expect(document.getElementById("corrections-decided")).toHaveTextContent("DECIDED RECENTLY");
  });

  it("confirms a decision only when the saved queue agrees with it", () => {
    const approvedItem: MembershipCorrectionQueueItem = {
      ...waiting,
      id: "c-approved",
      status: "APPROVED",
      reviewedBy: { name: "Fictional SPC", role: "PROGRAMME_COORDINATOR" },
      reviewedAt: "2026-12-05T04:00:00Z",
    };
    const afterApproval: MembershipCorrectionQueue = {
      waiting: [],
      decidedRecently: [approvedItem, ...queue.decidedRecently],
    };
    expect(verifiedDecision(afterApproval, "c-approved", undefined)).toEqual({ id: "c-approved", kind: "approved" });
    expect(verifiedDecision(queue, "c1", undefined)).toBeUndefined();
    expect(verifiedDecision(queue, "c0", undefined)).toBeUndefined();
    expect(verifiedDecision(queue, undefined, "c0")).toEqual({ id: "c0", kind: "rejected" });

    const { rerender } = render(
      <CorrectionQueueView decided={{ id: "c1", kind: "approved" }} queue={queue} review={() => null} />,
    );
    expect(screen.queryByRole("status")).not.toBeInTheDocument();

    rerender(<CorrectionQueueView decided={{ id: "c-approved", kind: "approved" }} queue={afterApproval} review={() => null} />);
    expect(screen.getByRole("status")).toHaveTextContent(/Correction approved/);
  });

  it("names the month in the reader's language", () => {
    expect(monthLabel(ENGLISH, "2026-12")).toBe("December 2026");
  });
});

describe("the SPC's decision", () => {
  it("approves with one click, and both buttons wait while it saves", async () => {
    let finish: (value: undefined) => void = () => {};
    const approve = vi.fn(() => new Promise<undefined>((resolve) => (finish = resolve)));
    render(<CorrectionReview approve={approve} label="Fictional Village Society, 2026-11" reject={vi.fn()} />);
    await userEvent.click(screen.getByRole("button", { name: /Approve correction/ }));
    expect(approve).toHaveBeenCalledTimes(1);
    expect(screen.getByRole("button", { name: /Approving/ })).toBeDisabled();
    expect(screen.getByRole("button", { name: /Decline/ })).toBeDisabled();
    finish(undefined);
  });

  it("needs a reason to decline, then sends it", async () => {
    const reject = vi.fn(async () => undefined);
    render(<CorrectionReview approve={vi.fn()} label="Fictional Village Society, 2026-11" reject={reject} />);
    await userEvent.click(screen.getByRole("button", { name: /^Decline/ }));
    const dialog = screen.getByRole("dialog", { name: "Decline this correction?" });
    expect(dialog.tagName).toBe("DIALOG");
    await userEvent.click(within(dialog).getByRole("button", { name: "Decline" }));
    expect(within(dialog).getByRole("alert")).toHaveTextContent("Say why the correction is declined");
    expect(reject).not.toHaveBeenCalled();
    await userEvent.type(within(dialog).getByRole("textbox", { name: "Tell the Society Officer why" }), "Does not match the register");
    await userEvent.click(within(dialog).getByRole("button", { name: "Decline" }));
    expect(reject).toHaveBeenCalledWith("Does not match the register");
  });

  it("keeps focus inside the rejection dialog and restores it on Escape", async () => {
    const approve = vi.fn(async () => undefined);
    render(<CorrectionReview approve={approve} label="Fictional Village Society, 2026-11" reject={vi.fn()} />);
    const rejectTrigger = screen.getByRole("button", { name: /^Decline/ });
    rejectTrigger.focus();
    await userEvent.keyboard("{Enter}");
    const dialog = screen.getByRole("dialog", { name: "Decline this correction?" });
    const textarea = within(dialog).getByRole("textbox", { name: "Tell the Society Officer why" });
    const cancelButton = within(dialog).getByRole("button", { name: "Cancel" });
    const submitReject = within(dialog).getByRole("button", { name: "Decline" });
    expect(textarea).toHaveFocus();

    await userEvent.tab();
    expect(cancelButton).toHaveFocus();
    await userEvent.tab();
    expect(submitReject).toHaveFocus();
    await userEvent.tab();
    expect(textarea).toHaveFocus();
    expect(approve).not.toHaveBeenCalled();

    await userEvent.keyboard("{Escape}");
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(rejectTrigger).toHaveFocus();
  });

  it("shows the API's answer when the decision is refused", async () => {
    const approve = vi.fn(async () => ({ error: "This correction was already reviewed" }));
    render(<CorrectionReview approve={approve} label="x" reject={vi.fn()} />);
    await userEvent.click(screen.getByRole("button", { name: /Approve correction/ }));
    expect(await screen.findByRole("alert")).toHaveTextContent("This correction was already reviewed");
    expect(screen.getByRole("button", { name: /Approve correction/ })).toBeEnabled();
  });
});
