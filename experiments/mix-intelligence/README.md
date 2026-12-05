# Mix Intelligence 0.1.4-dev – untested development candidate

Standalone experiment, not part of Composition Studio update. Not approved for use on original projects.

Manual installation for future host validation: place MI Meter.jsfx and MI Cut.jsfx under REAPER resource path Effects/Mix Intelligence/; keep Mix Intelligence.lua, core.lua, receiver.lua, controller.lua and verify.lua together under Scripts/Mix Intelligence/. Register Mix Intelligence.lua in REAPER Actions. Do not start before safety review and automated tests.

Use a project copy, stop playback, disable repeat, select 2–32 eligible flat stereo tracks with neutral pan/width and no sends or automation, select a 3–60 s time range. First selected track in project order is protected. The entrypoint attempts two passes and shows a bypass preview if the measured reduction passes conservative gates. Close/Escape rejects; Behalten retains only added correction FX. No automatic project save.

Limitations: a single correction pass, no true iterative retry, no loudness matching, approximate filterbank, no master/other-track analysis, no AI model, no native tests. Matching band energy is not perceptual evidence. Transport/FX mutation and failure cleanup require further testing. Current code is not an installable release.

Offline tests from repo root: lua experiments/mix-intelligence/test_core.lua; lua experiments/mix-intelligence/test_receiver.lua; lua experiments/mix-intelligence/test_verify.lua. Also syntax-check every Lua file individually with luac -p. JSFX syntax and native behavior require REAPER.
