                                
;---------------------------------------------------------------------------
;               Update Display Routine

;   This Routine blinks an MPU alive LED, displays the photoresistor
;    ASCII values and logic values, displays the battery voltage,
;    and displays the current state

; The Display looks like this:
;   01234567890123456789
;   Bt XX.XXV_MTR__STATE
;   FF_PP_MM_SS_LL_ABCDE 

UPDATE_DISPLAY
                LDAA    PTT
                EORA    #%01000000        ; Flip PT6 (MPU Alive Indicator)
                STAA    PTT
                
                JSR     DISPLAY_SENSORS  ; Write the LCD ASCII to the bottom left corner
                LDAA    #$CF
                JSR     cmd2LCD
                
                LDAA    PR_A
                ADDA    #$30             ; Display the Logic states
                JSR     putcLCD          ;  on the bottom right corner
                LDAA    PR_B             ;  as either '1','0','/'==$FF
                ADDA    #$30             
                JSR     putcLCD
                LDAA    PR_C
                ADDA    #$30             ; $00 + $30 => $30 = '0'
                JSR     putcLCD
                LDAA    PR_D
                ADDA    #$30             ; $01 + $31 => $31 = '1'
                JSR     putcLCD
                LDAA    PR_EF
                ADDA    #$30             ; $FF + $30 => $2F = '/'
                JSR     putcLCD      

                MOVB    #$90,ATDCTL5     ;---------------------
                BRCLR   ATDSTAT0,$80,*   ;                    |
                                         ;                    |
                LDAA    ATDDR0L          ;                    |
                LDAB    #39              ;                    |
                MUL                      ;                    |
                ADDD    #600             ;                    |
                JSR     INT2BCD          ;                    |
                JSR     BCD2ASC          ;                    |
                                         ;                    |
                LDAA    #$83             ; Just after 'Bt '.  |
                JSR     cmd2LCD          ;                    |
                                         ;                    |> Displaying Battery Voltage
                LDAA    TEN_THOUS        ;                    |
                JSR     putcLCD          ;                    |
                LDAA    THOUSANDS        ;                    |
                JSR     putcLCD          ;                    |
                LDAA    #'.'             ;                    |
                JSR     putcLCD          ;                    |
                LDAA    HUNDREDS         ;                    |
                JSR     putcLCD          ;                    |
                LDAA    TENS             ;                    |
                JSR     putcLCD          ;                    |
                LDAA    #'v'             ;                    |
                JSR     putcLCD          ;---------------------
                
                LDAA    #$8F
                JSR     cmd2LCD
                LDAB    CURRENT_STATE    ; Index Current State
                LSLB
                LSLB
                LDX     #tab          
                ABX
                JSR     putsLCD          ; Display State
                          
                RTS
                                
;---------------------------------------------------------------------------
;               Display Motor Routine

;     Displays the state of the motors                

DISPLAY_MOTOR 
                LDAA    #$8A
                JSR     cmd2LCD
                
                LDAB    MOTOR_STATE      ; Index Current State
                LSLB
                LSLB
                LDX     #tab
                ABX
                JSR     putsLCD          ; Display State
                
                RTS