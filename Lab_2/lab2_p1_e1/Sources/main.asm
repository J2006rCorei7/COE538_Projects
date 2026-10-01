;*****************************************************************
;* COE538 - Lab 2 E1                                             *
;*                                                               *
;* Herein is the first exercise for Assignment 1                 *                                 
;* Author: Julian Reyes                                          *
;*****************************************************************

; export symbols
            XDEF Entry, _Startup            ; export 'Entry' symbol
            ABSENTRY Entry        ; for absolute assembly: mark this as application entry point



; Include derivative-specific definitions 
		INCLUDE 'derivative.inc' 

ROMStart    EQU  $4000  ; absolute address to place my code/constant data

; variable/data section

 ifdef _HCS12_SERIALMON
            ORG $3FFF - (RAMEnd - RAMStart)
 else
            ORG RAMStart
 endif


; code section
            ORG   ROMStart


Entry:
_Startup:
        LDAA  #$FF
        STAA  DDRH
        STAA  PERT
        
Loop:   LDAA  PTT
        STAA  PTH
        BRA   Loop        


;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
