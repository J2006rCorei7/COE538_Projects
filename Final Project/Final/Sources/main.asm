;****************************************************************************
;*                 COE538 Final Project                                     *
;*        Due: 4/12/2026                                                    *
;*        Contributors: Mohammed Abdu, Karl Heaysman, Julian Reyes          *
;****************************************************************************

;___________________________________________________________________________________
;                                     Notes:                                       |
; USING EEBOT: 31651                                                               |
; RAM space: $3800 - $3FFF                                                         |
; ROM space: $8000 - $BFFF, $C000 - $FFFF                                          |
;                                                                                  |
; Bumpers                                                                          |
;   0=Pressed, 1=Not Pressed                                                       |
;                                                                                  |
; Photoresistor O/P's                                                              |
;   A-D Lighter = Lower, 1byte                                                     |
;   E,F differential:                                                              |
;   ______________________________________                                         |
;     Left    |     Right     |     Value                                          |
;    Black    |     White     |     Lower                                          |
;    White    |     Black     |    Higher                                          |
;   ______________________________________                                         |
;                                                                                  |
;                                                                                  |
;                                                                                  |
; - Init                                                                           |
;   - Stack init                                                                   |
;   - LCD init                                                                     |
;   - ATD init                                                                     |
;   - Port DDR                                                                     |
;   -                                                                              |
;   - Calibrate Photoresistors                                                     |
;     - Press bumper once on white board & once on black board                     |
;                                                                                  |
; - Main Loop                                                                      |
;   - Sensor Input                                                                 |
;     - Bumpers                                                                    |
;     - Photo Resistors                                                            |
;       - Read Values                                                              |
;       - 1 or 0 If > threshold                                                    |
;       - FF or 0 or 1 for E,F                                                     |
;                                                                                  |
;   - Logic                                                                        |
;     - Output SR's                                                                |
;                                                                                  |
;   - Display                                                                      |
;     - State                                                                      |
;     - Alive LED                                                                  |
;     - Battery Voltage                                                            |
;     - Photoresistor Vals                                                         |
;     - Bumper Vals                                                                |
;                                                                                  |
; - End Loop                                                                       |
;___________________________________________________________________________________


; export symbols
            XDEF Entry, _Startup            ; export 'Entry' symbol
            ABSENTRY Entry        ; for absolute assembly: mark this as application entry point



; Includes 
		INCLUDE 'derivative.inc' 
    INCLUDE 'LCD_def.inc'
    INCLUDE 'ATD_def.inc'
    INCLUDE 'Guider_def.inc'





                
                        





; variable/data section

                ORG $3800
;---------------------------------------------------------------------------                
; Storage Registers (9S12C32 RAM space: $3800 ... $3FFF)

SENSOR_LINE     FCB $01              ; Storage for guider sensor readings
SENSOR_BOW      FCB $23              ; Initialized to test values
SENSOR_PORT     FCB $45
SENSOR_MID      FCB $67
SENSOR_STBD     FCB $89

SENSOR_NUM      RMB 1                ; The currently selected sensor

TOP_LINE        RMB 20               ; Bottom line of display
                FCB NULL             ;  terminated by null
                
BOT_LINE        RMB 20               ; Bottom line of display
                FCB NULL             ;  terminated by null
                
ASCII_LINE      FCC '00_00_00_00_00 '; ASCII for photoresistor readings
                FCB NULL             ;  terminated by null                     

CLEAR_LINE      FCC '                    '
                FCB NULL             ;  terminated by null
                
TEMP            RMB 1                ; Temporary location

; Calibration Variables
CALIBRATE_STAGE RMB 1                ; Calibration Stage (0-3)

; Individual Light Thresholds
THRESHOLD_A     RMB 1
THRESHOLD_B     RMB 1
THRESHOLD_C     RMB 1
THRESHOLD_D     RMB 1
THRES_EF_LOW    RMB 1
THRES_EF_HIGH   RMB 1

; Photoresistor vals
PR_A            RMB 1
PR_B            RMB 1
PR_C            RMB 1
PR_D            RMB 1
PR_EF           RMB 1

; BCD
TEN_THOUS       RMB 1
THOUSANDS       RMB 1
HUNDREDS        RMB 1
TENS            RMB 1
UNITS           RMB 1
NO_BLANK        RMB 1
BCD_SPARE       RMB 1

; Counter
TOF_COUNTER     RMB 1

; States
CURRENT_STATE   RMB 1
STOP            EQU 0
IDLE            EQU 1
RUN             EQU 2

MOTOR_STATE     RMB 1
NONE            EQU 3
FWD             EQU 4
REV             EQU 5
RTURN           EQU 6
LTURN           EQU 7
PI              EQU 8

tab             dc.b  "STP",0
                dc.b  "IDL",0
                dc.b  "RUN",0
                dc.b  "   ",0
                dc.b  "FWD",0
                dc.b  "REV",0
                dc.b  "RT ",0
                dc.b  "LT ",0
                dc.b  "180",0                

; Driving Intervals
FWD_INTERVAL    EQU 1   ; 5ms delay (at 23Hz)
REV_INTERVAL    EQU 1   ; 5ms delay (at 23Hz)
T180_INTERVAL   EQU 46  ; 2s  delay (at 23Hz)
LTURN_INTERVAL  EQU 23  ; 1s  delay (at 23Hz)
RTURN_INTERVAL  EQU 23  ; 1s  delay (at 23Hz)

; Driving Time
T_FWD           ds.b 1
T_REV           ds.b 1
T_180           ds.b 1     
T_LTURN         ds.b 1
T_RTURN         ds.b 1

; messages
msg_calibration     dc.b  "Waiting for Cal.",0
msg_battery         dc.b  "Bt ", 0
err_msg_dispatch    dc.b  "ERR: UNDEF STATE",0
err_msg_run_state   dc.b  "ERR: A&C != 1or0",0






; code section

                ORG $4000            ; Start of program text (FLASH memory)
;---------------------------------------------------------------------------
;               Initialization

Entry:
_Startup:                       
                LDS   #$4000              ; Initialize the stack pointer
                CLI                       ; Enable interrupts
                
                BCLR  DDRAD,$FF           ; Make PORTAD an input (DDRAD @ $0272)
                BSET  DDRA,$FF            ; Make PORTA an output (DDRA @ $0002)
                BSET  DDRB,$FF            ; Make PORTB an output (DDRB @ $0003)
                BSET  DDRJ,$C0            ; Make pins 7,6 of PTJ outputs (DDRJ @ $026A)
                BSET  DDRT,$40            ; Make MPU Alive pin output (DDRT @ $0242)
                 
                JSR   initMotor
                JSR   initADC             ; Initialize the ATD
                JSR   initLCD             ; Initialize the LCD
                JSR   CLR_LCD_BUF         ; Write 'space' characters to the LCD buffer
                JSR   CALIBRATE           ; Calibrate sensor thresholds
                LDAA  #$80
                JSR   cmd2LCD             ; Clear the Display
                LDX   #CLEAR_LINE         ;
                JSR   putsLCD
                MOVB  #STOP,CURRENT_STATE ; Initialize State to STOP
                
                LDAA  #$80                ;
                JSR   cmd2LCD             ; Display "Bt " for battery voltage
                LDX   #msg_battery        ;  performing this out of main loop
                JSR   putsLCD             ;  conserves E-Clk resources
                
;---------------------------------------------------------------------------
;               Main Loop                          
;   Each main loop Executes:                    
;     - Sensor Input                            
;     - Dispatcher & State Logic                
;     - Display                                 

MAIN_LOOP:
                JSR   SENSOR_ROUTINE            
                JSR   DISPATCHER          ; Run through all routines           
                JSR   UPDATE_DISPLAY      ;  then loop
                BRA   MAIN_LOOP                  
                 
;---------------------------------------------------------------------------
;               State Dispatcher                      
;   The Dispatcher does a case CMD to           
;   decide which state routine to execute       
;   per main loop cycle                         




DISPATCHER      LDAA    CURRENT_STATE

                CMPA    #RUN                    ; If State=RUN,
                BNE     NOT_RUN                 ;
                JSR     RUN_STATE               ;  then call the STOP routine
                JMP     DISPATCHER_EXIT         ;  and exit
          
