local f=assert(io.open("Composition Studio.lua"))
local s=f:read("a")
local function part(a,b)
 local start=assert(s:find(a,1,true),a)
 return s:sub(start,assert(s:find(b,start,true),b)-1)
end
local tmp=assert(arg[1])
local root=tmp.."/CompositionStudioBridge/"
function read_file(path) local f=io.open(path,"rb");if f then local d=f:read("a");f:close();return d end end
function write_file(path,data) local f=assert(io.open(path,"wb"));assert(f:write(data));return f:close() end
local function noop() end
local function zero() return 0 end
local clock=0
local ext={WorkflowProjectIdV1="p"}
local R={GetResourcePath=function()return tmp end,RecursiveCreateDirectory=noop,genGuid=function()return "session" end,
time_precise=function()clock=clock+1;return clock end,EnumProjectMarkers3=zero,CountTracks=zero,Master_GetTempo=function()return 90 end,
CountTempoTimeSigMarkers=zero,GetProjExtState=function(_,_,k)return 1,ext[k] end,SetProjExtState=function(_,_,k,v) ext[k]=v end,
file_exists=function(p)return read_file(p)~=nil end,ShowConsoleMsg=error}
reaper=R;diag_set=noop;add=noop;trim=function(t)return t:match("^%s*(.-)%s*$")end
local writes=0
function apply_composition(t)assert(not t:match("^CSMETA|") and not t:find("\nCSMETA|",1,true));assert(t:find("CS|new",1,true));writes=writes+1;return {} end
local w,decode,translate,plan,program=assert(load(table.concat({
part("local function create_workflow_core","-- END SHARED WORKFLOW CORE"),
'local EXT_SECTION="CompositionStudio"',
part("local function parse_notes","local function create_midi"),
part("local function decode_engine_json","local function lily_composition_prompt"),
part("local workflow_adapter={labels=","function workflow_adapter.transition"),
part("function workflow_adapter.apply()","function workflow_adapter.review"),
"return workflow_adapter,decode_engine_json,engine_translate_json,plan_composition,program_for_name"},'\n')))()
assert(w.load())
local function start()return dofile("Codex Bridge.lua")(R,w,decode,translate,plan,program) end
local poll=start()
poll(false)
local q=decode(read_file(root.."state.json"))
q.mode="proposal";q.composition={title="Prüfung",bpm=110,tracks={{name="CSMETA",notes={{0,1,60,90}}}}}
local function send(n,busy)
 q.requestId=("%032x"):format(n)
 write_file(root.."request.json",w.encode(q));poll(busy)
 local r=decode(read_file(root.."results/"..q.requestId..".json"))
 print(n,r.status,r.detail)
 return r.status
