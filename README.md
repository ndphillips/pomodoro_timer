# Pomodoro Timer

A minimal Bauhaus-styled focus timer for macOS, with a menu bar control and a
dedicated window.

## Features

- 45-minute focus / 15-minute break by default, both customizable
- Inline title picker with CORE presets and RECENT custom titles
- Menu bar shows `Focus mm:ss` with a scrolling marquee for the session title
- Per-title icon (relevant for presets, deterministic-random for custom titles)
- Full screen focus mode with a blurred-desktop overlay
- All state persists via `UserDefaults`

## Install (one-time terminal step)

```sh
./build-app.sh --install
```

This produces `build/Pomodoro Timer.app` and copies it to
`~/Applications/Pomodoro Timer.app`. After that, everything is terminal-free:

1. Open Finder → *Applications* (or press ⇧⌘A inside Finder and pick
   *Applications* in the sidebar; `~/Applications` also shows there).
2. Drag **Pomodoro Timer.app** onto your Dock.
3. Click the Dock icon to launch.

If you'd rather install it yourself, run `./build-app.sh` without `--install`
and drag `build/Pomodoro Timer.app` anywhere you like.

## Develop

```sh
swift run                 # run the app from source
swift build -c release    # just the release binary
```

After editing source, re-run `./build-app.sh --install` to refresh the Dock app.
