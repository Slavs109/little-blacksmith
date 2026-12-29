"""Original environmental ambience: wind, creek and sparse synthetic birds.
No samples, melody, outside recordings or copyrighted content.
Periodic Fourier-domain noise gives a mathematically seamless 24s loop."""
import numpy as np, wave, pathlib, hashlib, json
RATE=24000;SECONDS=24;N=RATE*SECONDS
rng=np.random.default_rng(114207)
f=np.fft.rfftfreq(N,1/RATE);t=np.arange(N)/RATE
def noise_band(low,high):
    x=rng.normal(size=N);x=np.fft.rfft(x)
    filt=(1-np.exp(-(f/max(low,1))**2))*np.exp(-(f/high)**2)
    y=np.fft.irfft(x*filt,n=N)
    return y/max(np.std(y),1e-8)
def edge_envelope(n):
    q=np.linspace(0,1,n,endpoint=False);return np.sin(np.pi*q)**2
wind=(.58+.13*np.sin(2*np.pi*t/12)+.16*np.sin(2*np.pi*t/8))*noise_band(45,700)*.020
creek=noise_band(320,2600)*.010*(.75+.18*np.sin(2*np.pi*t/6))
left=wind+creek+noise_band(90,1800)*.003
right=wind+creek+noise_band(90,1800)*.003
for offset,base,pan in [(3.1,2850,-.7),(3.48,3210,-.6),(9.1,2290,.65),(9.37,2600,.6),(17.2,3120,-.2),(17.52,2870,-.25),(21.1,2410,.72)]:
    length=.115+float(rng.random())*.09;n=int(RATE*length);u=np.arange(n)/RATE
    phase=2*np.pi*(base*u+(320.0/length)*u*u*.5+46.0*np.sin(2*np.pi*8*u)/(2*np.pi*8))
    chirp=(np.sin(phase)+.11*np.sin(phase*2.01))*edge_envelope(n)*.021
    start=int(offset*RATE); left[start:start+n]+=chirp*(1-pan*.48);right[start:start+n]+=chirp*(1+pan*.48)
audio=np.stack([left,right],axis=1);audio*=min(1.0,.13/max(abs(audio).max(),1e-8))
out=pathlib.Path("audio/forest_ambience.wav")
with wave.open(str(out),"wb") as w:w.setnchannels(2);w.setsampwidth(2);w.setframerate(RATE);w.writeframes((audio*32767).astype("<i2").tobytes())
print(json.dumps({"seconds":SECONDS,"rate":RATE,"peak":float(abs(audio).max()),"rms":float(np.sqrt(np.mean(audio**2))),"loop_boundary_difference":float(np.max(abs(audio[0]-audio[-1]))),"sha256":hashlib.sha256(out.read_bytes()).hexdigest()}))
