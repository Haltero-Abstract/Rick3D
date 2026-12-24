;=====================================================================
; PREBUILD.S - THE SCREENS OF THE LEVEL KEPT IN A CACHE
;   (included by RICK3D.S at the end of the code ; settings PRE_* in PARAMS.S)
;
; The screens are on a grid : columns of 32 tiles (check_window), rows every
; PRE_STEP lines (pre_snap : the row chosen keeps Rick inside). Each grid
; screen with something else than rock is an entry (pre_ents). Its scenery
; (+ front faces, without the canisters) and, for the screens with
; breakable plates ('B'), the same screen without its plates, are built
; into buffers of a cache (one Malloc block, as big as the free memory
; allows) :
;   - at the loading : the start screen and its neighbours (progress bar),
;     or all of them (PRE_FULL = 1) ;
;   - then during the game, by the background task of BGBUILD.S : first
;     the screens around Rick (the way he goes first), the screen without
;     its plates of the current screen, then the others by distance ;
;   - cache full : the screen farthest from Rick is dropped (never the
;     current one or its neighbours).
; A screen change (also the glide with the scrolling, G) copies the screen
; from the cache ; not built yet : built at once (pause).
;=====================================================================

                rsreset                         ; --- a screen of the grid
PE_BUF          rs.l    1               ; its scenery in the cache (0 : not)
PE_VAR          rs.l    1               ; the same without its plates (0 : not)
PE_MAP          rs.l    1               ; its tiles (32 x 24) when built
PE_TX           rs.w    1
PE_TY           rs.w    1
PE_COL          rs.w    1               ; column, row of the grid
PE_ROW          rs.w    1
PE_HASB         rs.w    1               ; 1 : plates ('B')
PE_DIRTY        rs.w    1               ; (not used any more : 0)
PE_SIZE         rs.b    0

;---------------------------------------------------------------------
; pre_free : the block is given back (new level, quit)
pre_free:
                movem.l d0-d2/a0-a2,-(sp)
                clr.w   pre_on
                clr.l   pre_bentp
                cmp.w   #3,bg_cur               ; (build for the cache : none)
                bne.s   .c
                move.w  #-1,bg_cur
.c:             move.l  pre_mem,d0
                beq.s   .x
                clr.l   pre_mem
                move.l  d0,-(sp)                ; Mfree
                move.w  #$49,-(sp)
                trap    #1
                addq.l  #6,sp
.x:             movem.l (sp)+,d0-d2/a0-a2
                rts

; pre_rowty : d1 = row of the grid -> d1 = its first line (ty)
pre_rowty:
                mulu    #PRE_STEP,d1
                cmp.w   pre_tymax,d1
                ble.s   .x
                move.w  pre_tymax,d1
.x:             rts

; pre_count : -> pre_n screens (tx, ty, column, row, plates), pre_nb
pre_count:
                movem.l d0-d7/a0,-(sp)
                clr.w   pre_n
                clr.w   pre_nb
                move.w  lev_h,d7                ; rows of the grid :
                sub.w   #SCR_TH,d7              ;  (lev_h - 24) / STEP + 1,
                bpl.s   .r0                     ;  + 1 if it does not fall
                moveq   #0,d7                   ;  exactly on the last one
.r0:            move.w  d7,pre_tymax            ; (last first line)
                ext.l   d7
                divu    #PRE_STEP,d7
                move.l  d7,d0
                swap    d0
                tst.w   d0
                beq.s   .r1
                addq.w  #1,d7
.r1:            addq.w  #1,d7
                move.w  d7,pre_rows
                move.w  lev_w,d6                ; columns : (lev_w + 31) / 32
                add.w   #SCR_TW-1,d6
                lsr.w   #5,d6
                move.w  d6,pre_cols
                lea     pre_ents,a0
                moveq   #0,d4                   ; column
.c:             moveq   #0,d5                   ; row of the grid
.r:             move.w  d5,d1
                bsr     pre_rowty
                move.w  d4,d0
                lsl.w   #5,d0                   ; tx
                movem.w d0-d1,-(sp)
                bsr     pre_scan                ; d2 : 0 rock only, 1, 2 plates
                movem.w (sp)+,d0-d1
                tst.w   d2
                beq.s   .n
                cmp.w   #PRE_MAX,pre_n
                bhs.s   .n
                move.w  d0,PE_TX(a0)
                move.w  d1,PE_TY(a0)
                move.w  d4,PE_COL(a0)
                move.w  d5,PE_ROW(a0)
                clr.l   PE_BUF(a0)
                clr.l   PE_VAR(a0)
                clr.w   PE_DIRTY(a0)
                clr.w   PE_HASB(a0)
                cmp.w   #2,d2
                bne.s   .nb
                move.w  #1,PE_HASB(a0)
                addq.w  #1,pre_nb
.nb:            lea     PE_SIZE(a0),a0
                addq.w  #1,pre_n
.n:             addq.w  #1,d5
                cmp.w   d7,d5
                blt.s   .r
                addq.w  #1,d4
                cmp.w   d6,d4
                blt.s   .c
                movem.l (sp)+,d0-d7/a0
                rts

; pre_scan : d0/d1 = tx / ty -> d2 = 0 rock only ('#', 'F'), 1 something,
;   2 with plates
pre_scan:
                movem.l d0-d1/d3-d5,-(sp)
                moveq   #0,d5
                move.w  d0,d3
                move.w  d1,d4
                moveq   #SCR_TH-1,d1
.y:             moveq   #SCR_TW-1,d0
.x:             movem.w d0-d1,-(sp)
                add.w   d3,d0
                add.w   d4,d1
                jsr     tile_at
                movem.w (sp)+,d0-d1
                cmp.b   #'#',d2
                beq.s   .n
                cmp.b   #'F',d2
                beq.s   .n
                tst.w   d5
                bne.s   .b
                moveq   #1,d5
