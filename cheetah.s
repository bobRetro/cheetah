	processor 6502

VSYNC    = $00
VBLANK   = $01
WSYNC    = $02
RSYNC    = $03
NUSIZ0   = $04
NUSIZ1   = $05
COLUP0   = $06
COLUP1   = $07
COLUPF   = $08
COLUBK   = $09
CTRLPF   = $0a
REFP0    = $0b
REFP1    = $0c
PF0      = $0d
PF1      = $0e
PF2      = $0f
RESP0    = $10
RESP1    = $11
GRP0     = $1b
GRP1     = $1c
HMP0     = $20
HMP1     = $21
VDELP0   = $25
VDELP1   = $26
HMOVE    = $2a
INPT4    = $3c

SWCHA    = $0280
INTIM    = $0284
TIM8T    = $0295
TIM64T   = $0296

SCANLINE = $81
VALUE    = $82
REPS     = $83
BANKCFG  = $84
KEYDELAY = $87
COLUMN   = $88
GRHEIGHT = $e8

    org $fb00

Init
    nop
    nop
    ; Control byte value for 4k game that starts at $f000 or 2k game that belongs at $f800
    ldy  #$1d           ; Control byte bank 2 = $f000, bank 3 = $f800, Write off, ROM on
    ; The start address passed from the loader is stored in ($fe)
    ; The loader sets the low byte to 1 if it is a 2k game starting at $f000, 0 otherwise
    lda  $fe            
    cmp  #$00
    beq  Init1
    ; This is a 2k game that belongs at $f000
    ldy  #$19           ; Control byte bank 3 = $f000, bank 2 = $f800, Write off, ROM on
Init1
    sty  BANKCFG
    lda  #$12
    sta  COLUMN
WaitFire
    lda  INPT4
    and  #$80
    beq  WaitFire
    cld
    clc
    lda  #$00
    sta  KEYDELAY       ; Reset KEYDELAY to zero
    jsr  score
Start
    lda  #$00           ; get contents of memory
    sta  PF0
    sta  PF1
    sta  PF2            ; save into a pattern control register
    sta  CTRLPF         ; set background control register
    sta  COLUBK
    lda  #$47
    sta  COLUP1         ; set right side color
    sta  COLUP0
    lda  #$57
    sta  WSYNC          ; wait for horizontal sync
    sta  VBLANK         ; start vertical blanking
    sta  VSYNC          ; start vertical retrace
    lda  #$2a
    sta  TIM8T          ; set timer for appropriate length
Loop4
    ldy  INTIM
    bne  Loop4          ; waste time
    sty  WSYNC          ; wait for horizontal sync
    sty  VSYNC          ; end vertical retrace period
    lda  #$24
    sta  TIM64T         ; set timer for next wait
Loop3
    ldy  INTIM
    bne  Loop3          ; waste time
    sty  WSYNC          ; wait for horizontal sync
    ldy  #$04
    sty  VBLANK         ; end vertical blanking
    sty  WSYNC
    lda  #$e4           ; set number of scanlines
    sta  SCANLINE
    sta  WSYNC
    lda  #$00           ; clear background
    sta  PF0
    sta  PF1
    sta  PF2
    sta  REFP0
    sta  HMP1           ; move player 1 right 7 pixels
loop6
    stx  WSYNC
    ldx  SCANLINE
    cpx  #$b0           ; if at scanline #$b0 draw the code
    bne  b1
    lda  #$0e
    sta  COLUP0
    sta  COLUP1
    lda  #$09
    sta  GRHEIGHT
    jsr  code
    jsr  drawit
    lda  #$43
    sta  COLUP0
    lda  COLUMN         ; divide column by two and move cursor
    clc                 ; two columns at a time
    ror
    tax
    ldy  #$01
    jsr  movit
    jsr  cursor
b1
    cpx  #$a6           ; turn cursor off
    bne  b2
    lda  #$00
    sta  GRP0
    sta  GRP1
b2
    cpx  #$80           ; if column is #$12, draw START
    bne  b3
    lda  #$67
    sta  COLUP0
    sta  COLUP1
    lda  COLUMN
    cmp  #$12
    bne  b3
    lda  #$08
    sta  GRHEIGHT
    jsr  play
    jsr  drawit
b3
    cpx  #$50           ; draw Cheetah logo
    bne  b4
    lda  #$cc
    sta  COLUP0
    sta  COLUP1
    sta  WSYNC
    lda  #$1a
    sta  GRHEIGHT
    jsr  name
    jsr  drawit
