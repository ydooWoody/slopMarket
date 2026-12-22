// The catalog may select repositories under the fixed owner. It cannot
// supply download URLs, paths, executable code or alternate update hosts.
bool SafeSlug(const string &in value, bool dots = false) {
    if (value.Length == 0 || value.Length > 90 || value.StartsWith(".") || value.EndsWith(".") || value.Contains("..")) return false;
    for (uint i = 0; i < value.Length; i++) {
        int c = value[i];
        if ((c >= 65 && c <= 90) || (c >= 97 && c <= 122) || (c >= 48 && c <= 57)) continue;
        if (c != 45 && c != 95 && !(dots && c == 46)) return false;
    }
    string key = value.ToLower().Split(".")[0];
    if (key == "slopmarket" || key == "con" || key == "prn" || key == "nul" || key == "aux") return false;
    if (key.Length == 4 && (key.StartsWith("com") || key.StartsWith("lpt")) && key[3] >= 48 && key[3] <= 57) return false;
    return true;
}

string Field(Json::Value@ entry, const string &in key, const string &in fallback = "") {
    if (!entry.HasKey(key)) return fallback;
    if (entry[key].GetType() != Json::Type::String) throw("Invalid field " + key);
    string value = entry[key];
    if (value.Length > 200 || value.Trim() == "" || value.Contains("#") || value.Contains("\n") || value.Contains("\r")) throw("Invalid text in " + key);
    return value;
}

void ReadCatalog(Json::Value@ root) {
    if (root is null || root.GetType() != Json::Type::Object || !root.HasKey("schema") ||
        int(root["schema"]) != 1 || !root.HasKey("packages")) throw("Unknown catalog schema");
    auto rows = root["packages"];
    if (rows.GetType() != Json::Type::Array || rows.Length == 0 || rows.Length > 64) throw("Invalid catalog size");
    Package@[] next;
    string[] ids;
    for (uint i = 0; i < rows.Length; i++) {
        auto row = rows[i];
        if (row.GetType() != Json::Type::Object) throw("Invalid catalog row");
        string game = Field(row, "game");
        if (game != "both" && game != "tm2" && game != "turbo") throw("Unknown game");
#if TURBO
        if (game == "tm2") continue;
#else
        if (game == "turbo") continue;
#endif
        string repo = Field(row, "repo");
        string id = Field(row, "id", repo);
        if (!SafeSlug(repo) || !SafeSlug(id) || (id != repo && !id.StartsWith(repo + "-")) ||
            ids.Find(id.ToLower()) >= 0) throw("Invalid or duplicate package ID");
        ids.InsertLast(id.ToLower());
        string title = Field(row, "title");
        Package item(repo, title, id);
        item.label = Field(row, "label", title);
        item.summary = Field(row, "summary");
        if (title == "" || item.summary == "") throw("Missing title or summary");
        item.versionAfter = Field(row, "versionAfter");
        item.legacyTag = Field(row, "legacyTag");
        item.legacyVersion = Field(row, "legacyVersion");
        if (item.legacyTag != "" && (!SafeSlug(item.legacyTag) || VersionNumber(item.legacyVersion) < 0))
            throw("Invalid legacy version");
        if (row.HasKey("conflicts")) {
            auto others = row["conflicts"];
            if (others.GetType() != Json::Type::Array || others.Length > 12) throw("Invalid conflicts");
            for (uint j = 0; j < others.Length; j++) {
                string other = others[j];
                if (!SafeSlug(other, true) || other.ToLower() == id.ToLower()) throw("Invalid conflicting ID");
                item.conflicts.InsertLast(other);
            }
        }
        item.Inspect();
        if (IO::FileExists(item.Cache())) {
            try { item.ReadRelease(Json::FromFile(item.Cache())); } catch { item.latest = ""; }
        }
        next.InsertLast(item);
    }
    if (next.Length == 0) throw("No compatible plugins");
    // Never let a remote row choose the market's source, identity or order.
    // Update all must finish every other package before unloading this one.
    Package market("slopMarket", "slopMarket", "slopMarket");
    market.label = market.title;
    market.summary = "Browse, install and update plugins, including slopMarket itself.";
    market.Inspect();
    if (IO::FileExists(market.Cache())) {
        try { market.ReadRelease(Json::FromFile(market.Cache())); } catch { market.latest = ""; }
    }
    next.InsertLast(market);
    catalog = next;
}

string CatalogCache() { return IO::FromStorageFolder("catalog-v1.cache"); }

void StartCatalog() {
    if (IO::FileExists(CatalogCache())) {
        try { ReadCatalog(Json::FromFile(CatalogCache())); return; }
        catch { warn("Ignoring invalid cached catalog."); }
    }
    ReadCatalog(Json::FromFile("Catalog.json"));
}

bool RefreshCatalog() {
    try {
        auto req = Fetch("https://raw.githubusercontent.com/" + owner + "/slopMarket/main/plugin/Catalog.json");
        string body = req.String();
        if (body.Length > 131072) throw("Catalog too large");
        ReadCatalog(req.Json());
        SavePageData(CatalogCache(), body);
        trace("Catalog refreshed with " + catalog.Length + " compatible plugins.");
        return true;
    } catch {
        warn("Using previous catalog. " + getExceptionInfo());
        return false;
    }
}
