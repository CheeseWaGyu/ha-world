; HA World for Pokemon Crystal - sandbox. Runs from WRAM with interrupts off.
; The screen you were on becomes 10x9 stamps of 16x16, using the game's own tiles.
DEF vReqSlot  EQU $CE00
DEF vReqCount EQU $CE01
DEF vCursor   EQU $CE02
DEF vPad      EQU $CE03
DEF vMode     EQU $CE04 ; 0 play, 1 edit, 2 pick
DEF vBrush    EQU $CE05
DEF vBrushOn  EQU $CE06
DEF vEdits    EQU $CE07
DEF vDraw     EQU $CE08
DEF vPick     EQU $CE09
DEF vReady    EQU $CE0A
DEF vPlayer   EQU $CE0B ; cell the player stands on
DEF vFace     EQU $CE0C ; 0 down, 1 up, 2 left, 3 right
DEF vAttr     EQU $CE0D ; palette and bank of the player sprite
DEF vTarget   EQU $CE0E ; cell in front, $FF outside the screen
DEF vSlots    EQU $CE10
DEF vBX       EQU $CE18
DEF vBY       EQU $CE19
DEF SNAP      EQU $C500 ; 90 * (4 tiles, 4 attributes)
DEF OFFS      EQU $C800
DEF ONS       EQU $C85A
DEF LINKS     EQU $C8B4
DEF STATES    EQU $C90E

SECTION "world", ROM0[$0000]
LOAD "ram", WRAM0[$C000]
Start:
    di
    ld sp, $CFF0
    ldh a, [$FF40]
    bit 7, a
    jr z, .off
.wait:
    ldh a, [$FF44]
    cp 144
    jr c, .wait
.off:
    ldh a, [$FF40]
    ld [vBX], a             ; old LCDC, for the map address
    xor a
    ldh [$FF40], a
    ldh [$FF26], a
    ld hl, vReqSlot
    ld bc, $18
    call Fill
    ld hl, OFFS
    ld bc, 360
    call Fill
    call Capture
    ; the garden starts as the screen itself
    ld c, 0
.init:
    ld b, 0
    ld hl, OFFS
    add hl, bc
    ld [hl], c
    ld hl, ONS
    add hl, bc
    ld [hl], c
    inc c
    ld a, c
    cp 90
    jr nz, .init
    ld a, 44
    ld [vPlayer], a         ; where the player is on the real screen
    call Target
    ld hl, $FE00
    ld b, 40
.oam:
    ld a, [hl+]
    cp 76
    jr nz, .next1
    ld a, [hl]
    cp 72
    jr nz, .next1
    inc l
    inc l
    ld a, [hl]
    and $0F
    ld [vAttr], a
    jr .found
.next1:
    inc l
    inc l
    inc l
    dec b
    jr nz, .oam
.found:
    ld hl, $FE00
    ld bc, 160
    xor a
    call Fill
    ldh [$FF4F], a
    ld hl, $87F0            ; cursor corner in the last sprite tile, colour 3
    ld de, Corner
    ld b, 8
.tile:
    ld a, [de]
    inc de
    ld [hl+], a
    ld [hl+], a
    dec b
    jr nz, .tile
    xor a
    ldh [$FF42], a
    ldh [$FF43], a
    ld c, 0
.all:
    push bc
    ld a, c
    call DrawCell
    pop bc
    inc c
    ld a, c
    cp 90
    jr nz, .all
    ld a, 1
    ld [vReady], a
    ld a, $82               ; BG map $9800, tiles $8800, sprites on top
    ldh [$FF40], a

Main:
.visible:
    ldh a, [$FF44]
    cp 144
    jr nc, .visible
.blank:
    ldh a, [$FF44]
    cp 144
    jr c, .blank
    call Sprites
    ld a, [vMode]
    cp 2
    ld a, [vPick]
    jr z, .here
    ld a, [vTarget]
    cp 90
    jr nc, .skip
.here:
    call DrawCell
.skip:
    ld b, 4
.some:
    push bc
    ld a, [vDraw]
    inc a
    cp 90
    jr c, .keep
    xor a
.keep:
    ld [vDraw], a
    call DrawCell
    pop bc
    dec b
    jr nz, .some
    call Input
    call Receive
    jr Main

