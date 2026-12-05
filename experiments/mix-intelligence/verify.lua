local M={}
local function db(a,b) return 10*math.log((a+1e-12)/(b+1e-12),10) end

-- Gated K-weighted program level, using the synchronized 100 ms windows.
-- This is an A/B estimate, not the standardized overlapping 400 ms LUFS-I meter.
local function loudness(values)
  local sum,n=0,0
  for _,v in ipairs(values) do if v>1.17e-7 then sum=sum+v; n=n+1 end end
  if n==0 then return nil end
  local gate=math.max(1.17e-7,sum/n*0.1)
  sum,n=0,0
  for _,v in ipairs(values) do if v>=gate then sum=sum+v; n=n+1 end end
  return sum/n
end

function M.compare(before,after,protected,plan,core,master,ids)
  local centers=core.centers
  local rows,paired={},{}
  for _,b in ipairs(after) do rows[b.window]=b end
  for _,a in ipairs(before) do
    if rows[a.window] then paired[#paired+1]={a,rows[a.window]} end
  end
  if #paired<8 or #paired<0.85*math.max(#before,#after) then
    return nil,"Zu wenige übereinstimmende Messfenster."
  end

  local original,modified={},{}
  local peak_before,peak_after=0,0
  for _,p in ipairs(paired) do
    local a,b=p[1],p[2]
    original[#original+1]=a.weighted
    modified[#modified+1]=b.weighted
    peak_before=math.max(peak_before,a.peaks[master])
    peak_after=math.max(peak_after,b.peaks[master])
  end
  local la,lb=loudness(original),loudness(modified)
  if not la or not lb then return nil,"Zu wenig Signal am Master." end
  local match=db(la,lb)
  if math.abs(match)>4 or peak_after>math.max(0.99,peak_before*1.005) then
    return nil,"Pegelabweichung oder Spitzenpegel am Master zu hoch."
  end
  for id in pairs(protected) do
    for band=0,#centers do
      local x,y=0,0
      for _,p in ipairs(paired) do
        x=x+(band==0 and p[1].power[id] or p[1][id][band])
        y=y+(band==0 and p[2].power[id] or p[2][id][band])
      end
      if math.max(x,y)>1e-7 and math.abs(db(y,x))>0.8 then
        return nil,"Geschützte Spur ist zwischen den Messungen zu stark abgewichen."
      end
    end
  end
  local originals,candidates={},{}
  for i,p in ipairs(paired) do originals[i],candidates[i]=p[1],p[2] end
  local a_conf=core.conflicts(originals,ids)
  local b_conf=core.conflicts(candidates,ids)
  if not a_conf or not b_conf then return nil,"Konfliktmessung unvollständig." end
  local score=0
  for _,id in ipairs(ids) do
    for k,a in ipairs(a_conf[id]) do
      local b=b_conf[id][k]
      if b-a>0.45 then return nil,"Neue spektrale Überdeckung im Mix." end
      score=score+(a-b)
    end
  end
  for _,cut in ipairs(plan) do
    local k; for i,hz in ipairs(centers) do if hz==cut.hz then k=i end end
    if not k or protected[cut.id] then return nil,"Ungültige Korrektur." end
    local a,b,pa,pb,n=0,0,0,0,0
    for _,p in ipairs(paired) do
      local x,y=p[1],p[2]
      if x[cut.id][k]>1e-8 then
        a=a+x[cut.id][k]; b=b+y[cut.id][k]
        pa=pa+x.power[cut.id]; pb=pb+y.power[cut.id]; n=n+1
      end
    end
    local reduction=-db(b,a)
    local loss=-db(pb,pa)
    if n<4 or reduction<0.2 or loss>3.5 or loss< -0.5 then
      return nil,("Band %d Hz: %.2f dB Absenkung, %.2f dB Spurverlust (%d Fenster)."):format(cut.hz,reduction,loss,n)
    end
    score=score-math.max(0,loss)*0.30
  end
  if #plan==0 or score<=0 then return nil,"Keine geeignete Korrektur." end
  return {score=score,match=match}
end
return M
