; CULEBRA.ASM - Culebrita 8086
; Snake game (Nibbles variant) for the 8086, CGA mode 04h (320x200, 4 colors)
; and PC speaker sound. Based on the techniques of the "8086 Assembly - Pong" series.
;
; Build (DOSBox):  masm culebra;
;                  link culebra;
;                  culebra

; ---------------------------------------------------------------------------
; Constants
; ---------------------------------------------------------------------------
MIN_X           EQU 1           ; playable area in cells (walls are outside it)
MAX_X           EQU 38
MIN_Y           EQU 2
MAX_Y           EQU 23

MAX_LEN         EQU 200         ; max snake length (size of the arrays)
START_LEN       EQU 5
START_X         EQU 12          ; head position when a level starts
START_Y         EQU 12

COLOR_BG        EQU 0           ; CGA colors (meaning depends on the palette)
COLOR_SNAKE     EQU 1           ; palette 1: cyan    / palette 0: green
COLOR_FOOD      EQU 2           ; palette 1: magenta / palette 0: red
COLOR_WALL      EQU 3           ; palette 1: white   / palette 0: yellow
COLOR_GOLD      EQU 3
COLOR_TEXT      EQU 3
COLOR_LOGO      EQU 1           ; background logo (drawn as dots)

DIR_UP          EQU 0           ; numbered so that (dir XOR 1) is the opposite one
DIR_DOWN        EQU 1
DIR_LEFT        EQU 2
DIR_RIGHT       EQU 3

FOODS_PER_LEVEL EQU 5
FOODS_FOR_GOLD  EQU 3           ; golden food shows up after this many normal foods
GOLD_LIFE       EQU 40          ; steps before the golden food disappears
GOLD_WARN       EQU 12          ; under this, it blinks faster
GOLD_POINTS     EQU 5
GOLD_GROWTH     EQU 3
MAX_LEVEL       EQU 5           ; after level 5 the layout and speed stay the same

STACK SEGMENT PARA STACK
    DB 256 DUP (' ')
STACK ENDS

DATA SEGMENT PARA 'DATA'

    TIME_AUX        DB 0        ; last hundredths value read from the clock
    FRAME_COUNT     DB 0        ; ticks since the last snake step
    SPEED           DB 5        ; ticks per step (lower = faster)
    SPEED_TABLE     DB 5,4,3,3,2

    GAME_ACTIVE     DB 1        ; 0 when the snake crashed
    GO_MENU         DB 0        ; 1 when ESC was pressed
    PAUSED          DB 0

    SCORE           DW 0
    BEST            DW 0
    NEW_RECORD      DB 0
    LEVEL           DB 1
    PALETTE         DB 1
    FOODS_IN_LEVEL  DB 0


    ; snake body, index 0 is the head
    SNAKE_X         DB MAX_LEN DUP (0)
    SNAKE_Y         DB MAX_LEN DUP (0)
    SNAKE_LEN       DW START_LEN
    GROW_PENDING    DB 0        ; cells the snake still has to grow
    CUR_DIR         DB DIR_RIGHT    ; direction of the last step
    NEXT_DIR        DB DIR_RIGHT    ; direction requested by the player
    NEW_X           DB 0        ; next head position
    NEW_Y           DB 0

    FOOD_X          DB 0
    FOOD_Y          DB 0

    GOLD_ACTIVE     DB 0
    GOLD_X          DB 0
    GOLD_Y          DB 0
    GOLD_TIMER      DB 0
    GOLD_COUNTER    DB 0        ; normal foods eaten since the last golden one

    SEED            DW 0        ; random number generator state

    ; parameters for DRAW_CELL
    CELL_X          DB 0
    CELL_Y          DB 0
    CELL_COLOR      DB 0
    CELL_PATTERN    DB 0        ; 0 = solid block, 1 = dots (for the background logo)

    ; obstacles: 4 rectangles per level, each one is x1,y1,x2,y2 (in cells)
    ; a rectangle with x1 = 0 is unused (column 0 is the wall)
    OBST_TABLE      DB 0,0,0,0,      0,0,0,0,      0,0,0,0,     0,0,0,0          ; level 1
                    DB 10,7,29,7,    10,17,29,17,  0,0,0,0,     0,0,0,0          ; level 2
                    DB 6,4,6,20,     31,4,31,20,   0,0,0,0,     0,0,0,0          ; level 3
                    DB 5,4,10,6,     28,4,33,6,    5,19,10,21,  28,19,33,21      ; level 4
                    DB 8,6,31,6,     8,18,31,18,   24,9,24,15,  0,0,0,0          ; level 5

    ; background logo, one bit per cell: 25 rows x 40 columns = 5 bytes per row
    ; (bit 7 of the first byte is column 0)
    LOGO_MAP        DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 0
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 1
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 2
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 3
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 4
                    DB 00100010b, 01110001b, 11001000b, 10011100b, 10001000b    ; row 5
                    DB 00100010b, 10001010b, 00101000b, 10100010b, 10001000b    ; row 6
                    DB 00010100b, 10001010b, 00001000b, 10100010b, 01010000b    ; row 7
                    DB 00001000b, 11111010b, 00001111b, 10111110b, 00100000b    ; row 8
                    DB 00001000b, 10001010b, 00001000b, 10100010b, 00100000b    ; row 9
                    DB 00001000b, 10001010b, 00101000b, 10100010b, 00100000b    ; row 10
                    DB 00001000b, 10001001b, 11001000b, 10100010b, 00100000b    ; row 11
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 12
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 13
                    DB 00000000b, 11111011b, 11100111b, 00100010b, 00000000b    ; row 14
                    DB 00000000b, 00100010b, 00001000b, 10100010b, 00000000b    ; row 15
                    DB 00000000b, 00100010b, 00001000b, 00100010b, 00000000b    ; row 16
                    DB 00000000b, 00100011b, 11001000b, 00111110b, 00000000b    ; row 17
                    DB 00000000b, 00100010b, 00001000b, 00100010b, 00000000b    ; row 18
                    DB 00000000b, 00100010b, 00001000b, 10100010b, 00000000b    ; row 19
                    DB 00000000b, 00100011b, 11100111b, 00100010b, 00000000b    ; row 20
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 21
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 22
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 23
                    DB 00000000b, 00000000b, 00000000b, 00000000b, 00000000b    ; row 24

    ; intro tune: frequency (Hz), duration (ms), ends with 0
    INTRO_MELODY    DW 523,90, 659,90, 784,90, 1047,200, 784,90, 1047,350, 0

    NUM_BUFFER      DB 6 DUP ('$')

    TEXT_UNIVERSITY DB 'UNIVERSIDAD','$'
    TEXT_COURSE     DB 'COMPUTER ARCHITECTURE 2026','$'
    TEXT_TITLE      DB 'CULEBRITA 8086','$'
    TEXT_SUBTITLE   DB 'EAT  GROW  SURVIVE','$'
    TEXT_START      DB 'S - START','$'
    TEXT_EXIT       DB 'E - EXIT','$'
    TEXT_HELP       DB 'ARROWS/WASD MOVE  P PAUSE','$'
    TEXT_SCORE      DB 'SCORE:','$'
    TEXT_LEVEL      DB 'LEVEL:','$'
    TEXT_BEST       DB 'BEST: ','$'
    TEXT_PAUSED     DB 'PAUSED','$'
    TEXT_BLANK      DB '      ','$'
    TEXT_LEVEL_BIG  DB 'LEVEL','$'
    TEXT_READY      DB 'GET READY','$'
    TEXT_GAME_OVER  DB 'GAME OVER','$'
    TEXT_RECORD     DB 'NEW RECORD!','$'
    TEXT_RETRY      DB 'R - RETRY','$'
    TEXT_MENU       DB 'E - MENU','$'

