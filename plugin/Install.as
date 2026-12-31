bool InMenu() {
    auto app = cast<CGameManiaPlanet>(GetApp());
    return app !is null && app.CurrentPlayground is null && app.Editor is null;
}

string FileDigest(const string &in path, uint expected = 0) {
    IO::File f(path, IO::FileMode::Read);
    uint size = f.Size();
    if (size < 22 || size > maxSize || (expected != 0 && size != expected)) throw("Unexpected package size");
    auto data = f.Read(size);
    if (data.ReadUInt32() != 0x04034b50) throw("Invalid .op archive");
    data.Seek(0);
    return HashBytes(data, size, true);
}
void Download(Package@ item) {
    string path = item.Stage();
    if (IO::FileExists(path)) IO::Delete(path);
    auto request = Fetch(item.url);
    request.SaveToFile(path);
    if (FileDigest(path, item.bytes) != item.digest) throw("SHA-256 mismatch");
}

void LoadPackage(Package@ item, const string &in version, bool preserveState, bool wasEnabled, bool restoring = false) {
    auto loaded = Meta::LoadPlugin(item.path, Meta::PluginSource::UserFolder, Meta::PluginType::Zip);
    if (loaded is null) throw("Openplanet could not load " + item.title + " " + version);
    if ((item.author != owner && loaded.Author != item.author) || loaded.ID != item.id || loaded.Name != item.title || loaded.Version != version) {
        if (loaded.ID != item.id) { Meta::UnloadPlugin(loaded); @loaded = null; yield(); }
        throw("Openplanet could not identify " + item.title + " " + version);
    }
    // A disabled handle is a valid installed package. Never force a fresh or disabled install on.
    if (preserveState && !wasEnabled && loaded.Enabled) loaded.Enabled = false;
    // Only restore a previously active trusted backup; never force a fresh disabled package on.
    if (restoring && wasEnabled && !loaded.Enabled) loaded.Enabled = true;
    if (preserveState && loaded.Enabled != wasEnabled)
        throw("Could not preserve enabled state for " + item.title + "; check the Openplanet log");
}

void Install(Package@ item, bool unattended = false) {
    if (item.id == "slopMarket" && !isUpdater) throw("Self-update requires the bundled updater");
    item.Inspect();
    if (!item.CanInstall() || (unattended && !item.Newer())) throw("Installation changed. Check again.");
    string before = item.current;
    bool wasEnabled = item.enabled;
    string requested = item.latest;
    // Never use cached metadata alone to authorize replacing a package.
    Check(item);
    if (item.latest != requested) throw("Release changed. Review the new version.");
    activity = "Downloading " + item.title + " " + item.latest;
    Download(item);
    item.Inspect();
    if (before != item.current || wasEnabled != item.enabled || !item.CanInstall()) throw("Installation changed during download");
    bool upgrade = before != "";
    string backup = item.Backup();
    string oldHash;
    auto index = Meta::PluginIndex();
    if (upgrade) {
        oldHash = FileDigest(item.path);
        if (IO::FileExists(backup)) IO::Delete(backup);
        IO::Copy(item.path, backup);
        if (FileDigest(backup) != oldHash) throw("Backup verification failed");
        item.Inspect();
        if (before != item.current || wasEnabled != item.enabled || !item.CanInstall()) throw("Installation changed during backup");
        index.AddTree(Meta::GetPluginFromID(item.id));
    }
    auto dependencies = index.TopologicalSort();
    array<bool> dependentEnabled;
    for (uint i = 0; i < dependencies.Length; i++) {
        auto dep = Meta::GetPluginFromID(dependencies[i].ID);
        dependentEnabled.InsertLast(dep !is null && dep.Enabled);
    }
    if (upgrade) {
        if (unattended && !CanAutoUpdate(item)) throw("Automatic update deferred. Try again from the menu.");
        auto previous = Meta::GetPluginFromID(item.id);
        Meta::UnloadPlugin(previous);
        @previous = null;
        yield();
    }
    activity = "Loading " + item.title;
    string failure;
    bool replaced = false;
    try {
        if (Meta::GetPluginFromID(item.id) !is null) throw("Plugin is still loaded");
        if (upgrade) {
            if (FileDigest(item.path) != oldHash) throw("Installed file changed");
            IO::Delete(item.path);
        } else if (IO::FileExists(item.path)) throw("Destination already exists");
        IO::Move(item.Stage(), item.path);
        replaced = true;
        if (FileDigest(item.path, item.bytes) != item.digest) throw("Could not verify installed file");
        LoadPackage(item, item.latest, upgrade, wasEnabled);
    } catch {
        failure = getExceptionInfo();
        auto failed = Meta::GetPluginFromID(item.id);
        if (replaced && failed !is null) {
            Meta::UnloadPlugin(failed);
            @failed = null;
            yield();
        }
        if (replaced && IO::FileExists(item.path)) IO::Delete(item.path);
        if (upgrade && Meta::GetPluginFromID(item.id) is null) {
            if (!IO::FileExists(item.path)) IO::Copy(backup, item.path);
            if (FileDigest(item.path) != oldHash) throw("Check backup in slopMarket storage");
            LoadPackage(item, before, true, wasEnabled, true);
        }
    }
    for (uint i = 0; i < dependencies.Length; i++) {
        auto dep = dependencies[i];
        if (dep.Path.Replace("\\","/").ToLower() == item.path.Replace("\\","/").ToLower()) continue;
        auto existing = Meta::GetPluginFromID(dep.ID);
        if (existing !is null) continue;
        auto restored = Meta::LoadPlugin(dep.Path, dep.Source, dep.Type);
        if (restored is null) failure = "Reload dependent plugins from Openplanet";
        else {
            if (!dependentEnabled[i] && restored.Enabled) restored.Enabled = false;
            if (restored.Enabled != dependentEnabled[i]) failure = "Check dependent plugin enabled state in Openplanet";
        }
    }
    if (failure != "") throw(failure);
}


