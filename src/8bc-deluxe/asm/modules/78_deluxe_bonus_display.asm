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
