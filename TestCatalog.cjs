const fs = require("node:fs");
const assert = require("node:assert/strict");
const read = name => fs.readFileSync(__dirname + "/plugin/" + name, "utf8");
const registry = JSON.parse(read("CatalogV2.json"));
const legacy = JSON.parse(read("Catalog.json"));
assert.equal(legacy.schema, 1);
assert(legacy.packages.every(r => !r.owner));
const pages = JSON.parse(read("Pages.json"));
assert.equal(registry.schema, 2);
assert(registry.packages.length > 0 && registry.packages.length <= 64);
assert(Buffer.byteLength(read("CatalogV2.json")) <= 131072);

// Exercise the exact path-character and reserved-name rules using JS strings.
let source = read("Registry.as").split("string Field")[0]
  .replace("bool SafeSlug(const string &in value, bool dots", "function SafeSlug(value, dots")
  .replaceAll(".Length",".length").replaceAll(".Split(",".split(")
  .replaceAll(".StartsWith(",".startsWith(").replaceAll(".EndsWith(",".endsWith(")
  .replaceAll(".Contains(",".includes(").replaceAll(".ToLower()",".toLowerCase()")
  .replace("uint i","let i").replace("int c = value[i]", "let c = value.charCodeAt(i)")
  .replace("string key","let key").replaceAll("key[3]","key.charCodeAt(3)");
const safe = new Function(source+";return SafeSlug;")();
for(const invalid of ["", "a/b", "..", "abc..def", "foo\\bar", "CON", "prn", "lpt1","COM9","C:tmp","slopMarket","a.op","a b","foo%20bar","a".repeat(91)]) assert(!safe(invalid),invalid);
assert(safe("tm-ghosts2-0.7.2",true));
assert(!safe("SLOPMARKET"));
assert(pages.slopMarket.startsWith("# slopMarket"));
assert(read("Registry.as").includes('Package market("slopMarket", "slopMarket", "slopMarket")'));
assert(read("Registry.as").includes("next.InsertLast(market);\n    catalog = next;") ||
       read("Registry.as").includes("next.InsertLast(market);\r\n    catalog = next;"));
