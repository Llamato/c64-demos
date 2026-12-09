; test bit / pulse samples (I don't even know the proper name) example by Julia

; Do take a look at d418samples first.
; This method works on all SIDs and offers higher fidelity, but at a cost ...

; The basic idea is that we want to use PWM (Pulse Width Modulation, look it up
; if you're not familiar with it) to output our audio signal. Now normally,
; the SID's oscillators only support frequencies up to 4 kilohertz which would
; create a horrible beeping noise. But conveniently, the voice control registers
; have a debug feature called the "test bit" which just resets the oscillator
; to 0 (and holds it at 0 as long as the test bit is set). Doing this 16000
; times per second gets you, well, a 16 kHz sound. Which is basically inaudible,
; assuming you're over 30. So we can create a 16 kHz pulse wave and just write
; our sample values to the pulse width register, and an with appropriate freq
; value set for the oscillator, ... it just works.

; While the SID's lower pulse width register is 8 bits wide, our playback
; resolution will be closer to 6 bits because the SID only updates its pulse
; output value once per clock cycle (I believe? Maybe twice? don't quote me).

; Now, the bad part is that 16 kHz playback eats up a lot of CPU time, more
; than you can usually afford. This routine also doesn't use interrupts because
; the overhead would be unbearable. And lower playback rates would be audible -
; 16 kHz is right at the edge of what humans can hear. If you want to hear the
; carrier frequency, just set your emulator to 50% speed and you'll hear an
; ear-piercing noise.

; Also, and this is kind of unnecessary, but to stay in sync with the video
; chip, we'll be outputting a sample every rasterline = every 63 cycles =
; every ~63 microseconds = at a bit under 16 kHz. Our main loop takes exactly
; 63 cycles to run, that's how we stay synced. Do not try at home.
; The light gray line you might see on your C64 / your emulator indicates when
; writes to the border color occur - it creates a "gray dot" every time. This
; line is stationary, that's how you can tell we're not desyncing.

; anyway, here's a demo that uses this technique: youtu.be/6p4JBqocc_o?t=703

*= $0801

; --- BASIC Upstart Stub (10 SYS 2061) ---
    !16 next_line   ; Pointer to next line
    !16 10          ; Line number 10
    !byte $9e         ; BASIC token for SYS
    !text "2061"      ; Address of our code (Decimal: 2061 = Hex $080D)
    !byte $00         ; End of BASIC line
next_line:
    !16 $0000       ; End of BASIC program

*= $080d

    ; no random interrupts please
    sei

    ; we want no badlines either (yeah this is getting a little impractical)
    lda $d011
    and #%11101111 ; clear the Display Enable bit
    sta $d011

    ; just wait for two frames to be super extra sure that we won't get
    ; badlines (because the VIC only disables the output if Display
    ; Enable is 0 when the 320x200 display region would start)

    ; note that reading and writing from/to $d011 does different things
-   bit $d011
    bpl -
-   bit $d011
    bmi -
-   bit $d011
    bpl -
-   bit $d011
    bmi -

    lda #$0f
    sta $d418 ; crank up the volume (we won't be changing it this time)

    ; set the first voice's ADSR to A=$f, D=$f, S=$a, R=$f
    ; just to demonstrate that the ADSR affects the volume of the sample output
    ; because we're using a voice to output them. You could even still apply a
    ; filter! (not demonstrated in this example)
    lda #$ff
    sta $d405
    lda #$af
    sta $d406

    ; this calculation is kinda fucked up - just know that this is needed to
    ; initialise voice 1's pitch register
    ; (we won't be changing it either)
    lda #<($1000000 / $10 / (63 - 6 - 8))
    sta $d400
    lda #>($1000000 / $10 / (63 - 6 - 8))
    sta $d401

    ; now we're done setting things up, let's get to the good stuff
loop:
    lda #$49 ;%01001001, pulse wave + test bit + gate bit
    sta $d404

    SamplePtr = *+1 ; same shenanigans as in d418samples
    ldx sample ; could just be lda but we'll have some fun with this value further down
    stx $d402 ; write the sample value to the pulse register

    lda #$41 ;%01000001, pulse wave + gate bit
    sta $d404

    ; advance SamplePtr
    lda SamplePtr
    clc
    adc #1
    sta SamplePtr

    ; and update the hibyte
    lda SamplePtr+1
    adc #0 ; just add C
    cmp #>sample_end

    ; we need the code to take the same number of clock cycles to execute no
    ; matter what, otherwise our timing would desync and we wouldn't be putting
    ; out a sample every 63 cycles. So branches are kinda difficult because
    ; they can skip over sections of code, thereby making execution faster.
    ; However, branches take 3 cycles to execute when they are taken and they
    ; take 2 to execute when they're not taken (ignoring page boundaries,
    ; just don't worry about it). Let's put that to use:

    ; cycle counts for Z=0 Z=1 (0 = not equal, 1 = equal)
                      ; 0   0 (start counting at 0)
    bne +             ; 3   2 (branch is taken in the former case)
    +
    bne +             ; 6   4 (branch is taken in the former case)
        lda #>sample  ; -   6 (lda #imm (2 cycles) is only executed in the latter case)
    +
                      ; 6   6 -> takes 6 cycles in both cases
    ; And that's why we need that first branch that branches over nothing.
    ; Note that swapping them around would break this little contraption
    ; because lda #>sample sets Z to 0. Be mindful of that!
    sta SamplePtr+1

    ; now we're done with all that so we've got some time to waste until we
    ; need to output the next sample. So why don't we just output the current
    ; sample value as the new background color? Actually, why not use a lookup
    ; table to convert the sample value into a grayscale color value that
    ; represents the amplitude of the sample? :D

    ; A table lookup could mess up our timing if it crossed a page boundary
    ; so we will need to make sure that never happens - e.g. just by aligning
    ; the table to start at $xx00
    lda sample_to_color_lookup, X ; remember that X is still set to the sample value
    sta $d020 ; border color (everything is the border when Display Enable is off)

    ; and we need to waste 5 more cycles:
    nop
    jmp loop ; I suppose this isn't really "wasted" but you know what I mean


!align 255, 0 ; this aligns the table to an address ending in $00
; values have higher amplitudes the further they are from 128
sample_to_color_lookup:
!fill 32, 1  ; white
!fill 32, 15 ; light gray
!fill 32, 12 ; gray
!fill 24, 11 ; dark gray
!fill 16,  0 ; black
!fill 24, 11 ; dark gray
!fill 32, 12 ; gray
!fill 32, 15 ; light gray
!fill 32, 1  ; white
;    ---
;sum:256

!align 255, 0
sample:
!bin "amen16khz.bin"
sample_end:
