import mido
from mido import Message, MidiFile, MidiTrack, MetaMessage
TPB=480; BPM=120
N={'C':0,'D':2,'E':4,'F#':6,'G':7,'A':9,'B':11}
def p(n,o): return 12*(o+1)+N[n]
ch=[('G',['G','B','D']),('E',['E','G','B']),('C',['C','E','G']),('D',['D','F#','A']),
    ('G',['G','B','D']),('E',['E','G','B']),('A',['A','C','E']),('D',['D','F#','A']),
    ('C',['C','E','G']),('D',['D','F#','A']),('B',['B','D','F#']),('E',['E','G','B']),
    ('A',['A','C','E']),('D',['D','F#','A']),('G',['G','B','D']),('G',['G','B','D'])]
mel=[[('B',5,1),('D',6,1),('B',5,1),('G',5,1)],[('E',6,1.5),('D',6,.5),('B',5,2)],
     [('C',6,1),('E',6,1),('G',6,1),('E',6,1)],[('D',6,3),('A',5,1)],
     [('B',5,1),('D',6,1),('G',6,1),('F#',6,.5),('E',6,.5)],[('E',6,1),('B',5,1),('G',5,2)],
     [('A',5,1),('C',6,1),('E',6,1),('C',6,1)],[('D',6,2),('F#',5,1),('A',5,1)],
     [('G',6,1),('E',6,1),('C',6,1),('E',6,1)],[('F#',6,1),('D',6,1),('A',5,1),('D',6,1)],
     [('D',6,1.5),('B',5,.5),('F#',5,2)],[('G',5,1),('B',5,1),('E',6,2)],
     [('C',6,1),('E',6,1),('A',6,1),('G',6,.5),('F#',6,.5)],[('F#',6,1.5),('E',6,.5),('D',6,1),('A',5,1)],
     [('B',5,1),('D',6,1),('G',6,1),('D',6,1)],[('G',6,2),('D',6,2)]]
ev={}
def add(c,s,d,n,v): ev.setdefault(c,[]).append((int(s),int(d),n,v))
BAR=4*TPB; bar=0
for pas in (0,1):
  for i,(root,tones) in enumerate(ch):
    t0=bar*BAR; t=t0
    for n,o,d in mel[i]:
      add(0,t,d*TPB*0.9,p(n,o)-12,90)              # celesta
      if pas: add(4,t,d*TPB*0.9,p(n,o)-12,66)      # flute doubles
      t+=d*TPB
    r=p(root,2) if N[root]<=4 else p(root,1)
    chord=[p(tn,4) if N[tn]>=N[tones[0]] else p(tn,4)+12 for tn in tones]
    for b in (1,3):
      for nn in chord: add(1,t0+b*TPB,TPB*0.4,nn,52)            # pizz chords
    add(2,t0,TPB*0.9,r,80); add(2,t0+2*TPB,TPB*0.9,r+7,70)       # bass root-5th
    for nn in chord: add(3,t0,BAR*0.97,nn-12,34 if pas==0 else 42)
    add(9,t0,TPB/2,36,70); add(9,t0+2*TPB,TPB/2,36,62)
    add(9,t0+TPB,TPB/2,39,48); add(9,t0+3*TPB,TPB/2,39,52)
    for k in range(8): add(9,t0+k*TPB/2,TPB/4,54,38 if k%2 else 50)   # sleigh-like tambourine
    add(9,t0,TPB,81,55)
    bar+=1
mid=MidiFile(ticks_per_beat=TPB)
prog={0:8,1:45,2:32,3:49,4:73,9:0}
for c,evs in sorted(ev.items()):
  tr=MidiTrack(); mid.tracks.append(tr)
  if len(mid.tracks)==1: tr.append(MetaMessage('set_tempo',tempo=mido.bpm2tempo(BPM)))
  tr.append(Message('program_change',channel=c,program=prog[c],time=0))
  tr.append(Message('control_change',channel=c,control=91,value=60,time=0))
  m=[]
  for s,d,n,v in evs: m+=[(s,1,n,v),(s+d,0,n,0)]
  m.sort(key=lambda x:(x[0],x[1])); last=0
  for tk,on,n,v in m:
    tr.append(Message('note_on' if on else 'note_off',channel=c,note=n,velocity=v,time=tk-last)); last=tk
mid.save('event.mid'); print(bar*4*60/BPM)
