local M={version="0.1.2-dev"}
local function valid(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
function M.read(read,slot,token)
  local base=slot*32
  local s=read(base)
  if not valid(s) or s<=0 or s%2~=0 or read(base+1)~=token then return nil end
  local a,z,p=read(base+2),read(base+3),read(base+4)
  if not valid(a) or not valid(z) or z-a<0.09 or z-a>0.11 or not valid(p) or p<0 then return nil end
  local bands={}
  for k=1,8 do local v=read(base+4+k); if not valid(v) or v<0 then return nil end; bands[k]=v end
  if read(base)~=s or read(base+1)~=token then return nil end
  return {seq=s,start=a,finish=z,power=p,bands=bands}
end
function M.new(read,token,tracks)
  assert(#tracks>=2 and #tracks<=32)
  local ids,slots={},{}
  for _,t in ipairs(tracks) do
    assert(type(t.id)=="string" and not ids[t.id] and t.slot>=0 and t.slot<32 and t.slot%1==0 and not slots[t.slot])
    ids[t.id]=true; slots[t.slot]=true
  end
  local self={last={},frames={},tracks=tracks}
  function self:poll()
    local rows,frame={}, {power={}}
    local earliest,latest=math.huge,-math.huge
    for _,t in ipairs(self.tracks) do
      local x=M.read(read,t.slot,token)
      if not x or x.seq==self.last[t.id] then return false end
      earliest=math.min(earliest,x.finish); latest=math.max(latest,x.finish)
      rows[t.id]=x
      frame[t.id]={}
      frame.power[t.id]=x.power*(t.gain or 1)^2
      for k=1,8 do frame[t.id][k]=x.bands[k]*(t.gain or 1)^2 end
    end
    if latest-earliest>0.012 then return false end
    if self.finish and earliest<=self.finish+0.07 then return false end
    frame.time=latest
    self.finish=latest
    for id,x in pairs(rows) do self.last[id]=x.seq end
    self.frames[#self.frames+1]=frame
    return true
  end
  return self
end
return M
