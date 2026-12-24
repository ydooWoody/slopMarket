[Setting name="Check GitHub daily"]
bool automatic = true;
[Setting name="Auto-update eligible plugins in menus"]
bool autoUpdates = true;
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
        if (!InMenu() || !autoUpdates) break;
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

void Main() {
    StartCatalog();
    if (UpdaterActive()) {
        busy = true;
        startnew(FinishUpdate);
    }
    sleep(3000);
    while (true) {
        int64 last = 0;
        Text::TryParseInt64(lastCheck, last);
        if (automatic && !busy && (last > Time::Stamp || Time::Stamp - last >= 86400)) {
            busy = true;
            Refresh();
        }
        else if (!busy && autoUpdates) {
            busy = true;
            if (!RunPendingUpdates()) busy = false;
        }
        sleep(15000);
    }
}

void Refresh() {
    activity = "Refreshing catalog...";
    bool online = RefreshCatalog();
    lastCheck = "" + Time::Stamp;
    uint failures = 0;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        item.pendingAuto = false;
        activity = "Checking " + item.title + "...";
        try {
            item.Inspect();
            Check(item);
            item.pendingAuto = online && autoUpdates && FindPublisher(item.author).autoUpdate && item.Newer();
            trace(item.id + " installed=" + item.current + " latest=" + item.latest + " " + item.blocked);
        } catch {
            item.problem = getExceptionInfo();
            warn(item.id + " " + item.problem);
            failures++;
        }
    }
    activity = failures > 0 ? "Some checks failed. Try again later." : "Release list refreshed.";
    if (!online) activity = "Using saved catalog. " + activity;
    if (RunPendingUpdates()) return;
    busy = false;
    uint n = CountUpdates();
    if (n > 0 && !visible) UI::ShowNotification(windowName, "" + n + " update(s) available. Open slopMarket from the top bar.", 9000);
}

void ApplySelection() {
    uint successes = 0, errors = 0;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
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
    if (busy) return;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        item.selected = one is null ? item.Newer() : item is one;
    }
    busy = true;
    startnew(ApplySelection);
}

