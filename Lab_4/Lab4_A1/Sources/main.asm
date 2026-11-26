;------------------------------------------------------------
; COE528 Lab 4 
;
; Author:   Julian Reyes
; Due Date: 10/27/2026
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

LCD_DAT   EQU PORTB       ;LCDdataport,bits-PB7,...,PB0
LCD_CNTR  EQU PTJ         ;LCDcontrolport,bits-PJ7(E),PJ6(RS)
LCD_E     EQU $80         ;LCDE-signalpin
LCD_RS    EQU $40         ;LCDRS-signal pin  



;------------------------------------------------------------
;           Main Program 
;------------------------------------------------------------


Entry:
_Startup:
          BSET DDRA,%00000011
          BSET DDRT,%00110000
          LDY #10





mainLoop:
          
          JSR STARFWD
          JSR PORTFWD
          
          JSR STARON
          JSR PORTON
          
          JSR del_50us
          
          JSR STARREV
          JSR PORTREV
          
          JSR del_50us
          
          JSR STAROFF
          JSR PORTOFF
          
          JSR del_50us

          
          
          
          
          JMP mainLoop



;------------------------------------------------------------
;           Subroutine libraries
;------------------------------------------------------------

            INCLUDE 'lab2_LCD.asm'

            ; File Subroutines

STARON      LDAA  PTT
            ORAA  #%00100000
            STAA  PTT
            RTS

STAROFF     LDAA  PTT
            ANDA  #%11011111
            STAA  PTT
            RTS

PORTON      LDAA  PTT
            ORAA  #%00010000
            STAA  PTT 
            RTS
            
PORTOFF     LDAA  PTT
            ANDA  #%11101111
            STAA  PTT
            RTS
            

STARFWD     LDAA  PORTA
            ANDA  #%11111101
            STAA  PORTA
            RTS
            
STARREV     LDAA  PORTA
            ORAA  #%00000010
            STAA  PORTA
            RTS 



PORTFWD     LDAA  PORTA
            ANDA  #%11111110
            STAA  PORTA
            RTS
            
PORTREV     LDAA  PORTA
            ORAA  #%00000001
            STAA  PORTA
            RTS




;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
