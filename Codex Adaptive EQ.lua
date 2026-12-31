-- Pure search policy. REAPER writes and approval belong to the mix controller.
local M={minimum=0.05}
local function scaled(base,factor,q)
 local cut={}
 for k,v in pairs(base) do cut[k]=v end
 cut.gain_db=-math.floor(-base.gain_db*factor*100+.5)/100
 cut.q=q
 return cut
end

function M.init(report)
 report.limitPlan=report.plan
 report.minimumScore=M.minimum
 report.variants={}
end

-- Compare the contribution of the target band against the cost in
-- whole-track level. Only paired A/B windows contribute to this estimate.
local function utility(trial,i)
 local band=trial.check.bands[i]
 if not band or band.windows<4 or band.reductionDb<.2 then return -math.huge end
 return band.conflictGain-.30*math.max(0,band.trackLossDb)
end
-- Only previously qualified single cuts may enter the combination stage.
function M.initSelective(report)
 M.init(report)
 report.trials={}
 for _,cut in ipairs(report.limitPlan) do
  for _,factor in ipairs({.5,1}) do
   table.insert(report.trials,{stage="single",plan={scaled(cut,factor,1)}})
  end
 end
 report.singleCount=#report.trials
 report.maxPasses=report.singleCount+(#report.limitPlan>1 and 2 or 0)+1
end

local function combinations(report)
 local winners={}
 for _,row in ipairs(report.variants) do
  local id=row.plan[1].id
  if row.eligible and (not winners[id] or row.check.score>winners[id].check.score) then
   winners[id]=row
  end
 end
 local group,fine={},{}
 for _,base in ipairs(report.limitPlan) do
  local winner=winners[base.id]
  if winner then
   local cut=winner.plan[1]
   local b=winner.check.bands[1]
   group[#group+1]=cut
   fine[#fine+1]=scaled(cut,.75,b.trackLossDb>=.65*b.reductionDb and 1.5 or 1)
  end
 end
 if #group>=2 then
  table.insert(report.trials,{stage="combined",plan=group})
  table.insert(report.trials,{stage="refined",plan=fine})
 end
end

function M.nextPlan(report)
 local completed=#report.variants
 if report.trials and report.trials[completed+1] then
  local trial=report.trials[completed+1]
  report.stage=trial.stage
  report.plan=trial.plan
  return
 end
 if report.trials or completed==3 then
  if report.trials then report.stage="confirmation" end
  local winner=report.variants[report.bestIndex]
  assert(winner and winner.eligible,"Keine bestätigbare Variante.")
  report.confirmingIndex=winner.index
  report.plan=winner.plan
  return
 end
 local plan={}
 for i,base in ipairs(report.limitPlan) do
  if completed<2 then
   plan[i]=scaled(base,completed==0 and .5 or 1,1)
  else
   local soft,full=utility(report.variants[1],i),utility(report.variants[2],i)
   -- Back off if even the half-strength cut costs more than it resolves.
   -- Otherwise interpolate. Narrow the bell when loss is mostly broadband.
   local factor=soft~=-math.huge and soft<=0 and soft>=full and .25 or .75
   local best=report.variants[soft>=full and 1 or 2].check.bands[i]
   local narrow=not best or best.trackLossDb>=.65*best.reductionDb
   plan[i]=scaled(base,factor,narrow and 1.5 or 1)
  end
 end
 report.plan=plan
end

function M.record(report,result,why,kind)
 local eligible=result~=nil and result.score>=M.minimum
 if result and not eligible then why="Verbesserung unter der Mindestpunktzahl." end
 local row={stage=report.stage,index=#report.variants+1,plan=report.plan,check=report.eqCheck,
   after=report.after,eligible=eligible,reason=why}
 if report.confirmingIndex then
  row.index=report.confirmingIndex
  report.confirmation=row
  if not eligible then return "restore",why or "Verbesserung nicht bestätigt." end
  return "commit"
 end
 report.variants[row.index]=row
 if not result and kind~="candidate" then return "restore",why or "Messfehler." end
 local best=report.variants[report.bestIndex]
 if eligible and (not best or result.score>best.check.score or
    (result.score==best.check.score and #row.plan<#best.plan)) then report.bestIndex=row.index end
 if report.trials then
  if row.index==report.singleCount then combinations(report) end
  if row.index==#report.trials and not report.bestIndex then
   return "restore","Kein Einzeltest erreicht die erforderliche Verbesserung."
  end
  return "next"
 end
 if #report.variants==3 and not report.bestIndex then
  return "restore","Keine der drei Varianten verbessert den Mix ausreichend."
 end
 return "next"
end
return M