.b:             cmp.b   #'B',d2
                bne.s   .n
                moveq   #2,d5
.n:             dbra    d0,.x
                dbra    d1,.y
                move.w  d5,d2
                movem.l (sp)+,d0-d1/d3-d5
                rts

;---------------------------------------------------------------------
; pre_load : (start_level) counts the screens, makes the cache as big as
;   the memory allows, builds the start screen and its neighbours (or all)
pre_load:
                movem.l d0-d7/a0-a6,-(sp)
                bsr     pre_free
                jsr     bg_reset                ; (background build : buffers
                move.l  #bg_noit,bg_noitp       ;  as at the start)
                move.l  #bgnext,bgs_buf
                move.l  #bgnext2,bgs_buf+4
                move.l  #bgnext3,bgs_buf+8
                ifeq    PRE_MODE
                bra     .x
                endif
                bsr     pre_count
                tst.w   pre_n
                beq     .x
                moveq   #0,d7                   ; buffers wanted : all
                move.w  pre_n,d7
                add.w   pre_nb,d7
                move.l  #-1,-(sp)               ; Malloc(-1) : largest block
                move.w  #$48,-(sp)
                trap    #1
                addq.l  #6,sp
                sub.l   #PRE_RESERVE,d0         ; - reserve - tiles of the screens
                moveq   #0,d1
                move.w  pre_n,d1
                mulu    #SCR_TW*SCR_TH,d1
                sub.l   d1,d0
                bmi     .nomem
                divu    #SCRSZ/16,d0            ; buffers that fit (/16 : divu)
                and.l   #$ffff,d0
                lsr.l   #4,d0
                cmp.w   #PRE_MINB,d0            ; (not even the screens around
                blt     .nomem                  ;  Rick : the old way)
                cmp.w   d7,d0
                ble.s   .k
                move.w  d7,d0
.k:             move.w  d0,pre_k                ; d0 = buffers of the cache
                mulu    #SCRSZ/16,d0
                lsl.l   #4,d0
                add.l   d1,d0
                move.l  d0,-(sp)                ; Malloc
                move.w  #$48,-(sp)
                trap    #1
                addq.l  #6,sp
                tst.l   d0
                beq     .nomem
                move.l  d0,pre_mem
                move.l  d0,a1                   ; --- free buffers
                lea     pre_fbuf,a0
                move.w  pre_k,d6
                move.w  d6,pre_nf
                subq.w  #1,d6
.p:             move.l  a1,(a0)+
                add.l   #SCRSZ,a1
                dbra    d6,.p
                lea     pre_ents,a0             ; tiles of each screen
                move.w  pre_n,d6
                subq.w  #1,d6
.m:             move.l  a1,PE_MAP(a0)
                lea     SCR_TW*SCR_TH(a1),a1
                lea     PE_SIZE(a0),a0
                dbra    d6,.m
                bsr     pre_startscr            ; the start screen -> pre_cc / pre_cr
                ; --- building, with a progress bar (the music goes on :
                ;     3D by the 030, the DSP stays free for it)
                movem.w win_tx,d0-d3            ; (window kept)
                movem.w d0-d3,-(sp)
                move.w  d3don,-(sp)
                clr.w   d3don
                move.l  scr0,a0                 ; both screens black
                bsr     pre_clr
                move.l  scr1,a0
                bsr     pre_clr
                bsr     pre_loadset             ; screens to build now
                bsr     pre_task
                move.w  (sp)+,d3don
                movem.w (sp)+,d0-d3
                movem.w d0-d3,win_tx
                move.w  #1,pre_on
                bra.s   .x
.nomem:         move.w  #1,pre_nomem            ; (message in the game)
                move.l  #t_prenomem,msg_ptr
                move.w  #MSG_DUR*3,msg_t
.x:             movem.l (sp)+,d0-d7/a0-a6
                rts

; pre_startscr : column / row of the grid of Rick's start (like the 1st
;   check_window : feet 4 rows above the bottom, then the grid row nearest)
pre_startscr:
                movem.l d0-d7,-(sp)
                move.w  st_col,d0               ; column : (x + 6) / 256
                lsl.w   #3,d0
                addq.w  #RICK_W/2,d0
                lsr.w   #8,d0
                move.w  d0,pre_cc
                move.w  st_row,d3
                addq.w  #2,d3                   ; d3 = row of the feet
                move.w  st_row,d2
                subq.w  #1,d2                   ; d2 = row of the head
                move.w  d3,d1
                sub.w   #SCR_TH-4,d1            ; d1 = row wanted
                bsr     pre_gridrow
                move.w  d4,pre_cr
                movem.l (sp)+,d0-d7
                rts

; pre_gridrow : d1 = first line wanted, d2 / d3 = rows of the head / feet
;   -> d4 = row of the grid nearest where they are inside (pre_snap)
pre_gridrow:
                movem.l d0-d3/d5-d7,-(sp)
                move.w  #32767,d5
                moveq   #0,d6                   ; (best)
                moveq   #0,d4
.l:             move.w  d4,d7
                mulu    #PRE_STEP,d7
                cmp.w   pre_tymax,d7
                ble.s   .k
                move.w  pre_tymax,d7
.k:             move.w  d2,d0
                sub.w   d7,d0
                cmp.w   #1,d0
                blt.s   .n
                move.w  d3,d0
                sub.w   d7,d0
                cmp.w   #SCR_TH-3,d0
                bgt.s   .n
                move.w  d7,d0
                sub.w   d1,d0
                bpl.s   .a
                neg.w   d0
.a:             cmp.w   d5,d0
                bge.s   .n
                move.w  d0,d5
                move.w  d4,d6
.n:             addq.w  #1,d4
                cmp.w   pre_rows,d4
                blt.s   .l
                move.w  d6,d4
                movem.l (sp)+,d0-d3/d5-d7
                rts

