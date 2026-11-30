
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
;       Initalization Code
;
;       For the Program to run properly, the following initialization code must be executed
;       before the main program is executed:
;
;; Liquid Crystal Display Equates
;;-------------------------------
;CLEAR_HOME      EQU $01              ; Clear the display and home the cursor
;INTERFACE       EQU $38              ; 8 bit interface, two line display
;CURSOR_OFF      EQU $0C              ; Display on, cursor off
;SHIFT_OFF       EQU $06              ; Address increments, no character shift
;LCD_SEC_LINE    EQU 64               ; Starting addr. of 2nd line of LCD (note decimal value!)

;; LCD Addresses
;LCD_CNTR        EQU PTJ              ; LCD Control Register: E = PJ7, RS = PJ6 
;LCD_DAT         EQU PORTB            ; LCD Data Register: D7 = PB7, ... , D0 = PB0
;LCD_E           EQU $80              ; LCD E-signal pin
;LCD_RS          EQU $40              ; LCD RS-signal pin

;; Other codes
;NULL            EQU 00               ; The string 'null terminator'
;CR              EQU $0D              ; 'Carriage Return' character
;SPACE           EQU ' '              ; The 'space' character



;; variable/data section

;                ORG $3800
;;---------------------------------------------------------------------------                
;; Storage Registers (9S12C32 RAM space: $3800 ... $3FFF)

;SENSOR_LINE     FCB $00              ; Storage for guider sensor readings
;SENSOR_BOW      FCB $00              ; Initialized to test values
;SENSOR_PORT     FCB $00
;SENSOR_MID      FCB $00
;SENSOR_STBD     FCB $00

;SENSOR_NUM      RMB 1                ; The currently selected sensor

;TOP_LINE        RMB 20               ; Top line of display
;                FCB NULL       	     ;  terminated by null

;BOT_LINE        RMB 20               ; Bottom line of display
;                FCB NULL             ;  terminated by null

;CLEAR_LINE      FCC '                    '
;                FCB NULL             ;  terminated by null
                
;TEMP            RMB 1                ; Temporary location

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


                LDD 0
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
;     Routines to control the Liquid Crystal Display

;---------------------------------------------------------------------------
;               Initialize the LCD

          

;---------------------------------------------------------------------------
;               50 Microsecond Delay

del_50us        PSHX                   ; (2 E-clk) Protect the X register 
eloop           LDX #300               ; (2 E-clk) Initialize the inner loop counter
iloop           NOP                    ; (1 E-clk) No operation
                DBNE  X,iloop          ; (3 E-clk) If the inner cntr not 0, loop again
                DBNE  Y,eloop          ; (3 E-clk) If the outer cntr not 0, loop again
                PULX                   ; (3 E-clk) Restore the X register
                RTS                    ; (5 E-clk) Else return                