end
q.projectId="x";assert(send(1)=="rejected");q.projectId="p"
assert(send(2,true)=="rejected")
q.composition.tracks[1].notes[1][3]=130;assert(send(3)=="rejected");q.composition.tracks[1].notes[1][3]=60
q.command="apply_proposal";assert(send(4)=="rejected");q.command="submit_composition"
write_file(root.."request.json","{");poll(false);assert(read_file(root.."error.json"))
assert(send(5)=="ready");assert(send(6)=="rejected")
assert(w.load());poll=start();poll(false);assert(w.pending and #w.records==1 and writes==0)
w.apply();print(update_status);assert(writes==1 and not w.pending)
assert(send(5)=="applied");assert(#w.records==1 and writes==1)
print("PASS")
-- Simulate three existing tracks, including fractional tick rounding, through the real bridge.
local items,regions,undo,splitCount={},{},0,0
local function reset()
 items={}
 for i=1,3 do items[i]={{id="i"..i,a=0,b=i==3 and 32 or 31.92,name="Track "..i}} end
 regions={}
end
reset()
local crossing,fail
R.CountTracks=function()return 3 end
R.GetTrack=function(_,i)return i+1 end
R.GetTrackName=function(i)return true,"Track "..i end
R.GetTrackGUID=function(i)return "t"..i end
R.TrackFX_GetCount=zero
R.CountTrackMediaItems=function(i)return #items[i] end
R.GetTrackMediaItem=function(i,j)return items[i][j+1] end
R.GetActiveTake=function(x)return x end
R.TakeIsMIDI=function()return true end
R.GetSetMediaItemInfo_String=function(t)return true,t.id end
R.GetTakeName=function(t)return t.name end
R.MIDI_CountEvts=function()return 1,1,0,0 end
R.GetItemStateChunk=function(t)return true,t.id..t.name end
function track_guid(t)return R.GetTrackGUID(t)end
R.CountTakes=function()return 1 end
R.GetMediaItemInfo_Value=function(t,k)return ({D_POSITION=t.a,D_LENGTH=t.b-t.a,C_LOCK=0,B_LOOPSRC=1})[k] end
R.GetMediaItemTake_Source=function(t)return t end
R.GetMediaSourceLength=function(t)return math.floor((t.b-t.a)*960+.5)/960,true end
R.GetMediaItemTakeInfo_Value=zero
R.TimeMap2_timeToQN=function(_,x)return x end
R.TimeMap2_QNToTime=R.TimeMap2_timeToQN
R.MIDI_GetPPQPosFromProjTime=function(t,x)return (x-t.a)*960 end
R.MIDI_GetPPQPosFromProjQN=R.MIDI_GetPPQPosFromProjTime
R.MIDI_GetNote=function()return true,false,false,0,16*960+(crossing and 1 or 0)end
R.EnumProjectMarkers3=function(_,i)
 local r=regions[i+1];if not r then return 0 end
 return i+1,true,r.a,r.b,r.name,i+1
end
R.AddProjectMarker2=function(_,_,a,b,name)
 table.insert(regions,{a=a,b=b,name=name});return #regions
end
R.GetPlayState=zero
R.Undo_BeginBlock2=noop;R.PreventUIRefresh=noop;R.UpdateArrange=noop
local title
R.Undo_EndBlock2=function(_,v)title=v end
R.Undo_CanUndo2=function()return title end
R.Undo_DoUndo2=function()undo=undo+1;reset();return 1 end
R.GetSetMediaItemTakeInfo_String=function(t,_,v)t.name=v;return true,v end
R.SplitMediaItem=function(t,x)
 splitCount=splitCount+1
 if fail and splitCount==2 then return nil end
 local right={id=t.id.."r",a=x,b=t.b};t.b=x
 table.insert(items[tonumber(t.id:sub(2))],right);return right
end
ext.LastMadeGUIDs="i1\ni2\ni3"
q.command="submit_arrangement";q.composition=nil
q.targets={{itemGuid="i1",trackGuid="t1"},{itemGuid="i2",trackGuid="t2"},{itemGuid="i3",trackGuid="t3"}}
q.sections={{name="Anfang",startQN=0,endQN=16},{name="Ende",startQN=16,endQN=32}}
crossing=true;assert(send(10)=="rejected");crossing=false
q.sections[2].startQN=15;assert(send(11)=="rejected");q.sections[2].startQN=16
regions={{a=8,b=9,name="alt"}};assert(send(12)=="rejected");regions={}
q.targets[2].trackGuid="t3";assert(send(13)=="rejected");q.targets[2].trackGuid="t2"
assert(send(14)=="ready" and #regions==0 and splitCount==0)
assert(w.load());poll=start();poll(false)
regions={{a=0,b=9,name="neu"}};w.apply();assert(w.pending and splitCount==0);regions={}
items[1][1].name="changed";w.apply();assert(w.pending and splitCount==0);reset()
fail=true;w.apply();assert(undo==1 and #regions==0 and w.pending);fail=false
w.apply();assert(not w.pending and #regions==2,update_status)
assert(send(14)=="applied")
assert(ext.LastMadeGUIDs=="i1\ni1r\ni2\ni2r\ni3\ni3r")
local result=decode(read_file(root.."results/"..q.requestId..".json"))
assert(#result.arrangement.items==6 and #result.arrangement.regions==2 and splitCount==5)
for i=1,3 do assert(items[i][1].id=="i"..i and items[i][2].a==16 and items[i][2].name=="Ende · Track "..i) end
print("PASS: arrangement, guards, rollback, persistence, duplicate request")

-- Exercise the new MIDI path on the first two tracks after splitting.
local function event(d,f,...)
 return string.pack("i4Bs4",d,f,string.char(...))
end
local cc=event(0,16,176,1,42)
local tail=event(15*960,0,176,123,0)
local before=cc..event(0,1,144,60,80)..event(960,1,128,60,30)..tail
local first,second=items[1][1],items[2][1]
local changed,attempts=false,0
R.CountMediaItems=function() return 6 end
R.GetMediaItem=function(_,i)return items[1+i//2][1+i%2] end
R.GetItemStateChunk=function(t)return true,"POOLEDEVTS {"..t.id.."}" end
R.GetSetMediaItemTakeInfo_String=function(t)return true,"take"..t.id end
R.GetMediaItemTakeInfo_Value=function()return 1 end
R.MIDI_GetHash=function(t)return true,changed and "changed" or "original" end
R.MIDI_GetProjQNFromPPQPos=function(t,p)return t.a+p/960 end
R.MIDI_GetNote=function()return true,true,false,0,960,0,60,80 end
R.MIDI_GetAllEvts=function(t)return true,t.raw or before end
R.MIDI_SetAllEvts=function(t,raw)
 attempts=attempts+1;t.raw=raw
 return attempts~=2
end
q={protocol=1,session="session",projectId="p",command="read_midi",mode="read",expires=os.time()+40}
local function readTarget(i)
 q.trackGuid="t"..i;q.itemGuid="i"..i
 assert(send(20+i)=="read")
 local d=decode(read_file(root.."results/"..q.requestId..".json")).detail
 assert(d.notes[1].selected and d.notes[1].durationQN==1)
 return {trackGuid=q.trackGuid,itemGuid=q.itemGuid,revision=d.revision}
end
local a,b=readTarget(1),readTarget(2)
q.command="edit_midi";q.mode="proposal";q.targets={a,b}
a.changes={{op="update",index=0,velocity=75}}
b.changes={{op="insert",pitch=60,velocity=60,startQN=0,durationQN=1}}
assert(send(23)=="rejected")
b.changes[2]={op="delete",index=0}
changed=true;assert(send(24)=="rejected");changed=false
assert(send(25)=="ready" and attempts==0)
assert(w.load());poll=start();poll(false)
changed=true;w.apply();assert(attempts==0 and w.pending);changed=false
w.apply();assert(attempts==4 and first.raw==before and second.raw==before and w.pending,update_status)
w.apply();assert(not w.pending,update_status)
assert(first.raw==cc..event(0,1,144,60,75)..event(960,1,128,60,30)..tail)
assert(second.raw==cc..event(0,0,144,60,60)..event(960,0,128,60,0)..tail)
assert(send(25)=="applied" and attempts==6)
assert(#decode(read_file(root.."results/"..q.requestId..".json")).midi==2)
print("PASS: MIDI read, collision, revision, proposal, rollback, apply, replay")

-- CC indices include program changes. Preserve note bytes, curve metadata and end marker.
local programChange=event(0,0,192,8)
local shape=string.pack("i4Bs4",0,0,"\255\015CCBZ "..string.pack("Bf",0,.25))
local notes=event(0,1,144,60,75)..event(960,1,128,60,30)
local ccBefore=programChange..event(0,81,176,1,42)..shape..notes..tail
first.raw=ccBefore;second.raw=ccBefore
R.MIDI_CountEvts=function() return 1,1,2,0 end
R.MIDI_GetCC=function(t,i)
 if i==0 then return true,false,false,0,192,0,8,0 end
 return true,true,false,0,176,0,1,42
end
q.command="read_midi";q.mode="read";q.targets=nil
assert(send(30)=="read")
local page=decode(read_file(root.."results/"..q.requestId..".json")).detail
assert(page.controllers[2].index==1 and page.controllers[2].data2==42)
q.command="edit_cc";q.mode="proposal";q.targets={a,b}
b.changes={{op="delete",index=1}}
for i,bad in ipairs({
 {op="delete",index=0},{op="update",index=1,value=128},{op="update",index=1,controller=123},
 {op="insert",controller=1,channel=0,atQN=0,value=10},{op="update",index=1,atQN=16}
}) do
 a.changes={bad};assert(send(30+i)=="rejected")
end
a.changes={{op="update",index=1,value=0,muted=true,atQN=1.5},
 {op="insert",controller=11,channel=2,atQN=0,value=75}}
assert(send(36)=="ready" and attempts==6 and first.raw==ccBefore)
assert(w.load());poll=start();poll(false)
changed=true;w.apply();assert(attempts==6 and w.pending);changed=false
attempts=0;w.apply()
assert(attempts==4 and first.raw==ccBefore and second.raw==ccBefore and w.pending,update_status)
w.apply();assert(not w.pending,update_status)
assert(first.raw==event(0,0,178,11,75)..programChange..notes..event(480,83,176,1,0)..shape..event(15*960-480,0,176,123,0))
assert(second.raw==programChange..notes..tail)
assert(send(36)=="applied" and attempts==6)
local outcome=decode(read_file(root.."results/"..q.requestId..".json")).midi
assert(outcome[1].controllerCount==3 and outcome[2].controllerCount==1)
print("PASS: CC indices, limits, collision, curves, notes, approval, rollback and replay")

-- Phase 11 uses the same durable proposal workflow and rejects unmapped or stale input before writing.
R.TimeMap_GetTimeSigAtTime=function() return 4,4,90 end
local profileFiles={"ezdrummer3.v1.json","ezdrummer3-main-room.v1.json","battery4.v1.json","battery4-configured-kit.v1.json"}
R.EnumerateFiles=function(folder,i)
 if folder:find("InstrumentProfiles",1,true) and not folder:find("CompositionStudioInstrumentProfiles",1,true) and i>=0 then
  return profileFiles[i+1]
 end
end
R.GetSetMediaTrackInfo_String=function() return true,"" end
local ezName="VST3i: EZdrummer 3 (Toontrack) (32 out)"
local duplicate=false
R.EnumInstalledFX=function(i)
 if i==0 or (duplicate and i==1) then return true,ezName,"/test/EZdrummer 3.vst3" end
 return false
end
q.command="list_instruments";q.mode="read";q.targets=nil;q.filter="EZdrummer"
assert(send(40)=="read")
local instruments=decode(read_file(root.."results/"..q.requestId..".json")).detail
assert(instruments.totalMatches==1 and instruments.catalog[1].name==ezName and #instruments.mappings==2)

local target={name="Drums",instrument={id="ezdrummer3",version=1},mapping={id="ezdrummer3-main-room",version=1}}
q.command="propose_instrument_setup";q.mode="proposal";q.targets={target};q.startQN=0;q.endQN=4
q.hits={{role="snare",articulation="unknown",velocity=29,atQN=1.02,durationQN=.15}}
assert(send(41)=="rejected")
q.hits[1].articulation="center";duplicate=true
assert(send(42)=="rejected")
duplicate=false
target.instrument={id="battery4",version=1};target.mapping={id="battery4-configured-kit",version=1}
assert(send(43)=="rejected") -- A Battery kit needs a configured source.
target.instrument={id="ezdrummer3",version=1};target.mapping={id="ezdrummer3-main-room",version=1}
assert(send(44)=="ready" and w.pending.stage=="instrument_setup" and w.pending.codexSummary:find("38",1,true))
local pending=w.pending
R.TimeMap_GetTimeSigAtTime=function() return 4,4,100 end
local applied,reason=pcall(w.instruments.apply,pending)
assert(not applied and tostring(reason):find("Tempo%-Map seit Vorschau geändert"))
print("PASS: Phase 11 inventory, mappings, duplicate identity, configured source, preview, tempo guard")
