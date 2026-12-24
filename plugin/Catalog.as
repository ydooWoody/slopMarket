const string owner = "ydooWoody";
const uint maxSize = 16 * 1024 * 1024;

int64 VersionNumber(string v) {
    if (v.StartsWith("v")) v = v.SubStr(1);
    auto parts = v.Split(".");
    if (parts.Length < 2 || parts.Length > 4) return -1;
    int64 result = 0;
    for (uint i = 0; i < 4; i++) {
        result *= 10000;
        if (i >= parts.Length) continue;
        string field = parts[i];
        if (field.Length == 0 || field.Length > 4) return -1;
        int n = 0;
        for (int j = 0; j < field.Length; j++) {
            if (field[j] < 48 || field[j] > 57) return -1;
            n = 10 * n + int(field[j]) - 48;
        }
        result += n;
    }
    return result;
}

class Package {
    InfoPage page;
    string author = owner;
    string repo, id, title, label, summary, path, current, blocked;
    string[] conflicts;
    string conflictID, versionAfter, legacyTag, legacyVersion;
    string latest, tag, url, digest, problem;
    uint bytes;
    bool selected, pendingAuto;

    Package(const string &in slug, const string &in label, const string &in filename) {
        repo = slug;
        id = filename == "" ? slug : filename;
        title = label;

        path = IO::FromDataFolder("Plugins/" + id + ".op");
    }

    string Source() { return author + "/" + repo; }
    string Base() { return "https://github.com/" + Source(); }
    string CacheKey() { return author == owner ? id : author + "." + repo + "." + id; }
    // The temporary updater and the market use the same profile and backup.
    string Backup() { return MarketStorage(id + ".previous"); }
    string Stage() { return MarketStorage(id + ".download"); }
    string Cache() { return MarketStorage(CacheKey() + ".json"); }
    bool Newer() { return blocked == "" && current != "" && VersionNumber(latest) > VersionNumber(current); }
    bool CanInstall() { return blocked == "" && latest != "" && (current == "" || Newer()); }

    string Conflict() {
        for (uint i = 0; i < conflicts.Length; i++) {
            string other = conflicts[i];
            if (Meta::GetPluginFromID(other) !is null ||
                IO::FileExists(IO::FromDataFolder("Plugins/" + other + "/info.toml")) ||
                IO::FileExists(IO::FromDataFolder("Plugins/" + other + ".op"))) return other;
        }
        return "";
    }

    void Inspect() {
        conflictID = Conflict();
        blocked = "";
        current = "";
        auto p = Meta::GetPluginFromID(id);
        if (p !is null) current = p.Version;
        if (IO::FileExists(IO::FromDataFolder("Plugins/" + id + "/info.toml"))
            || (p !is null && p.Type == Meta::PluginType::Folder)) {
            blocked = "Source folder";
        } else if (conflictID != "") {
            blocked = "Other build";
            auto other = Meta::GetPluginFromID(conflictID);
            if (other !is null) current = other.Version;
        } else if (p is null) {
            if (id == "slopMarket") blocked = "Unmanaged";
            if (IO::FileExists(path)) blocked = "Not loaded";
        } else if (p.Type != Meta::PluginType::Zip || p.Source != Meta::PluginSource::UserFolder
            || p.SourcePath.Replace("\\","/").ToLower() != path.Replace("\\","/").ToLower()
            || (author != owner && p.Author != author)
            || !IO::FileExists(path) || !p.Enabled || p.Name != title || VersionNumber(current) < 0) {
            blocked = "Unmanaged";
        }
    }

    void ReadRelease(Json::Value@ release) {
        latest = "";
        if (release is null || release.GetType() != Json::Type::Object
            || bool(release["draft"]) || bool(release["prerelease"])) throw("No stable release");
        string t = release["tag_name"];
        string v = t.StartsWith("v") ? t.SubStr(1) : t;
        if (legacyTag != "" && t == legacyTag) v = legacyVersion;
        else if (VersionNumber(v) < 0 || v.StartsWith("v")) throw("Unsupported release tag");
        if (versionAfter != "") {
            string titleLine = release["name"];
            auto fields = titleLine.Split(versionAfter);
            if (fields.Length != 2) throw("Missing platform version");
            v = fields[1].Split(" ")[0];
            if (VersionNumber(v) < 0) throw("Invalid platform version");
        }
        auto assets = release["assets"];
        string expected = Base() + "/releases/download/" + t + "/" + id + ".op";
        for (uint i = 0; i < assets.Length; i++) {
            auto a = assets[i];
            if (string(a["name"]) != id + ".op" || string(a["state"]) != "uploaded") continue;
            string hash = a["digest"];
            int size = int(a["size"]);
            if (string(a["browser_download_url"]) != expected || !hash.StartsWith("sha256:")
                || hash.Length != 71 || size < 22 || size > int(maxSize)) throw("Invalid GitHub asset");
            if (tag != t) page.fetched = false;
            tag = t;
            url = expected;
            digest = hash.SubStr(7).ToLower();
            bytes = uint(size);
            latest = v;
            return;
        }
        throw("No matching .op file");
    }
}

Net::HttpRequest@ Fetch(const string &in url) {
    auto req = Net::HttpGet(url);
    if (req is null) throw("Could not connect");
    uint started = Time::Now;
    while (!req.Finished()) {
        if (Time::Now - started > 30000) {
#if !TURBO
            req.Cancel();
#endif
            throw("GitHub timed out");
        }
        yield();
    }
    if (req.ResponseCode() != 200) throw("GitHub HTTP " + req.ResponseCode());
    return req;
}

void Check(Package@ item) {
    item.problem = "";
    item.latest = "";
    auto req = Fetch("https://api.github.com/repos/" + item.Source() + "/releases/latest");
    auto release = req.Json();
    item.ReadRelease(release);
    try {
        IO::File cache(item.Cache(), IO::FileMode::Write);
        cache.WriteLine(Json::Write(release));
    } catch { warn("Could not cache " + item.id); }
}

