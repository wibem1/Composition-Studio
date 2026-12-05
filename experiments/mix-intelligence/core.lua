local M = {centers={63,125,250,500,1000,2000,4000,8000}}
local function finite(x) return type(x)=="number" and x==x and x>=0 and x<math.huge end
-- Rows are synchronized linear power measurements, post FX, with identical band definitions.
-- Protected reference is explicit; only competing tracks may receive a cut.
function M.plan(frames, reference, targets)
  local protected=type(reference)=="table" and reference or {[reference]=true}
  if type(frames)~="table" or #frames<8 then return nil,"insufficient frames" end
  local result={}
  for _,id in ipairs(targets) do
    if not protected[id] then
      local sums,counts={},{}
      for k=1,#M.centers do sums[k]=0; counts[k]=0 end
      for _,f in ipairs(frames) do
        local c=f[id]
        if not c then return nil,"missing synchronized measurement" end
        for k=1,#M.centers do
          local x,y=0,c[k]
          for ref in pairs(protected) do
            if not f[ref] or not finite(f[ref][k]) then return nil,"invalid reference" end
            x=math.max(x,f[ref][k])
          end
          if not finite(x) or not finite(y) then return nil,"invalid power" end
          -- Absolute silence floor and relative activity gate. No division at silence.
          if x>1e-8 and y>1e-8 then
            counts[k]=counts[k]+1
            local ratio=10*math.log(y/x,10)
            if ratio>=-3 then sums[k]=sums[k]+math.min(3,math.max(0,(ratio+3)/4)) end
          end
        end
      end
      local best,bestscore=nil,0
      for k=1,#M.centers do
        local score=sums[k]/#frames
        if counts[k]>=math.max(4,math.ceil(#frames*0.25)) and score>bestscore then
          best,bestscore=k,score
        end
      end
      -- One band per target, plus a bounded output trim for dominant competitors.
      if best and bestscore>=0.5 then
        result[#result+1]={id=id,hz=M.centers[best],gain_db=-math.min(3,bestscore),q=1.0, trim_db=-math.max(0, math.min(1, (bestscore-0.8)*0.55))}
      end
    end
  end
  return result
end
return M
