# Methodology icons

The icons and colours for development dimensions, Sarvodaya sectors and UN
SDGs. They come from page 2 of the Social Impact Tracking Methodology v1.1
(December 2026); colours were sampled from the PDF. The mobile app
implements this table in `apps/mobile/lib/src/classification/methodology.dart`.
Use the same icon and colour for each category on the dashboard, so it looks
the same on mobile and web.

Icons are Material Symbols (rounded or outlined, as named). Show each icon
white on a filled circle of its colour, always next to its label.

## Development dimensions

| Code | Label | Icon | Colour |
| --- | --- | --- | --- |
| `SOCIAL` | Social | `people_alt` (outlined) | `#3B7AA1` |
| `ECONOMIC` | Economic | `insert_chart` (outlined, rounded) | `#C58117` |
| `GOVERNANCE` | Governance | `account_balance` (outlined) | `#6E55A0` |

Dimension labels are written in their colour, darkened 28% towards ink
`#1C2A21` for contrast on white.

## Sarvodaya sectors

| # | Code | Label | Icon | Colour |
| --- | --- | --- | --- | --- |
| 1 | `COMMUNITY_EDUCATION` | Community Education | `menu_book` | `#3580BD` |
| 2 | `CHILD_WELLBEING` | Child Wellbeing | `accessibility_new` | `#E18D27` |
| 3 | `CULTURE` | Culture | `music_note` | `#BF4782` |
| 4 | `ECONOMY` | Economy | `toll` (coins) | `#388D61` |
| 5 | `GOVERNANCE` | Governance | `balance` (scales) | `#5F4F9D` |
| 6 | `HEALTH_AND_NUTRITION` | Health and Nutrition | `monitor_heart` | `#CD4E38` |
| 7 | `HOUSING_AND_INFRASTRUCTURE` | Housing and Infrastructure | `house` | `#5C687B` |
| 8 | `SPIRITUAL_DEVELOPMENT` | Spiritual Development | `spa` (lotus) | `#C48B28` |
| 9 | `AGRICULTURE` | Agriculture | `eco` (sprout) | `#6B9D35` |
| 10 | `ENVIRONMENT` | Environment | `park` (tree) | `#228B85` |

Older activities store a sector name ("Community education"); it maps to
the code in the same position.

## UN SDGs

A square badge in the official goal colour with the goal number in white,
next to the goal's name. The primary goal's badge is larger, with "SDG" above
the number. Rankings that already use the official UN SDG tiles keep them.

## Primary and secondary

As in the methodology's activity mapping (pages 3–9): the dimension and the
primary sector and SDG are shown large; secondary sectors and SDGs small,
under "Secondary Sectors" and "Secondary SDGs". For a catalogue activity the
primary sector and SDG are the catalogue's first entries. An activity with a
single sector or SDG shows it as primary. For Other activities classified by
the SPC with several entries, none is marked primary.

## Where mobile shows them

Roles above the Society Officer (SPC, DDM, DM, HQ), where the screens exist:
activity details, the SPC's review screen and queue, work plan rows, and the
Programmes and Activities report (sectors and dimensions). The Society
Officer's own screens are unchanged.
