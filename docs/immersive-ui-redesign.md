# MusiX Immersive UI Redesign Plan

**Status:** Mobile Immersive foundation verified; Phase 5 complete; Phase 6 partially complete; Phase 8 mobile switchover complete; Phase 7 desktop/tablet work deferred
**Source of truth:** This document. Read it in full at the start of every continuation session, then resume at the first unchecked phase.  
**Created:** 2026-12-15  
**User decision:** Change the whole app UI/theme to a Spotify-style **Immersive** look based on Revera. **Do not use or recreate Revera's Classic look.**

## Continuation rules

1. Read this file before making any code change.
2. Find the first unchecked phase under **Implementation phases** and work only on that phase.
3. Work in small, reviewable steps. Keep the app compiling after every meaningful change.
4. Update checkboxes, **Current status**, and **Change log** before ending a session.
5. If a decision is not covered here, prefer Revera's Immersive source behaviour over intuition, then record the decision in **Decision log**.
6. Do not delete or bypass old UI until its Immersive replacement reaches feature parity.
7. Do not remove user functionality to make the UI simpler. Relocate it.
8. Do not copy Revera/Kotlin/BitChord source code, images, fonts, or other assets into this Flutter app. Adapt Revera's visual language independently; it is GPL-3.0. Liquidum is a separate MIT-licensed reference: its source may be reused or adapted, provided the copyright and MIT permission notice are retained in distributed copies or substantial portions.

## Reference

