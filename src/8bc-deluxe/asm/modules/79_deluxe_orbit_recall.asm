DELUXE_RESET_UNRECALLED_ORBIT_VALUE:
; C545-C54A checks register 48 (168D bit 10) after the C521 Deluxe initializer
; captured the restored orbit value. Only recall-off reaches C555. Perform
; its displaced store, then synchronize the hidden value so the next activation
; cannot resurrect the old score. Preserve the upper rack/bonus bits in 1044.
; Do not clear 10A0: its orbit-Special latch is per player for the whole game.
; A/flags are dead at C558's LDAA #11; B and X remain untouched. No I/O changes.
        STAA SHARED_ORBIT_VALUE_LAMP_STATE
        ANDA #$0f
        STAA DELUXE_ORBIT_VALUE_STATE
        RTS
