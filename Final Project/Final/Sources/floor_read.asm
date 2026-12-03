
;---------------------------------------------------------------------------
;        Floor Read Routines
;
; Contains the following Subroutines:
;   STRCPY          - Copies a null-terminated string from one location to another
;   CLR_LCD_BUF     - Clears the LCD display buffer
;   CLB_SECOND      - Clears the second line of the LCD display buffer
;   G_LEDS_ON       - Turns on the guider LEDs
;   G_LEDS_OFF      - Turns off the guider LEDs
;   READ_SENSORS    - Reads the guider sensors and stores the results in RAM
;   SELECT_SENSOR   - Selects the guider sensor to be read
;---------------------------------------------------------------------------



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
;               Guider LEDs ON

; This routine enables the guider LEDs so that readings of the sensor
;  correspond to the 'illuminated' situation.

; Passed:  Nothing
; Returns: Nothing
; Side:    PORTA bit 5 is changed

G_LEDS_ON       BSET PORTA,%00100000 ; Set bit 5
                RTS

;---------------------------------------------------------------------------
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
                
                ; Check MC9S12C128V1 Manual Chapter 8
                
                LDAA #%10000001      ; Start A/D conversion on AN1
                MOVB #$20,ATDCTL3    ; Set Convenversion Sequence to 4 times
                MOVB #$81,ATDCTL5    ; Set to Right Justified results
                
                BRCLR ATDSTAT0,$80,* ; Repeat until A/D signals done


                LDD #0
                ADDB ATDDR0L
                ADCA #0
                ADDB ATDDR1L
                ADCA #0
                ADDB ATDDR2L
                ADCA #0
                ADDB ATDDR3L
                ADCA #0

                
                LSRD
                LSRD
                
                TBA
                
                STAA 0,X

                ;  so copy it to the sensor register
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

;---------------------------------------------------------------------------
;               Display Sensor Readings
; This routine has been repurposed from the original lab 7 functionality

; Passed: Sensor values in RAM locations SENSOR_LINE through SENSOR_STBD.
; Returns: Nothing
; Side: Everything

; This routine writes the sensor values to only the 15 bottom left-most
;  characters in order to conserve LCD space for other functionality

;  The display looks like this:
;   01234567890123456789
;   ____________________
;   FF_PP_MM_SS_LL______

; Where FF is the front sensor, PP is port, MM is mid, SS is starboard and
;  LL is the line sensor. 

; The corresponding addresses in the LCD buffer are defined in the following
;  equates (In all cases, the display position is the MSDigit).

DP_FRONT_SENSOR EQU ASCII_LINE+0
DP_PORT_SENSOR  EQU ASCII_LINE+3
DP_MID_SENSOR   EQU ASCII_LINE+6
DP_STBD_SENSOR  EQU ASCII_LINE+9
DP_LINE_SENSOR  EQU ASCII_LINE+12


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

                LDAA #$C0             ; Move cursor to bottom left corner 
                JSR  cmd2LCD          ;       "

                LDX  #ASCII_LINE        ; Copy the buffer bottom line to the LCD
                JSR  putsLCD

                RTS