import mido
from mido import Message, MidiFile, MidiTrack, MetaMessage
TPB=480; BPM=152
N={'C':0,'D':2,'D#':3,'E':4,'F#':6,'G':7,'A':9,'B':11}
def p(n,o): return 12*(o+1)+N[n]
ch=[('E',['E','G','B']),('E',['E','G','B']),('C',['C','E','G']),('B',['B','D#','F#']),
    ('E',['E','G','B']),('E',['E','G','B']),('A',['A','C','E']),('B',['B','D#','F#']),
    ('C',['C','E','G']),('D',['D','F#','A']),('B',['B','D','F#']),('E',['E','G','B']),
    ('A',['A','C','E']),('C',['C','E','G']),('B',['B','D#','F#']),('B',['B','D#','F#'])]
mel=[[('E',5,2),('B',4,1),('E',5,1)],[('G',5,1.5),('F#',5,.5),('E',5,1),('D',5,1)],
     [('E',5,2),('C',5,1),('E',5,1)],[('D#',5,3),('B',4,1)],
     [('E',5,1),('G',5,1),('B',5,2)],[('A',5,1.5),('G',5,.5),('F#',5,1),('E',5,1)],
     [('C',6,2),('A',5,1),('E',5,1)],[('F#',5,2),('D#',5,2)],
     [('G',5,1),('E',5,1),('C',6,2)],[('A',5,1),('F#',5,1),('D',6,2)],
     [('B',5,1.5),('A',5,.5),('F#',5,1),('D',5,1)],[('E',5,3),('G',5,1)],
     [('A',5,1),('C',6,1),('E',6,2)],[('E',6,1.5),('D',6,.5),('C',6,1),('G',5,1)],
     [('F#',5,2),('A',5,1),('F#',5,1)],[('D#',5,2),('B',4,2)]]
ev={}
def add(c,s,d,n,v): ev.setdefault(c,[]).append((int(s),int(d),n,v))
BAR=4*TPB; bar=0
for pas in (0,1):
  for i,(root,tones) in enumerate(ch):
    t0=bar*BAR; t=t0
    for n,o,d in mel[i]:
      add(0,t,d*TPB*0.92,p(n,o)-12,92)            # horns
      if pas: add(4,t,d*TPB*0.92,p(n,o),70)        # violins octave up
      t+=d*TPB
    r=p(root,2) if N[root]<=4 else p(root,1)
    pat=[0,0,12,0,7,0,12,7]
    for k in range(16): add(1,t0+k*TPB/4,TPB*0.2,r+12+pat[k%8],62 if k%4==0 else 48)  # low string ostinato
    add(2,t0,TPB*1.8,r,85); add(2,t0+2*TPB,TPB*1.8,r,80)
    add(3,t0,TPB,r+12,90); add(3,t0+2*TPB,TPB,r+12,78)
    if i%4==3: add(3,t0+3.5*TPB,TPB/2,r+12,70)
    if pas:
      for tn in tones: add(5,t0,BAR*0.97,p(tn,4),46)
    add(9,t0,TPB/2,36,100); add(9,t0+1.5*TPB,TPB/2,36,75); add(9,t0+2*TPB,TPB/2,36,95)
    add(9,t0+TPB,TPB/2,38,85); add(9,t0+3*TPB,TPB/2,38,90)
    for k in range(4): add(9,t0+k*TPB,TPB/4,42,55)
    if i%4==0: add(9,t0,TPB*2,49,85)
    if i%4==3:
      for k,tom in enumerate([50,48,47,45]): add(9,t0+3*TPB+k*TPB/4,TPB/4,tom,80)
    bar+=1
mid=MidiFile(ticks_per_beat=TPB)
prog={0:60,1:48,2:43,3:47,4:40,5:52,9:0}
for c,evs in sorted(ev.items()):
  tr=MidiTrack(); mid.tracks.append(tr)
  if len(mid.tracks)==1: tr.append(MetaMessage('set_tempo',tempo=mido.bpm2tempo(BPM)))
  tr.append(Message('program_change',channel=c,program=prog[c],time=0))
  tr.append(Message('control_change',channel=c,control=91,value=50,time=0))
  m=[]
  for s,d,n,v in evs: m+=[(s,1,n,v),(s+d,0,n,0)]
  m.sort(key=lambda x:(x[0],x[1])); last=0
  for tk,on,n,v in m:
    tr.append(Message('note_on' if on else 'note_off',channel=c,note=n,velocity=v,time=tk-last)); last=tk
mid.save('boss.mid'); print(bar*4*60/BPM)