b4
    dec  SCANLINE
    bne  loop6
    lda  SWCHA          ; read joystick
    and  #$f0
    tay
    cmp  #$f0
    bne  j0
    lda  #$00
    sta  KEYDELAY       ; if nothing pressed, reset keydelay
    jmp  b6
j0
    ldx  KEYDELAY
    inc  KEYDELAY
    cpx  #$00
    beq  j0_dir
    cpx  #$10           ; if keydelay = #$10, reset to repeat
    bne  b6
    lda  #$00
    sta  KEYDELAY
    beq  b6
j0_dir
    tya
    asl
    bcs  j2
    ldy  COLUMN         ; move cursor right
    iny
    cpy  #$13
    bne  j1
    ldy  #$0c
j1
    sty  COLUMN
j2
    asl
    bcs  j4
    ldy  COLUMN         ; move cursor left
    dey
    cpy  #$0b
    bne  j3
    ldy  #$12
j3
    sty  COLUMN
j4
    asl
    bcs  j5
    lda  COLUMN         ; decrease digit value
    clc
    sbc  #$0b
    tax
    lda  $90,x
    clc
    adc  #$f0
    sta  $90,x
    jmp  b6
j5
    asl
    bcs  b6
    lda  COLUMN         ; increase digit value
    clc
    sbc  #$0b
    tax
    lda  #$10
    clc
    adc  $90,x
    sta  $90,x
b6
    lda  INPT4          ; check for fire button
    and  #$80
    bne  b9
    ldy  COLUMN
    cpy  #$12
    bne  b7
    ldx  #$1e           ; if in START jump to game
m1
    lda  gocode,x
    sta  $a0,x
    dex
    bpl  m1
    jmp  $00a0
b7
    lda  $90            ; get high byte of address to modify
    clc                 ; from first digit in code (far left)
    ror
    ror
    ror
    ror
    ora  #$f0
    sta  $8f            ; put in zeropage variable
    lda  $92            ; get low nibble of address's low byte
    clc
    ror                 ; rotate it 4 times to put it in the right place
    ror
    ror
    ror
    ora  $91            ; join it with the high nibble
    sta  $8e            ; put in zeropage variable
    lda  $94            ; get low nibble of value's low byte
    clc
    ror                 ; rotate it 4 times to put it in the right place
    ror
    ror
    ror
    ora  $93            ; join it with the high nibble
    sta  VALUE          ; put in zeropage variable
    lda  $95            ; get low nibble of REPS low byte
    clc
    ror                 ; rotate it 4 times to put it in the right place
    ror
    ror
    ror
    sta  REPS           ; put in zeropage variable
    ldx  #$22
b8
    lda  bscode,x       ; loop to copy code that makes modification to game
    sta  $a0,x
    dex
    bpl  b8
    jsr  $00a0          ; jump to the code that modifies the game
    lda  #$0c           ; reset the cursor (will probably reset the code too)
    sta  COLUMN
    jmp  WaitFire
b9
    jmp  Start          ; do next screen (every 1/60th second)
drawit
    lda  #$03           ; set both players to 3 copies
    sta  NUSIZ0
    sta  NUSIZ1
    lda  #$01           ; set vertical delay on for both players
    sta  VDELP0
    sta  VDELP1
    ldx  #$06           ; move players 12 columns over
    ldy  #$00
    jsr  movit
    lda  #$f0           ; set player 0 to move left 1 pixel
    sta  HMP0
    sta  WSYNC
    sta  HMOVE          ; move player 0
    sec
    lda  SCANLINE       ; adjust scanline count
    sbc  GRHEIGHT
    sta  SCANLINE
loop2
    ldy  GRHEIGHT
    lda  ($aa),y        ; get player0 copy1 data
    sta  GRP0
    sta  WSYNC
    lda  ($ac),y        ; get player1 copy1 data
    sta  GRP1
    lda  ($ae),y        ; get player0 copy2 data
    sta  GRP0
    lda  ($b0),y        ; get player1 copy2 data
    sta  $e9
    lda  ($b2),y        ; get player0 copy3 data
    tax
    lda  ($b4),y        ; get player1 copy3 data
    tay
    lda  $e9
    sta  GRP1
    stx  GRP0
    sty  GRP1
    sta  GRP0
    dec  GRHEIGHT
    bpl  loop2          ; loop until done
    lda  #$00           ; clear player graphics
    sta  GRP1
    sta  GRP0
    rts

; Padding ($fce2-$fcff)
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

