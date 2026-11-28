;****************************************************************************
;*                 lab 7                                                    *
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


; export symbols
            XDEF Entry, _Startup            ; export 'Entry' symbol
            ABSENTRY Entry        ; for absolute assembly: mark this as application entry point



; Include derivative-specific definitions 
		INCLUDE 'derivative.inc' 









; states
STOP    EQU     0
IDLE    EQU     1
RUN     EQU     2


; photoresistor vals
PR_A    RMB     1
PR_B    RMB     1
PR_C    RMB     1
PR_D    RMB     1
PR_EF   RMB     1


; messages
err_msg_dispatch    dc.b  "ERR: UNDEF STATE",0
err_msg_run_state   dc.b  "ERR: A&C != 1or0",0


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















;---------------------------------------------------------------------------
;                'Read Guider' Demo Routine
;
; Reads the eebot guider sensors and displays the values
;  on the Liquid Crystal Display.

; Peter Hiscocks
; Version 2

; Modified from version 1 to support selection of the individual LED
;  associated with a sensor, to reduce crosstalk from unselected sensor
;  LEDs.
; The guider hardware was modified with the addition of a 74HC138 decoder that
;  drives the individual LEDs, so that only the LED associated with a given
;  sensor is ON when that sensor is being read.
; This requires that the software be modified to enable the decoder with bit PA5
;  in PORTA.
; The CdS cells are very slow in responding to changes in light, so a 20
;  millisecond delay is inserted between selecting a particular sensor and
;  reading its value.
; Substantial improvement:
;       Draws less battery current for longer life
;       Creates less heat in the 5V logic regulator
;       Much greater contrast between dark and light readings

; Overview:
; --------
; This program is intended as a test routine for the guider sensors of the
;  eebot robot and contains routines that will be useful in the robot
;  guidance project.
; The guider consists of four absolute brightness sensors and one
;  differential brightness pair of sensors. They are arranged at the nose of
;  the robot in the following pattern (viewed from above):

;                         A
;                      B  C  D
;                        E-F

; The sensors are cadmium sulphide (CdS) photoresistive cells, for which the
;  resistance increases with decreasing light level. The absolute cells
;  A,B,C and D are driven from a constant current source, and the voltage
;  across the cell measured via the HCS12 A/D converter channel AN1. Thus
;  the sensor reading increases as the sensor becomes darker (over a black
;  line, for example).

; The differential sensor E-F is a voltage divider with the two CdS cells E
;  and F separated 0.75 inches, which is the width of electrical tape. It is
;  intended to be used to track the edges of the electrical tape 'line' once
;  the absolute cells have 'found' a black line. Cell E is at the top of the
;  divider, so as the reading from this sensor increases, cell E is becoming
;  lighter, ie, cell E is straying onto the white background.
;  Simultaneously, cell F is becoming darker as it moves over the black
;  tape, and its resistance is increasing, aiding the same effect. The
;  differential action should ignore ambient light.

; The program reads the sensor values, hopefully without disturbing any
;  other settings on the robot. The values are displayed in hexadecimal on
;  the LCD. On the LCD display, the pattern is as described in the routine
;  'DISPLAY_SENSORS'.

; The 4 absolute sensors should show readings equivalent to approximately 2
;  volts when over a light surface and 4 volts when covered by a finger. The
;  range from light background to black tape background is typically 1.5 volts
;  over a light background to 2.4 volts over black tape.
; We have yet to quantify the readings from the differential sensor E-F.

; Using the program:
; -----------------
; Connect the eebot chassis to an HCS12 computer board as usual. Load
;  'read-guider' profram into the microcomputer. Run the routine 'MAIN'. The
;  display should show the five sensor readings. Placing a finger over
;  one of the sensors to block its illumination should cause the reading to
;  increase significantly. Be extremely careful not to bend the sensors or
;  LED illuminators when doing this.

; equates section

