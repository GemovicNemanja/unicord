# 0013 — Host the menu in a status item and a borderless panel

**Status:** Proposed
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** 0029 in part, for the panel's material

## Context

The menu bar menu is where the person logs and reviews most often. It must open within 100 ms (`PLAN.md` §12.3), close on an outside click and on Esc, behave across several displays, full-screen Spaces and Stage Manager, and work from the keyboard and with VoiceOver. The owner's design decision of 2026-12-17 puts Liquid Glass on this menu panel only, with a solid fallback under Reduce Transparency and Increase Contrast; everything else stays solid.

The alternatives were:

- **SwiftUI's `MenuBarExtra`.** It offers less control over the window it opens than a status item and a panel of Unicord's own, and any control beyond what it declares could break with a macOS update.
- **Public AppKit:** an `NSStatusItem` that opens a borderless `NSPanel`, with SwiftUI content inside, behind a seam the rest of the app talks to.

## Decision

- **The menu host** is an `NSStatusItem` plus a borderless `NSPanel`, behind a `MenuHost` seam in `apps/macos`. Only public AppKit API is used.
- **The panel's material** is `KeelDesign`'s menu panel: the system glass material with its tint, and the solid fallback when Reduce Transparency or Increase Contrast is on (`PLAN.md` §9.1).
- **The quick-log panel** is a separate non-activating `NSPanel` (`NSWindowStyleMaskNonactivatingPanel`), so it takes text without activating the app. Its global hotkey goes through `KeelMacEdge`, which wraps `RegisterEventHotKey`.
- **The fallback** is a `MenuBarExtra` window, used only if the spike below fails; the `MenuHost` seam keeps that swap inside one component.

**What this waits for.** The `menu-host` spike proves, on macOS 26 and 27, that the status item and borderless panel, with the glass material and its solid fallback, open within the budget; close on an outside click and on Esc; handle several displays, full-screen Spaces and Stage Manager; and are fully keyboard-operable with VoiceOver; and that the non-activating quick-log panel takes text and `RegisterEventHotKey` works. On a pass this record's status becomes Accepted; otherwise the spike's record supersedes it with the fallback.

## Consequences

- **Buys:** public API only, so a macOS update is unlikely to break the menu silently; full control of the panel's size, focus and dismissal; one seam for the snapshot renderer and view-model tests to drive.
- **Costs:** behaviour `MenuBarExtra` gives for free (dismissal, positioning under the icon, Spaces) is code Unicord owns and tests; keyboard focus and VoiceOver in a borderless panel need explicit work.
- **Forecloses:** private or undeclared selectors in the menu, unless the fallback is taken.
- **Plan and spec changes:** none while the spike passes. On fallback, `PLAN.md` §2.7 and the menu host ticket change in the spike's pull request.
