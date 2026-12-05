-- Mix Intelligence 0.1.5-dev; experimental, use only on a copy.
local R=reaper
local dir=debug.getinfo(1,"S").source:sub(2):match("^(.*[/\\])")
local core=dofile(dir.."core.lua")
local receiver=dofile(dir.."receiver.lua")
local controller=dofile(dir.."controller.lua")
local verify=dofile(dir.."verify.lua")
local NS="MixIntelligencePrototype"
local function msg(s) R.ShowMessageBox(s,"Mix Intelligence 0.1.5-dev",0) end
if R.GetExtState(NS,"lock")~="" then msg("Andere Sitzung aktiv. REAPER ggf. neu starten."); return end
if R.GetPlayState()~=0 or R.GetSetRepeat(-1)~=0 then msg("Transport stoppen und Wiederholung ausschalten."); return end
local project=R.EnumProjects(-1,"")
local a,z=R.GetSet_LoopTimeRange2(project,false,false,0,0,false)
if z-a<3 or z-a>60 then msg("Zeitbereich von 3 bis 60 Sekunden markieren."); return end
local tracks={}
for i=0,R.CountSelectedTracks(project)-1 do
  local t=R.GetSelectedTrack(project,i); tracks[#tracks+1]={ptr=t,id=R.GetTrackGUID(t)}
end
if #tracks<2 or #tracks>32 then msg("2 bis 32 Spuren auswaehlen; erste ausgewaehlte Spur wird geschuetzt."); return end
local _,name=R.GetTrackName(tracks[1].ptr)
if R.ShowMessageBox("Geschuetzte Spur: "..name.."\nZwei automatische Wiedergabedurchlaeufe. Nur Projektkopie verwenden. Starten?","Mix Intelligence",4)~=6 then return end
local token=math.floor(R.time_precise()*1000)%1048575+1
R.SetExtState(NS,"lock",tostring(token),false)
local c=controller.new(R,core,receiver,project,tracks,tracks[1].id,token)
local cursor=R.GetCursorPositionEx(project)
local owned_play=false
local closed=false
local function stop()
 if owned_play and R.EnumProjects(-1,"")==project then R.OnStopButtonEx(project) end
 owned_play=false
end
local function cleanup()
 if closed then return end
 closed=true
 stop()
 if c.phase~="committed" then
   local ok=c:rollback()
   if not ok then msg("Ruecknahme unvollstaendig: eigene MI-Effekte pruefen.") end
 end
 if R.EnumProjects(-1,"")==project then R.SetEditCurPos2(project,cursor,false,false) end
 if R.GetExtState(NS,"lock")==tostring(token) then R.DeleteExtState(NS,"lock",false) end
end
R.atexit(cleanup)
local stage="baseline"
local run_pressed,stage_label=false,nil
local starttime,lastpos
local function begin()
 R.SetEditCurPos2(project,a,false,false)
 R.OnPlayButtonEx(project)
 owned_play=true; starttime=R.time_precise(); lastpos=nil
end
local function must(ok,value) if not ok then error(value or "Fehler") end return value end
local function run()
 if R.EnumProjects(-1,"")~=project then error("Projekt gewechselt") end
 if R.GetExtState(NS,"lock")~=tostring(token) then error("Sitzung verloren") end
 if stage=="preview" then
   local ch=gfx.getchar()
   if ch<0 or ch==27 then cleanup(); gfx.quit(); return false end
   local clicked=gfx.mouse_cap&1==1
   if clicked and not run_pressed then
     if gfx.mouse_y>80 and gfx.mouse_y<120 and gfx.mouse_x>=4 and gfx.mouse_x<420 then
       if gfx.mouse_x<140 then must(c:ab(false)); stage_label="Original (nicht lautheitsangepasst)"
       elseif gfx.mouse_x<280 then must(c:ab(true)); stage_label="Korrektur (nicht lautheitsangepasst)"
       else R.OnStopButtonEx(project); must(c:commit()); cleanup(); gfx.quit(); return false end
     end
   end
   run_pressed=clicked
   gfx.set(0.94,0.94,0.94); gfx.rect(0,0,gfx.w,gfx.h,1)
   gfx.set(0.12,0.12,0.12); gfx.setfont(1,"Arial",18)
   gfx.x=12; gfx.y=12; gfx.drawstr(stage_label or "Korrektur: Prototyp")
   gfx.x=12; gfx.y=45; gfx.drawstr("REAPER-Wiedergabe manuell starten. Schliessen = Ruecknahme.")
   for i,label in ipairs({"Original","Korrektur","Behalten"}) do
     gfx.set(0.82,0.86,0.9); gfx.rect((i-1)*140+4,80,132,40,1)
     gfx.set(0.1,0.1,0.1); gfx.x=(i-1)*140+14; gfx.y=90; gfx.drawstr(label)
   end
   gfx.update(); return true
 end
 if R.EnumProjects(-1,"")~=project then error("Projekt gewechselt") end
 local p=R.GetPlayPositionEx(project)
 if R.GetPlayState()~=1 then
   if R.time_precise()-starttime>1 then error("Wiedergabe unterbrochen") end
   return true
 end
 if lastpos and (p<lastpos-0.03 or p-lastpos>0.5) then error("Wiedergabeposition gesprungen") end
 lastpos=p
 if R.time_precise()-starttime>z-a+5 then error("Zeitlimit") end
 if p<z then must(c:poll()); return true end
 stop()
 if stage=="baseline" then
   local plan=must(c:apply())
   if #plan==0 then msg("Keine Korrektur berechnet."); cleanup(); return false end
   must(c:verify_start()); stage="verify"; begin()
 else
   local result=must(c:verify_finish(verify.compare))
   if not result.accepted then msg(result.report); cleanup(); return false end
   stage="preview"; gfx.init("Mix Intelligence 0.1.5-dev",650,150)
 end
 return true
end
local function tick()
 local ok,again=xpcall(run,debug.traceback)
 if not ok then cleanup(); msg(again); return end
 if again then R.defer(tick) end
end
local ok,err=xpcall(function() must(c:prepare()); begin(); R.defer(tick) end,debug.traceback)
if not ok then cleanup(); msg(err) end
