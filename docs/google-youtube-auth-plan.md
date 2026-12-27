# Google/YouTube Two-Way Sync

**Status:** Implementation complete; focused tests pass; Android/device verification pending
**Platform:** Android first (Google Sign-In)  
**Goal:** Make MusiX behave like a mirror of YouTube playlists for a connected Google account: changes made in MusiX sync to YouTube, and YouTube changes sync into MusiX.

## Confirmed product decisions

- Two-way sync for playlists (all playlist actions).
- Auto-sync on app start when connected and authorized.
- Remove favorite-artist onboarding step and replace it with a YouTube connect step.
- Onboarding flow: connect YouTube -> Continue with Google -> choose Google account -> done (skippable).

## Scope (what “mirror” means here)

### Supported (implemented via YouTube Data API v3)
- Import owned YouTube playlists and their items into MusiX local library.
- Create local playlist in MusiX -> create YouTube playlist (when connected).
- Rename/delete local synced playlist -> update/delete YouTube playlist.
- Add/remove/reorder songs in a synced local playlist -> insert/delete/move YouTube playlist items.
- On app start (connected): pull remote playlists/items and reconcile with local state; push pending local changes.

### Not fully supported / explicit limitations
- YouTube Music-specific surfaces (Home feed, YTM Daily Mixes/recs, radio mixes, some YTM-only liked/library collections) are not fully exposed by YouTube Data API.
- Liked songs sync is best-effort only if mapped to a Data-API-accessible playlist; otherwise local liked songs remain local unless a safe mapping is added.
- Playback remains subject to YouTube availability/verification/rate limits; MusiX cannot bypass bot checks.
- No background periodic sync (Android/background limits/quotas); auto-sync means app-start + manual refresh + sync after local mutations.

## Conflict rule (decision 2)

Use merge with deterministic timestamps and IDs:
- Every synced playlist/song mapping stores `remotePlaylistId`, `remotePlaylistItemId` (per song entry), `localUpdatedAt`, remote etag/fingerprint snapshots, and `syncState` (`clean|dirty`). Pending deletes are stored separately; conflicts are preserved as local copies.
- On sync:
  1. If remote-mapped playlists are dirty, capture the remote snapshot and preserve divergent versions before pushing.
  2. Push locally dirty changes first (safe for user actions just made).
  3. Pull the latest remote snapshot and merge by ID mapping.
  4. If same item changed both sides since last sync, **local wins on tie** but keep a non-destructive conflict copy when deletion/content differs (duplicate title suffix "(Conflict)" for playlists; reinsert song for item conflicts) and log.
- If remote is missing but local is clean -> delete local mirror.
- If a dirty local playlist's remote copy is missing, preserve its content as a local-only playlist.
- If local is deleted-dirty -> delete remote (after confirming mapping exists).
- Partial failures never wipe existing local data; only apply after successful per-resource operations.

## Auth / security

- Use official Google Sign-In + YouTube Data API scopes.
- Scope: `https://www.googleapis.com/auth/youtube` (write needed for two-way playlist sync).
- Keep access tokens in memory; do not persist tokens/credentials/cookies.
- No client secrets in app; configure platform OAuth (google-services.json injected at build time, not committed).
- Disconnect clears in-memory auth and sync state; local imported content remains unless user deletes it.
- Required Google setup (fixes `Could not connect to YouTube. Check Google setup and try again.` / `GoogleSignInExceptionCode.clientConfigurationError`):
  1. Google Cloud Console: enable **YouTube Data API v3**, configure the OAuth consent screen (test users if in Testing).
  2. Create an **OAuth 2.0 Web application** client ID and an **Android** client ID for package `com.khisa318.musiX` with the debug/release signing SHA-1.
  3. Either place `google-services.json` in `android/app/` (must include a web OAuth client entry with `client_type: 3`), or build with `--dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>` (read by `lib/core/services/google_auth_config.dart` and passed to `GoogleSignIn.initialize(serverClientId: ...)`).
  4. Without either setting, Google Sign-In initialization fails on Android and sign-in cannot proceed; `YouTubeSyncService.describeAuthError` now shows these setup steps in the login page and the Settings account screen.

