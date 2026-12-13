-- Run the actual range editor in native ReaImGui with a real ReaSynth target.
return function(source, finish)
  local R = reaper
  local context = R.ImGui_CreateContext("Event Modulation range probe")
  local entered, sliders, rectangles, point, click, captions
  local api=setmetatable({
    ImGui_SliderDouble=function(ctx,id,value,min,max,format,...)
      local changed,current=R.ImGui_SliderDouble(ctx,id,value,min,max,format,...)
      if id:match("^##range_") then
        assert(min==0 and max==100 and format=="%.1f %%","Range sliders do not share the percent scale")
        sliders[id]=value
        if entered[id]~=nil then return true,entered[id] end
      end
      return changed,current
    end,
    ImGui_DrawList_AddRectFilled=function(dl,x1,y1,x2,y2,...)
      rectangles[#rectangles+1]={x1,x2}
      return R.ImGui_DrawList_AddRectFilled(dl,x1,y1,x2,y2,...)
    end,
    ImGui_DrawList_AddCircleFilled=function(dl,x,...)
      point=x
      return R.ImGui_DrawList_AddCircleFilled(dl,x,...)
    end,
    ImGui_TextWrapped=function(ctx,caption)
      captions[#captions+1]=caption
      return R.ImGui_TextWrapped(ctx,caption)
    end,
    ImGui_Button=function(ctx,label,...)
      local pressed=R.ImGui_Button(ctx,label,...)
      return label==click or pressed
    end,
  },{__index=R})
  local function near(actual,expected)
    assert(type(actual)=="number" and math.abs(actual-expected)<.001,
      string.format("Expected %.5f, got %s",expected,tostring(actual)))
  end
  local project=R.EnumProjects(-1,"")
  assert(R.CountTracks(project)==0,"Expected an empty REAPER project")
  R.InsertTrackAtIndex(0,true)
  local track=assert(R.GetTrack(project,0))
  R.SetOnlyTrackSelected(track)
  local fx=R.TrackFX_AddByName(track,"VSTi: ReaSynth (Cockos)",false,-1)
  assert(fx>=0,"ReaSynth did not load")
  local _,name=R.TrackFX_GetFXName(track,fx)
  assert(name:find("ReaSynth",1,true),name)
  local env=setmetatable({reaper=api,ctx=context,vocal_view={}},{__index=_G})
  assert(loadfile(source,"t",env))()
  local s=assert(env.vocal_view.event.live)
  s.refresh()
  local parameter
  for i,t in ipairs(s.targets) do
    if t.pn:lower()=="square mix" then s.target=i;parameter=t.p;break end
  end
  assert(parameter,"Could not find ReaSynth Square mix")
  s.absolute,s.low,s.high=.4,.05,.1
  assert(R.TrackFX_SetParamNormalized(track,fx,parameter,.63))

  local function draw(values,button)
    entered,sliders,rectangles,point,click,captions=values or {},{},{},nil,button,{}
    R.ImGui_SetNextWindowSize(context,380,800,R.ImGui_Cond_Always())
    local visible=R.ImGui_Begin(context,"Native range controls")
    assert(visible,"ReaImGui window is not visible")
    local ok,err=xpcall(s.draw,debug.traceback)
    R.ImGui_End(context)
    assert(ok,err)
    assert(sliders["##range_low"] and sliders["##range_base"] and sliders["##range_high"],s.status)
  end
  local function fitted()
    assert(#rectangles==2,"Expected a rail and highlighted interval")
    local left,right=table.unpack(rectangles[1])
    local lo,hi=table.unpack(rectangles[2])
    near((lo-left)/(right-left),.35)
    near((hi-left)/(right-left),.50)
    near((point-left)/(right-left),.63)
    near(sliders["##range_low"],35)
    near(sliders["##range_base"],40)
    near(sliders["##range_high"],50)
  end

  local checks={
    function() draw();fitted() end,
    function() draw({["##range_low"]=95});near(s.low,0) end,
    function() draw({["##range_high"]=5});near(s.high,0) end,
    function() draw();assert(#rectangles==1,"Zero-width range was highlighted") end,
    function() draw({["##range_low"]=35,["##range_high"]=50});near(s.low,.05);near(s.high,.1) end,
    function()
      draw(nil,"Echtzeitverknüpfung erstellen")
      local m=assert(s.matrix()[1],s.status)
      near(m.base,.4);near(m.low,.05);near(m.high,.10)
    end,
    function()
      draw({["##range_high"]=60})
      near(s.high,.20)
      near(s.matrix()[1].high,.10)
    end,
    function()
      draw({["##range_base"]=55})
      near(s.absolute,.55)
      near(s.high,.20)
      local m=s.matrix()[1]
      near(m.base,.55);near(m.high,.10)
    end,
    function()
      draw(nil,"Änderungen übernehmen")
      assert(table.concat(captions):find("Vorschau",1,true),"Unapplied interval was not marked as preview")
      local m=s.matrix()[1]
      near(m.base-m.low,.50);near(m.base+m.high,.75)
    end,
  }
  local frame=1
  local function tick()
    local ok,err=xpcall(checks[frame],debug.traceback)
    if not ok then finish(false,err);return end
    frame=frame+1
    if frame<=#checks then R.defer(tick)
    else finish(true,"Native ReaImGui and ReaSynth: range and live position, crossing limits, zero width, draft and applied limits passed") end
  end
  R.defer(tick)
end
