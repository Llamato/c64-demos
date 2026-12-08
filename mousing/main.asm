*= $0801           ; Standard BASIC start memory for C64 ($0801 is 2049)

; --- BASIC Upstart Stub (10 SYS 2061) ---
    !16 next_line   ; Pointer to next line
    !16 10          ; Line number 10
    !byte $9e         ; BASIC token for SYS
    !text "2061"      ; Address of our code (Decimal: 2061 = Hex $080D)
    !byte $00         ; End of BASIC line
next_line:
    !16 $0000       ; End of BASIC program


;Hardware constants
bitmapScreenWidth = 320
bitmapScreenHeight = 200
spriteWidth = 24
spriteHeight = 21
spriteBlockSize = 64

;Software constants
cursorSpriteBlock = 128
previousMousePositionX = $c000 ;$c000:c001
previousMousePositionY = $c002

;Hardware registers
sidADC0 = $d419 ;Mouse x axis position can be read here 
sidADC1 = $d41a ;Mouse y axis position can be read here
vicSpritesPositionXhighRegister = $d010
vicSpriteEnableRegister = $d015
vicSpriteDoubleHeightRegister = $d017
vicInterruptControlRegister = $d019
vicSpriteDoubleWidthRegister = $d01d
vicSprite0positionXregister = $d000
vicSprite0positionYregister = $d001
cia1portA = $dc00 ;Bit 6 = Control port 1 paddles selected, Bit 7 = Control port 2 paddels selected.
vicSprite0bitmapBlockPointerRegister = $07f8

;Kernel routines
kernelRestoreRegistersAndReturnFromInterruptRoutine = $ea81

;Memory mapping
r0 = 251
r1 = 252
r2 = 253
r3 = 254

;Macros
!macro poke .addr, .value {
    lda #.value
    sta .addr
}

!macro ldi16 .addr, .value {
    +poke .addr, <.value
    +poke .addr+1, >.value
}

rExtra = $02
r0 = $fb
r1 = $fc
r2 = $fd
r3 = $fe

*=$080d
init:
+poke vicSprite0bitmapBlockPointerRegister, cursorSpriteBlock ;Point sprite 0 at cursor bitmap
+poke vicSpritesPositionXhighRegister, 0
+poke vicSprite0positionXregister, bitmapScreenWidth / 2 - spriteWidth / 2 ;Position mouse cursor in the middle of the screen
+poke vicSpriteDoubleWidthRegister, 0 ;Turn double width off for all sprites
+poke vicSpriteDoubleHeightRegister, 0 ;Turn double height off for all sprites
+poke vicSpriteEnableRegister, 1 ;Enable mouse cursor

;Position Mouse cursor in the center of the screen.
lda #184
sta vicSprite0positionXregister
sta r0
lda #150
sta vicSprite0positionYregister
sta r1

;Select control port 2 for adc input
lda cia1portA
and #%00111111
ora #%01000000
sta cia1portA

main:
lda sidADC0
sta rExtra
sec
sbc r0
lda rExtra
sta r0

busywait:
lda $d012
bne busywait
jmp main 

*=cursorSpriteBlock * spriteBlockSize
cursorSprite:
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000001,%11111111,%10000000
!byte %00000001,%11111111,%10000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00011000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000000,%00000000,%00000000
!byte %00000001