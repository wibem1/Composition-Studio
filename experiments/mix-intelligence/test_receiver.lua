local M=dofile("experiments/mix-intelligence/receiver.lua")
local mem={}
local function read(i) return mem[i] or 0 end
local function put(slot,window,token)
  local base=M.address(slot,window)
  mem[base]=token; mem[base+1]=token; mem[base+2]=window
  mem[base+3]=0.1; mem[base+4]=0.2; mem[base+5]=0.12
  for k=1,8 do mem[base+5+k]=0.01 end
end
local s=M.new(read,17,{{id="lead",slot=0,gain=1},{id="pad",slot=1,gain=2}},1,2)
put(0,10,17); put(1,10,18); s:poll(1.11); assert(#s.frames==0)
put(1,42,17); s:poll(1.11); assert(#s.frames==0)
put(1,10,17); s:poll(1.09); assert(#s.frames==0)
s:poll(1.11); assert(#s.frames==1)
assert(math.abs(s.frames[1].pad[1]-0.04)<1e-10)
s:poll(1.11); assert(#s.frames==1)
put(0,11,17); put(1,11,17); mem[M.address(1,11)+6]=0/0
s:poll(1.21); assert(#s.frames==1)
for w=12,19 do put(0,w,17); put(1,w,17) end
s:poll(2); assert(#s.frames==9 and s:complete())
print("receiver: token, ring wrap, incomplete frame, playhead and finite data passed")
