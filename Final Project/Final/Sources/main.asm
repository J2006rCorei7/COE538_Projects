;****************************************************************************
;*                 COE538 Final Project                                     *
;*        Due: 4/12/2026                                                    *
;*        Contributors: Mohammed Abdu, Karl Heaysman, Julian Reyes          *
;****************************************************************************

;___________________________________________________________________________________
;                                     Notes:                                       |
;                                                                                  |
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

TOP_LINE        RMB 20               ; Top line of display
                FCB NULL       	     ;  terminated by null

BOT_LINE        RMB 20               ; Bottom line of display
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
err_msg_dispatch    dc.b  "ERR: UNDEF STATE",0
err_msg_run_state   dc.b  "ERR: A&C != 1or0",0






; code section

                ORG $4000            ; Start of program text (FLASH memory)
;---------------------------------------------------------------------------
;               Initialization

Entry:
_Startup:                       
                LDS #$4000           ; Initialize the stack pointer
                CLI                  ; Enable interrupts
                
                JSR INIT             ; Initialize ports
                JSR initADC          ; Initialize the ATD
                JSR initLCD          ; Initialize the LCD
                JSR CLR_LCD_BUF      ; Write 'space' characters to the LCD buffer
                JSR CALIBRATE        ; Calibrate sensor thresholds

;---------------------------------------------------------------------------
;               Display Sensors

MAIN            JSR G_LEDS_ON        ; Enable the guider LEDs
                JSR READ_SENSORS     ; Read the 5 guider sensors
                JSR G_LEDS_OFF       ; Disable the guider LEDs
                JSR DISPLAY_SENSORS  ; and write them to the LCD
                LDY #6000            ; 300 ms delay to avoid
                JSR del_50us         ;  display artifacts
                BRA MAIN             ; Loop forever



; subrotine section

;---------------------------------------------------------------------------
;               Initialize ports

INIT            BCLR DDRAD,$FF       ; Make PORTAD an input (DDRAD @ $0272)
                BSET DDRA,$FF        ; Make PORTA an output (DDRA @ $0002)
                BSET DDRB,$FF        ; Make PORTB an output (DDRB @ $0003)
                BSET DDRJ,$C0        ; Make pins 7,6 of PTJ outputs (DDRJ @ $026A) 
                RTS


;---------------------------------------------------------------------------
;               Calibrate Sensors

; This routine runs on the first 4 front bumper taps.
; 1st tap: ALL WHITE (Put all the sensors above a white surface)
; 2nd tap: ALL BLACK (Put all the sensors above a black surface)
; 3rd tap: LEFT BLACK, RIGHT WHITE
; 4th tap: RIGHT BLACK, LEFT WHITE

; Passed: Nothing
; Returns: Individual Photoresistor Threshold Values in 
;          THRESHOLD_A
;          THRESHOLD_B
;          THRESHOLD_C
;          THRESHOLD_D
;          THRES_EF_LOW
;          THRES_EF_HIGH 
   
CALIBRATE       CLR CALIBRATE_STAGE           ; Reset Calibration Stage to 0
                JSR G_LEDS_ON                 ; Enable LEDs
                
WAIT_BUMP       BRSET PORTAD0, $04, WAIT_BUMP ; Wait for Front Bumper Tap
                                              
                LDAA CALIBRATE_STAGE          ; If equal to 0
                BEQ STAGE_ONE                 ; Go to First Stage
                CMPA #1                       ; If equal to 1 
                BEQ STAGE_TWO                 ; Go to Second Stage
                CMPA #2                       ; If equal to 2
                BEQ STAGE_THREE               ; Go to Third Stage
                BRA STAGE_FOUR                ; If none of the above, go to Fourth Stage
                
STAGE_ONE       JSR FIRST_BUMP                ; Go to First Bump SR
                MOVB #1, CALIBRATE_STAGE      ; Set Next Stage
                BRA RELEASE
                
