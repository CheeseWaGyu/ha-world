; HA World for Pokemon Crystal - stage 1 prototype. Runs from WRAM with interrupts off.
DEF vReqSlot  EQU $CE00
DEF vReqCount EQU $CE01
DEF vCursor   EQU $CE02
DEF vPad      EQU $CE03
DEF vSlots    EQU $CE10 ; 8 bytes: slot<<5 | kind<<3 | on<<2 | 2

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
    xor a
    ldh [$FF40], a
.off:
    xor a
    ldh [$FF26], a            ; sound off
    ld hl, vReqSlot
    ld bc, $20
    call Fill
    ; map attributes (VRAM bank 1), then map (bank 0)
    ld a, 1
    ldh [$FF4F], a
    ld hl, $9800
    ld bc, $400
    xor a
    call Fill
    ldh [$FF4F], a
    ld hl, $9800
    ld bc, $400
    call Fill
    ; four solid tiles, colours 0-3
    ld hl, $8000
    ld de, $0000
    call Tile
    ld de, $00FF
    call Tile
    ld de, $FF00
    call Tile
    ld de, $FFFF
    call Tile
    ld a, $80
    ldh [$FF68], a
    ld hl, Palette
    ld b, 8
.pal:
    ld a, [hl+]
    ldh [$FF69], a
    dec b
    jr nz, .pal
    xor a
    ldh [$FF42], a
    ldh [$FF43], a
    ld a, $91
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
    call Draw
    call Input
    call Receive
    jr Main

Draw:
    ld hl, $9902
    ld de, vSlots
    ld c, 0
.next:
    ld a, [de]
    inc de
    bit 2, a
    ld a, 1
    jr z, .block
    ld a, 2
.block:
    ld [hl], a
    push hl
    ld a, l
    add $40
    ld l, a
    ld a, [vCursor]
    cp c
    ld a, 3
    jr z, .cursor
    xor a
.cursor:
    ld [hl], a
    pop hl
    inc hl
    inc hl
    inc c
    ld a, c
    cp 8
    jr nz, .next
    ret

Input:
    ld a, $20               ; d-pad
    ldh [$FF00], a
    ldh a, [$FF00]
    ldh a, [$FF00]
    ldh a, [$FF00]
    cpl
    and $0F
    swap a
    ld b, a
    ld a, $10               ; buttons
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
    ld a, [vCursor]
    bit 4, c                ; right
    jr z, .noRight
    inc a
.noRight:
    bit 5, c                ; left
    jr z, .noLeft
    dec a
.noLeft:
    and 7
    ld [vCursor], a
    bit 0, c                ; A
    ret z
    ld [vReqSlot], a
    ld hl, vReqCount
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

Tile:                       ; 8 rows of e (low plane), d (high plane)
    ld b, 8
.row:
    ld a, e
    ld [hl+], a
    ld a, d
    ld [hl+], a
    dec b
    jr nz, .row
    ret

Palette:
    dw $7ECA, $4210, $03FF, $001F
ENDL
