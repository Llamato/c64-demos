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
;Sid
sidADC0 = $d419 ;Mouse x axis position can be read here 
sidADC1 = $d41a ;Mouse y axis position can be read here

;Vic
vicSprite0bitmapBlockPointerRegister = $07f8
vicSprite0positionXregister = $d000
vicSprite0positionYregister = $d001
vicSpritesPositionXhighRegister = $d010
vicInterruptControlRegister = $d011
vicRasterInterruptScanlineSelectRegister = $d012
vicSpriteEnableRegister = $d015
vicControlRegister = $d01a
vicSpriteDoubleWidthRegister = $d01d
vicSpriteDoubleHeightRegister = $d017
vicAcknowlageInterruptRegister = $d019

;Cia
cia1portA = $dc00
cia1ControlRegister = $dc0d
cia2ControlRegister = $dd0d

;Kernel registers
kernelIrqVector = $0314 ;$0314-0315

;Kernel routines
kernelRestoreRegistersAndReturnFromInterruptRoutine = $ea81

;Memory mapping
rExtra = $02
r0 = $fb ;oldPotX
r1 = $fc ;mouseXlow
r2 = $fd ;mouseXhigh
r3 = $fe ;oldPotY
r4 = $c000 ;mouseY

;Macros
!macro poke .addr, .value {
    lda #.value
    sta .addr
}

!macro mov .dest, .src {
    lda .src
    sta .dest
}

!macro ldi16 .addr, .value {
    +poke .addr, <.value
    +poke .addr+1, >.value
}

!macro initMouseAxis .potInput, .potTemp {
;Wait >512 cycles for SID ADC to settle
    ldx #$80

.waitSid:
    dex
    bne .waitSid

;Read initial x axis value
    lda .potInput
    sta .potTemp
}

!macro processMouseAxis .potInput, .potTemp, .axisByteCount, .invertAxis, .posOutput {
    lda .potInput
    tax
    sec
    sbc .potTemp
    stx .potTemp
    and #$3f
    cmp #$20
    bcc .positive
    ora #$c0
    ldy #$ff                ; Sign-extension byte for negative
    bne .apply              ; Always branches (Y = $FF != 0)
.positive:
    ldy #$00
.apply:
    !if .invertAxis = 0 {
        clc
        adc .posOutput
        sta .posOutput
        !if .axisByteCount > 1 {
            sty rExtra
            !for .currentByte, 1, .axisByteCount-1 {
                lda .posOutput+.currentByte
                adc rExtra
                sta .posOutput+.currentByte
            }
        }
    } else {
        sec
        tax
        lda .posOutput
        stx .posOutput
        sbc .posOutput
        sta .posOutput
        !if .axisByteCount > 1 {
            sty $03
            !for .currentByte, 1, .axisByteCount-1 {
                lda .posOutput+.currentByte
                sbc $03
                sta .posOutput+.currentByte
            }
        }
    }
}

*=$080d
init:
    +poke vicSprite0bitmapBlockPointerRegister, cursorSpriteBlock ;Point sprite 0 at cursor bitmap
    +poke vicSpritesPositionXhighRegister, 0
    +poke vicSprite0positionXregister, bitmapScreenWidth / 2 - spriteWidth / 2 ;Position mouse cursor in the middle of the screen
    sta r1
    +poke r2, 0
    +poke vicSprite0positionYregister, bitmapScreenHeight / 2 - spriteHeight / 2
    sta r4
    +poke vicSpriteDoubleWidthRegister, 0 ;Turn double width off for all sprites
    +poke vicSpriteDoubleHeightRegister, 0 ;Turn double height off for all sprites
    +poke vicSpriteEnableRegister, 1 ;Enable mouse cursor
    sei

;Lock CIA1 Port A ($DC00) to Control Port 2 paddles (%10000000)
    lda cia1portA
    and #%00111111
    ora #%10000000
    sta cia1portA

;Turn off CIA1 & CIA2 timer interrupts
    lda #$7f
    sta cia1ControlRegister
    sta cia2ControlRegister

;Acknowledge any pending CIA interrupts
    lda cia1ControlRegister              
    lda cia2ControlRegister

;Set up VIC-II Raster IRQ at raster line 250
    +poke vicControlRegister, 1 ;Enable raster interrupt
    lda vicInterruptControlRegister
    and #%01111111 ;Clear bit 7 (9th raster line bit)
    sta vicInterruptControlRegister
    +poke vicRasterInterruptScanlineSelectRegister, 250
    +ldi16 kernelIrqVector, mouse_irq ;Point hardware IRQ vector
    +initMouseAxis sidADC0, r0
    +initMouseAxis sidADC1, r3
    cli
    
holdAndCatchFire:
jmp holdAndCatchFire

mouse_irq:
    +processMouseAxis sidADC0, r0, 2, 0, r1
    +mov vicSprite0positionXregister, r1
    lda r2
    eor vicSpritesPositionXhighRegister
    and #1
    eor vicSpritesPositionXhighRegister
    sta vicSpritesPositionXhighRegister
    +processMouseAxis sidADC1, r3, 1, 1, r4
    +mov vicSprite0positionYregister, r4

;Acknowlage and return from interrupt
    asl vicAcknowlageInterruptRegister
    jmp kernelRestoreRegistersAndReturnFromInterruptRoutine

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