; pre_loadset : pre_todo = the entries to build at the loading : all
;   (PRE_FULL, if they fit), or the start screen and its neighbours
pre_loadset:
                movem.l d0-d3/a0-a1,-(sp)
                lea     pre_ents,a0
                lea     pre_todo,a1
                clr.w   pre_tot
                move.w  pre_n,d3
                bra.s   .n
.l:             ifne    PRE_FULL
                move.w  pre_k,d0                ; (all : if they all fit)
                cmp.w   pre_n,d0
                bge.s   .y
                endif
                move.w  PE_COL(a0),d0           ; distance <= 1
                sub.w   pre_cc,d0
                bpl.s   .a
                neg.w   d0
.a:             move.w  PE_ROW(a0),d1
                sub.w   pre_cr,d1
                bpl.s   .b
                neg.w   d1
.b:             add.w   d1,d0
                cmp.w   #1,d0
                bgt.s   .s
.y:             move.l  a0,(a1)+
                addq.w  #1,pre_tot
.s:             lea     PE_SIZE(a0),a0
.n:             dbra    d3,.l
                clr.l   (a1)
                movem.l (sp)+,d0-d3/a0-a1
                rts

; pre_setwin : d0 / d1 = tx / ty -> win_tx .. win_oy
pre_setwin:
                move.w  d0,win_tx
                move.w  d1,win_ty
                lsl.w   #3,d0
                add.w   #OX,d0
                move.w  d0,win_ox
                lsl.w   #3,d1
                add.w   #OY,d1
                move.w  d1,win_oy
                rts

; pre_task : (loading) builds the entries of pre_todo, progress bar
pre_task:
                movem.l d0-d7/a0-a6,-(sp)
                clr.w   pre_done
                lea     pre_todo,a4
.b:             move.l  (a4)+,d0
                beq.s   .x
                move.l  d0,a5
                bsr     pre_show
                bsr     pre_alloc               ; (fits : sized for it)
                beq.s   .x
                move.l  a0,PE_BUF(a5)
                move.l  a0,a6
                move.w  PE_TX(a5),d0
                move.w  PE_TY(a5),d1
                bsr     pre_setwin
                move.l  PE_MAP(a5),a0
                jsr     bg_snapmap
                bsr     pre_build1
                addq.w  #1,pre_done
                bra.s   .b
.x:             movem.l (sp)+,d0-d7/a0-a6
                rts

;---------------------------------------------------------------------
; THE CACHE
; pre_dist : a0 = entry -> d0 = its distance to the current screen
;   (columns + rows of the grid)
pre_dist:
                move.l  d1,-(sp)
                move.w  PE_COL(a0),d0
                sub.w   pre_cc,d0
                bpl.s   .a
                neg.w   d0
.a:             move.w  PE_ROW(a0),d1
                sub.w   pre_cr,d1
                bpl.s   .b
                neg.w   d1
.b:             add.w   d1,d0
                move.l  (sp)+,d1
                rts

; pre_alloc : -> a0 = a free buffer (Z = 0), or Z = 1 none
pre_alloc:
                move.l  d0,-(sp)
                move.w  pre_nf,d0
                beq.s   .no
                subq.w  #1,d0
                move.w  d0,pre_nf
                add.w   d0,d0
                add.w   d0,d0
                lea     pre_fbuf,a0
                move.l  (a0,d0.w),a0
                move.l  (sp)+,d0
                moveq   #1,d0                   ; (Z = 0 ; d0 changed)
                rts
.no:            move.l  (sp)+,d0
                moveq   #0,d0                   ; Z = 1
                rts

; pre_release : a0 = buffer -> free again
pre_release:
                move.l  d0,-(sp)
                move.w  pre_nf,d0
                add.w   d0,d0
                add.w   d0,d0
                move.l  a1,-(sp)
                lea     pre_fbuf,a1
                move.l  a0,(a1,d0.w)
                move.l  (sp)+,a1
                addq.w  #1,pre_nf
                move.l  (sp)+,d0
                rts

; pre_evict : d1 = distance of the screen wanted : the farthest screen in
;   the cache (farther than d1 and than 1) is dropped -> Z = 0 done
pre_evict:
                movem.l d0-d3/a0-a2,-(sp)
                moveq   #-1,d2                  ; farthest distance
                sub.l   a2,a2                   ; its entry
                lea     pre_ents,a0
                move.w  pre_n,d3
                bra.s   .n
.l:             tst.l   PE_BUF(a0)
                bne.s   .c
                tst.l   PE_VAR(a0)
                beq.s   .s
.c:             cmp.l   pre_bentp,a0            ; (not the one being built,
                beq.s   .s                      ;  not the one shown)
                bsr     pre_shown
                beq.s   .s
                bsr     pre_dist
                cmp.w   pre_emin,d0
                ble.s   .s
                cmp.w   d1,d0
                ble.s   .s
                cmp.w   d2,d0
                ble.s   .s
                move.w  d0,d2
                move.l  a0,a2
.s:             lea     PE_SIZE(a0),a0
.n:             dbra    d3,.l
                move.l  a2,d0
                beq.s   .x                      ; (Z = 1 : none)
                move.l  PE_VAR(a2),d0           ; its buffers given back
                beq.s   .v
                move.l  d0,a0
                bsr     pre_release
                clr.l   PE_VAR(a2)
.v:             move.l  PE_BUF(a2),d0
                beq.s   .w
                move.l  d0,a0
                bsr     pre_release
                clr.l   PE_BUF(a2)
.w:             addq.w  #1,pre_nev              ; (log)
                moveq   #1,d0                   ; Z = 0
.x:             movem.l (sp)+,d0-d3/a0-a2
                rts

