# Changelog

All notable changes to Cante will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project uses version tags such as `v0.1.0`.

## [Unreleased]

## [0.5.3] - 2026-12-22

### Fixed

- Normalize Homebrew Cellar executable paths to the stable `<prefix>/bin/cante` symlink when configuring the LaunchAgent, avoid pinning `.build/` dev paths when Homebrew `cante` is installed, and auto-repair stale LaunchAgent paths on startup.

## [0.5.2] - 2026-12-22

### Changed

- Overlay now starts hidden on launch (keeping only the menu bar icon visible) and opens automatically when music starts playing, hiding again when playback stops or pauses.

## [0.5.1] - 2026-12-18

### Added

- **Center Horizontally** action in the menu bar to center the overlay horizontally on its current monitor without changing its vertical position.

## [0.5.0] - 2026-12-18

### Added

- macOS menu bar item (`NSStatusItem`) for controlling Cante live: Show/Hide Overlay, Theme selector, Size selector, Single-Line Mode, Text Shadow, Click-Through, Clear Lyrics Cache, Settings…, and Quit Cante.
- Five overlay themes selectable live from the menu bar or via `--theme`: `glass-dark`, `glass-light`, `solid-dark`, `solid-light`, and `clear`.
- Settings window to configure the overlay close button (`Hide overlay` vs `Quit Cante`) and **Start Cante at login** via `~/Library/LaunchAgents/com.squiter.cante.plist`.
- Automatic persistence of menu bar and Settings changes to `~/.config/cante/config.json`, plus `--no-click-through` CLI flag.

### Changed

- Clicking the overlay `x` button now hides the overlay by default while keeping Cante running in the menu bar (configurable back to quitting in Settings).

## [0.4.0] - 2026-05-22

### Added

- Experimental macOS Now Playing source via `cante run --source now-playing`, intended for browser-based players such as YouTube Music when they publish media metadata to Control Center.
- `cante run` now auto-selects the active music source by probing Spotify first and then macOS Now Playing.
- `cante --version` / `cante -v` command for checking the running version.

## [0.3.2] - 2026-05-12

### Changed

- `cante run` now detaches into the background by default and writes output to `~/Library/Logs/cante.log`. The supervisor pid is tracked in `/tmp/cante.pid`. Pass `--foreground` / `-f` to keep cante in the current terminal (Ctrl-C still stops it).
- `cante stop` signals the background supervisor when one is recorded, which cleanly terminates the overlay and the Spotify poller. Without a supervisor it falls back to the previous overlay-only stop.

## [0.3.1] - 2026-05-12

### Fixed

- `cante` invoked from `PATH` (e.g. via Homebrew) failed to locate sibling binaries because the lookup was based on `argv[0]`. Sibling lookup now uses `Bundle.main.executableURL`, so `cante run` works regardless of the current working directory.

## [0.3.0] - 2026-05-12

### Added

- Overlay `--size small|medium|large` option that scales fonts, padding, and box dimensions together.
- Overlay `--single-line` / `--no-single-line` option that hides the next-lyric line and folds loading / missing-lyrics status into the main line.

### Changed

- `cante` now treats a leading `--flag` as a `run` flag (e.g. `cante --single-line` works the same as `cante run --single-line`).

## [0.2.0] - 2026-05-12

### Added

- Overlay option for a dark text shadow that keeps lyrics readable over bright backgrounds (`--text-shadow` / `--no-text-shadow`).
- Overlay option for an opaque dark backdrop instead of the translucent material (`--opaque` / `--no-opaque`).
- Optional `~/.config/cante/config.json` file to set persistent overlay defaults; CLI flags override the file.

## [0.1.0] - 2026-05-12

### Added

- Floating translucent macOS overlay for desktop lyrics and teleprompter text.
- Top-level `cante` CLI with `run`, `stop`, and `clear-cache` commands.
- Spotify desktop sync using macOS scripting for current track, playback state, and playback position.
- LRCLIB synced lyrics lookup with local caching.
- Current lyric plus next lyric rendering.
- Loading state with animated dots and current track metadata.
- Missing-synced-lyrics state that fades the overlay until the next song.
- Overlay close button and draggable overlay window.
- Teleprompter usage via plain text or JSON Lines streamed to stdin.
- GitHub Actions release workflow that builds and packages macOS binaries.

### Changed

- README examples now use songs by The Warning.

### Notes

- Spotify queue prefetching is not implemented yet. It likely requires Spotify Web API OAuth and the playback scopes needed for the queue endpoint.
