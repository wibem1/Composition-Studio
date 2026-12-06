"""Generate the unlabelled two-track MIDI fixture using Python stdlib only."""
import json, struct, pathlib
root = pathlib.Path(__file__).parent
data = json.loads((root / "twinkle-input.json").read_text(encoding="utf-8"))
def vlq(v):
    a=[v&127]
    while v>>7:
        v>>=7
        a.insert(0,(v&127)|128)
    return bytes(a)
def track(events):
    out=b""; prev=0
    for tick,priority,event in sorted(events):
        out+=vlq(tick-prev)+event; prev=tick
    out+=b"\x00\xff\x2f\x00"
    return b"MTrk"+struct.pack(">I",len(out))+out
def meta(t,s):
    return bytes([255,t])+vlq(len(s))+s
def note(events,ch,p,start,end,velocity):
    events.extend([(int(start*480),1,bytes([144+ch,p,velocity])),(int(end*480),0,bytes([128+ch,p,0]))])
mel=[(0,-2,meta(3,b"Vocal melody")),(0,-1,bytes([192,0]))]
for n in data["notes"]: note(mel,0,n["pitch"],n["start"],n["stop"],80)
piano=[(0,-2,meta(3,b"Piano accompaniment")),(0,-1,bytes([193,0]))]
chords=[[48,55,64],[48,55,64],[53,57,65],[48,55,64],[55,59,65],[55,59,62],[55,59,65],[55,59,62],[48,55,64],[48,55,64],[53,57,65],[48,55,64]]
# Two half-bar harmony choices per phrase as needed; final cadences resolve to C.
halves=[[48,55,64],[48,55,64],[53,57,65],[48,55,64],
[53,57,65],[48,55,64],[55,59,65],[48,55,64],
[48,55,64],[53,57,65],[48,55,64],[55,59,62],
[48,55,64],[53,57,65],[48,55,64],[55,59,62],
[48,55,64],[48,55,64],[53,57,65],[48,55,64],
[53,57,65],[48,55,64],[55,59,65],[48,55,64]]
for i,ch in enumerate(halves):
    for pitch in ch: note(piano,1,pitch,i*2,i*2+1.85,52)
conductor=[(0,0,meta(81,(600000).to_bytes(3,"big"))),(0,1,meta(88,bytes([4,2,24,8])))]
midi=b"MThd"+struct.pack(">IHHH",6,1,3,480)+track(conductor)+track(mel)+track(piano)
if __name__=="__main__":
    (root/"twinkle.mid").write_bytes(midi)
