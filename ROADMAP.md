# Production roadmap

State at `a80e83a`. The evidence stands in the [validation record](PLAYTEST_RESULTS.md), the open points in [known issues](KNOWN_ISSUES.md).

| Stage | State | Exit evidence |
|---|---|---|
| Foundation | Playable | 3D walkable room, two phones, radio, map, clock, desktop exports and restore |
| Atmosphere | Integrated, seen on a software renderer only | Traced light in the hall, the dispatch room and the line room. Flooded lot, wet windows, people and vehicles outside, worn furniture and papers, one pair of hands, spatial mix, changed photo and second dispatcher. The hand at the radio wheel would not yet pass for a photograph |
| Systems | Automated coverage | Timed interventions, eight endings, earlier and revised calls, a list of tonight's names, lines left open, a clock that runs ahead for whoever sits still, 3D resolution that follows the frame rate, shaders built before the title. Automated path and input tests: 182 of 182 for Standalone and 230 of 230 for Extended |
| The Wrong Time | Private evaluation | Run unassisted human tests, improve acting, resolve controller and accessibility issues, profile on native hardware |
| Extended campaign | Private evaluation | Six chapters, 29 future calls, field feeds, line room, spillway controls and seven reports. Evaluate pacing and consequences with fresh players |
| Real hardware | Not started | Frame rate, video memory, first start and sound on a Windows computer with a graphics card and on a handheld. Shader limits were checked without a card, see [the performance notes](docs/qa/performance.md) |
| Commercial release | Pending | Native Windows and Deck QA, license review, final performances, localization, Steam integration and owner-approved publishing |

Preserve a standalone opening chapter while the longer shift develops. Prioritize a reliable rescue loop over additional case count. The working price hypothesis is $14.99 for a completed campaign, subject to playtime and buyer tests in [market research](docs/MARKET.md).
