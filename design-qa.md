# Design QA — Unified Reset markers, point tooltips, and Codex hover buttons

- Source visual truth:
  - `/var/folders/n3/7nlggx0x4p38w9_blxkf6sqh0000gn/T/codex-clipboard-0adeaac3-22ed-46e3-82f8-eff74d6cb984.png`
  - `/var/folders/n3/7nlggx0x4p38w9_blxkf6sqh0000gn/T/codex-clipboard-5f61d6c8-6c98-4896-ab29-40f44b093c8b.png`
  - `/var/folders/n3/7nlggx0x4p38w9_blxkf6sqh0000gn/T/codex-clipboard-d9ffdb1f-a71d-4f52-b213-9fffac0aad4c.png`
  - `/var/folders/n3/7nlggx0x4p38w9_blxkf6sqh0000gn/T/codex-clipboard-5e29f165-7c7f-418b-89dd-45169f25e310.png`
  - `/var/folders/n3/7nlggx0x4p38w9_blxkf6sqh0000gn/T/codex-clipboard-21ad03c2-ede5-45fe-8f05-3f8a4e022bf7.png`
- Implementation screenshots:
  - Default state: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-reset-unified-default.jpeg`
  - Ring point tooltip and button hover: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-reset-tooltip-button-hover.jpeg`
  - Linear point tooltips: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-reset-bar-tooltips.jpeg`
- Viewport: 400 × 456 px native macOS panel capture.
- State: light appearance, one current account, two other accounts; default, Reset-point hover, and action-button hover states captured.
- Full-view comparison: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-reset-unified-full-comparison.png`
- Focused ring comparison: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-reset-ring-focused-comparison.png`
- Focused point-tooltip comparison: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-reset-point-tooltip-comparison.png`
- Focused button-state comparison: `/Users/chenlong/.codex/visualizations/2026/07/16/019f69db-4094-7672-b17e-f2aeac80e933/codexmeter-button-hover-comparison.png`

## Findings

- No actionable P0, P1, or P2 differences remain.
- The current-account Reset ring no longer draws a colored progress segment. It uses the same encoding as the linear timelines: gray track, nearest expiration point red, all later points gray.
- Hovering any Reset point enlarges the point and shows the shared Codex-style tooltip without a shortcut badge. A single point shows its exact date and time; clustered points list every represented expiration.
- Action buttons now match the supplied Codex states: transparent at rest, low-emphasis icon, then an obvious light-gray rounded-square surface and stronger icon on hover. Pressed and selected states deepen the same surface rather than introducing a different shape.
- Button tooltips dismiss as soon as the button is clicked or invoked by its keyboard shortcut. Hover/selected styling remains visible, and the tooltip becomes eligible again only after the pointer exits and re-enters the button.

### Required fidelity surfaces

- Fonts and typography: existing system hierarchy remains unchanged. Tooltip labels use the same 12 pt medium treatment as action tooltips; grouped expiration details use compact 10 pt monospaced digits.
- Spacing and layout rhythm: Reset tracks, labels, row heights, and three-column layout are unchanged. Point tooltips anchor above and trail from the marker so they stay inside the panel edge. The 32 pt button surface and approximately 10 pt continuous corner radius preserve the panel's compact rhythm.
- Colors and visual tokens: all nearest Reset points use semantic red; all other points and tracks use the same secondary gray. Default button surfaces are clear; hover fill is 6% primary in light mode and 10% in dark mode, closely matching the Codex reference.
- Image quality and asset fidelity: no raster assets were introduced. Existing SF Symbols and SwiftUI shapes remain native and sharp.
- Copy and content: point tooltips use `Expires <date and time>` with no shortcut. Existing `Refresh`/`Actions` shortcut tooltips remain unchanged.

## Interaction checks

- Ring and linear points enlarge to 1.8× on hover, show the custom tooltip, and return smoothly when the pointer leaves.
- Tooltip surfaces ignore hit testing, preventing hover flicker or blocked clicks.
- Ring and linear marker tooltips were captured separately; neither clips at the right panel edge.
- Default and hovered Actions states were captured against the supplied Codex references. Refresh and account-switch buttons share the same style.
- Native app build completes successfully. Browser console checks are not applicable to this SwiftUI panel.
- The Actions button was activated with both a pointer click and `⌘K`; both opened the native action menu without leaving the button tooltip active. Escape returned to the panel between activations.
- Tooltip suppression is scoped to an already-hovered button, so invoking a shortcut while the pointer is elsewhere does not incorrectly suppress that button's next hover.

## Comparison history

- Pass 1 — P2: the first ring tooltip was centered over a point in the rightmost column and clipped beyond the panel's trailing edge.
- Fix: anchored Reset tooltips by their trailing edge while preserving the above-point position and scale transition.
- Pass 2 — passed: ring and linear tooltip captures remain within the panel; the enlarged red point is visible, and the default/hover button states clearly differ.
- Pass 3 — passed: click and keyboard activation both transition the Actions button into its native menu state while dismissing the hover tooltip; no static layout, typography, color, asset, or copy regression was introduced.

## Implementation checklist

- [x] Remove the colored Reset ring progress segment.
- [x] Use red only for the nearest expiration point across ring and linear timelines.
- [x] Replace native point help with the shared custom tooltip.
- [x] Preserve point enlargement and grouped-expiration details.
- [x] Match Codex's transparent-default and rounded-hover button states.
- [x] Dismiss button tooltips after click or keyboard activation until the pointer leaves.
- [x] Verify default and hover states in the rendered native panel.

final result: passed
