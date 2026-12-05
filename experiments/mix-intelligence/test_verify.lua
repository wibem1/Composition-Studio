local v=dofile("experiments/mix-intelligence/verify.lua")
local core=dofile("experiments/mix-intelligence/core.lua")
local function data(scale,lead,shift,peak,weighted)
  local rows={}
  for i=1,16 do
    rows[i]={window=i+(shift or 0),lead={0,0,.01*lead,0,0,0,0,0},
      pad={0,0,.04*scale,0,0,0,0,0},power={lead=.02*lead,pad=.08*scale},
      peaks={master=peak or .8},weighted=weighted or .1*scale}
  end
  return rows
end
local function compare(a,b)
  return v.compare(a,b,{lead=true},{{id="pad",hz=250}},core,"master",{"lead","pad"})
end
local result=assert(compare(data(1,1),data(.8,1)))
assert(math.abs(result.match-0.9691)<0.001)
assert(assert(compare(data(1,1),data(.8,1,0,.8,.12))).match<0)
assert(not compare(data(1,1),data(1,1)))
assert(not compare(data(1,1),data(.8,2)))
assert(not compare(data(1,1),data(.8,1,4)))
assert(not compare(data(1,1),data(.8,1,0,1.1)))
assert(not compare(data(1,1),data(.1,1)))
assert(not compare(data(1,1),data(.8,1,0,.8,1e-10)))
print("verification: alignment, protected signal, headroom and A/B match passed")
