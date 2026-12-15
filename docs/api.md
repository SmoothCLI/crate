# Queue API

The web UI is built on a JSON API under `/api`, and the same API is available to
scripts and apps. Unlike the read-only [Subsonic API](subsonic.md), this one acts
as the owner: it can inspect links, queue downloads, edit tags and settings, and
read or stream the library.

## Authentication

`/admin → System → App API` shows a generated **API key**. Send it with any of:

| Where | Shape |
|---|---|
| Header (preferred) | `Authorization: Bearer <key>` |
| Header | `X-API-Key: <key>` |
| Query string | `?apiKey=<key>` |

The query form exists for URLs a browser loads directly, such as
`GET /api/jobs/:id/file/:i` or the `/api/stream` event stream from `EventSource`.
Headers keep the key out of access logs and browser history.

The key grants **owner** access: it can queue and delete jobs, change settings,
read the library and download files. Treat it like the owner password. Regenerate
it in `/admin`, or with `PUT /api/settings` and `{"apiKeyReset": true}`, to revoke
old clients; existing browser sessions are unaffected.

The app key is separate from the Subsonic API key. The Subsonic key only opens
the read-only `/rest` API, and the app key does not open `/rest`.

An invalid key answers `401` with `{"error": "Invalid API key."}`. When API key
credentials are present they take priority over the session cookie.

### CORS

`/api/*` answers CORS preflights and sends `Access-Control-Allow-Origin: *`, so a
browser app on another origin can call it. Key-authenticated calls do not rely on
cookies, so the wildcard grants nothing without the key itself.

## Quick start

```sh
BASE=https://your-host
KEY=<your app API key>

# Library overview
curl -H "Authorization: Bearer $KEY" "$BASE/api/library"

# Recent jobs
curl -H "X-API-Key: $KEY" "$BASE/api/jobs"

# Live queue (Server-Sent Events)
curl -N "$BASE/api/stream?apiKey=$KEY"
```

Queueing a link takes three steps: `POST /api/inspect` to see what the link
contains, `POST /api/plan` with edits and a selection to preview paths and
conflicts, and `POST /api/jobs` to queue the download.

```sh
curl -X POST "$BASE/api/inspect" \
  -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" \
  -d '{"url":"https://soundcloud.com/artist/track"}'
```

## Endpoints

Public (no key needed): `GET /api/health`, `GET /api/me`, `GET /api/time`,
`GET/POST /api/setup`, `POST /api/login`, `POST /api/login/2fa`,
`POST /api/logout`, `POST /api/guest`, `GET/PUT /api/guest/settings`, and
`GET /api/covers/:file` (unguessable uploaded cover names fetched by the
downloader).

With the app key:

| Endpoint | What it does |
|---|---|
| `POST /api/inspect` | Read a link: title, tracks, metadata defaults, cover |
| `POST /api/plan` | Preview target paths and conflicts for a selection |
| `GET /api/jobs` | List the queue and job history |
| `POST /api/jobs` | Queue an inspected link (`url`, `kind`, `selection`, `rows`, tags, format, quality, LUFS, `policy`) |
| `GET /api/stream` | Server-Sent Events: `jobs` snapshot, `job` updates, `remove` |
| `POST /api/jobs/:id/cancel` | Stop a queued or running job |
| `POST /api/jobs/:id/retry` | Retry a failed or cancelled job |
| `DELETE /api/jobs/:id` | Remove a job from the list |
| `PATCH /api/jobs/:id/tags` | Rewrite title, artist, album and genre inside finished files |
| `GET /api/jobs/:id/file/:i` | Download a finished library file |
| `GET /api/jobs/:id/stream/:i` | Encode and stream a guest stream job's track |
| `GET /api/library` | Library counts, size, free space and writability |
| `GET /api/library/browse` | Browse or search the library (`q`, `artist`, `album`, `sort`) |
| `GET /api/library/track` | Stream a library file with `Range` support |
| `GET /api/library/cover` | Cover for an album folder (`dir`) |
| `GET /api/library/health` | Structural problems in the library folders |
| `POST /api/library/health/prune` | Remove empty folders found by the health scan |
| `GET /api/library/duplicates` | Audio duplicates from the fingerprint cache |
| `POST /api/library/duplicates/scan` | Fingerprint a batch of files |
| `POST /api/library/duplicates/remove` | Delete one duplicate file |
| `GET /api/history` | Finished owner jobs |
| `GET /api/artists`, `GET /api/genres` | Library artist names and the genre vocabulary |
| `GET/PUT /api/settings` | Read settings, or update them (and rotate credentials) |
| `GET /api/settings/export` | Download a settings backup without secrets |
| `POST /api/settings/import` | Import a settings backup |
| `PUT/DELETE /api/cookies` | Paste or remove a `cookies.txt` jar for signed-in sources |
| `GET /api/diagnostics` | yt-dlp, ffmpeg, script and Node versions, disk space |
| `POST /api/tools/ytdlp/update` | Download and swap in the current yt-dlp release |
| `POST /api/webhook/test` | Send a test notification to the stored webhook |
| `POST /api/covers` | Upload custom cover art (raw image bytes) |
| `PUT /api/admin/look` | Change the `/admin` appearance |
| `GET /api/2fa`, `POST /api/2fa/setup`, `POST /api/2fa/enable`, `POST /api/2fa/disable` | Two-factor status and setup |
| `POST /api/stats/reset` | Zero the public guest counter |

Error responses are JSON with an `error` string. Expect `400` for bad input, `401`
for a missing or invalid key, `403` for guest-only refusals, `404` for unknown
jobs or files, `409` for a conflicting state, `429` for limits, and `502` when the
downloader cannot read a link.

`GET /api/stream` is a long-lived `text/event-stream` response. The server sends
an `X-Accel-Buffering: no` header, and a reverse proxy should have buffering off
for it - see [reverse-proxy.md](reverse-proxy.md).
