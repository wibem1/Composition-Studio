local vocal_phrases = (function()
-- Vocal Alignment 0.1.1-dev: suggest boundaries, never commit them.
local P={version="0.1.1-dev"}
local function finite(x)return type(x)=="number" and x==x and math.abs(x)<math.huge end
-- Times in quarter notes; bar/beat metadata supplied by host, not inferred as 4/4.
function P.analyze(notes)
 local out={notes={},boundaries={}}
 local last
 for i,n in ipairs(notes) do
  if not finite(n.start) or not finite(n.stop) or n.stop<=n.start or (last and n.start<last.stop) or not finite(n.pitch) or n.pitch%1~=0 or n.pitch<0 or n.pitch>127 then return nil,"invalid monophonic note "..i end
  local gap=last and n.start-last.stop or 0
  local row={id=i,start=n.start,stop=n.stop,duration=n.stop-n.start,pitch=n.pitch,bar=n.bar,beat=n.beat,gap_before=gap}
  out.notes[i]=row
  if last then
   local reasons,score={},0
   if gap>=0.5 then reasons[#reasons+1]="rest";score=score+math.min(gap,2)*2 end
   if last.stop-last.start>=1.5 then reasons[#reasons+1]="long preceding note";score=score+1 end
   if n.bar~=nil and last.bar~=nil and n.bar~=last.bar then reasons[#reasons+1]="bar crossing";score=score+0.25 end
   if score>0 then out.boundaries[#out.boundaries+1]={before_note=i,score=score,reasons=reasons} end
  end
  last=n
 end
 if #out.notes==0 then return nil,"empty melody" end
 return out
end
-- Explicit structured instruction for the existing AI provider; no provider call here.
P.instruction=[[
Use the full song structure and performance-order lyrics. Propose fixed note and syllable spans for each phrase before assigning individual notes. Boundary scores are hints, not mandatory cuts; allow pickups and cross-bar phrases. Identify instrumental passages explicitly. Respect word stress, duration, metrical position and repetitions. Never change pitch or timing. Mark ambiguous anchors and assignments for review. Each syllable starts once; extra notes on the same syllable are melismas. Do not shift later confirmed phrases to repair an earlier one.
]]
return P
end)()
-- BEGIN MODULE EXPORTS
return {vocal_phrases=vocal_phrases}
