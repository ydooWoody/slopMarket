const bool isUpdater = false;
const string updaterID = "slopMarketUpdater";
string MarketStorage(const string &in name) { return IO::FromStorageFolder(name); }
string UpdaterPath() { return MarketStorage(updaterID + ".op"); }

bool UpdaterActive() {
    auto p = Meta::GetPluginFromID(updaterID);
    return p !is null && p.SourcePath.Replace("\\","/").ToLower() == UpdaterPath().Replace("\\","/").ToLower();
}

void WriteUpdater(Json::Value@ bytes) {
    if (bytes.GetType() != Json::Type::Array || bytes.Length < 22 || bytes.Length > 262144)
        throw("Invalid bundled updater");
    IO::File file(UpdaterPath(), IO::FileMode::Write);
    for (uint i = 0; i < bytes.Length; i++) file.Write(uint8(int(bytes[i])));
}

void RemoveUpdateFiles() {
    for (uint i = 0; i < 4; i++) {
        string path = i == 0 ? UpdaterPath() : MarketStorage(i == 1 ? "update.request" :
            (i == 2 ? "update.started" : "update.result"));
        if (IO::FileExists(path)) IO::Delete(path);
    }
}

void StartUpdate(Package@ item, bool unattended = false) {
    item.Inspect();
    if (!item.Newer() || item.author != owner || item.id != "slopMarket" || item.repo != "slopMarket") throw("Check the installed market version again.");
    if (Meta::GetPluginFromID(updaterID) !is null) throw("Updater already loaded. Restart the game.");
    RemoveUpdateFiles();
    auto bundle = Json::FromFile("Updater.json");
    WriteUpdater(bundle["bytes"]);
    if (FileDigest(UpdaterPath()) != string(bundle["digest"])) throw("Bundled updater verification failed");
    if (unattended && !CanAutoUpdate(item)) throw("Automatic market update deferred.");
    {
        IO::File request(MarketStorage("update.request"), IO::FileMode::Write);
        request.WriteLine((unattended ? "auto:" : "") + item.latest);
    }
    activity = "Updating slopMarket to " + item.latest + "...";
    Meta::LoadPlugin(UpdaterPath(), Meta::PluginSource::UserFolder, Meta::PluginType::Zip);
    if (!UpdaterActive()) throw("Could not load the bundled updater.");
    startnew(FinishUpdate);
}

// The original market waits here until unloaded or a download fails. The
// replacement (or restored backup) resumes cleanup from its own Main().
void FinishUpdate() {
    string result = MarketStorage("update.result");
    uint started = Time::Now;
    while (UpdaterActive() && !IO::FileExists(result)) {
        if (Time::Now - started > 15000 && !IO::FileExists(MarketStorage("update.started"))) break;
        if (Time::Now - started > 120000) {
            activity = "Updater timed out. Restart the game before retrying.";
            busy = false;
            return;
        }
        sleep(100);
    }
    try {
        activity = "Updater did not start. Check the Openplanet log.";
        if (IO::FileExists(result)) {
            IO::File report(result, IO::FileMode::Read);
            activity = report.ReadToEnd().Trim();
        }
        if (UpdaterActive()) Meta::UnloadPlugin(Meta::GetPluginFromID(updaterID));
        yield();
        if (Meta::GetPluginFromID(updaterID) is null) RemoveUpdateFiles();
    } catch { warn("Updater cleanup: " + getExceptionInfo()); }
    ReadLimit();
    busy = false;
    if (verboseLogging) trace(activity);
    UI::ShowNotification(windowName, activity, 8000);
}
