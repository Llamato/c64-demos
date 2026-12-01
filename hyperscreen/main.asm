; ============================================================================
; hyperscreen
;
; A demonstration of "hyperscreen", also known as "opening the border":
; using raster interrupts and RSEL switching, the vertical border
; flip-flop is prevented from ever latching. It is only reset when the
; main border flip-flop resets at the left comparison value, which it
; can now do on every raster line - so the border color is no longer
; drawn above and below the display window (the left/right border
; strips remain active there; see sections 3.9 and 3.14.1 of the
; VIC-II reference, which ships with the printing demo).
;
; The raster interrupt does three things per frame:
;
;   raster  50 : set the RSEL bit ($d011 bit 3). The vertical border
;                flip-flop is now scheduled to be set at raster 251
;                (the bottom comparison value for RSEL = 1).
;   raster 249 : clear RSEL. The bottom comparison value switches from
;                251 to 247, but raster 247 has already passed this
;                frame, so the vertical flip-flop never latches.
;   raster 252 : set RSEL again and repeat with the next frame.
;
; Once the vertical flip-flop never latches, the border is open above
; and below the display window. In those areas the VIC is in idle
; state and draws the byte at $3fff again and again - which we animate
; here. A sprite flies up into the opened border, since sprites are
; not gated by the border flip-flops.
; ============================================================================

* = $0801
; --- BASIC Upstart Stub (10 SYS 2061) ---
    !16 next_line   ; Pointer to next line
    !16 10          ; Line number 10
    !byte $9e         ; BASIC token for SYS
    !text "4096"      ; Address of our code (Decimal: 4096 = Hex $1000)
    !byte $00         ; End of BASIC line
next_line:
    !16 $0000       ; End of BASIC program

* = $1000           ; code lives above the color ram ($0800-$0bff)

; --- Vic-II registers (C64 addresses) ---
vicScreenControl1Register = $d011
vicRasterInterruptScanlineSelectRegister = $d012
vicSpriteEnableRegister = $d015
vicScreenControl2Register = $d016
vicAcknowledgeInterruptRegister = $d019
vicInterruptControlRegister = $d01a
vicMainBorderColorRegister = $d020
vicScreenBaseRegister = $d018
vicBackgroundColor0Register = $d021
vicSprite0ColorRegister = $d027
vicSprite0XRegister = $d000
vicSprite0YRegister = $d001
vicSprite0PointerRegister = $07f8   ; sprite 0 bitmap pointer (bitmap/64)

; --- CIA registers ---
cia1ControlRegister = $dc0d
cia2ControlRegister = $dd0d

; --- Kernel routines ---
basicCls = $e544
kernelRestoreRegistersAndReturnFromInterruptRoutine = $ea81

; --- Kernel registers ---
kernelIrqVector = $0314

; --- C64 memory ---
screen = $0400
colorRam = $d800            ; the CPU sees the VIC color ram at $d800-$dbff
screenColumns = 40
screenRows = 25
idleGraphicsByte = $3fff
spriteBitmap = $3000      ; where the rocket bitmap is copied to (VIC bank 0)

; --- Demo constants ---
rselBit = $08        ; bit 3 of $d011
rasterSet25LineBorder = 50
rasterClear25LineBorder = 249 ; within the 248-250 switching window
rasterSet25LineBorderAgain = 252
spriteStartRow = 200
idlePatternCount = 8

vicColorBlack = 0
vicColorWhite = 1
vicColorRed = 2
vicColorYellow = 7            ; 6 is blue
vicColorDarkGray = 11         ; 12 is medium gray
vicColorLightBlue = 14        ; 13 would be light green

; --- zeropage registers ---
dpLo = $f0              ; low byte of the destination screen line pointer
dpHi = $f1              ; high byte of the destination screen line pointer
spLo = $f2              ; low byte of the source text line pointer
spHi = $f3              ; high byte of the source text line pointer
eventPhase = $ff       ; 1..3, which of the three events we are in
patternIndex = $fe     ; 0..7, index into idlePatterns
spriteRow = $fd        ; low byte of the current sprite Y position

;Macros
!macro poke .addr, .value {
    lda #.value
    sta .addr
}

!macro ldi16 .addr, .value {
    +poke .addr, <.value
    +poke .addr+1, >.value
}

init:
; clear the screen (removes the BASIC boot screen)
    jsr basicCls

