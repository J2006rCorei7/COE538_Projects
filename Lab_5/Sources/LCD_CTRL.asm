;*****************************************************************
; *              10/9/2026 - Julian Reyes - Coe528               *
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

initLCD     BSET  DDRB,%11111111      ; Configure PB7-0 for output. 
            BSET  DDRJ,%11000000      ; Configure PJ7 and 6 for output.  (addrss of J is 16 bits)
            LDY   #2000               ; Wait for LCD to be ready
            jsr   del_50us
            ldaa  #$38                ; set 8-bit data, 2-line display
            jsr   cmd2LCD              
            ldaa  #$0C                ; display on, cursor off, blinking off
            jsr   cmd2LCD
            ldaa  #$06                ; move cursor right after entering a character 
            jsr   cmd2LCD
            LDY   #00
            rts
            
           
           
           
           
            

;*********************************************************************
;* Clear display and home cursor                                     * 
;********************************************************************* 
clrLCD      ldaa  #$01                ; Clear Cursor and return to home position
            jsr   cmd2LCD
            ldy   #50                 ; Wait until command is complete
            jsr   del_50us
            rts






;*********************************************************************
;* This function sends a command in accumulator A to the LCD         * 
;********************************************************************* 
cmd2LCD:    bclr  LCD_CNTR,LCD_RS ; Select the LCD IR
            ; "LOW(<oper>)" Returns the lower byte of the address 
            ; See S12(X) Assembler Manual (NXP.com) Page 243
            jsr   dataMov         ; Send Data to IR
            rts





;*********************************************************************
;* This function outputs a NULL-terminated string pointed to by X    * 
;********************************************************************* 
putsLCD     ldaa  1,X+            ; Get one char from the string
            beq   donePS          ; Reach Null char? (If yes branch to donePS)
            JSR   putcLCD        ; If not at null, send char to LCD.
            BRA   putsLCD
donePS      RTS



;*********************************************************************
;* This Function outputs the character in accumulator A to LCD       * 
;********************************************************************* 
putcLCD     BSET  LCD_CNTR,LCD_RS  ; Select the LCD Data Register (DR)
            JSR   dataMov         ; Send Data to DR
            RTS



;*********************************************************************
;* This Function Sends data to the LCD IR or DR depending on the RS  * 
;*********************************************************************  

; LCD only reads Most Significant Nibble (MSN). Lower bits are ignored. 

dataMov     bset LCD_CNTR,LCD_E   ; Sets Enable pin high (starts data W)
            staa LCD_DAT          ; Send upper 4 bits to LCD (Lower ignored)
            bclr LCD_CNTR,LCD_E   ; Pull LCD E-signal low to finish write

            
            
            LDY #2                ; Add Delay
            JSR del_50us          ; Jump to delay Subroutine
            rts                   ; End Subroutine


                
;*******************************************************************
;* Binary to ASCII                                                 *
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
  

;*******************************************************************
;*          ([Y] x 50us)-delay subroutine. E-clk=41,67ns.          *
;*******************************************************************
; One set of PSHA and PULA is 5 E-clk cycles
; The E loop executes 30 times so we would roughly need an extra total 40 cycles. 
; In the example code, the total cycles is 17 in the loop.

del_50us:   PSHX                  ;2 E-clk        
eloop:      LDX     #50           ;2 E-clk  - loop cycles start here
iloop:      PSHA                  ;2 E-clk
            PULA                  ;3 E-clk
            PSHA                  ;2 E-clk  - push A to stack 
            PULA                  ;3 E-clk  - pull from stack to A
            PSHA                  ;2 E-clk
            PULA                  ;3 E-clk
            PSHA                  ;2 E-clk
            PULA                  ;3 E-clk
            PSHA                  ;2 E-clk
            PULA                  ;3 E-clk
            PSHA                  ;2 E-clk
            PULA                  ;3 E-clk
            NOP                   ;1 E-clk   - useless here
            
            DBNE X, iloop         ;3 E-clk    - Loop ends here.
            DBNE Y, eloop         ;3 E-clk
            PULX                  ;3 E-clk
            RTS                   ;5 E-clk
            
            ; Total loop Cycles 40.
            ; Resulting time 50us.


  

