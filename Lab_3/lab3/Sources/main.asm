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

LCD_DAT   EQU PORTB       ;LCDdataport,bits-PB7,...,PB0
LCD_CNTR  EQU PTJ         ;LCDcontrolport,bits-PJ7(E),PJ6(RS)
LCD_E     EQU $80         ;LCDE-signalpin
LCD_RS    EQU $40         ;LCDRS-signal pin  




;BCD_BUFFER  equ   *
TEN_THOUS   RMB   1 ;10,000 digit
THOUSANDS   RMB   1 ;1,000digit
HUNDREDS    RMB   1 ;100digit
TENS        RMB   1 ;10digit
UNITS       RMB   1 ;1digit
NO_BLANK    RMB   1 ;Usedin ’leadingzero’blankingbyBCD2ASC
BCD_SPARE   RMB   2



; code section
            ORG   ROMStart


;------------------------------------------------------------
;           Main Program 
;------------------------------------------------------------


Entry:
_Startup:

; initaliztations 
            lds   #$4000
            jsr   initLCD
            jsr   initAD
            JSR   clrLCD

            ; Beginning messages 
            
            LDX   #msg1       
            jsr   putsLCD
            LDAA  #$C0
            jsr   cmd2LCD
            LDX   #msg2
            jsr   putsLCD





; Using mainLoop rather than lbl from manual
mainLoop:   
            MOVB  #$90,ATDCTL5      ;r.just., unsign., sing.conv., mult., ch0, start conv.
            BRCLR ATDSTAT0,$80,*    ;wait until the conversion sequence is complete
            
            ; ATDDRn contains the results from the registers 
            
            LDAA  ATDDR4 + 1
            LDAB  #39
            MUL
            ADDD  #600
            
            
            jsr   INT2BCD
            jsr   BCD2ASC
            
            
            LDAA  #$8D          ; Just after the message. 
            JSR   cmd2LCD
            
            LDAA  TEN_THOUS
            JSR   putcLCD
            LDAA  THOUSANDS
            JSR   putcLCD
            LDAA  #$2E   ; ascii for dot :P
            JSR   putcLCD
            LDAA  HUNDREDS
            JSR   putcLCD
            LDAA  TENS
            JSR   putcLCD
            
            LDAA  #$CD
            JSR   cmd2LCD
            
            
            ; Bow and stern bumper code
            
        
            BRclr PORTAD0,$04,bowON ; mask: 0000 0100
            LDAA #$31   ; 1 in ascii
            bra bowOFF
bowON       LDAA #$30   ; 0 in ascii
bowOFF      JSR putcLCD

            LDAA  #$20
            JSR   putcLCD
            
            
            BRclr PORTAD0,$08,sternON ;mask: 0000 1000
            LDAA #$31
            bra sternOFF
sternON     LDAA #$30
sternOFF    JSR putcLCD
            
            
            
  
            JMP   mainLoop
            
            
msg1        dc.b  "Battery volt ",0 ;test case           
msg2        dc.b  "Sw status ",0 ; Secibd nessage  
 
            
;------------------------------------------------------------
;           Subroutine libraries
;------------------------------------------------------------

            INCLUDE 'lab2_LCD.asm'



; b16todec.asm 

INT2BCD  XGDX            ;Save the binary number into .X
         LDAA #0         ;Clear the BCD_BUFFER
         STAA TEN_THOUS
         STAA THOUSANDS
         STAA HUNDREDS
         STAA TENS
         STAA UNITS
         STAA BCD_SPARE
         STAA BCD_SPARE+1
*
         CPX #0          ;Check for a zero input
         BEQ CON_EXIT    ;and if so, exit
*
         XGDX            ;Not zero, get the binary number back to .D as dividend
         LDX #10         ;Setup 10 (Decimal!) as the divisor
         IDIV            ;Divide: Quotient is now in .X, remainder in .D
         ; ANDB #$0F       ;Clear high nibble of remainder
         STAB UNITS      ;and store it.
         CPX #0          ;If quotient is zero,
         BEQ CON_EXIT    ;then exit
*
         XGDX            ;else swap first quotient back into .D
         LDX #10         ;and setup for another divide by 10
         IDIV
         ;ANDB #$0F
         STAB TENS
         CPX #0
         BEQ CON_EXIT
*
         XGDX           ;Swap quotient back into .D
         LDX #10        ;and setup for another divide by 10
         IDIV
         ;ANDB #$0F
         STAB HUNDREDS
         CPX #0
         BEQ CON_EXIT
*
         XGDX           ;Swap quotient back into .D
         LDX #10        ;and setup for another divide by 10
         IDIV
         ;ANDB #$0F
         STAB THOUSANDS
         CPX #0
         BEQ CON_EXIT
*
         XGDX           ;Swap quotient back into .D
         LDX #10        ;and setup for another divide by 10
         IDIV
         ;ANDB #$0F
         STAB TEN_THOUS
*
CON_EXIT RTS            ;We're done the conversion
            
            
            
; bcdtoasc.asm


BCD2ASC     LDAA #0
            STAA NO_BLANK


C_TTHOU     LDAA TEN_THOUS
            ORAA NO_BLANK
            BNE  NOT_BLANK1

ISBLANK1    LDAA #' '
            STAA TEN_THOUS
            BRA C_THOU

NOT_BLANK1  LDAA TEN_THOUS
            ORAA #$30
            STAA TEN_THOUS
            LDAA #$1
            STAA NO_BLANK
*
C_THOU      LDAA THOUSANDS
            ORAA NO_BLANK
            BNE NOT_BLANK2

ISBLANK2    LDAA #' '
            STAA THOUSANDS
            BRA C_HUNS

NOT_BLANK2  LDAA  THOUSANDS
            ORAA  #$30
            STAA  THOUSANDS
            LDAA  #$1
            STAA  NO_BLANK

C_HUNS      LDAA  HUNDREDS ;Checkthehundredsdigitforblankness
            ORAA  NO_BLANK ;If it’s blank and’no-blank’isstillzero
            BNE   NOT_BLANK3

ISBLANK3    LDAA  #' ' ;Hundreds digitisblank
            STAA  HUNDREDS ;sostore aspace
            BRA   C_TENS ;andcheck the tensdigit

NOT_BLANK3  LDAA  HUNDREDS ;(similar to ’ten_thousands’case)
            ORAA  #$30
            STAA  HUNDREDS
            LDAA  #$1
            STAA  NO_BLANK

C_TENS      LDAA  TENS ;Checkthetensdigit forblankness
            ORAA  NO_BLANK ;Ifit’sblankand’no-blank’isstillzero
            BNE   NOT_BLANK4

ISBLANK4    LDAA  #' ' ;Tensdigitisblank
            STAA  TENS ;sostore aspace
            BRA   C_UNITS ;andcheck the unitsdigit

NOT_BLANK4  LDAA  TENS ;(similar to ’ten_thousands’case)
            ORAA  #$30
            STAA  TENS

C_UNITS     LDAA  UNITS ;Noblank checknecessary,converttoascii.
            ORAA  #$30
            STAA  UNITS

            RTS ;We’redone
 
 
 ; Initalization of Analog reader
 
initAD      MOVB  #$C0,ATDCTL2
            LDY   #22           ; Give a hot second to initalize
            JSR   del_50us
            MOVB  #$00,ATDCTL3
            MOVB  #$85,ATDCTL4
            BSET  ATDDIEN,$0C
            RTS
 
 
 
;------------------------------------------------------------
;           Reset Vectors
;------------------------------------------------------------ 
 
            ORG   $FFFE
            DC.W  Entry           