## Data model changes

- `saved_playlists` entries for YouTube-synced playlists gain:
  - `source`: `youtube_data_api`
  - `remotePlaylistId`
  - `remoteEtag`, `remoteSnapshotFingerprint`, and `lastSyncedTitle`
  - `syncState`, `localUpdatedAt`, `lastSyncedAt`, and `orderDirty`
- `playlist_songs` rows for synced playlists gain per-item metadata:
  - `remotePlaylistItemId` (YouTube playlistItem id)
  - `videoId`/`id`
  - `localUpdatedAt`
- `youtube_data_api_conflict` entries preserve a remote snapshot separately
  when a remote change conflicts with dirty local playlist changes.
- Locally created playlists reconcile by remote ID rather than being imported
  twice. Clean mirrors are removed when deleted remotely; dirty mirrors with
  deleted remotes are kept as local-only playlists.
- The `app_settings.youtube_sync_state` string stores pending remote
  playlist/item deletes. Access tokens are never persisted.

## Work sequence

1. [x] Inspect existing uncommitted one-way import work and plan.
2. [x] Upgrade plan + API surface to write-capable two-way sync.
3. [x] Implement YouTube Data API write/read methods (playlists/items insert/delete/update/move/list).
4. [x] Implement sync metadata + merge engine and hook into playlist provider mutations. Failed mutations remain dirty and retry; delete queues are persisted; remote divergence preserves a conflict copy.
5. [x] Replace favorite-artist onboarding step with YouTube connect step (skippable, Continue with Google, account picker).
6. [x] Add auto-sync on Android app start after the playlist library loads; keep manual sync in Settings.
7. [x] Update UI states/messages for sync/conflicts/errors.
8. [x] Add/adjust tests (API mapping, merge/sync logic, playlist provider sync metadata).
9. [~] Run analysis/tests/build diagnostics; targeted analysis and focused API/sync tests pass. Android APK and device verification remain pending.

## Files expected to change

- `docs/google-youtube-auth-plan.md`
- `lib/core/services/youtube_data_api.dart`
- `lib/core/services/youtube_sync_service.dart` (new)
- `lib/features/playlists/data/providers/playlist_album_library_provider.dart`
- `lib/features/playlist_album_content/...` (sync-aware mutations / read-only rules)
- `lib/features/onboarding/presentation/screens/intro_screen.dart`
- `lib/features/onboarding/presentation/screens/youtube_connect_onboarding_screen.dart` (new)
- `lib/features/settings/presentation/screens/youtube_account_screen.dart`
- `lib/main.dart` / startup wiring
- tests under `test/`

## Verification

- `dart format` touched Dart files
- `flutter analyze` (or targeted analyze) passes for touched code
- focused `flutter test` for YouTube API/sync/provider tests passes
- manual sanity: onboarding shows YouTube connect; connect/import works; local playlist mutation pushes; restart triggers auto-sync.

Current validation:
- `flutter analyze lib\core\services\youtube_sync_service.dart lib\features\settings\presentation\screens\youtube_account_screen.dart test\youtube_playlist_import_test.dart test\youtube_data_api_test.dart` passes.
- `flutter test --no-pub test\youtube_data_api_test.dart test\youtube_playlist_import_test.dart` passes (13 tests).
- `flutter build apk --debug` was stopped after free C: space fell during native plugin compilation; Gradle, AGP, and Kotlin notices are warnings, not the cause.
- Manual device verification remains pending while the SM A065F is off.

## Notes

- Do not collect browser cookies or automate bot checks.
- Do not log access tokens.
- Keep existing local playlists usable when not connected.
- The SM A065F is currently off. Profiling is pending until a device is
  available and an Android build can complete. This repository has no iOS target.
