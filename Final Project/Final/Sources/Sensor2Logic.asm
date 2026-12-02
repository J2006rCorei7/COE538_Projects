;---------------------------------------------------------------------------
;               Sensor to Logic Subroutine

;   Note: will only work if Sensor vals & Thresholds are unsigned

SENSE_TO_LOGIC  
                LDAA    SENSOR_BOW
                CMPA    THRESHOLD_A
                BLO     SET_ZERO_A       ; If A>= Threshold,
                LDAA    #1               ;  PR_A = 1
                STAA    PR_A
                BRA     DONE_A           ; Else
SET_ZERO_A      CLR     PR_A             ;  PR_A = 0

DONE_A          LDAA    SENSOR_PORT
                CMPA    THRESHOLD_B
                BLO     SET_ZERO_B       ; If B>= Threshold,
                LDAA    #1               ;  PR_B = 1
                STAA    PR_B
                BRA     DONE_B           ; Else
SET_ZERO_B      CLR     PR_B             ;  PR_B = 0

DONE_B          LDAA    SENSOR_MID
                CMPA    THRESHOLD_C
                BLO    SET_ZERO_C        ; If C= Threshold,
                LDAA    #1               ;  PR_C= 1
                STAA    PR_C
                BRA     DONE_C           ; Else
SET_ZERO_C      CLR     PR_C             ;  PR_C= 0

DONE_C          LDAA    SENSOR_STBD
                CMPA    THRESHOLD_D
                BLO    SET_ZERO_D        ; If D>= Threshold,
                LDAA    #1               ;  PR_D = 1
                STAA    PR_D
                BRA     DONE_D           ; Else
SET_ZERO_D      CLR     PR_D             ;  PR_D = 0

DONE_D          LDAA    SENSOR_LINE
                CMPA    THRES_EF_LOW
                BLO     SET_NEG_EF       ; A < Threshold_Low, PR_EF = -1
                CMPA    THRES_EF_HIGH
                BHI     SET_POS_EF       ; A > Threshold_High, PR_EF = 1
                CLR     PR_EF            ; Else PR_EF = 0
                BRA     DONE_EF
                
SET_NEG_EF      LDAA    #$FF           
                STAA    PR_EF
                BRA     DONE_EF
SET_POS_EF      LDAA    #1
                STAA    PR_EF
DONE_EF         RTS