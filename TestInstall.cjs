const fs=require('fs'), assert=require('assert/strict'), vm=require('vm');
const read=f=>fs.readFileSync(__dirname+'/plugin/'+f,'utf8');
const raw=read('Install.as'), cat=read('Catalog.as');
const install=raw.slice(raw.indexOf('void LoadPackage'));
const translated=install
 .replace(/^(void) (\w+)\(/gm,'function $2(')
 .replace(/Package@ |const string &in |bool (?=preserveState|wasEnabled(?=[,)])|restoring =|unattended =)/g,'')
 .replaceAll('array<bool> dependentEnabled;','let dependentEnabled=[];')
 .replace(/\b(auto|uint|bool|string) (\w+)(?=\s*[=;])/g,'let $2')
 .replaceAll('::','.').replaceAll('!is null','!== null').replaceAll(' is null',' === null')
 .replaceAll('@loaded = null','loaded = null').replaceAll('@previous = null','previous = null').replaceAll('@failed = null','failed = null')
 .replaceAll('.Length','.length').replaceAll('.InsertLast(','.push(').replaceAll('.Replace(','.replaceAll(').replaceAll('.ToLower()','.toLowerCase()')
 .replaceAll('yield();','tick();').replaceAll('catch {','catch (exception) {').replaceAll('getExceptionInfo()','String(exception)')
 .replace(/let oldHash;/g,'let oldHash="";').replace(/let failure;/g,'let failure="";');
function scenario({old=null,enabled=true,nextEnabled=true,identity=true,corrupt=false,flip=false,dependency=false}={}){
 const path='plugin.op',files=new Map(),plugins=new Map(), item={id:'p',title:'P',author:'owner',path,current:'',enabled:false,latest:'1.2',bytes:1,digest:'new',repo:'p',
  Inspect(){const p=plugins.get('p');this.current=p?.Version||'';this.enabled=p?.Enabled||false},
  CanInstall(){return true},Newer(){return !!old},Backup(){return 'backup'},Stage(){return 'stage'}};
 const plugin=(version,on,ok=true,id='p')=>({ID:id,Author:'owner',Name:ok?'P':'bad',Version:version,Enabled:on});
 if(old){files.set(path,'old');plugins.set('p',plugin(old,enabled))}
 if(dependency)plugins.set('d',plugin('1.0',false,true,'d'));
 const s={owner:'owner',isUpdater:false,activity:'',tick(){},CanAutoUpdate:()=>true,Check(){},Download(){files.set('stage',corrupt?'bad':'new');if(flip)plugins.get('p').Enabled=!plugins.get('p').Enabled},FileDigest:(p)=>{if(!files.has(p))throw Error('missing');return files.get(p)},
 IO:{FileExists:p=>files.has(p),Delete:p=>files.delete(p),Copy:(a,b)=>files.set(b,files.get(a)),Move:(a,b)=>{files.set(b,files.get(a));files.delete(a)}},
 Meta:{PluginSource:{UserFolder:1},PluginType:{Zip:1},PluginIndex:()=>({AddTree(){},TopologicalSort(){return dependency?[{ID:'d',Path:'dep.op',Source:1,Type:1}]:[]}}),GetPluginFromID:id=>plugins.get(id)??null,UnloadPlugin:p=>{plugins.delete(p.ID);if(dependency)plugins.delete('d')},LoadPlugin:(p)=>{if(p==='dep.op'){const v=plugin('1.0',true,true,'d');plugins.set('d',v);return v} const isOld=files.get(p)==='old', v=plugin(isOld?old:'1.2',isOld?enabled:nextEnabled,isOld||identity);plugins.set('p',v);return v}}};
 vm.runInNewContext(translated,s);let error='';try{s.Install(item)}catch(e){error=String(e)}return {error,files,plugins};
}
for (const [label,x,hash,on,err] of [
 ['fresh active',{},'new',true,false],
 ['fresh remembers disabled',{nextEnabled:false},'new',false,false],
 ['disabled upgrade',{old:'1.1',enabled:false,nextEnabled:false},'new',false,false],
 ['disabled upgrade native tries enabled',{old:'1.1',enabled:false,nextEnabled:true,dependency:true},'new',false,false],
 ['enabled upgrade',{old:'1.1'},'new',true,false],
 ['enabled unexpectedly disabled rollback',{old:'1.1',nextEnabled:false},'old',true,true],
 ['fresh wrong identity',{identity:false},undefined,undefined,true],
 ['disabled wrong identity rollback',{old:'1.1',enabled:false,identity:false},'old',false,true],
 ['corrupt rollback',{old:'1.1',corrupt:true},'old',true,true],
 ['changed enablement during download',{old:'1.1',flip:true},'old',false,true],
]){
 const r=scenario(x);assert.equal(r.files.get('plugin.op'),hash,label+' artifact');assert.equal(r.plugins.get('p')?.Enabled,on,label+' enabled');assert.equal(!!r.error,err,label+' outcome');if(x.dependency)assert.equal(r.plugins.get('d').Enabled,false,label+' dependency');
}
assert(!cat.includes('!p.Enabled || p.Name'));
assert(cat.includes('enabled = p.Enabled;'));
for(const f of ['Main.as','Info.as','Registry.as','SelfUpdate.as'])for(const line of read(f).split('\n'))if(line.includes('trace('))assert(line.includes('if (verboseLogging) trace('),f);
assert(read('Main.as').includes('bool verboseLogging = false;'));
assert(read('Market.as').includes('Disabled'));
console.log('PASS 10 exact-flow simulated install, enablement, rollback and hash/state races; dependency state and quiet default checks.');
