;*****************************************************************
; *                        fix later 
;*****************************************************************

; export symbols
            XDEF Entry, _Startup            ; export 'Entry' symbol
            ABSENTRY Entry        ; for absolute assembly: mark this as application entry point



; Include derivative-specific definitions 
		INCLUDE 'derivative.inc' 

ROMStart    EQU  $4000  ; absolute address to place my code/constant data

; variable/data section

; ifdef _HCS12_SERIALMON
         
         org $3100
         
         
         ;   ORG $3FFF - (RAMEnd - RAMStart) ; Predefined locations
            ; RAMStart = $0400
            ; RAMEnd   = $1FFF
            ; Would start at $2400 if serial monitor
 ;else
  ;          ORG RAMStart  ; Will start at $0400 if no SerialMON
 ;endif
            

; Define memory locations (allocated one byte)

mem1        RMB 1              ; $2400 should be location  +1 after
mem2        RMB 1
mem3        RMB 1
mem4        RMB 1
mem5        RMB 1



; User Data definitions .
LCD_DAT     EQU     PTS         ; Set port defininitions for port P (LCD Data)
LCD_CNTR    EQU     PORTE       ; LCD control port E, Pins PE7(RS), PE4 (E/Enable)
LCD_E       EQU     $10         ; LCD Enable signal, pin PE4
LCD_RS      EQU     $80         ; LCD Reset signal, pin PE7



; code section
            ORG   ROMStart
Entry:

_Startup:
; Init Stack 

            LDS   #$4000 
            jsr   initLCD

; Begin program here

MainLoop    jsr   clrLCD          ; Clear LCD and home cursor 
            
            
            ldx   #msg1           ; assign to acc X
            jsr   putsLCD         ; Display
            
            
            LDAA  $3000
            jsr   leftHLF
            STAA  mem1
  
            ldaa  $3000                                                              
            jsr   rightHLF
            STAA  mem2
            
            ldaa  $3001
            jsr   leftHLF
            STAA  mem3
            
            ldaa  $3001
            jsr   rightHLF
            STAA  mem4
            
            ldaa  #$00
            STAA  mem5
            
            Ldx   #mem1
            jsr   putsLCD
            
            LDY   #20000       ; one second delay
            jsr   del_50us
            bra   MainLoop


msg1        dc.b "Hello World! ",0 ; setmsg /w null term


; Subroutines.


; RS - Register Select
    ; Defines if we write to IR or DR (on or off to select)
; IR - Instruction Register
    ; Stores Instruction Code (i.e. Display clear, cursor shift, etc.)
; DR - Data Register
    ; Stores data for read operation to the display.




;*****************************************************************
;* Initalization of the LCD: 4-bit data width, 2-line display,   *                                                             
;* turn on display, cursor and blinking off. Shift cursor right. *                                                             
;*****************************************************************

initLCD     BSET  DDRS,%11110000      ; Configure PS7-4 for output. 
            BSET  DDRE,%10010000      ; Configure PE7 and 4 for output.
            LDY   #2000               ; Wait for LCD to be ready
            jsr   del_50us
            ldaa  #$28                ; set 4-bit data, 2-line display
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
            ldy   #40                 ; Wait until command is complete
            jsr   del_50us
            rts






;*********************************************************************
;* This function sends a command in accumulator A to the LCD         * 
;********************************************************************* 
cmd2LCD:    bclr  LCD_CNTR,LCD_RS ; Select the LCD IR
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

            ; Move lower bits to upper to write again. 
            ; Shift to left*
            
            lsla
            lsla
            lsla
            lsla 
            
            ;shift 4
            
            bset LCD_CNTR,LCD_E   ; Sets Enable pin high (starts data W)
            staa LCD_DAT          ; Send upper 4 bits to LCD (Lower ignored)
            bclr LCD_CNTR,LCD_E   ; Pull LCD E-signal low to finish write
            
            LDY #1                ; Add Delay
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
eloop:      LDX     #30          ;2 E-clk  - loop cycles start here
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


  
  
;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
