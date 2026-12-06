; =====================================================================
;  TETRIS for Atari XL/XE (6502, MADS assembler)
;
;  - Title screen and menu (start, level, EASY/ADVANCED/EXPERT, help, demo).
;  - Select DEMO or leave the menu idle for about 15 seconds to start a demo.
;    The AI simulates an average player. Any mapped joystick or keyboard input,
;    or START/SELECT/OPTION, ends the demo and returns to the menu.
;  - Playfield: Graphics 0 (ANTIC mode 2) with a custom 26-row display list.
;    The 10x24 well has thin walls and solid blocks. The right panel shows
;    NEXT, LEVEL, SCORE, LINES, ROWS and TIME; control hints are on the left.
;    PMG tints the text (COL_* constants below). See HANDOFF.md.
;  - Each level sets the fall speed and a line target (ROWS x/y). ADVANCED
;    and EXPERT load a brick pattern at the start of each level (PatternLo/Hi).
;    EXPERT also hides NEXT. EASY starts with an empty well and shows NEXT.
;  - Sound effects: movement, rotation, drop, line clear, fanfare and game over.
;
;  Controls: joystick/arrows move, FIRE/up/Z rotate, down is soft drop,
;            SPACE is hard drop, ESC leaves the game, and P or START toggles pause.
;            S toggles sound on every screen.
;            In the menu, SELECT changes the level and OPTION changes the skill.
;
;  Build: mads tetris.asm -o:tetris.xex -t:tetris.lab (see make.bat)
; =====================================================================

; ---------------------------------------------------------------------
;  Hardware / OS
; ---------------------------------------------------------------------
DMACTL   = $D400
DLISTL   = $D402
DLISTH   = $D403
CHBASE   = $D409
WSYNC    = $D40A
NMIEN    = $D40E
VDSLST   = $0200
VVBLKI   = $0222
NOCLIK   = $02DB           ; XL/XE OS key-click disable flag
XITVBV   = $E462

TRIG0    = $D010
HPOSP0   = $D000
SIZEP0   = $D008
PMBASE   = $D407
COLPM0   = $D012           ; $D012-$D015 COLPM0-3, $D016-$D019 COLPF0-3
COLPF0   = $D016
COLPF1   = $D017
COLPF2   = $D018
COLPF3   = $D019
COLBK    = $D01A
PRIOR    = $D01B
GRACTL   = $D01D
CONSOL   = $D01F

PORTA    = $D300
AUDF1    = $D200
AUDC1    = $D201
AUDCTL   = $D208
KBCODE   = $D209
RANDOM   = $D20A
SKSTAT   = $D20F
SKCTL    = $D20F

; ---------------------------------------------------------------------
;  Color settings. PMG tints each strip: its background uses the player's
;  hue at luminance 0; lit text pixels use that hue with COL_TEXT luminance.
; ---------------------------------------------------------------------
COL_HINT   = $B0           ; left control-hint strip (player 0)
COL_PANEL  = $20           ; right status panel (player 1)
; Piece colors: player 2 draws the active piece, player 3 draws NEXT (see design/design4.asm).
; I cyan, O yellow, T purple, S green, Z red, J blue, L orange (Tetris Guideline).
; Active and NEXT cells are blank in video RAM. PMG supplies both hue and luminance for saturated colors.
COL_TEXT   = $0C           ; luminance of text and settled blocks (COLPF1)
COL_BG     = $00           ; screen background (COLPF2, COLBK)

; ---------------------------------------------------------------------
;  Screen memory
; ---------------------------------------------------------------------
GAMESCR    = $6000         ; 26 x 40 game screen (mode 2), also used by HELP
GROWS      = 26
PMAREA     = $5000         ; PMG single-line: P0 $5400, P1 $5500, P2 $5600, P3 $5700

MENUSCR    = $6A00
MENU_TITLE = MENUSCR       ; mode 7 (20 B)
MENU_SUB   = MENUSCR+$20   ; mode 6 (20 B)
MENU_IT0   = MENUSCR+$40   ; mode 6 menu entries
MENU_IT1   = MENUSCR+$60
MENU_IT2   = MENUSCR+$80
MENU_IT3   = MENUSCR+$A0
MENU_IT4   = MENUSCR+$C0
MENU_H0    = MENUSCR+$100  ; mode 2 (40 bytes) hint text
MENU_H1    = MENUSCR+$128
MENU_H2    = MENUSCR+$150
MENU_H3    = MENUSCR+$178
MENU_CR    = MENUSCR+$1A0

; Game screen layout in character columns and rows (from design/design3.asm)
WELL_COL   = 15            ; first well column; the walls occupy columns 14 and 25
WALL_L     = 14
WALL_R     = 25
FLOOR_ROW  = 24            ; floor below cell rows 0..23
NEXT_COL   = 31            ; 6x6 NEXT frame, columns 31..36 and rows 1..6; interior 32..35 and 2..5
NEXT_ROW   = 1
PAN_COL    = 30            ; panel column for labels and values
HINT_COL   = 2             ; hints: action in column 2, control in column 3
MSG_ROW    = 25            ; message row
MSG_ADDR   = GAMESCR+MSG_ROW*40

; Graphics characters (internal screen codes)
G_SOLID    = $80           ; solid block (inverse space) for a settled cell
G_TL       = $51
G_TR       = $45
G_BL       = $5A
G_BR       = $43
G_HLINE    = $52
G_VLINE    = $7C

; ---------------------------------------------------------------------
;  Game constants
; ---------------------------------------------------------------------
BW        = 10             ; well width
BH        = 24             ; well height in rows
BOARD_SIZE = BW*BH
        ert BOARD_SIZE > 255
        ert BW <> 10        ; RowOff10 and the layout assume a 10x24 well
        ert BH <> 24
EMPTY     = 8              ; empty cell
ACTIVE    = $10            ; Comp flag for an active cell: draw a blank character and let player 2 supply the color
WHITE     = 7              ; marker for the hidden phase of a flashing line (draw as blank)
SK_EASY   = 0
SK_ADV    = 1
SK_EXP    = 2

MAXLEVEL  = 20
MAXSEL    = 15             ; highest selectable menu level (MAXLEVEL in developer mode)
KEY_S     = $3E            ; global sound toggle
KEY_N     = $23            ; developer shortcut: next level
KEY_G     = $3D            ; developer shortcut: game over

IN_LEFT   = $01
IN_RIGHT  = $02
IN_DOWN   = $04
IN_UP     = $08
IN_FIRE   = $10
IN_HARD   = $20
IN_ESC    = $40
IN_PAUSE  = $80
CS_START  = $01
CS_SELECT = $02
CS_OPTION = $04

DAS_DELAY = 12             ; frames before horizontal movement starts repeating
DAS_RATE  = 4              ; frames between horizontal repeats
SOFT_RATE = 2              ; soft drop: one cell every two frames
IDLE_LO   = <750           ; about 15 seconds of inactivity before the demo starts (PAL, 50 Hz)
IDLE_HI   = >750
AI_DELAY  = 6              ; base interval between AI moves in frames
AI_THINK  = 14             ; delay after the search completes

ST_SPAWN  = 0
ST_FALL   = 1
ST_CLEAR  = 2
ST_PLAN   = 3              ; demo: evaluate at most one AI candidate per step

MSG_NORMAL = 0
MSG_DEMO   = 1
MSG_PAUSED = 2
MSG_LEVEL  = 3
MSG_OVER   = 4
MSG_OVER_DEMO = 5           ; message cache key only

; Sound effect IDs
SFX_MOVE   = 0
SFX_ROT    = 1
SFX_DROP   = 2
SFX_SOFT   = 3
SFX_LINE   = 4
SFX_TETRIS = 5
SFX_FANF1  = 6
SFX_FANF2  = 7
SFX_OVER   = 8
SFX_MENU   = 9
SFX_SELECT = 10
SFX_PAUSE  = 11
SFX_NOROT  = 12
BEEP_F     = $21           ; level bonus count-up beep (about 930 Hz on PAL): one frame on, two off
BEEP_C     = $A8

; ---------------------------------------------------------------------
;  Zero page
; ---------------------------------------------------------------------
        org $80
ptr       .byte 0,0
ptr2      .byte 0,0
tmp       .byte 0
tmp2      .byte 0
tmp3      .byte 0
tmp4      .byte 0
cellx     .byte 0
celly     .byte 0
FrameCnt  .byte 0
DliMode   .byte 0          ; 0 = title screen (rainbow), 1 = game
DliModeReq .byte 0         ; requested mode; VBI applies it together with the display list
TxtOr     .byte 0          ; OR mask for PutStr (inverse video or mode 6 color)
TestX     .byte 0
TestY     .byte 0
TestRot   .byte 0
SndRead   .byte 0,0        ; private VBI pointer; ptr and ptr2 belong to the main program

; ---------------------------------------------------------------------
;  Macros
; ---------------------------------------------------------------------
.macro PUTS                ; PUTS destination, string
        lda #<(:2)
        sta ptr
        lda #>(:2)
        sta ptr+1
        lda #<(:1)
        sta ptr2
        lda #>(:1)
        sta ptr2+1
        jsr PutStr
.endm

.macro SFX                 ; SFX id
        ldx #:1
        jsr PlaySfx
.endm

; =====================================================================
        org $2000
; ---------------------------------------------------------------------
;  Variables
; ---------------------------------------------------------------------
DlPtr     .byte 0,0
TxBk     .byte 0          ; text colors written on every VBI
TxPf0    .byte 0
TxPf1    .byte 0
TxPf2    .byte 0
TxPf3    .byte 0

InRaw     .byte 0
InNew     .byte 0
InPrev    .byte 0
ConsRaw   .byte 0
ConsNew   .byte 0
ConsPrev  .byte 0
KeyCode   .byte $FF
KeyPrev   .byte $FF
KeyNew    .byte $FF        ; newly pressed key code for one frame; otherwise $FF
DevMode   .byte 0          ; 1 if OPTION was held at startup
LevelMax  .byte MAXSEL
IdleLo    .byte 0
IdleHi    .byte 0

MenuSel   .byte 0
MenuLevel .byte 1
MenuSkill .byte 0          ; SK_EASY / SK_ADV / SK_EXP

Demo      .byte 0
Level     .byte 1
Score     .byte 0,0,0      ; BCD, least significant byte first
Lines     .byte 0,0        ; BCD
State     .byte 0
Paused    .byte 0
AbortFlag .byte 0
GameOverFlag .byte 0
MsgId     .byte 0
NextDirty .byte 0
BoardDirty .byte 1
ValuesDirty .byte 1
LastMsgStamp .byte $FF
LastDemoBlink .byte $FF
PmOn      .byte 0          ; 1 enables PMG coloring on the game screen
PcHpos    .byte 0          ; player 2 (active piece): horizontal position, color and first data row ($FF = hidden)
PcCol     .byte 0
PcPrevRow .byte $FF        ; first row of the P2 data currently on screen, maintained by VBI
PcRow     .byte $FF        ; row where VBI copies PcBuf ($FF = no piece)
PcBuf     :32 .byte 0      ; four rows of eight scanlines prepared by the main program
NxBuf     :32 .byte 0      ; same for NEXT, at fixed rows NEXT_ROW+1..+4
NxHpos    .byte 0          ; player 3 (NEXT): horizontal position and color
NxCol     .byte 0
RowsInLevel .byte 0        ; lines cleared in the current level (binary)
RowsTarget .byte 0         ; line target for this level
TimeFrm   .byte 0          ; frame counter within the current second
TimeSec   .byte 0          ; BCD
TimeMin   .byte 0          ; BCD

CurType   .byte 0
CurRot    .byte 0
CurX      .byte 0
CurY      .byte 0
NextType  .byte 0
GravSpeed .byte 0
GravCnt   .byte 0
DasCnt    .byte 0
SoftCnt   .byte 0
SoftArmed .byte 0
FullCnt   .byte 0
FullRows  .byte 0,0,0,0
FlashCnt  .byte 0
FlashPhase .byte 0
DropCells .byte 0
LinesNow  .byte 0
ScoreRem  .byte 0,0        ; remaining line bonus in units of 10 points (binary, low/high)
ScoreN    .byte 0,0        ; total bonus in units (N)
ScoreAcc  .byte 0,0        ; add N each frame; each accumulated ScoreLen earns one unit
ScoreLen  .byte 0          ; score animation length in frames (24 for lines, 48 for levels)
ScoreBeep .byte 0          ; 1 enables count-up beeps for a level bonus; BeepCnt tracks phase 0..2
BeepCnt   .byte 0
SeqCnt    .byte 0          ; frame counter for the blocking level-complete and game-over sequences
SeqRow    .byte 0

