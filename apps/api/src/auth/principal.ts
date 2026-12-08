/** Mirrors USER_ROLES in packages/api-contracts. */
export const USER_ROLES = [
  'SOCIETY_OFFICER',
  'DISTRICT_MANAGER',
  'DEPUTY_DISTRICT_MANAGER',
  'PROGRAMME_COORDINATOR',
  'HQ_ADMIN',
] as const;

export type UserRole = (typeof USER_ROLES)[number];

/** The signed-in user making a request, with the societies and districts they cover. */
export interface Principal {
  id: string;
  displayName: string;
  roles: UserRole[];
  districtIds: string[];
  societyIds: string[];
  delegatedDistrictAccess?: {
    /** V5 PR 7: the grant, so opening a district society can be recorded against it. */
    grantId?: string;
    districtId: string;
    startsAt?: string;
    expiresAt: string;
    grantedByName?: string;
  }[];
  /**
   * Issue #271: Society Officers only. When first-sign-in society setup was
   * finished, or null while it is still to do. Informational: never used to
   * decide access.
   */
  societySetupCompletedAt?: string | null;
}

export function hasRole(principal: Principal, role: UserRole): boolean {
  return principal.roles.includes(role);
}

/** Delegation is read-only and valid only until its server-provided expiry. */
export function readableDistrictIds(
  principal: Principal,
  now = new Date(),
): string[] {
  const districts = principal.roles.includes('DISTRICT_MANAGER')
    ? principal.districtIds
    : principal.roles.includes('DEPUTY_DISTRICT_MANAGER')
      ? (principal.delegatedDistrictAccess ?? [])
          .filter(
            (grant) =>
              (!grant.startsAt ||
                Date.parse(grant.startsAt) <= now.getTime()) &&
              Date.parse(grant.expiresAt) > now.getTime(),
          )
          .map((grant) => grant.districtId)
      : [];
  return [...new Set(districts)];
}
