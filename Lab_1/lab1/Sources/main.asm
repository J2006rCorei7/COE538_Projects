;*****************************************************************
;* COE538 - Lab 1                                                *
;*                                                               *
;* This program multplies two unsigned 8 bit numbers and leaves  *
;* the result in the 'PRODUCT' location                          *
;*                                                               *
;*                                                               *
;* Author: Julian Reyes                                          *
;*****************************************************************

; export symbols
            XDEF Entry, _Startup            ; export 'Entry' symbol
            ABSENTRY Entry                  ; for absolute assembly: mark this as application entry point



; Include derivative-specific definitions 
		INCLUDE 'derivative.inc' 

********************************************************************
* Code section                                                     *
*                                                                  *
********************************************************************
              ORG $3000
FIRSTNUM      FCB $0A       ; First Number
SECNUM        FCB $FF      ; Second Number
SUM           RMB 1        ; Result of addition

********************************************************************
* The actual program starts here                                   *
*                                                                  *
********************************************************************
              ORG $4000
Entry:
_Startup:
              LDAA FIRSTNUM ; Get the first number into ACCA
              ADDA SECNUM   ; Add to it the second number
              STAA SUM      ; and store the sum
              SWI           ; break to the monitor




           
           
           
           

;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
