local M={centers={63,125,250,500,1000,2000,4000,8000}}
local floor=1e-8
local function finite(x) return type(x)=="number" and x==x and x>=0 and x<math.huge end

-- For each track and band, measure excess over another track whose signal
-- has substantial energy in that band. Each window contributes at most once.
function M.conflicts(frames,ids)
  if type(frames)~="table" or #frames<8 then return nil,"Zu wenige Messfenster." end
  local sums,counts,scores={},{},{}
  for _,id in ipairs(ids) do sums[id]={}; counts[id]={}; scores[id]={} end
  for _,frame in ipairs(frames) do
    local peaks={}
    for _,id in ipairs(ids) do
      if not frame[id] then return nil,"Messspur fehlt." end
      local peak=0
      for k=1,#M.centers do
        local x=frame[id][k]
        if not finite(x) then return nil,"Ungültige Audioenergie." end
        peak=math.max(peak,x)
      end
      peaks[id]=peak
    end
    for _,id in ipairs(ids) do
      for k=1,#M.centers do
        local x=frame[id][k]
        local excess=0
        if x>floor and x>=peaks[id]*0.12 then
          for _,other in ipairs(ids) do
            local y=frame[other][k]
            if other~=id and y>floor and y>=peaks[other]*0.40 and x>y*2 then
              excess=math.max(excess,math.min(12,10*math.log(x/y,10))-3)
            end
          end
        end
        if excess>0 then
          sums[id][k]=(sums[id][k] or 0)+excess
          counts[id][k]=(counts[id][k] or 0)+1
        end
      end
    end
  end
  for _,id in ipairs(ids) do
    for k=1,#M.centers do
      local recurrent=(counts[id][k] or 0)>=math.max(4,math.ceil(#frames*0.15))
      scores[id][k]=recurrent and sums[id][k]/#frames or 0
    end
  end
  return scores
end

function M.plan(frames,protected,ids)
  local scores,err=M.conflicts(frames,ids)
  if not scores then return nil,err end
  local result={}
  for _,id in ipairs(ids) do
    if not protected[id] then
      local best,best_score=nil,0
      for k,score in ipairs(scores[id]) do
        if score>best_score then best,best_score=k,score end
      end
      if best_score>=0.65 then
        local trim=-math.min(1,math.max(0,(best_score-2)*0.20))
        result[#result+1]={id=id,hz=M.centers[best],
          gain_db=-math.min(3,0.65+best_score*0.28),q=1,trim_db=trim}
      end
    end
  end
  return result
end
return M
