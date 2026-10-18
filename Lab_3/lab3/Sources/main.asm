;------------------------------------------------------------
; COE528 Lab 3 
;
; Author:   Julian Reyes
; Due Date: 10/23/2026
;
;------------------------------------------------------------




;------------------------------------------------------------
;           Export Definitions
;------------------------------------------------------------
     
            XDEF Entry, _Startup            ; export 'Entry' symbol
            ABSENTRY Entry        ; for absolute assembly: mark this as application entry point



;------------------------------------------------------------
;           Hardware Include Files
;------------------------------------------------------------
		INCLUDE 'derivative.inc' 
		



;------------------------------------------------------------
;           Variable and Constant Definitions
;------------------------------------------------------------

ROMStart    EQU  $4000  ; absolute address to place my code/constant data

; Check if in serial Monitor or in EEBot
 ifdef _HCS12_SERIALMON
            ORG $3FFF - (RAMEnd - RAMStart)
 else
            ORG RAMStart
 endif

; **Definitions** 

LCD_DAT   EQU PORTB     ;LCDdataport,bits-PB7,...,PB0
LCD_CNTR  EQU PTJ       ;LCDcontrolport,bits-PJ7(E),PJ6(RS)
LCD_E     EQU.B $80     ;LCDE-signalpin
LCD_RS    EQU.B $40     ;LCDRS-signal pin    Also allows for byte sized constants







; code section
            ORG   ROMStart


;------------------------------------------------------------
;           Main Program 
;------------------------------------------------------------


Entry:
_Startup:

mainLoop:
  
            BRA mainLoop
;------------------------------------------------------------
;           Subroutine libraries
;------------------------------------------------------------

            INCLUDE 'lab2_LCD.asm'

 
 
;------------------------------------------------------------
;           Reset Vectors
;------------------------------------------------------------ 
 
            ORG   $FFFE
            DC.W  Entry           