; c = tile x, b = tile y -> hl = address in the map the game was showing
MapAddr:
    ld a, b
    and 31
    ld l, a
    ld h, 0
    REPT 5
    add hl, hl
    ENDR
    ld a, c
    and 31
    or l
    ld l, a
    ld a, [vBX]
    bit 3, a
    ld a, $98
    jr z, .low
    ld a, $9C
.low:
    add h
    ld h, a
    ret

Capture:
    ld de, SNAP
    ldh a, [$FF42]
    REPT 3
    srl a
    ENDR
    ld b, a                 ; tile y
    ld a, 9
.row:
    push af
    ldh a, [$FF43]
    REPT 3
    srl a
    ENDR
    ld c, a                 ; tile x
    ld a, 10
.cell:
    push af
    xor a
    call Four
    ld a, 1
    call Four
    inc c
    inc c
    pop af
    dec a
    jr nz, .cell
    inc b
    inc b
    pop af
    dec a
    jr nz, .row
    xor a
    ldh [$FF4F], a
    ret
Four:                       ; copy the 2x2 at (c,b) from VRAM bank a to [de]
    ldh [$FF4F], a
    call One
    inc c
    call One
    dec c
    inc b
    call One
    inc c
    call One
    dec c
    dec b
    ret
One:
    call MapAddr
    ld a, [hl]
    ld [de], a
    inc de
    ret

; a = cell 0..89
DrawCell:
    ld c, a
    ld b, 0
    ld a, [vMode]
    cp 2
    ld a, c
    jr z, .stamp
    ld hl, LINKS
    add hl, bc
    ld a, [hl]
    and a
    jr z, .local
    dec a
    ld e, a
    ld d, 0
    ld hl, vSlots
    add hl, de
    bit 2, [hl]
    jr .choose
.local:
    ld hl, STATES
    add hl, bc
    bit 0, [hl]
.choose:
    ld hl, OFFS
    jr z, .get
    ld hl, ONS
.get:
    add hl, bc
    ld a, [hl]
.stamp:
    ld l, a
    ld h, 0
    add hl, hl
    add hl, hl
    add hl, hl
    ld de, SNAP
    add hl, de
    push hl
    ; destination: $9800 + row*64 + col*2
    ld a, c
    ld d, 0
.div:
    cp 10
    jr c, .done
    sub 10
    inc d
    jr .div
.done:
    add a
    ld e, a
    ld a, d
    rrca
    rrca
    and $C0
    or e
    ld e, a
    ld a, d
    srl a
    srl a
    add $98
    ld d, a
    pop hl
    xor a
    call Put
    ld a, 1
    call Put
    xor a
    ldh [$FF4F], a
    ret
Put:                        ; 4 bytes from [hl] to the 2x2 at de, VRAM bank a
    ldh [$FF4F], a
    push de
    ld a, [hl+]
    ld [de], a
    inc e
    ld a, [hl+]
    ld [de], a
    ld a, e
    add 31
    ld e, a
    ld a, [hl+]
    ld [de], a
    inc e
    ld a, [hl+]
    ld [de], a
    pop de
    ret

Sprites:
    ld hl, $FE00
    ld a, [vMode]
    cp 2
    jr z, .picking
    call Player
    ld a, [vTarget]
    jr .frame
.picking:
    xor a                   ; hide the player
    ld bc, 16
    call Fill
    ld hl, $FE10
    ld a, [vPick]
.frame:
    ld hl, $FE10
    cp 90
    jr c, .in
    xor a
    ld bc, 16
    call Fill
    jr .palette
.in:
    call CellXY
    ld a, $07
    ld e, 0
    call Corner4
    ld a, $27
    ld e, 0
    call Corner4
    ld a, $47
    ld e, 8
    call Corner4
    ld a, $67
    ld e, 8
    call Corner4
.palette:
    ld a, $BE               ; OBJ palette 7 colour 3, so the player keeps its own
    ldh [$FF6A], a
    ld a, [vMode]
    ld de, $001F
    and a
    jr z, .col
    dec a
    ld de, $03FF
    jr z, .col
    ld de, $7C00
.col:
    ld a, e
    ldh [$FF6B], a
    ld a, d
    ldh [$FF6B], a
    ret