AiRot     .byte 0
AiX       .byte 0
AiHard    .byte 0
AiTimer   .byte 0
AiPhase   .byte 0          ; 0 = rotate/move, 1 = hold down
AiSearchX .byte 0          ; search in progress needs its own coordinates; rendering overwrites Test*
AiSearchRot .byte 0
BestLo    .byte 0
BestHi    .byte 0
BestRot   .byte 0
BestX     .byte 0
EvalLo    .byte 0
EvalHi    .byte 0
ColH      :10 .byte 0
ColFill   :10 .byte 0
FullL     .byte 0
Holes     .byte 0
Agg       .byte 0
Bump      .byte 0
MaxH      .byte 0

CellIdx   .byte 0,0,0,0

SoundMuted .byte 0         ; 0 = sound on, retained across screens and games
SavedNoClik .byte 0        ; restore the user's OS key-click setting when unmuting
SndPtrLo  .byte 0,0,0,0
SndPtrHi  .byte 0,0,0,0
SndCnt    .byte 0,0,0,0

Board     :BOARD_SIZE .byte EMPTY
Comp      :BOARD_SIZE .byte EMPTY
PrevComp  :BOARD_SIZE .byte $FF ; last state drawn

; ---------------------------------------------------------------------
;  Tables
; ---------------------------------------------------------------------
; well row to cell index (y*10)
RowOff10  .byte 0,10,20,30,40,50,60,70,80,90,100,110,120,130,140,150,160,170,180,190,200,210,220,230

; screen row to address (GAMESCR + r*40)
RowPtrLo  .byte <(GAMESCR+0*40),<(GAMESCR+1*40),<(GAMESCR+2*40),<(GAMESCR+3*40),<(GAMESCR+4*40),<(GAMESCR+5*40),<(GAMESCR+6*40),<(GAMESCR+7*40),<(GAMESCR+8*40),<(GAMESCR+9*40),<(GAMESCR+10*40),<(GAMESCR+11*40),<(GAMESCR+12*40),<(GAMESCR+13*40),<(GAMESCR+14*40),<(GAMESCR+15*40),<(GAMESCR+16*40),<(GAMESCR+17*40),<(GAMESCR+18*40),<(GAMESCR+19*40),<(GAMESCR+20*40),<(GAMESCR+21*40),<(GAMESCR+22*40),<(GAMESCR+23*40),<(GAMESCR+24*40),<(GAMESCR+25*40)
RowPtrHi  .byte >(GAMESCR+0*40),>(GAMESCR+1*40),>(GAMESCR+2*40),>(GAMESCR+3*40),>(GAMESCR+4*40),>(GAMESCR+5*40),>(GAMESCR+6*40),>(GAMESCR+7*40),>(GAMESCR+8*40),>(GAMESCR+9*40),>(GAMESCR+10*40),>(GAMESCR+11*40),>(GAMESCR+12*40),>(GAMESCR+13*40),>(GAMESCR+14*40),>(GAMESCR+15*40),>(GAMESCR+16*40),>(GAMESCR+17*40),>(GAMESCR+18*40),>(GAMESCR+19*40),>(GAMESCR+20*40),>(GAMESCR+21*40),>(GAMESCR+22*40),>(GAMESCR+23*40),>(GAMESCR+24*40),>(GAMESCR+25*40)

; shapes: 7 pieces x 4 rotations x 4 cells; each byte holds dy*16 + dx
PieceTab
; I
        .byte $10,$11,$12,$13, $02,$12,$22,$32, $20,$21,$22,$23, $01,$11,$21,$31
; O
        .byte $01,$02,$11,$12, $01,$02,$11,$12, $01,$02,$11,$12, $01,$02,$11,$12
; T
        .byte $10,$11,$12,$01, $01,$11,$21,$12, $10,$11,$12,$21, $01,$11,$21,$10
; S
        .byte $01,$02,$10,$11, $01,$11,$12,$22, $11,$12,$20,$21, $00,$10,$11,$21
; Z
        .byte $00,$01,$11,$12, $02,$11,$12,$21, $10,$11,$21,$22, $01,$10,$11,$20
; J
        .byte $00,$10,$11,$12, $01,$02,$11,$21, $10,$11,$12,$22, $01,$11,$20,$21
; L
        .byte $02,$10,$11,$12, $01,$11,$21,$22, $10,$11,$12,$20, $00,$01,$11,$21

RotCount  .byte 2,1,4,2,2,4,4       ; distinct rotations to search for each piece
PieceCol  .byte $9A,$EE,$48,$B8,$34,$76,$1A   ; I O T S Z J L; blank character cells let PMG provide the full color
CellMask  .byte $C0,$30,$0C,$03     ; double-width player bits for local columns dx = 0..3
KickTab   .byte 0,$FF,1,$FE,2       ; horizontal wall kick offsets

; frames per row of gravity at levels 1..20
SpeedTab  .byte 0,40,36,32,28,24,20,17,14,12,10,8,7,6,5,4,4,3,3,2,2
; target lines for levels 1..20 (sublinear growth)
TargetTab .byte 0,5,7,9,11,12,13,14,15,16,17,18,18,19,19,20,20,20,20,20,20

; Starting patterns (ADVANCED/EXPERT): row count followed by rows from top to bottom.
; Each row has 10 characters; '#' is a brick. No row is full; some are asymmetric.
PatternLo .byte 0,<Pat1,<Pat2,<Pat3,<Pat4,<Pat5,<Pat6,<Pat7,<Pat8,<Pat9,<Pat10,<Pat11,<Pat12
PatternHi .byte 0,>Pat1,>Pat2,>Pat3,>Pat4,>Pat5,>Pat6,>Pat7,>Pat8,>Pat9,>Pat10,>Pat11,>Pat12
Pat1    .byte 1
        dta c'.#......#.'
Pat2    .byte 4
        dta c'#........#'
        dta c'#........#'
        dta c'##......##'
        dta c'###....###'
Pat3    .byte 6
        dta c'....##....'
        dta c'..........'
        dta c'#........#'
        dta c'##......##'
        dta c'###....###'
        dta c'####..####'
Pat4    .byte 6
        dta c'..#....#..'
        dta c'.##....##.'
        dta c'###....###'
        dta c'#.#....#.#'
        dta c'#........#'
        dta c'###.##.###'
Pat5    .byte 7
        dta c'##......##'
        dta c'#........#'
        dta c'#..####..#'
        dta c'#..#..#..#'
        dta c'#..####..#'
        dta c'#........#'
        dta c'####..####'
Pat6    .byte 8
        dta c'.#......#.'
        dta c'.#......#.'
        dta c'.#..##..#.'
        dta c'.#..##..#.'
        dta c'.#......#.'
        dta c'##......##'
        dta c'##.####.##'
        dta c'##.#..#.##'
Pat7    .byte 8
        dta c'###....###'
        dta c'..#....#..'
        dta c'..........'
        dta c'.###..###.'
        dta c'.#......#.'
        dta c'.#......#.'
        dta c'##..##..##'
        dta c'#...##...#'
Pat8    .byte 9
        dta c'#........#'
        dta c'#.##..##.#'
        dta c'#.#....#.#'
        dta c'#........#'
        dta c'#.######.#'
        dta c'#........#'
        dta c'##.#..#.##'
        dta c'#..#..#..#'
        dta c'#.##..##.#'
Pat9    .byte 10
        dta c'....##....'
        dta c'....##....'
        dta c'.#......#.'
        dta c'.##....##.'
        dta c'.##.##.##.'
        dta c'.##....##.'
        dta c'.#......#.'
        dta c'##......##'
        dta c'#.#.##.#.#'
        dta c'#.#....#.#'
Pat10    .byte 11
        dta c'#.#....#.#'
        dta c'###....###'
        dta c'..........'
        dta c'.########.'
        dta c'.#......#.'
        dta c'.#.####.#.'
        dta c'.#......#.'
        dta c'.########.'
        dta c'..........'
        dta c'##.#..#.##'
        dta c'#..#..#..#'
Pat11    .byte 12
        dta c'#........#'
        dta c'##......##'
        dta c'#.#....#.#'
        dta c'#..#..#..#'
        dta c'#...##...#'
        dta c'#..#..#..#'
        dta c'#.#....#.#'
        dta c'##......##'
        dta c'#........#'
        dta c'#.######.#'
        dta c'#........#'
        dta c'###.##.###'
Pat12    .byte 14
        dta c'.#.#..#.#.'
        dta c'.#.#..#.#.'
        dta c'.#.#..#.#.'
        dta c'.###..###.'
        dta c'..........'
        dta c'########..'
        dta c'..........'
        dta c'..########'
        dta c'..........'
        dta c'##.####.##'
        dta c'#..#..#..#'
        dta c'#.##..##.#'
        dta c'#........#'
        dta c'###.##.###'
; filler rows for levels above 12, alternating from the bottom up
FillerA dta c'#.##.###.#'
FillerB dta c'##.#.#.##.'

; line awards for clearing 1..4 lines (final BCD score scales with level)
UnitTab   .byte 0,4,10,30,120       ; points for 1..4 lines divided by 10; multiply by level and award during the flash
FLASH_LEN = 24                      ; line flash duration in frames
BONUS_LEN = 48                      ; level bonus count-up duration in frames

Rainbow   .byte $1A,$1C,$2A,$2C,$3A,$3C,$4A,$4C,$5A,$5C,$6A,$6C,$7A,$7C,$8A,$8C
          .byte $9A,$9C,$AA,$AC,$BA,$BC,$CA,$CC,$DA,$DC,$EA,$EC,$FA,$FC,$0A,$0E

; keys (KBCODE & $3F) to input bits
KeyMapCode .byte $06,$07,$0E,$0F,$21,$1C,$0A,$17,$16,$0C
KeyMapBit  .byte IN_LEFT,IN_RIGHT,IN_UP,IN_DOWN,IN_HARD,IN_ESC,IN_PAUSE,IN_FIRE,IN_UP,IN_FIRE
KEYMAPLEN  = 10

; ---------------------------------------------------------------------
;  Strings (internal screen codes, terminated by $FF)
; ---------------------------------------------------------------------
TxtTitle  dta d'TETRIS',$FF
TxtSub    dta d'ATARI XL/XE EDITION',$FF
TxtPress  dta d'PRESS START OR FIRE',$FF
TxtItem0  dta d'START GAME',$FF
TxtItem1  dta d'LEVEL',$FF
TxtItem2  dta d'SKILL',$FF
TxtItem3  dta d'HELP',$FF
TxtItem4  dta d'DEMO',$FF
TxtSkill0 dta d'EASY    ',$FF
TxtSkill1 dta d'ADVANCED',$FF
TxtSkillAdvHud dta d'ADV.',$FF
TxtSkill2 dta d'EXPERT  ',$FF
TxtArrow  dta d'>',$FF
TxtW0     dta d'CLASSIC TETRIS FOR ATARI XL/XE',$FF
TxtW1     dta d'CLEAR THE ROW TARGET TO FINISH A LEVEL',$FF
TxtW2     dta d'ADVANCED: OBSTACLES  EXPERT: NO NEXT',$FF
TxtW3     dta d'WAIT A WHILE TO WATCH THE DEMO',$FF
TxtH0     dta d'STICK/ARROWS MOVE     FIRE/UP/Z ROTATE',$FF
TxtH1     dta d'DOWN SOFT DROP        SPACE HARD DROP',$FF
TxtH2     dta d'SELECT LEVEL   OPTION SKILL   ESC MENU',$FF
TxtCr     dta d'(C) 2026 BYPS - MADS ASSEMBLER',$FF
TxtNext   dta d'NEXT',$FF
TxtLevel  dta d'LEVEL',$FF
TxtScore  dta d'SCORE',$FF
TxtLines  dta d'LINES',$FF
TxtRows   dta d'ROWS',$FF
TxtTime   dta d'TIME',$FF
TxtHn1a   dta d'MOVE',$FF
TxtHn1b   dta d'STICK',$FF
TxtHn2a   dta d'ROTATE',$FF
TxtHn2b   dta d'FIRE',$FF
TxtHn3a   dta d'DROP',$FF
TxtHn3b   dta d'DOWN',$FF
TxtHn4a   dta d'HARD',$FF
TxtHn4b   dta d'SPACE',$FF
TxtHn5a   dta d'PAUSE',$FF
TxtHn5b   dta d'P',$FF
TxtHn6a   dta d'MENU',$FF
TxtHn6b   dta d'ESC',$FF
TxtHn7a   dta d'SOUND',$FF
TxtHn7b   dta d'S',$FF
TxtDemo   dta d'DEMO',$FF
TxtDev    dta d'DEV',$FF
TxtMsgD   dta d'DEMO PLAY - MOVE STICK OR PRESS A KEY',$FF
TxtMsgP   dta d'PAUSED - PRESS P TO CONTINUE',$FF
TxtMsgL   dta d'LEVEL COMPLETE - GET READY',$FF
TxtMsgO   dta d'GAME OVER - PRESS FIRE OR START',$FF
TxtMsgOD  dta d'GAME OVER',$FF
; HELP screen entries (row, column, text)
HelpTab
        .byte 1,13
        dta d'TETRIS - HELP',$FF
        .byte 3,1
        dta d'SKILL',$FF
        .byte 4,1
        dta d'EASY     EMPTY WELL, NEXT PIECE SHOWN',$FF
        .byte 5,1
        dta d'ADVANCED OBSTACLES IN THE WELL AT THE',$FF
        .byte 6,1
        dta d'         START OF EVERY LEVEL',$FF
        .byte 7,1
        dta d'EXPERT   OBSTACLES AND NO NEXT PIECE',$FF
        .byte 9,1
        dta d'LEVELS',$FF
        .byte 10,1
        dta d'EACH LEVEL HAS A ROW TARGET (ROWS X/Y)',$FF
        .byte 11,1
        dta d'AND A FALLING SPEED. CLEAR THE TARGET',$FF
        .byte 12,1
        dta d'TO ADVANCE. THE GAME ENDS WHEN A NEW',$FF
        .byte 13,1
        dta d'PIECE CANNOT ENTER THE WELL.',$FF
        .byte 15,1
        dta d'CONTROLS',$FF
        .byte 16,1
        dta d'STICK OR ARROWS    MOVE LEFT / RIGHT',$FF
        .byte 17,1
        dta d'FIRE, UP, Z, X     ROTATE',$FF
        .byte 18,1
        dta d'DOWN               SOFT DROP',$FF
        .byte 19,1
        dta d'SPACE              HARD DROP',$FF
        .byte 20,1
        dta d'P OR START         PAUSE',$FF
        .byte 21,1
        dta d'ESC                ABANDON GAME',$FF
        .byte 22,1
        dta d'SELECT / OPTION    LEVEL / SKILL (MENU)',$FF
        .byte 23,1
        dta d'S                  SOUND ON / OFF',$FF
        .byte 24,2
        dta d'ANY KEY = NEXT PAGE     ESC = MENU',$FF
        .byte $FF