DATA ENDS

CODE SEGMENT PARA 'CODE'

MAIN PROC FAR
    ASSUME CS:CODE, DS:DATA, SS:STACK
    PUSH DS                     ; return address for DOS (same as the tutorial)
    SUB AX, AX
    PUSH AX
    MOV AX, DATA                ; point DS to our data segment
    MOV DS, AX
    POP AX
    POP AX

    CALL DRAW_INTRO

SHOW_MENU:
    CALL DRAW_MAIN_MENU         ; AL = 1 start, 0 exit
    CMP AL, 0
    JE QUIT

START_GAME:
    CALL INIT_GAME

GAME_LOOP:
    MOV AH, 2Ch                 ; get system time, DL = hundredths
    INT 21h
    CMP DL, TIME_AUX            ; wait until the clock ticks
    JE GAME_LOOP
    MOV TIME_AUX, DL

    CALL READ_KEYBOARD
    CMP GO_MENU, 1
    JE SHOW_MENU
    CMP PAUSED, 1
    JE GAME_LOOP

    INC FRAME_COUNT             ; the snake only moves every SPEED ticks
    MOV AL, FRAME_COUNT
    CMP AL, SPEED
    JB GAME_LOOP
    MOV FRAME_COUNT, 0

    CALL GAME_STEP
    CMP GAME_ACTIVE, 1
    JE GAME_LOOP

    CALL DRAW_GAME_OVER         ; AL = 1 retry, 0 menu
    CMP AL, 1
    JE START_GAME
    JMP SHOW_MENU

QUIT:
    CALL EXIT_PROGRAM
    RET
MAIN ENDP

; ---------------------------------------------------------------------------
; Game setup
; ---------------------------------------------------------------------------

; Resets everything for a new game and starts level 1.
INIT_GAME PROC NEAR
    MOV SCORE, 0
    MOV LEVEL, 1
    MOV PALETTE, 1
    MOV GAME_ACTIVE, 1
    MOV GO_MENU, 0
    MOV NEW_RECORD, 0

    MOV AH, 2Ch                 ; seed the random generator with the clock
    INT 21h
    MOV SEED, DX

    CALL INIT_LEVEL
    RET
INIT_GAME ENDP

; Shows the level screen, then draws the board and puts the snake at the start.
INIT_LEVEL PROC NEAR
    CALL SHOW_LEVEL_SCREEN

    CALL CLEAR_SCREEN
    CALL DRAW_WALLS
    CALL DRAW_LOGO_BG
    CALL DRAW_OBSTACLES
    CALL RESET_SNAKE

    MOV GROW_PENDING, 0
    MOV GOLD_ACTIVE, 0
    MOV GOLD_COUNTER, 0
    MOV FOODS_IN_LEVEL, 0
    MOV FRAME_COUNT, 0
    MOV PAUSED, 0
    CALL SET_SPEED

    CALL SPAWN_FOOD
    CALL DRAW_HUD
    CALL FLUSH_KEYBOARD
    RET
INIT_LEVEL ENDP

; SPEED = SPEED_TABLE[min(LEVEL, MAX_LEVEL) - 1]
SET_SPEED PROC NEAR
    PUSH AX
    PUSH BX
    MOV AL, LEVEL
    CMP AL, MAX_LEVEL
    JBE SS_INDEX
    MOV AL, MAX_LEVEL
SS_INDEX:
    DEC AL
    MOV BL, AL
    MOV BH, 0
    MOV AL, SPEED_TABLE[BX]
    MOV SPEED, AL
    POP BX
    POP AX
    RET
SET_SPEED ENDP

; Snake of START_LEN cells in a horizontal line, head on the right, going right.
RESET_SNAKE PROC NEAR
    PUSH AX
    PUSH BX
    MOV SNAKE_LEN, START_LEN
    MOV CUR_DIR, DIR_RIGHT
    MOV NEXT_DIR, DIR_RIGHT
    MOV CELL_COLOR, COLOR_SNAKE

    MOV BX, 0
    MOV AL, START_X
RS_LOOP:
    MOV SNAKE_X[BX], AL
    MOV SNAKE_Y[BX], START_Y
    MOV CELL_X, AL
    MOV CELL_Y, START_Y
    CALL DRAW_CELL
    DEC AL                      ; each segment is one cell to the left
    INC BX
    CMP BX, START_LEN
    JB RS_LOOP

    POP BX
    POP AX
    RET
RESET_SNAKE ENDP

; ---------------------------------------------------------------------------
; Game logic
; ---------------------------------------------------------------------------

; One step of the game: move, eat, update golden food, check level up.
GAME_STEP PROC NEAR
    CALL MOVE_SNAKE
    CMP GAME_ACTIVE, 0
    JE GS_DONE

    CALL CHECK_FOOD
    CALL UPDATE_GOLDEN

    CMP FOODS_IN_LEVEL, FOODS_PER_LEVEL
    JB GS_DONE
    CALL LEVEL_UP
