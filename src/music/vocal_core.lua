local vocal_core = (function()
-- Vocal Alignment 0.1.0-dev: pure Lua, no host writes.
local M={version="0.1.0-dev"}
local function integer(x) return type(x)=="number" and x==math.floor(x) and x>=1 and x<math.huge end
-- Inputs are trusted source snapshots; candidate is untrusted model output.
function M.validate(notes,syllables,anchors,candidate)
  local errors={}
  local function err(p,msg) errors[#errors+1]={phrase=p,message=msg} end
  if type(candidate)~="table" then err(0,"missing candidate");return false,errors end
  local last_end=-math.huge
  for i,n in ipairs(notes) do
    if type(n.start)~="number" or type(n.stop)~="number" or n.start~=n.start or n.stop~=n.stop or n.start==math.huge or n.stop==math.huge or n.start==-math.huge or n.stop==-math.huge or n.stop<=n.start or n.start<last_end then
      err(0,"invalid or overlapping source note "..i)
    else last_end=n.stop end
  end
  local last_note,last_text=0,0
  for p,a in ipairs(anchors) do
    if not(integer(a.first_note) and integer(a.last_note) and integer(a.first_syllable) and integer(a.last_syllable)) or a.first_note<=last_note or a.last_note<a.first_note or a.last_note>#notes or a.first_syllable~=last_text+1 or a.last_syllable<a.first_syllable or a.last_syllable>#syllables then
      err(p,"invalid or conflicting anchor")
    else
      last_note,last_text=a.last_note,a.last_syllable
      local c=candidate[p]
      if type(c)~="table" then err(p,"missing phrase")
      else
        local expected=a.first_syllable
        for n=a.first_note,a.last_note do
          local v=c[n]
          if type(v)~="table" then err(p,"missing note assignment "..n)
          elseif v.kind=="syllable" then
            if v.syllable~=expected or expected>a.last_syllable then err(p,"wrong syllable sequence at note "..n)
            else expected=expected+1 end
          elseif v.kind=="melisma" then
            if expected==a.first_syllable or v.syllable~=expected-1 or type(c[n-1])~="table" or (c[n-1].kind~="syllable" and c[n-1].kind~="melisma") then err(p,"orphan melisma at note "..n) end
          else err(p,"invalid assignment kind at note "..n) end
        end
        if expected~=a.last_syllable+1 then err(p,"incomplete phrase text") end
        for n in pairs(c) do if not integer(n) or n<a.first_note or n>a.last_note then err(p,"assignment outside phrase") end end
      end
    end
  end
  if last_text~=#syllables then err(0,"unassigned text") end
  for p in pairs(candidate) do if not integer(p) or p>#anchors then err(0,"unexpected phrase") end end
  return #errors==0,errors
end
-- Replace one phrase only; no changes to confirmed neighbours or source.
function M.replace_phrase(notes,syllables,anchors,current,p,replacement)
  if not integer(p) or p>#anchors then return nil,{{phrase=0,message="unknown phrase"}} end
  local proposed={}
  for k,v in pairs(current) do proposed[k]=v end
  proposed[p]=replacement
  local ok,errors=M.validate(notes,syllables,anchors,proposed)
  if not ok then return nil,errors end
  return proposed,errors
end
return M
end)()
-- BEGIN MODULE EXPORTS
return {vocal_core=vocal_core}
