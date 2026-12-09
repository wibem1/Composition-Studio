-- Event Modulation binding model 0.4.0-dev
-- Pure data layer. No REAPER writes. Never infer identity from note index alone.
local M={version="0.4.0-dev"}
local function valid(n)
  assert(type(n)=="table" and type(n.a)=="number" and type(n.b)=="number" and n.b>n.a)
  assert(type(n.pitch)=="number" and n.pitch%1==0 and n.pitch>=0 and n.pitch<=127)
  assert(type(n.ch)=="number" and n.ch%1==0 and n.ch>=0 and n.ch<=15)
  assert(type(n.vel)=="number" and n.vel%1==0 and n.vel>=1 and n.vel<=127)
end
local function key(n)
  valid(n)
  return string.format("%.17g:%.17g:%d:%d:%d",n.a,n.b,n.ch,n.pitch,n.vel)
end
function M.snapshot(notes)
  local out,seen={},{}
  for i,n in ipairs(notes) do
    local k=key(n)
    assert(not seen[k],"Identical notes cannot be distinguished")
    seen[k]=true
    out[i]={a=n.a,b=n.b,ch=n.ch,pitch=n.pitch,vel=n.vel}
  end
  assert(#out>0)
  return out
end
-- Explicit refresh: only exact identity is accepted automatically.
-- Edited, removed or duplicated notes require a deliberate rebind.
function M.resolve(saved,current)
  local by={}
  for _,n in ipairs(current) do
    local k=key(n)
    by[k]=by[k] or {}
    by[k][#by[k]+1]=n
  end
  local result,missing={},{}
  for i,n in ipairs(saved) do
    local matches=by[key(n)]
    if matches and #matches==1 then result[#result+1]=matches[1]
    else missing[#missing+1]=i end
  end
  if #missing>0 then return nil,missing end
  return result
end
-- Strict comparison of generated envelope against a stored snapshot.
-- No ownership claim when automation items or additional points exist.
function M.unchanged(saved,current)
  if type(saved)~="table" or type(current)~="table" then return false end
  if saved.guid~=current.guid or saved.mode~=current.mode or saved.items~=0 or current.items~=0 then return false end
  if type(saved.points)~="table" or type(current.points)~="table" or #saved.points~=#current.points then return false end
  for i,a in ipairs(saved.points) do
    local b=current.points[i]
    for _,k in ipairs({"t","v","shape","tension"}) do
      if type(a[k])~="number" or type(b[k])~="number" or a[k]~=b[k] then return false end
    end
  end
  return true
end
return M
