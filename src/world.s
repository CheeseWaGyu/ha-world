; HA world: one-screen platformer. Cells are 16x16; a cell number is row*16+col.
OAM=$0200
ATTR=$0400      ; shadow of the attribute table (64)
skind=$0440     ; 8 entity kinds: 0 switch, 1 cover, 2 scene, 3 sensor
son=$0448       ; 8 states
; zero page. Lua reads $10-$17.
pad=$00
prev=$01
new=$02
msg=$03
px=$04
py=$05
ysub=$06
vyl=$07
vyh=$08
ground=$09
face=$0A
step=$0B
dirty=$0C
cyc=$0D
tc=$0E
tx=$0F
reqslot=$10
reqseq=$11
edit=$12
cur=$13
item=$14
editseq=$15
last=$16        ; scene cell being touched
tmp=$17
ty=$18
cnt=$19
pal=$1A
sh=$1B

.segment "ONE"
opos:  .res 24, 0               ; the layout; Lua fills this in before loading
oitem: .res 24, 0               ; 0 free, 1 brick, 2..9 entity 1..8
tiles:  ; TL TR BL BR
  .byte $24,$24,$24,$24         ; 0 sky
  .byte $45,$45,$47,$47         ; 1 brick
  .byte $B4,$B5,$B6,$B7         ; 2 ground
  .byte $53,$54,$55,$56         ; 3 ? block (switch on)
  .byte $57,$58,$59,$5A         ; 4 used block (switch off)
  .byte $60,$63,$64,$67         ; 5 pipe (cover)
  .byte $A5,$A6,$A7,$A8         ; 6 coin (scene)
  .byte $AB,$AD,$AC,$AE         ; 7 solid block (sensor)
lookoff: .byte 4,5,6,7          ; look and palette for each kind, off / on
paloff:  .byte 0,0,1,3
lookon:  .byte 3,5,6,7
palon:   .byte 1,2,3,1
pals: .byte $22,$36,$17,$0F, $22,$27,$17,$0F, $22,$29,$1A,$0F, $22,$30,$10,$0F
      .byte $22,$16,$27,$18
frames: .byte $3A,$37,$4F,$4F, $32,$33,$34,$35, $36,$37,$38,$39, $32,$41,$42,$43

.segment "MAIN"         ; $053D
entry:
  sei
  cld
  ldx #$FF
  txs
  lda #0
  sta $2000
  jsr vwait
  lda #0
  sta $2001
  ldx #$1F
: sta $00,x
  dex
  bpl :-
  ldx #$4F
: sta ATTR,x
  dex
  bpl :-
  lda #$3F
  sta $2006
  lda #0
  sta $2006
  tax
: lda pals,x
  sta $2007
  inx
  cpx #20
  bne :-
  lda #$F0
  ldx #0
: sta OAM,x
  inx
  bne :-
  lda #$20                      ; clear the nametable and attributes
  sta $2006
  lda #0
  sta $2006
  ldy #4
  lda #$24
: sta $2007
  inx
  bne :-
  dey
  bne :-
  lda #$23
  sta $2006
  lda #$C0
  sta $2006
  ldx #64
  lda #0
: sta $2007
  dex
  bne :-
: lda tc                        ; draw all 240 cells
  jsr drawcell
  inc tc
  lda tc
  cmp #240
  bne :-
  lda #120
  sta px
  lda #192
  sta py
  lda #1
  sta item
  sta face
  lda #$FF
  sta dirty
  sta last
  lda #$67
  sta cur
frame:
  jsr vwait
  lda #0
  sta $2003
  lda #$02
  sta $4014
  lda dirty                     ; one cell per frame: the changed one, else the next object
  cmp #$FF
  bne @draw
  inc cyc
  lda cyc
  cmp #24
  bcc :+
  lda #0
  sta cyc
: tax
  lda oitem,x
  beq @drawn
  lda opos,x
@draw:
  ldx #$FF
  stx dirty
  jsr drawcell
@drawn:
  lda #$10                      ; background from $1000, sprites from $0000, no NMI
  sta $2000
  lda #0
  sta $2005
  sta $2005
  lda #$1E
  sta $2001
  jsr input
  lda new
  and #$20                      ; Select: play / edit
  beq :+
  lda edit
  eor #1
  sta edit
: lda edit
  beq :+
  jsr editor
  jmp @show
: jsr play
@show:
  jsr sprite
  jmp frame