; pre_get : a5 = entry wanted -> a0 = a buffer (evicting if needed), Z = 1
;   none (all the others are nearer)
pre_get:
                movem.l d0-d1,-(sp)
                bsr     pre_alloc
                bne.s   .x
                move.l  a0,-(sp)
                move.l  a5,a0
                bsr     pre_dist
                move.w  d0,d1
                move.l  (sp)+,a0
                bsr     pre_evict
                beq.s   .x
                bsr     pre_alloc
.x:             movem.l (sp)+,d0-d1
                rts

; pre_cur : pre_cc / pre_cr = column / row of the grid of the screen shown
pre_cur:
                movem.l d0-d1/a0,-(sp)
                move.w  win_tx,d0
                move.w  win_ty,d1
                bsr     pre_find
                beq.s   .c
                move.w  PE_COL(a0),pre_cc
                move.w  PE_ROW(a0),pre_cr
                bra.s   .x
.c:             lsr.w   #5,d0                   ; (not on the grid : nearest)
                move.w  d0,pre_cc
                add.w   #PRE_STEP/2,d1
                ext.l   d1
                divu    #PRE_STEP,d1
                move.w  d1,pre_cr
.x:             movem.l (sp)+,d0-d1/a0
                rts

; pre_pick : (bg_run, no build in progress) the next thing to build ->
;   a5 = entry, d6 = 0 scenery / 1 without plates, Z = 1 nothing
;   order : the current screen, its 4 neighbours (the way Rick goes
;   first), its screen without plates, then the others by distance
pre_pick:
                movem.l d0-d5/d7/a0-a1,-(sp)
                bsr     pre_cur
                move.w  #1,pre_emin
                move.w  pre_cc,d0               ; the current one
                move.w  pre_cr,d1
                moveq   #0,d6
                bsr     .try
                beq     .ok
                tst.w   bomb_st                 ; then the current one without
                bne.s   .bv
                tst.w   ammo_bomb
                beq.s   .nv
