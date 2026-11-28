



;****************************************************************************
;*                 Karl Library Start                                       *
;****************************************************************************


;___________________________________________________________________________________
;                                     Notes:                                       |
                                                                                   |
; RAM space: $3800 - $3FFF                                                         |
; ROM space: $8000 - $BFFF, $C000 - $FFFF                                          |
                                                                                   |
; Bumpers                                                                          |
;   0=Pressed, 1=Not Pressed                                                       |
                                                                                   |
; Photoresistor O/P's                                                              |
;   A-D Lighter = Lower, 1byte                                                     |
;   E,F differential:                                                              |
;   ______________________________________                                         |
;     Left    |     Right     |     Value                                          |
;    Black    |     White     |     Lower                                          |
;    White    |     Black     |    Higher                                          |
;   ______________________________________                                         |
                                                                                   |
                                                                                   |
                                                                                   |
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





; UNCOMMENT THE FOLLOWING VARIABLES <----------------------------------------------------------------------

; states
;STOP    EQU     0
;IDLE    EQU     1
;RUN     EQU     2


; photoresistor vals
;PR_A    RMB     1
;PR_B    RMB     1
;PR_C    RMB     1
;PR_D    RMB     1
;PR_EF   RMB     1


; messages
;err_msg_dispatch    dc.b  "ERR: UNDEF STATE",0
;err_msg_run_state   dc.b  "ERR: A&C != 1or0",0


;************************************************
;*          MAIN LOOP                           *
;*  Each main loop Executes:                    *
;*    - Sensor Input                            *
;*    - Dispatcher & State Logic                *
;*    - Display                                 *
;************************************************

MAIN_LOOP:
                JSR   SENSOR_ROUTINE            
                JSR   DISPATCHER          ; Run through all routines           
                JSR   UPDATE_DISPLAY      ;  then loop
                BRA   MAIN_LOOP                  
                 

;************************************************
;*        STATE DISPATCHER                      *
;*  The Dispatcher does a case CMD to           *
;*  decide which state routine to execute       *
;*  per main loop cycle                         *
;************************************************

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
                JSR     putsLCD
                SWI     ; Else state is undefined so stop
DISPATCHER_EXIT RTS     ;


;************************************************
;*        STOP_STATE ROUTINE                    *
;*  The Stop State waits for the Front Bumper   *
;*  to be pressed to change states to IDLE      *
;************************************************

STOP_STATE      BRSET   PORTAD0,$04,NO_STOP     ; If FWD_BUMP
                JSR     INIT_IDLE               ;  Initialize the IDLE state
                MOVB    #IDLE,CURRENT_STATE     ;  and go into the IDLE state
                BRA     STOP_EXIT
                
NO_STOP         NOP     ; Else
STOP_EXIT       RTS     ;  return to the dispatcher


;************************************************
;*        IDLE_STATE ROUTINE                    *
;*  The Idle State waits for the Front Bumper   *
;*  to be unpressed to change states to RUN     *
;************************************************

IDLE_STATE      BRCLR   PORTAD0,$04,NO_IDLE     ; If /FWD_BUMP
                JSR     INIT_RUN                ;  Initialize the RUN state
                MOVB    #RUN,CURRENT_STATE      ;  and go into the RUN state
                BRA     IDLE_EXIT
                
NO_IDLE         NOP     ; Else
STOP_EXIT       RTS     ;  return to the dispatcher  


;*********************************************************************
;*        RUN_STATE ROUTINE                                          *
;*  The Run State executes the main logic of the EEBOT.              *
;*  It first checks the Bumpers to determine if the bot has hit a    *
;*  wall or is told to stop.                                         *
;*                                                                   *
;*  It then reads the photoresistors for the pathfinding logic.      *    
;*  The PR logic operates off of 3 Primary Clauses:                  *
;*                                                                   *
;*    1) Photoresitor C reads 0, bot is off track                    *
;*    2) Photoresitor A reads 0 (C=1), bot is on track, but          *
;*        the bot cannot go straight forward                         *
;*    3) Photoresistor A and C read 1, bot is on track, and          *
;*        may continue forwards, or may make a turn at a junction    *
;*                                                                   *
;*    * Clause 1 works for the bot trying to find the track again.   *
;*    * Clause 2 works for the bot on T junctions, L junctions,      *
;*        S paths, or dead ends.                                     *                         
;*    * Clause 3 works for the bot on T junctions or straight lines. *
;*                                                                   *
;*********************************************************************    

RUN_STATE:

;         BUMPER_LOGIC                 
BUMPER_LOGIC    BRCLR   PORTAD0,$08,INIT_STOP       ; If REAR_BUMP, Branch to STOP  
                BRCLR   PORTAD0,$04,TURN_180_START  ; If FWD_BUMP, Branch to TURN_180

;         PHOTORESISTOR_LOGIC

;               Case C=0    | Off Track
                LDAA    PR_C                    ; If C=0, Off Track,
                BNE     C_NOT_ZERO              ;  check other sensors
                
                LDAA    PR_A                    ; If A=1,
                BNE     FWD_START               ;  FWD to rejoin track

                LDAA    PR_D                    ; If D=1 or B=1,
                BNE     RIGHT_TURN_START        ;  Right or Left to rejoin track      
                LDAA    PR_B                     
                BNE     LEFT_TURN_START         
                
                LDAA    PR_EF                   ; If EF=1 or -1,
                CMPA    #1                      ;  Right or Left to rejoin track
                BEQ     RIGHT_TURN_START        
                LDAA    PR_EF                   
                BMI     LEFT_TURN_START         
                
                BRA     REV_START               ; Else reverse <--------------------------- SUBJECT TO CHANGE
                                                        
                
;               Case A=0,C=1 | T,L-Junc, S turn, or dead end                
C_NOT_ZERO      LDAA    PR_A                    ; If A=0, At junction or S turn
                BNE     A_NOT_ZERO              ;  Must turn left, right, or 180
                
                LDAA    PR_D                    ; If D=1 or B=1,
                BNE     RIGHT_TURN_START        ;  Right or Left on T or L junctions
                LDAA    PR_B                    
                BNE     LEFT_TURN_START         
               
                LDAA    PR_EF                   ; If EF=1 or -1,
                CMPA    #1                      ;  S_Right or S_Left on S paths
                BEQ     S_RIGHT_TURN_START      ;  or to straighten out  
                LDAA    PR_EF                   
                BMI     S_LEFT_TURN_START
                
                BRA     TURN_180_START          ; Else dead end
          
                                
                
;               CASE A=1,C=1 | T-Junc or FWD    
A_NOT_ZERO      LDAA    PR_D                    ; If D=1,
                BNE     RIGHT_TURN_START        ;  Right turn on T junction
                
                BRA     FWD_TURN_START          ; Else FWD (even on left T junction)
                
;               Error Message                
                LDAA    #$C0
                JSR     cmd2LCD
                LDX     #err_msg_run_state
                JSR     putsLCD
                SWI     ; Error, A and C are neither 1 nor 0
                
                        
;****************************************************************************
;*              END OF STATE LOGIC                                          *
;****************************************************************************




;****************************************************************************
;*                 Karl Library End                                         *
;****************************************************************************