GS_DONE:
    RET
GAME_STEP ENDP

; Reads one key (if any) without waiting.
READ_KEYBOARD PROC NEAR
    PUSH AX
    MOV AH, 01h                 ; is there a key in the buffer?
    INT 16h
    JZ RK_DONE
    MOV AH, 00h                 ; read it: AH = scan code, AL = ASCII
    INT 16h
    CALL TO_UPPER

    CMP AL, 1Bh                 ; ESC
    JNE RK_PAUSE
    MOV GO_MENU, 1
    JMP RK_DONE

RK_PAUSE:
    CMP AL, 'P'
    JNE RK_MOVE
    XOR PAUSED, 1
    CALL DRAW_PAUSE_TEXT
    JMP RK_DONE

RK_MOVE:
    CMP PAUSED, 1               ; no turning while paused
    JE RK_DONE
    CMP AH, 48h                 ; up arrow
    JE RK_UP
    CMP AL, 'W'
    JE RK_UP
    CMP AH, 50h                 ; down arrow
    JE RK_DOWN
    CMP AL, 'S'
    JE RK_DOWN
    CMP AH, 4Bh                 ; left arrow
    JE RK_LEFT
    CMP AL, 'A'
    JE RK_LEFT
    CMP AH, 4Dh                 ; right arrow
    JE RK_RIGHT
    CMP AL, 'D'
    JE RK_RIGHT
    JMP RK_DONE

RK_UP:
    MOV AL, DIR_UP
    JMP RK_SET
RK_DOWN:
    MOV AL, DIR_DOWN
    JMP RK_SET
RK_LEFT:
    MOV AL, DIR_LEFT
    JMP RK_SET
RK_RIGHT:
    MOV AL, DIR_RIGHT
RK_SET:
    CALL TRY_DIRECTION
RK_DONE:
    POP AX
    RET
READ_KEYBOARD ENDP

; AL = requested direction. It is ignored if it is the opposite of the
; direction the snake actually moved last (it would turn into its own neck).
TRY_DIRECTION PROC NEAR
    PUSH AX
    MOV AH, AL
    XOR AH, 1                   ; opposite direction
    CMP AH, CUR_DIR
    JE TD_DONE
    MOV NEXT_DIR, AL
TD_DONE:
    POP AX
    RET
TRY_DIRECTION ENDP

; Moves the snake one cell. Only the new head and the old tail are redrawn.
MOVE_SNAKE PROC NEAR
    PUSH AX
    PUSH BX

    MOV AL, NEXT_DIR
    MOV CUR_DIR, AL

    MOV AL, SNAKE_X             ; new head starts at the current head
    MOV NEW_X, AL
    MOV AL, SNAKE_Y
    MOV NEW_Y, AL

    CMP CUR_DIR, DIR_UP
    JNE MS_DOWN
    DEC NEW_Y
    JMP MS_CHECK
MS_DOWN:
    CMP CUR_DIR, DIR_DOWN
    JNE MS_LEFT
    INC NEW_Y
    JMP MS_CHECK
MS_LEFT:
    CMP CUR_DIR, DIR_LEFT
    JNE MS_RIGHT
    DEC NEW_X
    JMP MS_CHECK
MS_RIGHT:
    INC NEW_X

MS_CHECK:
    CALL CHECK_COLLISIONS
    CMP AL, 1
    JNE MS_TAIL

    MOV GAME_ACTIVE, 0          ; crashed: paint the head red and play the sound
    MOV AL, SNAKE_X
    MOV CELL_X, AL
    MOV AL, SNAKE_Y
    MOV CELL_Y, AL
    MOV CELL_COLOR, COLOR_FOOD
    CALL DRAW_CELL
    CALL SOUND_CRASH
    JMP MS_DONE

MS_TAIL:
    CMP GROW_PENDING, 0
    JE MS_ERASE
    CMP SNAKE_LEN, MAX_LEN      ; already at max size, stop growing
    JAE MS_FULL
    DEC GROW_PENDING            ; growing: keep the tail, the body gets longer
    INC SNAKE_LEN
    JMP MS_SHIFT
MS_FULL:
    MOV GROW_PENDING, 0

MS_ERASE:
    MOV BX, SNAKE_LEN           ; erase the last segment
    DEC BX
    MOV AL, SNAKE_X[BX]
    MOV CELL_X, AL
    MOV AL, SNAKE_Y[BX]
    MOV CELL_Y, AL
    CALL DRAW_BG_CELL

MS_SHIFT:
    MOV BX, SNAKE_LEN           ; body[i] = body[i-1], from the tail to the neck
    DEC BX
MS_SHIFT_LOOP:
    CMP BX, 0
    JE MS_HEAD
    MOV AL, SNAKE_X[BX-1]
    MOV SNAKE_X[BX], AL
    MOV AL, SNAKE_Y[BX-1]
    MOV SNAKE_Y[BX], AL
    DEC BX
    JMP MS_SHIFT_LOOP

MS_HEAD:
    MOV AL, NEW_X
    MOV SNAKE_X, AL
    MOV CELL_X, AL
    MOV AL, NEW_Y
    MOV SNAKE_Y, AL
    MOV CELL_Y, AL
    MOV CELL_COLOR, COLOR_SNAKE
    CALL DRAW_CELL

MS_DONE:
    POP BX
    POP AX
    RET
MOVE_SNAKE ENDP

; Checks NEW_X, NEW_Y against walls, obstacles and the snake body.
; Returns AL = 1 if the snake dies there, AL = 0 if it is safe.
CHECK_COLLISIONS PROC NEAR
    PUSH BX
    PUSH CX

    MOV AL, NEW_X               ; outside the playable area = wall
    CMP AL, MIN_X
    JB CC_DEAD
    CMP AL, MAX_X
    JA CC_DEAD
    MOV AL, NEW_Y
    CMP AL, MIN_Y
    JB CC_DEAD
    CMP AL, MAX_Y
    JA CC_DEAD

    MOV AL, NEW_X
    MOV CELL_X, AL
    MOV AL, NEW_Y
    MOV CELL_Y, AL
    CALL CHECK_OBSTACLES
    CMP AL, 1
    JE CC_DEAD

    ; the tail moves away this step unless the snake is growing,
    ; so in that case we don't compare against it
    MOV CX, SNAKE_LEN
    CMP GROW_PENDING, 0
    JNE CC_BODY
    DEC CX
