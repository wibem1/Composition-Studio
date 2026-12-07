local vocal_export = (function()
 local codec = (function()
-- Standard MIDI file for reviewed vocal lines on their shared project timeline.
local Export = {version = "0.1.6-dev"}

local function vlq(value)
    local bytes = string.char(value & 127)
    value = value >> 7
    while value > 0 do
        bytes = string.char((value & 127) | 128) .. bytes
        value = value >> 7
    end
    return bytes
end

local function meta(kind, payload)
    return string.char(255, kind) .. vlq(#payload) .. payload
end

local function integer(value, low, high)
    return type(value) == "number" and value >= low and value <= high and value % 1 == 0
end

local function track(events)
    table.sort(events, function(a, b)
        if a.tick ~= b.tick then return a.tick < b.tick end
        if a.priority ~= b.priority then return a.priority < b.priority end
        return a.sequence < b.sequence
    end)
    local previous, bytes = 0, {}
    for _, event in ipairs(events) do
        local delta = event.tick - previous
        if delta > 0x0FFFFFFF then return nil, "MIDI delta exceeds SMF limit" end
        bytes[#bytes + 1] = vlq(delta) .. event.data
        previous = event.tick
    end
    bytes[#bytes + 1] = "\0" .. meta(47, "")
    local data = table.concat(bytes)
    return "MTrk" .. string.pack(">I4", #data) .. data
end

local function add(events, tick, priority, data)
    events[#events + 1] = {tick = tick, priority = priority, sequence = #events + 1, data = data}
end

local function lyric_for(voice, assignment)
    if assignment.kind == "melisma" then return "-" end
    local syllable = voice.syllables[assignment.syllable]
    if type(syllable) == "string" then return syllable end
    if not syllable then return nil end
    local word_index = syllable.word
    if not word_index then return syllable.text end
    local previous = voice.syllables[assignment.syllable - 1]
    if previous and previous.word == word_index then return "+" end
    local pieces = {}
    for _, part in ipairs(voice.syllables) do
        if part.word == word_index then pieces[#pieces + 1] = part.text end
    end
    return table.concat(pieces)
end

function Export.performance_stop(note, next_note, assignment, next_assignment, syllables, ppq, same_phrase)
    if not same_phrase or not next_note or not assignment or not next_assignment then return note.stop end
    local continues = next_assignment.kind == "melisma"
        and assignment.syllable == next_assignment.syllable
    if not continues and assignment.kind == "syllable" and next_assignment.kind == "syllable" then
        local current, following = syllables[assignment.syllable], syllables[next_assignment.syllable]
        continues = type(current) == "table" and type(following) == "table"
            and current.word ~= nil and current.word == following.word
    end
    if not continues then return note.stop end
    local gap = next_note.start - note.stop
    local max_gap = math.floor(ppq * 0.20 + 0.5)
    if gap <= 0 or gap > max_gap then return note.stop end
    local articulation = math.max(1, math.floor(ppq / 64 + 0.5))
    return math.max(note.stop, next_note.start - math.min(articulation, math.floor(gap / 2)))
end

-- Caller supplies exact integer ticks in a common PPQ and explicit tempo/meter.
-- Only selected vocal lines are exported. Source items and accompaniment are read-only.
function Export.encode(core, ppq, timing, voices)
    if not integer(ppq, 1, 32767) or #voices == 0 or #voices > 65534 then
        return nil, "invalid MIDI resolution or voice count"
    end
    local conductor = {}
    local hasTempo, hasMeter = false, false
    for _, row in ipairs(timing) do
        if not integer(row.tick, 0, 0xFFFFFFFF) then return nil, "invalid timing tick" end
        if row.tempo then
            if not integer(row.tempo, 1, 0xFFFFFF) then return nil, "invalid MIDI tempo" end
            add(conductor, row.tick, 0, meta(81, string.pack(">I3", row.tempo)))
            hasTempo = hasTempo or row.tick == 0
        end
        if row.numerator or row.denominator_power then
            if not integer(row.numerator, 1, 255) or not integer(row.denominator_power, 0, 7) then
                return nil, "invalid MIDI meter"
            end
            add(conductor, row.tick, 0, meta(88, string.char(row.numerator, row.denominator_power, 24, 8)))
            hasMeter = hasMeter or row.tick == 0
        end
    end
    if not hasTempo or not hasMeter then return nil, "tempo and meter required at tick zero" end
    local first, reason = track(conductor)
    if not first then return nil, reason end
    local chunks = {first}
    for _, voice in ipairs(voices) do
        local ok, errors = core.validate(voice.notes, voice.syllables, voice.anchors, voice.candidate)
        if not ok then return nil, errors end
        if #voice.anchors == 0 then return nil, "voice has no vocal phrases" end
        local events = {}
        add(events, 0, 0, meta(3, voice.name or "Gesang"))
        for index, anchor in ipairs(voice.anchors) do
            for n = anchor.first_note, anchor.last_note do
                local note, assignment = voice.notes[n], voice.candidate[index][n]
                if not integer(note.start, 0, 0xFFFFFFFF) or not integer(note.stop, 1, 0xFFFFFFFF)
                    or not integer(note.pitch, 0, 127) or not integer(note.channel, 0, 15)
                    or not integer(note.velocity, 1, 127) then
                    return nil, "invalid MIDI event at note " .. n
                end
                local lyric = lyric_for(voice, assignment)
                if type(lyric) ~= "string" or lyric == "" then return nil, "empty MIDI lyric" end
                local next_note = n < anchor.last_note and voice.notes[n + 1] or nil
                local next_assignment = n < anchor.last_note and voice.result.candidate[index][n + 1] or nil
                local stop = Export.performance_stop(note, next_note, assignment, next_assignment,
                    voice.syllables, ppq, n < anchor.last_note)
                add(events, note.start, 2, meta(5, lyric))
                add(events, note.start, 3, string.char(0x90 | note.channel, note.pitch, note.velocity))
                add(events, stop, 1, string.char(0x80 | note.channel, note.pitch, 0))
            end
        end
        local chunk
        chunk, reason = track(events)
        if not chunk then return nil, reason end
        chunks[#chunks + 1] = chunk
    end
    return "MThd" .. string.pack(">I4I2I2I2", 6, 1, #chunks, ppq) .. table.concat(chunks)
end

return Export
 end)()
 local export = {}

 local function ticks(qn, resolution)
  local scaled = qn*resolution
  local rounded = math.floor(scaled+0.5)
  if rounded<0 or math.abs(scaled-rounded)>1e-6 then return nil end
  return rounded
 end

 function export.encode(voices, timing)
  local resolutions = {960, 256, 9600, 15360, 30720, 32000}
  for _, resolution in ipairs(resolutions) do
   local lines, map, exact = {}, {}, true
   for _, voice in ipairs(voices) do
    if voice.result then
     local line={name=voice.name,notes={},anchors=voice.prepared.anchors,
      syllables=voice.prepared.request.syllables,candidate=voice.result.candidate}
     for i, n in ipairs(voice.notes) do
      local first,last=ticks(n.start,resolution),ticks(n.stop,resolution)
      if not first or not last then exact=false; break end
      line.notes[i]={start=first,stop=last,pitch=n.pitch,velocity=n.velocity,channel=n.channel}
     end
     lines[#lines+1]=line
    end
   end
   for _, event in ipairs(timing) do
    local tick=ticks(event.qn,resolution)
    if not tick then exact=false; break end
    map[#map+1]={tick=tick,tempo=event.tempo,numerator=event.numerator,denominator_power=event.denominator_power}
   end
   if exact then
    if #lines==0 then return nil,"Keine Stimme hat eine fertige Zuordnung." end
    return codec.encode(vocal_core,resolution,map,lines)
   end
  end
  return nil,"Die Noten oder Taktmarker lassen sich auf dem MIDI-Raster nicht exakt darstellen."
 end

 function export.timing()
  local function marker(at,bpm,n,d)
   local entry={qn=reaper.TimeMap2_timeToQN(0,at),tempo=math.floor(60000000/bpm+0.5)}
   if n>0 and d>0 then
    local power=math.log(d,2)
    if power%1~=0 then return nil end
    entry.numerator,entry.denominator_power=n,power
   end
   return entry
  end
  local n,d,bpm=reaper.TimeMap_GetTimeSigAtTime(0,0)
  local first=marker(0,bpm or reaper.Master_GetTempo(),n,d)
  if not first then return nil,"Die Taktart kann nicht in MIDI gespeichert werden." end
  local timing={first}
  for i=0,reaper.CountTempoTimeSigMarkers(0)-1 do
   local ok,at,_,_,tempo,num,den,linear=reaper.GetTempoTimeSigMarker(0,i)
   if ok and at>=0 then
    if linear then return nil,"MIDI-Export bei kontinuierlichem Tempoverlauf ist noch nicht verfügbar." end
    if at>0 then
     local entry=marker(at,tempo,num,den)
     if not entry then return nil,"Die Taktart kann nicht in MIDI gespeichert werden." end
     timing[#timing+1]=entry
    end
   end
  end
  return timing
 end
 return export
end)()