; Title/logo bitmaps (6 slices x 27 bytes, $fd00-$fda1)
title_gfx
    .byte $00,$f1,$4a,$4a,$71,$48,$f0,$03,$01
    .byte $00,$00,$01,$02,$05,$05,$05,$05,$06
    .byte $0f,$0f,$1f,$1e,$0e,$0f,$07,$01,$00
    .byte $00,$9c,$52,$52,$9c,$10,$30,$ff,$ff
    .byte $ff,$ff,$ff,$3a,$da,$fa,$f9,$db,$33
    .byte $ff,$ff,$ff,$3f,$00,$80,$ff,$ff,$00
    .byte $00,$1c,$22,$20,$20,$22,$1c,$f8,$f0
    .byte $0f,$ff,$ff,$cc,$bb,$aa,$cc,$ff,$ff
    .byte $ff,$ff,$e0,$80,$00,$00,$ff,$ff,$01
    .byte $00,$64,$94,$94,$64,$04,$0d,$03,$07
    .byte $f7,$ff,$ff,$91,$b5,$bd,$91,$bf,$fe
    .byte $ff,$ff,$3f,$07,$00,$00,$8c,$fc,$f0
    .byte $00,$e3,$94,$95,$e3,$80,$80,$ff,$ff
    .byte $ff,$f0,$e3,$52,$53,$5a,$3a,$78,$78
    .byte $fc,$ff,$ff,$ff,$7e,$3f,$1f,$19,$08
    .byte $00,$4c,$48,$48,$6c,$08,$00,$e0,$e0
    .byte $80,$00,$20,$90,$28,$00,$00,$00,$00
    .byte $c0,$e0,$e0,$c0,$c0,$c0,$80,$80,$80

cursor
    lda  COLUMN         ; if odd column, must use HMOVE
    and  #$01
    beq  c3
    lda  #$80
c3
    sta  HMP0
    sta  WSYNC
    sta  HMOVE
    lda  COLUMN
    cmp  #$12           ; if column 12, turn off cursor
    bne  c4             ; START will be turned on instead
    lda  #$00
    beq  c5
c4
    lda  #$ff
c5
    sta  GRP0
    lda  #$00
    sta  NUSIZ0         ; set to 1 copy of player0
    sta  GRP1
    rts

; Unused/trailing data ($fdc5-$fdff)
    .byte $08,$00,$a0,$24,$01,$d4,$81,$7c,$8d,$d2,$81,$70,$69,$63,$73,$00
    .byte $00,$00,$00,$9d,$08,$00,$a0,$24,$01,$d4,$81,$7c,$8d,$d2,$81,$4e
    .byte $56,$54,$2e,$2e,$2e,$00,$00,$89,$08,$00,$a0,$24,$01,$d4,$81,$7c
    .byte $8d,$d2,$81,$00,$00,$00,$00,$79,$08,$00,$a0

    org $fe00
; Bit-mapped graphics of hex digits 0-F ($fe00-$feff)
d0    .byte $00,$00,$38,$44,$44,$44,$44,$44,$44,$38,$00,$00,$00,$00,$00,$00
d1    .byte $00,$00,$10,$10,$10,$10,$10,$10,$30,$10,$00,$00,$00,$00,$00,$00
d2    .byte $00,$00,$7c,$40,$40,$30,$08,$04,$44,$38,$00,$00,$00,$00,$00,$00
d3    .byte $00,$00,$38,$44,$44,$04,$18,$04,$44,$38,$00,$00,$00,$00,$00,$00
d4    .byte $00,$00,$04,$04,$7e,$44,$24,$14,$0c,$04,$00,$00,$00,$00,$00,$00
d5    .byte $00,$00,$38,$44,$44,$04,$78,$40,$40,$7c,$00,$00,$00,$00,$00,$00
d6    .byte $00,$00,$38,$44,$44,$78,$40,$40,$44,$38,$00,$00,$00,$00,$00,$00
d7    .byte $00,$00,$20,$20,$10,$10,$08,$08,$04,$78,$00,$00,$00,$00,$00,$00
d8    .byte $00,$00,$38,$44,$44,$44,$38,$44,$44,$38,$00,$00,$00,$00,$00,$00
d9    .byte $00,$00,$38,$44,$04,$3c,$44,$44,$44,$38,$00,$00,$00,$00,$00,$00
da    .byte $00,$82,$82,$82,$7c,$44,$44,$28,$28,$10,$00,$00,$00,$00,$00,$00
db    .byte $00,$f8,$84,$84,$84,$f8,$84,$84,$84,$f8,$00,$00,$00,$00,$00,$00
dc    .byte $00,$3c,$42,$80,$80,$80,$80,$80,$42,$3c,$00,$00,$00,$00,$00,$00
dd    .byte $00,$f8,$84,$82,$82,$82,$82,$82,$84,$f8,$00,$00,$00,$00,$00,$00
de    .byte $00,$fc,$80,$80,$80,$fc,$80,$80,$80,$fc,$00,$00,$00,$00,$00,$00
df    .byte $00,$80,$80,$80,$80,$f8,$80,$80,$80,$fc,$00,$00,$00,$00,$00,$00

    org $ff00