NOT_RUN         CMPA    #STOP                   ; If State=STOP,
                BNE     NOT_STOP                ;  
                JSR     STOP_STATE              ;  then call the STOP routine
                JMP     DISPATCHER_EXIT         ;  and exit
                
NOT_STOP        CMPA    #IDLE                   ; If State=IDLE,
                BNE     NOT_IDLE                ;
                JSR     IDLE_STATE              ;  then call the IDLE routine
                JMP     DISPATCHER_EXIT         ;  and exit

NOT_IDLE:      ;Error Message                
                LDAA    #$C0
                JSR     cmd2LCD
                LDX     #err_msg_dispatch
                JSR     putsLCD                 ; Else state is undefined so stop
DISPATCHER_EXIT RTS     ;
                SWI     ; 

;---------------------------------------------------------------------------
;               Stop State Routine                   
;   The Stop State waits for the Front Bumper   
;   to be pressed to change states to IDLE      

STOP_STATE      BRSET   PORTAD0,$04,NO_STOP     ; If FWD_BUMP
                JSR     INIT_IDLE               ;  Initialize the IDLE state
                MOVB    #IDLE,CURRENT_STATE     ;  and go into the IDLE state
                BRA     STOP_EXIT
                
NO_STOP         NOP     ; Else
STOP_EXIT       RTS     ;  return to the dispatcher

;---------------------------------------------------------------------------
;               Idle State Routine                    
;   The Idle State waits for the Front Bumper   
;   to be unpressed to change states to RUN     

IDLE_STATE      BRCLR   PORTAD0,$04,NO_IDLE     ; If /FWD_BUMP
                JSR     INIT_RUN                ;  Initialize the RUN state
                MOVB    #RUN,CURRENT_STATE      ;  and go into the RUN state
                BRA     IDLE_EXIT
                
NO_IDLE         NOP     ; Else
IDLE_EXIT       RTS     ;  return to the dispatcher  

;---------------------------------------------------------------------------
;               Run State Routine                                          
;   The Run State executes the main logic of the EEBOT.              
;   It first checks the Bumpers to determine if the bot has hit a    
;   wall or is told to stop.                                         
;                                                                    
;   It then reads the photoresistors for the pathfinding logic.          
;   The PR logic operates off of 3 Primary Clauses:                  
;                                                                    
;     1) Photoresitor C reads 0, bot is off track                    
;     2) Photoresitor A reads 0 (C=1), bot is on track, but          
;         the bot cannot go straight forward                         
;     3) Photoresistor A and C read 1, bot is on track, and          
;         may continue forwards, or may make a turn at a junction    
;                                                                    
;     * Clause 1 works for the bot trying to find the track again.   
;     * Clause 2 works for the bot on T junctions, L junctions,      
;         S paths, or dead ends.                                                              
;     * Clause 3 works for the bot on T junctions or straight lines. 

RUN_STATE:

;               Bumper Logic                
BUMPER_LOGIC    BRSET   PORTAD0,$08,NO_REAR_BUMP ;If REAR_BUMP,   
                JSR     INIT_STOP               ;  Initialize the STOP state
                MOVB    #STOP,CURRENT_STATE     ;  and go into the STOP state
                JMP     LOGIC_EXIT

  
NO_REAR_BUMP    BRSET   PORTAD0,$04,NO_BUMPER   ; If FWD_BUMP,
                JSR     TURN_180_START          ;  turn 180 degrees
                JMP     LOGIC_EXIT              ;  and exit

;               Photresistor Logic
;               Case C=0    | Off Track
NO_BUMPER       LDAA    PR_C                    ; If C=0, Off Track,
                BNE     C_NOT_ZERO              ;  check other sensors
                
                    LDAA    PR_A                     
                    BEQ     CASE_C0_A0              ; If A=1, 
                    JSR     FWD_START               ;  FWD to rejoin track
                    JMP     LOGIC_EXIT              ;  and exit
                
CASE_C0_A0          LDAA    PR_D                     
                    BEQ     CASE_C0_D0              ; If D=1,
                    JSR     S_RIGHT_TURN_START      ;  Right to rejoin track
                    JMP     LOGIC_EXIT              ;  and exit
                                      
