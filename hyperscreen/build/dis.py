import sys
data = open(sys.argv[1],'rb').read()
def b(a): return data[a-0x0801+2]
modes = {
0xa9:('LDA','#'),0xa5:('LDA','zp'),0xb1:('LDA','(zp),y'),0xbd:('LDA','abs,x'),0xb9:('LDA','abs,y'),0xb5:('LDA','zp,x'),0xad:('LDA','abs'),
0x8d:('STA','abs'),0x85:('STA','zp'),0x9d:('STA','abs,x'),0x99:('STA','abs,y'),0x91:('STA','(zp),y'),0x95:('STA','zp,x'),
0xa2:('LDX','#'),0xa6:('LDX','zp'),0xb6:('LDX','zp,y'),0xae:('LDX','abs'),0xbe:('LDX','abs,y'),0x9e:('STX','abs,x'),0x86:('STX','zp'),0x96:('STX','zp,y'),0x8e:('STX','abs'),
0xa0:('LDY','#'),0xa4:('LDY','zp'),0xb4:('LDY','zp,x'),0xac:('LDY','abs'),0xbc:('LDY','abs,x'),0x84:('STY','zp'),0x94:('STY','zp,x'),0x8c:('STY','abs'),
0x60:('RTS','i'),0x20:('JSR','abs'),0x4c:('JMP','abs'),0x6c:('JMP','ind'),
0xe8:('INX','i'),0xc8:('INY','i'),0xca:('DEX','i'),0x88:('DEY','i'),0xe6:('INC','zp'),0xee:('INC','abs'),0xf6:('INC','zp,x'),0xc6:('DEC','zp'),0xce:('DEC','abs'),0x36:('DEC','zp,x'),
0xaa:('TAX','i'),0x8a:('TXA','i'),0xa8:('TAY','i'),0x98:('TYA','i'),0xba:('TSX','i'),0x9a:('TXS','i'),
0x78:('SEI','i'),0x58:('CLI','i'),0x18:('CLC','i'),0x38:('SEC','i'),0xb8:('CLV','i'),0xd8:('CLD','i'),
0x48:('PHA','i'),0x68:('PLA','i'),0x08:('PHP','i'),0x28:('PLP','i'),0x40:('RTI','i'),0x00:('BRK','i'),
0x69:('ADC','#'),0x65:('ADC','zp'),0x75:('ADC','zp,x'),0x6d:('ADC','abs'),0xe9:('SBC','#'),0xe5:('SBC','zp'),
0x29:('AND','#'),0x25:('AND','zp'),0x2d:('AND','abs'),0x09:('ORA','#'),0x05:('ORA','zp'),0x0d:('ORA','abs'),0x49:('EOR','#'),
0xc9:('CMP','#'),0xc5:('CMP','zp'),0xcd:('CMP','abs'),0xd5:('CMP','zp,x'),
0xe0:('CPX','#'),0xe4:('CPX','zp'),0xec:('CPX','abs'),0xc0:('CPY','#'),0xc4:('CPY','zp'),0xcc:('CPY','abs'),
0x24:('BIT','zp'),0x2c:('BIT','abs'),
0xd0:('BNE','rel'),0xf0:('BEQ','rel'),0x10:('BPL','rel'),0x30:('BMI','rel'),0x90:('BCC','rel'),0xb0:('BCS','rel'),
0x0a:('ASL','a'),0x4a:('LSR','a'),0x2a:('ROL','a'),0x6a:('ROR','a'),
0x06:('ASL','zp'),0x0e:('ASL','abs'),0x16:('ASL','zp,x'),0x46:('LSR','zp'),0x4e:('LSR','abs'),0x56:('LSR','zp,x'),
0xea:('NOP','i'),0x1a:('NOP','i'),
}
SZ = {'#':2,'zp':2,'zp,x':2,'zp,y':2,'abs':3,'abs,x':3,'abs,y':3,'ind':3,'(zp),y':2,'(zp,x)':2,'rel':2,'i':1,'a':1}
start = int(sys.argv[2],16); end = int(sys.argv[3],16)
a = start
while a < end:
    op = b(a)
    m = modes.get(op)
    if m is None:
        print(f'{a:04x}: ?? {op:02x}'); a+=1; continue
    name,mode = m
    if mode=='rel':
        rel = b(a+1); rel = rel-256 if rel>127 else rel
        print(f'{a:04x}: {op:02x} {b(a+1):02x}     {name} ${a+2+rel:04x}')
    elif mode in ('abs','abs,x','abs,y','ind'):
        sfx = {('STA','abs'):'','abs,x':',x','abs,y':',y','ind':' (ind)'}.get(mode if name!='JMP' else 'abs','')
        tag = ',x' if mode=='abs,x' else (',y' if mode=='abs,y' else (' (ind)' if mode=='ind' else ''))
        print(f'{a:04x}: {op:02x} {b(a+1):02x} {b(a+2):02x}  {name} ${b(a+2)<<8|b(a+1):04x}{tag}')
    elif mode in ('zp','zp,x','zp,y','(zp),y','(zp,x)'):
        print(f'{a:04x}: {op:02x} {b(a+1):02x}     {name} ${b(a+1):02x}{" "+mode[2:] if len(mode)>2 else ""}')
    elif mode=='#':
        print(f'{a:04x}: {op:02x} {b(a+1):02x}     {name} #{b(a+1):02x}')
    elif mode=='a':
        print(f'{a:04x}: {op:02x}        {name}')
    else:
        print(f'{a:04x}: {op:02x}        {name}')
    a += SZ[mode]