; A/D Converter Equates (all these are done in the 9S12C32.inc file):
;----------------------
; ATDCTL2 EQU $0082 ; A/D Control Register 2
;       7   6   5   4   3   2   1   0
;      --- --- --- --- --- --- --- --- 
;     |   |   |   |   |   |   |   |   | 
;      --- --- --- --- --- --- --- --- 
;       ^   ^   ^   ^   ^   ^   ^   ^
;       |   |   |   |   |   |   |   |
;       |
;       +--------ADPU: 0 = A/D powered down
;                      1 = A/D powered up
;
; ATDCTL3 EQU $0083 ; A/D Control Register 3
;       7   6   5   4   3   2   1   0
;      --- --- --- --- --- --- --- --- 
;     |   |   |   |   |   |   |   |   | 
;      --- --- --- --- --- --- --- --- 
;       ^   ^   ^   ^   ^   ^   ^   ^
;       |   |   |   |   |   |   |   |
;           |   |   |   |   
;           +---+---+---+--- Conversion Sequence Limit: 0001 = 1 conversion                
;                                                       ...
;                                                       0111 = 7 conversions
;                                                       1xxx = 8 conversions
;
; ATDCTL4 EQU $0084 ; A/D Control Register 4
;       7   6   5   4   3   2   1   0
;      --- --- --- --- --- --- --- --- 
;     |   |   |   |   |   |   |   |   | 
;      --- --- --- --- --- --- --- --- 
;       ^   ^   ^   ^   ^   ^   ^   ^
;       |   |   |   |   |   |   |   |
;       |           +---+---+---+---+-- ATD Clock Prescaler Bits: 00101 = :12                
;       |                                                         01011 = :24 
;       |                                                         10111 = :48
;       |
;       +--- SRES8: 0 = 10 bits
;                   1 = 8  bits
;
; ATDCTL5 EQU $0085 ; A/D Control Register 5
;       7   6   5   4   3   2   1   0
;      --- --- --- --- --- --- --- --- 
;     |   |   |   |   |   |   |   |   | 
;      --- --- --- --- --- --- --- --- 
;       ^   ^   ^   ^   ^   ^   ^   ^
;       |   |   |   |   |   |   |   |
;       |   |   |   |       +---+---+--- Channel Select                 
;       |   |   |   |
;       |   |   |   +-- MULT: 0 = Sample one channel
;       |   |   |             1 = Sample several channels starting
;       |   |   |                       with selected channel
;       |   |   |
;       |   |   +-- SCAN: 0 = Single conversion sequence per write to ADTCTL5
;       |   |             1 = Continuous conversion sequences
;       |   |
;       |   +-- not used
;       |
;       +--- DJM: 0 = Left justified data in the result register
;                 1 = Right justified data in the result register
;
; ATDSTAT0 EQU $0086 ; A/D Status Register 0
;       7   6   5   4   3   2   1   0
;      --- --- --- --- --- --- --- --- 
;     |   |   |   |   |   |   |   |   | 
;      --- --- --- --- --- --- --- --- 
;       ^   ^   ^   ^   ^   ^   ^   ^
;       |   |   |   |   |   |   |   |
;       |
;       +--------SCF: 0 = Conversion sequence not completed
;                     1 = Conversion sequence has completed
;
; The A/D converter automatically puts the 4 results in these registers.
; ATDDR0L  EQU $0091   ; A/D Result Register 0
; ATDDR1L  EQU $0093   ; A/D Result Register 1
; ATDDR2L  EQU $0095   ; A/D Result Register 2
; ATDDR3L  EQU $0097   ; A/D Result Register 3

; PORTA Register
;--------------------------------
; This register selects which sensor is routed to AN1 of the A/D converter
;
; PORTA EQU $0000 ; PORTA Register
;       7   6   5   4   3   2   1   0
;      --- --- --- --- --- --- --- ---
;     |   |   |   |   |   |   |   |   |
;      --- --- --- --- --- --- --- ---
;       ^   ^   ^   ^   ^   ^   ^   ^
;       |   |   |   |   |   |   |   |
;       |   |   |   |   |   |   |   +--- Port Motor Direction (0 = FWD) 
;       |   |   |   |   |   |   |
;       |   |   |   |   |   |   +--- Starboard Motor Direction (0 = FWD)
;       |   |   |   |   |   |
;       |   |   |   +---+---+-- Sensor Select
;       |   |   | 000  Sensor Line
;       |   |   | 001  Sensor Bow
;       |   |   | 010  Sensor Port
;       |   |   | 011  Sensor Mid
;       |   |   | 100  Sensor Starboard
;       |   |   | 
;       |   |   +-- Sensor LED enable (1 = ON)
;       |   |
;       +---+- not used                                           