; HELP page 2: scoring
HelpTab2
        .byte 1,12
        dta d'TETRIS - SCORING',$FF
        .byte 3,1
        dta d'ROWS CLEARED AT ONCE     POINTS',$FF
        .byte 4,1
        dta d'1 ROW                 40 X LEVEL',$FF
        .byte 5,1
        dta d'2 ROWS               100 X LEVEL',$FF
        .byte 6,1
        dta d'3 ROWS               300 X LEVEL',$FF
        .byte 7,1
        dta d'4 ROWS (TETRIS)     1200 X LEVEL',$FF
        .byte 9,1
        dta d'THE MORE ROWS YOU CLEAR WITH ONE',$FF
        .byte 10,1
        dta d'PIECE, THE MORE EACH ROW IS WORTH.',$FF
        .byte 12,1
        dta d'SOFT DROP (DOWN)       1 PER CELL',$FF
        .byte 13,1
        dta d'HARD DROP (SPACE)      2 PER CELL',$FF
        .byte 14,1
        dta d'LEVEL COMPLETE       1000 X LEVEL',$FF
        .byte 16,1
        dta d'LEVEL',$FF
        .byte 17,1
        dta d'EACH LEVEL FALLS FASTER AND NEEDS',$FF
        .byte 18,1
        dta d'MORE ROWS (SEE ROWS X/Y). A HIGHER',$FF
        .byte 19,1
        dta d'START LEVEL MEANS MORE POINTS.',$FF
        .byte 24,2
        dta d'ANY KEY = BACK TO MENU',$FF
        .byte $FF

; =====================================================================
;  START
; =====================================================================
start
        sei
        lda #0
        sta NMIEN
        sta DMACTL
        sta AUDCTL
        sta SoundMuted
        sta GRACTL
        sta AUDC1
        sta AUDC1+2
        sta AUDC1+4
        sta AUDC1+6
        sta SndPtrHi
        sta SndPtrHi+1
        sta SndPtrHi+2
        sta SndPtrHi+3
        lda #3
        sta SKCTL
        lda #<Dli
        sta VDSLST
        lda #>Dli
        sta VDSLST+1
        lda #<Vbi
        sta VVBLKI
        lda #>Vbi
        sta VVBLKI+1
        jsr InitPMG
        lda CONSOL                  ; OPTION held during startup enables developer mode
        and #CS_OPTION
        bne NoDev
        lda #1
        sta DevMode
        lda #MAXLEVEL
        sta LevelMax
NoDev   jsr SetMenuScreen
        lda #$C0
        sta NMIEN
        cli

MainLoop
        jsr TitleScreen
        bne ML_demo
ML_menu
        jsr MenuScreen
        bne ML_demo
        lda #0
        sta Demo
        jsr RunGame
        jmp ML_menu
ML_demo
        lda #1
        sta Demo
        jsr RunGame
        jmp ML_menu

; =====================================================================
;  TITLE SCREEN
;  returns A=0 to open the menu, A=1 to start the idle demo
; =====================================================================
TitleScreen
        jsr SetMenuScreen
        jsr WaitRelease
        lda #0
        sta TxtOr
        PUTS MENU_H0+5, TxtW0
        PUTS MENU_H1+1, TxtW1
        PUTS MENU_H2+2, TxtW2
        PUTS MENU_H3+5, TxtW3
        PUTS MENU_CR+5, TxtCr
        jsr ResetIdle
TS_loop
        jsr WaitFrame
        jsr ReadInputs
        ; blinking prompt (mode 6, PF0/PF1 color)
        lda FrameCnt
        and #$10
        beq TS_c1
        lda #$40
TS_c1   sta TxtOr
        PUTS MENU_IT1, TxtPress
        jsr IdleTick
        bne TS_demo
        lda InNew
        ora ConsNew
        beq TS_loop
        SFX SFX_SELECT
        lda #0
        rts
TS_demo lda #1
        rts

; =====================================================================
;  MENU
;  returns A=0 to start a game, A=1 to start the demo
; =====================================================================
MenuScreen
        lda #0
        sta MenuSel
MS_restart
        jsr SetMenuScreen
        jsr WaitRelease
        lda #0
        sta TxtOr
        PUTS MENU_H0+1, TxtH0
        PUTS MENU_H1+1, TxtH1
        PUTS MENU_H2+1, TxtH2
        PUTS MENU_CR+5, TxtCr
        jsr ResetIdle
MS_loop
        jsr WaitFrame
        jsr ReadInputs
        jsr DrawMenuItems
        jsr IdleTick
        beq MS_go
        jmp MS_demo
MS_go   lda InNew
        and #IN_UP
        beq MS_1
        dec MenuSel
        bpl MS_snd
        lda #4                      ; wrap from the first entry to the last (DEMO)
        sta MenuSel
MS_snd  SFX SFX_MENU
MS_1    lda InNew
        and #IN_DOWN
        beq MS_2
        inc MenuSel
        lda MenuSel
        cmp #5                      ; five entries: START GAME, LEVEL, SKILL, HELP, DEMO
        bcc MS_snd2
        lda #0
        sta MenuSel
MS_snd2 SFX SFX_MENU
MS_2    lda InNew
        and #IN_LEFT
        beq MS_3
        jsr MenuAdjDown
MS_3    lda InNew
        and #IN_RIGHT
        beq MS_4
        jsr MenuAdjUp
MS_4    lda InNew
        and #IN_FIRE
        beq MS_5
        lda MenuSel
        beq MS_start
        cmp #4
        beq MS_pickdemo
        cmp #3
        bne MS_adj
        SFX SFX_SELECT
        jsr HelpScreen
        jmp MS_restart
MS_pickdemo
        SFX SFX_SELECT              ; selecting DEMO takes the same path as the idle timeout
        jmp MS_demo
MS_adj  jsr MenuAdjUp
MS_5    lda ConsNew
        and #CS_START
        bne MS_start
        lda ConsNew
        and #CS_SELECT
        beq MS_6
        jsr LevelUp
MS_6    lda ConsNew
        and #CS_OPTION
        beq MS_7
        jsr SkillToggle
MS_7    jmp MS_loop
MS_start
        SFX SFX_SELECT
        lda #0
        rts
MS_demo lda #1
        rts

MenuAdjUp
        lda MenuSel
        cmp #1
        beq LevelUp
        cmp #2
        beq SkillToggle
        rts
MenuAdjDown
        lda MenuSel
        cmp #1
        beq LevelDown
        cmp #2
        beq SkillPrev
        rts
LevelUp
        inc MenuLevel
        lda MenuLevel
        cmp LevelMax
        beq LU_ok
        bcc LU_ok
        lda #1
        sta MenuLevel
LU_ok   SFX SFX_MENU
        rts
LevelDown
        dec MenuLevel
        bne LD_ok
        lda LevelMax
        sta MenuLevel
LD_ok   SFX SFX_MENU
        rts
SkillToggle
        inc MenuSkill
        lda MenuSkill
        cmp #3
        bcc ST_ok
        lda #0
        sta MenuSkill
ST_ok   SFX SFX_MENU
        rts
SkillPrev
        dec MenuSkill
        bpl SP_ok
        lda #2
        sta MenuSkill
SP_ok   SFX SFX_MENU
        rts

; point ptr at the skill name selected by MenuSkill
SkillName
        lda MenuSkill
        cmp #SK_ADV
        beq SN_adv
        bcs SN_exp
        lda #<TxtSkill0
        sta ptr
        lda #>TxtSkill0
        sta ptr+1
        rts
SN_adv  lda #<TxtSkill1
        sta ptr
        lda #>TxtSkill1
        sta ptr+1
        rts
SN_exp  lda #<TxtSkill2
        sta ptr
        lda #>TxtSkill2
        sta ptr+1
        rts

; Draw the five menu entries in mode 6; highlight the selection in white with an arrow.
DrawMenuItems
        ldx #0
        jsr MenuItemColor
        jsr ClearMenuItem
        PUTS MENU_IT0+3, TxtItem0
        ldx #1
        jsr MenuItemColor
        jsr ClearMenuItem
        PUTS MENU_IT1+3, TxtItem1
        lda MenuLevel
        ldy #0
        jsr Bin2Dec
        lda tmp2
        ora #$10
        ora TxtOr
        sta MENU_IT1+12
        lda tmp3
        ora #$10
        ora TxtOr
        sta MENU_IT1+13
        ldx #2
        jsr MenuItemColor
        jsr ClearMenuItem
        PUTS MENU_IT2+3, TxtItem2
        jsr SkillName
        lda #<(MENU_IT2+12)
        sta ptr2
        lda #>(MENU_IT2+12)
        sta ptr2+1
        jsr PutStr
        ldx #3
        jsr MenuItemColor
        jsr ClearMenuItem
        PUTS MENU_IT3+3, TxtItem3
        ldx #4
        jsr MenuItemColor
        jsr ClearMenuItem
        PUTS MENU_IT4+3, TxtItem4
        ; blinking arrow beside the selected entry
        lda FrameCnt
        and #$08
        bne DMI_done
        lda MenuSel
        beq DMI_a0
        cmp #1
        beq DMI_a1
        cmp #2
        beq DMI_a2
        cmp #3
        beq DMI_a3
        PUTS MENU_IT4+1, TxtArrow
        rts
DMI_a3  PUTS MENU_IT3+1, TxtArrow
        rts
DMI_a2  PUTS MENU_IT2+1, TxtArrow
        rts
DMI_a0  PUTS MENU_IT0+1, TxtArrow
        rts
DMI_a1  PUTS MENU_IT1+1, TxtArrow
DMI_done
        rts

; X = entry index; TxtOr = $40 (PF1) for the selection, 0 (PF0) otherwise
MenuItemColor
        lda #0
        cpx MenuSel
        bne MIC_s
        lda #$40
MIC_s   sta TxtOr
        rts

; X = entry 0..4; preserves TxtOr
ClearMenuItem
        lda MenuItemLo,x
        sta ptr2
        lda MenuItemHi,x
        sta ptr2+1
        ldy #19
        lda #0
CMI_l   sta (ptr2),y
        dey
        bpl CMI_l
        rts
MenuItemLo .byte <MENU_IT0,<MENU_IT1,<MENU_IT2,<MENU_IT3,<MENU_IT4
MenuItemHi .byte >MENU_IT0,>MENU_IT1,>MENU_IT2,>MENU_IT3,>MENU_IT4