STAGE_TWO       JSR SECOND_BUMP               ; Go to Second Bump SR
                MOVB #2, CALIBRATE_STAGE      ; Set Next Stage
                BRA RELEASE
                
STAGE_THREE     JSR THIRD_BUMP                ; Go to Third Bump SR
                MOVB #3, CALIBRATE_STAGE      ; Set Next Stage
                BRA RELEASE
                
STAGE_FOUR      JSR FOURTH_BUMP               ; Go to Fourth Bump SR
                MOVB #4, CALIBRATE_STAGE

RELEASE         BRCLR PORTAD0, $04, RELEASE   ; Wait for bumper release
                LDY #400                      ; Delay by 20ms for debouncing
                JSR del_50us
                JSR DISPLAY_CAL
                
                LDAA CALIBRATE_STAGE
                CMPA #4                       ; If we haven't passed Fourth Stage, loop again
                BNE WAIT_BUMP                 ; If we have passed Fourth Stage, move on
                
                LDY #60000
                JSR del_50us
                JSR CLR_LCD_BUF 
                JSR G_LEDS_OFF                ; Disable LEDs
                RTS                         
                

; Record ALL WHITE values temporarily in threshold RAM registers
FIRST_BUMP      JSR G_LEDS_ON        ; Enable the guider LEDs
                JSR READ_SENSORS     ; Read the 5 guider sensors
                JSR G_LEDS_OFF       ; Disable the guider LEDs
                MOVB SENSOR_BOW, THRESHOLD_A
                MOVB SENSOR_PORT, THRESHOLD_B
                MOVB SENSOR_MID, THRESHOLD_C
                MOVB SENSOR_STBD, THRESHOLD_D
                RTS

; Add ALL BLACK values to ALL WHITE values temporarily stored in RAM registers
; divide by 2 to get the average (Logical Shift Right once) 
; [CAN TURN THIS INTO A LOOP LATER]               
SECOND_BUMP     JSR G_LEDS_ON        ; Enable the guider LEDs
                JSR READ_SENSORS     ; Read the 5 guider sensors
                JSR G_LEDS_OFF 

                LDAB SENSOR_BOW
                CLRA 
                ADDB THRESHOLD_A
                ADCA #0
                LSRD
                STAB THRESHOLD_A
                
                LDAB SENSOR_PORT
                CLRA
                ADDB THRESHOLD_B
                ADCA #0
                LSRD
                STAB THRESHOLD_B
                
                LDAB SENSOR_MID
                CLRA
                ADDB THRESHOLD_C
                ADCA #0
                LSRD
                STAB THRESHOLD_C
                
                LDAB SENSOR_STBD
                CLRA
                ADDB THRESHOLD_D
                ADCA #0
                LSRD
                STAB THRESHOLD_D
                RTS
                
; Record Left Side Black, Right Side White value (the minimum). Then multiply
; by 1.33 to get minimum threshold. 
; First multiply measurement by 133, truncate, then divide by 100, 
; to avoid floating point calculations                               
THIRD_BUMP      JSR G_LEDS_ON        ; Enable the guider LEDs
                JSR READ_SENSORS     ; Read the 5 guider sensors
                JSR G_LEDS_OFF       ; Disable the guider LEDs
 
                LDAB SENSOR_LINE
                CLRA
                LDY #133
                EMUL
                LDX #100
                EDIV
                TFR Y,D
                STAB THRES_EF_LOW
                RTS
 
; Record Right Side Black, Left Side White value (the maximum). Then multiply
; by 0.67 to get maximum threshold. 
; First multiply measurement by 67, truncate, then divide by 100, 
; to avoid floating point calculations               
FOURTH_BUMP     JSR G_LEDS_ON        ; Enable the guider LEDs
                JSR READ_SENSORS     ; Read the 5 guider sensors
                JSR G_LEDS_OFF       ; Disable the guider LEDs
 
                LDAB SENSOR_LINE
                CLRA
                LDY #67
                EMUL
                LDX #100
                EDIV
                TFR Y,D
                STAB THRES_EF_HIGH
                RTS                

