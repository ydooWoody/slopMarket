Package@ details;
bool showLog;

class Note {
    string tag, title, date, body;
    Note(Json::Value@ entry) {
        tag = string(entry["tag_name"]).Replace("##", "# #");
        title = string(entry["name"]);
        if (title == "") title = tag;
        date = string(entry["published_at"]).Split("T")[0];
        if (entry.HasKey("body") && entry["body"].GetType() == Json::Type::String)
            body = string(entry["body"]).Replace("\r", "").Trim();
        if (body.StartsWith("# " + title + "\n")) body = body.SubStr(title.Length + 3).Trim();
        if (body == "") body = "No release notes were published for this version.";
    }
}

class InfoPage {
    int64 nextFetch = 0;
    string overview, warning;
    bool fetching, fetched;
    Note@[] notes;
    uint selected = 0;

    void ReadHistory(Json::Value@ entries) {
        if (entries is null || entries.GetType() != Json::Type::Array) throw("Invalid release history");
        Note@[] next;
        for (uint i = 0; i < entries.Length; i++) {
            auto entry = entries[i];
            if (bool(entry["draft"]) || bool(entry["prerelease"])) continue;
            next.InsertLast(Note(entry));
        }
        if (next.Length == 0) throw("No stable releases");
        string active = selected < notes.Length ? notes[selected].tag : "";
        selected = 0;
        for (uint i = 0; i < next.Length; i++) if (next[i].tag == active) selected = i;
        notes = next;
    }
}

// Text before the first game heading is shared by both versions.
string ForGame(string markdown) {
    markdown = markdown.Replace("\r", "").Trim();
    if (markdown.Length >= 3 && markdown[0] == 239 && markdown[1] == 187 && markdown[2] == 191)
        markdown = markdown.SubStr(3);
    if (!markdown.StartsWith("# ") || markdown.Length > 16384) throw("Invalid overview");
    auto lines = markdown.Split("\n");
    bool includeLine = true;
    string result;
    for (uint i = 1; i < lines.Length; i++) {
        string line = lines[i].Trim();
        if (line == "## TM2" || line == "## Turbo") {
#if TURBO
            includeLine = line == "## Turbo";
#else
            includeLine = line == "## TM2";
#endif
            continue;
        }
        if (includeLine) result += line + "\n";
    }
    if (result.Trim() == "") throw("Empty overview");
    return result.Trim();
}

void SavePageData(const string &in path, const string &in value) {
    try {
        IO::File file(path, IO::FileMode::Write);
        file.WriteLine(value);
    } catch { warn("Could not cache plugin information."); }
}

void LoadDetails(ref@ context) {
    auto item = cast<Package@>(context);
    InfoPage@ page = item.page;
    page.warning = "";
    string requestedTag = item.tag;
    try {
        string root = "https://raw.githubusercontent.com/" + item.Source() + "/HEAD/";
        string content;
        try {
            content = Fetch(root + "SLOPMARKET.md").String();
            page.overview = ForGame(content);
        } catch {
            content = Fetch(root + "README.md").String();
            page.overview = ForGame(content);
        }
        SavePageData(IO::FromStorageFolder(item.CacheKey() + ".md"), content);
        if (verboseLogging) trace("Overview loaded for " + item.id);
    } catch {
        page.warning = "Offline overview. ";
        warn(item.id + " overview: " + getExceptionInfo());
    }
    try {
        auto req = Fetch("https://api.github.com/repos/" + item.Source() + "/releases?per_page=20");
        auto entries = req.Json();
        page.ReadHistory(entries);
        SavePageData(IO::FromStorageFolder(item.CacheKey() + ".history.json"), Json::Write(entries));
        if (verboseLogging) trace("Release history loaded for " + item.id + " (" + page.notes.Length + ")");
    } catch {
        page.warning += "Could not refresh release notes.";
        warn(item.id + " history: " + getExceptionInfo());
    }
    page.fetched = item.tag == requestedTag && page.warning == "";
    page.nextFetch = Time::Stamp + 300;
    page.fetching = false;
}

void RefreshDetails(Package@ item) {
    if (item.page.fetching) return;
    item.page.fetching = true;
    startnew(LoadDetails, item);
}