; ---------------------------------------------------------------------
;  Two HELP pages use the game display list with PMG disabled. A mapped input
;  advances the page or returns to the menu; ESC returns immediately.
; ---------------------------------------------------------------------
HelpScreen
        jsr ClearGameScr
        lda #0
        sta TxtOr
        sta PmOn
        lda #COL_BG
        sta TxBk
        sta TxPf2
        lda #COL_TEXT
        sta TxPf1
        lda #<GameDL
        sta DlPtr
        lda #>GameDL
        sta DlPtr+1
        lda #1
        sta DliModeReq
        lda #<HelpTab
        sta ptr
        lda #>HelpTab
        sta ptr+1
        jsr HelpPage
        lda InNew
        and #IN_ESC
        bne HS_x                    ; ESC goes straight to the menu
        jsr ClearGameScr
        lda #<HelpTab2
        sta ptr
        lda #>HelpTab2
        sta ptr+1
        jsr HelpPage
HS_x    jsr WaitRelease
        rts

; draw the page at ptr (row, column, text entries; $FF terminator) and wait for input
HelpPage
HS_line ldy #0
        lda (ptr),y
        cmp #$FF
        beq HS_wait
        tax                         ; row
        iny
        lda (ptr),y
        clc
        adc RowPtrLo,x
        sta ptr2
        lda RowPtrHi,x
        adc #0
        sta ptr2+1
        ; skip the row and column bytes to reach the text
        lda ptr
        clc
        adc #2
        sta ptr
        bcc HS_p
        inc ptr+1
HS_p    jsr PutStr                  ; Y = string length
        tya
        sec                         ; add one for the $FF terminator
        adc ptr
        sta ptr
        bcc HS_line
        inc ptr+1
        jmp HS_line
HS_wait jsr WaitRelease
HS_l    jsr WaitFrame
        jsr ReadInputs
        lda InNew
        ora ConsNew
        beq HS_l
        SFX SFX_SELECT
        rts

; ---------------------------------------------------------------------
;  Set up the title screen (display list, colors, title)
; ---------------------------------------------------------------------
SetMenuScreen
        ; clear the menu screen memory ($6A00-$6BFF)
        ldy #0
        tya
SMS_clr sta MENUSCR,y
        sta MENUSCR+$100,y
        iny
        bne SMS_clr
        lda #0
        sta TxtOr
        PUTS MENU_TITLE+7, TxtTitle
        lda #$C0
        sta TxtOr
        PUTS MENU_SUB, TxtSub
        lda #0
        sta TxtOr
        lda #$92
        sta TxBk
        sta TxPf2
        lda #$CA
        sta TxPf0
        lda #$0E
        sta TxPf1
        lda #$28
        sta TxPf3
        lda #<MenuDL
        sta DlPtr
        lda #>MenuDL
        sta DlPtr+1
        lda #0
        sta DliModeReq
        sta PmOn
        rts

; ---------------------------------------------------------------------
;  Idle timeout. Return A=1 (Z=0) when the demo should start.
; ---------------------------------------------------------------------
ResetIdle
        lda #0
        sta IdleLo
        sta IdleHi
        rts
IdleTick
        lda InRaw
        ora ConsRaw
        bne IT_reset
        inc IdleLo
        bne IT_1
        inc IdleHi
IT_1    lda IdleHi
        cmp #IDLE_HI
        bcc IT_no
        lda IdleLo
        cmp #IDLE_LO
        bcc IT_no
        jsr ResetIdle
        lda #1
        rts
IT_reset
        jsr ResetIdle
IT_no   lda #0
        rts

; =====================================================================
;  GAME
; =====================================================================
RunGame
        jsr InitGame
        jsr SetGameScreen
        jsr WaitRelease
        jsr RenderGame
RG_loop
        jsr FrameStep
        lda AbortFlag
        bne RG_exit
        lda Paused
        bne RG_draw
        jsr StateStep
        lda AbortFlag
        bne RG_exit
        lda GameOverFlag
        bne RG_exit
RG_draw
        jsr RenderGame
        jmp RG_loop
RG_exit
        jsr SilenceAll
        jsr WaitRelease
        rts

InitGame
        lda MenuLevel
        sta Level
        lda #0
        sta Score
        sta Score+1
        sta Score+2
        sta Lines
        sta Lines+1
        sta Paused
        sta AbortFlag
        sta GameOverFlag
        sta MsgId
        sta State
        sta DasCnt
        sta SoftCnt
        sta TimeFrm
        sta TimeSec
        sta TimeMin
        jsr ClearBoard
        jsr StartLevel
        jsr RandomPiece
        sta NextType
        lda #1
        sta NextDirty
        rts

; Set up the level speed, line target and starting pattern.
StartLevel
        lda #1
        sta ValuesDirty
        sta BoardDirty
        ldx Level
        lda SpeedTab,x
        sta GravSpeed
        sta GravCnt
        lda TargetTab,x
        sta RowsTarget
        lda #0
        sta RowsInLevel
        jsr FillPattern
        rts

ClearBoard
        lda #1
        sta BoardDirty
        ldy #BOARD_SIZE-1
        lda #EMPTY
CB_l    sta Board,y
        dey
        cpy #$FF
        bne CB_l
        rts

; random piece type 0..6; reroll once if it matches NextType
RandomPiece
        jsr Rnd7
        cmp NextType
        bne RP_ok
        jsr Rnd7
RP_ok   rts
Rnd7    lda RANDOM
        and #7
        cmp #7
        beq Rnd7
        rts

; starting patterns for ADVANCED and EXPERT only
FillPattern
        lda MenuSkill
        bne FP_go
        rts
FP_go   ; extra filler rows = (Level-1)/12, capped at 6
        lda Level
        sec
        sbc #1
        lsr
        lsr                         ; /4
        sta tmp4
        lda #0
        sta tmp3                    ; extra
FP_div  lda tmp4
        cmp #3
        bcc FP_ex
        sbc #3
        sta tmp4
        inc tmp3
        bne FP_div
FP_ex   lda tmp3
        cmp #7
        bcc FP_ex2
        lda #6
        sta tmp3
FP_ex2  ; pattern index: use Level up to 12, then cycle through 7..12
        lda Level
FP_idx  cmp #13
        bcc FP_iok
        sbc #6
        bne FP_idx
FP_iok  tax
        lda PatternLo,x
        sta ptr
        lda PatternHi,x
        sta ptr+1
        ; place filler rows from the bottom up
        lda #BH
        sta celly                   ; exclusive bottom of the area still available for the pattern
        lda #0
        sta tmp4                    ; extra row counter
FP_fill lda tmp4
        cmp tmp3
        bcs FP_pat
        dec celly
        lda tmp4
        and #1
        bne FP_fb
        lda #<FillerA
        sta ptr2
        lda #>FillerA
        sta ptr2+1
        jmp FP_fput
FP_fb   lda #<FillerB
        sta ptr2
        lda #>FillerB
        sta ptr2+1
FP_fput jsr PatRow
        inc tmp4
        jmp FP_fill
FP_pat  ; pattern rows: N at (ptr),0; row i from the top goes to celly - N + i
        ldy #0
        lda (ptr),y
        sta tmp4                    ; N
        lda celly
        sec
        sbc tmp4
        sta celly                   ; first (top) row of the pattern
        lda ptr
        clc
        adc #1
        sta ptr2
        lda ptr+1
        adc #0
        sta ptr2+1
FP_prow lda tmp4
        beq FP_done
        jsr PatRow
        inc celly
        dec tmp4
        lda ptr2
        clc
        adc #10
        sta ptr2
        bcc FP_prow
        inc ptr2+1
        jmp FP_prow
FP_done rts

; write 10 characters from (ptr2) into well row celly; '#' is a brick
PatRow
        ldx celly
        lda RowOff10,x
        sta tmp2
        ldy #0
PR_l    lda (ptr2),y
        cmp #'#'
        bne PR_e
        lda #1
        bne PR_put
PR_e    lda #EMPTY
PR_put  sty tmp
        ldy tmp2
        sta Board,y
        inc tmp2
        ldy tmp
        iny
        cpy #BW
        bne PR_l
        rts

; ---------------------------------------------------------------------
;  One frame: wait, read inputs, handle demo exit, ESC and pause
; ---------------------------------------------------------------------
FrameStep
        jsr WaitFrame
        jsr ReadInputs
        lda Demo
        beq FS_normal
        lda InRaw
        ora ConsRaw
        beq FS_done
        lda #1
        sta AbortFlag
        rts
FS_normal
        lda InNew
        and #IN_ESC
        beq FS_2
        lda #1
        sta AbortFlag
        rts
FS_2    lda DevMode
        beq FS_2b
        lda KeyNew
        cmp #KEY_N
        beq FS_devN
        cmp #KEY_G
        beq FS_devG
FS_2b   lda GameOverFlag     ; game over accepts confirmation and ESC; skip pause handling
        bne FS_done
        lda InNew
        and #IN_PAUSE
        bne FS_tog
        lda ConsNew
        and #CS_START
        beq FS_done
FS_tog  lda Paused
        eor #1
        sta Paused
        SFX SFX_PAUSE
FS_done ; game time advances while active and stops during pause and game over
        lda Paused
        ora GameOverFlag
        bne FS_t
        inc TimeFrm
        lda TimeFrm
        cmp #50
        bcc FS_t
        lda #0
        sta TimeFrm
        sed
        clc
        lda TimeSec
        adc #1
        sta TimeSec
        cmp #$60
        bcc FS_tc
        lda #0
        sta TimeSec
        lda TimeMin
        clc
        adc #1
        sta TimeMin
FS_tc   cld
        lda #1
        sta ValuesDirty
FS_t    rts
FS_devN ; developer shortcut: advance to the next level
        lda Level
        cmp #MAXLEVEL
        bcs FS_dn1
        inc Level
FS_dn1  jsr ClearBoard
        jsr StartLevel
        lda #ST_SPAWN
        sta State
        SFX SFX_SELECT
        jmp FS_done
FS_devG ; developer shortcut: fill the top two rows to force game over
        lda #1
        sta BoardDirty
        ldy #19
        lda #1
FS_dg   sta Board,y
        dey
        bpl FS_dg
        lda #ST_SPAWN
        sta State
        jmp FS_done

; ---------------------------------------------------------------------
;  Game state machine
; ---------------------------------------------------------------------
StateStep
        lda State
        beq StSpawn
        cmp #ST_FALL
        beq StFall
        cmp #ST_PLAN
        beq StPlan
        jmp StClear

StPlan  jsr AiPlanStep
        bcc SP_wait
        lda #ST_FALL
        sta State
SP_wait rts

; ---- Spawn a new piece ----
StSpawn
        lda NextType
        sta CurType
        jsr RandomPiece
        sta NextType
        lda #1
        sta NextDirty
        sta BoardDirty
        lda #0
        sta CurRot
        sta CurY
        sta DasCnt
        sta SoftCnt
        sta SoftArmed
        lda #3
        sta CurX
        jsr CurToTest
        jsr Fits
        bcs SS_ok
        jmp GameOverSeq
SS_ok   lda GravSpeed
        sta GravCnt
        lda #ST_FALL
        sta State
        lda Demo
        beq SS_done
        jsr AiPlan
        lda #ST_PLAN
        sta State
SS_done rts

; ---- Falling piece ----
StFall
        lda Demo
        beq SF_in
        jsr AiStep
SF_in
        ; --- horizontal movement with auto-repeat ---
        lda InRaw
        and #IN_LEFT|IN_RIGHT
        beq SF_dasreset
        lda InNew
        and #IN_LEFT|IN_RIGHT
        beq SF_held
        lda #0
        sta DasCnt
        jsr MoveByInput
        jmp SF_rot
SF_held inc DasCnt
        lda DasCnt
        cmp #DAS_DELAY
        bcc SF_rot
        lda #DAS_DELAY-DAS_RATE
        sta DasCnt
        jsr MoveByInput
        jmp SF_rot
SF_dasreset
        lda #0
        sta DasCnt
SF_rot
        ; --- rotation ---
        lda InNew
        and #IN_UP|IN_FIRE
        beq SF_hard
        jsr TryRotate
SF_hard
        ; --- hard drop ---
        lda InNew
        and #IN_HARD
        beq SF_soft
        jsr HardDrop
        rts
SF_soft
        ; --- soft drop ---
        lda InRaw
        and #IN_DOWN
        bne SF_softheld
        lda #1
        sta SoftArmed
        lda #0
        sta SoftCnt
        jmp SF_grav
SF_softheld
        lda SoftArmed
        beq SF_grav
        inc SoftCnt
        lda SoftCnt
        cmp #SOFT_RATE
        bcc SF_grav
        lda #0
        sta SoftCnt
        jsr TryDown
        bcc SF_lock
        lda #1
        sta tmp
        lda #0
        sta tmp2
        jsr AddScore
        SFX SFX_SOFT
        lda GravSpeed
        sta GravCnt
        rts
