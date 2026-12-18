# Cante

*Pronounced /ˈkɐ̃tʃi/ ("KAHN-chee") — Portuguese for "sing!" (imperative of *cantar*).*

Cante shows the current lyric line from Spotify or macOS Now Playing in a floating macOS desktop overlay, with the next line underneath.

![Cante overlay demo](docs/demo.gif)

## Install

### Homebrew (recommended)

Cante is published as a Homebrew tap. Apple Silicon only.

```sh
brew install squiter/cante/cante
```

Upgrade later with `brew upgrade cante`. Tap source: [squiter/homebrew-cante](https://github.com/squiter/homebrew-cante).

### Manual download

Cante also ships as a macOS command-line bundle on GitHub Releases.

1. Open the [Releases page](https://github.com/squiter/cante/releases).
2. Download the latest `cante-...-macos-...tar.gz` archive.
3. Download the matching `.sha256` file if you want to verify the archive.
4. Unpack the archive.

```sh
tar -xzf cante-*-macos-*.tar.gz
cd cante-*-macos-*
```

Keep the included binaries together in the same folder:

```text
cante
cante-overlay
cante-spotify
cante-now-playing
cante-lyrics
```

The manual-download binaries are not notarized, so macOS Gatekeeper blocks them by default with a "cannot be opened because the developer cannot be verified" message. Remove the quarantine flag once after unpacking:

```sh
xattr -dr com.apple.quarantine cante cante-overlay cante-spotify cante-now-playing cante-lyrics
```

Run this from inside the unpacked release folder. After that the binaries launch normally. Homebrew installs do not need this step.

## Run Cante

Start Spotify or a browser player that appears in macOS Now Playing, then run:

```sh
cante run
```

By default Cante auto-selects the active source. Spotify is preferred when it is actively playing; otherwise Cante tries macOS Now Playing for browser-based players such as `music.youtube.com`.

When using Spotify for the first time, macOS may ask for permission to let Cante control Spotify. Allow it so Cante can read the current track and playback position.

To force browser-based YouTube Music through macOS Now Playing, run:

```sh
cante run --source now-playing
```

To force Spotify, run:

```sh
cante run --source spotify
```

(If you installed manually, run `./cante run` from the unpacked folder.)

By default `cante run` detaches into the background, returns your terminal, and writes output to `~/Library/Logs/cante.log`. The overlay supervisor pid is recorded in `/tmp/cante.pid`.

While running, Cante adds a music note icon to the macOS menu bar so you can toggle the overlay on/off, switch themes and sizes live, toggle single-line / text shadow / click-through modes, clear the lyrics cache, open Settings, or quit Cante.

The overlay can be dragged around the screen. By default, clicking the `x` button hides the overlay while keeping Cante in the menu bar (configurable in **Settings…** to quit Cante instead). To stop everything from a terminal:

```sh
cante stop
```

Pass `--foreground` (or `-f`) to keep cante attached to the current terminal — useful for debugging, since output goes to the terminal and Ctrl-C stops everything:

```sh
cante run --foreground --debug
```

Clear cached lyrics:

```sh
cante clear-cache
```

Check the installed version:

```sh
cante --version
```

Run with debug logs:

```sh
cante run --debug
```

Run in click-through mode:

```sh
cante run --click-through
```

In click-through mode, the overlay ignores mouse events, so the close button and dragging are disabled. You can toggle it back off from the menu bar item, or stop Cante with `cante stop`.

## Menu Bar & Settings

Clicking the `♪` icon in the macOS menu bar lets you control Cante without touching the terminal:

- **Show / Hide Overlay** — toggle the lyrics window without stopping playback sync.
- **Center Horizontally** — align the overlay to the horizontal center of its current display while keeping its vertical position.
- **Theme** — switch live between `Glass Dark`, `Glass Light`, `Solid Dark`, `Solid Light`, and `Clear` (text-only with shadow).
- **Size** — resize live between `Small`, `Medium`, and `Large`.
- **Single-Line Mode**, **Text Shadow**, **Click-Through** — toggle readability and interaction modes live.
- **Clear Lyrics Cache** — remove cached LRCLIB responses immediately.
- **Settings…** — choose whether the overlay `x` button hides the overlay or quits Cante, and toggle **Start Cante at login** (manages a user LaunchAgent at `~/Library/LaunchAgents/com.squiter.cante.plist`).

Changes made from the menu bar or Settings are saved automatically to `~/.config/cante/config.json`.

## Customize The Overlay

Every menu bar option is also available via CLI flags:

- `--theme glass-dark|glass-light|solid-dark|solid-light|clear` chooses the visual theme. Default is `glass-dark`.
- `--text-shadow` adds a halo around the lyric text so it stays legible over bright backgrounds.
- `--opaque` / `--no-opaque` legacy shorthand that switches between solid and glass palettes.
- `--size small|medium|large` scales the whole overlay — fonts, padding, and box dimensions — together. Default is `medium`.
- `--single-line` hides the second (next-lyric) line for a more compact box; loading and missing-lyrics status are folded into the main line.
- `--click-through` ignores mouse events on the overlay.

All toggles default to off and can be forced off with the `--no-*` variant (`--no-text-shadow`, `--no-opaque`, `--no-single-line`, `--no-click-through`):

```sh
cante run --theme solid-dark --text-shadow --size small --single-line
```

Persistent defaults live in `~/.config/cante/config.json`:

```json
{
  "overlay": {
    "theme": "glass-dark",
    "textShadow": false,
    "size": "medium",
    "singleLine": false,
    "clickThrough": false,
    "closeAction": "hide"
  }
}
```

CLI flags override the config file for that run, and any change made from the menu bar persists back to `config.json`.

## Behavior

- Shows the current lyric line and the next lyric line.
- Shows the current track while lyrics are loading.
- Fades down when synced lyrics are not available for a song.
- Caches LRCLIB synced lyrics locally so repeated songs load faster.
- Auto-selects Spotify when it is actively playing, otherwise tries macOS Now Playing.
- Floats above other windows and joins all Spaces.

## Build From Source

For development:

```sh
swift build
.build/debug/cante run
```

Release changes are tracked in [CHANGELOG.md](CHANGELOG.md).

To cut a new release, add a `## [x.y.z]` section to `CHANGELOG.md`, commit it, then run:

```sh
make release VERSION=x.y.z
```

This tags `vx.y.z`, waits for the GitHub Actions release workflow to publish the `arm64` tarball, and then updates the formula in [squiter/homebrew-cante](https://github.com/squiter/homebrew-cante) (path overridable via `HOMEBREW_CANTE_DIR`, defaults to `../homebrew-cante`).

GitHub Actions handles the actual build: it produces a `.tar.gz` archive plus a SHA-256 checksum and attaches both to the GitHub Release.

## Advanced Usage

The overlay reads from standard input, so you can drive it with your own scripts.

Run it with:

```sh
swift run cante-overlay
```

Then type a line and press Return. Each new line replaces the overlay text.

Stop a running overlay from another terminal with:

```sh
.build/debug/cante stop
```

`Ctrl-C` also works when the overlay is attached to your current terminal session.

You can also pipe timed text into it:

```sh
while true; do
  echo "You want people to love you"
  sleep 2
  echo "It's encoded in your greed"
  sleep 2
done | swift run cante-overlay
```

## Teleprompter Mode

Cante can also work as a lightweight teleprompter because the overlay reads from standard input. The simplest format is one prompt line per line:

```text
Welcome everyone, and thanks for joining.
Today I want to show what Cante can do.
Let's start with the live desktop overlay.
```

Save that as `prompt.txt`, then stream it at your own pace:

```sh
while IFS= read -r line; do
  echo "$line"
  sleep 4
done < prompt.txt | .build/debug/cante-overlay
```

If you want the smaller second line to show what comes next, use JSON Lines. Each line should be one JSON object:

```jsonl
{"current":"Welcome everyone, and thanks for joining.","next":"Today I want to show what Cante can do."}
{"current":"Today I want to show what Cante can do.","next":"Let's start with the live desktop overlay."}
{"current":"Let's start with the live desktop overlay.","next":null}
```

Then stream the file the same way:

```sh
while IFS= read -r line; do
  echo "$line"
  sleep 4
done < prompt.jsonl | .build/debug/cante-overlay
```

Plain text updates only the main line. JSON Lines can update both the main line and the smaller next line.

## Lyrics-Only Streaming

`cante-lyrics` fetches synced lyrics from LRCLIB and prints each line according to its LRC timestamp:

```sh
swift run cante-lyrics --track "ERROR" --artist "The Warning"
```

Pipe it into the overlay:

```sh
swift build
swift run cante-lyrics --track "ERROR" --artist "The Warning" | .build/debug/cante-overlay
```

This does not know any player playback position. It treats command start as song start, which is enough to validate timestamp parsing and overlay updates. For faster visual testing, skip directly to the first lyric:

```sh
swift run cante-lyrics --track "ERROR" --artist "The Warning" --skip-intro true | .build/debug/cante-overlay
```

If lyrics are visible in the terminal but not in the overlay, run the overlay with stdin logging:

```sh
swift run cante-lyrics --track "ERROR" --artist "The Warning" --skip-intro true | .build/debug/cante-overlay --debug-stdin
```

## Spotify Sync

`cante-spotify` reads the current Spotify desktop playback through macOS scripting, fetches synced lyrics from LRCLIB when the track changes, and prints the lyric line that matches Spotify's playback position.

```sh
swift build
.build/debug/cante-spotify | .build/debug/cante-overlay
```

For troubleshooting:

```sh
.build/debug/cante-spotify --debug | .build/debug/cante-overlay --debug-stdin
```

This requires the Spotify desktop app to be running. macOS may ask for permission to let Cante control Spotify.

You can also check whether Cante sees Spotify as actively playing:

```sh
.build/debug/cante-spotify --probe
```

## macOS Now Playing Sync

`cante-now-playing` reads the current macOS Now Playing item through the private MediaRemote framework. This can work with browser-based players such as YouTube Music when the browser publishes media metadata to macOS Control Center.

```sh
swift build
.build/debug/cante-now-playing | .build/debug/cante-overlay
```

Or through the top-level CLI, forcing this source:

```sh
.build/debug/cante run --source now-playing --foreground --debug
```

Because this uses a private macOS framework, it may break on future macOS releases or behave differently across browsers. If macOS reports only generic video metadata, Cante will not be able to fetch matched LRCLIB lyrics.

To inspect the raw metadata Cante can see from macOS Now Playing:

```sh
.build/debug/cante-now-playing --dump
```

You can also check whether Cante sees macOS Now Playing as actively playing:

```sh
.build/debug/cante-now-playing --probe
```

The overlay shows a loading state while lyrics are being fetched or the selected source is not actively playing. Once lyrics are available, it shows the current line and the next line underneath.

Fetched LRCLIB results are cached locally in the user cache directory, so repeated tracks avoid another network request.

Clear the lyrics cache with:

```sh
.build/debug/cante clear-cache
```