CC_BODY:
    MOV BX, 0
CC_BODY_LOOP:
    CMP BX, CX
    JAE CC_SAFE
    MOV AL, SNAKE_X[BX]
    CMP AL, NEW_X
    JNE CC_BODY_NEXT
    MOV AL, SNAKE_Y[BX]
    CMP AL, NEW_Y
    JE CC_DEAD
CC_BODY_NEXT:
    INC BX
    JMP CC_BODY_LOOP

CC_SAFE:
    MOV AL, 0
    JMP CC_DONE
CC_DEAD:
    MOV AL, 1
CC_DONE:
    POP CX
    POP BX
    RET
CHECK_COLLISIONS ENDP

; SI = address of the 4 obstacle rectangles of the current level.
GET_LEVEL_TABLE PROC NEAR
    PUSH AX
    PUSH CX
    MOV AL, LEVEL
    CMP AL, MAX_LEVEL
    JBE GLT_INDEX
    MOV AL, MAX_LEVEL
GLT_INDEX:
    DEC AL
    MOV AH, 0
    MOV CL, 4
    SHL AX, CL                  ; each level uses 16 bytes (4 rects x 4 bytes)
    MOV SI, OFFSET OBST_TABLE
    ADD SI, AX
    POP CX
    POP AX
    RET
GET_LEVEL_TABLE ENDP

; Is CELL_X, CELL_Y inside an obstacle? Returns AL = 1 yes, AL = 0 no.
CHECK_OBSTACLES PROC NEAR
    PUSH CX
    PUSH SI
    CALL GET_LEVEL_TABLE
    MOV CX, 4
CO_LOOP:
    CMP BYTE PTR [SI], 0        ; unused rectangle
    JE CO_NEXT
    MOV AL, CELL_X              ; x1 <= x <= x2
    CMP AL, [SI]
    JB CO_NEXT
    CMP AL, [SI+2]
    JA CO_NEXT
    MOV AL, CELL_Y              ; y1 <= y <= y2
    CMP AL, [SI+1]
    JB CO_NEXT
    CMP AL, [SI+3]
    JA CO_NEXT
    MOV AL, 1
    JMP CO_DONE
CO_NEXT:
    ADD SI, 4
    LOOP CO_LOOP
    MOV AL, 0
CO_DONE:
    POP SI
    POP CX
    RET
CHECK_OBSTACLES ENDP

; Is CELL_X, CELL_Y free (no snake, obstacle, food or golden food)?
; Returns AL = 1 free, AL = 0 taken.
IS_CELL_FREE PROC NEAR
    PUSH BX

    CALL CHECK_OBSTACLES
    CMP AL, 1
    JE ICF_TAKEN

    MOV BX, 0
ICF_SNAKE:
    CMP BX, SNAKE_LEN
    JAE ICF_FOOD
    MOV AL, SNAKE_X[BX]
    CMP AL, CELL_X
    JNE ICF_NEXT
    MOV AL, SNAKE_Y[BX]
    CMP AL, CELL_Y
    JE ICF_TAKEN
ICF_NEXT:
    INC BX
    JMP ICF_SNAKE

ICF_FOOD:
    MOV AL, FOOD_X
    CMP AL, CELL_X
    JNE ICF_GOLD
    MOV AL, FOOD_Y
    CMP AL, CELL_Y
    JE ICF_TAKEN

ICF_GOLD:
    CMP GOLD_ACTIVE, 0
    JE ICF_FREE
    MOV AL, GOLD_X
    CMP AL, CELL_X
    JNE ICF_FREE
    MOV AL, GOLD_Y
    CMP AL, CELL_Y
    JE ICF_TAKEN

ICF_FREE:
    MOV AL, 1
    JMP ICF_DONE
ICF_TAKEN:
    MOV AL, 0
ICF_DONE:
    POP BX
    RET
IS_CELL_FREE ENDP

; Picks a random free cell and leaves it in CELL_X, CELL_Y.
RANDOM_FREE_CELL PROC NEAR
    PUSH AX
    PUSH BX
RFC_TRY:
    MOV BL, MAX_X - MIN_X + 1   ; column in MIN_X..MAX_X
    CALL RANDOM
    ADD AL, MIN_X
    MOV CELL_X, AL
    MOV BL, MAX_Y - MIN_Y + 1   ; row in MIN_Y..MAX_Y
    CALL RANDOM
    ADD AL, MIN_Y
    MOV CELL_Y, AL
    CALL IS_CELL_FREE
    CMP AL, 1
    JNE RFC_TRY                 ; taken, try another one
    POP BX
    POP AX
    RET
RANDOM_FREE_CELL ENDP

; Puts the normal food in a free random cell.
SPAWN_FOOD PROC NEAR
    PUSH AX
    CALL RANDOM_FREE_CELL
    MOV AL, CELL_X
    MOV FOOD_X, AL
    MOV AL, CELL_Y
    MOV FOOD_Y, AL
    MOV CELL_COLOR, COLOR_FOOD
    CALL DRAW_CELL
    POP AX
    RET
SPAWN_FOOD ENDP

; Puts the golden food in a free random cell and starts its timer.
SPAWN_GOLD PROC NEAR
    PUSH AX
    CALL RANDOM_FREE_CELL
    MOV AL, CELL_X
    MOV GOLD_X, AL
    MOV AL, CELL_Y
    MOV GOLD_Y, AL
    MOV GOLD_TIMER, GOLD_LIFE
    MOV GOLD_ACTIVE, 1
    MOV CELL_COLOR, COLOR_GOLD
    CALL DRAW_CELL
    POP AX
    RET
SPAWN_GOLD ENDP

; Checks if the head is on the food or on the golden food.
CHECK_FOOD PROC NEAR
    PUSH AX

    MOV AL, SNAKE_X
    CMP AL, FOOD_X
    JNE CF_GOLD
    MOV AL, SNAKE_Y
    CMP AL, FOOD_Y
    JNE CF_GOLD

    INC SCORE                   ; normal food: +1 point, grow 1
    INC GROW_PENDING
    INC FOODS_IN_LEVEL
    INC GOLD_COUNTER
    CALL SOUND_EAT
    CALL SPAWN_FOOD
    CALL DRAW_HUD

    CMP GOLD_ACTIVE, 1          ; time for a golden food?
    JE CF_GOLD
    CMP GOLD_COUNTER, FOODS_FOR_GOLD
    JB CF_GOLD
    MOV GOLD_COUNTER, 0
    CALL SPAWN_GOLD