SF_grav
        ; --- gravity ---
        dec GravCnt
        bne SF_done
        lda GravSpeed
        sta GravCnt
        jsr TryDown
        bcs SF_done
SF_lock jsr LockPiece
SF_done rts

; ---- Flash and remove completed lines ----
StClear
        inc FlashCnt
        lda FlashCnt
        lsr
        lsr
        and #1
        cmp FlashPhase
        beq SC_phase
        sta FlashPhase
        lda #1
        sta BoardDirty
SC_phase
        jsr ScoreTick               ; add points during the flash
        lda FlashCnt
        cmp #FLASH_LEN
        bcc SC_done
        jsr ScoreFlush              ; credit any remaining points at once
        jsr RemoveFullRows
        jsr ScoreLines
        jsr FindFull
        lda FullCnt
        beq SC_nomore
        lda #0
        sta FlashCnt
        jsr StartClearScore
        SFX SFX_LINE
        rts
SC_nomore
        lda RowsInLevel
        cmp RowsTarget
        bcc SC_next
        jmp LevelDoneSeq
SC_next lda #ST_SPAWN
        sta State
SC_done rts

; ---------------------------------------------------------------------
;  Piece movement
; ---------------------------------------------------------------------
CurToTest
        lda CurX
        sta TestX
        lda CurY
        sta TestY
        lda CurRot
        sta TestRot
        rts

MoveByInput
        lda InRaw
        and #IN_LEFT
        beq MBI_r
        lda #$FF
        jmp TryMove
MBI_r   lda InRaw
        and #IN_RIGHT
        beq MBI_no
        lda #1
        jmp TryMove
MBI_no  rts

; A = horizontal offset (+1 or -1)
TryMove
        sta tmp
        jsr CurToTest
        lda CurX
        clc
        adc tmp
        sta TestX
        jsr Fits
        bcc TM_fail
        lda TestX
        sta CurX
        lda #1
        sta BoardDirty
        SFX SFX_MOVE
TM_fail rts

; carry set if the piece moved down
TryDown
        jsr CurToTest
        inc TestY
        jsr Fits
        bcc TD_fail
        lda TestY
        sta CurY
        lda #1
        sta BoardDirty
        sec
        rts
TD_fail clc
        rts

TryRotate
        lda CurRot
        clc
        adc #1
        and #3
        sta TestRot
        lda CurY
        sta TestY
        ldx #0
TR_loop lda CurX
        clc
        adc KickTab,x
        sta TestX
        stx tmp4
        jsr Fits
        bcs TR_ok
        ldx tmp4
        inx
        cpx #5
        bne TR_loop
        SFX SFX_NOROT
        rts
TR_ok   lda TestX
        sta CurX
        lda TestRot
        sta CurRot
        lda #1
        sta BoardDirty
        SFX SFX_ROT
        rts

HardDrop
        lda #0
        sta DropCells
HD_l    jsr TryDown
        bcc HD_done
        inc DropCells
        jmp HD_l
HD_done lda DropCells
        asl
        jsr Bin2BcdAdd              ; add two points per cell
        jsr LockPiece
        rts

; add the binary value in A (0..99) to the score
Bin2BcdAdd
        ldy #0
        jsr Bin2Dec                 ; tmp2 = tens, tmp3 = units
        lda tmp2
        asl
        asl
        asl
        asl
        ora tmp3
        sta tmp
        lda #0
        sta tmp2
        jmp AddScore

; ---------------------------------------------------------------------
;  collision test: TestX (signed), TestY, TestRot, CurType; C=1 if the piece fits
; ---------------------------------------------------------------------
PieceIndex
        lda TestRot
        asl
        asl
        sta tmp
        lda CurType
        asl
        asl
        asl
        asl
        ora tmp
        tax
        rts

Fits
        jsr PieceIndex
        lda #4
        sta tmp2
F_loop  lda PieceTab,x
        and #$0F
        clc
        adc TestX
        cmp #BW
        bcs F_fail
        sta cellx
        lda PieceTab,x
        :4 lsr
        clc
        adc TestY
        cmp #BH
        bcs F_fail
        tay
        lda RowOff10,y
        clc
        adc cellx
        tay
        lda Board,y
        cmp #EMPTY
        bne F_fail
        inx
        dec tmp2
        bne F_loop
        sec
        rts
F_fail  clc
        rts

; store the four cell indices for Test* in CellIdx; the placement must be valid
CalcCells
        jsr PieceIndex
        ldy #0
CC_loop lda PieceTab,x
        and #$0F
        clc
        adc TestX
        sta cellx
        lda PieceTab,x
        :4 lsr
        clc
        adc TestY
        sty tmp2
        tay
        lda RowOff10,y
        clc
        adc cellx
        ldy tmp2
        sta CellIdx,y
        inx
        iny
        cpy #4
        bne CC_loop
        rts

; write the value in A to Board at each of the CellIdx positions
PutCells
        sta tmp
        ldx #3
PC_l    ldy CellIdx,x
        lda tmp
        sta Board,y
        dex
        bpl PC_l
        rts

; ---------------------------------------------------------------------
;  Lock the piece into the well
; ---------------------------------------------------------------------
LockPiece
        lda #1
        sta BoardDirty
        jsr CurToTest
        jsr CalcCells
        lda CurType
        jsr PutCells
        jsr FindFull
        lda FullCnt
        beq LP_nolines
        lda #ST_CLEAR
        sta State
        lda #0
        sta FlashCnt
        lda #1
        sta FlashPhase
        jsr StartClearScore
        lda FullCnt
        cmp #4
        beq LP_tetris
        SFX SFX_LINE
        rts
LP_tetris
        SFX SFX_TETRIS
        rts
LP_nolines
        SFX SFX_DROP
        lda #ST_SPAWN
        sta State
        rts

; find full rows and set FullRows and FullCnt
FindFull
        lda #0
        sta FullCnt
        sta celly
FF_row  ldx celly
        ldy RowOff10,x
        lda #0
        sta tmp
        ldx #BW
FF_cell lda Board,y
        cmp #EMPTY
        beq FF_nx
        inc tmp
FF_nx   iny
        dex
        bne FF_cell
        lda tmp
        cmp #BW
        bne FF_next
        ldx FullCnt
        cpx #4
        bcs FF_next                 ; guard: a single piece can complete at most four lines
        lda celly
        sta FullRows,x
        inc FullCnt
FF_next inc celly
        lda celly
        cmp #BH
        bne FF_row
        rts

; remove full rows in ascending order, shifting everything above each row down
RemoveFullRows
        lda #1
        sta BoardDirty
        lda #0
        sta tmp4
RFR_l   lda tmp4
        cmp FullCnt
        bcs RFR_done
        tax
        lda FullRows,x
        sta celly
RFR_shift
        lda celly
        beq RFR_top
        tax
        lda RowOff10,x
        sta tmp2                    ; destination
        dex
        lda RowOff10,x
        sta tmp3                    ; source
        ldx #BW
RFR_cp  ldy tmp3
        lda Board,y
        ldy tmp2
        sta Board,y
        inc tmp2
        inc tmp3
        dex
        bne RFR_cp
        dec celly
        jmp RFR_shift
RFR_top ldy #BW-1
        lda #EMPTY
RFR_clr sta Board,y
        dey
        bpl RFR_clr
        inc tmp4
        jmp RFR_l
RFR_done
        rts

; count the FullCnt lines just cleared; the animation has already awarded their points
ScoreLines
        lda #1
        sta ValuesDirty
        lda FullCnt
        sta LinesNow
        clc
        adc RowsInLevel
        sta RowsInLevel
        ; Lines += FullCnt (BCD)
        sed
        clc
        lda Lines
        adc LinesNow
        sta Lines
        lda Lines+1
        adc #0
        sta Lines+1
        cld
        rts

; ---------------------------------------------------------------------
;  Animate the line bonus over FLASH_LEN frames or the level bonus over BONUS_LEN frames.
;  N is the bonus in binary units of 10 points, up to 2400 units for a four-line clear
;  at level 20.
;  Distribute points without division (Bresenham): add N to ScoreAcc each frame.
;  Award one unit for each ScoreLen accumulated, yielding exactly N after ScoreLen frames.
;  Even a small award is spread evenly: 40 points arrive in four steps six frames apart.
;  For a level bonus, ScoreBeep enables channel 0 directly from ScoreTick: one frame on,
;  two off, like the Ghostbusters count-up. Line awards count up silently.
; ---------------------------------------------------------------------
StartClearScore
        ldx FullCnt
        lda UnitTab,x
        ldy #FLASH_LEN
; A = units per level, Y = duration; ScoreTick distributes N = A * Level units
StartScoreAnim
        sta tmp
        sty ScoreLen
        lda #0
        sta ScoreBeep
        sta BeepCnt
        sta ScoreN
        sta ScoreN+1
        sta ScoreAcc
        sta ScoreAcc+1
        ldx Level
SCS_m   lda ScoreN                  ; add UnitTab to ScoreN once per level
        clc
        adc tmp
        sta ScoreN
        bcc SCS_1
        inc ScoreN+1
SCS_1   dex
        bne SCS_m
        lda ScoreN
        sta ScoreRem
        lda ScoreN+1
        sta ScoreRem+1
        rts

; one animation frame: add N to ScoreAcc, then award ScoreAcc / ScoreLen units
ScoreTick
        lda ScoreRem
        ora ScoreRem+1
        beq ST_none
        lda ScoreAcc
        clc
        adc ScoreN
        sta ScoreAcc
        lda ScoreAcc+1
        adc ScoreN+1
        sta ScoreAcc+1
        ldx #0                      ; X = units to award this frame
ST_d    lda ScoreAcc
        sec
        sbc ScoreLen
        tay
        lda ScoreAcc+1
        sbc #0
        bcc ST_add
        sty ScoreAcc
        sta ScoreAcc+1
        inx
        bne ST_d
ST_add  txa
        beq ST_snd
        cmp #100                    ; AddUnits accepts at most 99 units. A four-line clear at level 20
        bcc ST_one                  ; earns 100 per frame: award 99, then the remainder (AddUnits preserves X).
        lda #99
        jsr AddUnits
        txa
        sec
        sbc #99
ST_one  jsr AddUnits
ST_snd  lda ScoreBeep               ; channel 0 beeps for one frame every third frame
        beq ST_none
        lda SoundMuted
        bne ST_none
        lda ScoreRem
        ora ScoreRem+1
        beq ST_off                  ; count-up complete; silence the channel
        inc BeepCnt
        lda BeepCnt
        cmp #3
        bcc ST_off
        lda #0
        sta BeepCnt
        lda #BEEP_F
        sta AUDF1
        lda #BEEP_C
        sta AUDC1
        rts
ST_off  lda #0
        sta AUDC1
ST_none rts

; subtract A units (<100) from ScoreRem, stopping at zero, and add 10 points per unit
AddUnits
        sta tmp3
        lda ScoreRem+1
        bne AU_1
        lda ScoreRem
        cmp tmp3
        bcs AU_1
        sta tmp3                    ; fewer units remain than requested
AU_1    lda ScoreRem
        sec
        sbc tmp3
        sta ScoreRem
        bcs AU_2
        dec ScoreRem+1
AU_2    lda tmp3
        ldy #0
        jsr Bin2Dec                 ; tmp2 = tens, tmp3 = units
        lda tmp3
        asl
        asl
        asl
        asl
        sta tmp                     ; low BCD byte holds the units digit times ten
        jmp AddScore                ; high BCD byte in tmp2 holds the hundreds

; at the end of the flash, award any remaining points
ScoreFlush
        lda ScoreRem
        ora ScoreRem+1
        beq SF_e
        lda #99
        jsr AddUnits
        jmp ScoreFlush
SF_e    rts

; Score += tmp/tmp2 (BCD 16 bit)
AddScore
        sed
        clc
        lda Score
        adc tmp
        sta Score
        lda Score+1
        adc tmp2
        sta Score+1
        lda Score+2
        adc #0
        sta Score+2
        cld
        lda #1
        sta ValuesDirty
        rts

; ---------------------------------------------------------------------
;  Level complete (line target reached)
; ---------------------------------------------------------------------
LevelDoneSeq
        lda #ST_SPAWN
        sta State
        lda #MSG_LEVEL
        sta MsgId
        SFX SFX_FANF1
        SFX SFX_FANF2
        ; bonus of 1000 x level points = 100 x level units; count up with beeps over BONUS_LEN frames
        lda #100
        ldy #BONUS_LEN
        jsr StartScoreAnim
        lda #1
        sta ScoreBeep
        lda #150
        sta SeqCnt
LDS_l   jsr FrameStep
        lda AbortFlag
        bne LDS_x
        lda Paused
        beq LDS_tick
        lda #0
        sta AUDC1                  ; silence the count-up beep while paused
        jsr RenderGame
        jmp LDS_l