; Point the screen at $0400 and keep the charset on the character ROM.
; $15 matches the power-on value: screen base = ($d018 >> 4) * $0400.
    +poke vicScreenBaseRegister, $15
; prime the color ram: black text, red title
    lda #vicColorBlack
    ldx #0
; four pages in one pass: the color ram spans $d800-$dbff
.colorFill:
    sta colorRam, x
    sta colorRam+$100, x
    sta colorRam+$200, x
    sta colorRam+$300, x
    inx
    bne .colorFill
    lda #vicColorRed
    ldx #2*screenColumns
.titleColor:
    sta colorRam, x
    inx
    cpx #4*screenColumns
    bne .titleColor

; copy the text lines into the screen. text line y goes to the
; screen line given by rowTable[y]. The line offsets are up to 680
; bytes, so the 16-bit line pointers come from the tables below.
    ldx #0
.nextLine:
    lda srcPtr, x
    sta spLo
    lda srcPtr+1, x
    sta spHi
    lda dstPtr, x
    sta dpLo
    lda dstPtr+1, x
    sta dpHi
    ldy #0
.copyLine:
    lda (spLo), y
    sta (dpLo), y
    iny
    cpy #screenColumns
    bne .copyLine
    inx
    inx                 ; advance two bytes: the tables hold 16-bit pointers
    cpx #(rowTableCount * 2)
    bne .nextLine

; colors: the closed border stays dark gray, the "0" pixels of the
; idle state graphics are drawn with background color 0
    +poke vicMainBorderColorRegister, vicColorDarkGray
    +poke vicBackgroundColor0Register, vicColorLightBlue
    +poke idleGraphicsByte, $aa

; prime the sprite
    +poke vicSprite0ColorRegister, vicColorYellow
    +poke vicSprite0XRegister, 160
    +poke vicSprite0YRegister, spriteStartRow
    +poke vicSpriteEnableRegister, 1
    lda #spriteStartRow
    sta spriteRow
; copy the 63 byte bitmap to $3000 and point sprite 0 at it (bitmap / 64)
    ldx #0
.spriteDataCopy:
    lda rocketSpriteData, x
    sta spriteBitmap, x
    inx
    cpx #63
    bne .spriteDataCopy
    +poke vicSprite0PointerRegister, (spriteBitmap / 64)
; set up the raster interrupt
    sei ; disable interrupts globally
; disable the CIAs
    lda #$7f ; everything except the highest bit
    sta cia1ControlRegister
    sta cia2ControlRegister
; clear RST8, bit 7 of $d011 (the 9th bit of the raster compare value).
    lda vicScreenControl1Register
    and #%01111111 ; clear RST8 = bit 7 (bit 8 of the raster compare)
    sta vicScreenControl1Register
    +poke vicRasterInterruptScanlineSelectRegister, rasterSet25LineBorder
; point the kernel IRQ vector at our ISR
    +ldi16 kernelIrqVector, rasterISR
; clear any pending interrupt flags, then enable the raster interrupt
    +poke vicAcknowledgeInterruptRegister, $ff
    lda vicInterruptControlRegister
    ora #$01 ; set the raster interrupt enable bit to 1
    sta vicInterruptControlRegister
    cli ; re-enable interrupts
mainloop:
    jmp * ; jump to self for an infinite loop

rasterISR:
    lda #$01
    sta vicAcknowledgeInterruptRegister
    sei
; figure out which of the three events this is
    inc eventPhase
    lda eventPhase
    cmp #4
    bcc .dispatch
    lda #1
    sta eventPhase
.dispatch:
    lda eventPhase
    cmp #1
    beq .phaseOne
    cmp #2
    beq .phaseTwo
    jmp .phaseThree

.phaseOne: ; raster 50: switch to the 25 line border
    lda vicScreenControl1Register
    ora #rselBit
    sta vicScreenControl1Register
    +poke vicRasterInterruptScanlineSelectRegister, rasterClear25LineBorder
    jmp .returnFromInterrupt

.phaseTwo: ; raster 249: switch back, the bottom comparison value
    ; changes from 251 to 247, but raster 247 has already passed
    lda vicScreenControl1Register
    and #%11110111
    sta vicScreenControl1Register
    +poke vicRasterInterruptScanlineSelectRegister, rasterSet25LineBorderAgain
    jmp .returnFromInterrupt

.phaseThree: ; raster 252: switch to the 25 line border again and
    ; animate the idle state graphics and the sprite
    lda vicScreenControl1Register
    ora #rselBit
    sta vicScreenControl1Register
    jsr updateIdlePattern
    jsr updateSpriteRow
    +poke vicRasterInterruptScanlineSelectRegister, rasterSet25LineBorder