void OpenDetails(Package@ item) {
    @details = item;
    showLog = false;
    InfoPage@ page = item.page;
    page.selected = 0;
    if (page.overview == "") {
        page.overview = Summary(item);
        try {
            auto pages = Json::FromFile("Pages.json");
            string key = item.sourceOwner == owner ? item.repo : item.Source();
            if (pages.HasKey(key)) page.overview = ForGame(string(pages[key]));
        } catch { warn("No bundled page for " + item.id); }
        string path = IO::FromStorageFolder(item.CacheKey() + ".md");
        if (IO::FileExists(path)) {
            try {
                IO::File file(path, IO::FileMode::Read);
                page.overview = ForGame(file.ReadToEnd());
            } catch { warn("Invalid cached overview for " + item.id); }
        }
        string history = IO::FromStorageFolder(item.CacheKey() + ".history.json");
        if (IO::FileExists(history)) {
            try { page.ReadHistory(Json::FromFile(history)); } catch { warn("Invalid cached notes for " + item.id); }
        }
        if (page.notes.Length == 0 && IO::FileExists(item.Cache())) {
            try { page.notes.InsertLast(Note(Json::FromFile(item.Cache()))); } catch {}
        }
    }
    if (!page.fetched && Time::Stamp >= page.nextFetch && !Limited()) RefreshDetails(item);
}

void InfoTab(bool logTab, const string &in label) {
    bool active = showLog == logTab;
    if (active) UI::PushStyleColor(UI::Col::Button,vec4(.04,.39,.40,1));
    if (UI::Button(label,vec2(145,30))) showLog = logTab;
    if (active) UI::PopStyleColor();
}

void DrawHistory(InfoPage@ page) {
    if (page.notes.Length == 0) {
        UI::TextDisabled(page.fetching ? "Loading release notes..." : "No saved notes. Try Refresh or open GitHub.");
        return;
    }
    UI::BeginChild("versions",vec2(136,0));
    UI::TextDisabled("RELEASES");
    for (uint i = 0; i < page.notes.Length; i++) {
        if (UI::Selectable(page.notes[i].tag + "##release" + i, page.selected == i)) page.selected = i;
    }
    UI::EndChild();
    UI::SameLine();
    auto note = page.notes[page.selected];
    UI::BeginChild("notes" + page.selected);
    UI::TextWrapped(note.title);
    UI::TextDisabled(note.date);
    UI::Separator();
    UI::Markdown(note.body);
    UI::EndChild();
}

void DrawDetails(Package@ item) {
    InfoPage@ page = item.page;
    UI::Dummy(vec2(0,4));
    if (UI::Button(Icons::ChevronLeft + "  Back",vec2(92,28))) {
        @details = null;
        return;
    }
    UI::SameLine();
    UI::Text("\\$6ed" + item.title);
    UI::SameLine();
    UI::TextDisabled((item.current == "" ? "Not installed" : "Installed " + item.current)
        + (item.latest == "" ? "" : "    Latest " + item.latest));
    UI::SameLine();
    Action(item);
    UI::Dummy(vec2(0,4));
    UI::TextDisabled(item.Source());
    InfoTab(false, Icons::List + "  Overview");
    UI::SameLine();
    InfoTab(true, Icons::History + "  Changelog");
    UI::SameLine();
    if (UI::Button(Icons::Github + "  GitHub",vec2(108,30)))
        OpenBrowserURL(item.Base() + (showLog ? "/releases" : ""));
    UI::SameLine();
    if (page.fetching) UI::TextDisabled("Refreshing...");
    else if (!Limited() && UI::Button(Icons::Refresh + "  Refresh",vec2(110,30))) RefreshDetails(item);
    UI::Separator();
    if (page.warning != "") UI::TextWrapped(page.warning);
    if (item.problem != "") UI::TextWrapped(item.problem);
    if (busy || item.selected) UI::TextWrapped(activity);
    UI::PushID(item.id);
    if (showLog) DrawHistory(page);
    else {
        UI::BeginChild("overview");
        UI::Markdown(page.overview);
        UI::EndChild();
    }
    UI::PopID();
}
