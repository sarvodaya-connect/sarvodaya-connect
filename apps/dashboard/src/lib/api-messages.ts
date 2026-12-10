import type { ApiErrorCode } from "@sarvodaya-connect/api-contracts";

import { ENGLISH } from "@/i18n/english";
import type { MessageKey } from "@/i18n/messages/en";
import type { Translator } from "@/i18n/translate";

import { apiText } from "./api-text";

/**
 * Issue #108: the API writes its error messages in English. Each one the API
 * sends today is listed here with its translation. A message not listed falls
 * back to a translation of the error's structured code, so a new API message
 * never shows English in Sinhala or Tamil. See docs/localization.md.
 */
const KNOWN_MESSAGES: Record<string, MessageKey> = {
  "A DM is assigned to a district": "api.m.dmDistrict",
  "Access grant not found": "api.m.grantNotFound",
  "Account not found": "api.m.accountNotFound",
  "Activity not found": "api.m.activityNotFound",
  "Already decided": "api.m.alreadyDecided",
  "Assessment not found": "api.m.assessmentNotFound",
  "Business not found": "api.m.businessNotFound",
  "Choose a society in the incident area": "api.m.societyInArea",
  "Choose active societies to help": "api.m.activeHelpers",
  "Choose an account with the right role": "api.m.rightRole",
  "Choose an active DDM in your district": "api.m.activeDdm",
  "Choose at least one Sarvodaya sector": "api.m.oneSector",
  "Choose at least one UN SDG to approve": "api.m.oneSdg",
  "Choose districts from the list": "api.m.districtsFromList",
  "Choose each helping society once": "api.m.helperOnce",
  "Choose the starting grade": "api.m.startingGrade",
  "Choose what kind of help you offer": "api.m.helpKind",
  "Correction not found": "api.m.correctionNotFound",
  "Database temporarily unavailable": "api.m.databaseUnavailable",
  "Describe the output when choosing Other": "api.m.describeOther",
  "District Manager access required": "api.m.dmRequired",
  "District not found": "api.m.districtNotFound",
  "Document not found": "api.m.documentNotFound",
  "Enter a valid NIC": "api.m.validNic",
  "Enter dates as YYYY-MM-DD": "api.m.dateFormat",
  "Enter the date it was delivered": "api.m.deliveredDate",
  "File not found": "api.m.fileNotFound",
  "Grade-change request not found": "api.m.gradeRequestNotFound",
  "HQ access required": "api.m.hqRequired",
  "HQ has national scope": "api.m.hqNational",
  "Incident not found": "api.m.incidentNotFound",
  "Member business not found": "api.m.memberBusinessNotFound",
  "Member not found": "api.m.memberNotFound",
  "NIC encryption is not configured": "api.m.nicNotConfigured",
  "NIC not recorded": "api.m.nicNotRecorded",
  "No active society is in this group": "api.m.noActiveInGroup",
  "Notification not found": "api.m.notificationNotFound",
  "Only a seasonal period has a season name": "api.m.seasonName",
  "Only HQ can change a society grade": "api.m.hqGrade",
  "Only HQ can correct the S number": "api.m.hqSNumber",
  "Only HQ sets a society": "api.m.hqSetsSociety",
  "Output not found": "api.m.outputNotFound",
  "Photo not found": "api.m.photoNotFound",
  "Production record not found": "api.m.productionNotFound",
  "Request not found": "api.m.requestNotFound",
  "Response action not found": "api.m.actionNotFound",
  "SarvoAI is for HQ only": "api.m.sarvoaiHq",
  "SarvoAI is not switched on for this environment": "api.m.sarvoaiOff",
  "SarvoAI tool is not approved": "api.m.sarvoaiTool",
  "Say why the correction is rejected": "api.m.rejectReason",
  "Select a valid district": "api.m.validDistrict",
  "Sign in to continue": "api.m.signIn",
  "Situation report not found": "api.m.reportNotFound",
  "Society not found": "api.m.societyNotFound",
  "Submission not found": "api.m.submissionNotFound",
  "The end date cannot be before the start": "api.m.endBeforeStart",
  "The file has not been uploaded yet": "api.m.notUploaded",
  "The uploaded file size does not match": "api.m.sizeMismatch",
  "This access has already ended": "api.m.accessEnded",
  "This action ID was already used": "api.m.actionIdUsed",
  "This activity ID was already used": "api.m.activityIdUsed",
  "This correction ID was already used": "api.m.correctionIdUsed",
  "This correction was already reviewed": "api.m.correctionReviewed",
  "This document has already been uploaded": "api.m.documentUploaded",
  "This incident is already closed": "api.m.incidentAlreadyClosed",
  "This incident is closed": "api.m.incidentClosed",
  "This offer ID was already used": "api.m.offerIdUsed",
  "This society has already responded": "api.m.alreadyResponded",
  "This submission ID was already used": "api.m.submissionIdUsed",
  "Try making the report again": "api.m.reportAgain",
  "Username is already in use": "api.m.usernameInUse",
  "You are not authorised to update this society": "api.m.notAuthorisedSociety",
  "You cannot delete your own account": "api.m.deleteOwn",
  "You cannot disable your own account": "api.m.disableOwn",
  "You cannot remove your own HQ access": "api.m.removeOwnHq",
  "Your account cannot perform this action": "api.m.cannotPerform",
  "Request validation failed": "api.m.validationFailed",
};

