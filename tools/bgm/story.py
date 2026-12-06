import mido
from mido import Message, MidiFile, MidiTrack, MetaMessage
TPB=480; BPM=72
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'Bb':10,'B':11}
def p(n,o): return 12*(o+1)+N[n]
# 마을 곡과 같은 멜로디·화음을 느리게
chords=[('F',['F','A','C']),('C',['C','E','G']),('D',['D','F','A']),('Bb',['Bb','D','F']),
        ('F',['F','A','C']),('C',['C','E','G']),('Bb',['Bb','D','F']),('C',['C','E','G']),
        ('D',['D','F','A']),('Bb',['Bb','D','F']),('F',['F','A','C']),('C',['C','E','G']),
        ('Bb',['Bb','D','F']),('F',['F','A','C']),('G',['G','Bb','D']),('C',['C','E','G'])]
bass={1:('E',2)}
mel=[[('F',5,1),('A',5,1),('C',6,1)],[('G',5,2),('E',5,1)],[('F',5,1),('D',5,1),('A',5,1)],[('G',5,3)],
     [('A',5,1),('C',6,1),('A',5,1)],[('G',5,1.5),('F',5,.5),('E',5,1)],[('D',5,1),('F',5,1),('Bb',5,1)],[('A',5,2),('G',5,1)],
     [('F',5,1),('A',5,1),('D',6,1)],[('C',6,1.5),('Bb',5,.5),('A',5,1)],[('A',5,1),('G',5,1),('F',5,1)],[('E',5,2),('G',5,1)],
     [('Bb',5,1),('A',5,1),('G',5,1)],[('A',5,1),('F',5,1),('C',5,1)],[('D',5,1),('G',5,1),('Bb',5,1)],[('A',5,1),('G',5,1),('E',5,1)]]
ev={}
def add(c,s,d,n,v): ev.setdefault(c,[]).append((int(s),int(d),n,v))
BAR=3*TPB; bar=0
for pas in (0,1):
  for i,(root,tones) in enumerate(chords):
    t0=bar*BAR; t=t0
    for n,o,d in mel[i]:
      if pas==0: add(0,t,d*TPB*1.1,p(n,o),70)            # piano melody
      else:
        add(4,t,d*TPB*0.98,p(n,o),76)                    # violin melody
        add(0,t,d*TPB*1.1,p(n,o)-12,48)                  # piano softly below
      t+=d*TPB
    bn,bo=bass.get(i,(root,2))
    lo=p(tones[0],3)
    arp=[lo,lo+(N[tones[2]]-N[tones[0]])%12,lo+12+(N[tones[1]]-N[tones[0]])%12,lo+12+(N[tones[2]]-N[tones[0]])%12+0,lo+24-12+(N[tones[1]]-N[tones[0]])%12,lo+(N[tones[2]]-N[tones[0]])%12]
    for k,nn in enumerate(arp): add(1,t0+k*TPB/2,TPB*1.2,nn,44 if pas==0 else 40)   # harp / piano arpeggio
    add(2,t0,BAR*0.95,p(bn,bo),58 if pas else 50)
    if pas:
      for tn in tones: add(3,t0,BAR*0.98,p(tn,4),40)        # strings pad
      add(5,t0,BAR*0.98,p(bn,bo)+12,40)                     # cello
    bar+=1
mid=MidiFile(ticks_per_beat=TPB)
prog={0:0,1:46,2:42,3:49,4:40,5:42}
for c,evs in sorted(ev.items()):
  tr=MidiTrack(); mid.tracks.append(tr)
  if len(mid.tracks)==1:
    tr.append(MetaMessage('set_tempo',tempo=mido.bpm2tempo(BPM))); tr.append(MetaMessage('time_signature',numerator=3,denominator=4))
  tr.append(Message('program_change',channel=c,program=prog[c],time=0))
  tr.append(Message('control_change',channel=c,control=91,value=80,time=0))
  m=[]
  for s,d,n,v in evs: m+=[(s,1,n,v),(s+d,0,n,0)]
  m.sort(key=lambda x:(x[0],x[1])); last=0
  for tk,on,n,v in m:
    tr.append(Message('note_on' if on else 'note_off',channel=c,note=n,velocity=v,time=tk-last)); last=tk
mid.save('story.mid'); print(bar*3*60/BPM)
