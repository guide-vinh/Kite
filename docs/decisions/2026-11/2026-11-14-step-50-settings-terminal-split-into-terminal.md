# Step 50: Settings → Terminal split into "Terminal" and "Shell" (Supervisor decision)
- **Date:** 2026-11-14
- **Author:** Supervisor decision

- **Decision:** Settings gets a new tab "Shell" next to "Terminal". "Terminal" keeps the looks: theme, font, cursor (step 50 W3), preview. "Shell" takes the behaviour: engine, Option as Meta, scrollback, scroll to bottom on input, ⇧↩ newline, new-tab folder, copy on select (step 50 W1). Existing Settings key names stay. The Shell tab has its own SF Symbol, EN and VI title, and a place in the Settings tab order.
- **Reason:** the user's 2026-11-09 criterion (the Terminal pane's last row is whole at Extra Large without scrolling) failed once the Cursor group was added: the last row ended at 914 pt and the pane shows 718 pt. The W1 rows would add about 150 pt more. Splitting keeps the criterion instead of relaxing it. Each tab has its own whole-last-row-at-Extra-Large test (en, vi).