LDS_tick
        jsr ScoreTick
        jsr RenderGame
        dec SeqCnt
        bne LDS_l
        jsr ScoreFlush
        lda #0
        sta ScoreBeep
        sta AUDC1
        lda Level
        cmp #MAXLEVEL
        bcs LDS_nl
        inc Level
LDS_nl  jsr ClearBoard
        jsr StartLevel
        lda #MSG_NORMAL
        sta MsgId
LDS_x   rts

; ---------------------------------------------------------------------
;  Game over (the new piece cannot spawn)
; ---------------------------------------------------------------------
GameOverSeq
        lda #1
        sta GameOverFlag
        lda #MSG_OVER
        sta MsgId
        SFX SFX_OVER
        ; fill the well from the bottom up
        lda #BH-1
        sta SeqRow
GOS_fill
        lda #1
        sta BoardDirty
        ldx SeqRow
        ldy RowOff10,x
        ldx #BW
        lda #1
GOS_c   sta Board,y
        iny
        dex
        bne GOS_c
        jsr FrameStep
        lda AbortFlag
        bne GOS_x
        jsr RenderGame
        jsr FrameStep
        lda AbortFlag
        bne GOS_x
        jsr RenderGame
        dec SeqRow
        bpl GOS_fill
        ; wait for FIRE or START (about three seconds in demo mode)
        lda #150
        sta SeqCnt
GOS_w   jsr FrameStep
        lda AbortFlag
        bne GOS_x
        jsr RenderGame
        lda Demo
        beq GOS_key
        dec SeqCnt
        bne GOS_w
        rts
GOS_key lda InNew
        and #IN_FIRE|IN_HARD|IN_UP
        bne GOS_x
        lda ConsNew
        and #CS_START
        beq GOS_w
GOS_x   rts

; =====================================================================
;  Demo AI: choose a target for the current piece
; =====================================================================
AiPlan
        lda #$FF
        sta BestLo
        sta BestHi
        lda #0
        sta BestRot
        lda #3
        sta BestX
        lda #0
        sta AiSearchRot
        lda #$FE
        sta AiSearchX
        rts

; Evaluate at most one candidate. Restore Board before returning.
; C=1 when the search is complete; C=0 to continue next frame.
AiPlanStep
        lda AiSearchRot
        sta TestRot
        lda AiSearchX
        sta TestX
        lda #0
        sta TestY
        jsr Fits
        bcc AP_nextx
        ; drop the piece straight down
AP_drop inc TestY
        jsr Fits
        bcs AP_drop
        dec TestY
        jsr CalcCells
        lda CurType
        jsr PutCells
        jsr Evaluate
        lda #EMPTY
        jsr PutCells
        ; add noise to approximate an average player
        lda RANDOM
        and #$1F
        clc
        adc EvalLo
        sta EvalLo
        bcc AP_cmp
        inc EvalHi
AP_cmp  lda EvalHi
        cmp BestHi
        bcc AP_better
        bne AP_nextx
        lda EvalLo
        cmp BestLo
        bcs AP_nextx
AP_better
        lda EvalLo
        sta BestLo
        lda EvalHi
        sta BestHi
        lda TestRot
        sta BestRot
        lda TestX
        sta BestX
AP_nextx
        inc AiSearchX
        lda AiSearchX
        cmp #BW
        bne AP_pending
        lda #$FE
        sta AiSearchX
        inc AiSearchRot
        ldx CurType
        lda AiSearchRot
        cmp RotCount,x
        bcc AP_pending
        lda BestRot
        sta AiRot
        lda BestX
        sta AiX
        lda RANDOM
        and #1
        sta AiHard
        lda #AI_THINK
        sta AiTimer
        lda #0
        sta AiPhase
        sec
        rts
AP_pending
        clc
        rts

; evaluate the board into EvalLo/Hi (lower is better)
Evaluate
        ldx #9
EV_i    lda #0
        sta ColH,x
        sta ColFill,x
        dex
        bpl EV_i
        lda #0
        sta FullL
        sta celly
        tay
EV_row  lda #0
        sta tmp
        ldx #0
EV_cell lda Board,y
        cmp #EMPTY
        beq EV_emp
        inc tmp
        inc ColFill,x
        lda ColH,x
        bne EV_emp
        lda #BH
        sec
        sbc celly
        sta ColH,x
EV_emp  iny
        inx
        cpx #BW
        bne EV_cell
        lda tmp
        cmp #BW
        bne EV_nf
        inc FullL
EV_nf   inc celly
        lda celly
        cmp #BH
        bne EV_row
        ; sum the column heights
        lda #0
        sta Agg
        sta Holes
        sta Bump
        sta MaxH
        ldx #0
EV_agg  lda ColH,x
        clc
        adc Agg
        sta Agg
        lda ColH,x
        sec
        sbc ColFill,x
        clc
        adc Holes
        sta Holes
        lda ColH,x
        cmp MaxH
        bcc EV_nm
        sta MaxH
EV_nm   cpx #BW-1
        beq EV_an
        lda ColH,x
        sec
        sbc ColH+1,x
        bcs EV_pos
        eor #$FF
        clc
        adc #1
EV_pos  clc
        adc Bump
        sta Bump
EV_an   inx
        cpx #BW
        bne EV_agg
        ; cleared lines reduce the height
        lda FullL
        beq EV_cost
        asl
        asl
        asl
        adc FullL
        adc FullL                   ; 10*FullL
        sta tmp
        lda Agg
        sec
        sbc tmp
        sta Agg
        lda MaxH
        sec
        sbc FullL
        sta MaxH
EV_cost
        ; cost = 1000 + 3*Agg + 12*Holes + 2*Bump + 6*MaxH - 24*FullL
        lda #<1000
        sta EvalLo
        lda #>1000
        sta EvalHi
        lda Agg
        ldx #3
        jsr AddTimes
        lda Holes
        ldx #12
        jsr AddTimes
        lda Bump
        ldx #2
        jsr AddTimes
        lda MaxH
        ldx #6
        jsr AddTimes
        lda FullL
        asl
        asl
        asl
        sta tmp                     ; 8*FullL
        asl
        clc
        adc tmp                     ; 24*FullL
        sta tmp
        lda EvalLo
        sec
        sbc tmp
        sta EvalLo
        bcs EV_done
        dec EvalHi
EV_done rts

; Eval += A * X
AddTimes
        sta tmp3
AT_l    lda EvalLo
        clc
        adc tmp3
        sta EvalLo
        bcc AT_n
        inc EvalHi
AT_n    dex
        bne AT_l
        rts

; one AI move per frame -> InRaw / InNew
AiStep
        lda #0
        sta InRaw
        sta InNew
        lda AiPhase
        bne AS_hold
        lda AiTimer
        beq AS_act
        dec AiTimer
        rts
AS_act  lda RANDOM
        and #3
        clc
        adc #AI_DELAY
        sta AiTimer
        lda CurRot
        cmp AiRot
        beq AS_x
        lda #IN_UP
        jmp AS_out
AS_x    lda CurX
        clc
        adc #2
        sta tmp
        lda AiX
        clc
        adc #2
        cmp tmp
        beq AS_reach
        bcc AS_left
        lda #IN_RIGHT
        jmp AS_out
AS_left lda #IN_LEFT
        jmp AS_out
AS_reach
        lda AiHard
        beq AS_soft
        lda #IN_HARD
        jmp AS_out
AS_soft lda #1
        sta AiPhase
AS_hold lda #IN_DOWN
        sta InRaw
        rts
AS_out  sta InRaw
        sta InNew
        rts

; =====================================================================
;  DRAWING THE GAME SCREEN
; =====================================================================
SetGameScreen
        jsr ClearGameScr
        lda #1
        sta BoardDirty
        sta ValuesDirty
        lda #$FF
        sta LastMsgStamp
        sta LastDemoBlink
        ldy #BOARD_SIZE-1
        lda #$FF
SGS_p   sta PrevComp,y
        dey
        cpy #$FF
        bne SGS_p
        lda #0
        sta TxtOr
        ; well: walls on rows 0..23, floor on row 24
        ldx #0
SGS_w   lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        lda #G_VLINE
        ldy #WALL_L
        sta (ptr),y
        ldy #WALL_R
        sta (ptr),y
        inx
        cpx #BH
        bne SGS_w
        lda RowPtrLo+FLOOR_ROW
        sta ptr
        lda RowPtrHi+FLOOR_ROW
        sta ptr+1
        ldy #WALL_L
        lda #G_BL
        sta (ptr),y
        iny
        lda #G_HLINE
SGS_f   sta (ptr),y
        iny
        cpy #WALL_R
        bne SGS_f
        lda #G_BR
        sta (ptr),y
        ; NEXT (hidden in EXPERT)
        lda MenuSkill
        cmp #SK_EXP
        beq SGS_nn
        PUTS GAMESCR+0*40+NEXT_COL+1, TxtNext
        jsr NextBox
SGS_nn  ; panel
        PUTS GAMESCR+9*40+PAN_COL, TxtLevel
        PUTS GAMESCR+12*40+PAN_COL, TxtScore
        PUTS GAMESCR+15*40+PAN_COL, TxtLines
        PUTS GAMESCR+18*40+PAN_COL, TxtRows
        PUTS GAMESCR+21*40+PAN_COL, TxtTime
        ; control hints
        PUTS GAMESCR+2*40+HINT_COL, TxtHn1a
        PUTS GAMESCR+3*40+HINT_COL+1, TxtHn1b
        PUTS GAMESCR+5*40+HINT_COL, TxtHn2a
        PUTS GAMESCR+6*40+HINT_COL+1, TxtHn2b
        PUTS GAMESCR+8*40+HINT_COL, TxtHn3a
        PUTS GAMESCR+9*40+HINT_COL+1, TxtHn3b
        PUTS GAMESCR+11*40+HINT_COL, TxtHn4a
        PUTS GAMESCR+12*40+HINT_COL+1, TxtHn4b
        PUTS GAMESCR+14*40+HINT_COL, TxtHn5a
        PUTS GAMESCR+15*40+HINT_COL+1, TxtHn5b
        PUTS GAMESCR+17*40+HINT_COL, TxtHn6a
        PUTS GAMESCR+18*40+HINT_COL+1, TxtHn6b
        PUTS GAMESCR+20*40+HINT_COL, TxtHn7a
        PUTS GAMESCR+21*40+HINT_COL+1, TxtHn7b
        lda DevMode
        beq SGS_nd
        PUTS GAMESCR+24*40+HINT_COL, TxtDev
SGS_nd  jsr SkillName
        lda MenuSkill
        cmp #SK_ADV
        bne SGS_skill
        lda #<TxtSkillAdvHud         ; full name overflows the 8-column P0 strip
        sta ptr
        lda #>TxtSkillAdvHud
        sta ptr+1
SGS_skill
        lda #<(GAMESCR+22*40+HINT_COL)
        sta ptr2
        lda #>(GAMESCR+22*40+HINT_COL)
        sta ptr2+1
        jsr PutStr
        ; colors, display list and PMG
        lda #COL_BG
        sta TxBk
        sta TxPf2
        lda #COL_TEXT
        sta TxPf1
        lda #<GameDL
        sta DlPtr
        lda #>GameDL
        sta DlPtr+1
        ; Hide P2/P3 before enabling PMG. The first RenderGame call follows
        ; WaitRelease; until then the VBI would show the piece and NEXT from the previous game.
        lda #$FF
        sta PcRow                   ; the VBI clears the old P2 rows and sets HPOS to 0
        lda #0
        sta NxHpos
        lda #1
        sta DliModeReq
        sta PmOn
        rts

; 6x6 NEXT frame (rows NEXT_ROW..+5, columns NEXT_COL..+5)
NextBox
        ldx #NEXT_ROW
        lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        ldy #NEXT_COL
        lda #G_TL
        sta (ptr),y
        iny
        lda #G_HLINE
NB_t    sta (ptr),y
        iny
        cpy #NEXT_COL+5
        bne NB_t
        lda #G_TR
        sta (ptr),y
        ldx #NEXT_ROW+1
NB_v    lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        lda #G_VLINE
        ldy #NEXT_COL
        sta (ptr),y
        ldy #NEXT_COL+5
        sta (ptr),y
        inx
        cpx #NEXT_ROW+5
        bne NB_v
        lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        ldy #NEXT_COL
        lda #G_BL
        sta (ptr),y
        iny
        lda #G_HLINE
NB_b    sta (ptr),y
        iny
        cpy #NEXT_COL+5
        bne NB_b
        lda #G_BR
        sta (ptr),y
        rts

ClearGameScr
        lda #<GAMESCR
        sta ptr
        lda #>GAMESCR
        sta ptr+1
        ldx #5                      ; 5 pages = 1280 bytes (>= 1040)
        lda #0
        tay
