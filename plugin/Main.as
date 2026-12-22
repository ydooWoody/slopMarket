[Setting name="Check GitHub daily"]
bool automatic = true;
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

void Main() {
    catalog.InsertLast(Package("slopReplay", "slopReplay++", "", "tm-ghosts2-0.7.2"));
    catalog.InsertLast(Package("PitStop", "PitStop"));
#if TURBO
    catalog.InsertLast(Package("StatsButBetter", "StatsButBetter", "StatsButBetter-Turbo", "StatsButBetter"));
#else
    catalog.InsertLast(Package("StatsButBetter", "StatsButBetter"));
    catalog.InsertLast(Package("TM2WorldFirst", "TM2WorldFirst", "", "TM2LeaderboardDefaults"));
#endif
    catalog.InsertLast(Package("TopTimes", "Top Times", "", "TopTimesExperimental"));
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        item.Inspect();
        if (IO::FileExists(item.Cache())) {
            try { item.ReadRelease(Json::FromFile(item.Cache())); } catch { item.latest = ""; }
        }
    }
    sleep(3000);
    while (true) {
        int64 last = 0;
        Text::TryParseInt64(lastCheck, last);
        if (automatic && !busy && (last > Time::Stamp || Time::Stamp - last >= 86400)) {
            busy = true;
            Refresh();
        }
        sleep(60000);
    }
}

void Refresh() {
    lastCheck = "" + Time::Stamp;
    uint failures = 0;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        activity = "Checking " + item.title + "...";
        try {
            item.Inspect();
            Check(item);
            trace(item.id + " installed=" + item.current + " latest=" + item.latest + " " + item.blocked);
        } catch {
            item.problem = getExceptionInfo();
            warn(item.id + " " + item.problem);
            failures++;
        }
    }
    busy = false;
    uint n = CountUpdates();
    activity = failures > 0 ? "Some checks failed. Try again later." : "Release list refreshed.";
    if (n > 0 && !visible) UI::ShowNotification(windowName, "" + n + " update(s) available. Open slopMarket from the top bar.", 9000);
}

void ApplySelection() {
    uint successes = 0, errors = 0;
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        if (!item.selected) continue;
        item.selected = false;
        item.problem = "";
        activity = "Verifying " + item.title;
        try {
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