.returnFromInterrupt:
    cli
    jmp kernelRestoreRegistersAndReturnFromInterruptRoutine

!zone updateIdlePattern {
updateIdlePattern:
    ldx patternIndex
    lda idlePatterns, x
    sta idleGraphicsByte
    inx
    cpx #idlePatternCount
    bcc .notWrapped
    ldx #0
.notWrapped:
    stx patternIndex
    rts
}

!zone updateSpriteRow {
updateSpriteRow:
; step the sprite up one raster line. The Y coordinate is only 8 bits
; (compared against the lower 8 bits of RASTER), so the sprite simply
; wraps from 0 back to 255. Since the border is open, it stays visible
; in the idle state area the whole time.
    dec spriteRow
    lda spriteRow
    sta vicSprite0YRegister
    rts
}

; the patterns cycled through in the idle state graphics. In idle state
; no c-accesses occur, so the c-data is all zeros: "1" pixels are drawn
; in color 0 (black) and "0" pixels in background color 0. Each byte
; here therefore becomes a black/light blue stripe pattern.
idlePatterns:
    !byte $aa, $55, $f0, $0f, $cc, $33, $ff, $00

; a simple rocket, 24 x 21 pixels
rocketSpriteData:
    !byte $00, $0c, $00
    !byte $00, $1e, $00
    !byte $00, $3e, $00
    !byte $00, $7e, $00
    !byte $00, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $01, $fe, $00
    !byte $00, $fe, $00
    !byte $01, $55, $40
    !byte $00, $a8, $00
    !byte $00, $0c, $00
    !byte $00, $00, $00
    !byte $00, $00, $00
    !byte $00, $00, $00

; one row number per text line, the lines themselves are stored in
; textBlock in the same order, 40 bytes each
rowTable:
    !byte 2, 3, 5, 6, 7, 9, 10, 11, 13, 14, 15, 17
rowTableCount = * - rowTable

; the text lines. Written in uppercase so that the PETSCII conversion
; ends up on the lowercase part of the character set.
textBlock:
    !pet "             HYPERSCREEN                "
    !pet "      OPENING THE VIC-II BORDER         "
    !pet "1. RASTER  50 : SET RSEL  ($D011 BIT 3) "
    !pet "2. RASTER 249 : CLEAR RSEL (247 PASSED) "
    !pet "3. RASTER 252 : SET RSEL    (AGAIN)     "
    !pet "THE VERTICAL BORDER FLIP-FLOP NEVER SETS"
    !pet "SO THE MAIN FLIP-FLOP RESETS AT X = 24  "
    !pet "ON EVERY RASTER LINE:                   "
    !pet "ABOVE AND BELOW THE WINDOW, THE VIC IS  "
    !pet "IN IDLE STATE: IT READS THE BYTE AT     "
    !pet "$3FFF AGAIN AND AGAIN. WATCH THE BORDER!"
    !pet "SPRITES FLY INTO THE OPENED BORDER.     "

; 16-bit pointers used by the text copy loop above. The tables must
; come after the textBlock and the screen constants so that ACME can
; resolve the addresses in a single pass.
srcPtr:
    !byte <textBlock , >textBlock
    !byte <textBlock+40 , >textBlock+40
    !byte <textBlock+80 , >textBlock+80
    !byte <textBlock+120 , >textBlock+120
    !byte <textBlock+160 , >textBlock+160
    !byte <textBlock+200 , >textBlock+200
    !byte <textBlock+240 , >textBlock+240
    !byte <textBlock+280 , >textBlock+280
    !byte <textBlock+320 , >textBlock+320
    !byte <textBlock+360 , >textBlock+360
    !byte <textBlock+400 , >textBlock+400
    !byte <textBlock+440 , >textBlock+440
dstPtr:
    !byte <screen+80 , >screen+80
    !byte <screen+120 , >screen+120
    !byte <screen+200 , >screen+200
    !byte <screen+240 , >screen+240
    !byte <screen+280 , >screen+280
    !byte <screen+360 , >screen+360
    !byte <screen+400 , >screen+400
    !byte <screen+440 , >screen+440
    !byte <screen+520 , >screen+520
    !byte <screen+560 , >screen+560
    !byte <screen+600 , >screen+600
    !byte <screen+680 , >screen+680
