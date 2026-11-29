; Liquid Crystal Display Equates for COE538 EEBOT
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
