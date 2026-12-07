local M=dofile("src/music/vocal_core.lua").vocal_core
local notes={}
for i=1,8 do notes[i]={start=i-1,stop=i-0.1,pitch=60+i} end
local syllables={"Mor","gen","licht","wir","gehn"}
local anchors={{first_note=1,last_note=4,first_syllable=1,last_syllable=3},{first_note=6,last_note=8,first_syllable=4,last_syllable=5}}
local function s(i)return {kind="syllable",syllable=i}end
local function m(i)return {kind="melisma",syllable=i}end
local function fixture()return {{s(1),s(2),s(3),m(3)},{[6]=s(4),[7]=s(5),[8]=m(5)}}end
local function check(name,expected,fn)assert(fn()==expected,name);print(name.." PASS")end
check("valid with instrumental gap",true,function()return M.validate(notes,syllables,anchors,fixture())end)
check("missing syllable",false,function()local c=fixture();c[1][3]=m(2);c[1][4]=m(2);return M.validate(notes,syllables,anchors,c)end)
check("shifted next phrase",false,function()local c=fixture();c[2][6]=s(3);return M.validate(notes,syllables,anchors,c)end)
check("orphan melisma",false,function()local c=fixture();c[1][1]=m(1);return M.validate(notes,syllables,anchors,c)end)
check("outside anchor",false,function()local c=fixture();c[1][5]=s(4);return M.validate(notes,syllables,anchors,c)end)
check("overlapping melody",false,function()local old=notes[2].start;notes[2].start=0.5;local ok=M.validate(notes,syllables,anchors,fixture());notes[2].start=old;return ok end)
check("local correction preserves neighbour",true,function()local c=fixture();local p=M.replace_phrase(notes,syllables,anchors,c,1,{s(1),m(1),s(2),s(3)});return p~=nil and p[2]==c[2] and c[1][2].syllable==2 end)
check("invalid local correction rejected",true,function()local c=fixture();local p=M.replace_phrase(notes,syllables,anchors,c,1,{s(1),s(2),m(2),m(2)});return p==nil and c[2][6].syllable==4 end)

local P=dofile("src/music/vocal_phrases.lua").vocal_phrases
local melody={{start=3.5,stop=4,pitch=60,bar=1,beat=4.5},{start=4,stop=6,pitch=62,bar=2,beat=1},{start=7,stop=8,pitch=64,bar=2,beat=4}}
check("pickup and crossing preserved",true,function()local a=P.analyze(melody);return a.notes[1].start==3.5 and a.boundaries[1].before_note==2 and a.boundaries[1].score==0.25 end)
check("rest and long note boundary",true,function()local a=P.analyze(melody);return a.boundaries[2].before_note==3 and a.boundaries[2].score==3 end)
check("invalid pitch",true,function()return P.analyze({{start=0,stop=1,pitch=128}})==nil end)
check("empty melody",true,function()return P.analyze({})==nil end)

local A=dofile("src/music/vocal_protocol.lua").vocal_protocol
local text={}
for i,v in ipairs(syllables) do text[i]={text=v,line=i<=3 and 1 or 2} end
local req=assert(A.request(P,notes,text))
local function response()
 return {schema="vocal-anchors-1",phrases={{first_note=1,last_note=4,first_syllable=1,last_syllable=3,reason="first line",uncertain=false},{first_note=6,last_note=8,first_syllable=4,last_syllable=5,reason="second line",uncertain=true}},instrumental_notes={5}}