CGS_l   sta (ptr),y
        iny
        bne CGS_l
        inc ptr+1
        dex
        bne CGS_l
        rts

; PMG masks: P0 rows 1..23 (hints), P1 rows 8..23 (panel), P2/P3 rows 0..24 (well)
; row r starts at scanline 16+8*r (8 blank lines + 8-line VBLANK offset)
InitPMG
        ldy #0
        tya
IP_c    sta PMAREA+$300,y
        sta PMAREA+$400,y
        sta PMAREA+$500,y
        sta PMAREA+$600,y
        sta PMAREA+$700,y
        iny
        bne IP_c
        ldx #16+8*1
IP_0    lda #$FF
        sta PMAREA+$400,x
        inx
        cpx #16+8*24
        bne IP_0
        ldx #16+8*8
IP_1    lda #$FF
        sta PMAREA+$500,x
        inx
        cpx #16+8*24
        bne IP_1
        lda #0
        sta PcHpos
        sta NxHpos
        lda #$FF
        sta PcPrevRow
        sta PcRow
        rts

; ---------------------------------------------------------------------
;  Player 2 shows the active piece, using CurType/CurRot/CurX/CurY.
;  The main code prepares PcBuf (32 scanlines) and PcRow/PcHpos/PcCol. Only the VBI
;  copies them to player memory. If the beam catches a partial update, half the piece
;  appears gray (observed in Altirra). Cell row r starts at scanline 16+8*r; dx selects CellMask.
;  Called when BoardDirty is set, after DrawBoard. The piece is visible in ST_FALL and ST_PLAN.
; ---------------------------------------------------------------------
UpdatePiecePM
        ldx #31                     ; clear the buffer
        lda #0
UP_e    sta PcBuf,x
        dex
        bpl UP_e
        lda State
        cmp #ST_FALL
        beq UP_2
        cmp #ST_PLAN
        beq UP_2
        lda #$FF
        sta PcRow
        rts
UP_2    jsr CurToTest
        jsr PieceIndex
        lda #4
        sta tmp4
UP_c    lda PieceTab,x
        :4 lsr
        asl
        asl
        asl
        sta tmp2                    ; first scanline of the cell in the buffer
        lda PieceTab,x
        and #$0F
        stx tmp3
        tax
        lda CellMask,x
        sta tmp
        ldx tmp2
        ldy #8
UP_l    lda PcBuf,x
        ora tmp
        sta PcBuf,x
        inx
        dey
        bne UP_l
        ldx tmp3
        inx
        dec tmp4
        bne UP_c
        lda CurX
        clc
        adc #WELL_COL
        asl
        asl
        clc
        adc #48
        sta PcHpos
        ldx CurType
        lda PieceCol,x
        sta PcCol
        lda CurY
        asl
        asl
        asl
        clc
        adc #16
        sta PcRow                   ; the VBI copies PcBuf here
        rts

RenderGame
        lda BoardDirty
        beq RG_next
        lda #0
        sta BoardDirty
        jsr BuildComp
        jsr DrawBoard
        jsr UpdatePiecePM
RG_next lda NextDirty
        beq RG_n
        lda #0
        sta NextDirty
        jsr DrawNext
RG_n    lda ValuesDirty
        beq RG_msg
        lda #0
        sta ValuesDirty
        jsr DrawValues
RG_msg  jsr DrawMessage
        lda Demo
        beq RG_d
        lda FrameCnt
        and #$10
        cmp LastDemoBlink
        beq RG_d
        sta LastDemoBlink
        jsr BlinkOr
        PUTS GAMESCR+0*40+HINT_COL, TxtDemo
        lda #0
        sta TxtOr
RG_d    rts

; Comp = Board plus the falling piece or flashing rows
BuildComp
        ldy #BOARD_SIZE-1
BC_l    lda Board,y
        sta Comp,y
        dey
        cpy #$FF
        bne BC_l
        lda State
        cmp #ST_FALL
        beq BC_piece
        cmp #ST_PLAN
        bne BC_clear
BC_piece
        jsr CurToTest
        jsr CalcCells
        ldx #3
BC_p    ldy CellIdx,x
        lda CurType
        ora #ACTIVE
        sta Comp,y
        dex
        bpl BC_p
        rts
BC_clear
        cmp #ST_CLEAR
        bne BC_done
        lda FlashPhase
        beq BC_done
        ldx #0
BC_r    cpx FullCnt
        beq BC_done
        stx tmp4
        lda FullRows,x
        tax
        ldy RowOff10,x
        ldx #BW
        lda #WHITE
BC_w    sta Comp,y
        iny
        dex
        bne BC_w
        ldx tmp4
        inx
        jmp BC_r
BC_done rts

; copy changed rows from Comp to the screen: cells use G_SOLID, EMPTY/WHITE use a space
DrawBoard
        lda #0
        sta celly
DB_row  ldx celly
        ldy RowOff10,x
        sty tmp2
        ldx #BW
DB_cmp  lda Comp,y
        cmp PrevComp,y
        bne DB_draw
        iny
        dex
        bne DB_cmp
        jmp DB_next
DB_draw ldx celly
        lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        ldx #0
DB_c    txa
        clc
        adc tmp2
        tay
        lda Comp,y
        sta PrevComp,y
        cmp #EMPTY
        beq DB_e
        cmp #WHITE
        beq DB_e
        and #ACTIVE                 ; leave active cells blank for player 2 to draw
        bne DB_e
        lda #G_SOLID
        bne DB_p
DB_e    lda #0
DB_p    sta tmp3
        txa
        clc
        adc #WELL_COL
        tay
        lda tmp3
        sta (ptr),y
        inx
        cpx #BW
        bne DB_c
DB_next inc celly
        lda celly
        cmp #BH
        bne DB_row
        rts

; draw the next piece at well scale, centered in its spawn rotation inside the 4x4 frame opening
DrawNext
        lda MenuSkill
        cmp #SK_EXP
        bne DN_go
        lda #0
        sta NxHpos
        rts
DN_go   ; clear the opening: rows NEXT_ROW+1..+4, columns NEXT_COL+1..+4
        ldx #NEXT_ROW+1
DN_clr  lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        lda #0
        ldy #NEXT_COL+1
        sta (ptr),y
        iny
        sta (ptr),y
        iny
        sta (ptr),y
        iny
        sta (ptr),y
        inx
        cpx #NEXT_ROW+5
        bne DN_clr
        ; piece bounding box (rotation 0)
        lda NextType
        asl
        asl
        asl
        asl
        tax
        lda #9
        sta tmp                     ; minx
        sta tmp3                    ; miny
        lda #0
        sta tmp2                    ; maxx
        sta tmp4                    ; maxy
        ldy #4
DN_bb   lda PieceTab,x
        and #$0F
        cmp tmp
        bcs DN_b1
        sta tmp
DN_b1   cmp tmp2
        bcc DN_b2
        sta tmp2
DN_b2   lda PieceTab,x
        :4 lsr
        cmp tmp3
        bcs DN_b3
        sta tmp3
DN_b3   cmp tmp4
        bcc DN_b4
        sta tmp4
DN_b4   inx
        dey
        bne DN_bb
        ; column for dx=0: NEXT_COL+1 + (3 - (maxx-minx))/2 - minx
        lda #3
        sec
        sbc tmp2
        clc
        adc tmp
        lsr
        sec
        sbc tmp
        clc
        adc #NEXT_COL+1
        sta cellx
        lda #3
        sec
        sbc tmp4
        clc
        adc tmp3
        lsr
        sec
        sbc tmp3
        clc
        adc #NEXT_ROW+1
        sta celly                   ; row for dy=0
        lda NextType
        asl
        asl
        asl
        asl
        tax
        lda #4
        sta tmp4
DN_cell lda PieceTab,x
        :4 lsr
        clc
        adc celly
        stx tmp2
        tax
        lda RowPtrLo,x
        sta ptr
        lda RowPtrHi,x
        sta ptr+1
        ldx tmp2
        lda PieceTab,x
        and #$0F
        clc
        adc cellx
        tay
        lda #0                      ; leave the cell blank; player 3 supplies the color
        sta (ptr),y
        inx
        dec tmp4
        bne DN_cell
        ; player 3: prepare NxBuf (rows NEXT_ROW+1..+4); the VBI copies it to PMG memory
        ldx #31
        lda #0
DN_pe   sta NxBuf,x
        dex
        bpl DN_pe
        lda NextType
        asl
        asl
        asl
        asl
        tax
        lda #4
        sta tmp4
DN_pc   lda PieceTab,x
        :4 lsr
        clc
        adc celly                   ; screen row
        sec
        sbc #NEXT_ROW+1             ; -> buffer row 0..3
        asl
        asl
        asl
        sta tmp2
        lda PieceTab,x
        and #$0F
        stx tmp3
        tax
        lda CellMask,x
        sta tmp
        ldx tmp2
        ldy #8
DN_pl   lda NxBuf,x
        ora tmp
        sta NxBuf,x
        inx
        dey
        bne DN_pl
        ldx tmp3
        inx
        dec tmp4
        bne DN_pc
        lda cellx                   ; column for dx=0
        asl
        asl
        clc
        adc #48
        sta NxHpos
        ldx NextType
        lda PieceCol,x
        sta NxCol
        rts

; panel values
DrawValues
        ldx #10
        jsr RowPtr2
        ldy #PAN_COL
        lda Level
        jsr PutDec2
        ldx #13
        jsr RowPtr2
        ldy #PAN_COL
        lda Score+2
        jsr PutBcd
        lda Score+1
        jsr PutBcd
        lda Score
        jsr PutBcd
        ldx #16
        jsr RowPtr2
        ldy #PAN_COL
        lda Lines+1
        jsr PutBcd
        lda Lines
        jsr PutBcd
        ldx #19
        jsr RowPtr2
        ldy #PAN_COL
        lda RowsInLevel
        jsr PutDec2
        lda #$0F                    ; '/'
        sta (ptr2),y
        iny
        lda RowsTarget
        jsr PutDec2
        ldx #22
        jsr RowPtr2
        ldy #PAN_COL
        lda TimeMin
        jsr PutBcd
        lda #$1A                    ; ':'
        sta (ptr2),y
        iny
        lda TimeSec
        jsr PutBcd
        rts

; X = row -> ptr2 = row address
RowPtr2
        lda RowPtrLo,x
        sta ptr2
        lda RowPtrHi,x
        sta ptr2+1
        rts

; A = BCD byte, Y = column -> (ptr2),y; advances Y by 2
PutBcd
        pha
        :4 lsr
        ora #$10
        sta (ptr2),y
        iny
        pla
        and #$0F
        ora #$10
        sta (ptr2),y
        iny
        rts

; A = binary value 0..99, Y = column -> (ptr2),y; advances Y by 2
PutDec2
        sty tmp4
        ldy #0
        jsr Bin2Dec
        ldy tmp4
        lda tmp2
        ora #$10
        sta (ptr2),y
        iny
        lda tmp3
        ora #$10
        sta (ptr2),y
        iny
        rts

; A = 0..99 -> tmp2 = tens, tmp3 = units (Y must be 0)
Bin2Dec
B2D_l   cmp #10
        bcc B2D_d
        sbc #10
        iny
        jmp B2D_l
B2D_d   sta tmp3
        sty tmp2
        rts

; message row (MSG_ROW)
DrawMessage
        ; select the message and blink phase; leave unchanged text on screen
        lda Paused
        beq DMC_active
        lda FrameCnt
        and #$20
        ora #MSG_PAUSED
        bne DMC_key
DMC_active
        lda MsgId
        cmp #MSG_LEVEL
        beq DMC_flash
        cmp #MSG_OVER
        beq DMC_over
        lda Demo
        beq DMC_key
        lda #MSG_DEMO
        bne DMC_flash
DMC_over
        lda Demo
        beq DMC_overp
        lda #MSG_OVER_DEMO
        bne DMC_key
DMC_overp
        lda #MSG_OVER
        bne DMC_key
DMC_flash
        sta tmp
        lda FrameCnt
        and #$10
        ora tmp
DMC_key cmp LastMsgStamp
        bne DMC_draw
        rts
DMC_draw
        sta LastMsgStamp
        ldy #39
        lda #0
DM_c    sta MSG_ADDR,y
        dey
        bpl DM_c
        lda #0
        sta TxtOr
        lda Paused
        bne DM_paused
        lda MsgId
        cmp #MSG_LEVEL
        beq DM_level
        cmp #MSG_OVER
        beq DM_over
        lda Demo
        beq DM_done
        jsr BlinkOr
        PUTS MSG_ADDR+1, TxtMsgD
DM_done rts
DM_paused
        jsr BlinkSlow               ; PAUSE blinks more slowly than DEMO
        PUTS MSG_ADDR+6, TxtMsgP
        rts
