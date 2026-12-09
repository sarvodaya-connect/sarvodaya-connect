# Classification Icons and Colours

One look per classification on the dashboard and the phone app. These come from
page 2 (Legend) of the **Social Impact Tracking Methodology v1.1** (December 2026).
The colours were sampled from the PDF's vector fills, and the icons were traced
from the PDF's own paths.

- Dashboard source of truth:
  - colours and the primary/secondary rule: `apps/dashboard/src/lib/classification.ts`;
  - icon paths: `apps/dashboard/src/components/dashboard/classification/glyphs.ts`, in a 24 × 24 box with round-capped strokes.
- Phone app: not built yet. When the phone shows classifications, use the same hex values, the matching icons below and the same primary/secondary rule, so a category is recognisable on both.

## How They Are Drawn

- **Dimensions and sectors:** a white line icon on a filled circle in the category colour, always beside the readable label. The icon is decorative; the label carries the meaning.
- **UN SDGs:** a square in the official UN colour with the goal number in white.
  - A primary goal's badge is larger and has a small "SDG" above the number.
  - A secondary goal's badge shows the number only.
- **Primary and secondary**, as in the PDF's activity mapping (pages 3–9):
  - the primary sector or SDG has the larger icon and bold label;
  - secondary ones are smaller with regular text;
  - screen readers hear "Primary" or "Secondary" first.

## Development Dimensions

| Code | Label | Colour | Icon (PDF) | Material Symbols equivalent |
|---|---|---|---|---|
| `SOCIAL` | Social | `#2F6690` | two people | `group` |
| `ECONOMIC` | Economic | `#B86E14` | bar chart with rising line | `monitoring` / `insights` |
| `GOVERNANCE` | Governance | `#5B3F8F` | columned building | `account_balance` |

## Sarvodaya Development Sectors

| # | Code | Label | Colour | Icon (PDF) | Material Symbols equivalent |
|---|---|---|---|---|---|
| 1 | `COMMUNITY_EDUCATION` | Community Education | `#2B6CB0` | open book | `menu_book` |
| 2 | `CHILD_WELLBEING` | Child Wellbeing | `#D97A1F` | child figure | `child_care` / `accessibility_new` |
| 3 | `CULTURE` | Culture | `#B0306F` | music note | `music_note` |
| 4 | `ECONOMY` | Economy | `#2E7D4F` | stacked coins | `paid` / `savings` |
| 5 | `GOVERNANCE` | Governance | `#4C3A8C` | balance scales | `balance` |
| 6 | `HEALTH_AND_NUTRITION` | Health and Nutrition | `#C0392B` | heart with pulse | `cardiology` / `monitor_heart` |
| 7 | `HOUSING_AND_INFRASTRUCTURE` | Housing and Infrastructure | `#4A5568` | house | `home` |
| 8 | `SPIRITUAL_DEVELOPMENT` | Spiritual Development | `#B7791F` | lotus | `spa` |
| 9 | `AGRICULTURE` | Agriculture | `#5A8F29` | sprout | `potted_plant` / `eco` |
| 10 | `ENVIRONMENT` | Environment | `#1F7A72` | pine tree | `park` / `forest` |

The Governance **dimension** (building) and the Governance **sector** (scales) have different icons and colours, as in the PDF.

The Material Symbols names are the closest built-in Flutter icons. For an exact match, the phone can draw the same paths from `glyphs.ts` with a `CustomPainter`, or from SVGs exported from them.

## UN SDGs (Official Colours)

| SDG | Colour | SDG | Colour | SDG | Colour |
|---|---|---|---|---|---|
| 1 | `#E5243B` | 7 | `#FCC30B` | 13 | `#3F7E44` |
| 2 | `#DDA63A` | 8 | `#A21942` | 14 | `#0A97D9` |
| 3 | `#4C9F38` | 9 | `#FD6925` | 15 | `#56C02B` |
| 4 | `#C5192D` | 10 | `#DD1367` | 16 | `#00689D` |
| 5 | `#FF3A21` | 11 | `#FD9D24` | 17 | `#19486A` |
| 6 | `#26BDE2` | 12 | `#BF8B2E` | | |

## Which Is Primary

The API stores an activity's sectors and SDGs as plain lists. The primary is worked out the same way on every screen:

- **Catalogue activity:** the catalogue entry's first sector and first SDG are the primary ones. The shared catalogue (`packages/api-contracts/src/activity-catalogue.ts`) lists them first, and this matches the PDF for all 51 activities. Everything else is secondary, including sectors and SDGs the SPC added on approval.
- **Activity recorded before the catalogue:** its one recorded sector is the primary. Its SDGs have no primary.
- **Other:** no primary. The SPC chose the sectors and SDGs as one list.
