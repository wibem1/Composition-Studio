local M={}
function M.valid(v)
  return type(v)=="number" and v==v and v>=0 and v<math.huge
end
function M.address(slot,window)
  return (slot*32+window%32)*32
end
function M.read(read,slot,token,window)
  local base=M.address(slot,window)
  if read(base)~=token or read(base+1)~=token or read(base+2)~=window then return nil end
  local power,peak,weighted=read(base+3),read(base+4),read(base+5)
  if not (M.valid(power) and M.valid(peak) and M.valid(weighted)) then return nil end
  local bands={}
  for k=1,8 do
    local v=read(base+5+k)
    if not M.valid(v) then return nil end
    bands[k]=v
  end
  if read(base)~=token or read(base+2)~=window then return nil end
  return {power=power,peak=peak,weighted=weighted,bands=bands}
end
function M.new(read,token,tracks,start,finish)
  local first,last=math.ceil(start*10-1e-8),math.floor(finish*10+1e-8)-1
  local self={frames={},next=first,expected=last-first+1}
  function self:poll(playhead)
    local limit=math.min(last,math.floor(playhead*10+1e-8)-1)
    while self.next<=limit do
      local window=self.next
      local frame={window=window, power={}, peaks={}}
      local complete=true
      for _,t in ipairs(tracks) do
        local x=M.read(read,t.slot,token,window)
        if not x then complete=false; break end
        local gain=t.gain
        frame[t.id]=x.bands
        for k,v in ipairs(x.bands) do frame[t.id][k]=v*gain^2 end
        frame.power[t.id]=x.power*gain^2
        frame.peaks[t.id]=x.peak*gain
        if t.slot==32 then frame.weighted=x.weighted*gain^2 end
      end
      if complete then
        self.frames[#self.frames+1]=frame
      elseif limit-window<5 then
        break
      end
      self.next=window+1
    end
  end
  function self:complete()
    return #self.frames>=8 and #self.frames>=math.ceil(self.expected*0.85)
  end
  return self
end
return M