CF_GOLD:
    CMP GOLD_ACTIVE, 0
    JE CF_DONE
    MOV AL, SNAKE_X
    CMP AL, GOLD_X
    JNE CF_DONE
    MOV AL, SNAKE_Y
    CMP AL, GOLD_Y
    JNE CF_DONE

    ADD SCORE, GOLD_POINTS      ; golden food: +5 points, grow 3
    ADD GROW_PENDING, GOLD_GROWTH
    MOV GOLD_ACTIVE, 0
    CALL SOUND_GOLD
    CALL DRAW_HUD

CF_DONE:
    POP AX
    RET
CHECK_FOOD ENDP

; Golden food countdown. It blinks, faster when it is about to disappear.
UPDATE_GOLDEN PROC NEAR
    PUSH AX
    CMP GOLD_ACTIVE, 0
    JE UG_DONE

    MOV AL, GOLD_X
    MOV CELL_X, AL
    MOV AL, GOLD_Y
    MOV CELL_Y, AL

    DEC GOLD_TIMER
    JNZ UG_BLINK
    MOV GOLD_ACTIVE, 0          ; time is up, erase it
    CALL DRAW_BG_CELL
    JMP UG_DONE

UG_BLINK:
    MOV CELL_COLOR, COLOR_GOLD
    MOV AL, GOLD_TIMER
    MOV AH, 2                   ; normally toggle every 2 steps (bit 1)
    CMP AL, GOLD_WARN
    JAE UG_TEST
    MOV AH, 1                   ; near the end toggle every step (bit 0)
UG_TEST:
    TEST AL, AH
    JNZ UG_DRAW
    CALL DRAW_BG_CELL           ; "off" frame of the blink
    JMP UG_DONE
UG_DRAW:
    CALL DRAW_CELL
UG_DONE:
    POP AX
    RET
UPDATE_GOLDEN ENDP

; Next level: faster, other palette, new obstacles. The score is kept.
LEVEL_UP PROC NEAR
    CMP LEVEL, 99
    JAE LU_SKIP
    INC LEVEL
LU_SKIP:
    XOR PALETTE, 1              ; alternate between CGA palettes 0 and 1
    CALL INIT_LEVEL
    RET
LEVEL_UP ENDP

; Linear congruential generator: SEED = SEED * 25173 + 13849.
; Input BL = range. Output AL = random number from 0 to BL-1.
RANDOM PROC NEAR
    PUSH CX
    PUSH DX
    MOV AX, SEED
    MOV CX, 25173
    MUL CX                      ; DX:AX = SEED * 25173 (we keep only AX)
    ADD AX, 13849
    MOV SEED, AX
    MOV AL, AH                  ; the high byte is more random than the low one
    MOV AH, 0
    DIV BL                      ; AH = AL mod BL
    MOV AL, AH
    POP DX
    POP CX
    RET
RANDOM ENDP

; ---------------------------------------------------------------------------
; Drawing
; ---------------------------------------------------------------------------

; Draws an 8x8 block at cell (CELL_X, CELL_Y) with CELL_COLOR.
; Pixel position = cell * 8. Uses INT 10h AH=0Ch (write pixel).
; If CELL_PATTERN = 1 only one pixel out of four is painted (dotted block).
DRAW_CELL PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV AL, CELL_X
    MOV AH, 0
    MOV CL, 3
    SHL AX, CL                  ; x * 8
    MOV SI, AX                  ; SI = first column of the block
    MOV AL, CELL_Y
    MOV AH, 0
    SHL AX, CL                  ; y * 8
    MOV DX, AX                  ; DX = current row

    MOV BX, 8                   ; 8 rows
DC_ROW:
    MOV CX, SI                  ; CX = current column
    PUSH BX
    MOV BX, 8                   ; 8 pixels per row
DC_PIXEL:
    CMP CELL_PATTERN, 0
    JE DC_PUT
    TEST CL, 1                  ; dots: only pixels with even x and even y
    JNZ DC_SKIP
    TEST DL, 1
    JNZ DC_SKIP
DC_PUT:
    PUSH BX
    MOV AH, 0Ch
    MOV AL, CELL_COLOR
    MOV BH, 00h                 ; page 0
    INT 10h
    POP BX
DC_SKIP:
    INC CX
    DEC BX
    JNZ DC_PIXEL
    POP BX
    INC DX
    DEC BX
    JNZ DC_ROW

    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DRAW_CELL ENDP

; Is cell (CELL_X, CELL_Y) part of the background logo? Returns AL = 1 or 0.
; Byte = LOGO_MAP[y * 5 + x / 8], bit = x mod 8 counting from the left.
IS_LOGO_CELL PROC NEAR
    PUSH BX
    PUSH CX
    PUSH SI

    MOV AL, CELL_Y
    MOV BL, 5
    MUL BL                      ; AX = y * 5
    MOV BL, CELL_X
    MOV BH, 0
    MOV CL, 3
    SHR BX, CL                  ; BX = x / 8
    ADD AX, BX
    MOV SI, AX
    MOV AL, LOGO_MAP[SI]

    MOV CL, CELL_X
    AND CL, 7                   ; CL = x mod 8
    SHL AL, CL                  ; move our bit to bit 7
    AND AL, 80h
    JZ ILC_DONE                 ; AL is already 0
    MOV AL, 1
ILC_DONE:
    POP SI
    POP CX
    POP BX
    RET
IS_LOGO_CELL ENDP

; Erases cell (CELL_X, CELL_Y): paints it black and, if it belongs to the
; logo, paints the logo dots again. Used for everything that gets erased.
DRAW_BG_CELL PROC NEAR
    PUSH AX
    MOV CELL_COLOR, COLOR_BG
    CALL DRAW_CELL
    CALL IS_LOGO_CELL
    CMP AL, 1
    JNE DBC_DONE
    MOV CELL_COLOR, COLOR_LOGO
    MOV CELL_PATTERN, 1
    CALL DRAW_CELL
    MOV CELL_PATTERN, 0
DBC_DONE:
    POP AX
    RET
DRAW_BG_CELL ENDP

; Draws the dotted logo on every playable cell that belongs to it.
DRAW_LOGO_BG PROC NEAR
    PUSH AX
    MOV CELL_Y, MIN_Y
