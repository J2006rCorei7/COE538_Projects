;------------------------------------------------------------
; COE528 Lab 5 
;
; Author:   Julian Reyes
; Due Date: 11/13/2026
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
		INCLUDE 'LCD_def.inc'
		
		

		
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





; ------------- Definitions ------------- 

; BCD
TEN_THOUS:    RMB   1 ;10,000 digit
THOUSANDS:    RMB   1 ;1,000digit
HUNDREDS:     RMB   1 ;100digit
TENS:         RMB   1 ;10digit
UNITS:        RMB   1 ;1digit
NO_BLANK:     RMB   1 ;Usedin ï¿½leadingzeroï¿½blankingbyBCD2ASC
BCD_SPARE:    RMB   2

; Counter 
TOF_COUNTER   DS.B  1           ; Overflow Counter

; Current State
CRNT_STATE    RMB   1

; Definitions of the various states
START         EQU   0
FWD           EQU   1
REV           EQU   2
ALL_STP       EQU   3
FWD_TRN       EQU   4
REV_TRN       EQU   5

; Driving Intervals 
FWD_INT       EQU   69 ; 3 second delay (at 23Hz) 
REV_INT       EQU   69 ; 3 second delay (at 23Hz) 
FWD_TRN_INT   EQU   46 ; 2 second delay (at 23Hz) 
REV_TRN_INT   EQU   46 ; 2 second delay (at 23Hz)  

; Driving Time
T_FWD         DS.B  1
T_REV         DS.B  1
T_FWD_TRN     DS.B  1
T_REV_TRN     DS.B  1














;------------------------------------------------------------
;           Main Program 
;------------------------------------------------------------

; code section
            ORG   ROMStart

Entry:
_Startup:
            ; initaliztations 
            LDS     #$4000
            SEI                     ; Disable Maskable Interrupts
            CLR     TOF_COUNTER     ;     This is done to prevent the timer from running before its set to zero
            
            JSR   initLCD
            JSR   initAD
            JSR   clrLCD
            JSR   initMotor
            
            JSR     ENABLE_TOF      ; Initialze TOF
            CLI 

            LDX   #msg1       
            jsr   putsLCD
            LDAA  #$C0
            jsr   cmd2LCD
            LDX   #msg2
            jsr   putsLCD
            
            MOVB    #ALL_STP, CRNT_STATE
            



mainLoop:                   ; Beginning of Main Loop
            JSR     UPDT_DISPL
            LDAA    CRNT_STATE
            JSR     DISPATCHER


            JMP     mainLoop    ; End of Main loop



; --------------- Messages ---------------
msg1        dc.b    "Battery Volt ",0
msg2        dc.b    "State ",0
tab         dc.b    "START  ",0
            dc.b    "FWD    ",0
            dc.b    "REV    ",0
            dc.b    "ALL_STP",0
            dc.b    "FWD_TRN",0
            dc.b    "REV_TRN",0
            



;------------------------------------------------------------
;           Subroutine libraries
;------------------------------------------------------------

            INCLUDE 'LCD_CTRL.asm'
            INCLUDE 'ATD_CTRL.asm'
            INCLUDE 'Motor_CTRL.asm'





;------------------------------------------------------------
;           Interrupt Service Routines
;------------------------------------------------------------  

TOF_ISR     INC   TOF_COUNTER     ; Increment the overflow coutnter
            LDAA  #%10000000      ; Set AccA at 10000000 to sent to TOF flag (clears)
            STAA  TFLG2           ; Clr TOF flag
            RTI   




;------------------------------------------------------------
;                   Subroutines
;------------------------------------------------------------  

ENABLE_TOF  LDAA    #%10000100   
            STAA    TSCR1         ; Enable TCNT by setting bit 7
            
            STAA    TFLG2         ; Clear the TOF flag by writing to bit 7
            LDAA    #%10000100    ; Turn timer overflow interrupt on by setting bit 7
            STAA    TSCR2         ;      in TSCR2 and select prescale factor equal to 16
            RTS
            

DISABLE_TOF LDAA    #%00000100    ; Turn timer overflow interrupt off by clearing bit 7
            STAA    TSCR2         ;      in TSCR2 and leave prescale factor at 16
            RTS


;********************************************************************** 
;* State Dispatcher
;* 
;* This routine calls the appropriate state handler  
;*   based on the current state.
;* 
;* Input: Current state in ACCA * Returns: None
;* Clobbers: Everything
;********************************************************************** 



; State Dispatcher 
DISPATCHER        CMPA    #START ; If it’s the START state
                  BNE     NOT_START
                  JSR     START_ST ; then call the START routine 
                  JMP     DISP_EXIT ; and exit

NOT_START         CMPA    #FWD          ; Else if it’s the FORWARD state
                  BNE     NOT_FORWARD
                  JSR     FWD_ST ; then call the FORWARD routine 
                  JMP     DISP_EXIT ; and exit
            
NOT_FORWARD       CMPA    #REV ; Else if it’s the REVERSE state
                  BNE     NOT_REVERSE
                  JSR     REV_ST ; then call the REVERSE routine 
                  JMP     DISP_EXIT ; and exit

NOT_REVERSE       CMPA    #ALL_STP ; Else if it’s the ALL_STOP state
                  BNE     NOT_ALL_STOP
                  JSR     ALL_STP_ST ; then call the ALL_STOP routine 
                  JMP     DISP_EXIT ; and exit
            
NOT_ALL_STOP      CMPA    #FWD_TRN ; Else if it’s the FORWARD_TURN state
                  BNE     NOT_FORWARD_TURN
                  JSR     FWD_TRN_ST ; then call the FORWARD_TURN routine 
                  JMP     DISP_EXIT ; and exit
              
NOT_FORWARD_TURN  CMPA    #REV_TRN ; Else if it’s the REVERSE_TURN state
                  BNE     NOT_REVERSE_TURN
                  JSR     REV_TRN_ST ; then call the REVERSE_TURN state 
                  JMP     DISP_EXIT ; and exit

NOT_REVERSE_TURN  SWI ; Else the current state is not defined, so stop 
DISP_EXIT         RTS ; Exit from the state dispatcher




;****************************************************************
;*                     START STATE HANDLER
;* 
;*       Advances state to the FORWARD state if /FWD-BUMP.
;* 
;* Passed: Current state in ACCA 
;* Returns: New state in ACCA 
;* Clobbers: None
;****************************************************************

START_ST          BRCLR   PORTAD0,$04,NO_FWD ; If /FWD_BUMP
                  JSR     INIT_FWD ; Initialize the FORWARD state 
                  MOVB    #FWD,CRNT_STATE ; Go into the FORWARD state 
                  BRA     START_EXIT

NO_FWD            NOP ; Else 
START_EXIT        RTS ; return to the MAIN routine






;**************************************************************** 
;*               INITIALIZE ’FORWARD’ STATE
;* 
;* This routine is called whenever the ’FORWARD’ routine is entered. 
;* It turns both the motors ON
;* It initializes the alarm used in by the FORWARD state.
;*
;* Passed: Nothing 
;* Returns: Nothing 
;* Clobbers: None
;**************************************************************** 

INIT_FWD          ; Turn on the drive motors (if theyre off!)
                  JSR     starFWD
                  JSR     portFWD
                  JSR     starOn
                  JSR     portOn
                  LDAA    TOF_COUNTER ; Mark the fwd time Tfwd
                  ADDA    #FWD_INT 
                  STAA    T_FWD
                  RTS

;****************************************************************

INIT_REV          ; Turn on the drive motors (if theyre off!)
                  JSR     starREV
                  JSR     portREV
                  JSR     starOn
                  JSR     portOn
                  LDAA    TOF_COUNTER ; Mark the fwd time Tfwd
                  ADDA    #REV_INT 
                  STAA    T_REV
                  RTS
;****************************************************************              
INIT_ALL_STP      JSR     starOff
                  JSR     portOff
                  RTS              
                 
;****************************************************************
INIT_FWD_TRN      JSR     starREV
                  LDAA    TOF_COUNTER
                  ADDA    #FWD_TRN_INT
                  STAA    T_FWD_TRN
                  RTS

;****************************************************************
INIT_REV_TRN      JSR     starFWD
                  LDAA    TOF_COUNTER
                  ADDA    #REV_TRN_INT
                  STAA    T_REV_TRN
                  RTS



  
  
              
                  
;****************************************************************
ALL_STP_ST        BRSET   PORTAD0,$04,NO_START ; If FWD_BUMP
                  MOVB    #START, CRNT_STATE
                  BRA     ALL_STP_EXIT

NO_START          JSR     starOff
                  JSR     portOff
ALL_STP_EXIT      RTS



;****************************************************************
FWD_ST            BRSET   PORTAD0,$04,NO_REV_FWD
                  JSR     INIT_REV
                  MOVB    #REV, CRNT_STATE
                  BRA     FWD_EXIT

NO_REV_FWD        BRCLR   PORTAD0,$08, STP_FWD       
                  LDAA    TOF_COUNTER
                  CMPA    T_FWD
                  BNE     NO_FWD_TRN
                  JSR     INIT_FWD_TRN
                  MOVB    #FWD_TRN,CRNT_STATE
                  BRA     FWD_EXIT

STP_FWD           MOVB    #ALL_STP, CRNT_STATE
                  BRA     FWD_EXIT         
                  
                  
                  
                  
                  
                  
                  
NO_FWD_TRN        NOP
FWD_EXIT          RTS




;****************************************************************                  
REV_ST            LDAA    TOF_COUNTER
                  CMPA    T_REV
                  BNE     NO_REV_TRN
                  JSR     INIT_REV_TRN
                  MOVB    #REV_TRN,CRNT_STATE
                  BRA     REV_EXIT                

NO_REV_TRN        NOP
REV_EXIT          RTS

;****************************************************************
REV_TRN_ST        LDAA    TOF_COUNTER
                  CMPA    T_REV_TRN
                  BNE     NO_RWD_FT
                  JSR     INIT_FWD
                  MOVB    #FWD,CRNT_STATE
                  BRA     REV_TRN_EXIT
                  
NO_RWD_FT         NOP
REV_TRN_EXIT      RTS   


;**************************************************************** 
FWD_TRN_ST        LDAA    TOF_COUNTER
                  CMPA    T_FWD_TRN
                  BNE     NO_FWD_FT
                  JSR     INIT_FWD
                  MOVB    #FWD,CRNT_STATE
                  BRA     FWD_TRN_EXIT
                  
NO_FWD_FT         NOP
FWD_TRN_EXIT      RTS                  




;**************************************************************** 
UPDT_DISPL        MOVB    #$90,ATDCTL5
                  BRCLR    ATDSTAT0,$80,*
                  
                  LDAA    ATDDR0L
                  LDAB    #39
                  MUL
                  ADDD    #600
                  jsr     INT2BCD
                  jsr     BCD2ASC
            
            
                  LDAA    #$8D          ; Just after the message. 
                  JSR     cmd2LCD
                  
                  
                  LDAA    TEN_THOUS
                  JSR     putcLCD
                  LDAA    THOUSANDS
                  JSR     putcLCD
                  LDAA    #$2E   ; ascii for dot :P
                  JSR     putcLCD
                  LDAA    HUNDREDS
                  JSR     putcLCD
                  LDAA    TENS
                  JSR     putcLCD


                  LDAA    #$C6
                  JSR     cmd2LCD
                  
                  LDAB    CRNT_STATE
                  LSLB
                  LSLB
                  LSLB
                  LDX     #tab
                  ABX
                  JSR     putsLCD
                  




                  RTS





;**************************************************************
;*                 Interrupt Vectors                          *
;**************************************************************
            ORG   $FFFE
            DC.W  Entry           ; Reset Vector
   
            ORG   $FFDE
            DC.W  TOF_ISR
            
