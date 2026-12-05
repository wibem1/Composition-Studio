local M=dofile("experiments/mix-intelligence/core.lua")
local function band(v) return {0,0,v,0,0,0,0,0} end
local function frames(fn) local t={} for i=1,16 do t[i]=fn(i) end return t end
local function plan(f) return M.plan(f,{},{"lead","pad"}) end
local p=assert(plan(frames(function() return {lead=band(.01),pad=band(.04)} end)))
assert(#p==1 and p[1].id=="pad" and p[1].hz==250 and p[1].gain_db<0 and p[1].gain_db>=-3)
assert(#assert(plan(frames(function(i) return {lead=band(i%2==0 and .01 or 0),pad=band(i%2==1 and .04 or 0)} end)))==0)
assert(#assert(plan(frames(function() return {lead=band(0),pad=band(0)} end)))==0)
assert(#assert(plan(frames(function() return {lead=band(.01),pad={.04,0,0,0,0,0,0,0}} end)))==0)
assert(not plan(frames(function() return {lead=band(.01)} end)))
assert(not plan(frames(function() return {lead=band(.01),pad=band(0/0)} end)))
assert(not plan({}))
local ids={"lead","pad","kick","bass"}
local mix=frames(function()
  return {lead=band(.01),pad=band(.04),kick={.01,0,0,0,0,0,0,0},bass={.07,0,0,0,0,0,0,0}}
end)
local corrections=assert(M.plan(mix,{},ids))
assert(#corrections==2 and corrections[1].id=="pad" and corrections[2].id=="bass")
assert(corrections[1].hz==250 and corrections[2].hz==63)
local locked=assert(M.plan(mix,{pad=true},ids))
assert(#locked==1 and locked[1].id=="bass")
assert(#assert(plan(frames(function() return {lead=band(.01),pad=band(.01)} end)))==0)
print("Mix Intelligence core: two independent conflicts, protection, silence and alternating activity passed")
