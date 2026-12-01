* = $1000
lda $10,x
lda ($10),y
lda $10,y
sta $10,x
sta $10,y
ldx $10,y
ldy $10,x
adc $10,x
sbc $10,y
and $10,x
ora $10,y
eor $10,x
cmp $10,y
asl $10,x
lsr $10,x
rol $10,x
ror $10,x
inc $10,x
dec $10,x
sei
cli
sed
cld
