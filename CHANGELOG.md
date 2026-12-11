# Changelog

## 0.1.0-dev.25 — 2026-12-11

- List Addon UI first. Move native Player details style to Integrated UI → General.
- Reclaim roster and statistics space with compact scrollbars.

## 0.1.0-dev.24 — 2026-12-11

- Flatten Guild Settings under Addon UI and Integrated UI.

## 0.1.0-dev.23 — 2026-12-10

- Declare verified profiling call signatures for safe BootyProfiler timing and heap attribution; gameplay behavior is unchanged.

## 0.1.0-dev.22 — 2026-12-09

- Track one current owner of native Guild Control across both Guild views. Closing the former view no longer closes the new owner's window; native close and Guild shutdown release ownership.

## 0.1.0-dev.21 — 2026-12-09

- Close roster-owned dialogs and cancel their pending actions when their view hides or Guild stops; reuse them safely after restart.
- Keep member-removal confirmations independent between standalone/Suite Guild and the native Guild tab.

## 0.1.0-dev.20 — 2026-12-09

- Separate note, report and guild toolbar workflows from screen construction; preserve action targets, permissions and existing dialog behavior.
- Pass reusable data buffers to statistics calculations without presentation objects. Preserve public APIs, profiles and saved guild data.

## 0.1.0-dev.19 — 2026-12-08

- Complete roster/statistics controller ownership, isolate guild information writes and roster queries, and coordinate feature views through explicit operations.
- Preserve existing UI, live tracking, profiles, saved data and public APIs.

## 0.1.0-dev.18 — 2026-12-08

- Organize roster, statistics and native Guild integration by feature, preserving settings, profiles and public APIs.
- Share roster capture through BootyLib while retaining independent saved snapshots and Guild officer permissions. Requires BootyLib 1.0.1-dev.9 or later.

## 0.1.0-dev.17 — 2026-12-06

- Use BootyLib texture controls for the roster, Guild Stats and native guild portrait. Requires BootyLib 0.2.0-dev.6 or later.

## 0.1.0-dev.16 — 2026-12-05

- Update shared UI integration. Requires BootyLib 0.2.0-dev.2 or later.

## 0.1.0-dev.15 — 2026-12-05

- Use shared BootyLib artwork and surfaces in the roster and Guild Stats.

## 0.1.0-dev.14 — 2026-11-27

- Sort Last online by the complete absence (years, months, days and hours) in both Guild views; online members are the most recent.

## 0.1.0-dev.13 — 2026-11-11

- Keep detail captions at their natural width, use native small typography and separate rows and notes from action buttons.
- Align every integrated roster column, including optional officer notes and combinations with a scrollbar.
- Open settings by clicking the Booty logo in the integrated Guild tab.

## 0.1.0-dev.12 — 2026-11-11

- Match native Guild column margins, filter artwork, selection width and left-aligned MOTD; attach member details closer with compact label/value spacing.
- Apply promotion and demotion immediately after permission checks; retain removal confirmation.
- Enable Live tracking by default, preserving saved opt-outs.

## 0.1.0-dev.11 — 2026-11-11

- Give the integrated Guild tab independent display and member colors, with native-style defaults, bottom MOTD and permission-aware Guild Control.
- Rename the native settings section to General and add optional Booty logo; disable Integrated Layout while the replacement is off. Requires the accompanying BootyLib 0.1.1-dev.2 for disabled accordions.

## 0.1.0-dev.10 — 2026-11-11

- Keep Guild Statistics row colors consistent with the Guild roster's background and alternating-row brightness, preserving group headers.

## 0.1.0-dev.9 — 2026-11-11

- Add an optional BootyGuild roster inside the game's Guild tab, compatible with BootyRaider's Raid tab integration.
- Share scans between the native tab and addon window while keeping their controls and dialog ownership separate.

## 0.1.0-dev.8 — 2026-10-22

- Expose explicit on-demand timing targets for Booty Diagnostics without idle scanning or memory measurements.

## 0.1.0-dev.7 — 2026-10-09

- Use current Booty names for shared window components.

## 0.1.0-dev.6 — 2026-10-08

- Remove unused legacy guild summary and roster callbacks; retain current screen-owned controllers and data.

## 0.1.0-dev.5 — 2026-10-07

- Guard roster export reload confirmation against active raid or recording work in every Booty product.
- Recover failed startup and Resume without duplicating scan or event resources; retain failed cleanup for retry.

## 0.1.0-dev.4 — 2026-10-07

- Let Guild filters expand for their captions and wrap when needed.
- Keep Lvl compact with a clear gap before Class; give Name and Zone available space.

## 0.1.0-dev.3 — 2026-10-05

- Use the shared window order for standalone Guild, Settings and guild dialogs.
- Keep member-action and roster-export confirmations above the Guild window.

## 0.1.0-dev.2 — 2026-10-05

- Fix Guild and guild actions failing to open from Quick Menu.
- Organize standalone Settings under Profile and Guild.

## 0.1.0-dev.1 — 2026-10-05

- Extract Guild and Guild Statistics into a standalone addon with Booty Suite integration.
- Preserve existing roster data and settings through owner-specific legacy migration.
- Share completed guild snapshots through BootyLib without requiring BootyRaider.
- Retain selected scan diagnostics and named settings profiles through shared BootyLib services.
