[Setting name="Check GitHub daily"]
bool automatic = true;
[Setting name="Auto-update eligible plugins in menus"]
bool autoUpdates = true;
[Setting name="Verbose logging"]
bool verboseLogging = false;
[Setting hidden]
string lastCheck = "0";
array<Package@> catalog;
bool visible, busy;
string activity;
const string windowName = "slopMarket";

uint CountUpdates() {
    uint n = 0;
    for (uint i = 0; i < catalog.Length; i++) if (catalog[i].Newer()) n++;
    return n;
}

bool CanAutoUpdate(Package@ item) {
    auto publisher = FindPublisher(item.author);
    return autoUpdates && publisher !is null && publisher.autoUpdate
        && (item.id != "slopMarket" || (item.author == owner && item.repo == "slopMarket"))
        && item.Newer() && InMenu();
}

// True transfers the busy flag to FinishUpdate until the worker exits.
bool RunPendingUpdates() {
    if (!autoUpdates || !InMenu()) return false;
    uint updated = 0, failed = 0;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        if (!item.pendingAuto) continue;
        if (!InMenu() || !autoUpdates || Limited()) break;
        item.pendingAuto = false;
        try {
            item.Inspect();
            if (!CanAutoUpdate(item)) continue;
            if (item.id == "slopMarket") {
                for (uint j = 0; j < i; j++)
                    if (catalog[j].problem != "") throw("Resolve other plugin errors before updating slopMarket.");
                StartUpdate(item, true);
                return true;
            }
            Install(item, true);
            updated++;
        } catch {
            item.problem = getExceptionInfo();
            warn(item.id + " " + item.problem);
            failed++;
        }
        item.Inspect();
    }
    if (updated + failed > 0) {
        activity = "Auto-updated " + updated + (failed > 0 ? ". Failed " + failed + ". See slopMarket." : " plugin(s).");
        UI::ShowNotification(windowName, activity, 7500);
    }
    return false;
}

[Setting hidden]
string catalogVersion;
[Setting hidden]
string retryCheck = "0";
string runningVersion;
int64 nextManual = 0;

bool Due(Package@ item, bool manual, int64 now) {
    return item.latest == "" || item.checkedAt <= 0 || item.checkedAt > now
        || now - item.checkedAt >= (manual ? 300 : 86400);
}

bool ShouldRefresh() {
    if (!automatic || busy || Limited()) return false;
    int64 now = Time::Stamp;
    int64 retry = 0, last = 0;
    Text::TryParseInt64(retryCheck, retry);
    if (retry > now && retry <= now + 3600) return false;
    Text::TryParseInt64(lastCheck, last);
    if (catalogVersion != runningVersion || last > now || now - last >= 86400) return true;
    for (uint i = 0; i < catalog.Length; i++)
        if (Due(catalog[i], false, now)) return true;
    return false;
}

void Main() {
    ReadLimit();
    auto self = Meta::GetPluginFromID("slopMarket");
    if (self !is null) runningVersion = self.Version;
    StartCatalog();
    if (UpdaterActive()) {
        busy = true;
        startnew(FinishUpdate);
    }
    sleep(3000);
    while (true) {
        if (ShouldRefresh()) {
            busy = true;
            RefreshReleases(false);
        }
        else if (!busy && !Limited() && autoUpdates) {
            busy = true;
            if (!RunPendingUpdates()) busy = false;
        }
        sleep(15000);
    }
}

void Refresh() { RefreshReleases(true); }

// Store failures as well as successes so variants share one request.
class Lookup {
    string source, error;
    Json::Value@ release;
}

Json::Value@ LookupRelease(Package@ item, Lookup@[] &inout batch) {
    string key = item.Source().ToLower();
    for (uint i = 0; i < batch.Length; i++) {
        if (batch[i].source != key) continue;
        if (batch[i].error != "") throw(batch[i].error);
        return batch[i].release;
    }
    Lookup result;
    result.source = key;
    batch.InsertLast(result);
    try { @result.release = Latest(item); }
    catch {
        result.error = getExceptionInfo();
        throw(result.error);
    }
    return result.release;
}

void RefreshReleases(bool manual) {
    activity = "Refreshing catalog...";
    int64 now = Time::Stamp;
    bool online = RefreshCatalog();
    apiOffline = false;
    if (online) {
        lastCheck = "" + now;
        catalogVersion = runningVersion;
    }
    uint failures = 0;
    Lookup@[] batch;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        if (Limited() || apiOffline || !online) break;
        // Include neighbours checked within five minutes of the daily cutoff.
        if (!Due(item, manual, now) && (manual || now - item.checkedAt < 86100)) continue;
        item.pendingAuto = false;
        activity = "Checking " + item.title + "...";
        try {
            item.Inspect();
            SaveRelease(item, LookupRelease(item, batch));
            item.pendingAuto = autoUpdates && FindPublisher(item.author).autoUpdate && item.Newer();
            if (verboseLogging) trace(item.id + " installed=" + item.current + " latest=" + item.latest + " " + item.blocked);
        } catch {
            if (Limited() || apiOffline) break;
            item.problem = getExceptionInfo();
            warn(item.id + " " + item.problem);
            failures++;
        }
    }
    if (verboseLogging) trace("Latest release requests: " + batch.Length);
    nextManual = Time::Stamp + 60;
    retryCheck = !online || apiOffline || failures > 0 ? "" + (Time::Stamp + 3600) : "0";
    activity = "Release list refreshed.";
    if (batch.Length == 0) activity = "Using recently checked releases.";
    if (failures > 0) activity = "Some checks failed. Showing saved versions where available.";
    if (!online) activity = "Catalog unavailable. Showing saved versions.";
    if (apiOffline) activity = "GitHub unavailable. Showing saved versions.";
    if (Limited()) activity = "";
    if (online && !apiOffline && !Limited() && RunPendingUpdates()) return;
    busy = false;
    uint n = CountUpdates();
    if (online && !Limited() && n > 0 && !visible) UI::ShowNotification(windowName, "" + n + " update(s) available. Open slopMarket from the top bar.", 9000);
}

void ApplySelection() {
    uint successes = 0, errors = 0;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        if (Limited()) break;
        if (!item.selected) continue;
        item.pendingAuto = false;
        item.selected = false;
        item.problem = "";
        activity = "Verifying " + item.title;
        try {
            if (item.id == "slopMarket") {
                if (errors > 0) throw("Resolve the other update errors first, then retry.");
                StartUpdate(item);
                return;
            }
            Install(item);
            successes++;
        } catch {
            item.problem = getExceptionInfo();
            warn(item.id + " " + item.problem);
            errors++;
        }
        item.Inspect();
    }
    busy = false;
    activity = "Installed " + successes + (errors > 0 ? "   Failed " + errors : " successfully.");
    UI::ShowNotification(windowName, activity, 6000);
}

void BeginInstall(Package@ one = null) {
    if (busy || Limited()) return;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        item.selected = one is null ? item.Newer() : item is one;
    }
    busy = true;
    startnew(ApplySelection);
}

