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
MULTIPLICAND      FCB 24       ; First Number
MULTIPLIER        FCB 33    ; Second Number
PRODUCT           RMB 2         ; Result (RMB "#of bytes allocated")

********************************************************************
* The actual program starts here                                   *
*                                                                  *
********************************************************************
              ORG $4000
Entry:
_Startup:
              LDAB MULTIPLICAND   ; Get the first number into ACCA
              LDAA MULTIPLIER     ; Add to it the second number
              MUL          ;
              
              STD PRODUCT       ; and store the sum
              SWI                ; break to the monitor




           
           
           
           

;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
