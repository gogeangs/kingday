import mido
from mido import Message, MidiFile, MidiTrack, MetaMessage
TPB=480; BPM=116
N={'C':0,'Db':1,'D':2,'Eb':3,'F':5,'G':7,'Ab':8,'A':9,'Bb':10,'B':11}
def p(n,o): return 12*(o+1)+N[n]
ch=[('C',['C','Eb','G']),('C',['C','Eb','G']),('Ab',['Ab','C','Eb']),('G',['G','B','D']),
    ('C',['C','Eb','G']),('F',['F','Ab','C']),('Db',['Db','F','Ab']),('G',['G','B','D']),
    ('Ab',['Ab','C','Eb']),('Bb',['Bb','D','F']),('G',['G','Bb','D']),('C',['C','Eb','G']),
    ('F',['F','Ab','C']),('Db',['Db','F','Ab']),('G',['G','B','D']),('G',['G','B','D'])]
mel=[[('C',5,3),('G',4,1)],[('Eb',5,1),('D',5,1),('C',5,1),('G',5,1)],
     [('Ab',5,3),('G',5,1)],[('F',5,1),('Eb',5,1),('D',5,2)],
     [('C',5,1),('Eb',5,1),('G',5,1),('C',6,1)],[('Ab',5,2),('G',5,1),('F',5,1)],
     [('F',5,1),('Ab',5,1),('Db',6,2)],[('B',5,3),('G',5,1)],
     [('C',6,2),('Ab',5,1),('Eb',5,1)],[('D',6,2),('Bb',5,1),('F',5,1)],
     [('G',5,1.5),('Bb',5,.5),('D',6,2)],[('C',6,3),('G',5,1)],
     [('Ab',5,1),('C',6,1),('F',6,2)],[('F',6,1.5),('Eb',6,.5),('Db',6,1),('Ab',5,1)],
     [('G',5,2),('B',5,1),('D',6,1)],[('B',5,2),('G',5,2)]]
ev={}
def add(c,s,d,n,v): ev.setdefault(c,[]).append((int(s),int(d),n,v))
BAR=4*TPB; bar=0
for pas in (0,1):
  for i,(root,tones) in enumerate(ch):
    t0=bar*BAR; t=t0
    for n,o,d in mel[i]:
      add(0,t,d*TPB*0.95,p(n,o)-12,92)               # brass section
      if pas: add(4,t,d*TPB*0.95,p(n,o),74)           # choir doubles octave up
      t+=d*TPB
    r=p(root,2) if N[root]<=7 else p(root,1)
    pad=[p(tones[0],3)]+[p(tn,4) if N[tn]>=N[tones[0]] else p(tn,4)+12 for tn in tones]
    for nn in pad: add(5,t0,BAR*0.98,nn,52 if pas else 40)              # church organ
    for k in range(8):
      for nn in pad[1:]: add(1,t0+k*TPB/2,TPB*0.45,nn,46)               # tremolo strings
    add(2,t0,BAR*0.95,r,82); add(2,t0,BAR*0.95,r+12,60)
    add(3,t0,TPB,r+12,100); add(3,t0+2*TPB,TPB,r+12,80); add(3,t0+3.5*TPB,TPB/2,r+12,70)
    add(9,t0,TPB,35,95); add(9,t0+2*TPB,TPB,35,80)
    if i%4==0: add(9,t0,TPB*3,49 if pas else 57,85)
    if i in (7,15):
      for k in range(8): add(9,t0+2*TPB+k*TPB/4,TPB/4,38,50+k*6)
    bar+=1
mid=MidiFile(ticks_per_beat=TPB)
prog={0:61,1:44,2:43,3:47,4:52,5:19,9:48}
for c,evs in sorted(ev.items()):
  tr=MidiTrack(); mid.tracks.append(tr)
  if len(mid.tracks)==1: tr.append(MetaMessage('set_tempo',tempo=mido.bpm2tempo(BPM)))
  tr.append(Message('program_change',channel=c,program=prog[c],time=0))
  tr.append(Message('control_change',channel=c,control=91,value=70,time=0))
  m=[]
  for s,d,n,v in evs: m+=[(s,1,n,v),(s+d,0,n,0)]
  m.sort(key=lambda x:(x[0],x[1])); last=0
  for tk,on,n,v in m:
    tr.append(Message('note_on' if on else 'note_off',channel=c,note=n,velocity=v,time=tk-last)); last=tk
mid.save('final.mid'); print(bar*4*60/BPM)
