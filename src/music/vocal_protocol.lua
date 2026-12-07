local vocal_protocol = (function()
-- Vocal Alignment 0.1.3-dev: provider-neutral two-stage contract.
local A={version="0.1.3-dev"}
local function idx(x,max) return type(x)=="number" and x>=1 and x<=max and x%1==0 end
local function array(t)
 if type(t)~="table" then return false end
 local count=0
 for k in pairs(t) do if not idx(k,#t) then return false end; count=count+1 end
 return count==#t
end
function A.request(P,notes,syllables)
 local analysis,err=P.analyze(notes)
 if not analysis then return nil,err end
 if not array(syllables) or #syllables==0 then return nil,"missing syllables" end
 local text={}
 for i,s in ipairs(syllables) do
  if type(s)~="table" or type(s.text)~="string" or s.text=="" or not idx(s.line,1000000) then return nil,"invalid syllable "..i end
  text[i]={id=i,text=s.text,line=s.line,word=s.word,stress=s.stress}
 end
 return {schema="vocal-anchors-1",instruction=P.instruction.." Return JSON with schema, phrases (first_note,last_note,first_syllable,last_syllable,reason,uncertain), and instrumental_notes (array of note IDs). Classify every note. Do not assign individual syllables yet.",notes=analysis.notes,boundaries=analysis.boundaries,syllables=text}
end
function A.anchors(req,response)
 if type(response)~="table" or response.schema~="vocal-anchors-1" or not array(response.phrases) or not array(response.instrumental_notes) then return nil,"invalid anchor response" end
 local out,used={},{}
 local lastN,lastS=0,0
 for i,a in ipairs(response.phrases) do
  local function invalid(reason)
   return nil, ("Phrase %d: %s (%d Noten, %d Silben insgesamt)."):format(i,reason,#req.notes,#req.syllables)
  end
  if type(a)~="table" then return invalid("Phrasenobjekt fehlt") end
  for _,field in ipairs({"first_note","last_note","first_syllable","last_syllable"}) do
   local limit=field:find("note",1,true) and #req.notes or #req.syllables
   if not idx(a[field],limit) then
    local actual=type(a[field])=="number" and tostring(a[field]) or type(a[field])
    return invalid(("%s: erwartet 1–%d, erhalten %s"):format(field,limit,actual))
   end
  end
  local first,last=req.notes[a.first_note],req.notes[a.last_note]
  local from,to=req.syllables[a.first_syllable],req.syllables[a.last_syllable]
  local location=("Takt %s–%s, Liedtextzeile %s–%s"):format(first.bar or "?",last.bar or "?",from.line or "?",to.line or "?")
  if a.first_note<=lastN then return invalid(location..": Noten überschneiden sich mit der vorigen Phrase") end
  if a.last_note<a.first_note then return invalid(location..": Notenbereich rückwärts") end
  if a.first_syllable~=lastS+1 then
   return invalid(("%s: erwarteter Silbenbeginn %d, erhalten %d"):format(location,lastS+1,a.first_syllable))
  end
  if a.last_syllable<a.first_syllable then return invalid(location..": Silbenbereich rückwärts") end
  local notes,syllables=a.last_note-a.first_note+1,a.last_syllable-a.first_syllable+1
  if notes<syllables then
   return invalid(("%s: %d Silben für nur %d Noten"):format(location,syllables,notes))
  end
  if type(a.reason)~="string" or a.reason=="" then return invalid(location..": KI-Begründung fehlt") end
  if type(a.uncertain)~="boolean" then return invalid(location..": KI-Prüfkennzeichen fehlt oder ist ungültig") end
  out[i]={first_note=a.first_note,last_note=a.last_note,first_syllable=a.first_syllable,last_syllable=a.last_syllable,reason=a.reason,uncertain=a.uncertain}
  for n=a.first_note,a.last_note do used[n]=true end
  lastN,lastS=a.last_note,a.last_syllable
 end
 if lastS~=#req.syllables then return nil, ("Text unvollständig: Phrasen decken %d von %d Silben ab. Erster nicht zugeordneter Abschnitt: Liedtextzeile %s."):format(lastS,#req.syllables,req.syllables[lastS+1].line or "?") end
 for _,n in ipairs(response.instrumental_notes) do
  if not idx(n,#req.notes) or used[n] then return nil,"invalid instrumental note" end
  used[n]=true
 end
 for n=1,#req.notes do if not used[n] then return nil,"unclassified note "..n end end
 return out
end
function A.assignment_request(req,anchors,confirmed)
 if confirmed~=true then return nil,"confirm anchors first" end
 return {schema="vocal-assignments-1",
  instruction="Return JSON with schema and phrases, one phrase per confirmed anchor in the same order. Each phrase has assignments (array of {note,kind,syllable}), uncertain (boolean), and reason (string). Use integer note and syllable IDs from the supplied data. Every note ID from first_note through last_note of each anchor must occur exactly once. Every syllable ID from first_syllable through last_syllable must occur exactly once as kind=syllable, in strictly increasing order without skipping or repeating. If one syllable is held across more notes, only its first note uses kind=syllable; each following note for that same held syllable uses kind=melisma with the same syllable ID. A melisma may not start a phrase or refer to any other syllable. Allowed kind values are exactly syllable and melisma; do not use start, continuation, word, rest, or other values. Do not invent, omit, translate, or reorder syllables. Keep all confirmed phrase anchors and all MIDI note data unchanged. Respect the supplied syllable stress and musical timing; if uncertain, flag the phrase uncertain but still return a complete valid mapping.",
  notes=req.notes,syllables=req.syllables,anchors=anchors}
end
-- A single bounded repair request is used only after the deterministic assignment
-- validator rejects a decoded model response. It never changes trusted source data.
function A.repair_request(req,reason)
 if type(req)~="table" or req.schema~="vocal-assignments-1" then return nil,"invalid repair request" end
 local errors={}
 if type(reason)=="string" and reason~="" then
  errors[1]={phrase=0,message=reason}
 elseif type(reason)=="table" then
  for _,item in ipairs(reason) do
   if type(item)=="table" and type(item.message)=="string" then
    errors[#errors+1]={phrase=type(item.phrase)=="number" and item.phrase or 0,message=item.message}
    if #errors>=12 then break end
   end
  end
 end
 if #errors==0 then return nil,"no assignment validation errors" end
 local retry={}
 for key,value in pairs(req) do retry[key]=value end
 retry.instruction=(req.instruction or "")..
  " This is the one allowed repair attempt after deterministic validation failed. Correct every item in validation_errors and return the complete assignment response. Keep anchors, MIDI notes, syllable text and all IDs unchanged. Recheck the exact allowed kind values and the complete ordered syllable-ID range before answering."
 retry.validation_errors=errors
 return retry
end
function A.assignments(M,req,response)
 if type(response)~="table" or response.schema~=req.schema or not array(response.phrases) or #response.phrases~=#req.anchors then return nil,"invalid assignment response" end
 local candidate,review={},{}
 for p,row in ipairs(response.phrases) do
  if type(row)~="table" or not array(row.assignments) or type(row.uncertain)~="boolean" or type(row.reason)~="string" then return nil,("Phrase %d: Antwort zur Silbenzuordnung unvollständig (Zuordnungen, Begründung oder Prüfkennzeichen fehlen)."):format(p) end
  candidate[p]={}
  review[p]={uncertain=row.uncertain,reason=row.reason}
  for _,v in ipairs(row.assignments) do
   if type(v)~="table" or not idx(v.note,#req.notes) or candidate[p][v.note] then return nil,"invalid or duplicate note assignment" end
   candidate[p][v.note]={kind=v.kind,syllable=v.syllable}
  end
 end
 local ok,errors=M.validate(req.notes,req.syllables,req.anchors,candidate)
 if not ok then return nil,errors end
 return {candidate=candidate,review=review}
end
return A
end)()
-- BEGIN MODULE EXPORTS
return {vocal_protocol=vocal_protocol}
