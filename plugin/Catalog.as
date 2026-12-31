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
    string sourceOwner = owner;
    string repo, id, title, label, summary, path, current, blocked;
    string[] conflicts;
    string conflictID, versionAfter, legacyTag, legacyVersion;
    string latest, tag, url, digest, problem;
    uint bytes;
    bool selected, pendingAuto, enabled;
    int64 checkedAt = 0;

    Package(const string &in slug, const string &in label, const string &in filename) {
        repo = slug;
        id = filename == "" ? slug : filename;
        title = label;

        path = IO::FromDataFolder("Plugins/" + id + ".op");
    }

    string Source() { return sourceOwner + "/" + repo; }
    string Base() { return "https://github.com/" + Source(); }
    string CacheKey() { return sourceOwner == owner ? id : sourceOwner + "." + repo + "." + id; }
    // The temporary updater and the market use the same profile and backup.
    string Backup() { return MarketStorage(id + ".previous"); }
    string Stage() { return MarketStorage(id + ".download"); }
    string Cache() { return MarketStorage(CacheKey() + ".json"); }
    void Restore() {
        if (!IO::FileExists(Cache())) return;
        try {
            ReadRelease(Json::FromFile(Cache()));
            checkedAt = IO::FileModifiedTime(Cache());
        } catch { checkedAt = 0; }
    }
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
        enabled = false;
        auto p = Meta::GetPluginFromID(id);
        if (p !is null) { current = p.Version; enabled = p.Enabled; }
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
            || !IO::FileExists(path) || p.Name != title || VersionNumber(current) < 0) {
            blocked = "Unmanaged";
        }
    }

    void ReadRelease(Json::Value@ release) {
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

// Shared by release checks, history and the temporary updater in this profile.
int64 apiResume = 0;
bool apiOffline = false;
bool Limited() { return apiResume > Time::Stamp; }

void ReadLimit() {
    string path = MarketStorage("github.retry");
    if (!IO::FileExists(path)) return;
    try {
        IO::File input(path, IO::FileMode::Read);
        int64 saved = 0;
        if (Text::TryParseInt64(input.ReadToEnd().Trim(), saved) && saved > apiResume)
            apiResume = saved;
    } catch { warn("Could not read GitHub retry time."); }
}

int64 ResumeTime(int code, const string &in remaining, int64 reset, int64 retry,
                 const string &in message, int64 now) {
    bool exhausted = remaining == "0";
    bool throttled = code == 429 || (code == 403 && (retry > 0 ||
        message.Contains("rate limit") || message.Contains("abuse detection")));
    if (!exhausted && !throttled) return 0;
    int64 until = exhausted && reset > now ? reset : 0;
    if (retry > 0 && now + retry > until) until = now + retry;
    return until > now ? until + 5 : now + 900;
}

void ObserveQuota(Net::HttpRequest@ req) {
    int code = req.ResponseCode();
    string remaining = req.ResponseHeader("X-RateLimit-Remaining").Trim();
    if (remaining != "0" && code != 403 && code != 429) return;
    int64 reset = 0, retry = 0;
    Text::TryParseInt64(req.ResponseHeader("X-RateLimit-Reset").Trim(), reset);
    Text::TryParseInt64(req.ResponseHeader("Retry-After").Trim(), retry);
    string message = code == 403 ? req.String().ToLower() : "";
    int64 resume = ResumeTime(code, remaining, reset, retry, message, Time::Stamp);
    if (resume <= apiResume) return;
    apiResume = resume;
    try {
        IO::File output(MarketStorage("github.retry"), IO::FileMode::Write);
        output.WriteLine("" + resume);
    } catch { warn("Could not save GitHub retry time."); }
}

Net::HttpRequest@ Fetch(const string &in url) {
    bool api = url.StartsWith("https://api.github.com/");
    if (api && Limited()) throw("GitHub rate limited");
    auto req = Net::HttpGet(url);
    if (req is null) {
        if (api) apiOffline = true;
        throw("Could not connect");
    }
    uint started = Time::Now;
    while (!req.Finished()) {
        if (Time::Now - started > 30000) {
#if !TURBO
            req.Cancel();
#endif
            if (api) apiOffline = true;
            throw("GitHub timed out");
        }
        yield();
    }
    if (api && req.ResponseCode() <= 0) apiOffline = true;
    if (api) ObserveQuota(req);
    if (req.ResponseCode() != 200) {
        if (api && Limited()) throw("GitHub rate limited");
        throw("GitHub HTTP " + req.ResponseCode());
    }
    return req;
}

Json::Value@ Latest(Package@ item) {
    auto req = Fetch("https://api.github.com/repos/" + item.Source() + "/releases/latest");
    return req.Json();
}

void SaveRelease(Package@ item, Json::Value@ release) {
    item.problem = "";
    item.ReadRelease(release);
    item.checkedAt = Time::Stamp;
    try {
        IO::File cache(item.Cache(), IO::FileMode::Write);
        cache.WriteLine(Json::Write(release));
    } catch { warn("Could not cache " + item.id); }
}

// Installation always requires a live request, even after a successful check.
void Check(Package@ item) {
    SaveRelease(item, Latest(item));
}

