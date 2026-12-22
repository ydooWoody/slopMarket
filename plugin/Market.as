bool browsing = false;

bool Missing(Package@ item) {
    return item.current == "" && item.blocked == "";
}

uint MissingCount() {
    uint count = 0;
    for (uint i = 0; i < catalog.Length; i++) if (Missing(catalog[i])) count++;
    return count;
}

string Summary(Package@ item) {
    if (item.repo == "slopReplay") return "Follow ghosts, scrub replays and inspect driving inputs.";
    if (item.repo == "PitStop") return "Search local maps and replays and adjust graphics.";
    if (item.repo == "TM2WorldFirst") return "Choose the starting region for leaderboards.";
    if (item.repo == "TopTimes") return "Track best finishes, session times and personal records.";
#if TURBO
    return "View campaign bests, targets and achievement counters.";
#else
    return "Explore map history, driving time, resets and finishes.";
#endif
}

void OpenMarket() {
    visible = !visible;
    @details = null;
    if (!visible || busy) return;
    for (uint i = 0; i < catalog.Length; i++) catalog[i].Inspect();
    browsing = CountUpdates() == 0 && MissingCount() > 0;
}

void RenderMenuMain() {
    uint n = CountUpdates();
    string label = Icons::ShoppingCart + " slopMarket";
    if (n > 0) label += "  \\$6e9" + Icons::ArrowCircleUp + " " + n;
    if (UI::MenuItem(label, "", visible)) OpenMarket();
}

void RenderMenu() {
    if (UI::MenuItem(windowName, "", visible)) OpenMarket();
}

void TabButton(bool browse, const string &in label) {
    bool active = browsing == browse;
    if (active) UI::PushStyleColor(UI::Col::Button,vec4(.04,.39,.40,1));
    if (UI::Button(label,vec2(158,32))) browsing = browse;
    if (active) UI::PopStyleColor();
}

void Action(Package@ item) {
    if (item.blocked != "") {
        UI::TextDisabled(item.blocked);
        if (UI::IsItemHovered()) UI::SetTooltip("A local copy is protected. slopMarket only manages active releases with matching filenames.");
    } else if (busy) UI::TextDisabled("Working...");
    else if (item.CanInstall()) {
        UI::PushStyleColor(UI::Col::Button,vec4(.04,.43,.35,1));
        if (UI::Button(Missing(item) ? "Install" : "Update",vec2(106,26))) BeginInstall(item);
        UI::PopStyleColor();
    } else if (item.latest == "") UI::TextDisabled("Check now");
    else if (VersionNumber(item.current) > VersionNumber(item.latest)) UI::TextDisabled("Local newer");
    else UI::Text("\\$6d9Up to date");
}

void DrawPackages(uint count) {
    if (count == 0) {
        UI::Dummy(vec2(0,18));
        UI::TextWrapped(browsing ? "All compatible plugins in this catalog are installed." : "No plugins installed yet. Select Not installed to browse the catalog.");
        return;
    }
    if (!UI::BeginTable(browsing ? "browse" : "installed",4,UI::TableFlags::RowBg)) return;
    UI::TableSetupColumn("Plugin",UI::TableColumnFlags::WidthFixed,182);
    UI::TableSetupColumn(browsing ? "Description" : "Installed",UI::TableColumnFlags::WidthStretch);
    UI::TableSetupColumn("Latest",UI::TableColumnFlags::WidthFixed,78);
    UI::TableSetupColumn("Status",UI::TableColumnFlags::WidthFixed,126);
    UI::TableHeadersRow();
    for (uint i = 0; i < catalog.Length; i++) {
        auto item = catalog[i];
        if (Missing(item) != browsing) continue;
        UI::PushID(item.id);
        UI::TableNextRow();
        UI::TableNextColumn();
        if (UI::Button(Icons::FileTextO + "##details",vec2(32,26))) OpenDetails(item);
        if (UI::IsItemHovered()) UI::SetTooltip("Features and release notes");
        UI::SameLine();
        if (UI::Button(item.title,vec2(135,26))) OpenDetails(item);
        if (UI::IsItemHovered()) UI::SetTooltip(Summary(item));
        UI::TableNextColumn();
        if (browsing) UI::TextWrapped(Summary(item));
        else UI::Text(item.current == "" ? "-" : item.current);
        UI::TableNextColumn();
        UI::Text(item.latest == "" ? "-" : item.latest);
        UI::TableNextColumn();
        Action(item);
        UI::PopID();
    }
    UI::EndTable();
}

void RenderInterface() {
    if (!visible) return;
    UI::SetNextWindowSize(735,390,UI::Cond::FirstUseEver);
    if (UI::Begin(windowName,visible)) {
#if TURBO
        UI::TextDisabled("TRACKMANIA TURBO    /    ydooWoody on GitHub");
#else
        UI::TextDisabled("TRACKMANIA 2    /    ydooWoody on GitHub");
#endif
        if (details !is null) {
            DrawDetails(details);
            UI::End();
            return;
        }
        uint missing = MissingCount(), installed = catalog.Length - missing;
        uint updates = CountUpdates();
        UI::Dummy(vec2(0,4));
        TabButton(false,"Installed (" + installed + ")");
        UI::SameLine();
        TabButton(true,"Not installed (" + missing + ")");
        if (!busy) {
            UI::SameLine();
            if (UI::Button(Icons::Refresh + "  Check now",vec2(132,32))) {
                busy = true;
                startnew(Refresh);
            }
            if (updates > 0 && !browsing) {
                UI::SameLine();
                if (UI::Button("Update all (" + updates + ")",vec2(142,32))) BeginInstall();
            }
        }
        UI::Dummy(vec2(0,5));
        DrawPackages(browsing ? missing : installed);
        UI::Separator();
        automatic = UI::Checkbox("Check daily",automatic);
        if (activity != "") { UI::SameLine(); UI::TextWrapped(activity); }
        for (uint i = 0; i < catalog.Length; i++)
            if (catalog[i].problem != "") UI::TextWrapped(catalog[i].title + " - " + catalog[i].problem);
        UI::TextDisabled("Install and update between runs. Plugins load immediately.");
    }
    UI::End();
}
