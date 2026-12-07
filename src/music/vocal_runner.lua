local vocal_runner = (function()
-- Vocal Alignment 0.1.6-dev: staged provider adapter, no host mutation.
local R={version="0.1.6-dev"}
-- provider(request) returns decoded response or nil,error.
-- All approval and provider selection remain with the caller.
function R.prepare(L,P,A,provider,notes,text,language)
 local pending, err = R.begin(L, notes, text, language)
 if not pending then return nil, err end
 local raw
 raw, err = provider(pending.request)
 if not raw then return nil, err end
 pending, err = R.accept_lyrics(L, P, A, pending, raw)
 if not pending then return nil, err end
 raw, err = provider(pending.request)
 if not raw then return nil, err end
 return R.accept_anchors(A, pending, raw)
end
function R.finish(A,M,provider,prepared,confirmed)
 local req,e=A.assignment_request(prepared.request,prepared.anchors,confirmed)
 if not req then return nil,e end
 local raw;raw,e=provider(req);if not raw then return nil,e end
 return A.assignments(M,req,raw)
end
-- The host can submit each returned request through its asynchronous job queue.
-- A pending value belongs to one job and one selected voice.
function R.begin(L, notes, text, language)
 local request, err = L.request(text, language)
 if not request then return nil, err end
 return {request=request, notes=notes}
end

function R.accept_lyrics(L, P, A, pending, response)
 local lyrics, err = L.accept(pending.request, response)
 if not lyrics then return nil, err end
 local request
 request, err = A.request(P, pending.notes, lyrics.syllables)
 if not request then return nil, err end
 return {request=request, lyric_review=lyrics.review}
end

function R.accept_anchors(A, pending, response)
 local anchors, err = A.anchors(pending.request, response)
 if not anchors then return nil, err end
 return {request=pending.request, anchors=anchors, lyric_review=pending.lyric_review}
end

return R
end)()
-- BEGIN MODULE EXPORTS
return {vocal_runner=vocal_runner}
