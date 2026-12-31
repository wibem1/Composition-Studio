-- Run from Composition Studio with lua tests/revolt.lua
local function read(p) local f=assert(io.open(p));local v=f:read("a");f:close();return v end
local src=read("Composition Studio.lua")
local function part(a,b)
 local i=assert(src:find(a,1,true))
 return src:sub(i,assert(src:find(b,i,true))-1)
end
local decode,w=assert(load(part("local function decode_engine_json","local function lily_composition_prompt")..
 part("local workflow_adapter={labels=","function workflow_adapter.normalize_guard").."return decode_engine_json,workflow_adapter"))()
local programForName=assert(load(part("local function program_for_name","local function plan_composition").."return program_for_name"))()
local piano=4
local ext={WorkflowProjectIdV1="p",LastMadeGUIDs="i1\ni2\ni3"}
local data={}
for i,name in ipairs({"Bass","E-Piano","Vibraphon"}) do
 data[i]={name="Abendlicht "..name,channel=i-1,program=({33,4,11})[i],notes={{0,1,60,90}}}
end
w.records={{id="a",codexId="test",codexProject="p",state="applied",payload=w.encode({tracks=data})}}
local function one() return 1 end
local function zero() return 0 end
local function noop() end
local fx,mutes={},{}
local R={GetProjExtState=function(_,_,k)return 1,ext[k]end,SetProjExtState=function(_,_,k,v)ext[k]=v end,
 CountTracks=function()return 3 end,GetTrack=function(_,i)return 3-i end,GetTrackName=function(i)return true,data[i].name end,
 GetTrackGUID=function(i)return "t"..i end,TrackFX_GetCount=function(i)return fx[i] and 1 or 0 end,
 GetTrackMediaItem=function(i)return i end,GetActiveTake=function(i)return i end,TakeIsMIDI=one,
 GetSetMediaItemInfo_String=function(i)return true,"i"..i end,MIDI_CountEvts=function()return 1,1,3 end,
 GetTakeName=function(i)return data[i].name end,CountTrackMediaItems=one,CountTakes=one,GetPlayState=zero,
 MIDI_GetCC=function(i,j)return true,false,false,0,j==2 and 192 or 176,i-1,({0,32,i==2 and piano or data[i].program})[j+1],0 end,
 MIDI_SetCC=function(i,j,_,v)mutes[i]=(mutes[i] or 0)+(v and 1 or -1);return true end,
 Undo_BeginBlock2=noop,Undo_EndBlock2=noop,UpdateArrange=noop,
 TrackFX_AddByName=function(i)assert(not fx[i]);fx[i]="fx"..i;return 0 end,
 TrackFX_GetFXGUID=function(i)return fx[i] end,TrackFX_Delete=function(i)fx[i]=nil end,
 TrackFX_GetInstrument=zero,TrackFX_GetNamedConfigParm=function()return true,"/RevoltPatchableSynth.vst3" end}
local function loadModule()return dofile("Codex Revolt.lua")(R,w,decode,programForName) end
local m=loadModule()
local before={"original"}
for i=1,3 do
 local q={command="ensure_instrument",trackGuid="t"..i,itemGuid="wrong",proposalId="a",before=before}
 assert(not pcall(m.run,q,"s"));q.itemGuid="i"..i
 if i==2 then
  assert(not pcall(m.run,q,"s") and not fx[i] and not mutes[i])
  piano=0
 end
 if i==1 then
  R.TrackFX_GetInstrument=one;assert(not pcall(m.run,q,"s") and not fx[i] and not mutes[i]);R.TrackFX_GetInstrument=zero
 end
 local status,info=m.run(q,"s")
 assert(status=="awaiting_mcp" and mutes[i]==3)
 assert(not pcall(m.run,q,"s"))
 q.command="bind_instance";q.fxGuid=info.fxGuid;q.instanceId="id"..i;q.instance="RVPS "..i
 q.after={table.unpack(before)};table.insert(q.after,q.instanceId);table.insert(q.after,"other")
 assert(not pcall(m.run,q,"s"));table.remove(q.after)
 assert(m.run(q,"s")=="bound");before=q.after
 assert(not pcall(m.run,q,"s"))
end
for _,row in ipairs(loadModule().snapshot()) do assert(row.binding=="stored" and row.fxGuid=="fx"..row.trackGuid:sub(2)) end
fx[1]="replacement";assert(not m.snapshot()[3].binding)
print("PASS: 3 tracks, reversed order, rollback, ambiguity, duplicate, reload, replaced FX")
