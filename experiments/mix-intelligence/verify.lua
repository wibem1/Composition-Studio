local M={}
function M.compare(before,after,reference,plan)
  if #plan==0 then return false,"Keine Korrektur erforderlich" end
  local index=1
  local pairs={}
  for _,a in ipairs(before) do
    while after[index] and after[index].time<a.time-0.015 do index=index+1 end
    local b=after[index]
    if b and math.abs(b.time-a.time)<=0.015 then pairs[#pairs+1]={a,b}; index=index+1 end
  end
  if #pairs<8 or #pairs<0.7*math.max(#before,#after) then return false,"Messfenster nicht vergleichbar" end
  local function db(a,b) return 10*math.log((a+1e-12)/(b+1e-12),10) end
  local centers={63,125,250,500,1000,2000,4000,8000}
  for _,p in ipairs(plan) do
    local k; for i,hz in ipairs(centers) do if hz==p.hz then k=i end end
    if not k or p.id==reference then return false,"Ungueltige Korrektur" end
    local a,b,ra,rb,pa,pb,n=0,0,0,0,0,0,0
    for _,pair in ipairs(pairs) do
      local x,y=pair[1],pair[2]
      if x[reference][k]>1e-8 and x[p.id][k]>1e-8 then
        a=a+x[p.id][k]; b=b+y[p.id][k]
        ra=ra+x[reference][k]; rb=rb+y[reference][k]
        pa=pa+x.power[p.id]; pb=pb+y.power[p.id]; n=n+1
      end
    end
    if n<4 or math.abs(db(rb,ra))>0.6 or db(b,a)>-0.2 or db(pb,pa)<-3.1 or db(pb,pa)>0.6 then
      return false,"Korrektur nicht ausreichend oder Messung instabil"
    end
  end
  return true,"Spektrale Absenkung nachgewiesen; musikalische Abnahme erforderlich"
end
return M
