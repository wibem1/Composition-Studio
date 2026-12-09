-- Native probe of the actual integrated runtime. Only button input is simulated.
local R=reaper
local report=assert(os.getenv("CS_NATIVE_REPORT"))
local root=assert(os.getenv("CS_ROOT"))
local function finish(ok,err)
 local f=assert(io.open(report,"w"))
 f:write(ok and "PASS\n" or "FAIL\n",tostring(err or ""), "\n"); f:close()
end
local function run()
 assert(R.ImGui_CreateContext,"ReaImGui unavailable")
 local p=R.EnumProjects(-1,"")
 assert(R.CountTracks(p)==0,"Expected disposable project")
 local resource=R.GetResourcePath()
 local fxfile=assert(io.open(resource.."/Effects/CS-native-probe.jsfx","wb"))
 fxfile:write("desc:CS native probe\nslider1:0.25<0,1,0.0001>Amplitude\n@sample\nspl0=slider1; spl1=slider1;\n"); fxfile:close()
 R.InsertTrackAtIndex(0,true)
 local tr=R.GetTrack(p,0)
 local fx=R.TrackFX_AddByName(tr,"JS: CS-native-probe.jsfx",false,-1)
 assert(fx>=0,"Missing probe FX")
 local item=R.CreateNewMIDIItemInProj(tr,0,2,false)
 R.SetMediaItemInfo_Value(item,"B_LOOPSRC",0)
 local take=R.GetActiveTake(item)
 assert(R.MIDI_InsertNote(take,true,false,R.MIDI_GetPPQPosFromProjTime(take,.25),R.MIDI_GetPPQPosFromProjTime(take,1.25),0,60,100,false))
 local midi=select(2,R.MIDI_GetAllEvts(take,""))
 R.SetMediaItemSelected(item,true)
 R.Main_OnCommand(40153,0)
 R.SetExtState("CompositionStudio","InterfaceMode","studio",false)
 local steps={"...","Event Modulation","Notenauswahl einlesen","Ziel hinzufügen","Alle Modulationen anwenden","...","Mix Intelligence","Spurauswahl einlesen","Mix analysieren","A · Original","B · Korrektur","Übernehmen","Zur Komposition"}
 local tracks,baseline_guid={},nil
 local mix_ready=false
 local step=1
 local seen,preview={},false
 local start=R.time_precise()
 local ui=setmetatable({}, {__index=R})
 local frame=0
 local lastclick=-1
 ui.ImGui_Button=function(ctx,label,...)
  local actual=R.ImGui_Button(ctx,label,...)
  if label==steps[step] and lastclick~=frame then
   lastclick=frame
   seen[label]=true
   step=step+1
   return true
  end
  return actual
 end
 ui.ImGui_MenuItem=function(ctx,label,...)
  local actual=R.ImGui_MenuItem(ctx,label,...)
  if label==steps[step] and lastclick~=frame then lastclick=frame; seen[label]=true; step=step+1; return true end
  return actual
 end
 ui.ImGui_DrawList_AddLine=function(...)
  preview=true
  return R.ImGui_DrawList_AddLine(...)
 end
 ui.ShowMessageBox=function(message,title,kind)
  if title=="Event Modulation Studio" and kind==1 then return 1 end
  error("Unexpected dialog: "..tostring(title).." / "..tostring(message))
 end
 ui.defer=function(callback)
  R.defer(function()
   local ok,err=xpcall(function()
    frame=frame+1
    assert(R.time_precise()-start<75,"Timed out at button: "..tostring(steps[step]))
    if seen["Alle Modulationen anwenden"] and not mix_ready then
     assert(preview,"No modulation preview")
     local env=assert(R.GetFXEnvelope(tr,fx,0,false),"No generated envelope")
     assert(R.CountEnvelopePoints(env)>=4)
     assert(select(2,R.MIDI_GetAllEvts(take,""))==midi,"MIDI changed")
     R.DeleteTrack(tr)
     R.Audio_Init()
     for i,name in ipairs({"lead","pad","kick","bass"}) do
      R.InsertTrackAtIndex(i-1,true)
      local ptr=R.GetTrack(p,i-1)
      R.GetSetMediaTrackInfo_String(ptr,"P_NAME",name,true)
      local item=R.AddMediaItemToTrack(ptr)
      local take=R.AddTakeToMediaItem(item)
      local wav=report:match("^(.*)/[^/]+$").."/"..name..".wav"
      assert(R.SetMediaItemTake_Source(take,assert(R.PCM_Source_CreateFromFile(wav))))
      R.SetMediaItemInfo_Value(item,"D_LENGTH",5)
      R.SetTrackSelected(ptr,true)
      tracks[i]=ptr
     end
     assert(R.TrackFX_AddByName(tracks[1],"ReaEQ",false,-1)==0)
     baseline_guid=R.TrackFX_GetFXGUID(tracks[1],0)
     R.GetSet_LoopTimeRange2(p,true,false,.3,3.3,false)
     R.UpdateArrange()
     mix_ready=true
    end
    if step>#steps then
     assert(R.GetExtState("MixIntelligencePrototype","lock")=="","Mix lock leaked")
     for _,name in ipairs({"MI Meter.jsfx","MI Cut.jsfx"}) do
      local f=assert(io.open(resource.."/Effects/Mix Intelligence/0.3.0-test2/"..name,"rb"))
      assert(#f:read("*a")>100); f:close()
     end
     assert(seen["Spurauswahl einlesen"] and seen["Übernehmen"])
     assert(R.TrackFX_GetCount(tracks[2])==1 and R.TrackFX_GetCount(tracks[4])==1,"Expected independent pad and bass corrections")
     assert(R.TrackFX_GetCount(tracks[1])==1 and R.TrackFX_GetFXGUID(tracks[1],0)==baseline_guid and R.TrackFX_GetCount(tracks[3])==0,"Original effects changed")
     assert(R.TrackFX_GetCount(R.GetMasterTrack(p))==0,"Master preview trim remained")
     assert(R.Undo_CanUndo2(p):find("Mix Intelligence",1,true))
     R.Undo_DoUndo2(p)
     assert(R.TrackFX_GetCount(tracks[2])==0 and R.TrackFX_GetCount(tracks[4])==0,"Undo failed")
     finish(true,"REAPER "..R.GetAppVersion().."; actual Studio window; Event modulation preview and envelope; MIDI unchanged; four-track native Mix measurement, A/B switching, commit, undo, automatic JSFX creation and cleanup.")
     return
    end
    callback()
   end,debug.traceback)
   if not ok then finish(false,err) end
  end)
 end
 assert(loadfile(root.."/Composition Studio.lua","t",setmetatable({reaper=ui},{__index=_G})))()
end
local ok,err=xpcall(run,debug.traceback)
if not ok then finish(false,err) end
