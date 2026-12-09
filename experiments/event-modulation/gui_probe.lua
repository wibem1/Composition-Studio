-- Native CI probe for the installed Event Modulation Studio GUI.
local R=reaper
local report=assert(os.getenv("EVENT_MODULATION_GUI_REPORT"))
local resource=R.GetResourcePath()
local script=resource.."/Scripts/Event Modulation Studio/Event Modulation Studio GUI.lua"
local render_dir=report:match("^(.*)/[^/]+$")
local function finish(ok,err)
  local f=assert(io.open(report,"w"))
  f:write(ok and "PASS\nReaImGui window, capture, target, preview and Apply verified. MIDI byte-identical.\n"
    or "FAIL\n"..tostring(err).."\n")
  f:close()
end

local function run()
  local project,file=R.EnumProjects(-1,"")
  assert(file=="" and R.CountTracks(project)==0 and R.CountMediaItems(project)==0)
  assert(R.ImGui_CreateContext,"ReaImGui did not load")
  assert(R.AddRemoveReaScript(true,0,script,true)>0,"Installed action could not be registered")

  local effect=assert(io.open(resource.."/Effects/event_modulation_test","w"))
  effect:write([[desc:Event Modulation Render Probe
slider1:0.25<0,1,0.0001>Amplitude
@sample
spl0 = slider1;
spl1 = slider1;
]])
  effect:close()
  R.InsertTrackAtIndex(0,true)
  local track=assert(R.GetTrack(project,0))
  local fx=R.TrackFX_AddByName(track,"JS: Event Modulation Render Probe",false,1)
  assert(fx>=0,"Test JSFX not found")
  local item=assert(R.CreateNewMIDIItemInProj(track,0,2,false))
  R.SetMediaItemInfo_Value(item,"B_LOOPSRC",0)
  local take=assert(R.GetActiveTake(item))
  assert(R.MIDI_InsertNote(take,true,false,R.MIDI_GetPPQPosFromProjTime(take,.25),
    R.MIDI_GetPPQPosFromProjTime(take,1.25),0,60,100,false))
  local ok,midi=R.MIDI_GetAllEvts(take,"")
  assert(ok)
  R.SetMediaItemSelected(item,true)
  R.Main_OnCommand(40153,0) -- Open selected item in the MIDI editor.

  local frame,preview=0,false
  local steps={"Notenauswahl einlesen","Ziel hinzufügen","Alle Modulationen anwenden"}
  -- Run the actual ReaImGui drawing code. Inject only the button presses and dialog response.
  local ui=setmetatable({}, {__index=R})
  ui.ImGui_Button=function(ctx,label)
    local clicked=R.ImGui_Button(ctx,label)
    return clicked or label==steps[frame]
  end
  ui.ImGui_DrawList_AddLine=function(...)
    preview=true
    return R.ImGui_DrawList_AddLine(...)
  end
  ui.ShowMessageBox=function(_,title,kind)
    assert(title=="Event Modulation Studio" and kind==1,"Unexpected dialog")
    return 1
  end
  local function verify_and_render()
    assert(preview,"Preview was not drawn")
    local env=assert(R.GetFXEnvelope(track,fx,0,false),"GUI Apply did not create automation")
    assert(R.CountEnvelopePoints(env)>=4)
    assert(select(2,R.MIDI_GetAllEvts(take,""))==midi,"GUI changed source MIDI")
    for key,value in pairs({RENDER_BOUNDSFLAG=0,RENDER_STARTPOS=0,RENDER_ENDPOS=1.5,
        RENDER_CHANNELS=2,RENDER_SRATE=48000,RENDER_SETTINGS=0,RENDER_TAILFLAG=0}) do
      R.GetSetProjectInfo(project,key,value,true)
    end
    for key,value in pairs({RENDER_FORMAT="evaw",RENDER_FILE=render_dir,RENDER_PATTERN="parameter-automation"}) do
      R.GetSetProjectInfo_String(project,key,value,true)
    end
    R.Main_OnCommand(42230,0) -- Render with current settings and auto-close.
    local wave=assert(io.open(render_dir.."/parameter-automation.wav","rb"))
    assert(wave:read(4)=="RIFF","Missing native WAV render")
    wave:close()
  end
  ui.defer=function(callback)
    R.defer(function()
      local ran,err=xpcall(function()
        frame=frame+1
        if frame<=#steps then
          local editor=assert(R.MIDIEditor_GetActive(),"Native MIDI editor failed to open")
          assert(R.MIDIEditor_GetTake(editor)==take)
          callback()
        else
          verify_and_render()
          finish(true)
        end
      end,debug.traceback)
      if not ran then finish(false,err) end
    end)
  end
  assert(loadfile(script,"t",setmetatable({reaper=ui},{__index=_G})))()
end

local ok,err=xpcall(run,debug.traceback)
if not ok then finish(false,err) end