;---------------------------------------------------------------------------
;               Display Calibration Status

DISPLAY_CAL     LDX  #CAL_TOP_TXT         ; Load fixed labels into the buffers
                LDY  #TOP_LINE
                JSR  STRCPY
                LDX  #CAL_BOT_TXT
                LDY  #BOT_LINE
                JSR  STRCPY

                LDAA CALIBRATE_STAGE      ; Stage as one ASCII digit
                ADDA #'0'
                STAA TOP_LINE+6

                LDAA THRESHOLD_A
                JSR  BIN2ASC
                STD  TOP_LINE+10
                LDAA THRESHOLD_B
                JSR  BIN2ASC
                STD  TOP_LINE+15

                LDAA THRESHOLD_C
                JSR  BIN2ASC
                STD  BOT_LINE+2
                LDAA THRESHOLD_D
                JSR  BIN2ASC
                STD  BOT_LINE+7
                LDAA THRES_EF_LOW
                JSR  BIN2ASC
                STD  BOT_LINE+12
                LDAA THRES_EF_HIGH
                JSR  BIN2ASC
                STD  BOT_LINE+17

                LDAA #CLEAR_HOME          ; Same LCD update as DISPLAY_SENSORS
                JSR  cmd2LCD
                LDY  #40
                JSR  del_50us
                LDX  #TOP_LINE
                JSR  putsLCD
                LDAA #LCD_SEC_LINE
                JSR  LCD_POS_CRSR
                LDX  #BOT_LINE
                JSR  putsLCD
                RTS

CAL_TOP_TXT     FCC  'STAGE:0 A:00 B:00   '   ; 20 chars
                FCB  NULL
CAL_BOT_TXT     FCC  'C:00 D:00 L:00 H:00 '   ; 20 chars
                FCB  NULL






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
                
CASE_C0_A0      LDAA    PR_D                     
                BEQ     CASE_C0_D0              ; If D=1,
                JSR     RIGHT_TURN_START        ;  Right to rejoin track
                JMP     LOGIC_EXIT              ;  and exit
                                      
CASE_C0_D0      LDAA    PR_B                     
                BEQ     CASE_C0_B0              ; If B=1,
                JSR     LEFT_TURN_START         ;  Left to rejoin track
                JMP     LOGIC_EXIT              ;  and exit
                
CASE_C0_B0      LDAA    PR_EF                     
                CMPA    #1                        
                BNE     CASE_C0_EF_NOT1         ; If EF=1,
                JSR     RIGHT_TURN_START        ;  Right to rejoin track
                JMP     LOGIC_EXIT              ;  and exit
                        
CASE_C0_EF_NOT1 LDAA    PR_EF
                CMPA    #-1
                BNE     CASE_C0_EF_0            ; If EF=-1       
                JSR     LEFT_TURN_START         ;  Left to rejoin track
                JMP     LOGIC_EXIT              ;  and exit       
                
CASE_C0_EF_0    LDAA    PR_EF                   ; If EF!=0
                BNE     LOGIC_ERROR             ;  throw error
                JSR     REV_START               ; Else reverse <--------------------------- SUBJECT TO CHANGE
                JMP     LOGIC_EXIT              ;  and exit
                                                                        
;               Case A=0,C=1 | T,L-Junc, S turn, or dead end                
C_NOT_ZERO      LDAA    PR_A                    ; If A=0, At junction or S turn
                BNE     A_NOT_ZERO              ;  Must turn left, right, or 180
                
                LDAA    PR_D                    
                BEQ     CASE_C1_D0              ; If D=1
                JSR     RIGHT_TURN_START        ;  Right on T or L junctions
                JMP     LOGIC_EXIT              ;  and exit
                
