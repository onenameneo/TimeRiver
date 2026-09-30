# Adaptive layout verification — 2026-09-30

Current-code snapshot: `5f27177`.

## Passed

- Debug and Release simulator builds completed with no compiler warnings.
- iPad Pro 11-inch (M5), iOS 27: native universal app; full-width timeline, reflection and goal-detail columns inspected.
- iPhone 18 Pro, iOS 27: compact timeline and bottom recording action inspected.
- 660pt constrained content width: dark reflection uses one column.
- 740 × 620pt constrained content: two-column timeline; record popover keeps its title, close control and start button visible while categories scroll.
- iPad accessibility-large text: reflection returns to one column and rows stack their secondary information. Device text size restored to large after inspection.
- Repeated full → 390 → 740 → 660 → full widths: RealityKit instance count remains 1; reflection editor state and saved note remain intact.
- Native scene checks: record-menu and tab transitions pause and resume the same scene; reduced motion disables animation.
- Palette: 112 opaque text/background combinations meet 4.5:1. `git diff --check` passes.

All launch scenarios use the isolated `--preview-data` store.

## Limits

Window constraints exercise the real SwiftUI view tree but do not emulate a specific device's folded posture, system size-class changes, hinge area or native window resize gestures. Xcode's installed device types contain no iPhone Duo. The app declares phone landscape and all tablet orientations; actual rotation, native sidebar toggling, keyboard, VoiceOver and device-specific fold transitions still require manual acceptance on the corresponding platform. The saved short-window image is constrained content on a portrait simulator, not a landscape device capture.
