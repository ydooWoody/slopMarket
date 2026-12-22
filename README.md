# slopMarket

Browse, install and update ydooWoody's Openplanet plugins in TrackMania² and Trackmania Turbo.

## Install

1. Download [slopMarket.op](https://github.com/ydooWoody/slopMarket/releases/latest/download/slopMarket.op).
2. Close the game and copy the file into the matching folder. If you used WoodyUpdater.op, move it out of Plugins first.
3. Start the game, press **F3** and click **slopMarket** on the top bar.

| Game | Plugins folder |
| --- | --- |
| TrackMania² | %USERPROFILE%\Openplanet4\Plugins |
| Trackmania Turbo | %USERPROFILE%\OpenplanetTurbo\Plugins |

## Using the market

**Not installed** lists compatible catalog plugins that are missing. Click **Install** to download and load one. **Installed** shows local and published versions. Use **Update** for one package or **Update all** for all eligible upgrades. Perform these actions between runs because plugins reload immediately.

Click a plugin name to read release notes. **Check now** refreshes GitHub data. **Check daily** enables automatic checks and notifications. Installing a release always requires a click.

| Plugin | TM2 | Turbo |
| --- | --- | --- |
| [slopReplay++](https://github.com/ydooWoody/slopReplay) | Yes | Yes |
| [PitStop](https://github.com/ydooWoody/PitStop) | Yes | Yes |
| [StatsButBetter](https://github.com/ydooWoody/StatsButBetter) | Yes | Yes, separate package |
| [TM2WorldFirst](https://github.com/ydooWoody/TM2WorldFirst) | Yes | No |
| [Top Times](https://github.com/ydooWoody/TopTimes) | Yes | Yes |

The catalog covers these repositories only. A source folder, alternate build or disabled package can block installation to prevent conflicts. Version comparisons do not indicate whether a plugin compiled successfully. Optional Windows helpers and slopMarket itself are updated separately.

## Backups and verification

slopMarket checks the repository, asset URL, filename, size and GitHub SHA-256 digest before loading a release. It keeps one previous package per plugin under PluginStorage\slopMarket in the current profile. To restore it, close the game and copy the matching .previous file to Plugins with the original .op filename.

## Build

Run Build.ps1 in Windows PowerShell to package the plugin directory. Run TestDigest.ps1 to compare the hash implementation with Windows SHA-256. Release tags use numeric versions such as v1.2.3. StatsButBetter uses its TM2 version as the tag and includes the Turbo version in the title, for example “StatsButBetter for TM2 1.3.0 and Turbo 1.0.0”.
