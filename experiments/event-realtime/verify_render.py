import sys, wave, statistics
from pathlib import Path
root=Path(sys.argv[1])
windows=[(.4,.6),(.9,1.1),(1.3,1.4),(1.6,1.7),(1.9,2.1),(2.4,2.6),(3,3.5),(3.85,3.95)]
expected=[
 [60/127,67/127,67/127,67/127,67/127,67/127,55/127,55/127],
 [32/127,96/127,96/127,96/127,1,1,64/127,64/127],
 [0,7/12,7/12,7/12,0,0,1,1],
 [0,0,0,0,1,1,0,0],
 [1/3,2/3,1/3,0,1/3,0,1/3,0],
 [0,1,1,1,0,0,0,0],
 None,
 [1,1,1,0,1,0,1,0]
]
for source,targets in enumerate(expected):
    with wave.open(str(root/f'realtime-source-{source}.wav'),'rb') as f:
        assert f.getframerate()==48000 and f.getnchannels()==2
        width=f.getsampwidth()
        assert width in (2,3,4)
        data=f.readframes(f.getnframes())
    vals=[]
    for a,b in windows:
        start=int(a*48000);end=int(b*48000)
        assert len(data)>=end*2*width
        vals.append(statistics.mean(int.from_bytes(data[i:i+width],'little',signed=True)/(2**(8*width-1)) for i in range(start*2*width,end*2*width,2*width))*2)
    print(source,vals)
    if targets is None:
        assert all(-.01<=v<=1.01 for v in vals)
        assert max(vals)-min(vals)>.001, 'random source did not vary'
        for a,b in [(1,2),(2,3),(4,5),(6,7)]:
            assert abs(vals[a]-vals[b])<.015, 'random value changed without note-on'
    else:
        for actual,target in zip(vals,targets):
            assert abs(actual-target)<.035,(source,actual,target)
print('PASS: all eight linked realtime sources in native renders')

for name,base,lo,hi,sensitivity,enabled,reverse in [('range-low',.4,.05,.1,.5,1,0),('range-high',.4,.05,.1,2,1,0),('range-reverse',.4,.05,.1,2,1,1),('zero',.37,0,0,8,1,0),('disabled',.37,.2,.3,8,0,0),('zero-origin',0,0,0,8,1,0)]:
    with wave.open(str(root/(name+'.wav')),'rb') as f:
        width=f.getsampwidth(); data=f.readframes(f.getnframes())
    for (a,b),velocity,gate in zip(windows,expected[1],expected[7]):
        actual=statistics.mean(int.from_bytes(data[i:i+width],'little',signed=True)/(2**(8*width-1)) for i in range(int(a*48000)*2*width,int(b*48000)*2*width,2*width))*2
        signal=min(1,velocity*sensitivity)
        delta=(1-signal if reverse else signal)*(hi+lo)-lo
        target=max(max(0,base-lo),min(min(1,base+hi),base+enabled*gate*delta))
        assert abs(actual-target)<.003,(name,actual,target)
        assert max(0,base-lo)-.001<=actual<=min(1,base+hi)+.001
print('PASS: absolute base, zero depth, disabled state and range measured in native audio')
