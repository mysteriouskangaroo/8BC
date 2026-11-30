; Shared score-scale policy. All score addends and newly formatted popup
; amounts enter in original playfield/manual units. Only this module knows
; whether to remove a decimal place. Operator register 53 selects 0/1.

DELUXE_INITIALIZE_SCORE_SCALE_ADJUSTMENT:
; E5B2 reaches this after battery-backed RAM recovery, and on service Cancel.
; Legacy RAM did not assign 1690-1692. Initialize it once to zero (original
; units). Thereafter preserve a saved zero as well as one. An invalid value
; or missing signature also selects zero.
; These bytes are outside the canonical adjustment checksum at 1603-161F.
        LDAA DELUXE_SCORE_SCALE_INITIALIZED
        CMPA #DELUXE_SCORE_SCALE_SIGNATURE
        BNE DELUXE_RESET_SCORE_SCALE_ADJUSTMENT
        JSR DELUXE_GET_SCORE_SCALE_MODE
        CMPA #1
        BHI DELUXE_RESET_SCORE_SCALE_ADJUSTMENT
        LDAA DELUXE_SCORE_SCALE_REGISTER_HIGH
        ANDA #$F0
        BEQ DELUXE_SCORE_SCALE_ADJUSTMENT_READY
DELUXE_RESET_SCORE_SCALE_ADJUSTMENT:
        LDAA #$00
        STAA DELUXE_SCORE_SCALE_REGISTER
        CLR DELUXE_SCORE_SCALE_REGISTER_HIGH
        LDAA #DELUXE_SCORE_SCALE_SIGNATURE
        STAA DELUXE_SCORE_SCALE_INITIALIZED
DELUXE_SCORE_SCALE_ADJUSTMENT_READY:
        RTS

DELUXE_GET_SCORE_SCALE_MODE:
; The shared policy for both packed BCD score additions and award popups:
; A=0 keeps original units; A=1 divides by ten. Startup validates the value.
; B and X are preserved; callers must preserve their own incoming A.
        LDAA DELUXE_SCORE_SCALE_REGISTER
        LSRA
        LSRA
        LSRA
        LSRA
        RTS

DELUXE_PREPARE_SCORE_ADDEND:
; F425 replaces LDX $101B, after both ADD_LOW_BCD_SCORE and
; ADD_HIGH_BCD_SCORE have assembled the full eight-digit packed-BCD addend
; at 0087-008A. Gameplay queues and direct bonus additions converge here.
; A one-nibble logical right shift divides packed BCD by ten exactly for
; all award units used by the program. No binary/BCD conversion is required.
; Preserve A/B and finish with the displaced LDX so F428 sees the original
; score pointer and its N/Z/V flags. No I/O or interrupt routine is changed.
        PSHA
        JSR DELUXE_GET_SCORE_SCALE_MODE
        TSTA
        BEQ DELUXE_SCORE_ADDEND_READY
        LDAA #$04
DELUXE_SCORE_ADDEND_SHIFT_BIT:
        LSR.w $0087
        ROR.w $0088
        ROR.w $0089
        ROR.w $008A
        DECA
        BNE DELUXE_SCORE_ADDEND_SHIFT_BIT
DELUXE_SCORE_ADDEND_READY:
        PULA
        LDX $101B
        RTS

DELUXE_SCALE_AND_APPLY_SUNK_BALL_SCORE_DISPLAY:
; Popup format is seven unpacked high-nibble digits, ones first, rather
; than the packed BCD used by the score adder. Apply the same policy once
; when formatting an award. Periodic blink redraws use the already-scaled
; digits directly and must never divide them again. F0 leading blanks are
; copied intact; the vacated millions digit becomes a leading blank.
        PSHA
        PSHB
        PSHX
        JSR DELUXE_GET_SCORE_SCALE_MODE
        TSTA
        BEQ DELUXE_POPUP_SCALE_DONE
        LDX #DELUXE_SUNK_BALL_SCORE_DIGITS
        LDAB #$06
DELUXE_POPUP_SCALE_DIGIT:
        LDAA $01,X
        STAA $00,X
        INX
        DECB
        BNE DELUXE_POPUP_SCALE_DIGIT
        LDAA #DELUXE_SCORE_DISPLAY_BLANK_DIGIT
        STAA $00,X
DELUXE_POPUP_SCALE_DONE:
        PULX
        PULB
        PULA
        JMP DELUXE_APPLY_SUNK_BALL_SCORE_DISPLAY