CASE_C0_D0          LDAA    PR_B                     
                    BEQ     CASE_C0_B0              ; If B=1,
                    JSR     S_LEFT_TURN_START       ;  Left to rejoin track
                    JMP     LOGIC_EXIT              ;  and exit
                
CASE_C0_B0          LDAA    PR_EF                     
                    CMPA    #1                        
                    BNE     CASE_C0_EF_NOT1         ; If EF=1,
                    JSR     S_RIGHT_TURN_START      ;  Right to rejoin track
                    JMP     LOGIC_EXIT              ;  and exit
                        
CASE_C0_EF_NOT1     LDAA    PR_EF
                    CMPA    #$FF
                    BNE     CASE_C0_EF_0            ; If EF=-1       
                    JSR     S_LEFT_TURN_START       ;  Left to rejoin track
                    JMP     LOGIC_EXIT              ;  and exit       
                
CASE_C0_EF_0        LDAA    PR_EF                   ; If EF!=0
                    BNE     LOGIC_ERROR             ;  throw error
                    JSR     S_RIGHT_TURN_START      ; Else Right Turn <--------------------------- SUBJECT TO CHANGE
                    JMP     LOGIC_EXIT              ;  and exit
                                                                        
;               Case A=0,C=1 | T,L-Junc, S turn, or dead end                
C_NOT_ZERO      LDAA    PR_A                    ; If A=0, At junction or S turn
                BNE     A_NOT_ZERO              ;  Must turn left, right, or 180
                
                    LDAA    PR_D                    
                    BEQ     CASE_C1_D0              ; If D=1
                    JSR     RIGHT_TURN_START        ;  Right on T or L junctions
                    JMP     LOGIC_EXIT              ;  and exit
                
CASE_C1_D0          LDAA    PR_B
                    BEQ     CASE_C1_B0              ; If B=1                    
                    JSR     LEFT_TURN_START         ;  Left on T or L junctions
                    JMP     LOGIC_EXIT              ;  and exit
                
               
CASE_C1_B0          LDAA    PR_EF                   
                    CMPA    #1                        
                    BNE     CASE_C1_EF_NOT1         ; If EF=1, 
                    JSR     S_RIGHT_TURN_START      ;  S_Right on S paths or to straighten out
                    JMP     LOGIC_EXIT              ;  and exit
                  
CASE_C1_EF_NOT1     LDAA    PR_EF
                    CMPA    #$FF   
                    BNE     CASE_C1_EF_0            ; If EF=-1,    
                    JSR     S_LEFT_TURN_START       ;  S_Left on S paths or to straighten out
                    JMP     LOGIC_EXIT              ;  and exit
                
CASE_C1_EF_0        LDAA    PR_EF                   ; If EF!=0
                    BNE     LOGIC_ERROR             ;  throw error
                    JSR     S_RIGHT_TURN_START      ; Else Right Turn <------------------------------ SUBJECT TO CHANGE
                    JMP     LOGIC_EXIT              ;  and exit
                                                        
;               CASE A=1,C=1 | T-Junc or FWD    
A_NOT_ZERO      LDAA    PR_A
                CMPA    #1
                BNE     LOGIC_ERROR
                
                    LDAA    PR_D                    ; If D=1,
                    BNE     RIGHT_TURN_START        ;  Right turn on T junction
                    BRA     FWD_START               ; Else FWD (even on left T junction)
                
;               Error Message                
LOGIC_ERROR     LDAA    #$C0
                JSR     cmd2LCD
                LDX     #err_msg_run_state
                JSR     putsLCD
                SWI     ; Error, A and C are neither 1 nor 0

LOGIC_EXIT      RTS;
                
;---------------------------------------------------------------------------
;               State Initializations

INIT_STOP       ; Turn off the drive motors
                JSR     allOff
                RTS


INIT_IDLE       ; Change state to Idle (No actual changes from stop)
                NOP
                RTS


INIT_RUN        ; Turn on Motors (FWD)
                JSR     starFWD
                JSR     portFWD
                JSR     allOn
                RTS        

