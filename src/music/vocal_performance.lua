local vocal_performance = (function()
 local M={version="0.1.0-dev"}
 local ranges={
  pitchDelta={-50,50},vibratoEnv={0,2},loudness={-6,6},
  tension={-1,1},breathiness={-1,1},voicing={0,1},gender={-1,1}
 }
 local function finite(v) return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge end
 local function arr(t)
  if type(t)~="table" then return false end
  local n=0 for k in pairs(t) do if type(k)~="number" or k%1~=0 or k<1 or k>#t then return false end; n=n+1 end
  return n==#t
 end
 function M.request(notes,syllables,anchors,candidate,language)
  local out={}
  for p,a in ipairs(anchors) do
   for n=a.first_note,a.last_note do
    local as=candidate[p][n]
    local note=notes[n]
    local syl=syllables[as.syllable]
    out[#out+1]={id=#out+1,source_note=n,phrase=p,start_qn=note.start,
     duration_qn=note.stop-note.start,pitch=note.pitch,bar=note.bar,beat=note.beat,
     syllable=syl.text,stress=syl.stress or "unknown",word=syl.word or 0,
     kind=as.kind}
   end
  end
  if #out==0 then return nil,"Keine bestätigten Gesangsnoten für den Performanceplan." end
  return {schema="synthv-performance-request-1",language=language or "auto",notes=out,
   instruction="Plan a restrained, musical Synthesizer V performance for this voice, phrase by phrase. Preserve every note onset and pitch. Return JSON schema synthv-performance-1 with note_durations (array of {note,duration_qn}) and curves (array of {parameter,points:[{note,phase,value}]}). Only propose changes that improve syllable connection, word stress, breath/phrase direction and expressive singing. Use at most 18% duration change, never bridge a phrase break, and avoid moving an end into the next note onset. Curves use note id and phase 0..1. Supported parameter names: pitchDelta (keep within ±35 cents), vibratoEnv (0..2), loudness (-6..6 dB), tension (-1..1), breathiness (-1..1), voicing (0..1), gender (-1..1), plus vocalMode_<name> only where the selected voice supports it (0..150). Keep pitchDelta near zero except for clear expressive transitions; do not correct the written melody. Do not invent phonemes or phoneme timing. Omit parameters that are not musically needed. Provide a short rationale for each change and flag uncertain phrases."}
 end
 function M.accept(req,res)
  if type(res)~="table" or res.schema~="synthv-performance-1" or not arr(res.note_durations)
   or not arr(res.curves) then return nil,"Ungültiges Synth-V-Performanceformat." end
  local notes,durations,curves={}, {}, {}
  for _,n in ipairs(req.notes) do notes[n.id]=n end
  for _,edit in ipairs(res.note_durations) do
   if type(edit)~="table" or type(edit.note)~="number" or edit.note%1~=0
    or not notes[edit.note] or durations[edit.note] or not finite(edit.duration_qn) then
    return nil,"Performanceplan enthält eine ungültige oder doppelte Notenänderung."
   end
   local src=notes[edit.note]
   local delta=edit.duration_qn/src.duration_qn
   if delta<0.82 or delta>1.18 then return nil,("Note %d: Daueränderung über 18 Prozent."):format(edit.note) end
   local nextNote=notes[edit.note+1]
   if nextNote and nextNote.phrase==src.phrase and src.start_qn+edit.duration_qn>nextNote.start_qn+1e-6 then
    return nil,("Note %d: Dauer würde den nächsten Einsatz überdecken."):format(edit.note)
   end
   durations[edit.note]={note=edit.note,duration_qn=edit.duration_qn,
    rationale=type(edit.rationale)=="string" and edit.rationale or ""}
  end
  for i,curve in ipairs(res.curves) do
   if type(curve)~="table" or type(curve.parameter)~="string" or not arr(curve.points)
    or #curve.points<2 then return nil,("Kurve %d ist unvollständig."):format(i) end
   local range=ranges[curve.parameter]
   if not range and curve.parameter:match("^vocalMode_[%w_]+$") then range={0,150} end
   if not range then return nil,"Nicht unterstützter Synth-V-Parameter: "..curve.parameter end
   local points,last={}
   for _,point in ipairs(curve.points) do
    if type(point)~="table" or type(point.note)~="number" or point.note%1~=0
     or not notes[point.note] or not finite(point.phase) or point.phase<0 or point.phase>1
     or not finite(point.value) or point.value<range[1] or point.value>range[2] then
     return nil,("Kurve %d enthält einen ungültigen Punkt."):format(i)
    end
    local position=notes[point.note].start_qn+notes[point.note].duration_qn*point.phase
    if last and position<=last then return nil,("Kurve %d ist zeitlich nicht aufsteigend."):format(i) end
    last=position
    points[#points+1]={note=point.note,phase=point.phase,value=point.value}
   end
   curves[i]={parameter=curve.parameter,points=points,
    rationale=type(curve.rationale)=="string" and curve.rationale or ""}
  end
  local durationCount=0 for _ in pairs(durations) do durationCount=durationCount+1 end
  return {schema="synthv-performance-1",note_durations=durations,note_duration_count=durationCount,curves=curves,
   summary=type(res.summary)=="string" and res.summary or ""}
 end
 function M.clipboard(req,plan)
  local rows={"CSVA1", "VOICE|"..tostring(req.voice_id or "current")}
  for _,n in ipairs(req.notes) do
   rows[#rows+1]=("N|%d|%.6f|%d"):format(n.id,n.start_qn,n.pitch)
  end
  for id,edit in pairs(plan.note_durations) do
   rows[#rows+1]=("D|%d|%.6f"):format(id,edit.duration_qn)
  end
  for _,curve in ipairs(plan.curves) do
   for _,point in ipairs(curve.points) do
    rows[#rows+1]=("A|%s|%d|%.6f|%.6f"):format(curve.parameter,point.note,point.phase,point.value)
   end
  end
  return table.concat(rows,"\n")
 end
 return M
end)()
-- BEGIN MODULE EXPORTS
return {vocal_performance=vocal_performance}
