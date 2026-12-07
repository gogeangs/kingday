import mido
from mido import Message, MidiFile, MidiTrack, MetaMessage
TPB=480; BPM=96
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'Bb':10,'B':11}
def p(name,oct): return 12*(oct+1)+N[name]
chords=[('F',['F','A','C']),('C',['C','E','G']),('D',['D','F','A']),('Bb',['Bb','D','F']),
        ('F',['F','A','C']),('C',['C','E','G']),('Bb',['Bb','D','F']),('C',['C','E','G']),
        ('D',['D','F','A']),('Bb',['Bb','D','F']),('F',['F','A','C']),('C',['C','E','G']),
        ('Bb',['Bb','D','F']),('F',['F','A','C']),('G',['G','Bb','D']),('C',['C','E','G'])]
bass_override={1:('E',2)}  # C/E
mel=[[('F',5,1),('A',5,1),('C',6,1)],[('G',5,2),('E',5,1)],[('F',5,1),('D',5,1),('A',5,1)],[('G',5,3)],
     [('A',5,1),('C',6,1),('A',5,1)],[('G',5,1.5),('F',5,.5),('E',5,1)],[('D',5,1),('F',5,1),('Bb',5,1)],[('A',5,2),('G',5,1)],
     [('F',5,1),('A',5,1),('D',6,1)],[('C',6,1.5),('Bb',5,.5),('A',5,1)],[('A',5,1),('G',5,1),('F',5,1)],[('E',5,2),('G',5,1)],
     [('Bb',5,1),('A',5,1),('G',5,1)],[('A',5,1),('F',5,1),('C',5,1)],[('D',5,1),('G',5,1),('Bb',5,1)],[('A',5,1),('G',5,1),('E',5,1)]]
events={}  # channel -> list of (start_tick, dur_tick, note, vel)
def add(ch,start,dur,note,vel): events.setdefault(ch,[]).append((int(start),int(dur),note,vel))
BAR=3*TPB
REPS=2
for r in range(REPS):
  for b,(root,tones) in enumerate(chords):
    t0=(r*16+b)*BAR
    # melody flute ch0 (second pass a bit softer + glock doubles)
    t=t0
    for (n,o,d) in mel[b]:
      add(0,t,d*TPB*0.95,p(n,o),82 if r==0 else 76)
      if r==1: add(4,t,d*TPB*0.6,p(n,o)+12,40)
      t+=d*TPB
    # guitar arpeggio ch1: 8ths root-5th-3rd-5th-oct-5th
    pat=[p(tones[0],3),p(tones[2],3) if N[tones[2]]>N[tones[0]] else p(tones[2],4),p(tones[1],4) if N[tones[1]]<N[tones[0]] else p(tones[1],3)]
    seq=[pat[0],pat[1],pat[2],pat[1],pat[0]+12,pat[1]]
    for i,nn in enumerate(seq): add(1,t0+i*TPB/2,TPB*0.9,nn,58)
    # bass pizz ch2
    bn,bo=bass_override.get(b,(root,2))
    add(2,t0,TPB*0.9,p(bn,bo),78); add(2,t0+2*TPB,TPB*0.8,p(tones[2],2) if N[tones[2]]>N[bn] else p(tones[2],3)-12,60)
    # strings pad ch3
    for k,tn in enumerate(tones): add(3,t0,BAR*0.98,p(tn,4)-(12 if k==0 else 0),38)
# final resolve F
end=(REPS*16)*BAR
for tn in ['F','A','C']: add(3,end,BAR*2,p(tn,4),40)
add(2,end,BAR,p('F',2),70); add(0,end,BAR*1.5,p('F',5),70)
mid=MidiFile(ticks_per_beat=TPB)
prog={0:73,1:24,2:45,3:49,4:9}
for ch,evs in sorted(events.items()):
  tr=MidiTrack(); mid.tracks.append(tr)
  if ch==0:
    tr.append(MetaMessage('set_tempo',tempo=mido.bpm2tempo(BPM))); tr.append(MetaMessage('time_signature',numerator=3,denominator=4))
  tr.append(Message('program_change',channel=ch,program=prog[ch],time=0))
  tr.append(Message('control_change',channel=ch,control=91,value=60,time=0))
  msgs=[]
  for s,d,n,v in evs: msgs+= [(s,1,n,v),(s+d,0,n,0)]
  msgs.sort(key=lambda x:(x[0],x[1]))
  last=0
  for tick,on,n,v in msgs:
    tr.append(Message('note_on' if on else 'note_off',channel=ch,note=n,velocity=v,time=tick-last)); last=tick
mid.save('village.mid'); print('ok', mid.length)
