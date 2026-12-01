*=$0801           ; Standard BASIC start memory for C64 ($0801 is 2049)
; --- BAS1IC Upstart Stub (10 SYS 2061) ---
    !16 next_line   ; Pointer to next line
    !16 10          ; Line number 10
    !byte $9e         ; BASIC token for SYS
    !text "2061"      ; Address of our code (Decimal: 2061 = Hex $080D)
    !byte $00         ; End of BASIC line
next_line:
    !16 $0000       ; End of BASIC program

;Sid registers
sidVoice1freqLow = $d400
sidVoice1freqHigh = $d401
sidVoice1pulseWidthLow = $d402
sidVoice1pulseWidthHigh = $d403
sidVoice1gate = $d404
sidVoice1attackDecay = $d405
sidVoice1SustainRelease = $d406

sidFilterCutoffRegisterLow = $d415
sidFilterCutoffRegisterHigh = $d416
sidResonanceRegister = $d417
sidVolumeRegister = $d418
sidPaddle1register = $d419
sidPaddle2register = $d41a
sidVoice3oscillatorOutputRegister = $d41b
sidVoice3adsrOutputRegister = $d41c

;Macros
!macro poke .addr, .value {
  lda #.value
  sta .addr
}

init:
sei
lda $0f
sta sidVolumeRegister ;set full volume
lda #$61
sta sidVoice1attackDecay ;$06 attack, $01 decay
lda #$c8
sta sidVoice1SustainRelease ;$0c sustain, $08 release
lda #$24
sta sidVoice1freqLow ;$24 ~ middle c

noteLoop:
lda #$10
sta sidVoice1freqHigh
lda #$21
sta sidVoice1gate ;Sawtooth and gate on
ldy #$00 ;Delay
ldx #$00
inx
bne noteLoop
iny
bne noteLoop
lda #$20
sta sidVoice1gate
cli
rts

