# Sign in to YouTube Music in MusiX

MusiX follows BitChord's session model for YouTube Music: it uses your real
Google/YouTube Music session cookies to sign Innertube requests with
`SAPISIDHASH`, instead of requiring a Google Cloud OAuth project. No OAuth
client ID, client secret, or `google-services.json` is needed for YouTube sync.

## Option A: Sign in inside MusiX (recommended)

1. In MusiX onboarding or **Settings > YouTube Music**, tap **Connect YouTube**.
2. Sign in with your Google account in the in-app browser, including 2FA or
   passkeys if prompted.
3. When you land on YouTube Music, MusiX captures the session cookie and the
   active account/channel, verifies them with YouTube, and saves the session
   encrypted on this device.
4. Your playlists import and auto-sync on app start. If YouTube expires the
   session, reconnect the same way.

## Option B: Paste browser cookies

1. Open `https://music.youtube.com` in Chrome or Edge and sign in.
2. Export cookies for `music.youtube.com` / `.youtube.com` with a local-only
   exporter (Netscape `cookies.txt` or JSON), or copy the `Cookie` request
   header from DevTools > Network.
3. In **Settings > YouTube cookies**, paste the export and tap **Save cookies**.
4. A valid session needs a signing cookie (`SAPISID`, `__Secure-3PAPISID`, or
   `__Secure-1PAPISID`); MusiX checks for it before saving and shows a clear
   error if it is missing.
5. Cookies are encrypted in this device's secure storage and sent only to
   Google endpoints. Anyone with these cookies can access your Google session,
   so do not share them; disconnect or sign out of Google to revoke them.

## Playlist sync

- Two-way playlist sync (import, create, rename, delete, add/remove/reorder)
  runs on app start, on manual sync, and after supported local playlist edits.
- Liked Music and YouTube Music-only recommendations are best-effort; playback
  is subject to YouTube availability, verification, and rate limits. MusiX
  does not bypass bot checks.
- Disconnecting removes the stored session and sync state; imported playlists
  remain available on this device unless you delete them.

## Legacy OAuth fallback

If a build previously connected Google Sign-In with YouTube Data API v3, it
continues to work with the existing Bearer-token transport until you
disconnect. New connections use the cookie session described above.