end
check("anchor acceptance",true,function()return A.anchors(req,response())~=nil end)
check("unclassified note rejected",true,function()local r=response();r.instrumental_notes={};return A.anchors(req,r)==nil end)
check("instrumental overlap rejected",true,function()local r=response();r.instrumental_notes={4,5};return A.anchors(req,r)==nil end)
check("anchor confirmation required",true,function()return A.assignment_request(req,assert(A.anchors(req,response())),false)==nil end)
local ar=assert(A.assignment_request(req,assert(A.anchors(req,response())),true))
local function assignments()
 local rows={}
 for p,entries in ipairs(fixture()) do
  local a={}
  for n,v in pairs(entries) do a[#a+1]={note=n,kind=v.kind,syllable=v.syllable} end
  rows[p]={assignments=a,uncertain=p==2,reason="test"}
 end
 return {schema="vocal-assignments-1",phrases=rows}
end
check("assignment acceptance",true,function()local v=A.assignments(M,ar,assignments());return v~=nil and v.review[2].uncertain end)
check("duplicate note rejected",true,function()local v=assignments();local a=v.phrases[1].assignments;a[#a+1]=a[1];return A.assignments(M,ar,v)==nil end)
check("shift across confirmed anchor rejected",true,function()local v=assignments();for _,a in ipairs(v.phrases[2].assignments) do if a.note==6 then a.syllable=3 end end;return A.assignments(M,ar,v)==nil end)
local repair=assert(A.repair_request(ar,{{phrase=1,message="invalid assignment kind at note 4"},{phrase=2,message="wrong syllable sequence at note 7"}}))
check("assignment repair keeps source and anchors immutable",true,function()
 return repair.schema==ar.schema and repair.notes==ar.notes and repair.syllables==ar.syllables
  and repair.anchors==ar.anchors and #repair.validation_errors==2
  and repair.instruction:find("one allowed repair attempt",1,true)~=nil
  and repair.validation_errors[2].message=="wrong syllable sequence at note 7"
end)
check("assignment repair accepts a global diagnostic",true,function()
 local r=A.repair_request(ar,"invalid assignment response")
 return r~=nil and r.validation_errors[1].phrase==0
end)

local VP=dofile("src/music/vocal_performance.lua").vocal_performance
local L=dofile("src/music/vocal_lyrics.lua").vocal_lyrics
local lr=assert(L.request("Morgenlicht,\r\nwir gehn","de"))
local function lyric_response()
 return {schema="vocal-lyrics-1",words={{id=1,uncertain=false,syllables={{text="Mor",stress="primary"},{text="gen",stress="unstressed"},{text="licht,",stress="secondary"}}},{id=2,uncertain=false,syllables={{text="wir",stress="unknown"}}},{id=3,uncertain=true,syllables={{text="gehn",stress="primary"}}}}}
end
check("lyrics preserve text and line anchors",true,function()local a=L.accept(lr,lyric_response());return a~=nil and #a.syllables==5 and a.syllables[4].line==2 and a.review[1]==3 end)
check("lyric rewrite rejected",true,function()local a=lyric_response();a.words[3].syllables[1].text="gehen";return L.accept(lr,a)==nil end)
check("lyric omitted word rejected",true,function()local a=lyric_response();table.remove(a.words,2);return L.accept(lr,a)==nil end)
check("lyric invalid stress rejected",true,function()local a=lyric_response();a.words[1].syllables[1].stress="loud";return L.accept(lr,a)==nil end)
check("lyric unicode retained",true,function()local a=L.request("Über","de");return a.words[1].text=="Über" end)
check("prepared lyrics feed anchor request",true,function()local a=assert(L.accept(lr,lyric_response()));return A.request(P,notes,a.syllables)~=nil end)

local R=dofile("src/music/vocal_runner.lua").vocal_runner
local V=dofile("experiments/vocal-alignment/voice_separation.lua")
local E=dofile("experiments/vocal-alignment/midi_export.lua")
local stages={}
local function mock_provider(q)
 stages[#stages+1]=q.schema
 if q.schema=="vocal-lyrics-1" then
  assert(q.original=="Morgenlicht,\nwir gehn" and not q.anchors)
  return lyric_response()
 end
 if q.schema=="vocal-anchors-1" then
  assert(#q.notes==8 and not q.anchors)
  return response()
 end
 assert(q.schema=="vocal-assignments-1" and #q.anchors==2)
 return assignments()
end
local prepared=assert(R.prepare(L,P,A,mock_provider,notes,"Morgenlicht,\nwir gehn","de"))
assert(R.finish(A,M,mock_provider,prepared,false)==nil and #stages==2)
assert(R.finish(A,M,mock_provider,prepared,true).review[2].uncertain and #stages==3)
print("staged provider transport and confirmation (mock) PASS")

local poly={{start=0,stop=1,pitch=72},{start=0,stop=1,pitch=60},
 {start=0,stop=1,pitch=60},{start=1,stop=2,pitch=74},{start=1,stop=2,pitch=62}}
local split=assert(V.split_with_unisons(poly,2))
assert(table.concat(split.voices[1],",")=="1,4")
assert(table.concat(split.voices[2],",")=="2,5")
assert(split.excess_unisons[1].index==3 and split.excess_unisons[1].matching_index==2)
print("voice partition preserves excess unison identity PASS")

local a={name="Sopran",notes={},syllables={{text="Mor",word=1},{text="gen",word=1},{text="licht,",word=1},{text="wir",word=2},{text="gehn",word=3}},anchors=anchors,candidate=fixture()}
for i,n in ipairs(notes) do
 a.notes[i]={start=math.floor(n.start*480)+240,stop=math.floor(n.stop*480)+240,
  pitch=n.pitch,velocity=73,channel=2}
end
assert(E.performance_stop(a.notes[1],a.notes[2],s(1),s(2),a.syllables,480,true)==a.notes[2].start-8)
assert(E.performance_stop(a.notes[3],a.notes[4],s(3),m(3),a.syllables,480,true)==a.notes[4].start-8)
assert(E.performance_stop(a.notes[4],a.notes[5],m(3),s(4),a.syllables,480,true)==a.notes[4].stop)
assert(E.performance_stop(a.notes[6],a.notes[7],s(4),s(5),a.syllables,480,true)==a.notes[6].stop)
assert(E.performance_stop(a.notes[4],a.notes[5],m(3),s(4),a.syllables,480,false)==a.notes[4].stop)
assert(a.notes[1].stop==672 and a.notes[3].stop==1632)
print("phrase-aware same-word and melisma articulation; phrase breaks and REAPER source data preserved PASS")
local b={name="Alt",notes=a.notes,syllables={{text="Ah"}},anchors={
 {first_note=1,last_note=2,first_syllable=1,last_syllable=1}},candidate={{s(1),m(1)}}}
local timing={{tick=0,tempo=600000,numerator=3,denominator_power=2}}
local before=assert(E.encode(M,480,timing,{a,b}))
local corrected=assert(M.replace_phrase(a.notes,a.syllables,a.anchors,a.candidate,1,{s(1),m(1),s(2),s(3)}))
a.candidate=corrected
local after=assert(E.encode(M,480,timing,{a,b}))
local format,nTracks,ppq=string.unpack(">I2I2I2",after,9)
assert(format==1 and nTracks==3 and ppq==480)
local function read_track(file,pos)
 assert(file:sub(pos,pos+3)=="MTrk")
 local len,data=string.unpack(">I4",file,pos+4)
 return file:sub(data,data+len-1),data+len
end
local _,start=read_track(before,15)
local original,other=read_track(before,start)
local edited,nextTrack=read_track(after,start)
assert(read_track(before,other)==read_track(after,nextTrack))
assert(original~=edited)
assert(edited:find(string.char(0x81,0x70,255,5,12).."Morgenlicht,",1,true))
assert(edited:find(string.char(0x92,61,73),1,true))
assert(edited:find(string.char(255,5,1).."+",1,true))
assert(edited:find(string.char(255,5,3).."wir",1,true))
assert(not edited:find(string.char(0x92,65,73),1,true))
assert(E.encode(M,480,{}, {a})==nil)
print("SMF export: pickup, lyric events, instrumental gap and independent voice correction PASS")

local first=assert(R.begin(L,notes,"Morgenlicht,\nwir gehn","de"))
local second=assert(R.begin(L,melody,"Ah","de"))
local firstAnchors=assert(R.accept_lyrics(L,P,A,first,lyric_response()))
local secondResponse={schema="vocal-lyrics-1",words={{id=1,uncertain=false,syllables={
 {text="Ah",stress="primary"}}}}}
local secondAnchors=assert(R.accept_lyrics(L,P,A,second,secondResponse))
assert(#firstAnchors.request.notes==8 and #secondAnchors.request.notes==3)
assert(R.accept_lyrics(L,P,A,second,lyric_response())==nil)
assert(R.accept_anchors(A,secondAnchors,response())==nil)
assert(R.accept_anchors(A,firstAnchors,response()).anchors[2].first_note==6)
assert(first.request.original=="Morgenlicht,\nwir gehn" and second.request.original=="Ah")
print("independent asynchronous request state per voice PASS")

local queued, reports, resets, launches = nil, {}, 0, 0
local env=setmetatable({
 vocal_core=M,vocal_lyrics=L,vocal_phrases=P,vocal_protocol=A,vocal_runner=R,
 json_escape=function(s)return (s:gsub('[%c"\\]',function(v)return string.format("\\u%04x",v:byte()) end)) end,
 get_key=function()return "mock" end,
 decode_engine_json=function(value)
  if value=="lyrics" then return lyric_response() end
  if value=="anchors" then return response() end
  if value=="assignments" then return assignments() end
  if value=="bad-assignments" then
   local bad=assignments()
   bad.phrases[1].assignments[4].kind="continuation"
   bad.phrases[2].assignments[2].syllable=3
   return bad
  end
  error("invalid JSON")
 end,
 costs={begin=function()resets=resets+1 end},
 launch=function(stage,prompt,key,data)
  assert(key=="mock" and prompt:find('"schema"',1,true))
  launches=launches+1
  queued={stage=stage,prompt=prompt,data=data}
  return true
 end
},{__index=_G})
local file=assert(io.open("src/workflow/vocal_alignment.lua","r"))
local code=file:read("*a")
file:close()
local flow=assert(load(code.."\nreturn vocal_alignment","vocal_alignment","t",env))()
local function report(result,err) reports[#reports+1]={result=result,err=err} end
assert(flow.start(notes,"Morgenlicht,\nwir gehn","de",report))
assert(env.busy and resets==1 and queued.stage=="vocal_lyrics")
assert(flow.start(notes,"Ah","de",report)==nil)
flow.result(queued.stage,"lyrics",queued.data,nil,"mock")
assert(queued.stage=="vocal_anchors" and env.busy and #reports==0)
flow.result(queued.stage,"anchors",queued.data,nil,"mock")
assert(not env.busy and queued.stage=="vocal_anchors" and #reports==1)
assert(flow.confirm(reports[1].result,report))
assert(env.busy and queued.stage=="vocal_assignments")
flow.result(queued.stage,"assignments",queued.data,nil,"mock")
assert(not env.busy and reports[2].result.candidate[2][6].syllable==4 and resets==1)
assert(flow.confirm(reports[1].result,report))
local beforeRepair=launches
flow.result(queued.stage,"bad-assignments",queued.data,nil,"mock")
assert(env.busy and queued.stage=="vocal_assignments" and queued.data.pending.repair_attempt==1)
assert(launches==beforeRepair+1 and queued.prompt:find("invalid assignment kind at note 4",1,true))
assert(queued.prompt:find("wrong syllable sequence at note 7",1,true))
flow.result(queued.stage,"assignments",queued.data,nil,"mock")
assert(not env.busy and reports[3].result.candidate[2][6].syllable==4)
assert(flow.confirm(reports[1].result,report))
flow.result(queued.stage,"bad-assignments",queued.data,nil,"mock")
assert(env.busy and queued.data.pending.repair_attempt==1)
local repairCall=launches
flow.result(queued.stage,"bad-assignments",queued.data,nil,"mock")
assert(not env.busy and reports[4].result==nil and type(reports[4].err)=="table")
assert(launches==repairCall and not env.busy)
assert(flow.start(notes,"Morgenlicht, wir gehn","de",report))
flow.result(queued.stage,"invalid",queued.data,nil,"mock")
assert(not env.busy and reports[5].err:find("JSON",1,true))
print("Studio queue stages: phrase-locked validation retry is bounded to one call; malformed JSON is not retried (mock) PASS")

local host = setmetatable({reaper={
 TimeMap2_QNToTime=function(_,qn)return qn/2 end,
 TimeMap2_timeToBeats=function(_,t)return (t*2)%3,math.floor(t*2/3) end
}},{__index=_G})
local sourceFile=assert(io.open("src/host/reaper/vocal_sources.lua","r"))
local sourceCode=sourceFile:read("*a")
sourceFile:close()
local sources=assert(load(sourceCode.."\nreturn vocal_sources","vocal_sources","t",host))()
local item={track_guid="t",track_name="Choir",start_qn=3,end_qn=5,notes={
 {start_qn=3.5,duration_qn=0.5,pitch=72,channel=0,velocity=73},
 {start_qn=3.5,duration_qn=0.5,pitch=60,channel=0,velocity=74},
 {start_qn=4,duration_qn=0.5,pitch=55,channel=1,velocity=75},
 {start_qn=5,duration_qn=0.5,pitch=88,channel=1,velocity=75}
}}
local groups=sources.capture({item})
assert(#groups==2 and #groups[1].notes==2 and #groups[2].notes==1)
local voices=assert(sources.split(groups[1],2))
assert(#voices==2 and voices[1].notes[1].pitch==72 and voices[2].notes[1].pitch==60)
assert(voices[1].notes[1].start==3.5 and voices[1].notes[1].stop==4)
assert(voices[1].notes[1].bar==2 and voices[1].notes[1].beat==1.5)
assert(item.notes[1].pitch==72 and #item.notes==4)
print("Read-only REAPER source grouping, timing and voice separation (mock) PASS")

local checked=reports[1].result
local alignment=reports[2].result
local corrected=assert(flow.correct(checked,alignment,1,"1 3 4"))
assert(corrected[1][2].kind=="melisma" and corrected[1][3].syllable==2)
assert(corrected[2]==alignment.candidate[2] and alignment.candidate[1][2].kind=="syllable")
assert(not flow.correct(checked,alignment,1,"2 3 4"))
assert(not flow.correct(checked,alignment,1,"1 3 3"))
print("Workspace phrase correction preserves later assignments PASS")

local f=assert(io.open("src/host/reaper/vocal_export.lua","r"))
local code=f:read("*a")
f:close()
local exporter=assert(load(code.."\nreturn vocal_export","vocal_export","t",env))()
local exportVoice={name="Sopran",notes={},prepared=checked,result=alignment}
for i,n in ipairs(notes) do
 exportVoice.notes[i]={start=i-0.5,stop=i-0.25,pitch=n.pitch,velocity=73,channel=2}
end
local map={{qn=0,tempo=600000,numerator=3,denominator_power=2}}
local midi=assert(exporter.encode({exportVoice},map))
assert(midi:sub(1,4)=="MThd" and string.unpack(">I2",midi,13)==960)
assert(midi:find(string.char(255,5,12).."Morgenlicht,",1,true))
assert(midi:find(string.char(255,5,1).."+",1,true))
assert(midi:find(string.char(255,5,1).."-",1,true))
assert(midi:find(string.char(255,5,3).."wir",1,true))
exportVoice.notes[1].start=0.123456789
assert(not exporter.encode({exportVoice},map))
print("Workspace MIDI export preserves representable positions and rejects rounding PASS")

local bad=response()
bad.phrases[1].last_note=2
local _,detail=A.anchors(req,bad)
assert(detail:find("Phrase 1",1,true) and detail:find("3 Silben für nur 2 Noten",1,true))
bad=response()
bad.phrases[2]=nil
_,detail=A.anchors(req,bad)
assert(detail:find("3 von 5 Silben",1,true))
local captured
assert(flow.start(notes,"Morgenlicht, wir gehn","de",function(_,_,diag) captured=diag end))
flow.result(queued.stage,"invalid",queued.data,nil,"mock")
assert(captured:find("Silbenanalyse",1,true) and captured:find("kein gültiges JSON",1,true))
assert(not captured:find("Morgenlicht",1,true))
print("Vocal failure diagnostics identify stage and phrase without including lyrics PASS")

local _, overlap=sources.split(groups[1],1)
assert(overlap:find("Takt 2",1,true) and overlap:find("MIDI-Ton 60",1,true))
print("Source overlap diagnostic resolves conflicting note to musical position PASS")

local planreq=assert(VP.request(notes,a.syllables,anchors,a.candidate,"english"))
assert(#planreq.notes==7 and planreq.notes[1].pitch==notes[1].pitch)
local validplan=assert(VP.accept(planreq,{schema="synthv-performance-1",
 note_durations={{note=1,duration_qn=0.9,rationale="connect syllables"}},
 curves={{parameter="loudness",rationale="phrase contour",points={
  {note=1,phase=0,value=1},{note=2,phase=0.5,value=2}}},
  {parameter="vocalMode_Soft",rationale="supported voice",points={
  {note=1,phase=0,value=20},{note=2,phase=1,value=40}}}},summary="gentle phrase arc"}))
assert(validplan.note_durations[1].duration_qn==0.9 and #validplan.curves==2)
assert(not VP.accept(planreq,{schema="synthv-performance-1",note_durations={{note=1,duration_qn=2}},curves={}}))
assert(not VP.accept(planreq,{schema="synthv-performance-1",note_durations={},curves={{parameter="unknown",points={{note=1,phase=0,value=0},{note=2,phase=0,value=0}}}}}))
assert(not VP.accept(planreq,{schema="synthv-performance-1",note_durations={},curves={{parameter="tension",points={{note=1,phase=0,value=0},{note=1,phase=0,value=0.5}}}}}))
local clipboard=VP.clipboard(planreq,validplan)
assert(clipboard:find("CSVA1",1,true) and clipboard:find("D|1|0.900000",1,true) and clipboard:find("A|loudness|1|0.000000|1.000000",1,true))
print("SynthV performance plan bounds, fixed note identities and clipboard bridge PASS")

local bridgeFile=assert(io.open("integrations/synthv/Composition-Studio-Vocal-Performance.lua","r"))
local bridgeCode=bridgeFile:read("*a"); bridgeFile:close()
local mockNotes={{pitch=61,duration=700,onset=0},{pitch=62,duration=800,onset=1000}}
local params={}
local group={}
function group:getNumNotes() return #mockNotes end
function group:getNote(i) local n=mockNotes[i+1]; return {
 getPitch=function()return n.pitch end,getOnset=function()return n.onset end,
 getDuration=function()return n.duration end,
 setDuration=function(_,d)n.duration=d end
} end
function group:getParameter(name)
 params[name]=params[name] or {points={}}
 return {add=function(_,at,value)params[name].points[#params[name].points+1]={at,value} end}
end
local ref={getTarget=function()return group end,getVoice=function()return {vocalModeParams={Soft={pitch=0}}} end}
local mock={clipboard=table.concat({"CSVA1","N|1|0.000000|61","N|2|1.000000|62","D|1|0.900000","A|loudness|1|0.500000|2.000000","A|vocalMode_Soft|1|0.000000|20.000000","A|vocalMode_Soft|2|1.000000|40.000000"},"\n"),messages={},confirmed=true}
function mock:getHostClipboard()return self.clipboard end
function mock:getMainEditor()return {getCurrentGroup=function()return ref end} end
function mock:showMessageBox(_,msg)self.messages[#self.messages+1]=msg end
function mock:showOkCancelBox()return self.confirmed end
function mock:getProject()return {newUndoRecord=function()self.undo=true end} end
function mock:quarter2Blick(qn)return qn*1000 end
function mock:finish()self.finished=true end
function mock:blick2Quarter(blick)return blick/1000 end
local bridgeEnv=setmetatable({SV=mock},{__index=_G})
assert(load(bridgeCode,"synthv_bridge","t",bridgeEnv))()
bridgeEnv.main()
assert(mockNotes[1].duration==900 and mock.undo)
assert(params.loudness and #params.loudness.points==1)
assert(params.vocalMode_Soft and #params.vocalMode_Soft.points==2)
assert(#mock.messages==1 and mock.messages[1]:find("loudness",1,true))
print("Synthesizer V clipboard bridge mock applies bounded edits and supported voice modes PASS")
