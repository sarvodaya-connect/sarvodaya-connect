import { ForbiddenException } from '@nestjs/common';

import { hasRole, type Principal } from '../auth/principal.js';

/**
 * Issue #273 rules, checked on the server for every request (the flags sent
 * to the apps only decide which buttons to show):
 *
 * - Only the society's own Society Officer submits the monthly membership
 *   and asks for a correction.
 * - Only the SPC assigned to the society reviews a correction.
 * - Everyone who can see the society can read the submissions.
 */
export function canSubmitMembership(
  principal: Principal,
  society: { id: string },
) {
  return (
    hasRole(principal, 'SOCIETY_OFFICER') &&
    principal.societyIds.includes(society.id)
  );
}

export function canReviewMembership(
  principal: Principal,
  society: { id: string },
) {
  return (
    hasRole(principal, 'PROGRAMME_COORDINATOR') &&
    principal.societyIds.includes(society.id)
  );
}

export function assertCanSubmitMembership(
  principal: Principal,
  society: { id: string },
) {
  if (!canSubmitMembership(principal, society)) {
    throw new ForbiddenException(
      "Only the society's Society Officer can submit membership or ask for a correction",
    );
  }
}

export function assertCanReviewMembership(
  principal: Principal,
  society: { id: string },
) {
  if (!canReviewMembership(principal, society)) {
    throw new ForbiddenException(
      "Only the society's SPC can review a membership correction",
    );
  }
}
