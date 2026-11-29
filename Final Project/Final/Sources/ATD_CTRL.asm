;*****************************************************************
; *               3/11/2026 - Julian Reyes - Coe528              *
; *              28/11/2026 - Edited by Karl Heaysman            *    
;*****************************************************************

; --------------------------------------------------------------
;       Subroutine Library for Analog to Digital control. 
;
; Note: Also Includes the following files. 
;       bcdtoasc.asm
;       b16todec.asm
;
; Required files for Main: 
;                           LCD_def.inc
;                           LCD_CTRL.asm
; --------------------------------------------------------------


;---------------------------------------------------------------------------
;               Initialize the ADC

initADC         MOVB #$80,ATDCTL2    ; Turn on ADC (ATDCTL2 @ $0082)
                LDY  #1              ; Wait for 50 us for ADC to be ready
                JSR  del_50us        ;    - " -
                MOVB #$20,ATDCTL3    ; 4 conversions on channel AN1 (ATDCTL3 @ $0083)
                MOVB #$97,ATDCTL4    ; 8-bit resolution, prescaler=48 (ATDCTL4 @ $0084)
                BSET ATDDIEN,$0C     ; configure pins AN03,AN02 as digital inputs
                RTS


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
            ORAA  NO_BLANK ;If it�s blank and�no-blank�isstillzero
            BNE   NOT_BLANK3

ISBLANK3    LDAA  #' ' ;Hundreds digitisblank
            STAA  HUNDREDS ;sostore aspace
            BRA   C_TENS ;andcheck the tensdigit

NOT_BLANK3  LDAA  HUNDREDS ;(similar to �ten_thousands�case)
            ORAA  #$30
            STAA  HUNDREDS
            LDAA  #$1
            STAA  NO_BLANK

C_TENS      LDAA  TENS ;Checkthetensdigit forblankness
            ORAA  NO_BLANK ;Ifit�sblankand�no-blank�isstillzero
            BNE   NOT_BLANK4

ISBLANK4    LDAA  #' ' ;Tensdigitisblank
            STAA  TENS ;sostore aspace
            BRA   C_UNITS ;andcheck the unitsdigit

NOT_BLANK4  LDAA  TENS ;(similar to �ten_thousands�case)
            ORAA  #$30
            STAA  TENS

C_UNITS     LDAA  UNITS ;Noblank checknecessary,converttoascii.
            ORAA  #$30
            STAA  UNITS

            RTS ;We're done
 