; Liquid Crystal Display Equates
;-------------------------------
CLEAR_HOME      EQU $01              ; Clear the display and home the cursor
INTERFACE       EQU $38              ; 8 bit interface, two line display
CURSOR_OFF      EQU $0C              ; Display on, cursor off
SHIFT_OFF       EQU $06              ; Address increments, no character shift
LCD_SEC_LINE    EQU 64               ; Starting addr. of 2nd line of LCD (note decimal value!)

; LCD Addresses
LCD_CNTR        EQU PTJ              ; LCD Control Register: E = PJ7, RS = PJ6 
LCD_DAT         EQU PORTB            ; LCD Data Register: D7 = PB7, ... , D0 = PB0
LCD_E           EQU $80              ; LCD E-signal pin
LCD_RS          EQU $40              ; LCD RS-signal pin

; Other codes
NULL            EQU 00               ; The string 'null terminator'
CR              EQU $0D              ; 'Carriage Return' character
SPACE           EQU ' '              ; The 'space' character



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

; code section

                ORG $4000            ; Start of program text (FLASH memory)
;---------------------------------------------------------------------------
;               Initialization

Entry:
_Startup:                       
                LDS #$4000           ; Initialize the stack pointer
                CLI                  ; Enable interrupts
                
                JSR INIT             ; Initialize ports
                JSR openADC          ; Initialize the ATD
                JSR openLCD          ; Initialize the LCD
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
                BSET ATDDIEN,$0C     ; configure pins AN03,AN02 as digital inputs
                RTS

;---------------------------------------------------------------------------
;               Initialize the ADC

openADC         MOVB #$80,ATDCTL2    ; Turn on ADC (ATDCTL2 @ $0082)
                LDY  #1              ; Wait for 50 us for ADC to be ready
                JSR  del_50us        ;    - " -
                MOVB #$20,ATDCTL3    ; 4 conversions on channel AN1 (ATDCTL3 @ $0083)
                MOVB #$97,ATDCTL4    ; 8-bit resolution, prescaler=48 (ATDCTL4 @ $0084)
                RTS

;---------------------------------------------------------------------------
;               Clear LCD Buffer

; This routine writes 'space' characters (ascii 20) into the LCD display
;  buffer in order to prepare it for the building of a new display buffer.
; This needs only to be done once at the start of the program. Thereafter the 
;  display routine should maintain the buffer properly.

CLR_LCD_BUF     LDX #CLEAR_LINE
                LDY #TOP_LINE
                JSR STRCPY

CLB_SECOND      LDX #CLEAR_LINE
                LDY #BOT_LINE
                JSR STRCPY

CLB_EXIT        RTS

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
FIRST_BUMP      JSR READ_SENSORS
                MOVB SENSOR_BOW, THRESHOLD_A
                MOVB SENSOR_PORT, THRESHOLD_B
                MOVB SENSOR_MID, THRESHOLD_C
                MOVB SENSOR_STBD, THRESHOLD_D
                RTS

; Add ALL BLACK values to ALL WHITE values temporarily stored in RAM registers
; divide by 2 to get the average (Logical Shift Right once) 
; [CAN TURN THIS INTO A LOOP LATER]               
SECOND_BUMP     JSR READ_SENSORS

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
THIRD_BUMP      JSR READ_SENSORS
 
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
FOURTH_BUMP     JSR READ_SENSORS
 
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
;               String Copy

; Copies a null-terminated string (including the null) from one location to
; another

; Passed: X contains starting address of null-terminated string
;   Y contains first address of destination     

STRCPY          PSHX                 ; Protect the registers used
                PSHY
                PSHA
STRCPY_LOOP     LDAA 0,X             ; Get a source character
                STAA 0,Y             ; Copy it to the destination
                BEQ  STRCPY_EXIT     ; If it was the null, then exit
                INX                  ; Else increment the pointers
                INY
                BRA  STRCPY_LOOP     ; and do it again
STRCPY_EXIT     PULA                 ; Restore the registers
                PULY
                PULX
                RTS     
                
;---------------------------------------------------------------------------
;               Guider LEDs ON

; This routine enables the guider LEDs so that readings of the sensor
;  correspond to the 'illuminated' situation.

; Passed:  Nothing
; Returns: Nothing
; Side:    PORTA bit 5 is changed

G_LEDS_ON       BSET PORTA,%00100000 ; Set bit 5
                RTS

;ннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннннн
;               Guider LEDs OFF

; This routine disables the guider LEDs. Readings of the sensor
;  correspond to the 'ambient lighting' situation.

; Passed:  Nothing
; Returns: Nothing
; Side:    PORTA bit 5 is changed

G_LEDS_OFF      BCLR PORTA,%00100000 ; Clear bit 5
                RTS

;---------------------------------------------------------------------------
;               Read Sensors
;
; This routine reads the eebot guider sensors and puts the results in RAM
;  registers.

; Note: Do not confuse the analog multiplexer on the Guider board with the
;  multiplexer in the HCS12. The guider board mux must be set to the
;  appropriate channel using the SELECT_SENSOR routine. The HCS12 always
;  reads the selected sensor on the HCS12 A/D channel AN1.

; The A/D conversion mode used in this routine is to read the A/D channel
;  AN1 four times into HCS12 data registers ATDDR0,1,2,3. The only result
;  used in this routine is the value from AN1, read from ATDDR0. However,
;  other routines may wish to use the results in ATDDR1, 2 and 3.
; Consequently, Scan=0, Mult=0 and Channel=001 for the ATDCTL5 control word.

; Passed:       None
; Returns:      Sensor readings in:
;               SENSOR_LINE	(0) (Sensor E/F)
;               SENSOR_BOW  (1) (Sensor A)
;               SENSOR_PORT	(2) (Sensor B)
;               SENSOR_MID  (3) (Sensor C)
;               SENSOR_STBD	(4) (Sensor D)
; Note:
;   The sensor number is shown in brackets
;
; Algorithm:
;        Initialize the sensor number to 0
;        Initialize a pointer into the RAM at the start of the Sensor Array storage
; Loop   Store %10000001 to the ATDCTL5 (to select AN1 and start a conversion)
;        Repeat
;          	Read ATDSTAT0
;        Until Bit SCF of ATDSTAT0 == 1 (at which time the conversion is complete)
;        Store the contents of ATDDR0L at the pointer
;        If the pointer is at the last entry in Sensor Array, then 
;           Exit
;        Else 
;           Increment the sensor number
;           Increment the pointer
;        Loop again.

READ_SENSORS    CLR  SENSOR_NUM      ; Select sensor number 0
                LDX  #SENSOR_LINE    ; Point at the start of the sensor array

RS_MAIN_LOOP    LDAA SENSOR_NUM	     ; Select the correct sensor input
                JSR  SELECT_SENSOR   ;  on the hardware
                LDY  #400            ; 20 ms delay to allow the
                JSR  del_50us        ;  sensor to stabilize
                
                LDAA #%10000001      ; Start A/D conversion on AN1
                STAA ATDCTL5
                BRCLR ATDSTAT0,$80,* ; Repeat until A/D signals done

                LDAA ATDDR0L         ; A/D conversion is complete in ATDDR0L
                STAA 0,X             ;  so copy it to the sensor register
                CPX  #SENSOR_STBD    ; If this is the last reading
                BEQ  RS_EXIT         ; Then exit

                INC  SENSOR_NUM      ; Else, increment the sensor number
                INX                  ;  and the pointer into the sensor array
                BRA  RS_MAIN_LOOP    ;  and do it again

RS_EXIT	        RTS

;---------------------------------------------------------------------------
;               Select Sensor

; This routine selects the sensor number passed in ACCA. The motor direction
;  bits 0, 1, the guider sensor select bit 5 and the unused bits 6,7 in the
;  same machine register PORTA are not affected.
; Bits PA2,PA3,PA4 are connected to a 74HC4051 analog mux on the guider board,
;  which selects the guider sensor to be connected to AN1.

; Passed: Sensor Number in ACCA
; Returns: Nothing
; Side Effects: ACCA is changed

; Algorithm:
; First, copy the contents of PORTA into a temporary location TEMP and clear 
;        the sensor bits 2,3,4 in the TEMP to zeros by ANDing it with the mask
;        11100011. The zeros in the mask clear the corresponding bits in the
;        TEMP. The 1's have no effect.
; Next, move the sensor selection number left two positions to align it
;        with the correct bit positions for sensor selection.
; Clear all the bits around the (shifted) sensor number by ANDing it with 
;  the mask 00011100. The zeros in the mask clear everything except
;        the sensor number.
; Now we can combine the sensor number with the TEMP using logical OR.
;  The effect is that only bits 2,3,4 are changed in the TEMP, and these
;  bits now correspond to the sensor number.
; Finally, save the TEMP to the hardware.

