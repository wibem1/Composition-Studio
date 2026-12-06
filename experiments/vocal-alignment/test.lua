local M=dofile("experiments/vocal-alignment/core.lua")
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

local P=dofile("experiments/vocal-alignment/phrases.lua")
local melody={{start=3.5,stop=4,pitch=60,bar=1,beat=4.5},{start=4,stop=6,pitch=62,bar=2,beat=1},{start=7,stop=8,pitch=64,bar=2,beat=4}}
check("pickup and crossing preserved",true,function()local a=P.analyze(melody);return a.notes[1].start==3.5 and a.boundaries[1].before_note==2 and a.boundaries[1].score==0.25 end)
check("rest and long note boundary",true,function()local a=P.analyze(melody);return a.boundaries[2].before_note==3 and a.boundaries[2].score==3 end)
check("invalid pitch",true,function()return P.analyze({{start=0,stop=1,pitch=128}})==nil end)
check("empty melody",true,function()return P.analyze({})==nil end)

local A=dofile("experiments/vocal-alignment/protocol.lua")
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

local L=dofile("experiments/vocal-alignment/lyrics.lua")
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
