# slopMarket

Browse, install and update Openplanet plugins from trusted authors in TrackMania² and Trackmania Turbo.

## Install

1. Download [slopMarket.op](https://github.com/ydooWoody/slopMarket/releases/latest/download/slopMarket.op).
2. Close the game and copy the file into the matching folder. If you used WoodyUpdater.op, move it out of Plugins first.
3. Start the game, press **F3** and click **slopMarket** on the top bar.

| Game | Plugins folder |
| --- | --- |
| TrackMania² | %USERPROFILE%\Openplanet4\Plugins |
| Trackmania Turbo | %USERPROFILE%\OpenplanetTurbo\Plugins |

## Using the market

With daily checks enabled, startup checks for missing or expired releases and refreshes the catalog after a market upgrade. Check now also refreshes the catalog, reusing verified release information from the last five minutes. Each check queries each compatible repository at most once. Installation still rechecks the release live.

If GitHub limits requests, the market shows saved versions and a local retry time. Checks resume automatically when daily checks are enabled. Offline and partial failures back off for an hour. A plain access denial stays visible on the affected plugin.

**Updating slopMarket** — From 1.3.0 onward, choose **Installed → Check now → slopMarket → Update** in each game. **Update all** reloads the market last if the other updates succeeded. Its window may close during reload. Reopen it from the top bar. Versions through 1.2.0 require one final manual replacement using the download above.

**Not installed** lists compatible catalog plugins that are missing. Click **Install** to download and load one. **Installed** shows local and published versions. Use **Update** for one package or **Update all** for all eligible upgrades. Perform these actions between runs because plugins reload immediately.

Click a plugin name or its document icon in either list. **Overview** shows the description and features for your game. In **Changelog**, select a release to read its notes. Use **Refresh** to fetch the page again. Offline, slopMarket uses cached information and bundled overviews.

**Check now** refreshes GitHub data. **Check daily** enables automatic checks and notifications. New installs always require a click. With **Auto-update eligible plugins in menus** enabled (the default), a successful online check also updates installed plugins marked **(auto)**. Both ydooWoody and BigBang1112 have this flag. Curated XertroV entries require manual updates. The No Auto-Pause fork supplies the download while XertroV remains the verified author. Older clients show the GitHub host for mirrors, so update slopMarket first for author checks and manual updates. slopMarket updates itself last through its bundled updater if the other checks and updates succeeded. Updates wait while a playground or editor is open. **Update all** covers every author, even when filtering.

| Plugin | TM2 | Turbo |
| --- | --- | --- |
| [No Auto-Pause](https://github.com/clankercode/tm-no-auto-pause) by XertroV ([unofficial mirror](https://github.com/ydooWoody/tm-no-auto-pause/releases/tag/v0.1.3)) | No | Yes |
| [Vehicle Item Unlock](https://github.com/BigBang1112/vehicle-item-unlock) by BigBang1112 | Yes | No |
| [slopReplay++](https://github.com/ydooWoody/slopReplay) | Yes | Yes |
| [PitStop](https://github.com/ydooWoody/PitStop) | Yes | Yes |
| [StatsButBetter](https://github.com/ydooWoody/StatsButBetter) | Yes | Yes, separate package |
| [TM2WorldFirst](https://github.com/ydooWoody/TM2WorldFirst) | Yes | No |
| [Top Times](https://github.com/ydooWoody/TopTimes) | Yes | Yes |
| [Best Checkpoints - Legacy Patch](https://github.com/ydooWoody/BestCheckpoints-LegacyPatch) | Yes | Yes |

This table lists the bundled plugins. Version 1.4 fetches [CatalogV2.json](plugin/CatalogV2.json) on Check now and daily checks. Startup uses the last valid catalog or the bundled list. A source folder, alternate build or disabled package can block installation to prevent conflicts. Version comparisons do not indicate whether a plugin compiled successfully. Optional Windows helpers are updated separately.

The slopMarket row is built in. Keep its reserved ID out of Catalog.json so older clients can keep refreshing. Build.ps1 bundles a temporary Openplanet updater in the same download. It runs from the current profile's storage, rechecks the selected GitHub release and uses the regular verified installation and rollback logic. The reloaded market unloads it and removes its temporary files. No Windows helper or second installation is required.

## Backups and verification

slopMarket checks the repository, asset URL, filename, size and GitHub SHA-256 digest before loading a release. It keeps one previous package per plugin under PluginStorage\slopMarket in the current profile. To restore it, close the game and copy the matching .previous file to Plugins with the original .op filename.

## Adding a plugin

Publish a stable release first. Edit the packages array in [CatalogV2.json](plugin/CatalogV2.json). Keep Catalog.json intact for older clients. Set owner to the exact GitHub login (defaults to ydooWoody). External packages must credit that login exactly in info.toml. An exception for a reviewed mirror must bind its exact repository, ID, title, game and original author in PackageAuthor and ship in a new market release. Catalog rows cannot override those checks. No organization-wide publishing access is implied. The owner must appear in the publishers list in plugin/Registry.as. To approve another author, add a Publisher entry with their login and an explicit boolean for automatic updates, update tests and ship a market release. Catalog rows cannot grant that permission. Each row uses repo, title (exact Openplanet display name), game (both, tm2 or turbo), and summary. The optional label shortens the button. The optional conflicts array lists older IDs that must be moved out of Plugins before installation.

Use letters, digits, hyphens and underscores for the repository slug. The package ID defaults to the repository name. An optional id can append a hyphen and platform suffix or use a case-insensitive match with repository hyphens and underscores removed. Attach ID.op. For separate platform versions see versionAfter on the Turbo entry. The optional legacyTag and legacyVersion pair handles old nonnumeric tags.

Run node TestCatalog.cjs, review both game lists, and push the validated JSON to main. Check now picks it up after GitHub refreshes its cache. Catalog edits require no new market release. Refresh bundled pages when packaging a new market version. The catalog accepts at most 64 rows and 128 KiB. A failed refresh keeps the previous list.

## Maintaining plugin pages

Edit SLOPMARKET.md at the root of each plugin's default branch. If unavailable, the market tries README.md. External entries use the catalog summary offline until a page has been cached. Start with `# Plugin name`, a short description and a feature list. Put shared details first, then use optional `## TM2` and `## Turbo` sections for game-specific features. Push changes alongside the release. slopMarket reads the page directly from GitHub and shows stable release notes from the 20 most recent release entries.

Run `./Build.ps1 -RefreshPages` with the sibling plugin checkouts available to refresh the bundled overviews. Commit the resulting `plugin/Pages.json` so standalone builds can use it.

## Build

Run `node TestRefresh.cjs` for deterministic startup, manual refresh and failure tests.

Run Build.ps1 in Windows PowerShell to package the plugin directory. Run TestDigest.ps1 to compare the hash implementation with Windows SHA-256. Release tags use numeric versions such as v1.2.3. StatsButBetter uses its TM2 version as the tag and includes the Turbo version in the title, for example “StatsButBetter for TM2 1.3.0 and Turbo 1.0.0”.
