; Shared score-scale policy. All score addends and newly formatted popup
; amounts enter in original playfield/manual units. Only this module knows
; whether to remove a decimal place. No operator register is assigned yet.

DELUXE_GET_SCORE_SCALE_MODE:
; One policy entry for a future service-register selection:
; A=0 keeps original units; A=1 divides by ten. Current behavior remains 1.
; B and X are preserved; callers must preserve their own incoming A.
        LDAA #$01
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
