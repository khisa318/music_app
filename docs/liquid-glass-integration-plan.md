# Liquid Glass Integration Plan

**Status:** In progress. Liquidum 1.1.0 is vendored at commit
`0d0ff0147600158c8beaa1d30e0552671e1ccd45`; the navigation bar, mini-player,
and full-player action row are integrated.
**Reference:** [Liquidum](https://github.com/mohamedalsamrai/liquidum), MIT
licensed. The agent may use Liquidum as a dependency or reuse/adapt its source
code directly. When distributing copied or substantial portions, retain the
upstream copyright notice and include the MIT permission notice/license text.

## Goal

Introduce Apple's Liquid Glass visual language to MusiX's mobile Immersive UI
without changing playback, navigation, localization, or other app behavior.
This plan is mobile-only; desktop and web UI are explicitly out of scope.

## Prerequisite and scope

The mobile Immersive foundation is in place:

- Phase 5 full-player, lyrics/queue, and podcast-player behavior is complete.
- Phase 8 routes mobile to the Immersive shell, uses the artwork-tinted mobile
  backdrop, and hides the animation picker on mobile.
- Phase 6 is partly complete. Its remaining sheets and controls are migrated
  selectively in this plan rather than reskinning every shared surface.

Phase 7's desktop/tablet shell remains deferred and is not a blocker. Apply
Liquidum only to mobile builds (Android and iOS). Do not alter, restyle, or
otherwise migrate desktop or web screens; leave their current UI and glass
implementation untouched.

## Compatibility and adoption guardrails

- Liquidum 1.1.0 requires Flutter 3.47+ and Dart 3.12.2+. The app now declares
  those minimums and vendors the runtime source and shaders at the pinned
  commit above.
- Retain `third_party/liquidum/LICENSE` and `UPSTREAM.md`. Keep the lockfile
  committed; do not track the upstream `main` branch as a dependency.
- Keep provider state, nested navigation, audio services, routes, and existing
  localization strings. Adapt presentation widgets, not feature logic.
- Keep `reduceEffects` behavior and add a clear/transparency fallback. Liquidum
  requires Impeller for refraction; honor the user's reduced-effects setting
  and do not assume every renderer can show the same effect.
- Apply glass only to foreground controls and transient surfaces. Do not add a
  glass layer to every card or list row, and avoid stacking multiple filtered
  surfaces over video or other high-cost content.

## Implementation phases

### 1. Dependency and rendering spike

- [x] Verify the local Flutter/Dart minimum and supported targets. This
  repository has an Android target and no iOS project.
- [x] Vendor Liquidum, resolve `flutter pub get`, run analysis, and build the
  Android debug APK.
- Build a small profile-mode screen using the intended dark tint, accent, and
  artwork backdrop; confirm shader behavior and reduce-effects fallback.
- Record a baseline and compare it with the Liquidum version on a lower-tier
  60 Hz Android device and a higher-tier device. Stop or narrow the rollout if
  scrolling, sheet transitions, or memory use regress.

### 2. Shared glass adapter and tokens

- [x] Add `ImmersiveLiquidGlass` and connect it to
  `SettingsProvider.reduceEffectsEnabled`.
- [x] Gate Liquidum rendering to Android/iOS; preserve the previous glass
  rendering on desktop/web.
- [x] Add focused tests for mobile selection, reduced effects, and desktop
  fallback.

### 3. Mobile navigation and now-playing chrome

- [x] Replace the glass rendering in `ImmersiveTabBar` with Liquidum's
  `GlassTabBar`, while keeping `ImmersiveMobileMainScreen` responsible for its
  three nested navigators, `IndexedStack`, tab reselection, search reset, back
  handling, and update prompts.
- [x] Keep the existing shell rather than replacing it with `GlassTabScaffold`,
  whose per-tab navigators would duplicate existing navigation behavior.
- [x] Restyle the mini-player with Liquidum glass, preserving its expand
  callback; keep the artwork-driven backdrop and existing scroll clearance.

### 4. Player and playback controls

- [x] Apply Liquidum glass to the full-player action row.
- [x] Group shuffle, previous, next, and repeat actions with Liquidum glass;
  preserve their existing buttons, callbacks, and disabled states.
- [x] Add glass to the mobile player's top-bar and panel-dismiss buttons;
  preserve their existing actions and desktop presentation.
- [ ] Evaluate volume/seek controls and lyrics/queue panel presentation.
- Keep the existing seek/volume slider until an equivalent interaction is
  available: Liquidum's `GlassSlider` requires dragging the thumb and does not
  preserve the app's current track-tap behavior.
- Keep artwork, mesh tint, lyrics timing, queue reorder/remove, podcast
  behavior, and existing audio state logic unchanged.
- Validate touch/drag gesture precedence for seek, cover swipes, player
  dismissal, and lyrics/queue panels; retain current interactions if the
  package control is not behaviorally equivalent.

### 5. Sheets, dialogs, menus, and app controls

- [x] Migrate the shared `GlassSheet` material to Liquidum on narrow mobile
  layouts. This covers sheet content without replacing its routes, drag
  behavior, scrolling, or keyboard handling.
- Migrate custom sheet/dialog entry points to Liquidum presentations where
  behavior maps cleanly: queue, sleep timer, volume, audio output, song
  options, add-to-playlist, and confirmation dialogs.
- Preserve dismissal rules, scroll behavior, keyboard insets, destructive
  actions, callbacks, localization, and accessibility. Keep custom routes for
  cases Liquidum cannot reproduce without regressions.
- Use Liquidum buttons, switches, segmented controls, or menus only for
  equivalent existing controls in settings, library filters/sort, and detail
  actions. Do not reskin content lists or add glass to every surface.

### 6. Verification and rollout

- Run formatting, `flutter analyze`, focused widget tests, the full test suite,
  and debug builds for supported mobile targets. The previously observed
  teardown hang did not recur in the latest full-suite run.
- Compare profile-mode frame timing and interaction latency with the baseline
  on low- and high-tier devices, especially during scrolling, tab changes, and
  opening/closing sheets. Reduce the number/area of glass filters or retain the
  fallback if mid-range devices show sustained jank.
- Verify dark appearance, reduced effects/transparency, localization, screen
  readers, RTL, and mobile keyboard use. Confirm desktop/web remain unchanged.
- Update this plan and the Immersive plan with completed phases and any
  intentionally deferred surfaces. Do not remove fallback components until
  coverage and platform behavior are verified.

## Acceptance criteria

- Existing navigation, playback, lyrics, queue, podcast, sheet, and settings
  behavior remains intact.
- Liquid glass is limited to high-value chrome and interactive/transient
  surfaces; scrolling content remains lightweight.
- Reduced-effects and unsupported-renderer paths remain legible and usable.
- No sustained frame-time regression is observed against the recorded baseline
  on the lower-tier test device.
- Analysis, applicable tests, and supported mobile builds pass; desktop/web UI
  remains unchanged.

## Reference notes

Liquidum's current README documents `Glass`, `GlassGroup`, `GlassTabBar`,
`GlassTabScaffold`, controls, menus, and glass sheet/alert/popover APIs. Its
Android performance measurements show the tab bar has low overhead in tested
scenarios, while many separate glass surfaces and sheet transitions can be
costly on mid-range devices. Treat those measurements as guidance, not a
performance guarantee for MusiX.

## Current implementation and verification

- Integrated the tab bar, mini-player, and full-player action row. The existing
  tab navigators and app callbacks remain in place.
- The shared sheet material now uses Liquidum on narrow Android/iOS layouts;
  its custom routes and desktop/web glass path remain unchanged.
- The mobile adapter uses Liquidum only on Android/iOS, uses the MusiX glass
  fallback when effects are reduced, and preserves the previous desktop/web
  glass path.
- `flutter analyze`, the full `flutter test` suite (+432), and
  `flutter build apk --debug` pass. The focused Liquidum component tests pass.
- No Android device/emulator is available, so profile-mode GPU/frame-time
  comparison is still pending. This repository has no iOS project.