.bv:                                    ;  its plates (bombs : before
                clr.w   pre_emin                ;  the neighbours ; it may drop
                moveq   #1,d6                   ;  a neighbour : 4 MB)
                move.w  pre_cc,d0
                move.w  pre_cr,d1
                bsr     .try
                beq     .ok
                move.w  #1,pre_emin
.nv:            moveq   #0,d6
                move.w  sc_mv,d2                ; neighbours : the way first
                bmi.s   .lf
                moveq   #1,d3
                bsr     .h
                beq     .ok
                moveq   #-1,d3
                bsr     .h
                beq     .ok
                bra.s   .v
.lf:            moveq   #-1,d3
                bsr     .h
                beq     .ok
                moveq   #1,d3
                bsr     .h
                beq     .ok
.v:             move.w  pre_cc,d0
                move.w  pre_cr,d1
                addq.w  #1,d1
                bsr     .try
                beq     .ok
                move.w  pre_cr,d1
                subq.w  #1,d1
                bsr     .try
                beq     .ok
.far:           moveq   #0,d6                   ; the others : the nearest
                move.w  #32767,d4               ;  not built (one pass)
                sub.l   a1,a1
                lea     pre_ents,a5
                move.w  pre_n,d7
                bra.s   .dn
.dl:            tst.l   PE_BUF(a5)
                bne.s   .ds
                move.l  a5,a0
                bsr     pre_dist
                cmp.w   d4,d0
                bge.s   .ds
                move.w  d0,d4
                move.l  a5,a1
.ds:            lea     PE_SIZE(a5),a5
.dn:            dbra    d7,.dl
                move.l  a1,d0
                beq.s   .no
                move.l  a1,a5
                move.l  a1,a0
                bsr     .room
                beq.s   .no                     ; (cache full of nearer ones)
                bra.s   .ok
.no:            movem.l (sp)+,d0-d5/d7/a0-a1
                moveq   #0,d0                   ; Z = 1 : nothing
                rts
.ok:            movem.l (sp)+,d0-d5/d7/a0-a1
                moveq   #1,d0                   ; Z = 0
                rts
.h:             move.w  pre_cc,d0
                add.w   d3,d0
                move.w  pre_cr,d1
; .try : d0 / d1 = column / row, d6 = kind : not built -> a5 (Z = 1)
.try:           tst.w   d0
                bmi.s   .tn
                tst.w   d1
                bmi.s   .tn
                lea     pre_ents,a5
                move.w  pre_n,d7
                bra.s   .tl1
.tl:            cmp.w   PE_COL(a5),d0
                bne.s   .tl0
                cmp.w   PE_ROW(a5),d1
                bne.s   .tl0
                tst.w   d6                      ; found : already built ?
                bne.s   .tv
                tst.l   PE_BUF(a5)
                bne.s   .tn
                bra.s   .room0
.tv:            tst.w   PE_HASB(a5)
                beq.s   .tn
                tst.l   PE_VAR(a5)
                bne.s   .tn
.room0:         move.l  a5,a0
                bsr.s   .room
                beq.s   .tn
                moveq   #0,d0                   ; Z = 1 : this one
                rts
.tl0:           lea     PE_SIZE(a5),a5
.tl1:           dbra    d7,.tl
.tn:            moveq   #1,d0                   ; Z = 0 : not this one
                rts
; .room : a0 = entry : a free buffer, or a farther screen to drop ? (Z = 0)
.room:          tst.w   pre_nf
                bne.s   .ry
                movem.l d0-d3/a0-a2,-(sp)       ; (same test as pre_evict)
                bsr     pre_dist
                move.w  d0,d1
                lea     pre_ents,a0
                move.w  pre_n,d3
                bra.s   .rn
.rl:            tst.l   PE_BUF(a0)
                bne.s   .rc
                tst.l   PE_VAR(a0)
                beq.s   .rs
.rc:            bsr     pre_shown
                beq.s   .rs
                bsr     pre_dist
                cmp.w   pre_emin,d0
                ble.s   .rs
                cmp.w   d1,d0
                bgt.s   .rf
.rs:            lea     PE_SIZE(a0),a0
.rn:            dbra    d3,.rl
                movem.l (sp)+,d0-d3/a0-a2
                moveq   #0,d0                   ; Z = 1 : no room
                rts
.rf:            movem.l (sp)+,d0-d3/a0-a2
.ry:            moveq   #1,d0
                rts

; pre_bgnext : (bg_run) starts the background build of the next thing
;   (pre_pick) -> Z = 0 started
pre_bgnext:
                movem.l d0-d7/a0-a6,-(sp)
                bsr     pre_pick
                beq.s   .no
                bsr     pre_get                 ; its buffer
                beq.s   .no
                move.l  a0,bg_tbuf
                move.l  a5,pre_bentp
                move.w  d6,pre_bkind
                move.l  PE_MAP(a5),bg_tmap
                tst.w   d6                      ; (without plates : its tiles
                beq.s   .t                      ;  are not the map's : aside)
                move.l  #bgs_map+2*SCR_TW*SCR_TH,bg_tmap
.t:             move.w  d6,bg_tnob
                move.w  PE_TX(a5),d0
                move.w  PE_TY(a5),d1
                moveq   #3,d2                   ; (3 : a build for the cache)
                jsr     bg_start
                movem.l (sp)+,d0-d7/a0-a6
                moveq   #1,d0
                rts
.no:            movem.l (sp)+,d0-d7/a0-a6
                moveq   #0,d0
                rts

; pre_bdone : (bg_task, end of a build for the cache) the entry gets it
pre_bdone:
                move.l  a0,-(sp)
                move.l  pre_bentp,a0
                tst.w   pre_bkind
                bne.s   .v
                move.l  bg_tbuf,PE_BUF(a0)
                bra.s   .x
.v:             move.l  bg_tbuf,PE_VAR(a0)
.x:             clr.l   pre_bentp
                addq.w  #1,pre_nbg              ; (log)
                move.l  (sp)+,a0
                rts

; pre_babort : the build for the cache in progress is dropped (its buffer
;   back)
pre_babort:
                move.l  a0,-(sp)
                tst.l   pre_bentp
                beq.s   .x
                move.l  bg_tbuf,a0
                bsr     pre_release
                clr.l   pre_bentp
.x:             move.l  (sp)+,a0
                rts

; pre_show : text + progress bar in the text bar of the 2 screens
pre_show:
                movem.l d0-d7/a0-a6,-(sp)
                move.w  txt_y,-(sp)             ; --- message in the middle
                move.w  #PRE_MSGY,txt_y
                lea     linebuf,a0
                move.w  #2*LINEW-1,d0
.s2:            move.b  #' ',(a0)+
                dbra    d0,.s2
                lea     linebuf+(COLS-14)/2,a0
                lea     t_prew,a1
                jsr     puts
                lea     linebuf+LINEW+(COLS-18)/2,a0
                lea     t_prec,a1
                jsr     puts
                bsr     pre_band
                move.w  (sp)+,txt_y
                lea     linebuf,a0              ; --- progress at the bottom
                move.w  #2*LINEW-1,d0
.sp:            move.b  #' ',(a0)+
                dbra    d0,.sp
                lea     linebuf+1,a0
                lea     t_preb,a1
                jsr     puts
                move.w  pre_done,d0
                jsr     fmtnum
                jsr     puts
                move.b  #'/',(a0)+
                move.w  pre_tot,d0
                jsr     fmtnum
                jsr     puts
                lea     linebuf+LINEW+1,a0      ; bar : COLS-2 characters
                move.w  pre_done,d0
                mulu    #COLS-2,d0
                divu    pre_tot,d0
                subq.w  #1,d0
                bmi.s   .nb
.bar:           move.b  #'#',(a0)+
                dbra    d0,.bar
.nb:            bsr     pre_band
                movem.l (sp)+,d0-d7/a0-a6
                rts

; pre_clr : screen a0 black
pre_clr:
                move.w  #SCRSZ/16-1,d0
                moveq   #0,d1
.l:             move.l  d1,(a0)+
                move.l  d1,(a0)+
                move.l  d1,(a0)+
                move.l  d1,(a0)+
                dbra    d0,.l
                rts

; pre_band : linebuf -> band at txt_y of the 2 screens (black under it)
pre_band:
                move.w  txt_y,d0
                mulu    #LINEB,d0
                lea     bgbuf,a0
                adda.l  d0,a0
                move.w  #BAND_H*LINEB/4-1,d0
.cl:            clr.l   (a0)+
                dbra    d0,.cl
                move.l  scr0,a6
                jsr     draw_band
                move.l  scr1,a6
                jsr     draw_band
                rts

; pre_build1 : scenery + front faces of the window in a6
pre_build1:
                movem.l d0-d7/a0-a6,-(sp)
                move.l  clip_y0,-(sp)           ; (clip_y0, clip_y1 kept)
                clr.w   clip_y0
                move.w  #SCR_H-1,clip_y1
                jsr     bld_head
                moveq   #0,d0
                moveq   #0,d1
                moveq   #SCR_TW-1,d2
                moveq   #SCR_TH-1,d3
                jsr     bld_front
                move.l  (sp)+,clip_y0
                movem.l (sp)+,d0-d7/a0-a6
                rts

;---------------------------------------------------------------------
; pre_find : d0 / d1 = screen -> a0 = its entry (Z = 0), or Z = 1 none
;   (d2 kept)
pre_find:
                movem.l d2,-(sp)
                lea     pre_ents,a0
                move.w  pre_n,d2
                bra.s   .n
.l:             cmp.w   PE_TX(a0),d0
                bne.s   .s
                cmp.w   PE_TY(a0),d1
                beq.s   .y
.s:             lea     PE_SIZE(a0),a0
.n:             dbra    d2,.l
                movem.l (sp)+,d2
                ori.b   #4,ccr                  ; (Z = 1)
                rts
.y:             movem.l (sp)+,d2
                andi.b  #$fb,ccr                ; (Z = 0)
                rts

;  pre_shown : a0 = entry : Z = 1 if one of its buffers is the scenery
;   shown now (bg_noitp)
pre_shown:
                move.l  d0,-(sp)
                move.l  bg_noitp,d0
                cmp.l   PE_BUF(a0),d0
                beq.s   .x
                cmp.l   PE_VAR(a0),d0
.x:             movem.l (sp)+,d0                ; (flags kept)
                rts

; pre_drop : a0 = entry : its buffers given back
pre_drop:
                movem.l d0/a0-a1,-(sp)
                move.l  a0,a1
                clr.w   PE_DIRTY(a1)
                move.l  PE_VAR(a1),d0
                beq.s   .v
                move.l  d0,a0
                bsr     pre_release
                clr.l   PE_VAR(a1)
.v:             move.l  PE_BUF(a1),d0
                beq.s   .x
                move.l  d0,a0
                bsr     pre_release
                clr.l   PE_BUF(a1)
.x:             movem.l (sp)+,d0/a0-a1
                rts

; pre_take : (bg_take) Z = 1 : the screen win_tx / win_ty from the cache
;   (built now if it is not there yet : pause) : copied to bgbuf, its
;   buffer is the scenery without the canisters, its tiles. Z = 0 : not a
;   screen of the grid, or no room : full build as before
pre_take:
                tst.w   pre_on
                bne.s   .on
                moveq   #1,d0
                rts
.on:            movem.l d0-d7/a0-a6,-(sp)
                move.w  #1,pre_emin
                move.w  win_tx,d0
                move.w  win_ty,d1
                bsr     pre_find
                beq     .no
                move.l  a0,a5
                bsr     pre_cur
                tst.w   PE_DIRTY(a5)            ; (bomb : built again)
                beq.s   .c
                cmp.l   pre_bentp,a5
                bne.s   .d
                bsr     pre_babort
                move.w  #-1,bg_cur
.d:             move.l  a5,a0
                bsr     pre_drop
.c:             tst.l   PE_BUF(a5)
                bne     .hit
                cmp.w   #3,bg_cur               ; being built in the background ?
                bne.s   .bl
                cmp.l   pre_bentp,a5
                bne.s   .ab
                tst.w   pre_bkind
                bne.s   .ab
                move.w  #1,bg_nolimit           ; yes : the end now
                jsr     bg_resume
                clr.w   bg_nolimit
                bra.s   .hit
.ab:            bsr     pre_babort              ; another one : dropped (built
                move.w  #-1,bg_cur              ;  again later)
.bl:            bsr     pre_get                 ; not built : now (pause)
                beq     .no
                move.l  a0,PE_BUF(a5)
                move.l  a0,a6
                move.l  PE_MAP(a5),a0
                jsr     bg_snapmap
                bsr     pre_build1
                addq.w  #1,pre_nbl              ; (log)
.hit:           move.l  PE_BUF(a5),a1
                move.l  a1,bg_noitp
                jsr     bg_copy
                move.l  PE_MAP(a5),a0
                lea     cur_map,a1
                move.w  #SCR_TW*SCR_TH/4-1,d0
.cm:            move.l  (a0)+,(a1)+
                dbra    d0,.cm
                lea     pre_ents,a0             ; old screens changed by a bomb :
                move.w  pre_n,d7                ;  given back (built again later)
                bra.s   .dn
.dl:            tst.w   PE_DIRTY(a0)
                beq.s   .ds
                cmp.l   a5,a0
                beq.s   .ds
                bsr     pre_drop
.ds:            lea     PE_SIZE(a0),a0
.dn:            dbra    d7,.dl
                addq.w  #1,bg_nh                ; (log : hits)
                movem.l (sp)+,d0-d7/a0-a6
                moveq   #0,d0                   ; Z = 1
                rts
.no:            movem.l (sp)+,d0-d7/a0-a6
                moveq   #1,d0
                rts

; pre_snap : (check_window, fixed screens) d0 / d1 = new screen : the row
;   of the grid nearest to d1 where Rick is inside (head row >= 1, feet
;   row <= SCR_TH-3)
pre_snap:
                tst.w   pre_on                  ; (fixed screens and scrolling :
                beq.s   .x                      ;  always on the grid)
                movem.l d0/d2-d7,-(sp)
                move.w  rick_yf,d2
                asr.w   #3,d2
                move.w  d2,d3
                asr.w   #3,d2                   ; d2 = head row (level)
                add.w   rk_h,d3
                subq.w  #1,d3
                asr.w   #3,d3                   ; d3 = feet row
                move.w  #32767,d5               ; best distance
                move.w  d1,d6                   ; best row
                moveq   #0,d4                   ; row of the grid
.l:             move.w  d4,d7                   ; d7 = its first line
                mulu    #PRE_STEP,d7
                cmp.w   pre_tymax,d7
                ble.s   .k
                move.w  pre_tymax,d7
.k:             move.w  d2,d0                   ; head - ty >= 1 ?
                sub.w   d7,d0
                cmp.w   #1,d0
                blt.s   .n
                move.w  d3,d0                   ; feet - ty <= SCR_TH-3 ?
                sub.w   d7,d0
                cmp.w   #SCR_TH-3,d0
                bgt.s   .n
                move.w  d7,d0                   ; distance to d1
                sub.w   d1,d0
                bpl.s   .a
                neg.w   d0
.a:             cmp.w   d5,d0
                bge.s   .n
                move.w  d0,d5
                move.w  d7,d6
.n:             addq.w  #1,d4
                cmp.w   pre_rows,d4
                blt.s   .l
                move.w  d6,d1
                movem.l (sp)+,d0/d2-d7
.x:             rts

;---------------------------------------------------------------------
; pre_bomb : (bg_dirty) the map changed : every screen built is checked :
;   area of the broken plates taken from its screen without plates when
;   exact (as bg_nobuse), otherwise marked to build again (PE_DIRTY).
;   -> d0 = 0 : the current screen done (bgbuf, both screens), 1 : the
;   current screen did not change, 2 : it changed and is not done
pre_bomb:
                movem.l d1-d7/a0-a5,-(sp)
                cmp.w   #3,bg_cur               ; (build for the cache : dropped,
                bne.s   .b0                     ;  the tiles changed ; but the
                tst.w   pre_bkind               ;  current screen without its
                beq.s   .ba                     ;  plates : finished now, it
                move.w  win_tx,d0               ;  does not depend on them)
                move.w  win_ty,d1
                bsr     pre_find
                beq.s   .ba
                cmp.l   pre_bentp,a0
                bne.s   .ba
                move.w  #1,bg_nolimit
                jsr     bg_resume
                clr.w   bg_nolimit
                bra.s   .b0
.ba:            bsr     pre_babort
                move.w  #-1,bg_cur
.b0:            movem.w win_tx,d0-d3            ; (window of the game)
                movem.w d0-d3,pre_wsave
                moveq   #1,d0
                move.w  d0,pre_res
                lea     pre_ents,a5
                move.w  pre_n,pre_cnt           ; (d4-d7 : the changes)
.e:             tst.l   PE_BUF(a5)              ; (in the cache only)
                beq     .n
                move.w  PE_TX(a5),d0            ; (only the screens near the
                move.w  bomb_x,d2               ;  bomb : PRE_NEAR tiles)
                asr.w   #3,d2
                sub.w   d0,d2                   ; bomb column - tx
                cmp.w   #-PRE_NEAR,d2
                blt     .n
                cmp.w   #SCR_TW+PRE_NEAR,d2
                bgt     .n
                move.w  PE_TY(a5),d1
                move.w  bomb_y,d2
                asr.w   #3,d2
                sub.w   d1,d2
                cmp.w   #-PRE_NEAR,d2
                blt     .n
                cmp.w   #SCR_TH+PRE_NEAR,d2
                bgt     .n
                bsr     pre_setwin
                move.l  PE_MAP(a5),a1
                bsr     pre_diff                ; d4-d7 : changes, N : none
                bmi     .n
                movem.w d4-d7,bg_px0
                move.w  PE_TX(a5),d0            ; the current screen ?
                cmp.w   pre_wsave,d0
                bne.s   .o
                move.w  PE_TY(a5),d0
                cmp.w   pre_wsave+2,d0
                bne.s   .o
                move.w  #2,pre_res
                tst.l   PE_VAR(a5)              ; (without its plates not built
                bne.s   .hv                     ;  yet : now, short pause : the
                bsr     pre_nobnow              ;  plates go on the explosion)
                tst.l   PE_VAR(a5)
                beq.s   .dc
.hv:
                tst.w   PE_DIRTY(a5)
                bne.s   .dc
                bsr     pre_exact
                bne.s   .dc
                movem.w pre_wsave,d0-d3         ; (game window for bg_area)
                movem.w d0-d3,win_tx
                move.l  PE_VAR(a5),a2
                move.l  PE_BUF(a5),a3           ; (its buffer, even if bgbuf
                bsr     pre_bufarea             ;  came from a full build)
                jsr     bg_area                 ; bgbuf, bg_noitp (= its buffer),
                clr.w   pre_res                 ;  canisters, both screens
                addq.w  #1,bg_nb
                bra.s   .snap
.dc:            move.w  #1,PE_DIRTY(a5)
                bra.s   .snap
.o:             tst.l   PE_VAR(a5)              ; another screen
                beq.s   .d
                tst.w   PE_DIRTY(a5)
                bne.s   .d
                bsr     pre_exact
                bne.s   .d
                move.l  PE_VAR(a5),a2           ; area : its buffer only
                move.l  PE_BUF(a5),a3
                bsr     pre_bufarea
                bra.s   .snap
.d:             move.l  a5,a0                   ; (not shown : given back,
                bsr     pre_shown               ;  built again later)
                beq.s   .d1
                bsr     pre_drop
                bra.s   .n
.d1:            move.w  #1,PE_DIRTY(a5)
.snap:          move.w  PE_TX(a5),d0            ; its tiles now
                move.w  PE_TY(a5),d1
                bsr     pre_setwin
                move.l  PE_MAP(a5),a0
                jsr     bg_snapmap
.n:             lea     PE_SIZE(a5),a5
                subq.w  #1,pre_cnt
                bne     .e
                movem.w pre_wsave,d0-d3
                movem.w d0-d3,win_tx
                move.w  pre_res,d0
                movem.l (sp)+,d1-d7/a0-a5
                tst.w   d0
                rts

; pre_bombpri : (bg_run) a bomb burns on a screen with plates whose screen
;   without them is not built : the other build for the cache is dropped
;   (that one first, pre_pick)
pre_bombpri:
                movem.l d0-d1/a0,-(sp)
                tst.w   bomb_st
                beq.s   .x
                cmp.w   #3,bg_cur
                bne.s   .x
                tst.w   pre_bkind
                bne.s   .x
                move.w  win_tx,d0
                move.w  win_ty,d1
                bsr     pre_find
                beq.s   .x
                tst.w   PE_HASB(a0)
                beq.s   .x
                tst.l   PE_VAR(a0)
                bne.s   .x
                tst.l   PE_BUF(a0)              ; (its scenery first)
                beq.s   .x
                bsr     pre_babort
                move.w  #-1,bg_cur
.x:             movem.l (sp)+,d0-d1/a0
                rts

; pre_nobnow : (pre_bomb, window = the current screen a5) its screen without
;   the plates built now (a buffer kept for it : may drop a neighbour)
pre_nobnow:
                movem.l d0-d7/a0-a6,-(sp)
                tst.w   PE_HASB(a5)
                beq.s   .x
                bsr     pre_cur
                clr.w   pre_emin
                bsr     pre_get
                beq.s   .x                      ; (no buffer)
                move.l  a0,a6
                move.l  a0,-(sp)
                move.w  #1,bg_nob
                bsr     pre_build1
                clr.w   bg_nob
                move.l  (sp)+,PE_VAR(a5)
                addq.w  #1,pre_nbl              ; (log : built at once)
.x:             move.w  #1,pre_emin
                movem.l (sp)+,d0-d7/a0-a6
                rts

; pre_diff : (window set) tiles vs (a1) -> d4-d7 bounding box, N if none
;   (read in the map directly : fast ; outside the map : '#')
pre_diff:
                movem.l d0-d3/a0-a2,-(sp)
                move.w  #32767,d4
                move.w  #32767,d5
                moveq   #-1,d6
                moveq   #-1,d7
                moveq   #0,d1
.y:             move.w  win_ty,d3               ; a2 -> line of the map (0 : out)
                add.w   d1,d3
                sub.l   a2,a2
                cmp.w   lev_h,d3
                bhs.s   .y0
                mulu    lev_w,d3
                lea     levmap,a2
                adda.l  d3,a2
                adda.w  win_tx,a2
.y0:            moveq   #0,d0
.x:             moveq   #'#',d2
                move.l  a2,d3
                beq.s   .o
                move.w  win_tx,d3
                add.w   d0,d3
                cmp.w   lev_w,d3
                bhs.s   .o
                move.b  (a2,d0.w),d2
.o:             cmp.b   (a1)+,d2
                beq.s   .s
                cmp.w   d4,d0
                bge.s   .a
                move.w  d0,d4
.a:             cmp.w   d5,d1
                bge.s   .b
                move.w  d1,d5
.b:             cmp.w   d6,d0
                ble.s   .c
                move.w  d0,d6
.c:             cmp.w   d7,d1
                ble.s   .s
                move.w  d1,d7
.s:             addq.w  #1,d0
                cmp.w   #SCR_TW,d0
                blt.s   .x
                addq.w  #1,d1
                cmp.w   #SCR_TH,d1
                blt     .y
                movem.l (sp)+,d0-d3/a0-a2
                tst.w   d6
                rts

; pre_exact : (window set, a5 = entry, d4-d7 = changes) Z = 1 if the
;   changed tiles were plates and no plate is left within 3 tiles
pre_exact:
                movem.l d0-d3/a0,-(sp)
                move.l  PE_MAP(a5),a0
                move.w  d5,d1
.cy:            move.w  d4,d0
.cx:            move.w  d1,d3
                mulu    #SCR_TW,d3
                add.w   d0,d3
                move.b  (a0,d3.w),d3            ; old tile
                jsr     scell
                cmp.b   d3,d2
                beq.s   .cn
                cmp.b   #'B',d3
                bne.s   .no
.cn:            addq.w  #1,d0
                cmp.w   d6,d0
                ble.s   .cx
                addq.w  #1,d1
                cmp.w   d7,d1
                ble.s   .cy
                move.w  d5,d1
                subq.w  #3,d1
.ry:            move.w  d4,d0
                subq.w  #3,d0
.rx:            jsr     scell
                cmp.b   #'B',d2
                beq.s   .no
                addq.w  #1,d0
                move.w  d6,d2
                addq.w  #3,d2
                cmp.w   d2,d0
                ble.s   .rx
                addq.w  #1,d1
                move.w  d7,d2
                addq.w  #3,d2
                cmp.w   d2,d1
                ble.s   .ry
                movem.l (sp)+,d0-d3/a0
                moveq   #0,d0                   ; Z = 1
                rts
.no:            movem.l (sp)+,d0-d3/a0
                moveq   #1,d0
                rts

; pre_bufarea : area bg_px0..bg_py1 (+ 2 tiles) of a2 -> a3 (buffers only)
pre_bufarea:
                movem.l d0-d5/a0-a1,-(sp)
                movem.w bg_px0,d0-d3
                subq.w  #2,d0
                bpl.s   .a
                moveq   #0,d0
.a:             subq.w  #2,d1
                bpl.s   .b
                moveq   #0,d1
.b:             addq.w  #2,d2
                cmp.w   #SCR_TW-1,d2
                ble.s   .c
                moveq   #SCR_TW-1,d2
.c:             addq.w  #2,d3
                cmp.w   #SCR_TH-1,d3
                ble.s   .d
                moveq   #SCR_TH-1,d3
.d:             mulu    #TPX,d0
                mulu    #TPX,d1
                mulu    #TPX,d2
                add.w   #TPX-1,d2
                mulu    #TPX,d3
                add.w   #TPX-1,d3
                move.w  d1,d4
                mulu    #LINEB,d4
                add.w   d0,d0
                add.w   d0,d4                   ; (< 64 KB + ...)
                ext.l   d0
                move.w  d1,d4
                mulu    #LINEB,d4
                add.l   d0,d4
                lea     (a2,d4.l),a0
                lea     (a3,d4.l),a1
                lsr.w   #1,d0
                sub.w   d0,d2                   ; width - 1
                sub.w   d1,d3                   ; height - 1
.ly:            move.w  d2,d5
                movem.l a0-a1,-(sp)
.lx:            move.w  (a0)+,(a1)+
                dbra    d5,.lx
                movem.l (sp)+,a0-a1
                lea     LINEB(a0),a0
                lea     LINEB(a1),a1
                dbra    d3,.ly
                movem.l (sp)+,d0-d5/a0-a1
                rts