; a = cell -> b = OAM y, c = OAM x
CellXY:
    ld b, 16
.div:
    cp 10
    jr c, .done
    sub 10
    ld c, a
    ld a, b
    add 16
    ld b, a
    ld a, c
    jr .div
.done:
    swap a
    add 8
    ld c, a
    ret
Corner4:                    ; a = flags, e = y offset; x+8 when flipped in x
    ld d, a
    ld a, b
    add e
    ld [hl+], a
    ld a, c
    bit 5, d
    jr z, .x
    add 8
.x:
    ld [hl+], a
    ld a, $7F
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ret

; the player's own standing frames: down $00, up $04, left $08, right = left mirrored
Player:
    ld a, [vPlayer]
    call CellXY
    ld a, b
    sub 4
    ld b, a
    ld a, [vFace]
    cp 3
    jr z, .right
    add a
    add a
    ld e, a                 ; first tile
    ld a, [vAttr]
    ld d, a
    jr .draw
.right:
    ld e, 8
    ld a, [vAttr]
    or $20
    ld d, a
.draw:
    push de
    ld a, 0
    call Part
    ld a, 1
    call Part
    ld a, 2
    call Part
    ld a, 3
    call Part
    pop de
    ret
Part:                       ; a = tile 0..3 (TL, TR, BL, BR)
    push af
    bit 1, a
    ld a, b
    jr z, .y
    add 8
.y:
    ld [hl+], a
    pop af
    push af
    and 1
    bit 5, d
    jr z, .nf
    xor 1
.nf:
    add a
    add a
    add a
    add c
    ld [hl+], a
    pop af
    add e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    ret

; vTarget = the cell the player is facing
Target:
    ld a, [vPlayer]
    ld b, a
.mod:
    cp 10
    jr c, .col
    sub 10
    jr .mod
.col:
    ld c, a                 ; column
    ld a, [vFace]
    and a
    jr z, .down
    dec a
    jr z, .up
    dec a
    jr z, .left
    ld a, c
    cp 9
    jr z, .out
    ld a, b
    inc a
    jr .set
.left:
    ld a, c
    and a
    jr z, .out
    ld a, b
    dec a
    jr .set
.up:
    ld a, b
    sub 10
    jr c, .out
    jr .set
.down:
    ld a, b
    add 10
    cp 90
    jr c, .set
.out:
    ld a, $FF
.set:
    ld [vTarget], a
    ret

; de = cell -> Z when it still shows the original scenery
IsPlain:
    ld hl, OFFS
    add hl, de
    ld a, [hl]
    cp e
    ret nz
    ld hl, ONS
    add hl, de
    ld a, [hl]
    cp e
    ret nz
    ld hl, LINKS
    add hl, de
    ld a, [hl]
    and a
    ret

Input:
    ld a, $20
    ldh [$FF00], a
    ldh a, [$FF00]
    ldh a, [$FF00]
    ldh a, [$FF00]
    cpl
    and $0F
    swap a
    ld b, a
    ld a, $10
    ldh [$FF00], a
    ldh a, [$FF00]
    ldh a, [$FF00]
    ldh a, [$FF00]
    cpl
    and $0F
    or b
    ld b, a
    ld a, [vPad]
    cpl
    and b
    ld c, a                 ; newly pressed
    ld a, b
    ld [vPad], a
    ld a, [vMode]
    cp 2
    jr z, PickMove
    ld a, c
    and $F0
    jr z, Act
    ld b, 3                 ; right
    bit 4, c
    jr nz, .dir
    dec b                   ; left
    bit 5, c
    jr nz, .dir
    dec b                   ; up
    bit 6, c
    jr nz, .dir
    dec b                   ; down
.dir:
    ld a, [vFace]
    cp b
    jr z, .walk
    ld a, b                 ; first press turns
    ld [vFace], a
    jp Target
.walk:
    ld a, [vTarget]
    cp 90
    ret nc
    ld e, a
    ld d, 0
    call IsPlain
    ret nz                  ; objects block the way
    ld a, e
    ld [vPlayer], a
    jp Target
Act:
    ld a, [vTarget]
    ld e, a
    ld d, 0
    ld a, [vMode]
    and a
    jp z, Play
    jp Edit
