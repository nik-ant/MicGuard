# Homebrew

## Installing and updating

```sh
brew install nik-ant/tap/micguard
micguard
```

Homebrew builds MicGuard on your Mac, which requires Xcode 15 or later. To update:

```sh
brew upgrade micguard && micguard service install
```

`service install` restarts the background agent with the new version. To remove MicGuard together with its agent and settings, run `micguard uninstall`.

## Publishing a release

The formula is in [nik-ant/homebrew-tap](https://github.com/nik-ant/homebrew-tap).

1. Change `version` in `Sources/MicGuard/main.swift`, run the tests, and push to `main`.
2. Create a GitHub release with the tag `v` followed by the version, such as `v0.1.0`.
3. Run `./scripts/package-homebrew.sh`. It downloads the release archive and writes `Formula/micguard.rb` with its checksum.
4. Copy the formula to the tap's `Formula` folder and push it.

To test a formula before publishing, set `ARCHIVE_URL` to a local `file://` archive. Do not move a published tag: the checksum would no longer match.

Return to the [project overview](../README.md).