;---------------------------------------------------------------------------
;                   Motor Control Subroutines (Temporary) <-------------------------------------------------------
                
FWD_START           JSR     INIT_RUN          ; SR just turns on motors in FWD
                    MOVB    #FWD,MOTOR_STATE  ;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #1000             ; Go FWD for 50ms
                    JSR     del_50us          ;     "
                    RTS   
                
REV_START           JSR     starREV           
                    JSR     portREV
                    MOVB    #REV,MOTOR_STATE  ;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #1000             ; Go REV for 50ms
                    JSR     del_50us          ;     "
                    RTS
                
LEFT_TURN_START     JSR     starFWD
                    JSR     portREV
                    MOVB    #LTURN,MOTOR_STATE;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #2000             ; Turn Left for 100ms
                    JSR     del_50us          ;     "
                    RTS 
                
RIGHT_TURN_START    JSR     starREV
                    JSR     portFWD           
                    MOVB    #RTURN,MOTOR_STATE;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #2000             ; Turn Right for 100ms
                    JSR     del_50us          ;     "
                    RTS      
                
TURN_180_START      JSR     starREV
                    JSR     portREV
                    MOVB    #PI,MOTOR_STATE   ;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #5000             ; REV for 250ms
                    JSR     del_50us          ;     "
                    JSR     portFWD
                    LDY     #10000            ; Turn Right for 500ms
                    JSR     del_50us
                    RTS
                  
S_LEFT_TURN_START   JSR     starFWD
                    JSR     portREV
                    MOVB    #LTURN,MOTOR_STATE;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #1000             ; Turn Left for 50ms
                    JSR     del_50us          ;     "
                    RTS     
                
S_RIGHT_TURN_START  JSR     starREV
                    JSR     portFWD           
                    MOVB    #RTURN,MOTOR_STATE;
                    JSR     DISPLAY_MOTOR     ;
                    LDY     #1000             ; Turn Right for 50ms
                    JSR     del_50us          ;     "
                    RTS                   
                


;---------------------------------------------------------------------------
;               Sensor Routine

SENSOR_ROUTINE
                JSR     G_LEDS_ON        ; Enable the guider LEDs
                JSR     READ_SENSORS     ;  Read the 5 guider sensors
                JSR     G_LEDS_OFF       ;  Disable the guider LEDs
                JSR     SENSE_TO_LOGIC   ; Turn the 8bit sensor values into boolean operators
                RTS


                
;---------------------------------------------------------------------------
;               Subroutine Libraries                                        

                INCLUDE 'LCD_CTRL.asm'
                INCLUDE 'ATD_CTRL.asm'
                INCLUDE 'Motor_CTRL.asm'
                INCLUDE 'Photo_Calibration.asm'
                INCLUDE 'floor_read.asm'
                INCLUDE 'Sensor2Logic.asm'
                INCLUDE 'Update_Display.asm'

;---------------------------------------------------------------------------
;               Interrupt Service Routines                                  

TOF_ISR         INC     TOF_COUNTER     ; Increment the overflow counter
                LDAA    #$80            ; Clear TOF flag
                STAA    TFLG2
                RTI                   

ENABLE_TOF      CLR     TOF_COUNTER     ; Clear TOF Counter
                LDAA    #%10000100   
                STAA    TSCR1           ; Enable TCNT by setting bit 7
            
                STAA    TFLG2           ; Clear the TOF flag by writing to bit 7
                LDAA    #%10000100      ; Turn timer overflow interrupt on by setting bit 7
                STAA    TSCR2           ;      in TSCR2 and select prescale factor equal to 16
                CLI                     ; end by enabling Interrupts
                RTS
            

DISABLE_TOF     SEI                     ; Begin by disabling Interrupts
                LDAA    #%00000100      ; Turn timer overflow interrupt off by clearing bit 7
                STAA    TSCR2           ;      in TSCR2 and leave prescale factor at 16
                RTS

;---------------------------------------------------------------------------
;               Interrupt Vectors

                ORG   $FFFE
                DC.W  Entry            ; Reset Vector
                
                ORG   $FFDE            
                DC.W  TOF_ISR