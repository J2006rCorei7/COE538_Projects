;---------------------------------------------------------------------------
;               Photoresistor Calibration Library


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
                BEQ STAGE_ONE                 ;  Go to First Stage
                CMPA #1                       ; If equal to 1 
                BEQ STAGE_TWO                 ;  Go to Second Stage
                CMPA #2                       ; If equal to 2
                BEQ STAGE_THREE               ;  Go to Third Stage
                BRA STAGE_FOUR                ; If none of the above, go to Fourth Stage
                
STAGE_ONE       JSR FIRST_BUMP                ; Go to First Bump SR
                MOVB #1, CALIBRATE_STAGE      ;  Set Next Stage
                BRA RELEASE
                
STAGE_TWO       JSR SECOND_BUMP               ; Go to Second Bump SR
                MOVB #2, CALIBRATE_STAGE      ;  Set Next Stage
                BRA RELEASE
                
STAGE_THREE     JSR THIRD_BUMP                ; Go to Third Bump SR
                MOVB #3, CALIBRATE_STAGE      ;  Set Next Stage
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





