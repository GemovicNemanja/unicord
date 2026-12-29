# 0029 — Lay the menu's glass over the menu bar panel's own material

**Status:** Proposed
**Date:** 2026-12-24
**Supersedes:** 0013 in part: "the system glass material with its tint, and the solid fallback when Reduce Transparency or Increase Contrast is on"
**Superseded by:** —

## Context

The first build opened its menu in SwiftUI's `MenuBarExtra` window, cleared that window's material, and let Keel's menu panel draw a glass material of its own. On screen the panel read as one flat, opaque colour from edge to edge, and its Appearance switch looked solid although its colours were the glass tints: a glass effect in a window whose material was taken away has nothing behind it to show. The approved look has the menu sit in the system's own panel and lay only its tint over it, and move on a set of motion tokens; the owner asked for both on 2026-12-24.

## Decision

- **The panel's material** is the system's: the menu bar panel draws the material, the corner, the edge and the shadow, and Keel's `keelGlass(.menuPanel)` lays only its tint over it. Nothing in the app clears that window's material.
- **Reduce Transparency** draws the panel and its switch solid. **Increase Contrast** keeps the panel glass with its tint thickened to 0.85 and the control-edge border, and draws the switch solid. The values are Keel's default configuration.
- **Motion** comes from Keel's motion tokens alone; the app names no spring, curve or duration.

## Consequences

Offscreen images draw Keel's backdrop where the system's material would be, so the glass and the motion are judged on screen. The first build's menu is a `MenuBarExtra`; whether the `menu-host` spike's borderless panel can lay its tint over a system material the same way is that spike's question.
