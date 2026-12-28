# slopMarket 1.5.0

- Find XertroV's No Auto-Pause in Turbo to keep the race clock running when you Alt-Tab.
- Filter by XertroV to see curated plugins. You choose when to install or update them.
- slopMarket checks the author of the mirrored package and flags conflicting local copies before installation.

No Auto-Pause is an unofficial package of [XertroV's original project](https://github.com/clankercode/tm-no-auto-pause/tree/042763cad6da270b9da0c3e9b932ef5db5f4e319). Read its compatibility notes before installing. The plugin uses build-specific native patches. The market itself supports both TM2 and Turbo.

Older market versions show the GitHub host for mirrors. Update slopMarket before installing for author verification and the manual update policy. Existing update preferences for other publishers are unchanged.

# slopMarket 1.4.1

- With Check daily enabled, new plugins now show their status automatically after a catalog refresh or slopMarket update.
- Check now reuses release data from the last five minutes. Plugins from the same repository share a lookup during each check.
- When GitHub limits requests, slopMarket shows saved versions and a local retry time. Other access errors remain visible on the affected plugin.
- Installs and updates still verify the live release and the package's SHA-256 digest.

# slopMarket 1.4.0

- Install Vehicle Item Unlock by BigBang1112 in TrackMania².
- Filter by author and open the original repository from the plugin page.
- Installed plugins from ydooWoody and BigBang1112, including slopMarket itself, can update automatically in menus after a successful check. Disable this in the market window. New installs still require a click.
- Existing clients keep their original catalog. Use Check now and Update from 1.3.0 to upgrade.

# slopMarket 1.3.0

- Find slopMarket under Installed. Click Update to get the latest stable version without leaving the game.
- Update all handles other plugins first. If any fail, resolve those errors and retry the market update.
- A bundled updater verifies the download, backs up the current package and reloads slopMarket. The window may close. Reopen it from the top bar.

**Upgrading from 1.2.0 or earlier?** Close the game and replace slopMarket.op once. From 1.3.0 onward, use Check now and Update in each game.

# slopMarket 1.2.0

- Check now and daily checks fetch the current catalog from GitHub. New plugins can appear without another market upgrade.
- Offline startup uses the last valid catalog or the bundled copy. Invalid updates leave the working list in place.
- Best Checkpoints - Legacy Patch is available for TM2 and Turbo. Move older BestCheckpoints and BestCheckpointsPatched packages out of Plugins first.
- Installs still require a click. The market checks the release owner, repository, filename, version, size and SHA-256 digest.

Replace slopMarket.op manually with the game closed. Version 1.1 and earlier have a fixed list and cannot pick up new listings.
