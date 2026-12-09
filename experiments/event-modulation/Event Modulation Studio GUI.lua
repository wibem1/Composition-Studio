-- Event Modulation Studio 0.3.1-dev -- experimental GUI, no MIDI writes
local R=reaper
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])") or "./"
local E=dofile(dir.."engine.lua")
if not R.ImGui_CreateContext then R.ShowMessageBox("ReaImGui erforderlich.","Event Modulation Studio",0); return end
local ctx=R.ImGui_CreateContext("Event Modulation Studio")
local project,take,track,notes,signature
local available,rows={},{}
local selected=1
local status="MIDI-Editor öffnen, Noten markieren und Auswahl einlesen."
local shapes={"arch","rise","fall","pulse","custom"}
local sources={"constant","velocity","pitch","duration"}
local function read(t)
  assert(t and R.ValidatePtr2(project,t,"MediaItem_Take*") and R.TakeIsMIDI(t),"Kein gültiger MIDI-Take.")
  local item=R.GetMediaItemTake_Item(t)
  assert(R.GetMediaItemInfo_Value(item,"B_LOOPSRC")==0,"Quellloop deaktivieren.")
  local start=R.GetMediaItemInfo_Value(item,"D_POSITION")
  local finish=start+R.GetMediaItemInfo_Value(item,"D_LENGTH")
  local n,s={},{}
  local _,count=R.MIDI_CountEvts(t)
  for i=0,count-1 do
    local ok,sel,mute,a,b,ch,p,v=R.MIDI_GetNote(t,i)
    if ok and sel and not mute then
      local x,y=R.MIDI_GetProjTimeFromPPQPos(t,a),R.MIDI_GetProjTimeFromPPQPos(t,b)
      assert(x>=start and y<=finish+1e-8,"Note außerhalb des Items.")
      n[#n+1]={a=x,b=y,pitch=p,vel=v}
      s[#s+1]=string.format("%d:%.17g:%.17g:%d:%d:%d",i,x,y,ch,p,v)
    end
  end
  assert(#n>0,"Keine markierten klingenden Noten.")
  return n,table.concat(s,";")
end
local function capture()
  notes,signature,track,take=nil,nil,nil,nil
  available,rows={},{}
  selected=1
  project=R.EnumProjects(-1,"")
  local ed=R.MIDIEditor_GetActive()
  take=ed and R.MIDIEditor_GetTake(ed)
  notes,signature=read(take)
  track=R.GetMediaItemTake_Track(take)
  rows,available={},{}
  for fx=0,R.TrackFX_GetCount(track)-1 do
    local _,fn=R.TrackFX_GetFXName(track,fx,"")
    local guid=R.TrackFX_GetFXGUID(track,fx)
    for p=0,R.TrackFX_GetNumParams(track,fx)-1 do
      local _,pn=R.TrackFX_GetParamName(track,fx,p,"")
      available[#available+1]={guid=guid,p=p,label=fn.." / "..pn,pn=pn}
    end
  end
  status=#notes.." Noten eingelesen. "..#available.." Parameter."
end
local function resolve(t)
  for fx=0,R.TrackFX_GetCount(track)-1 do
    if R.TrackFX_GetFXGUID(track,fx)==t.guid then
      assert(t.p<R.TrackFX_GetNumParams(track,fx),"Parameter fehlt.")
      local _,name=R.TrackFX_GetParamName(track,fx,t.p,"")
      assert(name==t.pn,"Parameter geändert.")
      return fx
    end
  end
  error("Plugin fehlt.")
end
local function prepare()
  assert(project==R.EnumProjects(-1,""),"Projekt gewechselt.")
  assert(track and R.ValidatePtr2(project,track,"MediaTrack*"),"Spur fehlt.")
  assert(R.GetMediaItemTake_Track(take)==track,"Quellspur geändert.")
  local _,s=read(take)
  assert(s==signature,"Notenauswahl geändert. Neu einlesen.")
  assert(#rows>0,"Kein Ziel gewählt.")
  local override=R.GetGlobalAutomationOverride()
  assert(override==-1 or override==0 or override==1,"Globale Automation nicht im Lesemodus.")
  local mode=R.GetTrackAutomationMode(track)
  assert(mode==0 or mode==1,"Spur nicht im Lesemodus.")
  local result,seen={},{}
  for _,row in ipairs(rows) do
    local t=row.target
    local fx=resolve(t)
    local id=t.guid..":"..t.p
    assert(not seen[id],"Doppeltes Ziel.");seen[id]=true
    assert(not R.GetFXEnvelope(track,fx,t.p,false),"Vorhandene Automation geschützt: "..t.label)
    for _,key in ipairs({"mod.active","plink.active","lfo.active","acs.active"}) do
      local ok,v=R.TrackFX_GetNamedConfigParm(track,fx,"param."..t.p.."."..key)
      assert(ok and tonumber(v)==0,"Aktive oder unbekannte Parametermodulation: "..t.label)
    end
    local base=R.TrackFX_GetParamNormalized(track,fx,t.p)
    local _,lo,hi=R.TrackFX_GetParam(track,fx,t.p)
    assert(hi>lo,"Ungültiger Parameterbereich.")
    local shape=row.shape=="custom" and {{0,0},{row.peak,row.height},{1,0}} or row.shape
    local points=E.plan(notes,{base=base,depth=row.depth,shape=shape,source=row.source,duration_ref=row.duration_ref})
    result[#result+1]={fx=fx,p=t.p,base=base,lo=lo,hi=hi,points=points}
  end
  return result
end
local function apply()
  assert(notes and project,"Zuerst Noten einlesen.")
  assert(R.GetPlayState()==0,"Wiedergabe stoppen.")
  local result=prepare()
  local label="Event Modulation Studio 0.3.1-dev "..tostring(R.time_precise())
  R.Undo_BeginBlock2(project)
  local ok,err=pcall(function()
    for _,t in ipairs(result) do
      local env=assert(R.GetFXEnvelope(track,t.fx,t.p,true),"Automation nicht erzeugt.")
      assert(R.CountAutomationItems(env)==0,"Unerwartete Automation Items.")
      for i=R.CountEnvelopePoints(env)-1,0,-1 do assert(R.DeleteEnvelopePointEx(env,-1,i),"Initialpunkt nicht entfernt.") end
      local mode=R.GetEnvelopeScalingMode(env)
      local function put(time,v)
        assert(R.InsertEnvelopePoint(env,time,R.ScaleToEnvelopeMode(mode,t.lo+v*(t.hi-t.lo)),0,0,false,true),"Punkt nicht eingefügt.")
      end
      if t.points[1].t>0 then put(0,t.base) end
      for _,p in ipairs(t.points) do put(p.t,p.v) end
      R.Envelope_SortPoints(env)
    end
  end)
  R.Undo_EndBlock2(project,label,-1)
  if not ok then
    if R.Undo_CanUndo2(project)==label then R.Undo_DoUndo2(project) end
    error(err)
  end
  R.UpdateArrange()
  status="Automation für "..#result.." Ziele erzeugt. Rückgängig über REAPER."
end
local function safe(f)
  local ok,err=pcall(f)
  if not ok then status=tostring(err) end
end
local function combo(label,value,options)
  if R.ImGui_BeginCombo(ctx,label,value) then
    for _,v in ipairs(options) do if R.ImGui_Selectable(ctx,v,v==value) then value=v end end
    R.ImGui_EndCombo(ctx)
  end
  return value
end
local function preview(row)
  if project~=R.EnumProjects(-1,"") or not R.ValidatePtr2(project,track,"MediaTrack*") then return end
  local fx=resolve(row.target)
  local base=R.TrackFX_GetParamNormalized(track,fx,row.target.p)
  local shape=row.shape=="custom" and {{0,0},{row.peak,row.height},{1,0}} or row.shape
  local key=table.concat({base,row.depth,row.shape,row.source,row.peak,row.height,row.duration_ref},";")
  if row.preview_key~=key then
    row.preview_points=E.plan(notes,{base=base,depth=row.depth,shape=shape,source=row.source,duration_ref=row.duration_ref})
    row.preview_key=key
  end
  local p=row.preview_points
  local x,y=R.ImGui_GetCursorScreenPos(ctx)
  local w=math.max(100,select(1,R.ImGui_GetContentRegionAvail(ctx)))
  local h=90
  local dl=R.ImGui_GetWindowDrawList(ctx)
  R.ImGui_DrawList_AddRectFilled(dl,x,y,x+w,y+h,0xF0F3F8FF)
  local span=p[#p].t-p[1].t
  local stride=math.max(1,math.floor(#p/1500))
  local i=1
  while i<#p do
    local j=math.min(#p,i+stride)
    local a,b=p[i],p[j]
    R.ImGui_DrawList_AddLine(dl,x+w*(a.t-p[1].t)/span,y+h*(1-a.v),x+w*(b.t-p[1].t)/span,y+h*(1-b.v),0x2466B5FF,2)
    i=j
  end
  R.ImGui_Dummy(ctx,w,h)
end
local function loop()
  R.ImGui_SetNextWindowSize(ctx,760,560,R.ImGui_Cond_FirstUseEver())
  R.ImGui_PushStyleColor(ctx,R.ImGui_Col_WindowBg(),0xF8F9FCFF)
  R.ImGui_PushStyleColor(ctx,R.ImGui_Col_Text(),0x202B3AFF)
  R.ImGui_PushStyleColor(ctx,R.ImGui_Col_FrameBg(),0xE2E8F0FF)
  R.ImGui_PushStyleColor(ctx,R.ImGui_Col_Button(),0xDCE7F4FF)
  R.ImGui_PushStyleColor(ctx,R.ImGui_Col_Header(),0xDCE7F4FF)
  local visible,open=R.ImGui_Begin(ctx,"Event Modulation Studio 0.3.1-dev",true)
  if visible then
    if R.ImGui_Button(ctx,"Notenauswahl einlesen") then safe(capture) end
    if #available>0 then
      if R.ImGui_BeginCombo(ctx,"Parameter",available[selected] and available[selected].label or "Auswählen") then
        for i,t in ipairs(available) do if R.ImGui_Selectable(ctx,t.label.."##"..i,i==selected) then selected=i end end
        R.ImGui_EndCombo(ctx)
      end
      if R.ImGui_Button(ctx,"Ziel hinzufügen") and #rows<32 and available[selected] then
        rows[#rows+1]={target=available[selected],depth=.3,shape="arch",source="velocity",peak=.5,height=1,duration_ref=1}
      end
    end
    local remove
    for i,row in ipairs(rows) do
      R.ImGui_PushID(ctx,i)
      R.ImGui_Separator(ctx)
      R.ImGui_TextWrapped(ctx,row.target.label)
      if R.ImGui_Button(ctx,"Entfernen") then remove=i end
      local changed
      changed,row.depth=R.ImGui_SliderDouble(ctx,"Intensität",row.depth,-1,1,"%.2f")
      row.shape=combo("Kurve",row.shape,shapes)
      row.source=combo("Quelle",row.source,sources)
      if row.shape=="custom" then
        changed,row.peak=R.ImGui_SliderDouble(ctx,"Scheitelpunkt",row.peak,.01,.99)
        changed,row.height=R.ImGui_SliderDouble(ctx,"Kurvenhöhe",row.height,-1,1)
      end
      if row.source=="duration" then changed,row.duration_ref=R.ImGui_SliderDouble(ctx,"Referenzdauer (s)",row.duration_ref,.01,10) end
      safe(function() preview(row) end)
      R.ImGui_PopID(ctx)
    end
    if remove then table.remove(rows,remove) end
    if R.ImGui_Button(ctx,"Alle Modulationen anwenden") then safe(apply) end
    R.ImGui_TextWrapped(ctx,status)
    R.ImGui_End(ctx)
  end
  R.ImGui_PopStyleColor(ctx,5)
  if open then R.defer(loop) end
end
R.defer(loop)
