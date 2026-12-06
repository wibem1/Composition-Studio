-- Vocal Alignment 0.1.4-dev: staged provider adapter, no host mutation.
local R={version="0.1.4-dev"}
-- provider(request) returns decoded response or nil,error.
-- All approval and provider selection remain with the caller.
function R.prepare(L,P,A,provider,notes,text,language)
 local q,e=L.request(text,language);if not q then return nil,e end
 local raw;raw,e=provider(q);if not raw then return nil,e end
 local lyrics;lyrics,e=L.accept(q,raw);if not lyrics then return nil,e end
 local req;req,e=A.request(P,notes,lyrics.syllables);if not req then return nil,e end
 raw,e=provider(req);if not raw then return nil,e end
 local anchors;anchors,e=A.anchors(req,raw);if not anchors then return nil,e end
 return {request=req,anchors=anchors,lyric_review=lyrics.review}
end
function R.finish(A,M,provider,prepared,confirmed)
 local req,e=A.assignment_request(prepared.request,prepared.anchors,confirmed)
 if not req then return nil,e end
 local raw;raw,e=provider(req);if not raw then return nil,e end
 return A.assignments(M,req,raw)
end
return R
