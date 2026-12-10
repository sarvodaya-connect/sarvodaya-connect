import type { MessageKey } from "./en";

/**
 * Message groups for the shared dashboard UI: sign-in, the shell and sidebar,
 * navigation, Settings and language, search, roles and scope, and the shared
 * loading, empty, error and no-access states. i18n.test.tsx fails if any of
 * these is left in English in si or ta, or added to AWAITING_TRANSLATION, so
 * the screens every role sees never show mixed languages.
 */
export const SHARED_UI_GROUPS = [
  "nav.",
  "shell.",
  "signIn.",
  "settings.",
  "language.",
  "search.",
  "scope.",
  "role.",
  "st.",
  "err.",
  "meta.",
  "brand.",
  "notFound.",
  "welcome.",
  "status.",
] as const;

/**
 * Wording a fluent Sinhala or Tamil speaker should decide on, beyond the
 * review every draft needs (docs/localization.md). Each note says what to
 * check. Remove a key once a reviewer has settled it; i18n.test.tsx checks
 * that every key here exists.
 */
export const NEEDS_FLUENT_REVIEW: Partial<Record<MessageKey, { si?: string; ta?: string }>> = {
  "role.spc": {
    ta: "SPC is written two ways: சங்க நிகழ்ச்சி ஒருங்கிணைப்பாளர் here and in home.roleSpc, சங்கத் திட்ட ஒருங்கிணைப்பாளர் in sr.as.coordinator. Choose one and add it to docs/localization-glossary.md.",
  },
  "nav.membership": {
    ta: "உறுப்பினர்கள் means \"members\". The glossary asks to review it where it means membership status.",
  },
  "meta.title": {
    si: "\"Dashboard\" is උපකරණ පුවරුව across the catalog. Confirm it is the term staff use.",
    ta: "\"Dashboard\" is the loanword டாஷ்போர்டு across the catalog. Confirm it, or choose a Tamil term.",
  },
  "brand.tagline": {
    si: "New term for \"Registry\" (ලේඛනය). Confirm it reads as a register of societies.",
    ta: "New term for \"Registry\" (பதிவேடு). Confirm it reads as a register of societies.",
  },
  "welcome.portraitAlt": {
    si: "Check the founder's name and title as Sarvodaya writes them in Sinhala.",
    ta: "Check the founder's name and title as Sarvodaya writes them in Tamil.",
  },
  "status.approved": {
    si: "අනුමත කළා is a past-tense verb. A status label may read better as අනුමතයි or අනුමත.",
  },
  "status.submitted": {
    si: "ඉදිරිපත් කළා is a past-tense verb. A status label may read better as ඉදිරිපත් කර ඇත.",
  },
  "acc.col.scope": {
    si: "\"Scope\" (what an account can see) is ප්‍රවේශ පරාසය. Confirm it, here and in the role and scope hints.",
    ta: "\"Scope\" is அணுகல் வரம்பு. Confirm it, here and in the role and scope hints.",
  },
  "acc.typeToConfirm": {
    si: "The person types the English word \"delete\", which the API checks. Confirm the sentence makes that clear.",
    ta: "The person types the English word \"delete\", which the API checks. Confirm the sentence makes that clear.",
  },
  "ai.tagline": {
    si: "SarvoAI's motto. Sarvodaya may want its own wording rather than a translation.",
    ta: "SarvoAI's motto. Sarvodaya may want its own wording rather than a translation.",
  },
  "ai.ex.briefQ": {
    si: "Example questions are sent to SarvoAI as written. Check they read as a person would ask them.",
    ta: "Example questions are sent to SarvoAI as written; it replies in English to Tamil for now. Check they read naturally.",
  },
  "mc.reject": {
    si: "\"Decline\" a membership correction. Check it is not too strong for an officer's request.",
    ta: "\"Decline\" a membership correction. Check it is not too strong for an officer's request.",
  },
  "map.ml.toggleAttribution": {
    si: "The button that shows the map's credits (OpenStreetMap and others).",
    ta: "The button that shows the map's credits (OpenStreetMap and others).",
  },
  "apix.gradeWaiting": {
    si: "One of the API's fixed sentences, matched by its English wording in src/lib/api-text.ts. Check the whole apix.* group.",
    ta: "One of the API's fixed sentences, matched by its English wording in src/lib/api-text.ts. Check the whole apix.* group.",
  },
  "api.code.CONFLICT": {
    si: "Shown when the API refuses something with a message the dashboard does not know. Check all api.code.* messages read as general explanations.",
    ta: "Shown when the API refuses something with a message the dashboard does not know. Check all api.code.* messages read as general explanations.",
  },
  "welcome.previewPaused": {
    si: "Seen only in design review (?preview). Low priority.",
    ta: "Seen only in design review (?preview). Low priority.",
  },
};