solid:                          ; point (tx,ty): carry set if solid; tc = cell
  lda tx
  lsr a
  lsr a
  lsr a
  lsr a
  sta tc
  lda ty
  and #$F0
  ora tc
  sta tc
  cmp #$D0
  bcs @yes
  cmp #$10
  bcc @yes
  jsr find
  bcc @no
  lda oitem,x
  cmp #2
  bcc @yes
  tax
  lda skind-2,x
  cmp #2
  beq @no                       ; coins can be walked through
@yes:
  sec
  rts
@no:
  clc
  rts

play:
  lda py                        ; standing on something?
  clc
  adc #16
  sta ty
  lda #3
  jsr pair
  lda #0
  rol a
  sta ground
  beq @air
  lda new
  and #$04                      ; Down: use the block under the feet
  beq :+
  lda px
  clc
  adc #8
  sta tx
  jsr solid
  jsr activate
: lda new
  and #$80
  beq @walk
  lda #$FB                      ; jump
  sta vyh
  lda #0
  sta vyl
  sta ground
@air:
  lda vyl                       ; gravity
  clc
  adc #$40
  sta vyl
  bcc :+
  inc vyh
: lda vyh
  bmi :+
  cmp #4
  bcc :+
  lda #4
  sta vyh
: lda ysub
  clc
  adc vyl
  sta ysub
  lda vyh
  adc #0
  beq @walk
  bmi @rise
  sta cnt
@fall:
  lda py
  clc
  adc #16
  sta ty
  lda #3
  jsr pair
  bcs @stop
  inc py
  dec cnt
  bne @fall
  beq @walk
@rise:
  sta cnt
@up:
  ldx py
  dex
  stx ty
  lda px                        ; the block above the middle of the head first
  clc
  adc #8
  sta tx
  jsr solid
  bcs @bump
  lda #3
  jsr pair
  bcs @bump
  dec py
  inc cnt
  bne @up
  beq @walk
@bump:
  jsr activate
@stop:
  lda #0
  sta vyl
  sta vyh
  sta ysub
@walk:
  lda pad
  and #3
  beq @still
  cmp #1
  beq :+
  lda #0
: sta face                      ; 1 = right, 0 = left
  lda pad
  and #$40
  beq :+
  lda #1
: clc
  adc #1
  sta cnt
  inc step
@move:
  ldx px
  lda face
  cmp #1
  beq :+
  cpx #0
  beq @touch
  dex
  stx tmp
  txa
  clc
  adc #2
  bne @edge
: cpx #240
  bcs @touch
  inx
  stx tmp
  txa
  clc
  adc #13
@edge:
  sta tx
  lda tmp
  pha
  lda py
  sta ty
  jsr solid
  bcs :+
  lda py
  clc
  adc #15
  sta ty
  jsr solid
: pla
  bcs @touch
  sta px
  dec cnt
  bne @move
  beq @touch
@still:
  sta step
@touch:                         ; a coin under the middle of the body fires once
  lda px
  clc
  adc #8
  sta tx
  lda py
  clc
  adc #8
  sta ty
  jsr solid
  lda tc
  cmp last
  beq :+
  sta last
  jsr activate
: rts

sprite:
  ldx #0                        ; standing
  lda ground
  bne :+
  ldx #12
  bne @put
: lda step
  beq @put
  ldx #4
  and #4
  beq @put
  ldx #8
@put:
  ldy #0
@one:
  tya
  and #8                        ; lower half
  clc
  adc py
  sec
  sbc #1
  sta OAM,y
  lda frames,x
  sta OAM+1,y
  lda face
  cmp #1
  beq :+
  lda #$40                      ; facing left: mirror and swap columns
: and #$40
  sta OAM+2,y
  sta tmp
  tya
  and #4
  beq :+
  lda #8
: ldy tmp
  beq :+
  eor #8
: clc
  adc px
  pha
  txa                           ; recover the OAM offset from the frame index
  and #3
  asl a
  asl a
  tay
  pla
  sta OAM+3,y
  inx
  iny
  iny
  iny
  iny
  cpy #16
  bne @one
  rts
.segment "LOW"
drawcell:                       ; A = cell
  sta ty
  and #$0F
  sta tx
  lda ty
  cmp #$D0
  ldy #2
  lda #0
  bcs @look
  lda ty
  jsr find
  ldy #0
  lda #0
  bcc @look
  lda oitem,x
  cmp #2
  bcs @ent
  ldy #1
  lda #0
  jmp @look
@ent:
  tax
  lda son-2,x
  pha
  lda skind-2,x
  tax
  pla
  bne :+
  ldy lookoff,x
  lda paloff,x
  jmp @look
: ldy lookon,x
  lda palon,x
