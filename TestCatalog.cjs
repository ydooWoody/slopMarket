const fs = require("node:fs");
const assert = require("node:assert/strict");
const read = name => fs.readFileSync(__dirname + "/plugin/" + name, "utf8");
const registry = JSON.parse(read("Catalog.json"));
const pages = JSON.parse(read("Pages.json"));
assert.equal(registry.schema, 1);
assert(registry.packages.length > 0 && registry.packages.length <= 64);
assert(Buffer.byteLength(read("Catalog.json")) <= 131072);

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
for(const game of ["tm2","turbo"]){
  const ids = new Set();
  for(const r of registry.packages) {
    assert(["tm2","turbo","both"].includes(r.game));
    if(r.game!=="both" && game!==r.game)continue;
    const id=r.id || r.repo;
    assert(safe(id) && safe(r.repo) && (id===r.repo || id.startsWith(r.repo+"-")));
    assert(!ids.has(id.toLowerCase()));ids.add(id.toLowerCase());
    for(const v of [r.title,r.summary,r.label||r.title])assert(v.trim() && v.length<=200 && !/[#\r\n]/.test(v));
    for(const alt of r.conflicts||[])assert(safe(alt,true) && alt.toLowerCase()!==id.toLowerCase());
    if(pages[r.repo])assert(pages[r.repo].startsWith("# ") && pages[r.repo].includes("\n- "));
    if(r.versionAfter)assert.equal(("TM2 1.3.0 and Turbo 1.0.0").split(r.versionAfter)[1],"1.0.0");
  }
  assert(ids.size>0);
  assert(!ids.has("slopmarket"));
  ids.add("slopmarket");
  console.log(game,Array.from(ids).join(", "));
}
