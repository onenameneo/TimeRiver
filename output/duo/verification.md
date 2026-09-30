# Duo preparation verification — 2026-09-30

Baseline: `bb79db9`. Toolchain: Xcode 27.0, iOS 27 simulator SDK.

## Passed

- Debug and Release simulator builds, without compiler warnings; `git diff --check`.
- iPad: full → 390 → 740 → 660 → full content widths, with matching regular → compact → regular → compact → regular UIKit and SwiftUI size classes. The original RealityKit view remains alive (`createdViews=1`).
- Reflection: editor state and saved preview note survive the same sequence; the app remains running.
- Recording draft: real seeded category, subcategory and goal IDs survive repeated opening in the compact sheet and regular panel popover; the app remains running and the scene count is 1.
- iPhone: menu presentation and tab changes pause and resume the same scene; reduced motion stops its animation.
- Regular home at 834pt constrained content width, with system navigation tools and two content columns (`regular-home.png`).
- Independent 80pt leading and trailing additional safe-area insets: foreground content shifts to the remaining area, the model stays visible, and the record total keeps one line (`asymmetric-leading.png`, `asymmetric-trailing.png`).
- Compact recording menu uses a native sheet (`compact-menu.png`); regular recording remains a button-anchored popover.

All scenarios use the isolated `--preview-data` store.

## Limits

Width, trait and inset overrides exercise the app and native controller hierarchy on existing iPhone/iPad simulators. They do not emulate Duo hardware, vertical system bars, the camera, real display transitions, the folding region or Split View gestures. No Duo simulator is installed. Full-screen SDK opt-in and custom fold-aware arrangements still require Xcode 27.1, ReservedRegion/ArrangementView integration and corresponding Device Hub acceptance. See `docs/iphone-duo.md`.