SELECT_SENSOR   PSHA                 ; Save the sensor number for the moment

                LDAA PORTA           ; Clear the sensor selection bits to zeros
                ANDA #%11100011      ;
                STAA TEMP            ; and save it into TEMP

                PULA                 ; Get the sensor number
                ASLA                 ; Shift the selection number left, twice
                ASLA                 ; 
                ANDA #%00011100      ; Clear irrelevant bit positions

                ORAA TEMP            ; OR it into the sensor bit positions
                STAA PORTA           ; Update the hardware
                RTS
;
;---------------------------------------------------------------------------
;               Display Sensor Readings

; Passed: Sensor values in RAM locations SENSOR_LINE through SENSOR_STBD.
; Returns: Nothing
; Side: Everything

; This routine writes the sensor values to the LCD. It uses the 'shadow
;  buffer' approach. The display buffer is built by the display controller
;  routine and then copied in its entirety to the actual LCD display.
;  Although simpler approaches will work in this application, we take that
;  approach to make the code more re-useable.
; It's important that the display controller not write over other
;  information on the display, so writing the display has to be centralized
;  with a controller routine like this one.
; In a more complex program with additional things to display on the LCD,
;  this routine would be extended to read other variables and place
;  them on the display. It might even read some 'display select' variable to
;  determine what should be on the display.

; For the purposes of this routine, we'll put the sensor values on the LCD
;  in such a way that they (sort of) mimic the position of the sensors, so
;  the display looks like this:
;   01234567890123456789
;   ___FF_______________
;   PP_MM_SS_LL_________

; Where FF is the front sensor, PP is port, MM is mid, SS is starboard and
;  LL is the line sensor. 

; The corresponding addresses in the LCD buffer are defined in the following
;  equates (In all cases, the display position is the MSDigit).

DP_FRONT_SENSOR EQU TOP_LINE+3
DP_PORT_SENSOR  EQU BOT_LINE+0
DP_MID_SENSOR   EQU BOT_LINE+3
DP_STBD_SENSOR  EQU BOT_LINE+6
DP_LINE_SENSOR  EQU BOT_LINE+9

DISPLAY_SENSORS LDAA SENSOR_BOW       ; Get the FRONT sensor value
                JSR  BIN2ASC          ; Convert to ascii string in D
                LDX  #DP_FRONT_SENSOR ; Point to the LCD buffer position
                STD  0,X              ;  and write the 2 ascii digits there 

                LDAA SENSOR_PORT      ; Repeat for the PORT value
                JSR  BIN2ASC             
                LDX  #DP_PORT_SENSOR   
                STD  0,X

                LDAA SENSOR_MID    	  ; Repeat for the MID value
                JSR  BIN2ASC                                           
                LDX  #DP_MID_SENSOR                                      
                STD  0,X

                LDAA SENSOR_STBD   	  ; Repeat for the STARBOARD value
                JSR  BIN2ASC                                           
                LDX  #DP_STBD_SENSOR                                      
                STD  0,X

                LDAA SENSOR_LINE   	  ; Repeat for the LINE value
                JSR  BIN2ASC                                           
                LDX  #DP_LINE_SENSOR                                      
                STD  0,X

                LDAA #CLEAR_HOME      ; Clear the display and home the cursor
                JSR  cmd2LCD          ;       "

                LDY  #40              ; Wait 2 ms untill "clear display" command is complete
                JSR  del_50us
                
                LDX  #TOP_LINE        ; Now copy the buffer top line to the LCD    
                JSR  putsLCD
    
                LDAA #LCD_SEC_LINE    ; Position the LCD cursor on the second line
                JSR  LCD_POS_CRSR
    
                LDX  #BOT_LINE        ; Copy the buffer bottom line to the LCD
                JSR  putsLCD

                RTS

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

;---------------------------------------------------------------------------
;     Routines to control the Liquid Crystal Display

;---------------------------------------------------------------------------
;               Initialize the LCD

openLCD         LDY  #2000             ; Wait 100 ms for LCD to be ready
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
;               Interrupt Vectors

                ORG   $FFFE
                DC.W  Entry            ; Reset Vector
