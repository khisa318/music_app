# 1.4.0

## Added

- New mobile immersive Liquid Glass interface across navigation, mini player, player, and sheets.
- Redesigned mobile onboarding and navigation flow.

## Changed

- MusiX now uses a single immersive dark look.
- Updated app branding and default artwork to the new MusiX logo.
- Home sections are cached for faster startup.
- Search, settings, and shared surfaces were refreshed to match the immersive layout.

## Fixed

- Fixed search results being blocked by the bottom area, so items remain visible and tappable.
- Fixed mobile layout and glass navigation polish issues from the immersive redesign.
- Removed unused legacy screens and old theme remnants.

## Notes

- Built with Flutter.
- Full changelog: https://github.com/khisa318/music_app/compare/v1.3.0...v1.4.0

# 1.3.0

## Added

- The lyrics screen now keeps the display awake while it is open.
- The lyrics mini player floats over the lyrics as a see-through glass panel.

## Changed

- The podcast player sheet is now liquid glass, so the page behind it stays visible.
- The podcast sheet's queue button opens the playback queue instead of skipping ahead.
- The shell mini player hides while the podcast player sheet is open, so the two no longer overlap.
- Personalized suggestions now show music only and skip YouTube videos.
- Switching between YouTube Music and YouTube search reruns the active query automatically.

## Fixed

- Covers and remixes now play the tapped track with its own radio queue.

## Notes

- Built with Flutter.
- Full changelog: https://github.com/khisa318/music_app/compare/v1.2.5...v1.3.0

# 1.2.5

## Changed

- Replaced the Speed Dial with a "Personalized suggestion" area: responsive rows/grid using 6 tiles per section.
- Listen Again now updates immediately from playback history without manual refresh.
- Listen Again tiles use tighter spacing to match the previous Speed Dial layout.
- Removed automatic background recommendation updates; refresh via pull-to-refresh.

## Fixed

- Fixed podcast category screens where shows existed but artwork/items were invisible.
- Filtered non-song videos out of home feed carousels.
- Removed leftover Speed Dial files and references.

## Notes

- Built with Flutter.

# 1.2.0

## Added

- Added a personalized adaptive home page that learns from listening history and surfaces Listen Again, Top Artist Mixes, Discovery, Trending For You and Genre Exploration sections.
- Added podcast browsing, search, category and detail screens with an in-app podcast player.
- Added play-count, skip and completion tracking that feeds recommendations.
- Personalized sections fall back to the regular YouTube Music home sections for new users.

## Fixed

- Fixed a crash during startup that showed a white screen after the splash screen.
- Personalized home sections now generate on first launch instead of waiting for the periodic refresh.
- Personalized sections now load correctly from the local cache.
- Added the missing translations for the personalized home sections.
- Fixed a recommendation error caused by home-feed shelves mixing albums and playlists in with songs.
- Recommendations now refresh once the home feed and listening history finish loading, so played songs appear without waiting for the periodic refresh.
- New users now get trending songs from the API instead of an empty recommendation area.

## Notes

- Listening preferences are stored locally with Hive and survive app restarts.
- Built with Flutter.
- Full changelog: https://github.com/khisa318/music_app/compare/v1.1.0...v1.2.0
