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

sidADC0 = $d419 ;Mouse x axis position can be read here 
sidADC1 = $d41a ;Mouse y axis position can be read here
vicSpritesPositionXhighRegister = $d010
vicSpriteEnableRegister = $d015
vicSpriteDoubleHeightRegister = $d017
vicSpriteDoubleWidthRegister = $d01d
vicSprite0positionXregister = $d000
vicSprite0positionYregister = $d001
vicSprite0bitmapBlockPointerRegister = $07f8
vicSprite0colorRegister = $d027
; The three mouse buttons show up in the keyboard matrix as keys
mouseButtonLeftRegister = $dc01  ;Keyboard matrix row 1, bit 7 (key 2)
mouseButtonRightRegister = $dc02 ;Keyboard matrix row 2, bit 7 (key 3)
mouseButtonMiddleRegister = $dc04 ;Keyboard matrix row 4, bit 7 (key 6)

vicColorWhite = 1
vicColorYellow = 7

;Software constants
cursorSpriteBlock = 128
mouseButtonLeft = 1   ;Bit 0 of mouseButtons
mouseButtonRight = 2  ;Bit 1 of mouseButtons
mouseButtonMiddle = 4 ;Bit 2 of mouseButtons

;Memory mapping
;Working registers
r0 = 240
r1 = 241
r2 = 242
r3 = 243
;Mouse driver state (see the API documentation above the driver)
mouseRawX = $f4        ;Absolute x position, 0..255 (SID ADC channel 0)
mouseRawY = $f5        ;Absolute y position, 0..255 (SID ADC channel 1)
mouseDeltaX = $f6      ;x movement since the last MousePoll, signed
mouseDeltaY = $f7      ;y movement since the last MousePoll, signed
mouseButtons = $f8     ;Current button state, mouseButton* bits
mouseButtonPress = $f9 ;Buttons that went down since the last MousePoll
mouseButtonRelease = $fa ;Buttons that went up since the last MousePoll
previousMouseRawX = $fb
previousMouseRawY = $fc
previousMouseButtons = $fd

;Macros
!macro poke .addr, .value {
    lda #.value
    sta .addr
}

*=$080d
init:
+poke vicSprite0bitmapBlockPointerRegister, cursorSpriteBlock ;Point sprite 0 at cursor bitmap
+poke vicSpritesPositionXhighRegister, 0
+poke vicSprite0positionXregister, bitmapScreenWidth / 2 - spriteWidth / 2 ;Position mouse cursor in the middle of the screen
+poke vicSprite0positionYregister, bitmapScreenHeight / 2 - spriteHeight / 2 ;Position mouse cursor in the middle of the screen
+poke vicSpriteDoubleWidthRegister, 0 ;Turn double width off for all sprites
+poke vicSpriteDoubleHeightRegister, 0 ;Turn double height off for all sprites
+poke vicSpriteEnableRegister, 1 ;Enable mouse cursor
+poke vicSprite0colorRegister, vicColorWhite ;Give the cursor a visible color
jsr MouseInit ;Read the mouse once so the first MousePoll reports zero deltas

main:
;Poll the mouse and position the cursor sprite
jsr MousePoll
lda mouseRawX
sta vicSprite0positionXregister
lda mouseRawY
sta vicSprite0positionYregister

;Toggle the cursor color when the left button is pressed
lda mouseButtonPress
and #mouseButtonLeft
beq .noToggle
lda vicSprite0colorRegister
eor #6 ;Toggle between white (1) and yellow (7)
sta vicSprite0colorRegister
.noToggle:

jmp main

;===================================================================== ;
;Mouse driver                                                          ;
;===================================================================== ;
;The C64 mouse is connected to control port 2. The x and y position   ;
;is read from the SID's analog to digital converter (sidADC0/sidADC1, ;
;8 bits, 0..255), the three buttons are read from the keyboard matrix, ;
;where they appear as three keys.                                     ;
;                                                                     ;
;Call MouseInit once at start up, then MousePoll once per frame.      ;
;MousePoll clobbers r0..r3 and updates:                               ;
;  mouseRawX/mouseRawY      Absolute position, 0..255                 ;
;  mouseDeltaX/mouseDeltaY  Movement since the last poll, signed,     ;
;                           wrap corrected (255 -> 0 counts as +1)    ;
;  mouseButtons             Current state, mouseButton* bits          ;
;  mouseButtonPress         Buttons that went down since last poll    ;
;  mouseButtonRelease       Buttons that went up since last poll      ;
;                                                                     ;

;ReadMouseButtons: read the three buttons, result in A
;  bit 0 = left, bit 1 = right, bit 2 = middle
ReadMouseButtons:
lda mouseButtonLeftRegister
and #$80 ;Button is in bit 7 of the matrix readout
lsr
lsr
lsr
lsr
lsr
lsr
lsr
sta r0
lda mouseButtonRightRegister
and #$80
lsr
lsr
lsr
lsr
lsr
lsr
ora r0
sta r0
lda mouseButtonMiddleRegister
and #$80
lsr
lsr
lsr
lsr
lsr
ora r0
rts

;MousePoll: update all mouse driver state
MousePoll:
;Read buttons and detect press/release edges
jsr ReadMouseButtons
sta mouseButtons
lda mouseButtons
eor previousMouseButtons
sta r0 ;r0 = buttons that changed
and mouseButtons
sta mouseButtonPress ;changed and now down = pressed
lda r0
and previousMouseButtons
sta mouseButtonRelease ;changed and was down = released
lda mouseButtons
sta previousMouseButtons

;Read x position and compute the signed delta
lda sidADC0
sta mouseRawX
lda mouseRawX
sec
sbc previousMouseRawX
cmp #128 ;Delta of 128..255 means the position wrapped around
bcc .deltaXOk
sec
sbc #128
sbc #128 ;Subtract 256 to get the signed delta
.deltaXOk:
sta mouseDeltaX
sta previousMouseRawX

;Read y position and compute the signed delta
lda sidADC1
sta mouseRawY
lda mouseRawY
sec
sbc previousMouseRawY
cmp #128
bcc .deltaYOk
sec
sbc #128
sbc #128
.deltaYOk:
sta mouseDeltaY
sta previousMouseRawY
rts

;MouseInit: read the mouse once so the first MousePoll
;reports zero deltas and no button events
MouseInit:
jsr ReadMouseButtons
sta previousMouseButtons
lda sidADC0
sta previousMouseRawX
lda sidADC1
sta previousMouseRawY
lda #0
sta mouseButtonPress
sta mouseButtonRelease
rts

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