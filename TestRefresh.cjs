// Exercise the shipped AngelScript flow with fake time, storage and network.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const vm = require("node:vm");
const read = file => fs.readFileSync(__dirname + "/plugin/" + file, "utf8").replaceAll("\r","");
const main = read("Main.as"), api = read("Catalog.as");
const section = (s, start, end) => {
    assert(s.includes(start) && s.includes(end));
    return s.slice(s.indexOf(start), s.indexOf(end, s.indexOf(start)));
};
const logic = [
    section(api, "bool Limited()", "void ReadLimit()"),
    section(api, "int64 ResumeTime(", "Net::HttpRequest@ Fetch"),
    section(main, "bool Due(", "void Main()"),
    section(main, "void Main()", "// Store failures"),
    section(main, "Json::Value@ LookupRelease", "void ApplySelection()")
].join("\n")
    .replace(/^(?:void|bool|int64|Json::Value@) (\w+)\(/gm,"function $1(")
    .replace(/(?:const string &in |Package@ |Lookup@\[\] &inout |int64 |int |bool )(\w+)(?=[,)])/g,"$1")
    .replace("Net::HttpRequest@ req","req")
    .replace("Lookup@[] batch;","let batch = [];")
    .replace("Lookup result;","let result = {error:''};")
    .replace("@result.release","result.release")
    .replaceAll(/Text::TryParseInt64\((.*), (\w+)\);/g, "$2 = Number($1) || 0;")
    .replace(/IO::File output.*\n.*output.WriteLine.*;/,"savedResume = resume;")
    .replace(/\b(?:uint|int|auto|int64|bool|string) /g,"let ")
    .replaceAll("::",".").replaceAll("!is null","!== null")
    .replaceAll(".Length",".length").replaceAll(".InsertLast(",".push(")
    .replaceAll(".ToLower()",".toLowerCase()").replaceAll(".Trim()",".trim()")
    .replaceAll(".Contains(",".includes(").replaceAll("catch {","catch (exception) {")
    .replaceAll("getExceptionInfo()","String(exception)")
    .replace("while (true)", "for(let tick=0; tick<2; tick++)");
const row = (id, source=id) => ({
    id, title:id, Source:()=>source, latest:"", checkedAt:0, problem:"",
    Inspect(){}, Newer(){return false;}
});
function harness(catalog) {
    const s = {
        catalog, Time:{Stamp:100000}, automatic:true, busy:false, apiResume:0,
        retryCheck:"0", lastCheck:"0", catalogVersion:"", runningVersion:"",
        autoUpdates:true, visible:true, online:true, calls:[], raw:0,
        Meta:{GetPluginFromID:()=>({Version:"1.4.1"})},
        ReadLimit(){}, StartCatalog(){}, UpdaterActive:()=>false, sleep(){},
        verboseLogging:false, trace(){}, warn(){}, CountUpdates:()=>0, RunPendingUpdates:()=>false,
        FindPublisher:()=>({autoUpdate:true}),
        RefreshCatalog(){s.raw++; return s.online;},
        Latest(item) {
            s.calls.push(item.Source());
            const [code,headers={},message=""] = s.responses?.[item.id] ?? [200];
            if(!code) s.apiOffline=true;
            s.ObserveQuota({ResponseCode:()=>code,ResponseHeader:k=>headers[k]||"",String:()=>message});
            if(code!==200) throw Error("GitHub HTTP "+code);
            return "1.2";
        },
        SaveRelease(item,release){item.latest=release;item.checkedAt=s.Time.Stamp;item.problem="";}
    };
    vm.runInNewContext(logic,s);
    return s;
}

for(const game of ["tm2","turbo"]) {
    const rows = JSON.parse(read("CatalogV2.json")).packages
        .filter(r=>[game,"both"].includes(r.game)).map(r=>row(r.id||r.repo,(r.owner||"ydooWoody")+"/"+r.repo));
    rows.push(row("slopMarket"));
    assert.deepEqual(rows.filter(r=>r.Source()==="ydooWoody/StatsButBetter").map(r=>r.id),["StatsButBetter"]);
    assert.deepEqual(rows.filter(r=>r.Source()==="ydooWoody/TurboDeloaded").map(r=>r.id),game==="tm2"?["TurboDeloaded"]:[]);
    const n = rows.length;
    const s = harness(rows);
    s.Main();
    assert.equal(s.calls.length,n);
    assert.equal(s.raw,1);
    s.Refresh();
    assert.equal(s.calls.length,n);
    s.catalogVersion="1.4.0";
    s.RefreshCatalog=()=>{s.raw++;if(rows.length===n)rows.push(row("new"));return true;};
    s.Main();
    assert.deepEqual(s.calls.slice(n),["new"]);
    rows.push(row("missing"));
    s.Main();
    assert.deepEqual(s.calls.slice(n),["new","missing"]);
    s.Time.Stamp+=86400;
    s.Main();
    assert.equal(s.calls.length,2*(n+2));
    console.log(game,"cold",n,"repeat 0, upgrade 1, missing 1, daily",n+2);
}

const p=harness([row("a"),row("b","A"),row("c")]);
p.responses={a:[403,{"X-RateLimit-Remaining":"34"},"Forbidden"]};
p.Main();
assert.deepEqual(p.calls,["a","c"]);
assert(!p.Limited() && p.catalog[1].problem.includes("403"));
assert(!p.ShouldRefresh());
p.responses={};
p.Time.Stamp+=3600;
p.Main();
assert.deepEqual(p.calls,["a","c","a"]);
assert(p.catalog.every(i=>i.latest==="1.2"));

const q=harness([row("a"),row("b"),row("c")]);
q.Main();
q.Time.Stamp+=86400;
q.responses={b:[403,{"X-RateLimit-Remaining":"0","X-RateLimit-Reset":"187000"}]};
q.Main();
assert.equal(q.savedResume,187005);
assert(q.Limited() && !q.ShouldRefresh());
assert.deepEqual(q.calls.slice(3),["a","b"]);
assert(q.catalog.every(i=>i.latest==="1.2" && !i.problem));
q.responses={};
q.Time.Stamp=q.savedResume;
q.Main();
assert.deepEqual(q.calls.slice(5),["b","c"]);
assert.equal(q.ResumeTime(429,"",0,123,"",1000),1128);
assert.equal(q.ResumeTime(403,"10",4200,0,"secondary rate limit",1000),1900);
assert.equal(q.ResumeTime(200,"0",2700,0,"",1000),2705);
assert.equal(q.ResumeTime(403,"",0,0,"forbidden",1000),0);
q.online=false;
q.Time.Stamp+=86400;
q.Main();
assert(!q.ShouldRefresh() && q.catalog.every(i=>i.latest==="1.2"));
assert.equal(q.calls.length,7);
q.Time.Stamp+=3600;
q.automatic=false;
q.Main();
assert.equal(q.calls.length,7);
assert(!section(api,"void ReadRelease(","// Shared by").includes('latest = ""'));
const offline=harness([row("a"),row("b")]);
offline.responses={a:[0]};
offline.Main();
assert.deepEqual(offline.calls,["a"]);
assert(!offline.ShouldRefresh());
assert(read("Install.as").includes("Check(item);"));
assert(read("Market.as").includes("startnew(Refresh);"));
console.log("PASS partial failure, deduplication, quota pause/resume, offline and opt-out");
