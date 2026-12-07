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
  if type(a)~="table" or not idx(a.first_note,#req.notes) or not idx(a.last_note,#req.notes) or not idx(a.first_syllable,#req.syllables) or not idx(a.last_syllable,#req.syllables) or a.first_note<=lastN or a.last_note<a.first_note or a.first_syllable~=lastS+1 or a.last_syllable<a.first_syllable or a.last_note-a.first_note<a.last_syllable-a.first_syllable or type(a.reason)~="string" or a.reason=="" or type(a.uncertain)~="boolean" then return nil,"invalid phrase "..i end
  out[i]={first_note=a.first_note,last_note=a.last_note,first_syllable=a.first_syllable,last_syllable=a.last_syllable,reason=a.reason,uncertain=a.uncertain}
  for n=a.first_note,a.last_note do used[n]=true end
  lastN,lastS=a.last_note,a.last_syllable
 end
 if lastS~=#req.syllables then return nil,"incomplete text" end
 for _,n in ipairs(response.instrumental_notes) do
  if not idx(n,#req.notes) or used[n] then return nil,"invalid instrumental note" end
  used[n]=true
 end
 for n=1,#req.notes do if not used[n] then return nil,"unclassified note "..n end end
 return out
end
function A.assignment_request(req,anchors,confirmed)
 if confirmed~=true then return nil,"confirm anchors first" end
 return {schema="vocal-assignments-1",instruction="Return JSON with schema and phrases, an array in anchor order. Each phrase contains assignments: array of {note,kind,syllable}, uncertain boolean and reason string. Use only confirmed anchors. Every note in each phrase must be assigned; kind is syllable or melisma. Respect stress and timing. Mark ambiguity; never alter notes or anchors.",notes=req.notes,syllables=req.syllables,anchors=anchors}
end
function A.assignments(M,req,response)
 if type(response)~="table" or response.schema~=req.schema or not array(response.phrases) or #response.phrases~=#req.anchors then return nil,"invalid assignment response" end
 local candidate,review={},{}
 for p,row in ipairs(response.phrases) do
  if type(row)~="table" or not array(row.assignments) or type(row.uncertain)~="boolean" or type(row.reason)~="string" then return nil,"invalid phrase response "..p end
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