- Repository: <https://github.com/caruno-git/Revera>
- Pinned reference commit: [`a440e9d91e477d041c7d065024aaec7417a4d85e`](https://github.com/caruno-git/Revera/commit/a440e9d91e477d041c7d065024aaec7417a4d85e) (2026-12-13)
- Immersive home screenshot: <https://github.com/caruno-git/Revera/blob/a440e9d91e477d041c7d065024aaec7417a4d85e/docs/screenshots/immersive-home.jpg>
- Immersive player screenshot: <https://github.com/caruno-git/Revera/blob/a440e9d91e477d041c7d065024aaec7417a4d85e/docs/screenshots/immersive-player.jpg>

Primary reference files at the pinned commit:

| Area | Revera source |
| --- | --- |
| Tokens | `base/app/src/main/java/com/music/spotui/ui/immersive/ImmersiveTheme.kt` |
| Glass | `base/app/src/main/java/com/music/spotui/ui/immersive/shell/ImmersiveGlass.kt` |
| Motion | `base/app/src/main/java/com/music/spotui/ui/immersive/motion/ImmersiveMotion.kt` |
| Tabs | `base/app/src/main/java/com/music/spotui/ui/immersive/shell/ImmersiveTabBar.kt` |
| Top bar/chrome | `base/app/src/main/java/com/music/spotui/ui/immersive/shell/ImmersiveTopBar.kt`, `ImmersiveChrome.kt` |
| Mesh backdrop | `base/app/src/main/java/com/music/spotui/ui/look/MeshGradient.kt` |
| Player | `base/app/src/main/java/com/music/spotui/ui/immersive/player/ImmersivePlayer.kt` |
| Lyrics/queue | `base/app/src/main/java/com/music/spotui/ui/immersive/lyrics/ImmersiveLyricsPanel.kt`, `ImmersiveQueuePanel.kt` |
| Home | `base/app/src/main/java/com/music/spotui/ui/immersive/screens/ImmersiveHomeScreen.kt` |
| Search/library | `base/app/src/main/java/com/music/spotui/ui/immersive/screens/ImmersiveSearchScreen.kt`, `ImmersiveLibraryScreen.kt` |
| Sheets | `base/app/src/main/java/com/music/spotui/ui/immersive/sheets/` |

The screenshots were linked but not visually inspected when this plan was authored; the tokens and behaviour below were derived from Revera's written source and documentation. A future session with image support should compare screenshots before final visual sign-off.

## Target design

### Design intent

Dark, cinematic, artwork-driven, and immersive:

- Black page surfaces; artwork palette bleeds behind content.
- Large bold greeting/titles; compact muted metadata.
- Rounded cover art and cards.
- Floating frosted/liquid-glass chrome instead of heavy app bars and docks.
- Three primary mobile destinations: **Home**, **Library**, **Search**.
- Full player occupies the screen with a large cover, dynamic tint, lyrics/queue panels, and minimal chrome.

### Tokens to implement in Flutter

Create a single token/theme source; components must not hard-code these values.

| Token | Value |
| --- | --- |
| Page | `#000000` |
| Raised surface | `#1C1C1E` |
| Glass fill fallback | `#2C2C34` at `0.88` alpha |
| Glass tint (lightweight surfaces) | `#1C1C22` at `0.42`; large glass `0.60` |
| Glass edge | white at `0.12` alpha |
| Separator | white at `0.10` alpha |
| Text primary | white |
| Text secondary | white at `0.60` alpha |
| Text tertiary | white at `0.38` alpha |
| Accent default | `#FF4F7B` |
| Destructive | `#FF453A` |
| Cover small / medium / large radius | `6` / `10` / `14` |
| Card / button radius | `14` |
| Gutter | `20` |
| Row height | `60` |
| Bottom chrome clearance | `170` |
| Floating tab bar max width | `440` |

Typography target: Inter-style, using the already-declared `google_fonts` dependency (`GoogleFonts.inter`) rather than adding a package. Poppins should be replaced in Immersive surfaces, not necessarily removed from untouched legacy screens until cleanup.

| Style | Size / line height | Weight |
| --- | --- | --- |
| Large title | `32 / 38` | bold |
| Title | `22 / 28` | bold |
| Headline | `20 / 25` | semibold |
| Body | `16 / 21` | regular |
| Body strong | `16 / 21` | semibold |
| Subhead | `14 / 19` | regular, secondary |
| Caption | `12 / 16` | regular, secondary |
| Lyric | `30 / 36` | bold |

Motion target:

- Fade `150ms`; medium `320ms`; long `420ms`; tint `600ms`; sheet tint `400ms`.
- Page transition `380ms`: incoming slides from the right, outgoing slides left by one third; tabs cross-fade.
- Press: stiff spring, no wobble.
- Glass/selection: damped spring with slight overshoot.
- Full player: critically damped slide with a soft landing.
- Respect `reduceEffects`/reduce-motion by snapping and using flat glass.

## Current app map

- Framework: Flutter/Dart, Provider + GetIt, Hive/SharedPreferences, easy_localization.
- App root: `lib/main.dart` (`MaterialApp` around line 632; app-wide background in the global builder).
- Responsive root switch: `lib/features/main_screen/router/display_route.dart`.
- Mobile shell: `lib/features/main_screen/presentation/screens/mobile_screen.dart`.
- Desktop shell: `lib/features/main_screen/presentation/screens/desktop_screen.dart`.
- Full player: `lib/features/main_screen/presentation/screens/full_player_screen.dart`.
- Theme: `lib/core/theme/app_theme.dart`.
- Colours/dimens/text: `lib/core/constants/app_colors.dart`, `app_dimens.dart`, `app_text_styles.dart`.
- Theme setting: `lib/core/providers/settings_provider.dart`.
- Appearance UI: `lib/features/settings/presentation/widgets/appearance_settings_section.dart`.
- Existing glass: `lib/core/widgets/liquid_glass.dart`, `lib/core/widgets/glass_modal.dart`.
- Existing background: `lib/core/widgets/animated_app_background.dart`.
- Player widgets: `lib/features/player/presentation/widgets/`.
- Shared components: `lib/shared/components/`.
- Theme test: `test/app_theme_test.dart`.

## Integration approach

Build Immersive replacements beside the existing UI, then switch the responsive root only after parity.

Proposed files:

```text
lib/core/immersive/immersive_tokens.dart
lib/core/immersive/immersive_theme.dart
lib/core/immersive/immersive_backdrop.dart
lib/core/immersive/immersive_glass.dart
lib/core/immersive/immersive_components.dart
lib/features/main_screen/presentation/screens/immersive_mobile_screen.dart
lib/features/main_screen/presentation/screens/immersive_desktop_screen.dart
lib/features/player/presentation/screens/immersive_full_player_screen.dart
```

Keep existing Provider state, audio services, localization keys, repositories, and content routing wherever possible. This is a presentation-layer migration.

## Navigation mapping

Mobile:

- Primary tabs: Home, Library, Search.
- Home tab pill + Library tab pill inside one floating glass capsule; Search as a separate circular glass control, matching Revera Immersive.
- Profile moves from a tab to the profile disc in the floating Home/top header.
- Podcasts move into Home facets and/or a Library chip; keep a reachable entry point.
- Player mini bar floats above the tab chrome; scrolling content reserves `bottomDockClearance`/Immersive bottom chrome.
- Re-tapping a primary tab returns to its root and scrolls to top; keep each tab's scroll state.
- Sub-pages (album, artist, playlist, podcast, settings) push normally and hide/minimize the bottom chrome where appropriate.

Desktop/tablet:

- Revera is Android-only, so adapt Immersive principles rather than copying Classic Android.
- Use a dark left rail, compact top navigation/actions, a main content area with subtle artwork-tinted gradient, and a persistent bottom now-playing bar.
- Move Trending, Playlists, Artists, Settings, Downloads, and Stats into rail/menu entries so no feature is lost.
- Collapse the rail to icons at narrow widths; centre content at very large widths.

## Implementation phases

### Phase 0 G�� Baseline and guardrails

- [x] Confirm `flutter analyze` and `flutter test` are clean before changes. Analyze clean; test suite reached `+236` then hung at teardown (pre-existing baseline).
- [x] Record current Flutter version (`flutter --version` or the project's pinned FVM version). Flutter 3.47.7 stable, Dart 3.13.5.
- [x] Capture baseline screenshots/recordings of mobile Home, Search, Library, full player, and desktop shell if a device/emulator is available. N/A: no Android device or emulator; only Windows/Chrome/Edge available.
- [x] Create the `lib/core/immersive/` files with tokens only; do not wire them into screens yet. Created `immersive_tokens.dart`; no screen imports changed.

### Phase 1 G�� Theme and surface foundation

- [x] Add `ImmersiveTokens` with the colour, radius, spacing, typography, and motion values above.
- [x] Extend `AppTheme` with an Immersive theme that keeps the transparent scaffold and glass-friendly dialogs/sheets.
- [x] Preserve `MusiXAccent` propagation; make `#FF4F7B` the default while still honouring a saved user accent.
- [x] Add optional artwork-palette accent support with user accent/fallback precedence.
- [x] Switch Immersive typography to Inter while leaving legacy screens functional.
- [x] Update `test/app_theme_test.dart` and add token tests as needed.
- [x] Run `dart format`, `flutter analyze`, `flutter test` (`flutter test` is limited to the theme/palette files here; the full suite has a pre-existing teardown hang).

### Phase 2 G�� Immersive chrome and glass

- [x] Implement `ImmersiveGlass` wrappers using/extending `LiquidGlass` with dark tint, stronger saturation, thin rim, and soft shadow (standalone wrapper, legacy glass untouched).
- [x] Implement a floating top bar: large greeting/title, notification/what's-new action, profile disc, collapse on scroll.
- [x] Implement the floating three-tab bar: Home/Library pill with sliding selection, separate Search circle, max width `440`, inset `6`, icon `22`, label `10`.
- [x] Implement a glass mini player above the tab bar.
- [x] Ensure `reduceEffects` disables blur/saturation and snaps motion.
- [x] Verify bottom clearance on all scrollable pages (`ImmersiveBottomClearance` token widget; page wiring happens with each Immersive screen).

### Phase 3 G�� Immersive Home

- [x] Build `ImmersiveHomeScreen` using existing `HomeScreenProvider`, `PersonalizedRecommendationProvider`, `TrendingProvider`, `PodcastProvider`, and existing queue/content-routing services.
- [x] Header: time-based greeting with `home` fallback, bell/shortcut, profile disc, and scroll collapse.
- [x] Facet pills for All/Music/Podcasts/Audiobooks using localized labels and existing content-type filters.
- [x] Shortcut grid: two columns on phones, three/four on wider layouts, 56px rounded artwork, accent text when playing.
- [x] First content section: hero carousel with large rounded cards, scrim title/subtitle, peeking next card, and page dots.
- [x] Remaining sections: square shelves for content/songs and circular artwork for artists.
- [x] Preserve pull-to-refresh, lazy shelf building/cached artwork, long-press song menus, and playing-context highlighting. Existing data source has no further pagination endpoint.
- [x] Add skeleton/empty/error states in the same visual language.

### Phase 4 G�� Search and Library

- [x] Build Immersive Search: floating search field, recent/top/genre chips, results as rows/shelves, keyboard-safe layout.
- [x] Build Immersive Library: filters/chips, sort control, pinned items, grid/list toggle if supported, playlists/albums/artists/podcasts. Pinned items are N/A: the current library has no pin model or pin action.
- [x] Move profile and podcast entry points into their new locations.
- [x] Preserve all existing actions: create playlist, pin, sort, remove, download, share, and navigation. Pin is N/A as above; song options/long-press menus are wired in Immersive Home and Search.
- [x] Apply Immersive styling to artist/album/playlist/podcast detail headers and shelves. Artist header/shelves, song/album list screens, playlist-album header/actions/suggestions, and podcast detail chrome now use Immersive tokens and glass.

### Phase 5 G�� Full player, backdrop, lyrics, and queue

- [x] Build `ImmersiveFullPlayerScreen` as a full-height glass sheet over black.
- [x] Add a `32px` dismiss strip/handle with drag-to-close and velocity-aware release.
- [x] Add artwork-palette mesh backdrop with slow drift; disable drift under reduce-motion.
- [x] Large rounded cover (`8px` corners), subtle step-back on pause, optional full-screen cover sizing from existing settings. No separate full-screen sizing setting exists; artwork size adapts to available layout constraints.
- [x] Accent/tint animates from artwork over `600ms`.
- [x] Credits row with title, artist, like, and more actions.
- [x] Scrubber, transport, shuffle/repeat, volume, and bottom rows for lyrics/devices/queue.
- [x] Add cover swipe to change tracks only if it does not conflict with vertical dismiss/scroll.
- [x] Lyrics/queue panels transition the cover into a `60px` header over `420ms` on narrow layouts; wide layouts retain a reduced `220px` cover alongside the panel, and controls remain stable.
- [x] Word-by-word lyrics where timing exists; line-by-line fallback; large bold active line with swept highlighting.
- [x] Queue supports reorder/remove using existing provider state.
- [x] Keep podcast player behaviour intact; restyle in the same language rather than replacing functionality.

### Phase 6 G�� Sheets, settings, onboarding, and shared components

- [~] Restyle bottom sheets/dialogs with Immersive glass, rounded `14` cards, white separators, and destructive red. (core sheet/dialog primitives + key player/share sheets updated)
- [~] Apply to song options, add-to-playlist, sleep timer, devices/audio output, lyrics appearance, and more sheet. (song options, add-to-playlist, sleep timer, volume, queue, more/player-more, video-mode dialog updated; no dedicated lyrics-appearance/devices-audio-output sheet components found)
- [x] Update appearance settings: immersive-only dark, accent picker, artwork-accent toggle, reduce-effects label; Light/Auto selectors removed.
- [x] Remove the onboarding theme choice screen and enter setup directly in Immersive dark.
- [~] Restyle shared list tiles, empty states, snackbars, shimmers, and connectivity banners. (connectivity banner, snackbar, song list tile/empty-state button radius pass, and main shimmers tokenized; remaining legacy surfaces may still exist)
- [x] Keep all translations via `easy_localization`; add new keys rather than hard-coded strings.

### Phase 7 G�� Desktop/tablet shell (deferred; mobile-only app)

- [ ] Build `ImmersiveDesktopScreen` beside the existing desktop shell.
- [ ] Dark left rail with grouped primary/secondary destinations and collapsed icon mode.
- [ ] Top bar with back/forward and account/profile controls.
- [ ] Main area with black base and restrained artwork-tinted gradient; no purple/blue particle background.
- [ ] Persistent bottom now-playing bar; full player opens as overlay/route.
- [ ] Ensure all ten existing desktop destinations remain reachable.
- [ ] Verify widths at `600`, `720`, `800`, `900`, `1200`.

### Phase 8 G�� Switchover and cleanup

- [x] `display_route.dart` uses the Immersive shell for narrow mobile layouts.
- [x] Mobile full-player entry points use the Immersive player.
- [x] The legacy floating dock is no longer used by the mobile route; retain its
  source until a separately scoped desktop migration.
- [x] Use the artwork palette backdrop on mobile while retaining the existing
  animated background on desktop/web. The animation picker is hidden on mobile;
  its stored preference and non-mobile UI remain unchanged.
- [-] Release-facing `TODO.md`, `README.md`, and `RELEASE_NOTES.md` updates were
  not requested.
- [x] Full verification passed: formatting, `flutter analyze`, `flutter test`
  (+432), and `flutter build apk --debug`.
- [x] Record mobile switchover completion; Phase 6 shared-surface work remains
  tracked in the Liquid Glass plan.

## Acceptance criteria

- The app always opens to an Immersive dark, black-based Home with floating glass chrome; there is no Light/System theme mode.
- Mobile primary navigation is Home/Library/Search; profile and podcasts are still reachable.
- Full player is artwork-driven with dynamic tint, lyrics/queue panels, and drag-to-close.
- Revera Classic elements are absent from main surfaces: no purple/blue particle background, no classic card stack, no five-tab glass dock.
- Existing songs, playback, downloads, podcasts, playlists, settings, localization, and desktop pages still work.
- `reduceEffects`/reduce-motion has a visible, consistent effect.
- `flutter analyze` reports zero issues; `flutter test` passes; debug build succeeds.
- Screenshots/recordings are attached to the PR as required by `CONTRIBUTING.md`.

## Verification commands

Use the pinned Flutter version. If FVM is available, prefix with `fvm`:

```bash
dart format .
flutter analyze
flutter test
flutter build apk --debug
```

Do not commit unless the user explicitly asks.

## Current status

- Planning: complete
- Implementation: in progress
- Current phase: Phase 5 and the mobile portion of Phase 8 are complete. Remaining Phase 6 sheets and controls are being migrated selectively in `docs/liquid-glass-integration-plan.md`; Phase 7 remains out of scope.
- Blockers: no Android device/emulator for mobile visual capture; desktop/web cleanup deferred to a separate branch
- Last verified: full `flutter test` passed (+432), `flutter analyze` passed, and `flutter build apk --debug` succeeded after the mobile Liquidum sheet/player-chrome integration.
- Initial baseline: `flutter analyze` clean (108.5s); the first `flutter test`
  run stalled at `+236` during teardown. The latest full suite passed `+432`
  tests in 40 seconds, so the earlier stall has not recurred.
- Phase 0 verification: `dart format` clean; `flutter analyze` clean (24.5s).
- Phase 1 verification: `dart format` clean; `flutter analyze` clean (84.9s); theme/palette tests `+19` passed. Google Fonts test fallback logs font load errors because runtime fetching is disabled, but tests pass.
- Phase 2 verification: `dart format` clean; `flutter analyze` clean (21.9s); theme/palette/component tests `+23` passed.
- Phase 3 verification: `dart format` clean for changed files; `flutter analyze` clean (18.6s); theme/palette/component/home tests `+28` passed. Google Fonts fallback logs remain non-fatal.
- Phase 4 verification: `dart format` clean on touched files; `flutter analyze` clean (44.0s); theme/palette/component/home/search/library tests passed (32/32). Google Fonts fallback logs remain non-fatal.

## Decision log

| Date | Decision | Reason |
| --- | --- | --- |
| 2026-12-15 | Use Revera Immersive, never Classic | Explicit user request |
| 2026-12-15 | Pin Revera at `a440e9d...` | Stable reference for future sessions |
| 2026-12-15 | Build beside legacy UI, switch at the end | Avoid leaving the app broken across long sessions |
| 2026-12-15 | Mobile tabs become Home/Library/Search | Matches Revera Immersive; profile/podcasts are relocated, not removed |
| 2026-12-15 | Adapt design only; do not copy GPL source or assets | Licence safety |
| 2026-12-18 | Add new Immersive Home labels to the English catalog and rely on `fallbackLocale: en` | Keeps strings localized without rewriting every locale |
| 2026-12-19 | Switch the app theme to Immersive light/dark now that the mobile shell and Search/Library are wired | Keeps new and legacy surfaces visually consistent while the rest of the migration continues |
| 2026-12-19 | Treat pinned items as N/A in Immersive Library | The current library data model has no pin state or pin action; do not invent persistence during a presentation-layer migration |
| 2026-12-20 | Remove Light/Dark/System theme functionality and keep Immersive dark only | Explicit user request; the app is mobile-only for this phase |
| 2026-12-20 | Defer desktop/tablet Immersive shell and desktop/web code removal to a separate branch | Explicit user correction; do not add an Immersive desktop screen in this branch |

## Change log

| Date | Session work | Files changed |
| --- | --- | --- |
| 2026-12-15 | Created this source-of-truth plan from the local Flutter app and Revera's pinned Immersive source | `docs/immersive-ui-redesign.md` |
| 2026-12-15 | Ran baseline checks; analyze was clean, tests did not terminate after `+236` | no code changes |
| 2026-12-15 | Phase 0: recorded Flutter 3.47.7, confirmed no Android emulator, added isolated Immersive tokens | `lib/core/immersive/immersive_tokens.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-18 | Phase 1: Immersive theme/tokens, rose default accent, artwork-accent provider support, Inter typography, and tests | `lib/core/constants/app_colors.dart`, `lib/core/immersive/immersive_palette.dart`, `lib/core/providers/settings_provider.dart`, `lib/core/theme/app_theme.dart`, `test/app_theme_test.dart`, `test/immersive_palette_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-18 | Phase 2: reusable Immersive glass, top bar, Home/Library/Search tab bar, mini-player host, bottom chrome/clearance, and widget tests | `lib/core/immersive/immersive_glass.dart`, `lib/core/immersive/immersive_components.dart`, `lib/core/immersive/immersive_mini_player.dart`, `test/immersive_components_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-18 | Phase 3: Immersive Home screen with greeting header, facet pills, shortcut grid, hero carousel, square/circular shelves, podcast/audiobook facets, and state views | `assets/translations/en.json`, `lib/features/home/presentation/screens/immersive_home_screen.dart`, `lib/features/home/presentation/widgets/immersive_home_widgets.dart`, `test/immersive_home_widgets_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-19 | Phase 4: Immersive Search/Library screens and widgets; mobile shell wired to Home/Library/Search; playlist grid/list toggle; search routed through `ContentRouter` | `assets/translations/en.json`, `lib/features/search/presentation/screens/immersive_search_screen.dart`, `lib/features/search/presentation/widgets/immersive_search_widgets.dart`, `lib/features/library/presentation/screens/immersive_library_screen.dart`, `lib/features/library/presentation/widgets/immersive_library_widgets.dart`, `lib/features/main_screen/presentation/screens/immersive_mobile_screen.dart`, `lib/features/main_screen/router/display_route.dart`, `test/immersive_search_widgets_test.dart`, `test/immersive_library_widgets_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-19 | Phase 4: app-wide Immersive theme, Phase 4 status updates, and bottom-clearance fixes for playlist/podcast lists | `lib/main.dart`, `lib/features/playlists/presentation/screens/playlists_screen.dart`, `lib/features/podcasts/presentation/screens/podcasts_screen.dart`, `lib/features/podcasts/presentation/screens/podcast_detail_screen.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-19 | Phase 4: Immersive detail surfaces and podcast header/about card; restored the full source-of-truth plan | `lib/features/artist/presentation/screens/artist_content.dart`, `lib/features/playlist_album_content/presentation/screens/playlist_album_content_screen.dart`, `lib/features/podcasts/presentation/screens/podcast_detail_screen.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-19 | Phase 4: search song long-press/options parity using the existing song options sheet | `lib/features/search/data/search_screen_services.dart`, `lib/features/search/presentation/screens/immersive_search_screen.dart`, `lib/features/search/presentation/widgets/immersive_search_widgets.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-19 | Phase 4: complete Immersive detail headers/shelves for artist, album, playlist, and podcast surfaces | `lib/features/artist/presentation/screens/artist_content.dart`, `lib/features/artist/presentation/screens/popular_songs_list_screen.dart`, `lib/features/artist/presentation/widgets/album_list.dart`, `lib/features/artist/presentation/widgets/artist_song_list_tile.dart`, `lib/features/playlist_album_content/presentation/screens/playlist_album_content_screen.dart`, `lib/features/podcasts/presentation/screens/podcast_detail_screen.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-20 | Force immersive-only dark theme, remove theme selectors/onboarding chooser, and restyle settings/profile surfaces | `lib/main.dart`, `lib/core/providers/settings_provider.dart`, `lib/core/theme/app_theme.dart`, `lib/features/settings`, `lib/features/profile`, `lib/features/onboarding`, `lib/features/main_screen`, `lib/features/player`, `lib/features/downloads`, `docs/immersive-ui-redesign.md` |
| 2026-12-20 | Reviewed the current Phase 5 implementation and marked the existing full-player, lyric, queue, and podcast work complete; recorded responsive-cover exceptions | `docs/immersive-ui-redesign.md` |
