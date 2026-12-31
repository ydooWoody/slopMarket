bool browsing = false;
string authorFilter;

bool MatchesFilter(Package@ item) {
    return authorFilter == "" || item.author == authorFilter;
}

void AuthorFilter() {
    UI::SetNextItemWidth(172);
    if (UI::BeginCombo("Author", authorFilter == "" ? "All authors" : authorFilter)) {
        if (UI::Selectable("All authors", authorFilter == "")) authorFilter = "";
        for (uint i = 0; i < publishers.Length; i++) {
            string login = publishers[i].name;
            if (UI::Selectable(login, authorFilter == login)) authorFilter = login;
        }
        UI::EndCombo();
    }
}

bool Missing(Package@ item) {
    return item.current == "" && item.blocked == "";
}

uint MissingCount() {
    uint count = 0;
    for (uint i = 0; i < catalog.Length; i++) if (Missing(catalog[i])) count++;
    return count;
}

string Summary(Package@ item) { return item.summary; }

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
        if (UI::IsItemHovered()) UI::SetTooltip(item.conflictID != "" ? "Move " + item.conflictID + " out of Plugins before installing " + item.title + "." : "A local copy is protected. Only active releases with matching filenames can be updated.");
    } else if (busy) UI::TextDisabled("Working...");
    else if (Limited()) UI::TextDisabled(item.latest == "" ? "Pending" : "Saved");
    else if (item.CanInstall()) {
        UI::PushStyleColor(UI::Col::Button,vec4(.04,.43,.35,1));
        if (UI::Button(Missing(item) ? "Install" : "Update",vec2(106,26))) BeginInstall(item);
        UI::PopStyleColor();
    } else if (item.current != "" && !item.enabled) UI::TextDisabled("Disabled");
    else if (item.latest == "") UI::TextDisabled(automatic ? "Pending" : "Check now");
    else if (item.problem != "" || Due(item, false, Time::Stamp)) UI::TextDisabled("Saved");
    else if (VersionNumber(item.current) > VersionNumber(item.latest)) UI::TextDisabled("Local newer");
    else UI::Text("\\$6d9Up to date");
}

void DrawPackages(uint count) {
    if (count == 0) {
        UI::Dummy(vec2(0,18));
        UI::TextWrapped(authorFilter != "" ? "No matching plugins in this tab." : browsing ? "All compatible plugins in this catalog are installed." : "No plugins installed yet. Select Not installed to browse the catalog.");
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
        if (!MatchesFilter(item) || Missing(item) != browsing) continue;
        UI::PushID(item.id);
        UI::TableNextRow();
        UI::TableNextColumn();
        if (UI::Button(Icons::FileTextO + "##details",vec2(32,26))) OpenDetails(item);
        if (UI::IsItemHovered()) UI::SetTooltip("Features and release notes");
        UI::SameLine();
        if (UI::Button(item.label,vec2(135,26))) OpenDetails(item);
        if (UI::IsItemHovered()) UI::SetTooltip(Summary(item));
        UI::TextDisabled(item.author + (FindPublisher(item.author).autoUpdate && autoUpdates ? "  (auto)" : ""));
        UI::TableNextColumn();
        if (browsing) UI::TextWrapped(Summary(item));
        else {
            UI::Text(item.current == "" ? "-" : item.current);
            if (item.current != "" && !item.enabled && item.blocked == "") {
                UI::TextDisabled("Disabled");
                if (!busy && UI::Button("Enable##plugin")) {
                    item.Inspect();
                    auto p = Meta::GetPluginFromID(item.id);
                    if (item.blocked == "" && p !is null && !p.Enabled) p.Enabled = true;
                    item.Inspect();
                    if (!item.enabled) item.problem = "Could not enable; check the Openplanet log.";
                }
            }
        }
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
    UI::SetNextWindowSize(755,480,UI::Cond::FirstUseEver);
    if (UI::Begin(windowName,visible)) {
#if TURBO
        UI::TextDisabled("TRACKMANIA TURBO    /    Trusted authors");
#else
        UI::TextDisabled("TRACKMANIA 2    /    Trusted authors");
#endif
        if (Limited()) UI::TextWrapped("GitHub rate limited. Showing saved versions. Retry after "
            + Time::FormatString("%H:%M:%S", apiResume) + " local time.");
        if (details !is null) {
            DrawDetails(details);
            UI::End();
            return;
        }
        AuthorFilter();
        uint missing = 0, installed = 0;
        for (uint i = 0; i < catalog.Length; i++) {
            if (!MatchesFilter(catalog[i])) continue;
            if (Missing(catalog[i])) missing++;
            else installed++;
        }
        uint updates = CountUpdates();
        UI::Dummy(vec2(0,4));
        TabButton(false,"Installed (" + installed + ")");
        UI::SameLine();
        TabButton(true,"Not installed (" + missing + ")");
        if (!busy && !Limited()) {
            UI::SameLine();
            if (Time::Stamp < nextManual) UI::TextDisabled("Checked recently");
            else if (UI::Button(Icons::Refresh + "  Check now",vec2(132,32))) {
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
        UI::SameLine();
        autoUpdates = UI::Checkbox("Auto-update eligible plugins in menus", autoUpdates);
        verboseLogging = UI::Checkbox("Verbose logging", verboseLogging);
        if (activity != "") UI::TextWrapped(activity);
        for (uint i = 0; i < catalog.Length; i++)
            if (catalog[i].problem != "") UI::TextWrapped(catalog[i].title + " - " + catalog[i].problem);
        UI::TextDisabled("Update all includes every author. slopMarket reloads last and its window may close.");
    }
    UI::End();
}
