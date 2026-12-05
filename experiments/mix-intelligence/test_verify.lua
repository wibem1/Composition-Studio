local v=dofile("experiments/mix-intelligence/verify.lua")
local function data(scale,lead,shift)
 local t={}
 for i=1,16 do t[i]={time=i/10+(shift or 0),lead={0,0,.01*lead,0,0,0,0,0},pad={0,0,.04*scale,0,0,0,0,0},power={lead=.02*lead,pad=.08*scale}} end
 return t
end
local p={{id="pad",hz=250,gain_db=-2}}
assert(v.compare(data(1,1),data(.8,1),"lead",p))
assert(not v.compare(data(1,1),data(1,1),"lead",p))
assert(not v.compare(data(1,1),data(.8,2),"lead",p))
assert(not v.compare(data(1,1),data(.8,1,.04),"lead",p))
assert(not v.compare(data(1,1),data(.1,1),"lead",p))
assert(not v.compare(data(1,1),data(.8,1),"lead",{}))
print("verification cases passed")
