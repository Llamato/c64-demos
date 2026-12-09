; D418 4 bit sample demo by Julia

; This method works much better on old SIDs (6581) so if it sounds rather quiet
; for you, that's probably why. If you're using VICE, just open the settings
; and set "Audio / SID / SID engine and model" to 6581.
; So it's not a particularly universal method, but it's easy to explain ...
; (well, "easy" in comparison to the other methods)

; check this out to hear what this method sounds like at its best:
; https://youtu.be/E_JC1obVwrE ("Dirty '64" by Reed)

*= $0801

; --- BASIC Upstart Stub (10 SYS 2061) ---
    !16 next_line   ; Pointer to next line
    !16 10          ; Line number 10
    !byte $9e         ; BASIC token for SYS
    !text "2061"      ; Address of our code (Decimal: 2061 = Hex $080D)
    !byte $00         ; End of BASIC line
next_line:
    !16 $0000       ; End of BASIC program

*= $080D

    sei

    ; do cross-ref https://www.oxyron.de/html/registers_cia.html if needed

    ; disable interrupts
    lda #%01111111
    sta $dc0d
    sta $dd0d
    ; clear "stuck" interrupts
    bit $dc0d
    bit $dd0d

    cli

    ; where we're going, we don't need a kernel >:D
    lda #$35
    sta $01

    lda #<nmi
    sta $fffa ; nmi vector
    lda #>nmi
    sta $fffb

    ; we want an interrupt to fire every other rasterline (1 line = 63 cycles)
    lda #<(126 - 1)
    sta $dd04 ; timer A cycle length
    lda #>(126 - 1)
    sta $dd05

    ; we should fire interrupts on even lines because odd lines may be badlines
    ; (by default with Yscroll = 3) and that would interfere with sample timing

-   bit $d011 ; bit 7 of $d011 = rasterline >= 256
    bmi - ; loop while bit is set (negative flag = bit 7)
-   bit $d011
    bpl - ; loop while bit is clear
-   bit $d011
    bmi - ; loop while bit is set

    ; now we're at line 0 (even) so start the timer

    lda #%00010001 ; force load + enable timer
    sta $dd0e ; timer A control register
    lda #%10000001 ; enable timer A interrupts
    sta $dd0d ; interrupt control register


    jmp * ; just let the interrupts do their thing


nmi:
    pha ; we need to backup A because we'd be corrupting it otherwise.
        ; Not needed for X or Y cause we're not using those registers

    ; we will use self-modifying code for this, bear with me
    ; SamplePtr is a 16 bit pointer that also happens to be the address
    ; portion of an LDA, so we don't need something like LDA ($fe), Y
    ; (which would require corrupting Y)
    SamplePtr = *+1
    lda sample

    ; I'll just be super lazy and right-shift this value 4 times because
    ; I'm just reusing an 8 bit sample from a different project :>
    lsr
    lsr
    lsr
    lsr

    ; $d418's lower 4 bits control the SIDs global volume
    ; Changing it also creates a little pop sound, and modulating the volume
    ; rapidly makes simple sample playback possible
    sta $d418

    ; and advance the sample pointer
    inc SamplePtr
    bne +
        ; if there was an overflow, also inc the upper byte
        inc SamplePtr+1

        ; and if the end of the sample was reached, reset the pointer
        ; (just checking the high byte because I'm lazy and playing the last
        ;  couple of samples is not thaaaat important)
        lda SamplePtr+1
        cmp #>sample_end
        bne +
            lda #>sample
            sta SamplePtr+1
    +

    ; reading from $dd0d acknowledges the interrupt
    ; without this, no further interrupts would fire
    bit $dd0d

    pla ; restore A
    rti ; and return (RTI != RTS, RTI also restores the CPU's flags)




!align 255, 0
sample:
!bin "amen.bin"
sample_end:
