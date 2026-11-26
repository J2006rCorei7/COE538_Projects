;------------------------------------------------------------
; COE538 Lab 4 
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

; LCD
LCD_DAT     EQU   PORTB       ; LCDdataport,bits-PB7,...,PB0
LCD_CNTR    EQU   PTJ         ; LCDcontrolport,bits-PJ7(E),PJ6(RS)
LCD_E       EQU   $80         ; LCDE-signalpin
LCD_RS      EQU   $40         ; LCDRS-signal pin  

; Timer
;TFLG2       EQU   $004F       ; MSB is the timer overflow flag
;TSCR1       EQU   $0046       ; Contains the TEN (Timer Enable Bit)
;TSCR2       equ   $004D       ; Contains the TOI (Timer overflow interrupt enable bit)
TOF_COUNTER DS.B  1           ; Overflow Counter
DT_DEMO     EQU   115         ; 5 Seconds
AT_DEMO     RMB   1




;------------------------------------------------------------
;           Main Program 
;------------------------------------------------------------
                                                                                                                    

            ORG   ROMStart 

Entry:
_Startup:
            LDS     #$4000
            SEI                     ; Disable Maskable Interrupts
            CLR     TOF_COUNTER     ;     This is done to prevent the timer from running before its set to zero
            
            ;JSR     initLCD
            ;JSR     clrLCD
            JSR     ENABLE_TOF      ; Initialze TOF
            CLI                     ; Enable Maskable Interrupts
          
            LDAA  TOF_COUNTER
            ADDA  #DT_DEMO
            STAA  AT_DEMO
          
CHK_DELAY   LDAA  TOF_COUNTER
            CMPA  AT_DEMO
            BEQ   STOP_HERE
            
           ; staa 0,X
           ; clr  1,X
          ;  jsr  putsLCD
            
            
            NOP
            BRA   CHK_DELAY
            
            
STOP_HERE   swi
            




 ;------------------------------------------------------------
;           Interrupt Service Routines
;------------------------------------------------------------  

TOF_ISR     INC   TOF_COUNTER     ; Increment the overflow coutnter
            LDAA  #%10000000      ; Set AccA at 10000000 to sent to TOF flag (clears)
            STAA  TFLG2           ; Clr TOF flag
            RTI      
    


;------------------------------------------------------------
;           Subroutine libraries
;------------------------------------------------------------

            INCLUDE 'lab2_LCD.asm'

            ; File Subroutines

ENABLE_TOF  LDAA    #%10000100   
            STAA    TSCR1         ; Enable TCNT by setting bit 7
            
            STAA    TFLG2         ; Clear the TOF flag by writing to bit 7
            LDAA    #%10000100    ; Turn timer overflow interrupt on by setting bit 7
            STAA    TSCR2         ;      in TSCR2 and select prescale factor equal to 16
            RTS
            
DISABLE_TOF LDAA    #%00000100    ; Turn timer overflow interrupt off by clearing bit 7
            STAA    TSCR2         ;      in TSCR2 and leave prescale factor at 16
            RTS
            



;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
            
            ORG   $FFDE
            DC.W  TOF_ISR
            
            