DLB_ROW:
    MOV CELL_X, MIN_X
DLB_COL:
    CALL IS_LOGO_CELL
    CMP AL, 1
    JNE DLB_NEXT
    CALL DRAW_BG_CELL
DLB_NEXT:
    INC CELL_X
    CMP CELL_X, MAX_X
    JBE DLB_COL
    INC CELL_Y
    CMP CELL_Y, MAX_Y
    JBE DLB_ROW
    POP AX
    RET
DRAW_LOGO_BG ENDP

; Sets CGA mode 04h (this also clears the screen) and selects the palette.
CLEAR_SCREEN PROC NEAR
    PUSH AX
    PUSH BX
    MOV AH, 00h                 ; video mode 04h: 320x200, 4 colors
    MOV AL, 04h
    INT 10h
    MOV AH, 0Bh                 ; background black, bit 4 = bright colors
    MOV BH, 00h
    MOV BL, 10h
    INT 10h
    MOV AH, 0Bh                 ; palette 0 or 1
    MOV BH, 01h
    MOV BL, PALETTE
    INT 10h
    POP BX
    POP AX
    RET
CLEAR_SCREEN ENDP

; Border: rows 1 and 24, columns 0 and 39.
DRAW_WALLS PROC NEAR
    PUSH AX
    MOV CELL_COLOR, COLOR_WALL

    MOV AL, 0
DW_HORIZONTAL:
    MOV CELL_X, AL
    MOV CELL_Y, MIN_Y - 1
    CALL DRAW_CELL
    MOV CELL_Y, MAX_Y + 1
    CALL DRAW_CELL
    INC AL
    CMP AL, MAX_X + 1
    JBE DW_HORIZONTAL

    MOV AL, MIN_Y
DW_VERTICAL:
    MOV CELL_Y, AL
    MOV CELL_X, MIN_X - 1
    CALL DRAW_CELL
    MOV CELL_X, MAX_X + 1
    CALL DRAW_CELL
    INC AL
    CMP AL, MAX_Y
    JBE DW_VERTICAL

    POP AX
    RET
DRAW_WALLS ENDP

; Fills every rectangle of the current level with wall color.
DRAW_OBSTACLES PROC NEAR
    PUSH AX
    PUSH CX
    PUSH SI
    CALL GET_LEVEL_TABLE
    MOV CELL_COLOR, COLOR_WALL
    MOV CX, 4
DO_RECT:
    CMP BYTE PTR [SI], 0
    JE DO_NEXT
    MOV AL, [SI+1]
    MOV CELL_Y, AL
DO_ROW:
    MOV AL, [SI]
    MOV CELL_X, AL
DO_COL:
    CALL DRAW_CELL
    MOV AL, CELL_X
    CMP AL, [SI+2]
    JAE DO_ROW_END
    INC CELL_X
    JMP DO_COL
DO_ROW_END:
    MOV AL, CELL_Y
    CMP AL, [SI+3]
    JAE DO_NEXT
    INC CELL_Y
    JMP DO_ROW
DO_NEXT:
    ADD SI, 4
    LOOP DO_RECT
    POP SI
    POP CX
    POP AX
    RET
DRAW_OBSTACLES ENDP

; Top row: score on the left, level on the right.
DRAW_HUD PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV BL, COLOR_TEXT
    MOV SI, OFFSET TEXT_SCORE
    MOV DH, 0
    MOV DL, 1
    CALL PRINT_STRING
    MOV AX, SCORE
    MOV CX, 5
    MOV DL, 8
    CALL PRINT_NUMBER

    MOV SI, OFFSET TEXT_LEVEL
    MOV DL, 30
    CALL PRINT_STRING
    MOV AL, LEVEL
    MOV AH, 0
    MOV CX, 2
    MOV DL, 37
    CALL PRINT_NUMBER

    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DRAW_HUD ENDP

; Shows or hides the PAUSED label in the middle of the top row.
DRAW_PAUSE_TEXT PROC NEAR
    PUSH BX
    PUSH DX
    PUSH SI
    MOV SI, OFFSET TEXT_PAUSED
    CMP PAUSED, 1
    JE DPT_PRINT
    MOV SI, OFFSET TEXT_BLANK
DPT_PRINT:
    MOV BL, COLOR_FOOD
    MOV DH, 0
    MOV DL, 17
    CALL PRINT_STRING
    POP SI
    POP DX
    POP BX
    RET
DRAW_PAUSE_TEXT ENDP

; Prints a '$' terminated string.
; SI = string, DH = row, DL = column, BL = color.
PRINT_STRING PROC NEAR
    PUSH AX
    PUSH BX
    PUSH SI
    MOV AH, 02h                 ; set cursor position
    MOV BH, 00h
    INT 10h
PS_LOOP:
    MOV AL, [SI]
    CMP AL, '$'
    JE PS_DONE
    MOV AH, 0Eh                 ; teletype output, BL = color in graphics mode
    MOV BH, 00h
    INT 10h
    INC SI
    JMP PS_LOOP
PS_DONE:
    POP SI
    POP BX
    POP AX
    RET
PRINT_STRING ENDP

; Prints AX as a decimal number with CX digits (leading zeros).
; DH = row, DL = column, BL = color.
PRINT_NUMBER PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV SI, OFFSET NUM_BUFFER
    ADD SI, CX
    MOV BYTE PTR [SI], '$'      ; end of the string after the last digit
    PUSH DX                     ; DIV uses DX, save the position
    PUSH BX
    MOV BX, 10
PN_DIGIT:
    DEC SI                      ; fill the digits from right to left
    MOV DX, 0
    DIV BX                      ; AX = AX / 10, DX = remainder (the digit)
    ADD DL, '0'                 ; digit to ASCII
    MOV [SI], DL
    LOOP PN_DIGIT
    POP BX
    POP DX

    MOV SI, OFFSET NUM_BUFFER
    CALL PRINT_STRING

    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_NUMBER ENDP

; ---------------------------------------------------------------------------
; Screens
; ---------------------------------------------------------------------------

; Intro: the YACHAY TECH logo appears row by row, then a short tune.
DRAW_INTRO PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV PALETTE, 1
    CALL CLEAR_SCREEN

    MOV BL, COLOR_LOGO
    MOV SI, OFFSET TEXT_UNIVERSITY
    MOV DH, 3
    MOV DL, 14
    CALL PRINT_STRING

    MOV CELL_COLOR, COLOR_LOGO  ; same logo table, but solid blocks
    MOV CELL_Y, MIN_Y
