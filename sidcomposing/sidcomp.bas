10 read v
20 if v>=0 then poke a,v:A=A+1:goto 10
30 if v<-1 then a=-v*256:goto 10

100 data -212
140 data 0,0,0,15
999 data -1