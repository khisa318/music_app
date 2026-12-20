# Mobile Liquid Glass Implementation Plan

**Status:** In progress. Mobile Immersive foundations are verified; pinned Liquidum source is integrated into the mobile navigation bar, mini-player, shared sheets, and full-player action row.
**Scope:** Mobile only (Android and iOS, if the app has an iOS target). Do not
change desktop or web UI.
**Execution order:** Finish the mobile Immersive shell and player baseline,
then migrate remaining shared surfaces selectively with Liquidum. Use this
file as the work sequence; retain the design and phase details in
`docs/immersive-ui-redesign.md` and
`docs/liquid-glass-integration-plan.md`.

## Approach

Use Liquidum as the implementation source, not only as visual inspiration. To
move faster, vendor and adapt the specific widgets/shaders needed from a pinned
Liquidum revision rather than rebuilding equivalent glass effects. Reuse only
what the mobile app needs; do not copy the whole showcase or unrelated
components. Preserve Liquidum's copyright and MIT license text with copied or
substantial portions. Revera remains a visual reference only; do not copy its
GPL-licensed code or assets.

Keep the migration presentation-only: preserve MusiX state providers, audio
services, localization, routes, navigation behavior, and existing feature
functionality. Use glass selectively on mobile chrome and interactive/transient
surfaces, not across every list row or card.

## Work sequence

### 1. Finish the current mobile Immersive work

- The Phase 5 player work and Phase 8 mobile switchover are complete.
- Keep Phase 7 desktop/tablet work out of scope. Remaining Phase 6 sheets and
  controls are handled selectively in the Liquidum rollout below.
- The pre-integration baseline passed `flutter analyze`, all 428 tests, and an
  Android debug build.

### 2. Pin and inspect Liquidum source

- [x] Pin Liquidum 1.1.0 at commit
  `0d0ff0147600158c8beaa1d30e0552671e1ccd45`.
- [x] Vendor its runtime `lib/` and shaders under `third_party/liquidum/`;
  preserve the MIT `LICENSE` and record the source revision in `UPSTREAM.md`.
- [x] Raise the app's declared minimum to Dart 3.12.2 and Flutter 3.47.0 to
  match the vendored package's requirements.
- Confirm Impeller/refraction on mobile. Keep desktop/web source paths and
  rendering unchanged.

### 3. Add a MusiX integration boundary

- [x] Add `ImmersiveLiquidGlass` under `lib/core/immersive/` and connect it to
  the reduce-effects setting.
- [x] Keep the existing glass rendering on desktop/web and use Liquidum only on
  Android/iOS; provide a plain-glass path when effects are reduced.
- [x] Add focused tests for mobile selection, reduced effects, desktop fallback,
  and tab callbacks.

### 4. Apply to mobile surfaces in priority order

- [x] **Navigation chrome:** Liquidum tab bar and mini-player; retain the
  existing nested navigators, `IndexedStack`, tab reselection, search reset,
  back handling, and player callbacks.
- [x] **Full player:** Liquidum glass on the action row while preserving
  playback, lyrics, queue, and dismissal behavior.
- [~] **Player controls:** secondary transport actions now use a Liquidum
  `GlassGroup`; keep seek/volume sliders on the existing implementation
  because Liquidum's slider changes track-tap behavior.
- [x] Add Liquidum glass to the mobile player's top-bar and panel-dismiss
  buttons; preserve the same controls and callbacks on desktop.
- [ ] **Remaining player surfaces:** evaluate lyrics/queue panel presentation.
- [~] **Sheets and dialogs:** shared `GlassSheet` surfaces now use Liquidum on
  narrow mobile layouts. Custom sheet routes and dialogs remain to migrate
  selectively while preserving dismissal, scrolling, keyboard, action, and
  localization behavior.
- [ ] **Other controls:** migrate equivalent mobile settings, filters, menus,
  and detail actions only where Liquidum provides a clear benefit. Keep content
  rows lightweight.

The navigation chrome uses the app's artwork-tinted backdrop and
`GlassBackdrop` so Liquidum can sample the content beneath it.

For each surface, integrate and verify one group at a time. If Liquidum changes
behavior or causes instability, keep the current MusiX widget for that surface
and record the exception rather than forcing a replacement.

### 5. Verify mobile behavior and performance

- [x] Run `dart format`, `flutter analyze`, focused widget tests,
  `flutter test` (+432), and `flutter build apk --debug`.
- Profile release/profile builds on a lower-tier 60 Hz Android device and a
  higher-tier device. Compare scrolling, tab switching, sheet open/close,
  memory use, and frame timing with the pre-Liquidum baseline.
- Verify reduced effects, dark appearance, localization, screen readers, RTL,
  keyboard/gesture behavior, and all existing playback/navigation paths.
- Reduce the number and covered area of filtered layers if profiling shows
  sustained jank. Do not ship until existing mobile behavior remains intact.
- Device profiling is pending because no Android device/emulator is available;
  this repository has no iOS target.

## Completion criteria

- Liquidum-derived glass is applied to the selected mobile surfaces with
  required MIT notices preserved.
- Desktop and web UI have no intentional changes.
- Navigation, playback, podcasts, lyrics, queue, sheets, settings, and
  localization continue to work.
- Reduced-effects behavior is usable, and profiling shows no sustained
  regression on the lower-tier test device.
- Analysis, applicable tests, and supported mobile builds pass; environment
  limitations are recorded rather than hidden.

## Progress

- [x] Record Liquidum integration approach and mobile-only scope.
- [x] Finish the mobile Immersive shell, backdrop, and Phase 5 player baseline;
  document Phase 6 surface work that remains.
- [x] Pin Liquidum revision and vendor its runtime source and shaders.
- [x] Integrate the navigation bar, mini-player, and full-player action row.
- [ ] Integrate remaining mobile player controls and transient surfaces.
- [ ] Complete mobile behavior and device performance verification.