DI_ROW:
    MOV CELL_X, MIN_X
DI_COL:
    CALL IS_LOGO_CELL
    CMP AL, 1
    JNE DI_NEXT
    CALL DRAW_CELL
DI_NEXT:
    INC CELL_X
    CMP CELL_X, MAX_X
    JBE DI_COL
    MOV CX, 1                   ; one tick per row: reveal effect
    CALL WAIT_TICKS
    INC CELL_Y
    CMP CELL_Y, MAX_Y
    JBE DI_ROW

    MOV BL, COLOR_TEXT
    MOV SI, OFFSET TEXT_COURSE
    MOV DH, 22
    MOV DL, 7
    CALL PRINT_STRING

    MOV SI, OFFSET INTRO_MELODY
    CALL PLAY_MELODY
    MOV CX, 27                  ; about 1.5 s
    CALL WAIT_TICKS
    CALL FLUSH_KEYBOARD

    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DRAW_INTRO ENDP

; Title screen. Waits for S (start) or E/ESC (exit). Returns AL = 1 or 0.
DRAW_MAIN_MENU PROC NEAR
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV PALETTE, 1
    CALL CLEAR_SCREEN
    CALL DRAW_WALLS

    MOV BL, COLOR_SNAKE
    MOV SI, OFFSET TEXT_TITLE
    MOV DH, 5
    MOV DL, 13
    CALL PRINT_STRING

    MOV CELL_COLOR, COLOR_SNAKE ; a little snake chasing a food
    MOV CELL_Y, 8
    MOV CELL_X, 13
DM_SNAKE:
    CALL DRAW_CELL
    INC CELL_X
    CMP CELL_X, 22
    JBE DM_SNAKE
    MOV CELL_X, 25
    MOV CELL_COLOR, COLOR_FOOD
    CALL DRAW_CELL

    MOV BL, COLOR_TEXT
    MOV SI, OFFSET TEXT_SUBTITLE
    MOV DH, 11
    MOV DL, 11
    CALL PRINT_STRING
    MOV SI, OFFSET TEXT_START
    MOV DH, 14
    MOV DL, 15
    CALL PRINT_STRING
    MOV SI, OFFSET TEXT_EXIT
    MOV DH, 16
    MOV DL, 15
    CALL PRINT_STRING

    CMP BEST, 0                 ; show the best score of this session
    JE DM_HELP
    MOV BL, COLOR_FOOD
    MOV SI, OFFSET TEXT_BEST
    MOV DH, 19
    MOV DL, 14
    CALL PRINT_STRING
    MOV AX, BEST
    MOV CX, 5
    MOV DL, 20
    CALL PRINT_NUMBER

DM_HELP:
    MOV BL, COLOR_SNAKE
    MOV SI, OFFSET TEXT_HELP
    MOV DH, 22
    MOV DL, 7
    CALL PRINT_STRING

    CALL FLUSH_KEYBOARD
DM_WAIT:
    MOV AH, 00h                 ; wait for a key
    INT 16h
    CALL TO_UPPER
    CMP AL, 'S'
    JE DM_START
    CMP AL, 'E'
    JE DM_EXIT
    CMP AL, 1Bh
    JE DM_EXIT
    JMP DM_WAIT

DM_START:
    CALL SOUND_CLICK
    MOV AL, 1
    JMP DM_DONE
DM_EXIT:
    MOV AL, 0
DM_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    RET
DRAW_MAIN_MENU ENDP

; "LEVEL nn / GET READY" for about 1.5 seconds. Plays a jingle after level 1.
SHOW_LEVEL_SCREEN PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    CALL CLEAR_SCREEN
    CALL DRAW_WALLS

    MOV BL, COLOR_SNAKE
    MOV SI, OFFSET TEXT_LEVEL_BIG
    MOV DH, 10
    MOV DL, 16
    CALL PRINT_STRING
    MOV AL, LEVEL
    MOV AH, 0
    MOV CX, 2
    MOV DL, 22
    CALL PRINT_NUMBER

    MOV BL, COLOR_TEXT
    MOV SI, OFFSET TEXT_READY
    MOV DH, 13
    MOV DL, 15
    CALL PRINT_STRING

    CMP LEVEL, 1
    JE SLS_WAIT
    CALL SOUND_LEVEL
SLS_WAIT:
    MOV CX, 27                  ; about 1.5 s (18.2 ticks per second)
    CALL WAIT_TICKS

    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
SHOW_LEVEL_SCREEN ENDP

; Final screen with score, level and best score.
; Waits for R (retry) or E/ESC (menu). Returns AL = 1 retry, 0 menu.
DRAW_GAME_OVER PROC NEAR
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI

    MOV AX, SCORE               ; new best score?
    CMP AX, BEST
    JBE DG_SCREEN
    MOV BEST, AX
    MOV NEW_RECORD, 1

DG_SCREEN:
    CALL CLEAR_SCREEN
    CALL DRAW_WALLS

    MOV BL, COLOR_FOOD
    MOV SI, OFFSET TEXT_GAME_OVER
    MOV DH, 6
    MOV DL, 15
    CALL PRINT_STRING

    MOV BL, COLOR_TEXT
    MOV SI, OFFSET TEXT_SCORE
    MOV DH, 9
    MOV DL, 14
    CALL PRINT_STRING
    MOV AX, SCORE
    MOV CX, 5
    MOV DL, 21
    CALL PRINT_NUMBER

    MOV SI, OFFSET TEXT_LEVEL
    MOV DH, 11
    MOV DL, 14
    CALL PRINT_STRING
    MOV AL, LEVEL
    MOV AH, 0
    MOV CX, 2
    MOV DL, 21
    CALL PRINT_NUMBER

    MOV SI, OFFSET TEXT_BEST
    MOV DH, 13
    MOV DL, 14
    CALL PRINT_STRING
    MOV AX, BEST
    MOV CX, 5
    MOV DL, 21
    CALL PRINT_NUMBER

    CMP NEW_RECORD, 1
    JNE DG_OPTIONS
    MOV BL, COLOR_SNAKE
    MOV SI, OFFSET TEXT_RECORD
    MOV DH, 15
    MOV DL, 14
    CALL PRINT_STRING
    MOV NEW_RECORD, 0

