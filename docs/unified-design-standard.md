# The Undead Lords — Unified Design Foundation

Status: development standard; no guild policy changes.
Baseline: main, Knight's Codex v63.
Hosting: GitHub Pages for now.

## Shared visual identity
Use existing editions/style.css as the starting point. Cinzel Decorative for edition titles, Cinzel for headings, Crimson Pro for prose, system UI for controls. Use emblem crimson (#6B0301) for section banners, active navigation and primary controls. The shared palette defines lighter crimson for text and focus indicators against dark surfaces. Verify WCAG AA contrast. Preserve official guild branding; do not invent a replacement emblem.

## Shared interface
Common masthead, edition switcher, section banners, buttons, forms, status terminology, focus indicators, responsive layouts and footer. Preserve existing URLs, anchors, control IDs and functionality. Archive may retain reference-specific search and navigation. Test touch targets (44px), narrow screens, tablet portrait/landscape and desktop.

## Integration
Consolidate published quest and policy definitions without altering approved rules. Share reusable code and versioned data contracts. Browser-local storage is untrusted and device-specific; never publish confidential records or credentials. Do not represent same-browser storage as secure cross-device synchronization. Keep Discord ledger and authorized Knight judgment authoritative until trusted infrastructure exists. Future Black Ledger addon and Voice of Myrkul bot must use supported interfaces; client evidence is not proof. No automatic Favor or promotion based on untrusted evidence.

## Release gates
Preserve v63 quest lifecycle, duplicate prevention and backup recovery. Test all editions, navigation, assignment/report transfer, record compatibility, responsive behavior and policy consistency before merging. Promotion and mentorship tests remain outstanding. No production deployment without review.