CASE_C1_D0      LDAA    PR_B
                BEQ     CASE_C1_B0              ; If B=1                    
                JSR     LEFT_TURN_START         ;  Left on T or L junctions
                JMP     LOGIC_EXIT              ;  and exit
                
               
CASE_C1_B0      LDAA    PR_EF                   
                CMPA    #1                        
                BNE     CASE_C1_EF_NOT1         ; If EF=1, 
                JSR     S_RIGHT_TURN_START      ;  S_Right on S paths or to straighten out
                JMP     LOGIC_EXIT              ;  and exit
                  
CASE_C1_EF_NOT1 LDAA    PR_EF
                CMPA    #-1   
                BNE     CASE_C1_EF_0            ; If EF=-1,    
                JSR     S_LEFT_TURN_START       ;  S_Left on S paths or to straighten out
                JMP     LOGIC_EXIT              ;  and exit
                
CASE_C1_EF_0    LDAA    PR_EF                   ; If EF!=0
                BNE     LOGIC_ERROR             ;  throw error
                JSR     TURN_180_START          ; Else turn 180 degrees on a dead end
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
                JSR     starOff
                JSR     portOff
                RTS


INIT_IDLE       ; Change state to Idle (No actual changes from stop)
                NOP
                RTS


INIT_RUN        ; Turn on Motors (FWD)
                JSR     starFWD
                JSR     portFWD
                JSR     starOn
                JSR     portOn
                RTS        

;---------------------------------------------------------------------------
;                   Motor Control Subroutines (Temporary) <-------------------------------------------------------
                
FWD_START           BRA     INIT_RUN          ; SR just turns on motors in FWD
                    LDY     #2000             ; Go FWD for 100ms
                    JSR     del_50us          ;     "
                    RTS   
                
REV_START           JSR     starREV           
                    JSR     portREV
                    LDY     #2000             ; Go REV for 100ms
                    JSR     del_50us          ;     "
                    RTS
                
LEFT_TURN_START     JSR     starREV
                    JSR     portFWD
                    LDY     #10000            ; Turn Left for 500ms
                    JSR     del_50us          ;     "
                    RTS 
                
RIGHT_TURN_START    JSR     starFWD
                    JSR     portREV           
                    LDY     #10000            ; Turn Right for 500ms
                    JSR     del_50us          ;     "
                    RTS      
                
TURN_180_START      JSR     starREV
                    JSR     portREV
                    LDY     #5000             ; REV for 250ms
                    JSR     del_50us          ;     "
                    JSR     portFWD
                    LDY     #20000            ; Turn Right for 1s
                    JSR     del_50us
                    RTS
                  
S_LEFT_TURN_START   JSR     starREV
                    JSR     portFWD
                    LDY     #2000            ; Turn Left for 100ms
                    JSR     del_50us          ;     "
                    RTS     
                
S_RIGHT_TURN_START  JSR     starFWD
                    JSR     portREV           
                    LDY     #2000            ; Turn Right for 100ms
                    JSR     del_50us          ;     "
                    RTS                   
                

;---------------------------------------------------------------------------
;               FILLER NAMES TO TEST IF CODE COMPILES

UPDATE_DISPLAY
; UPDATE_DISPLAY MUST:
;   - blink an alive indicator (flip bit)
;   - readout battery voltage
;   - current state (For now just STOP, IDLE, RUN)
;   - Photoresistor readings (can be the avg or current reading, whichever is more convenient)


SENSOR_ROUTINE
; Read Photoresistors
; average values
; convert from bytes to 1,0 for A-D, 1,0,-1 for EF
                
                
;---------------------------------------------------------------------------
;               Subroutine Libraries                                        

                INCLUDE 'LCD_CTRL.asm'
                INCLUDE 'ATD_CTRL.asm'
                INCLUDE 'Motor_CTRL.asm'
                INCLUDE 'Guider_CTRL.asm'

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