DG_OPTIONS:
    MOV BL, COLOR_TEXT
    MOV SI, OFFSET TEXT_RETRY
    MOV DH, 18
    MOV DL, 15
    CALL PRINT_STRING
    MOV SI, OFFSET TEXT_MENU
    MOV DH, 20
    MOV DL, 15
    CALL PRINT_STRING

    MOV CX, 18                  ; ignore keys for 1 s so the player
    CALL WAIT_TICKS             ; doesn't skip this screen by accident
    CALL FLUSH_KEYBOARD
DG_WAIT:
    MOV AH, 00h
    INT 16h
    CALL TO_UPPER
    CMP AL, 'R'
    JE DG_RETRY
    CMP AL, 'E'
    JE DG_MENU
    CMP AL, 1Bh
    JE DG_MENU
    JMP DG_WAIT

DG_RETRY:
    CALL SOUND_CLICK
    MOV AL, 1
    JMP DG_DONE
DG_MENU:
    MOV AL, 0
DG_DONE:
    POP SI
    POP DX
    POP CX
    POP BX
    RET
DRAW_GAME_OVER ENDP

; Back to text mode and return to DOS.
EXIT_PROGRAM PROC NEAR
    MOV AH, 00h
    MOV AL, 03h
    INT 10h
    MOV AH, 4Ch
    INT 21h
    RET
EXIT_PROGRAM ENDP

; ---------------------------------------------------------------------------
; Keyboard and time helpers
; ---------------------------------------------------------------------------

; Converts AL from 'a'..'z' to 'A'..'Z'. Other values are not changed.
TO_UPPER PROC NEAR
    CMP AL, 'a'
    JB TU_DONE
    CMP AL, 'z'
    JA TU_DONE
    SUB AL, 20h
TU_DONE:
    RET
TO_UPPER ENDP

; Empties the keyboard buffer.
FLUSH_KEYBOARD PROC NEAR
    PUSH AX
FK_LOOP:
    MOV AH, 01h
    INT 16h
    JZ FK_DONE
    MOV AH, 00h
    INT 16h
    JMP FK_LOOP
FK_DONE:
    POP AX
    RET
FLUSH_KEYBOARD ENDP

; Waits CX clock ticks (same technique as the game loop).
WAIT_TICKS PROC NEAR
    PUSH AX
    PUSH CX
    PUSH DX
WT_LOOP:
    PUSH CX                     ; INT 21h/2Ch overwrites CX
WT_SAME:
    MOV AH, 2Ch
    INT 21h
    CMP DL, TIME_AUX
    JE WT_SAME
    MOV TIME_AUX, DL
    POP CX
    LOOP WT_LOOP
    POP DX
    POP CX
    POP AX
    RET
WAIT_TICKS ENDP

; ---------------------------------------------------------------------------
; Sound (PC speaker through PIT channel 2)
; ---------------------------------------------------------------------------

; BX = frequency in Hz, CX = duration in milliseconds.
PLAY_TONE PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV AL, 0B6h                ; PIT channel 2, low+high byte, square wave
    OUT 43h, AL
    MOV DX, 0012h               ; DX:AX = 1193180 (PIT input frequency)
    MOV AX, 34DCh
    DIV BX                      ; AX = divisor for the frequency we want
    OUT 42h, AL                 ; low byte first
    MOV AL, AH
    OUT 42h, AL                 ; then high byte

    IN AL, 61h                  ; speaker on: bits 0 and 1 of port 61h
    OR AL, 03h
    OUT 61h, AL

    MOV AX, CX                  ; wait CX ms: INT 15h/86h takes CX:DX microseconds
    MOV BX, 1000
    MUL BX
    MOV CX, DX
    MOV DX, AX
    MOV AH, 86h
    INT 15h

    IN AL, 61h                  ; speaker off
    AND AL, 0FCh
    OUT 61h, AL

    POP DX
    POP CX
    POP BX
    POP AX
    RET
PLAY_TONE ENDP

; Plays a list of notes. SI = table of words: frequency, duration, ... , 0
PLAY_MELODY PROC NEAR
    PUSH BX
    PUSH CX
    PUSH SI
PM_NOTE:
    MOV BX, [SI]                ; frequency, 0 = end of the tune
    CMP BX, 0
    JE PM_DONE
    MOV CX, [SI+2]              ; duration
    CALL PLAY_TONE
    ADD SI, 4                   ; next pair (2 words = 4 bytes)
    JMP PM_NOTE
PM_DONE:
    POP SI
    POP CX
    POP BX
    RET
PLAY_MELODY ENDP

SOUND_EAT PROC NEAR
    PUSH BX
    PUSH CX
    MOV BX, 880
    MOV CX, 40
    CALL PLAY_TONE
    POP CX
    POP BX
    RET
SOUND_EAT ENDP

SOUND_GOLD PROC NEAR             ; two rising tones
    PUSH BX
    PUSH CX
    MOV BX, 660
    MOV CX, 50
    CALL PLAY_TONE
    MOV BX, 1320
    MOV CX, 80
    CALL PLAY_TONE
    POP CX
    POP BX
    RET
SOUND_GOLD ENDP

SOUND_LEVEL PROC NEAR            ; C - E - G
    PUSH BX
    PUSH CX
    MOV BX, 523
    MOV CX, 120
    CALL PLAY_TONE
    MOV BX, 659
    MOV CX, 120
    CALL PLAY_TONE
    MOV BX, 784
    MOV CX, 220
    CALL PLAY_TONE
    POP CX
    POP BX
    RET
SOUND_LEVEL ENDP

SOUND_CRASH PROC NEAR            ; falling low tones
    PUSH BX
    PUSH CX
    MOV BX, 220
    MOV CX, 120
    CALL PLAY_TONE
    MOV BX, 165
    MOV CX, 150
    CALL PLAY_TONE
    MOV BX, 110
    MOV CX, 300
    CALL PLAY_TONE
    POP CX
    POP BX
    RET
SOUND_CRASH ENDP

SOUND_CLICK PROC NEAR
    PUSH BX
    PUSH CX
    MOV BX, 1000
    MOV CX, 30
    CALL PLAY_TONE
    POP CX
    POP BX
    RET
SOUND_CLICK ENDP

CODE ENDS
END MAIN
