# Record control verification — 2026-09-30

Baseline: `c1e992e`.

- Debug and Release simulator builds passed without compiler warnings; `git diff --check` passed.
- iPad Pro 11-inch (M5), iOS 27, landscape: start action now appears beneath the record summary alongside the secondary manual-entry action. The page header contains only appearance and category tools (`ipad-home.png`).
- 834pt constrained content width: native top tabs and the same panel action placement (`ipad-top-tabs.png`). This is a content-width constraint on the landscape simulator, not a physical portrait rotation.
- 900 × 620pt constrained content: native popover anchors to the new button; title, close control and start-timing action remain visible (`ipad-menu.png`). Categories scroll within the available space.
- Active recording in dark appearance: the primary action changes to “结束并保存” and retains readable contrast (`ipad-recording-dark.png`).
- Accessibility-large text: the panel becomes a single column, and start/stop and manual-entry actions stack with fully visible labels (`ipad-large-text.png`). Simulator text size was restored to large.
- iPhone 18 Pro: compact layout retains the bottom recording action and summary/manual-entry row (`iphone-home.png`).

All scenarios use the isolated `--preview-data` store. Visual checks verify layout and presentation; they do not substitute for real-device rotation, folding, VoiceOver or manual button-tap acceptance.