DM_level
        jsr BlinkOr
        PUTS MSG_ADDR+7, TxtMsgL
        rts
DM_over lda Demo
        bne DM_overd
        PUTS MSG_ADDR+4, TxtMsgO
        rts
DM_overd
        PUTS MSG_ADDR+15, TxtMsgOD
        rts

BlinkOr lda FrameCnt
        and #$10                    ; 16 frames inverse / 16 normal
        bne BO_1
BO_0    sta TxtOr
        rts
BO_1    lda #$80
        bne BO_0
BlinkSlow
        lda FrameCnt
        and #$20                    ; 32 frames inverse / 32 normal
        bne BO_1
        beq BO_0

; =====================================================================
;  Input
; =====================================================================
ReadInputs
        ldy #0
        lda PORTA
        sta tmp
        lsr tmp
        bcs RI_1
        ldy #IN_UP
RI_1    lsr tmp
        bcs RI_2
        tya
        ora #IN_DOWN
        tay
RI_2    lsr tmp
        bcs RI_3
        tya
        ora #IN_LEFT
        tay
RI_3    lsr tmp
        bcs RI_4
        tya
        ora #IN_RIGHT
        tay
RI_4    lda TRIG0
        bne RI_5
        tya
        ora #IN_FIRE
        tay
RI_5    lda SKSTAT
        and #4
        bne RI_keyup
        lda KBCODE
        and #$3F
        sta KeyCode
        ldx #KEYMAPLEN-1
RI_kl   cmp KeyMapCode,x
        beq RI_kf
        dex
        bpl RI_kl
        bmi RI_6
RI_kf   tya
        ora KeyMapBit,x
        tay
        jmp RI_6
RI_keyup
        lda #$FF
        sta KeyCode
RI_6    sty InRaw
        lda #$FF
        sta KeyNew
        lda KeyPrev
        cmp #$FF
        bne RI_kp
        lda KeyCode
        sta KeyNew                  ; new keypress (no previous key)
RI_kp   lda KeyCode
        cmp #KEY_S
        bne RI_store
        cmp KeyPrev
        beq RI_store                ; holding S across screens toggles only once
        jsr ToggleSound
        lda #KEY_S
RI_store sta KeyPrev
        lda InPrev
        eor #$FF
        and InRaw
        sta InNew
        lda InRaw
        sta InPrev
        lda CONSOL
        eor #$FF
        and #7
        sta ConsRaw
        lda ConsPrev
        eor #$FF
        and ConsRaw
        sta ConsNew
        lda ConsRaw
        sta ConsPrev
        rts

; wait until all controls are released
WaitRelease
        jsr WaitFrame
        jsr ReadInputs
        lda InRaw
        ora ConsRaw
        bne WaitRelease
        rts

WaitFrame
        lda FrameCnt
WF_l    cmp FrameCnt
        beq WF_l
        rts

; =====================================================================
;  Sound
; =====================================================================
; S is independent of the action bits: it leaves menus, HELP and demos in place.
ToggleSound
        jsr ResetIdle
        lda SoundMuted
        eor #1
        sta SoundMuted
        beq TS_restore
        lda NOCLIK
        sta SavedNoClik
        lda #$FF
        sta NOCLIK
        jmp SilenceAll
TS_restore
        lda SavedNoClik
        sta NOCLIK
        rts

; X = effect ID -> start the effect on its assigned channel
PlaySfx
        lda SoundMuted
        bne PS_quiet
        lda SfxChan,x
        tay
        lda #0
        sta SndPtrHi,y              ; disable the channel first (the VBI uses the high address byte as its active flag)
        sta SndCnt,y
        lda SfxLo,x
        sta SndPtrLo,y
        lda SfxHi,x
        sta SndPtrHi,y
PS_quiet rts

SilenceAll
        ldx #3
        lda #0
SA_l    sta SndPtrHi,x
        sta SndCnt,x
        dex
        bpl SA_l
        sta AUDC1
        sta AUDC1+2
        sta AUDC1+4
        sta AUDC1+6
        rts

; Called from the VBI. Use ONLY SndRead and the stack: the VBI can interrupt the main
; code while it uses ptr/ptr2/tmp*. Corrupting these makes PutStr write out of bounds and crashes the game.
SoundTick
        lda SoundMuted
        bne ST_quiet             ; VBI may interrupt ToggleSound before SilenceAll finishes
        ldx #3
ST_ch   lda SndPtrHi,x
        beq ST_next
        lda SndCnt,x
        beq ST_load
        dec SndCnt,x
        jmp ST_next
ST_load lda SndPtrLo,x
        sta SndRead
        lda SndPtrHi,x
        sta SndRead+1
        ldy #2
        lda (SndRead),y
        beq ST_end
        sta SndCnt,x
        txa
        pha                        ; save the original channel on the VBI stack
        asl
        tax
        ldy #0
        lda (SndRead),y
        sta AUDF1,x
        iny
        lda (SndRead),y
        sta AUDC1,x
        pla
        tax
        lda SndPtrLo,x
        clc
        adc #3
        sta SndPtrLo,x
        bcc ST_next
        inc SndPtrHi,x
        jmp ST_next
ST_end  lda #0
        sta SndPtrHi,x
        txa
        asl
        tay
        lda #0
        sta AUDC1,y
ST_next dex
        bpl ST_ch
ST_quiet rts

; sound effect tables: channel and data address
SfxChan .byte 0,0,1,1,2,2,2,3,2,0,0,1,0
SfxLo   .byte <SdMove,<SdRot,<SdDrop,<SdSoft,<SdLine,<SdTetris,<SdFanf1,<SdFanf2,<SdOver,<SdMenu,<SdSelect,<SdPause,<SdNoRot
SfxHi   .byte >SdMove,>SdRot,>SdDrop,>SdSoft,>SdLine,>SdTetris,>SdFanf1,>SdFanf2,>SdOver,>SdMenu,>SdSelect,>SdPause,>SdNoRot

; data: AUDF, AUDC, duration; a tone lasts duration+1 frames (VBI ticks), duration 0 ends the effect
SdMove   .byte $40,$A4,2, 0,0,0
SdRot    .byte $30,$A6,2, $20,$A6,2, 0,0,0
SdNoRot  .byte $80,$C4,3, 0,0,0
SdDrop   .byte $60,$88,2, $FF,$86,3, $FF,$83,3, 0,0,0
SdSoft   .byte $70,$A2,1, 0,0,0
SdLine   .byte $60,$A8,3, $50,$A8,3, $40,$A8,3, $30,$A8,3, $20,$AA,5, 0,0,0
SdTetris .byte $60,$AA,3, $48,$AA,3, $40,$AA,3, $30,$AA,3, $24,$AA,3, $1E,$AC,4, $18,$AC,8, 0,0,0
SdFanf1  .byte $3C,$A8,8, $2F,$A8,8, $28,$A8,8, $1D,$AA,6, $28,$A6,4, $1D,$AC,24, $1D,$A6,10, $1D,$A3,10, 0,0,0
SdFanf2  .byte $79,$A6,8, $5F,$A6,8, $50,$A6,8, $3C,$A8,6, $50,$A4,4, $3C,$A8,24, $3C,$A4,10, $3C,$A2,10, 0,0,0
SdOver   .byte $28,$A8,10, $2F,$A8,10, $3C,$A8,10, $50,$A8,10, $79,$AA,25, $FF,$88,10, $FF,$85,10, $FF,$82,10, 0,0,0
SdMenu   .byte $28,$A4,1, $20,$A4,1, 0,0,0
SdSelect .byte $20,$A6,3, $10,$A8,5, 0,0,0
SdPause  .byte $40,$A6,3, $60,$A6,3, 0,0,0
; =====================================================================
;  Interrupts
; =====================================================================
Vbi
        cld
        inc FrameCnt
        lda #8
        sta CONSOL
        lda DlPtr
        sta DLISTL
        lda DlPtr+1
        sta DLISTH
        lda DliModeReq
        sta DliMode
        lda #$E0
        sta CHBASE
        lda PmOn
        bne V_pmon
        jmp V_pmoff
V_pmon  lda #$3E                    ; display list and player/missile DMA, single-line resolution
        sta DMACTL
        lda #>PMAREA
        sta PMBASE
        lda #3
        sta GRACTL
        lda #1                      ; players in front of the playfield act as color filters
        sta PRIOR
        lda #COL_HINT
        sta COLPM0
        lda #COL_PANEL
        sta COLPM0+1
        lda PcCol
        sta COLPM0+2
        lda NxCol
        sta COLPM0+3
        lda #48+4*(HINT_COL-1)      ; P0 quad: HINT_COL-1 .. +6
        sta HPOSP0
        lda #48+4*(PAN_COL-1)       ; P1 quad: PAN_COL-1 .. +6
        sta HPOSP0+1
        ; P2: clear old rows and copy PcBuf to PcRow as one update during vertical blank
        ldx PcPrevRow
        cpx #$FF
        beq V_p2n
        lda #0
        ldy #32
V_p2e   sta PMAREA+$600,x
        inx
        dey
        bne V_p2e
V_p2n   ldx PcRow
        stx PcPrevRow
        cpx #$FF
        beq V_p2h
        ldy #0
V_p2c   lda PcBuf,y
        sta PMAREA+$600,x
        inx
        iny
        cpy #32
        bne V_p2c
        lda PcHpos                  ; P2, double width: active piece (4 cells)
        bne V_p2s
V_p2h   lda #0
V_p2s   sta HPOSP0+2
        ; P3: copy NEXT from NxBuf to fixed rows
        ldx #0
V_p3c   lda NxBuf,x
        sta PMAREA+$700+16+8*(NEXT_ROW+1),x
        inx
        cpx #32
        bne V_p3c
        lda NxHpos                  ; P3, double width: piece in NEXT
        sta HPOSP0+3
        lda #3
        sta SIZEP0
        sta SIZEP0+1
        lda #1
        sta SIZEP0+2
        sta SIZEP0+3
        jmp V_col
V_pmoff lda #$22
        sta DMACTL
        lda #0
        sta GRACTL
        sta PRIOR
        sta HPOSP0
        sta HPOSP0+1
        sta HPOSP0+2
        sta HPOSP0+3
V_col   lda TxBk
        sta COLBK
        lda TxPf0
        sta COLPF0
        lda TxPf1
        sta COLPF1
        lda TxPf2
        sta COLPF2
        lda TxPf3
        sta COLPF3
        jsr SoundTick
        jmp XITVBV

Dli
        pha
        txa
        pha
        tya
        pha
        cld
        lda DliMode
        beq Dli_title
        jmp Dli_out                 ; the game screen uses no DLI
Dli_title
        lda FrameCnt
        lsr
        and #31
        tax
        ldy #16
Dli_rb  lda Rainbow,x
        sta WSYNC
        sta COLPF0
        inx
        txa
        and #31
        tax
        dey
        bne Dli_rb
        sta WSYNC
        lda TxPf0
        sta COLPF0
Dli_out
        pla
        tay
        pla
        tax
        pla
        rti

; ---------------------------------------------------------------------
;  Print string (ptr -> $FF-terminated string, ptr2 -> destination), OR each character with TxtOr
; ---------------------------------------------------------------------
PutStr
        ldy #0
PS_l    lda (ptr),y
        cmp #$FF
        beq PS_e
        ora TxtOr
        sta (ptr2),y
        iny
        bne PS_l
PS_e    rts

; =====================================================================
;  Display lists
; =====================================================================
        ert * > PMAREA              ; code and data must fit below PMG memory
        org $7000
GameDL
        .byte $70                   ; 8 blank scanlines at the top
        .byte $42
        dta a(GAMESCR)              ; row 0
        :GROWS-1 .byte $02           ; rows 1..25
        .byte $41
        dta a(GameDL)

        org $7100
MenuDL
        .byte $70,$70,$F0           ; 24 blank scanlines, DLI for the rainbow title
        .byte $47
        dta a(MENU_TITLE)           ; mode 7: TETRIS
        .byte $70
        .byte $46
        dta a(MENU_SUB)             ; mode 6: subtitle
        .byte $70,$70
        .byte $46
        dta a(MENU_IT0)
        .byte $70
        .byte $46
        dta a(MENU_IT1)
        .byte $70
        .byte $46
        dta a(MENU_IT2)
        .byte $70
        .byte $46
        dta a(MENU_IT3)
        .byte $70
        .byte $46
        dta a(MENU_IT4)
        .byte $70
        .byte $42
        dta a(MENU_H0)
        .byte $42
        dta a(MENU_H1)
        .byte $42
        dta a(MENU_H2)
        .byte $42
        dta a(MENU_H3)
        .byte $70
        .byte $42
        dta a(MENU_CR)
        .byte $41
        dta a(MenuDL)

        run start
