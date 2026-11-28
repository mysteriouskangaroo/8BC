; C14E runs twice per 60 Hz libpinmame frame. Keep the byte-sized visual
; timers at their intended 60 Hz rate without slowing the independent 16-bit
; spinner scoring window, startup music guard, skill shot or Extra Ball guard.
; Only gameplay lamp shadows and temporary score buffers use this divider;
; the interrupt, switch scan, PIA refresh and solenoid paths are unchanged.

DELUXE_DIVIDE_PREVIEW_CLOCK:
; D3D7 replaces the spinner-preview timer load with this tail jump. Toggle
; and normalize the shared phase even if all visual timers are idle. Phase 1
; steps both lamp previews; phase 0 proceeds straight to the remaining guards.
; A was saved by DELUXE_PERIODIC_TICK; B and X are untouched here. Finish the
; enabled path with the displaced LDAA so the original BEQ sees its flags.
        LDAA DELUXE_PREVIEW_CLOCK_PHASE
        EORA #$01
        ANDA #$01
        STAA DELUXE_PREVIEW_CLOCK_PHASE
        BEQ DELUXE_SKIP_LAMP_PREVIEW_TICK
        LDAA DELUXE_SPINNER_PREVIEW_TIMER
        JMP DELUXE_SPINNER_PREVIEW_TIMER_LOADED
DELUXE_SKIP_LAMP_PREVIEW_TICK:
        JMP DELUXE_PERIODIC_AWARD_DISPLAY_TICK

DELUXE_TICK_AWARD_DISPLAY_60HZ:
; The score overlay shares the same step as both lamp previews. Finalize's
; Extra Ball guard still runs on every callback. Popup creation/replacement,
; expiry and drain cancellation retain their existing behavior.
        TST DELUXE_PREVIEW_CLOCK_PHASE
        BEQ DELUXE_AWARD_DISPLAY_TICK_SKIPPED
        JMP DELUXE_UPDATE_SUNK_BALL_SCORE_DISPLAY
DELUXE_AWARD_DISPLAY_TICK_SKIPPED:
        RTS
