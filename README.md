<p align="center"><img src="https://raw.githubusercontent.com/tadamczak/BootyLib/develop/Assets/readme-header.png" width="100%" alt="Sons of Mukla"></p>

# BootyGuild

BootyGuild provides a persistent guild roster, member details and guild statistics with the shared Booty interface.

Click **Last online** in either Guild view to sort by the full period of absence, from online and most recent to oldest; click again to reverse the order.

Install `BootyGuild` with `BootyLib` 1.1.0-dev.8 or later in `Interface/AddOns`, then restart the game. Use the minimap icon to open Guild, Guild Stats or Settings. Booty Suite combines these views and settings in its own window. Existing guild snapshots, named profiles and settings remain available after updating.

Join a guild to use Guild and Guild Stats. Scan Guild Data to capture the roster. Live tracking is on by default and refreshes guild data only while a Guild view is visible; an existing saved opt-out is preserved. Guild Stats supports sorting, filters and grouped or raw results. Export Guild captures fresh data and offers a reload to save it to disk. Reload waits until other Booty products have no active raid or recording.

BootyGuild Settings lists **Addon UI** first and **Integrated UI** second. Open **Integrated UI → General** and enable **Use BootyGuild as default Guild tab** to show the roster inside the game's Guild tab. It is off by default. Turning it off restores the original Guild view. **Use Booty logo** replaces the portrait while this tab is open. Set **Player details style** on the same page to choose a window or collapsible details.

The integrated view uses native-style headers, rows and buttons, with the member count above the Guild Message of the Day. Guild Control is available to the guild leader. Use **Display** and **Member tile color** under **Integrated UI** to customize this view when the replacement is enabled. **Addon UI** has its own **General**, **Display** and **Member tile color** pages. Both views share guild data.

Use **Profile → General** to add, save, load, delete or export named settings profiles in either standalone mode or Booty Suite. Reset restores settings defaults and retains guild data.

Settings and guild dialogs open above the window that launched them, including in standalone mode.

Member reports and other roster dialogs close with their Guild view. Closing the view or stopping Guild cancels pending confirmations. The native Guild tab and standalone/Suite Guild keep their member-removal confirmations separate.

Guild Control follows the view that most recently opened it. After another Guild view closes and reopens it, closing the former view leaves that window open.

Member details open beside the integrated Guild window, with complete labels, compact values and spaced note fields. Promotion and demotion act immediately when your rank permits; removing a member still asks for confirmation. When **Use Booty logo** is enabled, click that logo in the integrated Guild tab to open settings.

Failed startup or Resume reports its reason. Retry cleanup before resuming when Guild cannot release its previous resources safely; stored guild data is retained.

Guild filters expand to fit their captions and move to another row when needed. The roster keeps Lvl compact and uses the remaining space for longer Name and Zone values. Roster and Guild Stats use narrow scrollbars only when their contents overflow.

Guild Statistics uses the roster's background and alternating-row brightness settings; group headers keep their own appearance.

With current BootyProfiler installed, **Booty Diagnostics → Profile Booty** can measure selected BootyGuild operations after you select the addon and press **Start**. **Stop** ends the capture. The report covers the listed Lua entry points; it does not measure total addon CPU, RAM or disk size.
