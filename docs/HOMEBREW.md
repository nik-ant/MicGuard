# Homebrew

MicGuard has no public tap yet. A script creates a source archive in `dist` and a matching formula in `Formula` for local installation. Both folders are generated and are not stored in Git.

```sh
./scripts/package-homebrew.sh
brew install --formula ./Formula/micguard.rb
micguard
```

If your Homebrew version requires a tap, create one with `brew tap-new local/micguard`, copy the formula into its `Formula` folder, and run `brew install local/micguard/micguard`.

The agent uses a path that stays valid after `brew upgrade`.

## Publishing

Replace the formula's local `file://` URL with the URL of a published, immutable archive; the SHA256 must match that archive. The homepage currently points to the project that inspired MicGuard and should be replaced as well.

Return to the [project overview](../README.md).
