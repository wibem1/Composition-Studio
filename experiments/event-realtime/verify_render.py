import sys, wave, struct, statistics
with wave.open(sys.argv[1], 'rb') as f:
    assert f.getframerate() == 48000
    assert f.getnchannels() == 2
    width=f.getsampwidth()
    assert width in (2,3,4), width
    data=f.readframes(f.getnframes())
def mean(a,b):
    start=int(a*48000); end=int(b*48000)
    assert len(data)>=end*2*width
    return statistics.mean(int.from_bytes(data[i:i+width],'little',signed=True)/(2**(8*width-1)) for i in range(start*2*width,end*2*width,2*width))
values=[mean(.5,1),mean(1.75,2.25),mean(3,3.5)]
print('Measured amplitudes:',values)
for actual,velocity in zip(values,(32,96,127)):
    assert abs(actual-.5*velocity/127)<.035,(actual,velocity)
print('PASS: linked velocity reflected in real REAPER render')
