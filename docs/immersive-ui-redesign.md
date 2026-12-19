# MusiX Immersive UI Redesign Plan

**Status:** Implementation in progress; Phase 4 in progress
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
8. Do not copy Revera/Kotlin/BitChord source code, images, fonts, or other assets into this Flutter app. Adapt the visual language independently. Revera is GPL-3.0; if any code is ever directly ported, preserve notices and verify license compatibility first.

## Current status

- Planning: complete
- Implementation: in progress
- Current phase: Phase 4 in progress (search/library wired to mobile shell; detail headers started)
- Blockers: no Android device/emulator for mobile baseline visual capture
- Last verified: baseline repo was clean at `d35b802`; Immersive foundation committed/pushed as `cbdc3b5`; remote Revera reference pinned at `a440e9d`.
- Baseline checks: `flutter analyze` clean (108.5s). `flutter test` reached `+236` tests and `(tearDownAll)` but did not exit within 10 minutes; treat this as a pre-existing baseline issue unless a code change introduces it.
- Phase 0 verification: `dart format` clean; `flutter analyze` clean (24.5s).
- Phase 1 verification: `dart format` clean; `flutter analyze` clean (84.9s); theme/palette tests `+19` passed. Google Fonts test fallback logs font load errors because runtime fetching is disabled, but tests pass.
- Phase 2 verification: `dart format` clean; `flutter analyze` clean (21.9s); theme/palette/component tests `+23` passed.
- Phase 3 verification: dart format clean for changed files; lutter analyze clean (18.6s); theme/palette/component/home tests +28 passed. Google Fonts fallback logs remain non-fatal.
- Phase 4 verification (partial): lutter test test/immersive_search_widgets_test.dart test/immersive_library_widgets_test.dart passed (4/4); targeted dart analyze clean on touched shell/search/library/detail files.
- Phase 4 verification (partial): `flutter test test/immersive_search_widgets_test.dart test/immersive_library_widgets_test.dart` passed (4/4); targeted `dart analyze` clean on touched shell/search/library/detail files.
- Phase 4 verification (partial): `flutter test test/immersive_search_widgets_test.dart test/immersive_library_widgets_test.dart` passed (4/4); `dart analyze` clean on touched Phase 4 shell/detail files.

## Change log

| Date | Session work | Files changed |
| --- | --- | --- |
| 2026-12-15 | Created this source-of-truth plan from the local Flutter app and Revera's pinned Immersive source | `docs/immersive-ui-redesign.md` |
| 2026-12-15 | Ran baseline checks; analyze was clean, tests did not terminate after `+236` | no code changes |
| 2026-12-15 | Phase 0: recorded Flutter 3.47.7, confirmed no Android emulator, added isolated Immersive tokens | `lib/core/immersive/immersive_tokens.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-18 | Phase 1: Immersive theme/tokens, rose default accent, artwork-accent provider support, Inter typography, and tests | `lib/core/constants/app_colors.dart`, `lib/core/immersive/immersive_palette.dart`, `lib/core/providers/settings_provider.dart`, `lib/core/theme/app_theme.dart`, `test/app_theme_test.dart`, `test/immersive_palette_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-18 | Phase 2: reusable Immersive glass, top bar, Home/Library/Search tab bar, mini-player host, bottom chrome/clearance, and widget tests | `lib/core/immersive/immersive_glass.dart`, `lib/core/immersive/immersive_components.dart`, `lib/core/immersive/immersive_mini_player.dart`, `test/immersive_components_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-18 | Phase 3: Immersive Home screen with greeting header, facet pills, shortcut grid, hero carousel, square/circular shelves, podcast/audiobook facets, and state views | `assets/translations/en.json`, `lib/features/home/presentation/screens/immersive_home_screen.dart`, `lib/features/home/presentation/widgets/immersive_home_widgets.dart`, `test/immersive_home_widgets_test.dart`, `docs/immersive-ui-redesign.md` |
| 2026-12-19 | Phase 4 (partial): added immersive search/library screens+widgets, wired immersive mobile shell, added playlist grid/list toggle, and aligned podcast/artist/playlist-album detail surfaces to immersive black | `lib/features/search/presentation/screens/immersive_search_screen.dart`, `lib/features/search/presentation/widgets/immersive_search_widgets.dart`, `lib/features/library/presentation/screens/immersive_library_screen.dart`, `lib/features/library/presentation/widgets/immersive_library_widgets.dart`, `lib/features/main_screen/presentation/screens/immersive_mobile_screen.dart`, `lib/features/main_screen/router/display_route.dart`, `lib/features/artist/presentation/screens/artist_content.dart`, `lib/features/playlist_album_content/presentation/screens/playlist_album_content_screen.dart`, `lib/features/podcasts/presentation/screens/podcast_detail_screen.dart`, `test/immersive_search_widgets_test.dart`, `test/immersive_library_widgets_test.dart`, `docs/immersive-ui-redesign.md` |

