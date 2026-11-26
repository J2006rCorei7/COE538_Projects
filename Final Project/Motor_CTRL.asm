;*****************************************************************
; *              11/3/2026 - Julian Reyes - Coe528               *
;*****************************************************************

; --------------------------------------------------------------
;           Subroutine Library for motor control. 
; --------------------------------------------------------------



initMotor   BSET DDRA,%00000011
            BSET DDRT,%00110000
            JSR  starOff
            JSR  portOff
            RTS


allOff      BCLR PTT, %00110000
            RTS

allOn       BSET PTT,%00110000
            RTS

starOn      LDAA  PTT
            ORAA  #%00100000
            STAA  PTT
            RTS

starOff     LDAA  PTT
            ANDA  #%11011111
            STAA  PTT
            RTS

portOn      LDAA  PTT
            ORAA  #%00010000
            STAA  PTT 
            RTS
            
portOff     LDAA  PTT
            ANDA  #%11101111
            STAA  PTT
            RTS
            

starFWD     LDAA  PORTA
            ANDA  #%11111101
            STAA  PORTA
            RTS
            
starREV     LDAA  PORTA
            ORAA  #%00000010
            STAA  PORTA
            RTS 



portFWD     LDAA  PORTA
            ANDA  #%11111110
            STAA  PORTA
            RTS
            
portREV     LDAA  PORTA
            ORAA  #%00000001
            STAA  PORTA
            RTS