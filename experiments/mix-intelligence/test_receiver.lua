local M=dofile("experiments/mix-intelligence/receiver.lua")
local mem={}
local function read(i) return mem[i] or 0 end
local function put(slot,seq,t,token)
 local b=slot*32; mem[b]=seq; mem[b+1]=token; mem[b+2]=t-0.1; mem[b+3]=t; mem[b+4]=0.1
 for k=1,8 do mem[b+4+k]=0.01 end
end
local s=M.new(read,17,{{id="lead",slot=0},{id="pad",slot=1,gain=2}})
put(0,2,1,17); put(1,2,1,18); assert(not s:poll())
put(1,3,1,17); assert(not s:poll())
put(1,2,1.04,17); assert(not s:poll())
put(1,2,1.001,17); assert(s:poll())
assert(math.abs(s.frames[1].pad[1]-0.04)<1e-10)
assert(not s:poll())
put(0,4,0.5,17); put(1,4,0.5,17); assert(not s:poll())
put(0,6,1.1,17); put(1,6,1.101,17); assert(s:poll())
assert(#s.frames==2)
print("receiver cases passed")
