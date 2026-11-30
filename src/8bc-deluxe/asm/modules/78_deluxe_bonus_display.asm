DELUXE_SHOW_AND_SETTLE_BONUS_COUNT:
; Called once before each complete rack/letter phase, outside multiplier
; passes. Publish the count before counting starts. The physical digit scan
; is asynchronous; libpinmame also retains segments for several frames (a
; measured 04 -> 05 change briefly decodes as 09 despite correct digit RAM).
; Let that transition finish before the first bonus award/sound. This does
; not slow individual award steps or alter any points, lamps or sound commands.
; C919 is the canonical interrupt-driven 100E wait and switch dispatcher;
; it leaves A/X intact but consumes B, which the formatter normally preserves.
        JSR DELUXE_SHOW_COUNT_ON_CREDIT_DISPLAY
        PSHB
        LDAB #DELUXE_BONUS_DISPLAY_SETTLE_TICKS
        JSR $c919
        PULB
        RTS

DELUXE_HAS_LETTER_BONUS:
; C75C/C762 run after the pool bonus has finished. The five low bits of
; EIGHT_LETTER_STATE are active low: a clear bit is an earned partial letter.
; Completed words have already reset those bits, so also check the player's
; authoritative B-A-L-L count. Return Z set only if BOTH sources are empty.
; Upper animation/output bits cannot qualify a letter bonus.
        LDAA EIGHT_LETTER_STATE
        COMA
        ANDA #$1f
        ORAA DELUXE_COMPLETED_BALL_LETTERS
        RTS

DELUXE_SHOW_NONEMPTY_LETTER_BONUS_COUNT:
        JSR DELUXE_HAS_LETTER_BONUS
        BEQ DELUXE_EMPTY_LETTER_BONUS_RETURN
        LDAA DELUXE_COMPLETED_BALL_LETTERS
        JMP DELUXE_SHOW_AND_SETTLE_BONUS_COUNT

DELUXE_RUN_NONEMPTY_LETTER_BONUS:
; Bypass C859 and all multiplier-pass waits when empty. The rack dispatcher
; has already darkened the multiplier lamps; the caller still restores credits.
        JSR DELUXE_HAS_LETTER_BONUS
        BEQ DELUXE_EMPTY_LETTER_BONUS_RETURN
        JMP $c859
DELUXE_EMPTY_LETTER_BONUS_RETURN:
        RTS
