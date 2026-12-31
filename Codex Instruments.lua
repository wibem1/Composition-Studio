return function(R, W, decode, dir)
  local M = {}
  local bindingKey = "P_EXT:CompositionStudioInstrumentV1"
  local catalog
  local function identifier(s)
    assert(type(s) == "string" and #s <= 80 and s:match("^[a-z0-9][a-z0-9_.-]*$"), "Ungültige Profil-ID oder Artikulation")
    return s
  end
  local function number(n, lo, hi, integer)
    assert(type(n) == "number" and n >= lo and n <= hi and (not integer or n % 1 == 0), "Zahl außerhalb des erlaubten Bereichs")
    return n
  end
  local function list(t, maximum)
    assert(type(t) == "table" and #t >= 1 and #t <= maximum, "Ungültige Listengröße")
    for k in pairs(t) do number(k, 1, #t, true) end
    return t
  end
  local function label(s)
    assert(type(s) == "string" and #s <= 120 and s:match("%S") and not s:find("%c") and utf8.len(s), "Ungültiger Name")
    return s
  end

  local function profiles()
    local items, errors = {}, {}
    for _, folder in ipairs({dir .. "InstrumentProfiles/", R.GetResourcePath() .. "/CompositionStudioInstrumentProfiles/"}) do
      for i = 0, 511 do
        local file = R.EnumerateFiles(folder, i)
        if not file then break end
        if file:match("^[%w_.-]+%.json$") then
          local ok, err = pcall(function()
            local f = assert(io.open(folder .. file, "rb"))
            local raw = f:read(65537)
            f:close()
            assert(raw and #raw <= 65536, "Profil zu groß oder leer")
            local p = decode(raw)
            assert(p.schemaVersion == 1, "Unbekannte Profil-Schemaversion")
            identifier(p.id)
            number(p.version, 1, 9999, true)
            label(p.name)
            local key = p.id .. "@" .. p.version
            local duplicate = items[key] ~= nil
            if duplicate then items[key] = false end
            assert(not duplicate, "Doppelte Profilversion")
            if p.kind == "instrument" then
              label(p.fxName)
              assert(type(p.catalogIdent) == "string" and #p.catalogIdent > 0 and #p.catalogIdent <= 1024, "Katalogkennung fehlt")
              assert(type(p.fxIdent) == "string" and #p.fxIdent > 0 and #p.fxIdent <= 1024, "FX-Kennung fehlt")
              assert(p.setup == "default" or p.setup == "existing" or p.setup == "preset", "Unbekannte Einrichtung")
              if p.setup == "preset" then label(p.preset) end
            else
              assert(p.kind == "mapping", "Unbekannter Profiltyp")
              identifier(p.instrumentId)
              number(p.instrumentVersion, 1, 9999, true)
              label(p.kit)
              for role, articulations in pairs(p.roles) do
                identifier(role)
                for articulation, note in pairs(articulations) do
                  identifier(articulation)
                  number(note.pitch, 0, 127, true)
                  number(note.channel, 1, 16, true)
                end
              end
            end
            items[key] = {profile = p, raw = raw}
          end)
          if not ok then errors[#errors + 1] = file .. ": " .. tostring(err) end
        end
      end
    end
    return items, errors
  end

  local function available(refresh)
    if refresh or not catalog then
      catalog = {}
      for i = 0, 19999 do
        local ok, name, ident = R.EnumInstalledFX(i)
        if not ok then break end
        catalog[#catalog + 1] = {name = name, ident = ident}
      end
    end
    return catalog
  end

  local function basename(ident)
    return ident and ident:match("[^/\\]+$")
  end
  local function matches(p, fx)
    return fx.name == p.fxName and basename(fx.ident) == p.catalogIdent
  end
  local function identity(track, fx)
    local ok, ident = R.TrackFX_GetNamedConfigParm(track, fx, "fx_ident")
    return ok and basename(ident) or nil
  end
  local function instances()
    local all = {}
    for i = 0, R.CountTracks(0) - 1 do
      local track = R.GetTrack(0, i)
      for fx = 0, R.TrackFX_GetCount(track) - 1 do
        all[#all + 1] = {
          track = track, fx = fx, trackGuid = R.GetTrackGUID(track),
          fxGuid = R.TrackFX_GetFXGUID(track, fx), ident = identity(track, fx),
          enabled = R.TrackFX_GetEnabled(track, fx) and not R.TrackFX_GetOffline(track, fx),
        }
      end
    end
    return all
  end
  local function source(all, ref, ident)
    local found
    for _, fx in ipairs(all) do
      if fx.trackGuid == ref.trackGuid and fx.fxGuid == ref.fxGuid then
        assert(not found, "FX-Instanz mehrdeutig")
        found = fx
      end
    end
    assert(found and found.enabled and found.ident == ident, "FX-Quelle fehlt, ist deaktiviert oder hat eine andere Identität")
    return found
  end

  function M.inventory(query)
    local installed, all = available(true), instances()
    local items, errors = profiles()
    local instruments, mappings, bindings, fxCatalog, loaded = {}, {}, {}, {}, {}
    for _, entry in pairs(items) do
      if entry then
        local p = entry.profile
        if p.kind == "instrument" then
          local count = 0
          for _, fx in ipairs(installed) do if matches(p, fx) then count = count + 1 end end
          instruments[#instruments + 1] = {profile = p, catalogMatches = count}
        else
          mappings[#mappings + 1] = p
        end
      end
    end
    for _, fx in ipairs(all) do
      local _, name = R.TrackFX_GetFXName(fx.track, fx.fx, "")
      loaded[#loaded + 1] = {trackGuid = fx.trackGuid, fxGuid = fx.fxGuid, ident = fx.ident, name = name, enabled = fx.enabled}
    end
    for i = 0, R.CountTracks(0) - 1 do
      local track = R.GetTrack(0, i)
      local guid = R.GetTrackGUID(track)
      local ok, raw = R.GetSetMediaTrackInfo_String(track, bindingKey, "", false)
      if ok and raw ~= "" then
        local valid, binding = pcall(decode, raw)
        if valid and type(binding) == "table" and type(binding.instrument) == "table" then
          local resolved = binding.trackGuid == guid and pcall(source, all, binding, binding.instrument.fxIdent)
          bindings[#bindings + 1] = {binding = binding, resolved = resolved}
        else
          errors[#errors + 1] = "Ungültige Projektbindung " .. guid
        end
      end
    end
    local offset = number(query.offset or 0, 0, 20000, true)
    local limit = number(query.limit or 100, 1, 250, true)
    assert(query.filter == nil or type(query.filter) == "string" and #query.filter <= 120, "Ungültiger FX-Filter")
    local filter = (query.filter or ""):lower()
    local count = 0
    for _, fx in ipairs(installed) do
      if fx.name:lower():find(filter, 1, true) then
        count = count + 1
        if count > offset and #fxCatalog < limit then fxCatalog[#fxCatalog + 1] = fx end
      end
    end
    return {instruments = instruments, mappings = mappings, bindings = bindings, instances = loaded,
            catalog = fxCatalog, totalMatches = count, nextOffset = count > offset + limit and offset + limit or nil,
            profileErrors = errors}
  end

  local function tempoMap()
    local numerator, denominator, tempo = R.TimeMap_GetTimeSigAtTime(0, 0)
    local markers = {{tempo, numerator, denominator}}
    for i = 0, R.CountTempoTimeSigMarkers(0) - 1 do
      local ok, time, measure, beat, bpm, num, den, linear = R.GetTempoTimeSigMarker(0, i)
      assert(ok, "Tempo-Map konnte nicht gelesen werden")
      markers[#markers + 1] = {time, measure, beat, bpm, num, den, linear}
    end
    return markers
  end

  local function profile(items, ref, kind, expected)
    local version = number(ref.version, 1, 9999, true)
    local entry = items[identifier(ref.id) .. "@" .. version]
    assert(entry and entry.profile.kind == kind, "Profil fehlt oder ist mehrdeutig: " .. ref.id)
    assert(not expected or expected == entry.raw, "Profil seit Vorschau geändert: " .. ref.id)
    return entry.profile, entry.raw
  end

  local function plan(data)
    local items = profiles()
    local all, installed = instances(), available(true)
    local start = number(data.startQN, 0, 1000000)
    local finish = number(data.endQN, start + 0.001, 1000000)
    local hits = list(data.hits, 4000)
    local jobs, preview = {}, {}
    for index, target in ipairs(list(data.targets, 2)) do
      local p, instrumentRaw = profile(items, target.instrument, "instrument", target.instrumentRaw)
      local map, mappingRaw = profile(items, target.mapping, "mapping", target.mappingRaw)
      assert(map.instrumentId == p.id and map.instrumentVersion == p.version, "Mapping passt nicht zum Instrumentenprofil")
      local job = {target = target, instrument = p, mapping = map, notes = {}}
      label(target.name)
      assert(target.muted == nil or type(target.muted) == "boolean", "Ungültiger Mute-Status")
      if target.source then
        job.source = source(all, target.source, p.fxIdent)
      else
        assert(p.setup ~= "existing", "Für dieses Kit wird eine eingerichtete FX-Quellinstanz benötigt")
        local count = 0
        for _, fx in ipairs(installed) do if matches(p, fx) then count = count + 1 end end
        assert(count == 1, "Plugin fehlt oder Katalogeintrag ist mehrdeutig: " .. p.fxName)
      end
      target.instrumentRaw, target.mappingRaw = instrumentRaw, mappingRaw
      local lanes = {}
      for i, hit in ipairs(hits) do
        local role, art = identifier(hit.role), identifier(hit.articulation)
        local mapped = map.roles[role] and map.roles[role][art]
        assert(mapped, "Artikulation fehlt in " .. map.name .. ": " .. role .. "." .. art)
        local at = number(hit.atQN, start, finish)
        local duration = number(hit.durationQN, 0.000001, finish - at)
        local velocity = number(hit.velocity, 1, 127, true)
        local note = {at = at, finish = at + duration, pitch = mapped.pitch, channel = mapped.channel - 1,
                      velocity = velocity, label = role .. "." .. art}
        job.notes[i] = note
        local key = note.channel .. ":" .. note.pitch
        lanes[key] = lanes[key] or {}
        lanes[key][#lanes[key] + 1] = note
      end
      for key, lane in pairs(lanes) do
        table.sort(lane, function(a, b) return a.at < b.at end)
        for i = 2, #lane do assert(lane[i].at >= lane[i-1].finish, "Überlappende MIDI-Noten: " .. key) end
      end
      preview[index] = ("%s · %s · %s · %d Schläge%s"):format(target.name, p.name, map.kit, #hits, target.muted and " · stumm" or "")
      local names = {}
      for _, note in ipairs(job.notes) do names[note.label] = note end
      local assignments = {}
      for name, note in pairs(names) do
        assignments[#assignments + 1] = ("%s → %d (K%d)"):format(name, note.pitch, note.channel + 1)
      end
      table.sort(assignments)
      local velocities, timing = {}, {}
      for i = 1, math.min(8, #job.notes) do
        local n = job.notes[i]
        timing[i] = ("%g/%s/%d"):format(n.at, n.label, n.velocity)
      end
      for _, n in ipairs(job.notes) do velocities[#velocities + 1] = n.velocity end
      preview[index] = preview[index] .. "\n" .. table.concat(assignments, ", ") ..
        ("\nVelocity %d–%d · QN/Artikulation/Velocity: %s"):format(
          math.min(table.unpack(velocities)), math.max(table.unpack(velocities)), table.concat(timing, ", "))
      jobs[index] = job
    end
    return jobs, ("QN %g–%g · neue Instrumentenspuren\n"):format(start, finish) .. table.concat(preview, "\n")
  end

  function M.offer(q, project)
    local data = {startQN = q.startQN, endQN = q.endQN, hits = q.hits, targets = q.targets}
    local _, summary = plan(data)
    data.tempo = tempoMap()
    W.offer("instrument_setup", W.encode(data), {request = summary, workflow_provider = "codex",
      workflow_model = "extern", codexId = q.requestId, codexProject = project, codexSummary = summary})
  end

  function M.apply(record)
    local _, project = R.GetProjExtState(0, "CompositionStudio", "WorkflowProjectIdV1")
    assert(record.state == "ready" and record.codexProject == project and R.GetPlayState() == 0,
           "Projekt prüfen und Wiedergabe stoppen")
    local data = decode(record.payload)
    assert(W.encode(data.tempo) == W.encode(tempoMap()), "Tempo-Map seit Vorschau geändert")
    local jobs = plan(data)
    local created, result = {}, {}
    R.Undo_BeginBlock2(0)
    local ok, err = xpcall(function()
      for _, job in ipairs(jobs) do
        local index = R.CountTracks(0)
        R.InsertTrackAtIndex(index, false)
        local track = assert(R.GetTrack(0, index), "Spur konnte nicht erstellt werden")
        created[#created + 1] = track
        local target, p = job.target, job.instrument
        assert(R.GetSetMediaTrackInfo_String(track, "P_NAME", target.name, true))
        assert(R.SetMediaTrackInfo_Value(track, "B_MUTE", target.muted and 1 or 0))
        local fx
        if job.source then
          R.TrackFX_CopyToTrack(job.source.track, job.source.fx, track, 0, false)
          fx = 0
        else
          fx = R.TrackFX_AddByName(track, p.fxName, false, -1)
        end
        assert(fx >= 0 and identity(track, fx) == p.fxIdent and R.TrackFX_GetEnabled(track, fx)
               and not R.TrackFX_GetOffline(track, fx), "Plugin konnte nicht eindeutig geladen werden: " .. p.fxName)
        local instrument, value = R.TrackFX_GetNamedConfigParm(track, fx, "is_instrument")
        assert(instrument and value == "1", "FX ist kein Instrument")
        if not job.source and p.setup == "preset" then
          assert(R.TrackFX_SetPreset(track, fx, p.preset), "Kit-Preset konnte nicht geladen werden: " .. p.preset)
        end
        local item = assert(R.CreateNewMIDIItemInProj(track, data.startQN, data.endQN, true))
        local take = assert(R.GetActiveTake(item))
        assert(R.GetSetMediaItemTakeInfo_String(take, "P_NAME", target.name, true))
        local labels = {}
        local ticks = {}
        for _, note in ipairs(job.notes) do
          local first = R.MIDI_GetPPQPosFromProjQN(take, note.at)
          local last = R.MIDI_GetPPQPosFromProjQN(take, note.finish)
          first, last = math.floor(first + 0.5), math.floor(last + 0.5)
          assert(last > first, "Note kürzer als ein MIDI-Tick")
          local key = note.channel .. ":" .. note.pitch
          ticks[#ticks + 1] = {first = first, last = last, note = note, key = key}
          labels[key] = labels[key] or {}
          labels[key][note.label] = true
        end
        table.sort(ticks, function(a, b) return a.first < b.first end)
        local ends = {}
        for _, t in ipairs(ticks) do
          local n = t.note
          assert(not ends[t.key] or t.first >= ends[t.key], "Notenkollision nach PPQ-Umrechnung")
          ends[t.key] = t.last
          assert(R.MIDI_InsertNote(take, false, false, t.first, t.last, n.channel, n.pitch, n.velocity, true))
          if labels[t.key] then
            local names = {}
            for name in pairs(labels[t.key]) do names[#names + 1] = name end
            table.sort(names)
            assert(R.SetTrackMIDINoteNameEx(0, track, n.pitch, n.channel, table.concat(names, " / ")))
            labels[t.key] = nil
          end
        end
        R.MIDI_Sort(take)
        local read, count = R.MIDI_CountEvts(take)
        assert(read and count == #job.notes, "MIDI-Rücklesung abweichend")
        local expected = {}
        for _, t in ipairs(ticks) do expected[t.key .. ":" .. t.first] = t end
        for i = 0, count - 1 do
          local exists, _, muted, first, last, channel, pitch, velocity = R.MIDI_GetNote(take, i)
          local t = expected[channel .. ":" .. pitch .. ":" .. math.floor(first)]
          assert(exists and not muted and t and first % 1 == 0 and last == t.last and velocity == t.note.velocity, "MIDI-Rücklesung abweichend")
          expected[t.key .. ":" .. first] = nil
        end
        local guid = R.GetTrackGUID(track)
        local _, itemGuid = R.GetSetMediaItemInfo_String(item, "GUID", "", false)
        local binding = {schemaVersion = 1, trackGuid = guid, fxGuid = assert(R.TrackFX_GetFXGUID(track, fx)),
                         itemGuid = itemGuid, instrument = p, mapping = job.mapping}
        local raw = W.encode(binding)
        assert(R.GetSetMediaTrackInfo_String(track, bindingKey, raw, true))
        local _, saved = R.GetSetMediaTrackInfo_String(track, bindingKey, "", false)
        assert(saved == raw, "Projektbindung konnte nicht gespeichert werden")
        result[#result + 1] = {trackGuid = guid, fxGuid = binding.fxGuid, itemGuid = itemGuid, noteCount = count}
      end
    end, debug.traceback)
    if not ok then
      for i = #created, 1, -1 do R.DeleteTrack(created[i]) end
    end
    R.Undo_EndBlock2(0, ok and "Composition Studio – Instrumente einrichten" or "Composition Studio – Instrumenteneinrichtung abgebrochen", -1)
    R.UpdateArrange()
    assert(ok, err)
    record.instrumentResult = result
    return true
  end

  return M
end