@look:
  sta pal
  tya
  asl a
  asl a
  tax
  lda ty                        ; address = $2000 + row*64 + col*2
  lsr a
  lsr a
  lsr a
  lsr a
  lsr a
  lsr a
  ora #$20
  sta sh
  lda ty
  and #$30
  asl a
  asl a
  sta tmp
  lda tx
  asl a
  ora tmp
  sta tmp
  lda sh
  sta $2006
  lda tmp
  sta $2006
  lda tiles,x
  sta $2007
  lda tiles+1,x
  sta $2007
  lda sh
  sta $2006
  lda tmp
  ora #32
  sta $2006
  lda tiles+2,x
  sta $2007
  lda tiles+3,x
  sta $2007
  lda ty                        ; attribute index = (row/2)*8 + col/2
  and #$E0
  lsr a
  lsr a
  sta tmp
  lda tx
  lsr a
  ora tmp
  tax
  lda ty                        ; shift = ((row&1)*2 + (col&1))*2
  and #$10
  lsr a
  lsr a
  lsr a
  sta sh
  lda tx
  and #1
  ora sh
  tay
  lda #3
  sta sh
: dey
  bmi :+
  asl sh
  asl sh
  asl pal
  asl pal
  jmp :-
: lda sh
  eor #$FF
  and ATTR,x
  ora pal
  sta ATTR,x
  lda #$23
  sta $2006
  txa
  ora #$C0
  sta $2006
  lda ATTR,x
  sta $2007
  rts
.segment "ZPC"
editor:                         ; D-pad moves the box, B picks the item, A puts or takes
  lda new
  and #$40
  beq :+
  inc item
  lda item
  cmp #10
  bcc :+
  lda #1
  sta item
: ldx cur
  lda new
  lsr a
  bcc :+
  inx
: lsr a
  bcc :+
  dex
: lsr a
  bcc :+
  txa
  clc
  adc #16
  tax
: lsr a
  bcc :+
  txa
  sec
  sbc #16
  tax
: cpx #$10
  bcc :+
  cpx #$D0
  bcs :+
  stx cur
: lda new
  bpl @done
  lda cur
  jsr find
  bcc @put
  lda #0
  sta oitem,x
  beq @changed
@put:
  lda py                        ; never inside Mario
  sta ty
  jsr @hit
  beq @done
  lda py
  clc
  adc #15
  sta ty
  jsr @hit
  beq @done
  ldx #23
: lda oitem,x
  beq :+
  dex
  bpl :-
  rts
: lda cur
  sta opos,x
  lda item
  sta oitem,x
@changed:
  inc editseq
  lda cur
  sta dirty
@done:
  rts
@hit:                           ; Z set if either side of Mario is in the box's cell
  lda px
  clc
  adc #2
  sta tx
  jsr @cell
  beq :+
  lda px
  clc
  adc #13
  sta tx
  jsr @cell
: rts
@cell:
  lda tx
  lsr a
  lsr a
  lsr a
  lsr a
  sta tc
  lda ty
  and #$F0
  ora tc
  cmp cur
  rts
vwait:
  bit $2002
: bit $2002
  bpl :-
  rts
pair:                           ; is either (px+A, ty) or (px+13-A.., ty) solid?  A = left offset
  sta tmp
  clc
  adc px
  sta tx
  jsr solid
  bcs :+
  lda #15
  sec
  sbc tmp
  clc
  adc px
  sta tx
  jsr solid
: rts
.segment "ONE"
input:
  lda #1
  sta $4016
  lsr a
  sta $4016
  ldx #8
: lda $4016
  and #3
  cmp #1
  rol pad
  lda $4017
  and #1
  lsr a
  rol msg
  dex
  bne :-
  lda prev
  eor #$FF
  and pad
  sta new
  lda pad
  sta prev
  lda msg                       ; slot(3) kind(2) on(1) valid(1)
  and #2
  beq :+
  lda msg
  lsr a
  lsr a
  lsr a
  lsr a
  lsr a
  tax
  lda msg
  lsr a
  lsr a
  lsr a
  and #3
  sta skind,x
  lda msg
  lsr a
  lsr a
  and #1
  sta son,x
: rts
.segment "PRE"
find:                           ; A = cell. carry set and X = object index if one is there
  ldx #23
: cmp opos,x
  bne :+
  ldy oitem,x
  bne @yes
: dex
  bpl :--
  clc
  rts
@yes:
  sec
  rts
activate:                       ; tell Lua that the object in cell tc was used
  lda tc
  jsr find
  bcc :+
  lda oitem,x
  sec
  sbc #2
  bcc :+
  sta reqslot
  inc reqseq
  lda tc
  sta dirty
: rts
