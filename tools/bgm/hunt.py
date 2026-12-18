import mido
from mido import Message, MidiFile, MidiTrack, MetaMessage
TPB=480; BPM=138
N={'C':0,'C#':1,'D':2,'E':4,'F':5,'G':7,'A':9,'Bb':10,'B':11}
def p(n,o): return 12*(o+1)+N[n]
A=[('D',['D','F','A']),('Bb',['Bb','D','F']),('C',['C','E','G']),('D',['D','F','A']),
   ('D',['D','F','A']),('Bb',['Bb','D','F']),('C',['C','E','G']),('A',['A','C#','E'])]
B=[('Bb',['Bb','D','F']),('C',['C','E','G']),('A',['A','C','E']),('D',['D','F','A']),
   ('G',['G','Bb','D']),('C',['C','E','G']),('F',['F','A','C']),('A',['A','C#','E'])]
mA=[[('D',5,1),('A',4,.5),('D',5,.5),('F',5,1),('E',5,.5),('D',5,.5)],
    [('F',5,1.5),('G',5,.5),('F',5,1),('D',5,1)],
    [('E',5,1),('C',5,.5),('E',5,.5),('G',5,1),('F',5,.5),('E',5,.5)],
    [('D',5,2),('A',4,1),('D',5,1)],
    [('D',5,1),('A',4,.5),('D',5,.5),('F',5,1),('G',5,.5),('A',5,.5)],
    [('Bb',5,1.5),('A',5,.5),('G',5,1),('F',5,1)],
    [('E',5,1),('G',5,1),('C',6,1),('Bb',5,.5),('G',5,.5)],
    [('A',5,2),('E',5,1),('C#',5,1)]]
mB=[[('D',5,1),('F',5,1),('Bb',5,1.5),('A',5,.5)],
    [('G',5,1),('E',5,1),('C',5,2)],
    [('E',5,1),('A',5,1),('C',6,1.5),('B',5,.5)],
    [('A',5,2),('F',5,1),('D',5,1)],
    [('G',5,1),('Bb',5,1),('D',6,1.5),('C',6,.5)],
    [('Bb',5,1),('A',5,1),('G',5,2)],
    [('A',5,1),('C',6,1),('F',5,1),('A',5,1)],
    [('E',5,2),('C#',5,1),('E',5,1)]]
form=[(A,mA,0),(B,mB,0),(A,mA,1),(B,mB,1)]
ev={}
def add(ch,s,d,n,v): ev.setdefault(ch,[]).append((int(s),int(d),n,v))
BAR=4*TPB; bar=0
for chords,mel,pas in form:
  for i,(root,tones) in enumerate(chords):
    t0=bar*BAR; t=t0
    for n,o,d in mel[i]:
      add(0,t,d*TPB*0.9,p(n,o),88 if pas else 84)
      if pas: add(4,t,d*TPB*0.9,p(n,o)-12,62)
      t+=d*TPB
    # staccato strings eighths
    lo=[p(tones[0],4),p(tones[1],4) if N[tones[1]]>N[tones[0]] else p(tones[1],5),p(tones[2],4) if N[tones[2]]>N[tones[0]] else p(tones[2],5)]
    for k in range(8):
      for nn in (lo if k%2==0 else lo[1:]): add(1,t0+k*TPB/2,TPB*0.3,nn-12,50 if k%2 else 60)
    # driving bass eighths
    rb=p(root,2)
    for k in range(8): add(2,t0+k*TPB/2,TPB*0.45,rb+(12 if k in (3,7) else 0),82 if k%2==0 else 66)
    # brass pad on pass 2
    if pas:
      for nn in lo: add(5,t0,BAR*0.95,nn-12,44)
    # drums
    add(9,t0,TPB/2,36,95); add(9,t0+2*TPB,TPB/2,36,88); add(9,t0+2.5*TPB,TPB/2,36,70)
    add(9,t0+TPB,TPB/2,38,80); add(9,t0+3*TPB,TPB/2,38,85)
    for k in range(8): add(9,t0+k*TPB/2,TPB/4,42,45 if k%2 else 60)
    if i==0: add(9,t0,TPB,49,80)
    if i==7:
      for k in range(4): add(9,t0+3*TPB+k*TPB/4,TPB/4,38,55+k*10)
    bar+=1
mid=MidiFile(ticks_per_beat=TPB)
prog={0:73,1:48,2:33,4:60,5:61,9:0}
for ch,evs in sorted(ev.items()):
  tr=MidiTrack(); mid.tracks.append(tr)
  if not mid.tracks[:-1]:
    tr.append(MetaMessage('set_tempo',tempo=mido.bpm2tempo(BPM)))
  tr.append(Message('program_change',channel=ch,program=prog[ch],time=0))
  tr.append(Message('control_change',channel=ch,control=91,value=45,time=0))
  m=[]
  for s,d,n,v in evs: m+=[(s,1,n,v),(s+d,0,n,0)]
  m.sort(key=lambda x:(x[0],x[1])); last=0
  for tk,on,n,v in m:
    tr.append(Message('note_on' if on else 'note_off',channel=ch,note=n,velocity=v,time=tk-last)); last=tk
mid.save('hunt.mid'); print(bar, bar*4*60/BPM)
