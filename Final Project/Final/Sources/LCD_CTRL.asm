;*****************************************************************
; *              10/9/2026 - Julian Reyes - Coe528               *
; *             28/11/2026 - Edited by Karl Heaysman             *
;*****************************************************************


; Subroutines.


; RS - Register Select
    ; Defines if we write to IR or DR (on or off to select)
; IR - Instruction Register
    ; Stores Instruction Code (i.e. Display clear, cursor shift, etc.)
; DR - Data Register
    ; Stores data for read operation to the display.


; NOTE: The following below is required to be in definitions
; You could also include "LCD_def.inc"
;-----------------------------------------------------------
;LCD_DAT     EQU   PORTB       ; LCDdataport,bits-PB7,...,PB0
;LCD_CNTR    EQU   PTJ         ; LCDcontrolport,bits-PJ7(E),PJ6(RS)
;LCD_E       EQU   $80         ; LCDE-signalpin
;LCD_RS      EQU   $40         ; LCDRS-signal pin  
;-----------------------------------------------------------



;*****************************************************************
;* Initalization of the LCD: 4-bit data width, 2-line display,   *                                                             
;* turn on display, cursor and blinking off. Shift cursor right. *                                                             
;*****************************************************************

;---------------------------------------------------------------------------
;     Routines to control the Liquid Crystal Display

;---------------------------------------------------------------------------
;               Initialize the LCD

initLCD         BSET DDRB,$FF          ; Make PORTB an output (DDRB @ $0003)
                BSET DDRJ,$C0          ; Make pins 7,6 of PTJ outputs (DDRJ @ $026A) 
                LDY  #2000             ; Wait 100 ms for LCD to be ready
                JSR  del_50us          ;       "
                LDAA #INTERFACE        ; Set 8-bit data, 2-line display, 5x8 font
                JSR  cmd2LCD           ;       "
                LDAA #CURSOR_OFF       ; Display on, cursor off, blinking off
                JSR  cmd2LCD           ;       "
                LDAA #SHIFT_OFF        ; Move cursor right (address increments, no char. shift)
                JSR  cmd2LCD           ;       "
                LDAA #CLEAR_HOME       ; Clear the display and home the cursor
                JSR  cmd2LCD           ;       "
                LDY  #40               ; Wait 2 ms until "clear display" command is complete
                JSR  del_50us          ;       "
                RTS               

           
            

;---------------------------------------------------------------------------
;               Clear display and home cursor                                     * 

clrLCD      ldaa  #$01                ; Clear Cursor and return to home position
            jsr   cmd2LCD
            ldy   #50                 ; Wait until command is complete
            jsr   del_50us
            rts






;---------------------------------------------------------------------------
;               Send a command in accumulator A to the LCD

cmd2LCD         BCLR LCD_CNTR,LCD_RS   ; Select the LCD Instruction register
                JSR  dataMov           ; Send data to IR or DR of the LCD
                RTS   	      

;---------------------------------------------------------------------------
;               Send a character in accumulator in A to LCD

putcLCD	        BSET LCD_CNTR,LCD_RS   ; select the LCD Data register
                JSR  dataMov           ; send data to IR or DR of the LCD
                RTS
                
;---------------------------------------------------------------------------
;               Send a NULL-terminated string pointed to by X

putsLCD	        LDAA 1,X+              ; get one character from the string
                BEQ  donePS	           ; reach NULL character?
                JSR  putcLCD
                BRA  putsLCD
donePS          RTS

;---------------------------------------------------------------------------
;               Send data to the LCD IR or DR depending on the RS signal

dataMov         BSET LCD_CNTR,LCD_E    ; pull the LCD E-sigal high
                STAA LCD_DAT           ; send the 8 bits of data to LCD
                NOP
                NOP
                NOP
                BCLR LCD_CNTR,LCD_E    ; pull the E signal low to complete the write operation
	      
                LDY	 #1    	           ; adding this delay will complete the internal
                JSR	 del_50us          ; operation for most instructions
                RTS    

;---------------------------------------------------------------------------
;               Position the Cursor

; This routine positions the display cursor in preparation for the writing
;  of a character or string.
; For a 20x2 display:
; The first line of the display runs from 0 .. 19.
; The second line runs from 64 .. 83.
 
; The control instruction to position the cursor has the format
;            1aaaaaaa
; where aaaaaaa is a 7 bit address.

; Passed:   7 bit cursor Address in ACCA
; Returns:  Nothing
; Side Effects: None

LCD_POS_CRSR    ORAA #%10000000        ; Set the high bit of the control word
                JSR  cmd2LCD           ;  and set the cursor address    
                RTS 

;---------------------------------------------------------------------------
;               50 Microsecond Delay

del_50us        PSHX                   ; (2 E-clk) Protect the X register 
eloop           LDX #300               ; (2 E-clk) Initialize the inner loop counter
iloop           NOP                    ; (1 E-clk) No operation
                DBNE  X,iloop          ; (3 E-clk) If the inner cntr not 0, loop again
                DBNE  Y,eloop          ; (3 E-clk) If the outer cntr not 0, loop again
                PULX                   ; (3 E-clk) Restore the X register
                RTS                    ; (5 E-clk) Else return
                
;---------------------------------------------------------------------------
;               Binary to ASCII

; Converts an 8 bit binary value in ACCA to the equivalent ASCII character 2
;  character string in accumulator D
; Uses a table-driven method rather than various tricks.

; Passed: Binary value in ACCA
; Returns: ASCII Character string in D
; Side Fx: ACCB is destroyed

HEX_TABLE       FCC '0123456789ABCDEF' ; Table for converting values

BIN2ASC         PSHA                   ; Save a copy of the input number on the stack
                TAB                    ;  and copy it into ACCB
                ANDB #%00001111        ; Strip off the upper nibble of ACCB
                CLRA                   ; D now contains 000n where n is the LSnibble
                ADDD #HEX_TABLE        ; Set up for indexed load
                XGDX                
                LDAA 0,X               ; Get the LSnibble character

                PULB                   ; Retrieve the input number into ACCB
                PSHA                   ; and push the LSnibble character in its place
                RORB                   ; Move the upper nibble of the input number
                RORB                   ;  into the lower nibble position.
                RORB
                RORB 
                ANDB #%00001111        ; Strip off the upper nibble
                CLRA                   ; D now contains 000n where n is the MSnibble 
                ADDD #HEX_TABLE        ; Set up for indexed load
                XGDX                                                               
                LDAA 0,X               ; Get the MSnibble character into ACCA
                PULB                   ; Retrieve the LSnibble character into ACCB
                RTS
                
;*******************************************************************
;* Older 4-bit Binary to ASCII                                     *
;*******************************************************************  

; In essence, left HLF shifts the nibble data to the right, only 
; giving us the lower half to work with. 

; Since the LCD only needs a 4bit input, we don't need the other
; half of Acc A. 

; We have the shift command because inputs can sometimes be in 
; the left side of the accumulator byte. (i.e. the keypad)





leftHLF     LSRA                  ; Logical bit shift data to right
            LSRA
            LSRA
            LSRA
rightHLF    ANDA    #$0F          ; Mask top half of Accumulator
            ADDA    #$30          ; Convert to Ascii
            CMPA    #$39          ; Compare Acc A Against Value $39
            BLE     out           ; Branch if less than or equal to $39
            ; In other words, if it's a number, go to RTS label.
            
            ADDA    #$07          ; Convert Hex to A-F by adding to A
out         RTS                   ; End.