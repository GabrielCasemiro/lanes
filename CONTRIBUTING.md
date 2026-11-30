# Contributing to Lanes

Thanks for helping. Bug reports, ideas and pull requests are all welcome.

## Reporting a bug

Open an [issue](https://github.com/GabrielCasemiro/lanes/issues/new/choose) and include:

- your macOS version and display setup (resolution, how many monitors)
- the app whose window misbehaved (some apps, like terminals and Electron apps, resize in steps)
- the shortcut you pressed and what happened instead
- any `Lanes:` lines from Console.app (filter by process "Lanes")

## Development

Requirements: macOS 14+, Xcode or the Command Line Tools (Swift 5.9+).

```sh
swift build                       # compile
scripts/build-app.sh --install    # build, sign, install to /Applications and restart
python3 scripts/make-demos.py     # regenerate the README animations in docs/demos/
```

Lanes needs Accessibility access. If you build without an Apple Development certificate, macOS treats each ad-hoc build as a new app, so re-allow it under System Settings → Privacy & Security → Accessibility after rebuilding.

## Pull requests

1. Fork the repo and create a branch from `main`.
2. Keep changes focused: one fix or feature per pull request.
3. Match the surrounding code style: small types, `@MainActor` for anything touching AppKit or Accessibility, comments only where the code isn't obvious.
4. Make sure `swift build` passes; CI runs it on every pull request.
5. If you change behaviour, update the README (and `docs/trainer.html` if a shortcut changes).

## Code of conduct

This project follows the [Contributor Covenant](CODE_OF_CONDUCT.md). By taking part, you agree to uphold it.
