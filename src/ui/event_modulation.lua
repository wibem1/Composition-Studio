-- Embedded from reviewed Event Modulation Studio 0.6.0-test1.
vocal_view.event=(function()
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


-- Realtime candidate 0.9.2-dev; no automation envelopes are written.
local live=(function()
  local s={source=2,target=1,depth=.65,attack=10,release=100,targets={},all=true,filter="",range=true,low=0,high=.25,absolute=.5,reverse=false,sensitivity=1,status="Eine Instrumentenspur auswählen."}
  local filename="CompositionStudio_EventRealtime_092.jsfx"
  local fxname="JS:"..filename
  local code=[====[desc:Composition Studio - Event Modulation Realtime 0.9.2-dev
tags:MIDI modulation
slider1:0<0,1,0.001>Pitch output
slider2:0<0,1,0.001>Velocity output
slider3:0<0,1,0.001>Interval output
slider4:0<0,1,0.001>Repeat output
slider5:0<0,1,0.001>Chord density output
slider6:0<0,1,0.001>Legato output
slider7:0<0,1,0.001>Random output
slider8:0<0,1,0.001>Gate envelope output
slider9:10<0,2000,1>Attack (ms)
slider10:100<0,5000,1>Release (ms)
slider11:3<1,16,1>Chord density reference
slider12:0<0,1,1{Run,Reset}>Reset
slider13:1<0.1,8,0.01>Sensitivity
slider14:0<0,1,0.0001>Depth below
slider15:1<0,1,0.0001>Depth above
slider16:2<1,8,1>Event source
slider17:0<0,1,0.0001>Bounded output
slider18:0.5<0,1,0.0001>Absolute base
slider19:1<0,1,1>Modulation enabled
slider20:0<0,1,1>Reverse
in_pin:none
out_pin:none

@init
ext_noinit=1;
function clear_notes() (
  memset(0,0,2048);
  held=0; last_pitch=-1; prev_valid=0; delta=0;
  tp=tv=ti=tr=tc=tl=tn=tg=0;
  slider1=slider2=slider3=slider4=slider5=slider6=slider7=slider8=0;
);
clear_notes();
prev_transport=-1;
prev_pos=-1;

@slider
slider12==1 ? (
  clear_notes();
  slider12=0;
);

@block
// Reset on transport discontinuities, but keep stopped live MIDI functional.
running=(play_state&1)||(play_state&4);
was_running=(prev_transport&1)||(prev_transport&4);
prev_transport>=0 && running!=was_running ? clear_notes();
running && was_running && prev_pos>=0 && abs(play_position-prev_pos)>max(0.1,4*samplesblock/srate) ? clear_notes();
prev_transport=play_state;
prev_pos=running ? play_position+samplesblock/srate : -1;
while(midirecv(offset,msg1,msg2,msg3)) (
  status=msg1&240;
  channel=msg1&15;
  key=channel*128+msg2;
  status==144 && msg3>0 ? (
    tl=held>0;
    ti=prev_valid ? min(1,abs(msg2-last_pitch)/12) : 0;
    tr=prev_valid && msg2==last_pitch;
    tp=msg2/127;
    tv=msg3/127;
    tn=rand(1);
    last_pitch=msg2;
    prev_valid=1;
    key[0]==0 ? held+=1;
    key[0]+=1;
  ) : (
    (status==128 || (status==144 && msg3==0)) ? (
      key[0]>0 ? (
        key[0]-=1;
        key[0]==0 ? held=max(0,held-1);
      );
    ) : (
      status==176 && (msg2==120 || msg2==123) ? (
        i=channel*128;
        loop(128,
          i[0]>0 ? held=max(0,held-1);
          i[0]=0;
          i+=1;
        );
      );
    );
  );
  midisend(offset,msg1,msg2,msg3);
);
tc=min(1,held/max(1,slider11));
tg=held>0;
// Apply the signed modulation before the host's unit-scale parameter link.
// The output is continuously clamped, including during ramps and edits.
slider1=min(1,tp*slider13);
slider2=min(1,tv*slider13);
slider3=min(1,ti*slider13);
slider4=min(1,tr*slider13);
slider5=min(1,tc*slider13);
slider6=min(1,tl*slider13);
slider7=min(1,tn*slider13);
slider8=min(1,tg*slider13);
raw=slider16==1 ? slider1 : slider16==2 ? slider2 : slider16==3 ? slider3 : slider16==4 ? slider4 : slider16==5 ? slider5 : slider16==6 ? slider6 : slider16==7 ? slider7 : slider8;
raw=slider20 ? 1-raw : raw;
goal=held>0 ? raw*(slider14+slider15)-slider14 : 0;
ms=abs(goal)>abs(delta) || goal*delta<0 ? slider9 : slider10;
delta+=(goal-delta)*(ms<=0 ? 1 : 1-exp(-samplesblock/(srate*ms*0.001)));
slider19==0 || (slider14==0 && slider15==0) || abs(delta)<0.00000001 ? delta=0;
slider17=max(max(0,slider18-slider14),min(min(1,slider18+slider15),slider18+delta));
sliderchange(255+65536);
]====]
  local names={"Tonhöhe","Anschlag","Intervall","Wiederholung","Akkorddichte","Legato","Zufall","Gate"}

  -- Plugin-independent semantic hints; never infer actual audibility from a name.
  local function classify(plugin,param)
    local n=param:lower():gsub("([a-z])([0-9])","%1 %2"):gsub("[_%-/%.]"," "):gsub("%s+"," "):gsub("^%s+",""):gsub("%s+$","")
    local function has(w) return (" "..n.." "):find(" "..w.." ",1,true)~=nil end
    local function any(words) for _,w in ipairs(words) do if has(w) then return true end end return false end
    if any({"bypass","enable","enabled","on off","category","preset","program","algorithm","algo","mode","source","target","select","type","sync on","master gain","master volume","output gain","output volume","latency","tempo","split point"}) then return nil,0 end
    if n=="morph" or any({"scene morph","wavetable position","wave table position","wave position","table position","wave index","wave scan","shape morph","spectral morph","timbre","brightness","harmonics","harmonic content","formant","spectral tilt"}) then return "Klangfarbe / Morph",100 end
    if any({"cutoff","cut off","filter frequency","filter freq","filter freq hz","filter hz","vcf frequency","vcf freq","vcf cutoff","hpf frequency","lpf frequency"}) then return "Filter",95 end
    if any({"fm depth","fm amount","fm index","fm intensity","frequency modulation depth","phase modulation","phase distortion","sync depth","sync amount","fold","wavefold","wave fold","fold amount","warp","distortion","drive","saturation"}) then return "Klangsynthese",90 end
    if any({"pulse width","pulsewidth","pwm depth","pwm amount","edge","wave shape","waveshape","shape amount"}) then return "Wellenform",85 end
    if any({"resonance","reso","filter q"}) then return "Resonanz",80 end
    if any({"osc 1 level","osc 2 level","osc 3 level","oscillator 1 level","oscillator 2 level","oscillator mix","osc mix","osc balance","ring mod level","ring modulation","noise level","noise mix","sub level","sub mix","oscillator balance"}) then return "Klangmischung",70 end
    if any({"filter eg depth","filter env amount","filter envelope amount","filter lfo depth","env amount","envelope depth","mod depth","mod amount","lfo depth","lfo rate"}) then return "Klangbewegung",65 end
    if any({"unison detune","detune","stereo spread","stereo width","spread","pan","panning"}) then return "Breite / Schwebung",55 end
    if any({"delay return","reverb return","dry wet","wet dry","effect mix","fx mix","delay mix","reverb mix","delay feedback","chorus depth","reverb decay"}) then return "Effekte",45 end
    if any({"attack","decay","sustain","release","portamento","glide time"}) then return "Artikulation",40 end
    if n:match("^macro %d+$") or n:match("^mod wheel$") or n:match("^expression$") then return "Spielregler (presetabhängig)",30 end
    return nil,0
  end
  s.classify=classify
  local function locate(tr,guid)
    for i=0,R.TrackFX_GetCount(tr)-1 do if R.TrackFX_GetFXGUID(tr,i)==guid then return i end end
    error("Plugin nicht mehr vorhanden.")
  end
  local source_priority={
    ["Klangfarbe / Morph"]={12,16,6,6,11,6,15,4},
    ["Filter"]={9,18,8,7,9,10,5,14},
    ["Klangsynthese"]={11,12,17,7,7,6,13,6},
    ["Wellenform"]={12,9,9,5,7,5,13,13},
    ["Resonanz"]={9,16,8,5,8,10,6,10},
    ["Klangmischung"]={12,12,8,10,15,5,10,10},
    ["Klangbewegung"]={7,7,12,14,9,6,12,6},
    ["Breite / Schwebung"]={8,6,9,12,16,7,14,6},
    ["Effekte"]={5,11,8,14,13,10,12,14},
    ["Artikulation"]={6,13,7,11,8,18,5,15},
  }
  local function parameter_step(tr,fx,p)
    local stepped,step,_,_,toggle=R.TrackFX_GetParameterStepSizes(tr,fx,p)
    local _,minimum,maximum=R.TrackFX_GetParam(tr,fx,p)
    if toggle then return 1,minimum,maximum end
    return stepped and step and step>0 and maximum>minimum and step/(maximum-minimum) or 0,minimum,maximum
  end
  local function sort_targets()
    local selected=s.targets[s.target]
    for _,t in ipairs(s.targets) do
      local weights=source_priority[t.category]
      t.score=t.base_score==0 and 0 or t.base_score+(weights and weights[s.source] or 0)-(t.step>0 and 12 or 0)
    end
    table.sort(s.targets,function(a,b)
      if a.score~=b.score then return a.score>b.score end
      return a.label<b.label
    end)
    for i,t in ipairs(s.targets) do
      if t==selected then s.target=i;break end
    end
  end
  local function chain_key(tr)
    if not tr then return "" end
    local chain={R.GetTrackGUID(tr)}
    for i=0,R.TrackFX_GetCount(tr)-1 do
      chain[#chain+1]=R.TrackFX_GetFXGUID(tr,i)..":"..R.TrackFX_GetNumParams(tr,i)
    end
    return table.concat(chain,";")
  end
  local function refresh()
    local project=R.EnumProjects(-1,"")
    local track=R.CountSelectedTracks(project)==1 and R.GetSelectedTrack(project,0) or nil
    local previous=track==s.track and project==s.project and s.targets[s.target] or nil
    s.project,s.track,s.targets,s.target=project,track,{},1
    s.chain=chain_key(track)
    s.matrix_state,s.gui_rows=nil,nil
    if not track then
      s.status="Genau eine Spur auswählen."
      return
    end
    for i=0,R.TrackFX_GetCount(track)-1 do
      local _,name=R.TrackFX_GetFXName(track,i,"")
      local _,original=R.TrackFX_GetNamedConfigParm(track,i,"original_name")
      local _,format=R.TrackFX_GetNamedConfigParm(track,i,"fx_type")
      local guid=R.TrackFX_GetFXGUID(track,i)
      if not name:find("Event Modulation Realtime",1,true) and not (original or ""):find("CompositionStudio_EventRealtime_",1,true) then
        for p=0,R.TrackFX_GetNumParams(track,i)-1 do
          local _,pn=R.TrackFX_GetParamName(track,i,p,"")
          local _,ident=R.TrackFX_GetParamIdent(track,i,p,"")
          local section=""
          if R.TrackFX_GetParamSectionName then
            section=R.TrackFX_GetParamSectionName(track,i,p) or ""
          end
          local category,score=classify(name,pn)
          local step,minimum,maximum=parameter_step(track,i,p)
          local label=name.." / "..(section~="" and section.." / " or "")..pn.." [#"..p.."]"
          local t={guid=guid,p=p,pn=pn,ident=ident,label=label,category=category,
            format=format,base_score=score,step=step,minimum=minimum,maximum=maximum}
          s.targets[#s.targets+1]=t
          if previous and previous.guid==guid and previous.ident==ident and previous.pn==pn
            and (ident~="" or previous.p==p) then s.target=#s.targets end
        end
      end
    end
    sort_targets()
    if not previous then s.target=1 end
    local count=0
    for _,t in ipairs(s.targets) do if t.score>0 then count=count+1 end end
    s.status=string.format("%d Empfehlungen · %d verfügbare Parameter",count,#s.targets)
  end
  local function install()
    local path=R.GetResourcePath().."/Effects/"..filename
    local f=io.open(path,"rb")
    if f then local old=f:read("*a");f:close();assert(old==code,"Abweichende JSFX-Datei geschützt.") 
    else
      f=assert(io.open(path,"wb"));local ok=f:write(code);local closed=f:close();assert(ok and closed,"JSFX konnte nicht geschrieben werden.")
    end
  end
  -- Learn explicitly on demand, using REAPER's last touched FX.
  -- No background polling of plugin changes, no parameter-number assumptions.
  local function learn()
    assert(s.project==R.EnumProjects(-1,"") and s.track and R.ValidatePtr2(s.project,s.track,"MediaTrack*"),"Zuerst Instrumentenspur einlesen.")
    local ok,tracknum,fx,p=R.GetLastTouchedFX()
    assert(ok and tracknum>0 and fx>=0 and fx<R.TrackFX_GetCount(s.track),"Kein unterstützter Spur-FX-Regler erkannt.")
    assert(R.GetTrack(s.project,tracknum-1)==s.track,"Der Regler gehört zu einer anderen Spur.")
    local guid=R.TrackFX_GetFXGUID(s.track,fx)
    for i,t in ipairs(s.targets) do
      if t.guid==guid and t.p==p then
        local _,pn=R.TrackFX_GetParamName(s.track,fx,p,"")
        assert(pn==t.pn,"Parameter geändert. Spur neu einlesen.")
        s.target=i;s.all=true;s.filter=""
        s.status="Gelernt: "..t.label
        return
      end
    end
    error("Ziel nicht gefunden. Spur neu einlesen.")
  end
  local function selected()
    local tr,P=s.track,s.project
    assert(P==R.EnumProjects(-1,"") and tr and R.ValidatePtr2(P,tr,"MediaTrack*"),"Spur oder Projekt gewechselt.")
    assert(R.CountSelectedTracks(P)==1 and R.GetSelectedTrack(P,0)==tr,"Instrumentenspur erneut einlesen.")
    local t=assert(s.targets[s.target],"Kein Ziel.")
    local fx=locate(tr,t.guid)
    if t.ident and t.ident~="" then
      local _,ident=R.TrackFX_GetParamIdent(tr,fx,t.p,"")
      if ident~=t.ident then
        local p=R.TrackFX_GetParamFromIdent(tr,fx,t.ident)
        assert(p>=0,"Parameter-ID fehlt. Spur neu einlesen.")
        t.p=p
      end
    end
    local _,pn=R.TrackFX_GetParamName(tr,fx,t.p,"")
    assert(pn==t.pn,"Parameter geändert.")
    return tr,P,t,fx
  end
  local function getmod(tr,fx,p,key)
    local ok,value=R.TrackFX_GetNamedConfigParm(tr,fx,"param."..p.."."..key)
    return ok and tonumber(value) or nil
  end
  local function setmod(tr,fx,p,key,value)
    assert(R.TrackFX_SetNamedConfigParm(tr,fx,"param."..p.."."..key,tostring(value)), "Parameterlink: "..key)
  end
  local function has_modulation(tr,fx,p)
    return (getmod(tr,fx,p,"mod.active") or 0)~=0
      or (getmod(tr,fx,p,"plink.active") or 0)~=0
      or (getmod(tr,fx,p,"lfo.active") or 0)~=0
      or (getmod(tr,fx,p,"acs.active") or 0)~=0
  end
  local function source_version(tr,src)
    local _,name=R.TrackFX_GetNamedConfigParm(tr,src,"original_name")
    local _,label=R.TrackFX_GetFXName(tr,src,"")
    local suffix=(name or ""):match("CompositionStudio_EventRealtime_(%d+)")
    if not suffix then
      local a,b,c=(label or ""):match("Composition Studio %- Event Modulation Realtime (%d+)%.(%d+)%.(%d+)")
      suffix=a and a..b..c or nil
    end
    return suffix
  end
  local function record(tr,fx,p,source_guid)
    local _,ident=R.TrackFX_GetParamIdent(tr,fx,p,"")
    local key=(ident and ident~="") and ident or ("#"..p)
    key=key:gsub(".",function(c) return string.format("%02x",c:byte()) end)
    local field="P_EXT:CompositionStudioEventLink_"..R.TrackFX_GetFXGUID(tr,fx):gsub("[^%w]","").."_"..key
    local ok,value=R.GetSetMediaTrackInfo_String(tr,field,source_guid or "",source_guid~=nil)
    if source_guid=="" then
      local _,remaining=R.GetSetMediaTrackInfo_String(tr,field,"",false)
      assert(not remaining or remaining=="","Verknüpfung konnte nicht aus dem Spurzustand entfernt werden.")
    elseif source_guid~=nil then
      assert(ok,"Modulationsverknüpfung konnte nicht gespeichert werden.")
    end
    return value or ""
  end
  local function owned(tr,fx,p)
    if R.GetFXEnvelope(tr,fx,p,false) or (getmod(tr,fx,p,"lfo.active") or 0)~=0
       or (getmod(tr,fx,p,"acs.active") or 0)~=0 then return end
    local src=getmod(tr,fx,p,"plink.effect")
    local output=getmod(tr,fx,p,"plink.param")
    local active=getmod(tr,fx,p,"plink.active")==1
    if not src or src<0 then
      if has_modulation(tr,fx,p) then return end
      local guid=record(tr,fx,p)
      if not guid or guid=="" then return end
      local ok,index=pcall(locate,tr,guid)
      if not ok then return end
      src=index
      local _,name=R.TrackFX_GetParamName(tr,src,16,"")
      output=name=="Bounded output" and 16 or nil
    end
    if src>=fx or not output or (output>7 and output~=16) then return end
    local version=source_version(tr,src)
    if not version then return end
    local base,lo,hi,reverse
    local bounded=output==16
    if bounded then
      local _,name=R.TrackFX_GetParamName(tr,src,16,"")
      if name~="Bounded output" then return end
      local _,absolute=R.TrackFX_GetParamName(tr,src,17,"")
      lo=R.TrackFX_GetParam(tr,src,13)
      hi=R.TrackFX_GetParam(tr,src,14)
      if absolute=="Absolute base" then
        base=R.TrackFX_GetParam(tr,src,17)
        reverse=R.TrackFX_GetParam(tr,src,19)>.5
        active=active and R.TrackFX_GetParam(tr,src,18)>.5
      else
        base,lo,hi=lo,0,math.max(0,hi-lo)
      end
    else
      local scale=getmod(tr,fx,p,"plink.scale") or 0
      base=getmod(tr,fx,p,"mod.baseline") or R.TrackFX_GetParamNormalized(tr,fx,p)
      lo,hi=math.max(0,-scale),math.max(0,scale)
      reverse=scale<0
    end
    local source=bounded and math.floor(R.TrackFX_GetParam(tr,src,15)+.5) or output+1
    return {src=src,source=source,active=active,base=base,low=lo,high=hi,reverse=reverse,
      bounded=bounded,absolute=version=="091" or version=="092",current=version=="092",
      raw=R.TrackFX_GetParamNormalized(tr,src,output)}
  end
  local function matrix()
    local out={}
    if not s.track or s.project~=R.EnumProjects(-1,"") or not R.ValidatePtr2(s.project,s.track,"MediaTrack*") then return out end
    for i,t in ipairs(s.targets) do
      local ok,fx=pcall(locate,s.track,t.guid)
      if ok then
        local _,pn=R.TrackFX_GetParamName(s.track,fx,t.p,"")
        local m=pn==t.pn and owned(s.track,fx,t.p)
        if m then
          m.index=i
          m.label=t.label
          m.actual=R.TrackFX_GetParamNormalized(s.track,fx,t.p)
          local _,formatted=R.TrackFX_GetFormattedParamValue(s.track,fx,t.p,"")
          m.formatted=formatted
          out[#out+1]=m
        end
      end
    end
    return out
  end
  local function transaction(P,label,fn)
    label=label.." "..tostring(R.time_precise())
    R.Undo_BeginBlock2(P)
    local ok,err=xpcall(fn,debug.traceback)
    R.Undo_EndBlock2(P,label,-1)
    if not ok then
      if R.Undo_CanUndo2(P)==label then R.Undo_DoUndo2(P) end
      error(err)
    end
  end
  local function writable(tr,live_edit)
    local play_state=R.GetPlayState()
    assert(play_state==0 or (live_edit and (play_state&4)==0),"Wiedergabe oder Aufnahme stoppen.")
    local global=R.GetGlobalAutomationOverride()
    local mode=R.GetTrackAutomationMode(tr)
    assert((global==-1 or global==0 or global==1) and (mode==0 or mode==1),"Automation-Schreibmodus geschützt.")
  end
  local function free(tr,fx,p)
    assert(not R.GetFXEnvelope(tr,fx,p,false) and not has_modulation(tr,fx,p),
      "Vorhandene Automation oder Modulation geschützt.")
    assert((getmod(tr,fx,p,"plink.effect") or -1)<0, "Deaktivierte Fremdverknüpfung geschützt.")
  end
  local function write_base(tr,fx,p,base)
    assert(type(base)=="number" and base>=0 and base<=1,"Ungültiger Absolutwert.")
    assert(R.TrackFX_SetParamNormalized(tr,fx,p,base),"Grundwert konnte nicht gesetzt werden.")
    local actual=R.TrackFX_GetParamNormalized(tr,fx,p)
    local step=parameter_step(tr,fx,p)
    local tolerance=math.max(.0002,step*.501)
    assert(math.abs(actual-base)<=tolerance,"Grundwert-Rücklesung abweichend: "..tostring(actual))
    return actual
  end
  local function release_native(tr,fx,p)
    setmod(tr,fx,p,"plink.active",0)
    setmod(tr,fx,p,"mod.active",0)
  end
  local function add_source(tr)
    install()
    local src=R.TrackFX_AddByName(tr,fxname,false,-1000)
    assert(src>=0 and R.TrackFX_GetNumParams(tr,src)>=20,"JSFX konnte nicht geladen werden.")
    return src
  end
  local function configure(tr,fx,t,m,active)
    assert(s.low>=0 and s.low<=1 and s.high>=0 and s.high<=1,"Ungültige Modulationsanteile.")
    local src=m and m.current and m.src or nil
    if not src then src=add_source(tr);fx=locate(tr,t.guid) end
    assert(src<fx,"Echtzeitmodulator muss vor dem Ziel stehen.")
    if m then release_native(tr,fx,t.p) end
    -- Disabling both switches can discard REAPER's stored link. Write the
    -- direct value first, then rebuild the unit-scale link in active state.
    local base=write_base(tr,fx,t.p,s.absolute)
    assert(R.TrackFX_SetParam(tr,src,8,s.attack))
    assert(R.TrackFX_SetParam(tr,src,9,s.release))
    assert(R.TrackFX_SetParam(tr,src,10,3))
    assert(R.TrackFX_SetParam(tr,src,12,s.sensitivity))
    assert(R.TrackFX_SetParam(tr,src,13,s.low))
    assert(R.TrackFX_SetParam(tr,src,14,s.high))
    assert(R.TrackFX_SetParam(tr,src,15,s.source))
    assert(R.TrackFX_SetParam(tr,src,17,base))
    assert(R.TrackFX_SetParam(tr,src,18,active and 1 or 0))
    assert(R.TrackFX_SetParam(tr,src,19,s.reverse and 1 or 0))
    assert(R.TrackFX_SetParam(tr,src,16,base))
    record(tr,fx,t.p,R.TrackFX_GetFXGUID(tr,src))
    if active then
      setmod(tr,fx,t.p,"plink.effect",src)
      setmod(tr,fx,t.p,"plink.param",16)
      setmod(tr,fx,t.p,"plink.scale",1)
      setmod(tr,fx,t.p,"plink.offset",0)
      setmod(tr,fx,t.p,"mod.baseline",0)
      setmod(tr,fx,t.p,"mod.active",1)
      setmod(tr,fx,t.p,"plink.active",1)
    end
    local verified=assert(owned(tr,fx,t.p),"Verknüpfung nicht lesbar.")
    assert(verified.current and verified.src==src and verified.source==s.source and verified.active==active
      and math.abs(verified.low-s.low)<.0002 and math.abs(verified.high-s.high)<.0002
      and math.abs(verified.base-base)<.0002,"Parameterlink stimmt nicht.")
    s.absolute=base
  end
  local function link()
    local tr,P,t,fx=selected()
    writable(tr)
    free(tr,fx,t.p)
    assert(not owned(tr,fx,t.p),"Vorhandene Verknüpfung bearbeiten.")
    transaction(P,"Event Modulation Realtime 0.9.2-dev",function() configure(tr,fx,t,nil,true) end)
    s.status="Verknüpfung eingerichtet."
  end
  local function use_settings(tr,m)
    s.source=m.source
    s.absolute=math.max(0,math.min(1,m.base))
    s.low=m.low
    s.high=m.high
    s.reverse=m.reverse or false
    s.attack=R.TrackFX_GetParam(tr,m.src,8)
    s.release=R.TrackFX_GetParam(tr,m.src,9)
    local _,name=R.TrackFX_GetParamName(tr,m.src,12,"")
    s.sensitivity=name=="Sensitivity" and R.TrackFX_GetParam(tr,m.src,12) or 1
  end
  local function load_settings()
    local tr,_,t,fx=selected()
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    use_settings(tr,m)
    s.status="Verknüpfung geladen."
  end
  local function update_link()
    local tr,P,t,fx=selected()
    writable(tr)
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    transaction(P,"Event Modulation Einstellungen",function() configure(tr,fx,t,m,m.active) end)
    s.status="Einstellungen übernommen."
  end
  local function toggle()
    local tr,P,t,fx=selected()
    writable(tr)
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    transaction(P,"Event Modulation A/B",function()
      if m.active then
        if not m.current then
          use_settings(tr,m)
          configure(tr,fx,t,m,false)
        else
          release_native(tr,fx,t.p)
          write_base(tr,fx,t.p,m.base)
        end
      else
        if m.current then free(tr,fx,t.p) end
        use_settings(tr,m)
        configure(tr,fx,t,m,true)
      end
    end)
    s.status=m.active and "Grundwert wiederhergestellt. Pluginregler freigegeben." or "Modulation aktiviert."
  end
  local function remove()
    local tr,P,t,fx=selected()
    writable(tr)
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    transaction(P,"Event Modulation Verknüpfung entfernen",function()
      if m.active or has_modulation(tr,fx,t.p) then
        release_native(tr,fx,t.p)
        write_base(tr,fx,t.p,m.base)
      end
      record(tr,fx,t.p,"")
      -- Deleting a source could sever other REAPER links to it.
    end)
    s.status="Verknüpfung entfernt."
  end
  local function set_absolute(value)
    local tr,P,t,fx=selected()
    writable(tr,true)
    local m=owned(tr,fx,t.p)
    if m then use_settings(tr,m) end
    if m and m.active and m.current and t.step==0 then
      assert(R.TrackFX_SetParam(tr,m.src,17,value),"Grundwert konnte nicht gesetzt werden.")
      local base=R.TrackFX_GetParam(tr,m.src,17)
      local output=math.max(math.max(0,base-m.low),math.min(math.min(1,base+m.high),base+m.raw-m.base))
      assert(R.TrackFX_SetParam(tr,m.src,16,output),"Absolutausgang konnte nicht gesetzt werden.")
      s.absolute=base
    elseif m then
      writable(tr)
      s.absolute=value
      transaction(P,"Event Modulation Grundwert",function() configure(tr,fx,t,m,m.active) end)
    else
      free(tr,fx,t.p)
      s.absolute=write_base(tr,fx,t.p,value)
    end
    s.status="Grundwert gesetzt."
  end
  local function zero()
    local tr,P,t,fx=selected()
    local m=owned(tr,fx,t.p)
    if m then use_settings(tr,m) end
    s.low,s.high=0,0
    if m and m.active and m.current then
      writable(tr,true)
      transaction(P,"Event Modulation Nullbereich",function()
        assert(R.TrackFX_SetParam(tr,m.src,13,0))
        assert(R.TrackFX_SetParam(tr,m.src,14,0))
        assert(R.TrackFX_SetParam(tr,m.src,16,m.base))
      end)
      s.status="Modulationsanteile auf null gesetzt."
    elseif m then update_link() end
  end
  local function select_target(i)
    s.target=i
    local tr,_,t,fx=selected()
    local m=owned(tr,fx,t.p)
    if m then use_settings(tr,m)
    else s.absolute=R.TrackFX_GetParamNormalized(tr,fx,t.p) end
  end
  s.load_settings=load_settings
  s.update_link=update_link
  s.refresh=refresh
  s.link=link
  s.learn=learn
  s.matrix=matrix
  s.toggle=toggle
  s.remove=remove
  s.set_absolute=set_absolute
  s.zero=zero
  local function attempt(f) local ok,e=pcall(f);if not ok then s.status=tostring(e) end end
  local function refresh_current_track()
    local now=R.time_precise()
    if s.next_scan and now<s.next_scan then return end
    s.next_scan=now+.25
    local project=R.EnumProjects(-1,"")
    local track=R.CountSelectedTracks(project)==1 and R.GetSelectedTrack(project,0) or nil
    if project~=s.project or track~=s.track or chain_key(track)~=s.chain then
      local selection_changed=track~=s.track or project~=s.project
      refresh()
      if selection_changed and s.targets[s.target] then select_target(s.target) end
    end
  end
  local function gui_matrix()
    local now=R.time_precise()
    local state=s.project and R.GetProjectStateChangeCount(s.project)
    if not s.gui_rows or not s.matrix_next or now>=s.matrix_next then
      s.matrix_next=now+.25
      if not s.gui_rows or s.matrix_state~=state then
        s.gui_rows=matrix()
        s.matrix_state=state
      else
        for _,m in ipairs(s.gui_rows) do
          local t=s.targets[m.index]
          if t then
            local ok,fx=pcall(locate,s.track,t.guid)
            if ok then
              m.actual=R.TrackFX_GetParamNormalized(s.track,fx,t.p)
              local _,formatted=R.TrackFX_GetFormattedParamValue(s.track,fx,t.p,"")
              m.formatted=formatted
              if m.bounded then m.raw=R.TrackFX_GetParamNormalized(s.track,m.src,16) end
            end
          end
        end
      end
    end
    return s.gui_rows
  end
  local function selected_info()
    if not s.targets[s.target] then return end
    local tr,_,t,fx=selected()
    local actual=R.TrackFX_GetParamNormalized(tr,fx,t.p)
    local now=R.time_precise()
    local state=R.GetProjectStateChangeCount(s.project)
    if s.info_target~=t or s.info_state~=state or not s.info_next or now>=s.info_next then
      s.info_target,s.info_state,s.info_next=t,state,now+.20
      local flags=t.step>0 and string.format("Stufenweite %.4g %%",100*t.step) or "stufenlos"
      local _,value=R.TrackFX_GetFormattedParamValue(tr,fx,t.p,"")
      local has_env=R.GetFXEnvelope(tr,fx,t.p,false)
      local mod=owned(tr,fx,t.p)
      s.info_link=mod
      local use=has_env and "Automation" or mod and (mod.active and "Moduliert" or "Deaktiviert")
        or has_modulation(tr,fx,t.p) and "Vorhandene Modulation" or "Frei"
      s.info=string.format("%s · %.1f %% (%s) · %g–%g · %s · %s",
        t.format or "",100*actual,value or "",
        t.minimum,t.maximum,flags,use)
    end
    R.ImGui_TextWrapped(ctx,s.info)
    return actual,s.info_link
  end
  local function bounds(base,below,above)
    return math.max(0,base-below),math.min(1,base+above)
  end
  local function range_graph(actual,link)
    local low,high=bounds(s.absolute,s.low,s.high)
    local status="Modulationsbereich"
    if link then
      local applied_low,applied_high=bounds(link.base,link.low,link.high)
      if math.abs(low-applied_low)>.00001 or math.abs(high-applied_high)>.00001 then
        status="Vorschau · Änderungen übernehmen"
      end
    end
    R.ImGui_TextWrapped(ctx,string.format("%s · %.1f–%.1f %%",status,100*low,100*high))

    local width=math.max(1,select(1,R.ImGui_GetContentRegionAvail(ctx)))
    local x,y=R.ImGui_GetCursorScreenPos(ctx)
    local height=R.ImGui_GetFrameHeight(ctx)
    local inset=math.min(height*.32,width*.25)
    local left,right=x+inset,x+width-inset
    local center=y+height*.48
    local rail=height*.19
    local function pos(value) return left+(right-left)*value end
    local dl=R.ImGui_GetWindowDrawList(ctx)
    R.ImGui_DrawList_AddRectFilled(dl,left,center-rail,right,center+rail,0xC5CEDAFF,rail)
    if high>low then
      R.ImGui_DrawList_AddRectFilled(dl,pos(low),center-rail,pos(high),center+rail,0x3174BAFF,rail)
    end
    local base_x=pos(s.absolute)
    R.ImGui_DrawList_AddLine(dl,base_x,y+height*.10,base_x,y+height*.78,0x132A48FF,2)
    if actual and actual==actual then
      local actual_x=pos(math.max(0,math.min(1,actual)))
      R.ImGui_DrawList_AddCircleFilled(dl,actual_x,y+height*.84,height*.16,0xBD4B12FF)
    end
    R.ImGui_Dummy(ctx,width,height*1.04)
    R.ImGui_TextWrapped(ctx,"Skala 0–100 % · Strich: Grundwert · Punkt: aktueller Pluginwert")
  end
  local function range_slider(label,id,value)
    R.ImGui_Text(ctx,label)
    R.ImGui_SetNextItemWidth(ctx,-1)
    local changed,percent=R.ImGui_SliderDouble(ctx,"##"..id,value*100,0,100,"%.1f %%")
    return changed,math.max(0,math.min(100,percent))/100
  end
  local function draw_range()
    local actual,link=selected_info()
    range_graph(actual,link)
    local low=bounds(s.absolute,s.low,s.high)
    local changed,value=range_slider("Untergrenze","range_low",low)
    if changed then s.low=math.max(0,s.absolute-value) end
    changed,value=range_slider("Grundwert","range_base",s.absolute)
    if changed then
      attempt(function()
        local below,above=s.low,s.high
        set_absolute(value)
        s.low,s.high=below,above
      end)
    end
    local _,high=bounds(s.absolute,s.low,s.high)
    changed,value=range_slider("Obergrenze","range_high",high)
    if changed then s.high=math.max(0,value-s.absolute) end
  end
  function s.draw()
    attempt(refresh_current_track)
    R.ImGui_TextWrapped(ctx,"Echtzeit: MIDI auf der gewählten Spur steuert Pluginparameter ohne Automationskurven.")
    if R.ImGui_Button(ctx,"Spur erneut einlesen##live") then attempt(function() refresh();if s.targets[s.target] then select_target(s.target) end end) end
    if R.ImGui_Button(ctx,"Zuletzt bewegten Regler lernen") then attempt(function() learn();select_target(s.target) end) end
    R.ImGui_TextWrapped(ctx,"Regler im Plugin bewegen, danach hier lernen. Manuelle Auswahl bleibt möglich.")
    if R.ImGui_BeginCombo(ctx,"Quelle##live",names[s.source]) then
      for i,n in ipairs(names) do if R.ImGui_Selectable(ctx,n,i==s.source) then s.source=i;sort_targets();s.matrix_state=nil end end
      R.ImGui_EndCombo(ctx)
    end
    local changed
    changed,s.all=R.ImGui_Checkbox(ctx,"Alle Parameter anzeigen",s.all)
    changed,s.filter=R.ImGui_InputText(ctx,"Ziel suchen##live",s.filter)
    if R.ImGui_BeginCombo(ctx,"Ziel##live",s.targets[s.target] and s.targets[s.target].label or "Auswählen") then
      for i,t in ipairs(s.targets) do
        if (s.all or t.score>0) and t.label:lower():find(s.filter:lower(),1,true) then
          if R.ImGui_Selectable(ctx,(t.category and ("["..t.category.."] ") or "")..t.label.."##live"..i,s.target==i) then attempt(function() select_target(i) end) end
        end
      end
      R.ImGui_EndCombo(ctx)
    end
    if s.targets[s.target] then
      attempt(draw_range)
      if R.ImGui_Button(ctx,"Aktuellen Zielwert als Grundwert übernehmen") then
        attempt(function()
          local tr,_,t,fx=selected()
          local below,above=s.low,s.high
          set_absolute(R.TrackFX_GetParamNormalized(tr,fx,t.p))
          s.low,s.high=below,above
        end)
      end
    end
    changed,s.reverse=R.ImGui_Checkbox(ctx,"Richtung umkehren",s.reverse)
    if R.ImGui_Button(ctx,"Modulation auf null setzen") then attempt(zero) end
    changed,s.sensitivity=R.ImGui_SliderDouble(ctx,"Empfindlichkeit##live",s.sensitivity,.1,8,"%.2fx")
    changed,s.attack=R.ImGui_SliderDouble(ctx,"Attack (ms)##live",s.attack,0,2000)
    changed,s.release=R.ImGui_SliderDouble(ctx,"Release (ms)##live",s.release,0,5000)
    R.ImGui_TextWrapped(ctx,"Empfehlungen anhand der Parameternamen, unabhängig vom Plugin. Klangwirkung hängt vom Preset und Signalweg ab. Intervall: Oktave = 100 %, Akkorddichte: drei Töne = 100 %.")
    if R.ImGui_Button(ctx,"Echtzeitverknüpfung erstellen") then attempt(link) end
    if R.ImGui_Button(ctx,"Änderungen übernehmen") then attempt(update_link) end
    R.ImGui_SameLine(ctx)
    if R.ImGui_Button(ctx,"Einstellungen laden") then attempt(load_settings) end
    R.ImGui_Separator(ctx)
    R.ImGui_TextWrapped(ctx,"Aktive und deaktivierte Verknüpfungen dieser Spur")
    for _,m in ipairs(gui_matrix()) do
      R.ImGui_TextWrapped(ctx,names[m.source].." → "..m.label..(m.active and " (aktiv)" or " (aus)")..string.format(" | Ziel: %.1f %%",100*m.actual)..(m.formatted and " ("..m.formatted..")" or "")..(m.bounded and string.format(" | Ausgang: %.1f %%",100*m.raw) or " | Altverbindung"))
      if R.ImGui_Button(ctx,"Bearbeiten##matrix"..m.index) then s.target=m.index;attempt(load_settings) end
      R.ImGui_SameLine(ctx)
      if R.ImGui_Button(ctx,(m.active and "Deaktivieren" or "Aktivieren").."##matrix"..m.index) then s.target=m.index;attempt(toggle) end
      R.ImGui_SameLine(ctx)
      if R.ImGui_Button(ctx,"Verknüpfung entfernen##matrix"..m.index) then s.target=m.index;attempt(remove) end
    end
    R.ImGui_TextWrapped(ctx,s.status)
  end
  return s
end)()
local realtime_mode=true
local function draw()
    if R.ImGui_Button(ctx,"Echtzeitmodulation") then realtime_mode=true end
    R.ImGui_SameLine(ctx)
    if R.ImGui_Button(ctx,"Automationsgenerator") then realtime_mode=false end
    R.ImGui_Separator(ctx)
    if realtime_mode then live.draw();return end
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
return {draw=draw,live=live}
end)()
