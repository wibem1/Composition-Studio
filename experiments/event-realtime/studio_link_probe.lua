-- Exercise the actual embedded Studio controller, not a copied implementation.
local R=reaper
local report=assert(os.getenv("EVENT_REALTIME_REPORT"))
local root=assert(os.getenv("EVENT_REALTIME_ROOT"))
local P,name=R.EnumProjects(-1,"")
local function run()
 assert(name=="" and R.CountTracks(P)==0,"Expected empty project")
 R.InsertTrackAtIndex(0,true)
 local tr=assert(R.GetTrack(P,0))
 R.SetOnlyTrackSelected(tr)
 local dst=R.TrackFX_AddByName(tr,"JS:Realtime Probe Target.jsfx",false,1)
 assert(dst>=0)
 local guid=R.TrackFX_GetFXGUID(tr,dst)
 local touch={false,0,0,0}
 local proxy=setmetatable({GetLastTouchedFX=function() return table.unpack(touch) end},{__index=R})
 local env=setmetatable({vocal_view={},reaper=proxy},{__index=_G})
 assert(loadfile(root.."/src/ui/event_modulation.lua","t",env))()
 local live=assert(env.vocal_view.event.live)
 assert(select(2,live.classify('VANIX','Morph'))==100)
 assert(select(2,live.classify('VANIX','S1 Filter Cutoff'))==95)
 assert(select(2,live.classify('VANIX','S2 FM Depth'))==90)
 assert(select(2,live.classify('VANIX','Morph OSC1 Pulse Width'))==85)
 assert(select(2,live.classify('VANIX','Category'))==0)
 assert(select(2,live.classify('VANIX','S1 Sync/FM Algo'))==0)
 assert(select(2,live.classify('VANIX','Master gain'))==0)
 live.refresh()
 assert(not pcall(live.learn),"Missing touch accepted")
 touch={true,2,dst,0};assert(not pcall(live.learn),"Foreign track accepted")
 touch={true,1,dst,0};live.learn()
 assert(live.targets[live.target].guid==guid and live.targets[live.target].p==0,"Learn failed")
 for i,t in ipairs(live.targets) do if t.guid==guid and t.p==0 then live.target=i;break end end
 assert(live.targets[live.target].guid==guid and live.targets[live.target].p==0)
 live.source=2;live.absolute=0;live.low=0;live.high=1;live.attack=0;live.release=0
 live.link()
 assert(R.TrackFX_GetCount(tr)==2,"Expected source and target")
 local target=1
 assert(R.TrackFX_GetFXGUID(tr,target)==guid,"Source not inserted before target")
 local function get(k)
  local ok,v=R.TrackFX_GetNamedConfigParm(tr,target,"param.0."..k)
  return ok and tonumber(v) or nil
 end
 assert(get("plink.active")==1 and get("plink.effect")==0 and get("plink.param")==16)
 assert(math.abs(get("plink.scale")-1)<1e-6)
 assert(not R.GetFXEnvelope(tr,target,0,false),"Unexpected automation")
 assert(not pcall(live.link),"Existing link overwritten")
 assert(R.TrackFX_GetCount(tr)==2 and get("plink.active")==1)
 local label=R.Undo_CanUndo2(P)
 assert(label and label:find("Event Modulation Realtime",1,true),"Undo missing")
 R.Undo_DoUndo2(P)
 tr=assert(R.GetTrack(P,0))
 assert(R.TrackFX_GetCount(tr)==1 and R.TrackFX_GetFXGUID(tr,0)==guid,"Undo failed")
 R.Undo_DoRedo2(P)
 tr=assert(R.GetTrack(P,0))
 assert(R.TrackFX_GetCount(tr)==2 and R.TrackFX_GetFXGUID(tr,1)==guid and get("plink.active")==1,"Redo failed")
 live.refresh()
 touch={true,1,1,0};live.learn()
 local rows=live.matrix()
 assert(#rows==1 and rows[1].active and rows[1].source==2,"Matrix detection failed")
 live.toggle()
 assert((get("plink.active") or 0)==0 and (get("mod.active") or 0)==0,"A/B disable failed")
 rows=live.matrix();assert(#rows==1 and not rows[1].active,"Disabled link missing")
 live.toggle()
 assert(get("plink.active")==1 and get("mod.active")==1,"A/B enable failed")
 local dst2=R.TrackFX_AddByName(tr,"JS:Realtime Probe Target.jsfx",false,-1)
 assert(dst2>=2)
 local guid2=R.TrackFX_GetFXGUID(tr,dst2)
 live.refresh()
 touch={true,1,dst2,0};live.learn()
 assert(live.targets[live.target].guid==guid2)
 live.source=3;live.absolute=.5;live.low=.2;live.high=.3;live.reverse=true
 live.attack=25;live.release=200
 live.link()
 assert(R.TrackFX_GetCount(tr)==4)
 rows=live.matrix();assert(#rows==2,"Multiple mappings lost")
 local a,b
 for _,m in ipairs(rows) do if m.source==2 then a=m elseif m.source==3 then b=m end end
 assert(a and b and a.src~=b.src,"Shared smoothing source")
 assert(math.abs(a.low+a.high-1)<1e-6 and math.abs(b.low+b.high-.5)<1e-6 and math.abs(b.base-.5)<1e-6,"Range config incorrect")
 assert(math.abs(R.TrackFX_GetParam(tr,a.src,8))<1e-6 and math.abs(R.TrackFX_GetParam(tr,b.src,8)-25)<1e-6,"Independent smoothing failed")
 live.refresh();assert(#live.matrix()==2,"Matrix rediscovery failed")
 for _,m in ipairs(live.matrix()) do if m.source==3 then live.target=m.index end end
 live.load_settings()
 assert(math.abs(live.low-.2)<1e-6 and math.abs(live.high-.3)<1e-6 and live.reverse)
 live.absolute=.4;live.low=.1;live.high=.2;live.reverse=false;live.sensitivity=2;live.update_link()
 assert(R.TrackFX_GetCount(tr)==4,"Unexpected new FX")
 for _,m in ipairs(live.matrix()) do
  if m.source==3 then
   assert(math.abs(m.base-.4)<1e-6 and math.abs(m.low+m.high-.3)<1e-6)
   assert(math.abs(R.TrackFX_GetParam(tr,m.src,12)-2)<1e-6)
  else assert(math.abs(m.low+m.high-1)<1e-6) end
 end
 live.absolute=.37;live.low=0;live.high=0;live.reverse=false;live.sensitivity=.1;live.update_link()
 live.load_settings()
 assert(math.abs(live.low)<.0001 and math.abs(live.high)<.0001 and math.abs(live.absolute-.37)<.0001)
 assert(math.abs(live.sensitivity-.1)<.0001)
 -- Explicitly exercise an old link, including a nonzero baseline.
 local legacy=R.TrackFX_AddByName(tr,"JS:CompositionStudio_EventRealtime_081.jsfx",false,-1000)
 assert(legacy>=0,"Legacy fixture missing")
 local legacyTarget=R.TrackFX_AddByName(tr,"JS:Realtime Probe Target.jsfx",false,-1)
 assert(legacyTarget>legacy)
 local legacyGuid=R.TrackFX_GetFXGUID(tr,legacyTarget)
 local function set(k,v) assert(R.TrackFX_SetNamedConfigParm(tr,legacyTarget,"param.0."..k,tostring(v)),k) end
 set("plink.effect",legacy);set("plink.param",1);set("plink.scale",.6);set("plink.offset",0);set("mod.baseline",.4);set("mod.active",1);set("plink.active",1)
 live.refresh()
 for i,t in ipairs(live.targets) do if t.guid==legacyGuid and t.p==0 then live.target=i end end
 live.load_settings()
 assert(live.source==2 and math.abs(live.absolute-.4)<.0001)
 live.absolute=.09;live.low=0;live.high=.03;live.sensitivity=.1;live.update_link()
 local found=false
 for _,m in ipairs(live.matrix()) do if m.index==live.target then
   assert(m.bounded and m.active and math.abs(m.base-.09)<.0001 and math.abs(m.low+m.high-.03)<.0001)
   found=true
 end end
 assert(found,"Legacy migration missing")
 local ok,chunk=R.GetTrackStateChunk(tr,"",false)
 assert(ok and chunk:find("PLINK",1,true),"No persisted native link state")
end
local ok,err=xpcall(run,debug.traceback)
local f=assert(io.open(report,"w"))
f:write(ok and "PASS\n" or "FAIL\n",tostring(err or ""), "\n")
f:close()
