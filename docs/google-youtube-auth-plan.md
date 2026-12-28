# YouTube / Spotify Session Sync (BitChord-style)

**Status:** Cookie session auth + Innertube playlist sync implemented; Android/device verification pending
**Platform:** Android first (WebView Google login or pasted browser cookies)
**Goal:** Make MusiX behave like BitChord: a persistent signed-in YouTube session that powers playback and two-way playlist sync without Google Cloud OAuth configuration, plus Spotify session import via `sp_dc`.

## Confirmed product decisions

- No cookie→OAuth conversion; Google provides no supported way to exchange a browser session for an OAuth token.
- YouTube auth uses the BitChord model: real Google session cookies + `SAPISIDHASH` signature + `WEB_REMIX` Innertube requests. Tokens are never minted or persisted.
- Two ways to establish a session:
  1. **In-app WebView sign-in** (`accounts.google.com/ServiceLogin?ltmpl=music&service=youtube&prompt=select_account&continue=https%3A%2F%2Fmusic.youtube.com%2F`), including 2FA/passkeys, capturing the cookie jar and `ytcfg` identity once redirected to `music.youtube.com`.
  2. **Paste a browser Cookie header / cookies.txt / JSON export** on the YouTube cookies screen.
- Cookies are stored encrypted at rest via `FlutterSecureStorage` (`youtube_cookie`) and restored on app start. Only the session cookie and derived non-secret identity hints (`authUser`, `pageId`, `visitorData`, `clientVersion`) are kept; no OAuth refresh tokens.
- Two-way sync for playlists; auto-sync on app start when signed in; manual sync in Settings.

## Auth / security

- Signing secret resolution uses exact cookie names (`SAPISID`, `__Secure-3PAPISID`, `__Secure-1PAPISID`), never substring matching; a valid signing secret is required before any authenticated call.
- `Authorization: SAPISIDHASH <unix_seconds>_<sha1("<unix_seconds> <signing_secret> https://music.youtube.com")>`, recomputed per request; cookies never leave the device except to Google endpoints.
- Identity headers: `Cookie`, `X-Goog-AuthUser` (from `SESSION_INDEX` or cookie, default `0`), optional `X-Goog-PageId` / `DELEGATED_SESSION_ID` for brand channels, `X-Goog-Visitor-Id`, `X-Origin: https://music.youtube.com`, `X-YouTube-Client-Name: 67`, `X-YouTube-Client-Version` from live `ytcfg` when available.
- `context.user.onBehalfOfUser` is only sent when read from a signed-in `music.youtube.com` shell (`DATASYNC_ID`), never guessed; `X-Goog-PageId` picks brand channels.
- `account/account_menu` verifies the session and supplies the signed-in name/email for the account screen.
- Disconnect clears the stored cookie, in-memory headers, sync state, and WebView cookies; imported local playlists remain unless deleted by the user.
- No client secret or Google Cloud OAuth client is required for YouTube sync. Google Sign-In / YouTube Data API v3 remains only as a legacy fallback transport for existing OAuth-linked accounts.
- Spotify uses `sp_dc` from `accounts.spotify.com/login` → `open.spotify.com`, stored encrypted; OAuth client secrets are still not embedded.

## Scope (what "mirror" means here)

### Supported (Innertube `youtubei/v1` with signed session)
- Import owned YouTube/YouTube Music playlists and their items into MusiX local library (`FEmusic_liked_playlists`, `VL<playlistId>`, continuations).
- Create local playlist in MusiX → `playlist/create` (private).
- Rename/delete local synced playlist → `browse/edit_playlist` (`ACTION_SET_PLAYLIST_NAME`) / `playlist/delete`.
- Add/remove/reorder songs → `browse/edit_playlist` (`ACTION_ADD_VIDEO`, `ACTION_REMOVE_VIDEO`, `ACTION_MOVE_VIDEO_BEFORE`). Per-entry `setVideoId` is paired with `videoId` as `setVideoId|videoId` in `remotePlaylistItemId`.
- On app start (signed in): pull remote playlists/items and reconcile with local state; push pending local changes; queue failed deletes for retry.
- Same signed cookie powers `yt_music_api.dart` (artist/home/radio/browse) and `yt_stream.dart` (YoutubeExplode manifest requests), including `SAPISIDHASH` for stream resolution.

### Explicit limitations
- Session cookies expire or can be invalidated by Google; MusiX shows a reconnect prompt and never bypasses bot checks or verification.
- Playback remains subject to YouTube availability, signature/visitor-id requirements, and rate limits.
- No background periodic sync (Android limits); auto-sync means app-start + manual refresh + sync after local mutations.
- Liked Music / YTM-only collections are mapped best-effort to their playlist IDs rather than a separate Data API surface.
- Spotify session import is future work; current Spotify OAuth remains unchanged until wired to `sp_dc`.

## Conflict rule

Unchanged from the existing merge engine:
- Synced playlists store `remotePlaylistId`, `remotePlaylistItemId` (per song entry), `localUpdatedAt`, remote snapshot fingerprint, `syncState`, and pending deletes in `app_settings.youtube_sync_state`.
- Capture remote conflicts before pushing dirty locals; push dirty locals, pull remote, merge by ID mapping; local wins on tie with non-destructive "(Conflict)" copies; partial failures never wipe local data.

## Data model changes

- `youtube_cookie` secure storage now holds a normalized Cookie header suitable for SAPISIDHASH signing; derived identity hints are cached in memory.
- `playlist_songs.remotePlaylistItemId` for Innertube-synced rows is `setVideoId|videoId` (Data API rows remain plain playlistItem IDs).
- `app_settings.youtube_connected_email` stores the account display/email hint from `account/account_menu` (no tokens).
- `app_settings.youtube_sync_state` stores pending remote playlist/item deletes.

## Work sequence

1. [x] Map existing OAuth sync and cookie wiring; study BitChord-PC and BitChord Android session auth.
2. [x] Replace OAuth-only plan with cookie session + `SAPISIDHASH` design.
3. [x] Add SAPISIDHASH/session-header helpers to `YouTubeCookieService` and `yt_music_api.dart`; sign `yt_stream.dart`.
4. [x] Add `YouTubeSyncApi` abstraction and `YouTubeInnertubeApi` implementing read/write playlist operations.
5. [x] Wire `YouTubeSyncService`, startup auto-sync, account screen, login screen, and cookie screen to the signed session.
6. [x] Add/adjust focused tests for signing secret validation, SAPISIDHASH, Innertube requests/responses, and cookie screen.
7. [ ] Run `dart format`, `flutter analyze`, focused `flutter test`, and Android device verification.

## Verification

- `dart format` touched Dart files
- `flutter analyze` passes for touched code
- focused `flutter test` for cookie/sync/API/provider tests passes
- manual sanity: paste cookies or WebView sign-in → account detected → playlists import → restart restores session and auto-syncs → local rename/add/remove/reorder mirrors to YouTube.

## Notes

- Never log cookies, SAPISIDHASH values, or secrets.
- Keep existing local playlists usable when signed out.
- This repository has no iOS target; Android verification is pending until a device is available and an Android build completes.