; START bitmaps (6 slices x 9 bytes, $ff00-$ff35)
start_gfx
    .byte $00,$03,$04,$00,$00,$03,$04,$04,$03
    .byte $00,$81,$41,$41,$41,$81,$01,$41,$87
    .byte $00,$08,$08,$04,$07,$04,$02,$02,$c1
    .byte $00,$24,$24,$44,$c4,$47,$84,$84,$07
    .byte $00,$41,$41,$41,$41,$81,$41,$41,$87
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$c0

; Lookup table for title_gfx
table2
    .byte $00,$fd,$1b,$fd,$36,$fd,$51,$fd,$6c,$fd,$87,$fd

; Horizontal adjustment for cursor
table3
    .byte $00,$00,$00,$00,$00,$00,$00,$f0,$e0

; Lookup table for START
table4
    .byte $00,$ff,$09,$ff,$12,$ff,$1b,$ff,$24,$ff,$2d,$ff

; #$23 bytes
; Code copied to zero-page ($00a0) to modify game
bscode
    lda  BANKCFG        ; Set banks up so game is in $f000 - $ffff
    ora  #$02
    and  #$fe
    tax
    lda  $f000,x
    sta  $fff8
    ldx  VALUE          ; Get value entered in code
    ldy  REPS           ; Get # of times to repeat value
bs1
    lda  $f000,x        ; Tells Supercharger what value to store
    lda  ($8e),y        ; Stores value at memory location in ($8e)
    dey
    bpl  bs1            ; Loop until all REPS done
    ldx  $80            ; Switch Cheetah back into SC
    lda  $f000,x
    sta  $fff8
    rts

; #$15 bytes
; Code copied to zero-page ($00a0) to start game
gocode
    lda  $f7fc          ; get lobyte of game reset address
    sta  $e0
    lda  $f7fd          ; get hibyte of game reset address
    sta  $e1
    ldx  BANKCFG        ; Set banks up and activate Supercharger bankswitch lock
    lda  $f000,x
    sta  $fff8
    jmp  ($00e0)        ; start game

score                   ; initializes code to zero
    ldx  #$06
loop5
    lda  #$00
    sta  $90,x
    dex
    bpl  loop5
    rts
name                    ; copies addresses to zero-page for "Cheetah"
    ldx  #$0b
loop7
    lda  table2,x
    sta  $aa,x
    dex
    bpl  loop7
    rts
play                    ; copies addresses to zero-page for drawing "START"
    ldx  #$0b
loop8
    lda  table4,x
    sta  $aa,x
    dex
    bpl  loop8
    clc
    lda  SCANLINE
    sbc  #$06
    sta  SCANLINE
    rts
code                    ; puts necessary addresses in zero-page locations
    ldx  #$0d           ; for drawing the 6-digit code
    ldy  #$06           ; each digit is spaced $10 bytes apart
code1                   ; to allow for easy display (e.g. 2 is at $FE20 and A at $FEA0)
    lda  #$fe
    sta  $aa,x
    lda  $0090,y
    sta  $a9,x
    dex
    dex
    dey
    bpl  code1
    rts
movit
    sta  WSYNC          ; wait for scanline
loop1
    dex                 ; wait for column (15 bit wide) x
    bpl  loop1
    nop                 ; additional delay
    sta  RESP0          ; reset player 0
    sta  RESP1          ; reset player 1
    cpy  #$00           ; if y then compensate column
    beq  mvexit
    tax
    lda  table3,x       ; get compensation value from table3
    sta  HMP0
    sta  WSYNC
    sta  HMOVE
mvexit
    rts

; Unused bytes ($ffe1-$fffb)
    .byte $7f,$00,$00,$00,$00,$00,$00,$a7,$00,$00,$00,$00,$00,$00,$00,$00
    .byte $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00

    org $fffc
vectors
    .byte $00,$fb,$00,$fb
