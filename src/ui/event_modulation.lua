-- Integrated Event Modulation, upstream 0.6.0-test1
;(function()
local event_modulation_view=(function()
local R=reaper
local E=(function()
-- Event Modulation Engine 0.2.0-dev
-- Pure Lua; normalized parameter domain; piecewise linear sum with exact clipping crossings.
local M={version="0.2.0-dev"}
local function finite(x) return type(x)=="number" and x==x and math.abs(x)<math.huge end
local function number(x,a,b) assert(finite(x) and x>=a and x<=b,"Invalid numeric input"); return x end
M.shapes={arch={{0,0},{.2,1},{1,0}},rise={{0,0},{.9,1},{1,0}},fall={{0,0},{.02,1},{1,0}},pulse={{0,0},{.05,1},{.8,1},{1,0}}}
function M.plan(notes,target)
  local base=number(target.base,0,1)
  local depth=number(target.depth,-1,1)
  local shape=type(target.shape)=="table" and target.shape or M.shapes[target.shape or "arch"]
  assert(shape and #shape>=2 and #shape<=64,"Invalid curve")
  local prev=-1
  for _,p in ipairs(shape) do number(p[1],0,1); number(p[2],-1,1); assert(p[1]>prev,"Curve times must increase"); prev=p[1] end
  assert(shape[1][1]==0 and shape[#shape][1]==1 and shape[1][2]==0 and shape[#shape][2]==0,"Curve must return to baseline")
  local events={}
  local function event(t,delta) events[#events+1]={t=t,d=delta} end
  assert(#notes>0 and #notes<=10000,"Select 1–10000 events")
  for _,n in ipairs(notes) do
    local a,b=number(n.a,0,1e9),number(n.b,0,1e9)
    assert(b-a>1e-7,"Invalid note duration")
    local factor=1
    local source=target.source or "velocity"
    if source=="velocity" then factor=number(n.vel,0,127)/127
    elseif source=="pitch" then factor=number(n.pitch,0,127)/127
    elseif source=="duration" then factor=math.min(1,(b-a)/number(target.duration_ref or 1,.001,3600))
    else assert(source=="constant","Invalid source") end
    local slope=0
    for i=1,#shape-1 do
      local x,y=shape[i],shape[i+1]
      local nexts=depth*factor*(y[2]-x[2])/((b-a)*(y[1]-x[1]))
      event(a+(b-a)*x[1],nexts-slope)
      slope=nexts
    end
    event(b,-slope)
  end
  table.sort(events,function(a,b)return a.t<b.t end)
  local out={}
  local function add(t,v) out[#out+1]={t=t,v=math.max(0,math.min(1,v))} end
  local t,value,slope=events[1].t,base,0
  local i=1
  while i<=#events do
    local nt=events[i].t
    local nv=value+slope*(nt-t)
    if nt>t and nv~=value then
      local crossings={}
      for _,bound in ipairs({0,1}) do
        local f=(bound-value)/(nv-value)
        if f>0 and f<1 then crossings[#crossings+1]={t=t+f*(nt-t),v=bound} end
      end
      table.sort(crossings,function(a,b)return a.t<b.t end)
      for _,p in ipairs(crossings) do add(p.t,p.v) end
    end
    add(nt,nv)
    t,value=nt,nv
    repeat slope=slope+events[i].d; i=i+1 until i>#events or events[i].t~=nt
  end
  out[#out].v=base
  return out
end
function M.plan_targets(notes,targets)
  assert(#targets>0 and #targets<=32,"Invalid number of targets")
  local result,seen={},{}
  for i,t in ipairs(targets) do
    assert(type(t.id)=="string" and t.id~="" and not seen[t.id],"Duplicate or missing target")
    seen[t.id]=true
    result[i]={id=t.id,points=M.plan(notes,t)}
  end
  return result
end
return M

end)()
local H=(function()
-- Event Modulation Studio host adapter 0.6.0-test1
local R=reaper
local M={version="0.6.0-test1"}
local SECTION="P_EXT:EventModulationStudio_"
local function num(x) assert(type(x)=="number" and x==x and math.abs(x)<math.huge); return string.format("%.17g",x) end
local function esc(x) return (tostring(x):gsub("([^%w_.-])",function(c)return string.format("%%%02X",c:byte())end)) end
local function unesc(x) return (x:gsub("%%(%x%x)",function(h)return string.char(tonumber(h,16))end)) end
local function split(s)
  local t={}
  for v in (s.."\t"):gmatch("(.-)\t") do t[#t+1]=v end
  return t
end
local function key(track,fx,p)
  return SECTION..R.TrackFX_GetFXGUID(track,fx):gsub("[^%w]","").."_"..p
end
function M.load(track,fx,p)
  local ok,s=R.GetSetMediaTrackInfo_String(track,key(track,fx,p),"",false)
  if s=="" then return nil end
  assert(ok,"Cannot read track mapping")
  local t=split(s)
  assert((#t==9 and t[1]=="2") or (#t==10 and t[1]=="1"),"Invalid saved modulation")
  local v={take=unesc(t[2]),base=tonumber(t[3]),depth=tonumber(t[4]),shape=t[5],source=t[6],peak=tonumber(t[7]),height=tonumber(t[8]),duration_ref=tonumber(t[9])}
  for _,k in ipairs({"base","depth","peak","height","duration_ref"}) do num(v[k]) end
  return v
end
local function save(track,t)
  local s=table.concat({"2",esc(t.take),num(t.base),num(t.depth),t.shape,t.source,num(t.peak),num(t.height),num(t.duration_ref)},"\t")
  assert(R.GetSetMediaTrackInfo_String(track,key(track,t.fx,t.p),s,true),"Cannot save mapping")
end
function M.check(P,track,fx,p)
  assert(P==R.EnumProjects(-1,"") and R.ValidatePtr2(P,track,"MediaTrack*"),"Project or track changed")
  assert(R.GetPlayState()==0,"Stop playback")
  local global=R.GetGlobalAutomationOverride()
  local mode=R.GetTrackAutomationMode(track)
  assert((global==-1 or global==0 or global==1) and (mode==0 or mode==1),"Automation write mode protected")
  assert(not R.GetFXEnvelope(track,fx,p,false),"Vorhandene Automationskurve geschützt. Freien Zielparameter wählen.")
  local absent,disabled=0,0
  for _,k in ipairs({"mod.active","plink.active","lfo.active","acs.active"}) do
    local ok,v=R.TrackFX_GetNamedConfigParm(track,fx,"param."..p.."."..k)
    if not ok and v=="" then absent=absent+1
    elseif ok and (tonumber(v)==0) then disabled=disabled+1
    else error("Active or unknown modulation: "..k.." (ok="..tostring(ok)..", value="..tostring(v)..")") end
  end
  assert(absent==4 or disabled==4,"Inconsistent modulation state")
end
function M.apply(P,track,targets)
  assert(#targets>0 and #targets<=32)
  local seen={}
  for _,t in ipairs(targets) do
    local k=key(track,t.fx,t.p); assert(not seen[k],"Duplicate target"); seen[k]=true
    M.check(P,track,t.fx,t.p)
    assert(t.hi>t.lo and #t.points>0)
    local last=-math.huge
    for _,p in ipairs(t.points) do assert(p.t>last and p.t>=0 and p.v>=0 and p.v<=1); last=p.t end
  end
  local label="Event Modulation Studio 0.6.0-test1 "..tostring(R.time_precise())
  R.Undo_BeginBlock2(P)
  local ok,err=xpcall(function()
    for _,t in ipairs(targets) do
      local env=assert(R.GetFXEnvelope(track,t.fx,t.p,true))
      assert(R.CountAutomationItems(env)==0)
      -- REAPER may initialize a newly created envelope with one default point.
      for i=R.CountEnvelopePoints(env)-1,0,-1 do
        assert(R.DeleteEnvelopePointEx(env,-1,i))
      end
      local mode=R.GetEnvelopeScalingMode(env)
      local function put(time,v)
        assert(R.InsertEnvelopePoint(env,time,R.ScaleToEnvelopeMode(mode,t.lo+v*(t.hi-t.lo)),0,0,false,true))
      end
      if t.points[1].t>0 then put(0,t.base) end
      for _,p in ipairs(t.points) do put(p.t,p.v) end
      R.Envelope_SortPoints(env)
      save(track,t)
    end
  end,debug.traceback)
  R.Undo_EndBlock2(P,label,-1)
  if not ok then
    if R.Undo_CanUndo2(P)==label then R.Undo_DoUndo2(P) end
    error(err)
  end
  R.UpdateArrange()
end
return M

end)()
local ctx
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
local function takeid()
  local ok,id=R.GetSetMediaItemTakeInfo_String(take,"GUID","",false)
  assert(ok and id~="","Take GUID fehlt.")
  return id
end
local function prepare()
  assert(project==R.EnumProjects(-1,""),"Projekt gewechselt.")
  assert(track and R.ValidatePtr2(project,track,"MediaTrack*"),"Spur fehlt.")
  local _,s=read(take)
  assert(R.GetMediaItemTake_Track(take)==track,"Quellspur geändert.")
  assert(s==signature,"Notenauswahl geändert. Neu einlesen.")
  assert(#rows>0,"Kein Ziel gewählt.")
  local override=R.GetGlobalAutomationOverride()
  assert(override==-1 or override==0 or override==1,"Globale Automation nicht im Lesemodus.")
  local mode=R.GetTrackAutomationMode(track)
  assert(mode==0 or mode==1,"Spur nicht im Lesemodus.")
  local result,seen={},{}
  local take_guid=takeid()
  for _,row in ipairs(rows) do
    local t=row.target
    local fx=resolve(t)
    local id=t.guid..":"..t.p
    assert(not seen[id],"Doppeltes Ziel.");seen[id]=true
    H.check(project,track,fx,t.p)
    local base=R.TrackFX_GetParamNormalized(track,fx,t.p)
    local _,lo,hi=R.TrackFX_GetParam(track,fx,t.p)
    assert(hi>lo,"Ungültiger Parameterbereich.")
    local shape=row.shape=="custom" and {{0,0},{row.peak,row.height},{1,0}} or row.shape
    local points=E.plan(notes,{base=base,depth=row.depth,shape=shape,source=row.source,duration_ref=row.duration_ref})
    result[#result+1]={fx=fx,p=t.p,base=base,lo=lo,hi=hi,points=points,take=take_guid,depth=row.depth,shape=row.shape,source=row.source,peak=row.peak,height=row.height,duration_ref=row.duration_ref}
  end
  return result
end
local function apply()
  assert(notes and project,"Zuerst Noten einlesen.")
  assert(R.GetPlayState()==0,"Wiedergabe stoppen.")
  local result=prepare()
  H.apply(project,track,result)
  status="Automation für "..#result.." Ziele erzeugt. Rückgängig über REAPER."
end
local function safe(f)
  local ok,err=pcall(f)
  if not ok then status=tostring(err) end
end
local function restore()
  assert(notes and project==R.EnumProjects(-1,""),"Zuerst Noten einlesen.")
  assert(track and R.ValidatePtr2(project,track,"MediaTrack*"),"Spur fehlt.")
  local take_guid=takeid()
  local restored={}
  for _,t in ipairs(available) do
    local fx=resolve(t)
    local old=H.load(track,fx,t.p)
    if old and old.take==take_guid and R.GetFXEnvelope(track,fx,t.p,false) then
      old.target=t; restored[#restored+1]=old
    end
  end
  assert(#restored>0,"Keine gespeicherten Zuordnungen für diesen Take.")
  rows=restored
  status=#rows.." Einstellungen zur Ansicht geladen. Vorhandene Kurven sind geschützt."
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
  local old=H.load(track,fx,row.target.p)
  local base=old and R.GetFXEnvelope(track,fx,row.target.p,false) and old.base or R.TrackFX_GetParamNormalized(track,fx,row.target.p)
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
  local stride=math.max(1,math.ceil(#p/1500))
  local i=1
  while i<#p do
    local j=math.min(#p,i+stride)
    local a,b=p[i],p[j]
    R.ImGui_DrawList_AddLine(dl,x+w*(a.t-p[1].t)/span,y+h*(1-a.v),x+w*(b.t-p[1].t)/span,y+h*(1-b.v),0x2466B5FF,2)
    i=j
  end
  R.ImGui_Dummy(ctx,w,h)
end
local function draw(context)
  ctx=context
    if R.ImGui_Button(ctx,"Notenauswahl einlesen") then safe(capture) end
    if R.ImGui_Button(ctx,"Gespeicherte Ziele laden") then safe(restore) end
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
    if R.ImGui_Button(ctx,"Alle Modulationen anwenden") then
      if R.ShowMessageBox("Neue Automationskurven für die markierten Noten erzeugen? Alle Zielparameter müssen frei sein.","Event Modulation Studio",1)==1 then safe(apply) end
    end
    R.ImGui_TextWrapped(ctx,status)
end
return {draw=draw}
end)()
