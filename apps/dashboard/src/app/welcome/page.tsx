import type { Metadata } from "next";

import { getT } from "@/i18n/server";
import { getDesktopViewer } from "@/lib/current-viewer";

import { SignInWelcome } from "./sign-in-welcome";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return { title: t("meta.welcome"), robots: { index: false, follow: false } };
}

/** Successful sign-in enters here; normal dashboard navigation skips the tribute. */
export default async function WelcomePage() {
  // Validate the current account on the server before rendering, for every desktop role.
  await getDesktopViewer();
  return <SignInWelcome />;
}
