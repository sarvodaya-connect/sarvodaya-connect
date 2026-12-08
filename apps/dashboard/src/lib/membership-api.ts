import "server-only";

import type { MembershipCorrectionQueue } from "@sarvodaya-connect/api-contracts";

import { asSpc } from "./activities-api";
import { platformApi } from "./platform-api";

/** Issue #273 (V6 M06mrv): the SPC's waiting and recently decided membership corrections. */
export function getMembershipCorrections(): Promise<MembershipCorrectionQueue> {
  return platformApi("/membership/corrections", asSpc());
}