assert(!safe("slopMarketUpdater"));
const publishers = new Map([...read("Registry.as").matchAll(/Publisher\("([^"]+)", (true|false)\)/g)]
    .map(([,name,flag]) => [name, flag==="true"]));
assert.equal(publishers.get("BigBang1112"),true);
assert.equal(publishers.get("ydooWoody"),true);
const matches = new Function("repo","id",read("Registry.as").split("bool MatchesRepo")[1]
    .split("{")[1].split("}")[0].replaceAll(".Replace(", ".replaceAll(")
    .replaceAll(".ToLower()",".toLowerCase()").replace(".StartsWith(",".startsWith("));
assert(matches("vehicle-item-unlock","VehicleItemUnlock"));
assert(!matches("vehicle-item-unlock","PitStop"));
const canAuto = new Function("owner","item","autoUpdates","FindPublisher","InMenu",read("Main.as")
    .split("bool CanAutoUpdate")[1].split("{")[1].split("}")[0]
    .replace("auto publisher","const publisher").replace("!is null","!== null"));
const eligible = (author, newer=true, menu=true, enabled=true, id="VehicleItemUnlock") =>
    canAuto("ydooWoody",{author,id,repo:id,Newer:()=>newer},enabled,
        name=>publishers.has(name)?{autoUpdate:publishers.get(name)}:null,()=>menu);
assert(eligible("BigBang1112"));
assert(!eligible("unknown") && eligible("ydooWoody"));
publishers.set("manual",false);
assert(!eligible("manual"));
publishers.delete("manual");
assert(eligible("ydooWoody",true,true,true,"slopMarket"));
assert(!eligible("ydooWoody",true,false,true,"slopMarket"));
assert(!eligible("BigBang1112",false) && !eligible("BigBang1112",true,false));
assert(!eligible("BigBang1112",true,true,false));
assert(!eligible("BigBang1112",true,true,true,"slopMarket"));

// Run the queue logic with simulated installs and a worker handoff.
const queue = new Function("catalog","Install","StartUpdate","CanAutoUpdate",
  "const autoUpdates=true, InMenu=()=>true, Limited=()=>false, UI={ShowNotification(){}}, windowName='', warn=()=>{}, getExceptionInfo=()=>'failed';"+
  read("Main.as").split("bool RunPendingUpdates() {")[1].split("\n}")[0]
    .replaceAll("uint ","let ").replace("auto item","const item")
    .replaceAll(".Length",".length").replace("UI::","UI."));
for(const fail of [false,true]){
  const calls=[];
  const items=["first","second","slopMarket"].map(id=>({id,pendingAuto:true,problem:"",Inspect(){}}));
  const handoff=queue(items,item=>{ calls.push(item.id); if(fail)throw Error(); },
    (item,automatic)=>{ assert(automatic); calls.push(item.id); },()=>true);
  assert.equal(handoff,!fail);
  assert.deepEqual(calls,fail?["first","second"]:["first","second","slopMarket"]);
}

function validate(rows,game){

  const ids = new Set();
  for(const r of rows) {
    assert(publishers.has(r.owner ?? "ydooWoody") && !("autoUpdate" in r) && !("author" in r) && !("sourceOwner" in r));
    assert(["tm2","turbo","both"].includes(r.game));
    if(r.game!=="both" && game!==r.game)continue;
    const id=r.id || r.repo;
    assert(safe(id) && safe(r.repo) && matches(r.repo,id));
    assert(!ids.has(id.toLowerCase()));ids.add(id.toLowerCase());
    for(const v of [r.title,r.summary,r.label||r.title])assert(v.trim() && v.length<=200 && !/[#\r\n]/.test(v));
    for(const alt of r.conflicts||[])assert(safe(alt,true) && alt.toLowerCase()!==id.toLowerCase());
    if(pages[r.repo])assert(pages[r.repo].startsWith("# ") && pages[r.repo].includes("\n- "));
    if(r.versionAfter)assert.equal(("TM2 1.3.0 and Turbo 1.0.0").split(r.versionAfter)[1],"1.0.0");
  }
  assert(ids.size>0);
  assert(!ids.has("slopmarket"));
  ids.add("slopmarket");
  return ids;
}
for(const game of ["tm2","turbo"]){
  const ids=validate(registry.packages,game);
  assert.equal(ids.has("vehicleitemunlock"),game==="tm2");
  assert.equal(ids.has("reminiscence"),game==="tm2");
  console.log(game,Array.from(ids).join(", "));
}
const rem=registry.packages.filter(r=>r.repo.toLowerCase()==="reminiscence");
assert.equal(rem.length,1);
assert.deepEqual([rem[0].owner,rem[0].repo,rem[0].id,rem[0].title,rem[0].game],
  ["BigBang1112","reminiscence","Reminiscence","Reminiscence","tm2"]);
assert(!legacy.packages.some(r=>r.repo.toLowerCase()==="reminiscence"));
assert.throws(()=>validate([...registry.packages,rem[0]],"tm2"));
const vehicle=registry.packages.find(r=>r.id==="VehicleItemUnlock");
assert.equal(vehicle.owner,"BigBang1112");
assert.equal(vehicle.title,"Vehicle Item Unlock");
for(const row of [{owner:"unknown"},{autoUpdate:true},{repo:"slopMarket"},{id:"../Bad"}])
  assert.throws(()=>validate([{...vehicle,...row}],"tm2"));
assert.throws(()=>validate([vehicle,{...vehicle,owner:"ydooWoody",id:"vehicleitemunlock"}],"tm2"));

const altId="stop-alt-blocking-inputs";
const altRow=registry.packages.find(r=>r.repo===altId);
assert.equal(altRow.title,"Patch: Stop ALT blocking inputs");
assert.equal(altRow.game,"tm2");
assert.equal(altRow.id??altRow.repo,altId);
assert(altRow.summary.includes("XertroV") && altRow.summary.includes("Openplanet"));
assert(altRow.conflicts.includes("patch-stop-alt-blocking-inputs-0.1.0"));
assert(altRow.conflicts.includes("tm2-stop-alt-blocking-inputs"));
for(const list of [registry,legacy]){
  assert.deepEqual(list.packages.filter(r=>r.repo===altId),[altRow]);
  assert(validate(list.packages,"tm2").has(altId));
  assert(!validate(list.packages,"turbo").has(altId));
  assert.throws(()=>validate([...list.packages,altRow],"tm2"));
}

for(const list of [registry,legacy]){
  const entries=list.packages.filter(r=>r.repo.toLowerCase()==="turbodeloaded");
  assert.equal(entries.length,1);
  const [entry]=entries;
  assert.deepEqual([entry.owner??"ydooWoody",entry.repo,entry.id??entry.repo,entry.title,entry.game],
    ["ydooWoody","TurboDeloaded","TurboDeloaded","TurboDeloaded","tm2"]);
  assert(entry.conflicts.includes("TurboNativeSolo"));
  assert(validate(list.packages,"tm2").has("turbodeloaded"));
  assert(!validate(list.packages,"turbo").has("turbodeloaded"));
  assert.throws(()=>validate([...list.packages,entry],"tm2"));
}

// Only supported publishers and packages should be available on a fresh install.
assert.deepEqual([...publishers.keys()].sort(),["BigBang1112","XertroV","ydooWoody"]);
for(const list of [registry,legacy]){
  const stats=list.packages.filter(r=>r.repo==="StatsButBetter");
  assert.equal(stats.length,1);
  assert.equal(stats[0].game,"both");
  assert.equal(stats[0].id??stats[0].repo,"StatsButBetter");
  assert(!stats[0].versionAfter);
  assert(stats[0].conflicts.includes("StatsButBetter-Turbo"));
  for(const r of list.packages){
    assert(!/^woodyupdater$/i.test(r.repo));
    assert(!/^woodyupdater$/i.test(r.id??r.repo));
  }
}
assert(pages["tm-no-auto-pause"].includes("XertroV"));
assert.equal(pages.slopMarket,fs.readFileSync(__dirname+"/SLOPMARKET.md","utf8").replaceAll("\r","").trim());
for(const bad of [{owner:"unapproved"},{autoUpdate:true},{author:"unapproved"},{sourceOwner:"unapproved"}])
  assert.throws(()=>validate([{...vehicle,...bad}],"tm2"));
assert.equal(publishers.get("XertroV"),false);
assert(!publishers.has("clankercode") && !publishers.has("xertrov"));
assert(!eligible("XertroV"));
const mirror="tm-no-auto-pause";
const mirrored=registry.packages.find(r=>r.repo===mirror);
assert.deepEqual(legacy.packages.find(r=>r.repo===mirror),mirrored);
assert.equal(mirrored.title,"No Auto-Pause");
assert.equal(mirrored.game,"turbo");
assert(mirrored.summary.includes("XertroV"));
for(const list of [registry,legacy]){
  assert.equal(list.packages.filter(r=>r.repo===mirror).length,1);
  assert(validate(list.packages,"turbo").has(mirror));
  assert(!validate(list.packages,"tm2").has(mirror));
}
const sourceOwner="ydooWoody";
const credit=new Function("owner","login","repo","id","title","game",
  read("Registry.as").split("string PackageAuthor(")[1].split("{").slice(1).join("{")
    .replaceAll("\r","").split("\n}\n")[0].replace(".ToLower()",".toLowerCase()"));
const args=[sourceOwner,sourceOwner,mirror,mirror,mirrored.title,"turbo"];
assert.equal(credit(...args),"XertroV");
assert.equal(credit(sourceOwner,"XertroV","Listed","Listed","Listed","tm2"),"XertroV");
assert.equal(credit(sourceOwner,"BigBang1112",vehicle.repo,vehicle.id,vehicle.title,vehicle.game),"BigBang1112");
assert.equal(credit(sourceOwner,sourceOwner,"PhotoFinish","PhotoFinish","PhotoFinish","turbo"),sourceOwner);
for(const [idx,v] of [[2,mirror.toUpperCase()],[3,mirror+"-alt"],[4,"Wrong title"],[5,"both"],[5,"tm2"]]){
  const bad=[...args]; bad[idx]=v;
  assert.throws(()=>credit(...bad));
}
for(const bad of [{owner:"clankercode"},{owner:"xertrov"},{autoUpdate:true},{author:"XertroV"},{sourceOwner:sourceOwner}])
  assert.throws(()=>validate([{...mirrored,...bad}],"turbo"));
const catalogCode=read("Catalog.as");
assert(catalogCode.includes('return sourceOwner + "/" + repo;'));
assert(catalogCode.includes('author != owner && p.Author != author'));
assert(read("Install.as").includes('item.author != owner && loaded.Author != item.author'));
assert(read("Registry.as").includes("item.author = PackageAuthor(author, repo, id, title, game)"));
const conflict=new Function("conflicts","Meta","IO",
  catalogCode.split("string Conflict() {")[1].split("\n    }")[0]
  .replace("uint i","let i").replace(".Length",".length").replace("string other","const other")
  .replaceAll("::",".").replace("!is null","!== null"));
for(const alt of [...registry.packages.find(r=>r.repo==="StatsButBetter").conflicts,...mirrored.conflicts,...altRow.conflicts,...registry.packages.find(r=>r.repo==="TurboDeloaded").conflicts]) {
  for(const path of ["Plugins/"+alt+".op","Plugins/"+alt+"/info.toml"]){
    assert.equal(conflict([alt],{GetPluginFromID:()=>null},{FromDataFolder:p=>p,FileExists:p=>p===path}),alt);
  }
  assert.equal(conflict([alt],{GetPluginFromID:id=>id===alt?{}:null},{FromDataFolder:p=>p,FileExists:()=>false}),alt);
}
assert.equal(conflict(["StatsButBetter-Turbo"],{GetPluginFromID:()=>null},{FromDataFolder:p=>p,FileExists:()=>false}),"");
console.log("PASS publisher policy, approved Turbo mirror, unified StatsButBetter and duplicate guards");
