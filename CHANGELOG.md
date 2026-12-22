# slopMarket 1.2.0

- Check now and daily checks fetch the current catalog from GitHub. New plugins can appear without another market upgrade.
- Offline startup uses the last valid catalog or the bundled copy. Invalid updates leave the working list in place.
- Best Checkpoints - Legacy Patch is available for TM2 and Turbo. Move older BestCheckpoints and BestCheckpointsPatched packages out of Plugins first.
- Installs still require a click. The market checks the release owner, repository, filename, version, size and SHA-256 digest.

Replace slopMarket.op manually with the game closed. Version 1.1 and earlier have a fixed list and cannot pick up new listings.