PickMove:
    ld a, [vPick]
    bit 4, c
    jr z, .r
    inc a
.r:
    bit 5, c
    jr z, .l
    add 89
.l:
    bit 6, c
    jr z, .u
    add 80
.u:
    bit 7, c
    jr z, .d
    add 10
.d:
.mod:
    cp 90
    jr c, .ok
    sub 90
    jr .mod
.ok:
    ld [vPick], a
    ld e, a
Pick:
    bit 0, c                ; A: brush
    jr z, .notA
    ld a, e
    ld [vBrush], a
    ld [vBrushOn], a
    jr .back
.notA:
    bit 2, c                ; SELECT: ON look only
    jr z, .notSel
    ld a, e
    ld [vBrushOn], a
    jr .back
.notSel:
    bit 1, c
    ret z
.back:
    ld a, 1
    ld [vMode], a
    ret
Play:
    bit 3, c                ; START
    jr z, .use
    ld a, 1
    ld [vMode], a
    ret
.use:
    bit 0, c
    ret z
    ld a, e
    cp 90
    ret nc
    ld hl, LINKS
    add hl, de
    ld a, [hl]
    and a
    jr z, .toggle
    dec a
    ld [vReqSlot], a
    ld hl, vReqCount
    inc [hl]
    ret
.toggle:
    ld hl, STATES
    add hl, de
    ld a, [hl]
    xor 1
    ld [hl], a
    ret
Edit:
    bit 3, c
    jr z, .notStart
    xor a
    ld [vMode], a
    ret
.notStart:
    bit 1, c                ; B: picker
    jr z, .notB
    ld a, 2
    ld [vMode], a
    ret
.notB:
    ld a, e
    cp 90
    ret nc
    bit 0, c                ; A: place, or tidy away the same thing
    jr z, .notA
    ld hl, OFFS
    add hl, de
    ld a, [vBrush]
    cp [hl]
    jr nz, .put
    ld hl, ONS
    add hl, de
    ld a, [vBrushOn]
    cp [hl]
    jr nz, .put
    ld hl, OFFS
    add hl, de
    ld [hl], e
    ld hl, ONS
    add hl, de
    ld [hl], e
    ld hl, LINKS
    add hl, de
    ld [hl], 0
    ld hl, STATES
    add hl, de
    ld [hl], 0
    jr .changed
.put:
    ld hl, OFFS
    add hl, de
    ld a, [vBrush]
    ld [hl], a
    ld hl, ONS
    add hl, de
    ld a, [vBrushOn]
    ld [hl], a
    ld hl, STATES
    add hl, de
    ld [hl], 0
    jr .changed
.notA:
    bit 2, c                ; SELECT: link none, 1..8
    ret z
    ld hl, LINKS
    add hl, de
    ld a, [hl]
    inc a
    cp 9
    jr c, .set
    xor a
.set:
    ld [hl], a
.changed:
    ld hl, vEdits
    inc [hl]
    ret

; One byte from the script, as two nibbles on the four buttons.
; (Directions are avoided: emulators may drop opposite directions.)
Receive:
    ld a, $10
    ldh [$FF00], a
HiBegin::
    nop
    ldh a, [$FF00]
    ldh a, [$FF00]
    ldh a, [$FF00]
HiDone::
    cpl
    and $0F
    swap a
    ld b, a
LoBegin::
    nop
    ldh a, [$FF00]
    ldh a, [$FF00]
    ldh a, [$FF00]
LoDone::
    cpl
    and $0F
    or b
DataEnd::
    nop
    ld b, a
    ld a, $30
    ldh [$FF00], a
    bit 1, b                ; valid marker
    ret z
    ld a, b
    swap a
    rrca
    and 7
    ld e, a
    ld d, 0
    ld hl, vSlots
    add hl, de
    ld [hl], b
    ret

Fill:                       ; a -> [hl], bc bytes; keeps a
    ld d, a
.loop:
    ld [hl], d
    inc hl
    dec bc
    ld a, b
    or c
    jr nz, .loop
    ld a, d
    ret

Corner:
    db $FC, $FC, $C0, $C0, $C0, $C0, $00, $00
ASSERT @ <= SNAP, "program overlaps the snapshot"
ENDL