const CODE_MESSAGES: Record<ApiErrorCode, MessageKey> = {
  VALIDATION_ERROR: "api.code.VALIDATION_ERROR",
  UNAUTHENTICATED: "api.code.UNAUTHENTICATED",
  FORBIDDEN: "api.code.FORBIDDEN",
  NOT_FOUND: "api.code.NOT_FOUND",
  CONFLICT: "api.code.CONFLICT",
  LIMIT_REACHED: "api.code.LIMIT_REACHED",
  INTERNAL_ERROR: "api.code.INTERNAL_ERROR",
  SERVICE_UNAVAILABLE: "api.code.SERVICE_UNAVAILABLE",
};

/** The structured code for a status, as the API's exception filter assigns it. */
export function codeForStatus(status: number): ApiErrorCode {
  if (status === 400) return "VALIDATION_ERROR";
  if (status === 401) return "UNAUTHENTICATED";
  if (status === 403) return "FORBIDDEN";
  if (status === 404) return "NOT_FOUND";
  if (status === 409) return "CONFLICT";
  if (status === 429) return "LIMIT_REACHED";
  if (status === 503) return "SERVICE_UNAVAILABLE";
  return "INTERNAL_ERROR";
}

/** A refused API request (PlatformApiError), told apart by name so this file needs no server-only import. */
type ApiFailure = Error & { status: number; code?: ApiErrorCode };
const isApiFailure = (error: unknown): error is ApiFailure => error instanceof Error && error.name === "PlatformApiError";

/**
 * An error to show the person, in the chosen language. English keeps the
 * API's own wording, exactly as before. `fallback` is used for anything that
 * is not an API error, such as a network failure.
 */
export function apiErrorText(error: unknown, t: Translator = ENGLISH, fallback?: MessageKey): string {
  if (!isApiFailure(error)) {
    // English keeps any error's own wording, as before; other languages never show an English one.
    if (t.locale === "en" && error instanceof Error) return error.message;
    return t(fallback ?? "api.code.INTERNAL_ERROR");
  }
  if (t.locale === "en") return error.message;
  const known = KNOWN_MESSAGES[error.message] ?? KNOWN_MESSAGES[error.message.split(":")[0]!.trim()];
  if (known) return t(known);
  const sentence = apiText(error.message, t);
  if (sentence !== error.message) return sentence;
  return t(CODE_MESSAGES[error.code ?? codeForStatus(error.status)]);
}
