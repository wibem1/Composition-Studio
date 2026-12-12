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


-- Realtime candidate 0.9.1-dev; no automation envelopes are written.
local live=(function()
  local s={source=2,target=1,depth=.65,attack=10,release=100,targets={},all=true,filter="",range=true,low=0,high=.25,absolute=.5,reverse=false,sensitivity=1,status="Eine Instrumentenspur auswählen."}
  local filename="CompositionStudio_EventRealtime_091.jsfx"
  local fxname="JS:"..filename
  local code=[====[desc:Composition Studio - Event Modulation Realtime 0.9.1-dev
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
slider14:0<0,1,0.0001>Range start
slider15:1<0,1,0.0001>Range end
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
  held=0; last_pitch=-1; prev_valid=0;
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
// Block-rate source outputs, intentionally not per-voice or sample-accurate.
function smooth(current,target) local(ms,a) (
  ms=target>current ? slider9 : slider10;
  a=ms<=0 ? 1 : 1-exp(-samplesblock/(srate*ms*0.001));
  current+(target-current)*a;
);
slider1=smooth(slider1,min(1,tp*slider13));
slider2=smooth(slider2,min(1,tv*slider13));
slider3=smooth(slider3,min(1,ti*slider13));
slider4=smooth(slider4,min(1,tr*slider13));
slider5=smooth(slider5,min(1,tc*slider13));
slider6=smooth(slider6,min(1,tl*slider13));
slider7=smooth(slider7,min(1,tn*slider13));
slider8=smooth(slider8,min(1,tg*slider13));
raw=slider16==1 ? slider1 : slider16==2 ? slider2 : slider16==3 ? slider3 : slider16==4 ? slider4 : slider16==5 ? slider5 : slider16==6 ? slider6 : slider16==7 ? slider7 : slider8;
raw=max(0,min(1,raw));
// No held notes: return to the explicitly selected base. Gate is smoothed.
weight=slider19*(held>0);
delta=(slider20 ? -1 : 1)*(raw*(slider15+slider14)-slider14);
slider17=max(max(0,slider18-slider14),min(min(1,slider18+slider15),slider18+weight*delta));
slider19==0 || (slider14==0 && slider15==0) ? slider17=slider18;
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
  local function refresh()
    s.project=R.EnumProjects(-1,"")
    s.track=R.GetSelectedTrack(s.project,0)
    s.targets={};s.target=1
    assert(R.CountSelectedTracks(s.project)==1,"Genau eine Instrumentenspur auswählen.")
    assert(s.track,"Instrumentenspur auswählen.")
    for i=0,R.TrackFX_GetCount(s.track)-1 do
      local _,name=R.TrackFX_GetFXName(s.track,i,"")
      local _,original=R.TrackFX_GetNamedConfigParm(s.track,i,"original_name")
      original=original or ""
      if not name:find("Event Modulation Realtime",1,true) and not original:find("CompositionStudio_EventRealtime_",1,true) then
        for p=0,R.TrackFX_GetNumParams(s.track,i)-1 do
          local _,pn=R.TrackFX_GetParamName(s.track,i,p,"")
          local category,score=classify(name,pn)
          local _,ident=R.TrackFX_GetParamIdent(s.track,i,p,"")
          s.targets[#s.targets+1]={guid=R.TrackFX_GetFXGUID(s.track,i),p=p,pn=pn,ident=ident,label=name.." / "..pn.." [#"..p.."]",category=category,score=score}
        end
      end
    end
    table.sort(s.targets,function(a,b) if a.score~=b.score then return a.score>b.score end return a.label<b.label end)
    local count=0;for _,t in ipairs(s.targets) do if t.score>0 then count=count+1 end end
    s.all=true
    s.filter=""
    s.status=count.." klangrelevante Empfehlungen / "..#s.targets.." Parameter. Empfehlungen sind presetabhängig."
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
    local _,pn=R.TrackFX_GetParamName(tr,fx,t.p,"")
    assert(pn==t.pn,"Parameter geändert.")
    if t.ident and t.ident~="" then local ok,id=R.TrackFX_GetParamIdent(tr,fx,t.p,"");assert(ok and id==t.ident,"Parameter-ID geändert. Spur neu einlesen.") end
    return tr,P,t,fx
  end
  local function owned(tr,fx,p)
    local prefix="param."..p.."."
    local function get(k)
      local ok,v=R.TrackFX_GetNamedConfigParm(tr,fx,prefix..k)
      return ok and tonumber(v) or nil
    end
    local src=get("plink.effect")
    local output=get("plink.param")
    if not src or src<0 or src>=fx or not output or output<0 or (output>7 and output~=16) then return end
    local _,original=R.TrackFX_GetNamedConfigParm(tr,src,"original_name")
    local _,name=R.TrackFX_GetFXName(tr,src,"")
    -- Recognize both shipped source generations, including older project links.
    if not ((original or ""):find("CompositionStudio_EventRealtime_",1,true) or (name or ""):find("Composition Studio - Event Modulation Realtime",1,true)) then return end
    -- Do not adopt disabled foreign links or links with other modulation active.
    if get("lfo.active")~=0 or get("acs.active")~=0 or R.GetFXEnvelope(tr,fx,p,false) then return end
    local active=get("plink.active")
    if active~=0 and active~=1 then return end
    local bounded=output==16
    if bounded then
      local _,pn=R.TrackFX_GetParamName(tr,src,16,"")
      if pn~="Bounded output" then return end
      local _,absoluteName=R.TrackFX_GetParamName(tr,src,17,"")
      if absoluteName=="Absolute base" then
        local absolute=R.TrackFX_GetParam(tr,src,17)
        local lo=R.TrackFX_GetParam(tr,src,13)
        local hi=R.TrackFX_GetParam(tr,src,14)
        return {src=src,source=math.floor(R.TrackFX_GetParam(tr,src,15)+.5),active=active==1 and R.TrackFX_GetParam(tr,src,18)>.5,scale=lo+hi,base=absolute,low=lo,high=hi,reverse=R.TrackFX_GetParam(tr,src,19)>.5,absolute=true,bounded=true,raw=R.TrackFX_GetParamNormalized(tr,src,16)}
      end
      local start=R.TrackFX_GetParam(tr,src,13)
      local finish=R.TrackFX_GetParam(tr,src,14)
      return {src=src,source=math.floor(R.TrackFX_GetParam(tr,src,15)+.5),active=active==1,scale=finish-start,base=start,offset=0,bounded=true,raw=R.TrackFX_GetParamNormalized(tr,src,16)}
    end
    return {src=src,source=output+1,active=active==1,scale=get("plink.scale"),base=get("mod.baseline"),offset=get("plink.offset"),bounded=false}
  end
  local function matrix()
    local out={}
    if not s.track or s.project~=R.EnumProjects(-1,"") or not R.ValidatePtr2(s.project,s.track,"MediaTrack*") then return out end
    for i,t in ipairs(s.targets) do
      local ok,fx=pcall(locate,s.track,t.guid)
      if ok then
        local _,pn=R.TrackFX_GetParamName(s.track,fx,t.p,"")
        local m=pn==t.pn and owned(s.track,fx,t.p)
        if m then m.index=i;m.label=t.label;m.actual=R.TrackFX_GetParamNormalized(s.track,fx,t.p);local _,formatted=R.TrackFX_GetFormattedParamValue(s.track,fx,t.p,"");m.formatted=formatted;out[#out+1]=m end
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
  local function writable(P,tr)
    assert(R.GetPlayState()==0,"Wiedergabe stoppen.")
    local global=R.GetGlobalAutomationOverride()
    local mode=R.GetTrackAutomationMode(tr)
    assert((global==-1 or global==0 or global==1) and (mode==0 or mode==1),"Automation-Schreibmodus geschützt.")
  end
  local function toggle()
    local tr,P,t,fx=selected()
    writable(P,tr)
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    
    transaction(P,"Event Modulation A/B",function()
      local prefix="param."..t.p.."."
      if m.active then
        assert(R.TrackFX_SetNamedConfigParm(tr,fx,prefix.."plink.active","0"))
        assert(R.TrackFX_SetNamedConfigParm(tr,fx,prefix.."mod.active","0"))
        if m.absolute then assert(R.TrackFX_SetParam(tr,m.src,18,0)) end
        assert(R.TrackFX_SetParamNormalized(tr,fx,t.p,m.base))
      else
        if m.absolute then assert(R.TrackFX_SetParam(tr,m.src,18,1)) end
        assert(R.TrackFX_SetNamedConfigParm(tr,fx,prefix.."mod.active","1"))
        assert(R.TrackFX_SetNamedConfigParm(tr,fx,prefix.."plink.active","1"))
      end
    end)
    s.status=m.active and "Modulation deaktiviert; Grundwert bleibt erhalten." or "Modulation aktiviert."
  end
  local function parameters(tr,fx,t,m)
    local base=s.absolute
    assert(type(base)=="number" and base>=0 and base<=1,"Ungültiger Absolutwert.")
    assert(s.low>=0 and s.low<=1 and s.high>=0 and s.high<=1,"Ungültige Modulationsanteile.")
    return base,s.low,s.high
  end
  local function configure(tr,fx,t,src,base,lo,hi,active)
    assert(R.TrackFX_SetParam(tr,src,8,s.attack))
    assert(R.TrackFX_SetParam(tr,src,9,s.release))
    assert(R.TrackFX_SetParam(tr,src,10,3))
    assert(R.TrackFX_SetParam(tr,src,12,s.sensitivity))
    assert(R.TrackFX_SetParam(tr,src,13,lo))
    assert(R.TrackFX_SetParam(tr,src,14,hi))
    assert(R.TrackFX_SetParam(tr,src,15,s.source))
    assert(R.TrackFX_SetParam(tr,src,17,base))
    assert(R.TrackFX_SetParam(tr,src,18,active and 1 or 0))
    assert(R.TrackFX_SetParam(tr,src,19,s.reverse and 1 or 0))
    assert(R.TrackFX_SetParam(tr,src,16,base))
    local prefix="param."..t.p.."."
    local function set(k,v) assert(R.TrackFX_SetNamedConfigParm(tr,fx,prefix..k,tostring(v)),"Parameterlink: "..k) end
    set("plink.effect",src);set("plink.param",16)
    set("plink.scale",1);set("plink.offset",0);set("mod.baseline",0)
    set("mod.active",0);set("plink.active",0)
    assert(R.TrackFX_SetParamNormalized(tr,fx,t.p,base),"Grundwert konnte nicht gesetzt werden.")
    assert(math.abs(R.TrackFX_GetParamNormalized(tr,fx,t.p)-base)<.002,"Grundwert-Rücklesung abweichend.")
    set("mod.active",active and 1 or 0);set("plink.active",active and 1 or 0)
    local m=assert(owned(tr,fx,t.p),"Verknüpfung nicht lesbar.")
    assert(m.absolute and m.src==src and m.source==s.source and m.active==active and math.abs(m.low-lo)<.0002 and math.abs(m.high-hi)<.0002 and math.abs(m.base-base)<.0002,"Parameterlink stimmt nicht.")
  end
  local function add_source(tr)
    install()
    local src=R.TrackFX_AddByName(tr,fxname,false,-1000)
    assert(src>=0 and R.TrackFX_GetNumParams(tr,src)>=20,"JSFX konnte nicht geladen werden.")
    return src
  end
  local function link()
    local tr,P,t,fx=selected()
    H.check(P,tr,fx,t.p)
    local base,lo,hi=parameters(tr,fx,t)
    transaction(P,"Event Modulation Realtime 0.9.1-dev",function()
      local src=add_source(tr)
      fx=locate(tr,t.guid)
      assert(src<fx,"Echtzeitmodulator muss vor dem Ziel stehen.")
      configure(tr,fx,t,src,base,lo,hi,true)
    end)
    s.status="Verknüpfung eingerichtet. Keine Automationskurve."
  end
  local function load_settings()
    local tr,P,t,fx=selected()
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    s.source=m.source;s.absolute=math.max(0,math.min(1,m.base))
    s.low=m.absolute and m.low or math.max(0,-m.scale)
    s.high=m.absolute and m.high or math.max(0,m.scale)
    s.reverse=m.absolute and m.reverse or false;s.range=true
    s.attack=R.TrackFX_GetParam(tr,m.src,8)
    s.release=R.TrackFX_GetParam(tr,m.src,9)
    local _,pn=R.TrackFX_GetParamName(tr,m.src,12,"")
    s.sensitivity=pn=="Sensitivity" and R.TrackFX_GetParam(tr,m.src,12) or 1
    s.status="Verknüpfung geladen. Einstellungen ändern und übernehmen."
  end
  local function update_link()
    local tr,P,t,fx=selected()
    writable(P,tr)
    local m=assert(owned(tr,fx,t.p),"Keine eigene Verknüpfung.")
    local base,lo,hi=parameters(tr,fx,t,m)
    transaction(P,"Event Modulation Einstellungen",function()
      local src=m.src
      local _,pn=R.TrackFX_GetParamName(tr,src,17,"")
      -- Legacy source instances can be shared. Never modify them in place.
      if pn~="Absolute base" then src=add_source(tr);fx=locate(tr,t.guid) end
      assert(src<fx,"Echtzeitmodulator muss vor dem Ziel stehen.")
      configure(tr,fx,t,src,base,lo,hi,m.active)
    end)
    s.status="Einstellungen übernommen."
  end
  s.load_settings=load_settings
  s.update_link=update_link
  s.refresh=refresh
  s.link=link
  s.learn=learn
  s.matrix=matrix
  s.toggle=toggle
  local function attempt(f) local ok,e=pcall(f);if not ok then s.status=tostring(e) end end
  function s.draw()
    R.ImGui_TextWrapped(ctx,"Echtzeit: MIDI auf der gewählten Spur steuert Pluginparameter ohne Automationskurven.")
    if R.ImGui_Button(ctx,"Instrumentenspur einlesen##live") then attempt(refresh) end
    if R.ImGui_Button(ctx,"Zuletzt bewegten Regler lernen") then attempt(learn) end
    R.ImGui_TextWrapped(ctx,"Regler im Plugin bewegen, danach hier lernen. Manuelle Auswahl bleibt möglich.")
    if R.ImGui_BeginCombo(ctx,"Quelle##live",names[s.source]) then
      for i,n in ipairs(names) do if R.ImGui_Selectable(ctx,n,i==s.source) then s.source=i end end
      R.ImGui_EndCombo(ctx)
    end
    local changed
    changed,s.all=R.ImGui_Checkbox(ctx,"Alle Parameter anzeigen",s.all)
    changed,s.filter=R.ImGui_InputText(ctx,"Ziel suchen##live",s.filter)
    if R.ImGui_BeginCombo(ctx,"Ziel##live",s.targets[s.target] and s.targets[s.target].label or "Auswählen") then
      for i,t in ipairs(s.targets) do
        if (s.all or t.score>0) and t.label:lower():find(s.filter:lower(),1,true) then
          if R.ImGui_Selectable(ctx,(t.category and ("["..t.category.."] ") or "")..t.label.."##live"..i,s.target==i) then s.target=i end
        end
      end
      R.ImGui_EndCombo(ctx)
    end
    changed,s.absolute=R.ImGui_SliderDouble(ctx,"Absolutwert (Grundstellung)##live",s.absolute,0,1,"%.3f")
    if R.ImGui_Button(ctx,"Aktuellen Zielwert als Grundwert übernehmen") then
      attempt(function() local tr,P,t,fx=selected();s.absolute=R.TrackFX_GetParamNormalized(tr,fx,t.p) end)
    end
    changed,s.low=R.ImGui_SliderDouble(ctx,"Modulation nach unten##live",s.low,0,1,"%.3f")
    changed,s.high=R.ImGui_SliderDouble(ctx,"Modulation nach oben##live",s.high,0,1,"%.3f")
    changed,s.reverse=R.ImGui_Checkbox(ctx,"Richtung umkehren",s.reverse)
    if R.ImGui_Button(ctx,"Modulation auf null setzen") then s.low=0;s.high=0 end
    R.ImGui_TextWrapped(ctx,string.format("Zielbereich: %.1f bis %.1f %%",100*math.max(0,s.absolute-s.low),100*math.min(1,s.absolute+s.high)))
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
    for _,m in ipairs(matrix()) do
      R.ImGui_TextWrapped(ctx,names[m.source].." → "..m.label..(m.active and " (aktiv)" or " (aus)")..string.format(" | Ziel: %.1f %%",100*m.actual)..(m.formatted and " ("..m.formatted..")" or "")..(m.bounded and string.format(" | Ausgang: %.1f %%",100*m.raw) or " | Altverbindung"))
      if R.ImGui_Button(ctx,"Bearbeiten##matrix"..m.index) then s.target=m.index;attempt(load_settings) end
      R.ImGui_SameLine(ctx)
      if R.ImGui_Button(ctx,(m.active and "Deaktivieren" or "Aktivieren").."##matrix"..m.index) then s.target=m.index;attempt(toggle) end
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
