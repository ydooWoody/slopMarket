// Runs only from PluginStorage during a requested update. Reuse the normal
// release, backup, verification and rollback code with a single fixed target.
const bool isUpdater = true;
string activity;
class InfoPage { bool fetched; }
string MarketStorage(const string &in name) {
    return IO::FromDataFolder("PluginStorage/slopMarket/" + name);
}

bool CanAutoUpdate(Package@ item) {
    return item.id == "slopMarket" && item.repo == "slopMarket" && item.author == owner
        && item.Newer() && InMenu();
}

void Report(const string &in file, const string &in text) {
    IO::File output(MarketStorage(file), IO::FileMode::Write);
    output.WriteLine(text);
}

void Main() {
    yield();
    string message;
    try {
        string request = MarketStorage("update.request");
        if (!IO::FileExists(request)) return;
        Package item("slopMarket", "slopMarket", "slopMarket");
        {
            IO::File input(request, IO::FileMode::Read);
            item.latest = input.ReadToEnd().Trim();
        }
        IO::Delete(request);
        Report("update.started", item.latest);
        bool unattended = item.latest.StartsWith("auto:");
        if (unattended) item.latest = item.latest.SubStr(5);
        item.Inspect();
        if (!item.Newer()) throw("No eligible market upgrade");
        ReadLimit();
        Install(item, unattended);
        message = "slopMarket updated to " + item.latest + ".";
    } catch {
        message = "slopMarket update failed: " + getExceptionInfo();
        warn(message);
        UI::ShowNotification("slopMarket", message, 9000);
    }
    trace(message);
    Report("update.result", message);
}
