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
