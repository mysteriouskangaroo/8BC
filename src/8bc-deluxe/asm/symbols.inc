; Canonical RAM and memory-mapped hardware names exported from Ghidra.
; These are equates only; they do not allocate or emit bytes.

PIA0_PORTA_OR_DDRA                           equ $0020
PIA0_CRA                                     equ $0021
PIA0_PORTB_OR_DDRB                           equ $0022
PIA0_CRB                                     equ $0023
PIA1_PORTA_OR_DDRA                           equ $0040
PIA1_CRA                                     equ $0041
PIA1_PORTB_OR_DDRB                           equ $0042
PIA1_CRB                                     equ $0043
; Pending awards retain original playfield/manual units. The shared scale
; boundary at F425 converts the final BCD addend, including direct bonus.
; Display units never change the meaning or addresses of these queues.
PENDING_SCORE_10S                             equ $0094
PENDING_SCORE_100S                            equ $0095
PENDING_SCORE_1000S                           equ $0096
PENDING_SCORE_10000S                          equ $0097
PENDING_SCORE_100000S                         equ $0098
PENDING_SCORE_1000000S                        equ $0099
WORK_RAM_U4_6116_START                       equ $1000
PENDING_SOUND_COMMAND                        equ $1024
SWITCH_EVENTS_STROBE0                        equ $1026
SWITCH_EVENTS_STROBE1                        equ $1027
SWITCH_EVENTS_STROBE2                        equ $1028
SWITCH_EVENTS_STROBE3                        equ $1029
SWITCH_EVENTS_STROBE4                        equ $102A
SWITCH_SAMPLE_CURRENT_STROBE0                equ $102C
SWITCH_SAMPLE_CURRENT_STROBE1                equ $102D
SWITCH_SAMPLE_CURRENT_STROBE2                equ $102E
SWITCH_SAMPLE_CURRENT_STROBE3                equ $102F
SWITCH_SAMPLE_CURRENT_STROBE4                equ $1030
SWITCH_SAMPLE_PREVIOUS_STROBE0               equ $1032
SWITCH_SAMPLE_PREVIOUS_STROBE1               equ $1033
SWITCH_SAMPLE_PREVIOUS_STROBE2               equ $1034
SWITCH_SAMPLE_PREVIOUS_STROBE3               equ $1035
SWITCH_SAMPLE_PREVIOUS_STROBE4               equ $1036
LAMP_SHADOW_BANK_A_BYTE0                     equ $103A
DROP_TARGET_BALLS_1_TO_7_LAMP_SHADOW         equ $103B
DROP_TARGET_BALLS_9_TO_15_LAMP_SHADOW        equ $103C
DROP_TARGET_5000_LAMP_SHADOW                 equ $103F
CHAMP_LANE_STATE                             equ $1040
CHAMP_MULTIPLIER_LAMP_SHADOW                 equ $1041
SHARED_ORBIT_VALUE_LAMP_STATE                equ $1044
EIGHT_LETTER_STATE                           equ $1045
HOLE_BONUS_LAMP_SHADOW                       equ $1043
DROP_TARGET_5000_LAMP_FLASH_MASK             equ $10BF
CHAMP_COMPLETION_STATE                       equ $10C0
ORBIT_SPECIAL_FLASH_MASK                     equ $10C2
SUNK_POOL_BALLS_1_TO_7                       equ $10C3
CALLED_POOL_BALL_SOUND_ID                    equ $10C4
DROP_TARGET_SWITCH_CLOSURE_LATCHES           equ $10C5
CALLED_BALL_SPEECH_DELAY_TIMER                equ $10B3
; Canonical player slots use a 13-byte stride: $10C7, $10D4, $10E1, $10EE.
; Each slot stores nine bytes and reserves four, so Player 4 owns $10EE-$10FA.
; Deluxe begins at the first byte after all four slots. $1106-$1112 provide
; parallel persistent values for players 1-4; the other bytes hold active-
; player, per-ball, and temporary bonus/display state.
DELUXE_COLLECT_STATE                         equ $10FB
; Zero means spinner active but not yet hit. The first registered pulse sets
; this flag and loads the private 16-bit timer at 1117; later pulses refresh it.
DELUXE_SPINNER_COLLECTING_ACTIVE             equ $10FC
DELUXE_CHAMP_COMPLETION_COUNT                equ $10FD
DELUXE_SPINNER_VALUE_MASK                    equ $10FE
DELUXE_ORBIT_VALUE_STATE                     equ $10FF
DELUXE_COMPLETED_EIGHT_BALL_RACKS            equ $1100
DELUXE_BONUS_RACKS_REMAINING                 equ $1101
DELUXE_SAVED_CREDIT_DISPLAY_ONES             equ $1102
DELUXE_SAVED_CREDIT_DISPLAY_TENS             equ $1103
DELUXE_COMPLETED_BALL_LETTERS                equ $1104
DELUXE_BONUS_BALL_LETTERS_REMAINING          equ $1105
DELUXE_PLAYER_RACK_COUNTS                    equ $1106
DELUXE_PLAYER_BALL_LETTER_COUNTS             equ $110A
; Called Ball progression is stored in displayed 500-point units. Values 1-10
; represent the requested 5,000-50,000 playfield range after Deluxe scaling.
DELUXE_CALLED_BALL_SCORE_500S                 equ $110E
DELUXE_PLAYER_CALLED_BALL_SCORE_500S          equ $110F
DELUXE_CALLED_BALL_FLASH_APPLIED_ID          equ $1113
DELUXE_SPINNER_PREVIEW_TIMER                 equ $1114
DELUXE_ORBIT_PREVIEW_TIMER                   equ $1115
; Nonzero during an active right-orbit collect. If that collect awards its
; Special, the sound hook sends "Super" twice; award processing remains single.
DELUXE_DOUBLE_RIGHT_ORBIT_SPECIAL_SOUND      equ $1116
; Big-endian 16-bit spinner-collecting inactivity countdown. The periodic
; gameplay hook runs twice per 60 Hz libpinmame frame. Register 52 supplies
; seconds at 120 ticks/second; physical duration still needs machine testing.
DELUXE_SPINNER_COLLECTING_TIMER              equ $1117
DELUXE_PHASE_B_LAMP_OUTPUT_BUFFER             equ $1119
; Temporary sunk-ball award display. The seven digit bytes use the canonical
; player-score layout (ones first, digit in the high nibble). While active,
; the four live score buffers at 1046-1061 are backed up at 112B-1146; only
; the three displays that do not belong to the scoring player are overlaid.
; Start after the "more" indicators' six-byte 1119-111E output buffer.
DELUXE_SUNK_BALL_SCORE_DIGITS                 equ $111F
DELUXE_SUNK_BALL_SCORE_TIMER                  equ $1126
DELUXE_SUNK_BALL_SCORE_ACTIVE_PLAYER          equ $1127
DELUXE_SUNK_BALL_SCORE_OVERLAY_MARKER         equ $1128
DELUXE_SUNK_BALL_SCORE_BINARY_WORK            equ $1129
DELUXE_SUNK_BALL_SCORE_DISPLAY_BACKUP         equ $112B
; Output-only phase used by the "more" indicators. The score-display backup
; occupies $112B-$1146, so this byte begins immediately after it.
DELUXE_MORE_LAMPS_FLASH_PHASE                 equ $1147
; Per-ball anti-shatz latch for the C/P return lanes only. A newly awarded
; inlane letter locks C/P progress until a whitelisted shot rearms it.
DELUXE_CHAMP_INLANE_REARMED                    equ $1148
; Keep the earned saucer multiplier separate from the pending terminal stage
; that will blink after qualification and from the active-low lamp combinations.
DELUXE_HOLE_BONUS_MULTIPLIER                    equ $1149
DELUXE_BONUS_MULTIPLIER_PASSES_REMAINING        equ $114A
DELUXE_HOLE_NEXT_BONUS_MULTIPLIER               equ $114B
; The Deluxe periodic guard begins with the startup announcement. State 2 at
; 114E means boot-armed, state 1 means the music request is pending, and zero
; means the one-shot is complete.
DELUXE_STARTUP_MUSIC_GUARD_TIMER                 equ $114C
DELUXE_STARTUP_MUSIC_PENDING                     equ $114E
; Nonzero only between the completed-word counter hook at CCD4 and the
; post-lamp-shift award dispatcher at CCE9. The value is the newly collected
; B-A-L-L count, allowing a saturated $FF counter to suppress repeat awards.
DELUXE_BALL_LETTER_AWARD_PENDING                 equ $114F
; Shared count of awarded Extra Balls that have not yet been played. Extra
; Balls are always taken immediately before the game advances to another
; player, so this state intentionally follows the current turn rather than
; using a per-player array. The canonical turn-state tuple remains the ball-end
; authority; the periodic hook rearms it until every stacked award is used.
DELUXE_STACKED_EXTRA_BALLS                        equ $1150
; One remembered H/A/M skill-shot target per player, followed by the active
; ball's output-only target and its big-endian two-second countdown.
DELUXE_PLAYER_CHAMP_SKILL_TARGETS                  equ $1151
DELUXE_CHAMP_SKILL_ACTIVE_TARGET                   equ $1155
DELUXE_CHAMP_SKILL_TIMER                           equ $1156
DELUXE_CHAMP_SKILL_TIMER_LOW                       equ $1157
; Shared divider for the three visual previews. Only bit 0 is used; each
; periodic call normalizes it, so no saved-RAM initialization is required.
DELUXE_PREVIEW_CLOCK_PHASE                        equ $1158

GAME_TURN_STATE_FLAGS                             equ $009A
EXTRA_BALL_SAME_TURN_STATE                         equ $80
EXTRA_BALL_TURN_ADVANCE_CLEAR_MASK                 equ $BF
EXTRA_BALL_LAMP_STATE_CLEAR_MASK                   equ $FC

; OPS manual register 43, "X-Ball Option": bit 6 set means the Extra Ball
; starts flashing and is collected with B; clear delays it until A.
X_BALL_OPTION_PACKED_REGISTER                    equ $168B
X_BALL_AT_B_SETTING_BIT                          equ $40
; Register 52 uses the canonical two-digit adjustment format: binary low/high
; nibbles in the high nibbles of two battery-backed bytes (F18E decodes it).
DELUXE_SPINNER_SECONDS_REGISTER                 equ $168E
DELUXE_SPINNER_SECONDS_REGISTER_TENS            equ $168F
; Register 53 uses the same split-binary format, limited to 0/1. A private
; signature distinguishes an explicitly saved zero from legacy unused RAM.
DELUXE_SCORE_SCALE_REGISTER                     equ $1690
DELUXE_SCORE_SCALE_REGISTER_HIGH                equ $1691
DELUXE_SCORE_SCALE_INITIALIZED                  equ $1692
DELUXE_SCORE_SCALE_SIGNATURE                    equ $A5

PLAYER_SCORE_DISPLAY_START                    equ $1046
PLAYER_SCORE_DISPLAY_END                      equ $1062

; C9A6 accepts B as a count of displayed 1,000-point units and applies the
; authoritative CHAMP playfield multiplier before normalizing pending score.
AWARD_B_THOUSAND_WITH_PLAYFIELD_MULTIPLIER   equ $C9A6

; Canonical F735-F738 copies the real credit digits from 1627-1628 to
; 106C-106D. 1069-106A instead drive ball/match/service status (F4F3/F7F8).
; The bonus overlay must use the credit output buffer, never credit accounting.
CREDIT_DISPLAY_ONES                          equ $106C
CREDIT_DISPLAY_TENS                          equ $106D

DELUXE_COLLECT_LOCATION_MASK                 equ $03
DELUXE_COLLECT_ACTIVE                        equ $04
DELUXE_COLLECT_STATE_MASK                    equ $07
; Both legacy orbit encodings now accept either physical rollover.
DELUXE_COLLECT_DUAL_ORBIT                    equ $01
DELUXE_COLLECT_SPINNER                       equ $02
DELUXE_COLLECT_OPENING_ORBIT                 equ $03
DELUXE_HOLE_WAITING_FOR_COLLECT_DEACTIVATION equ $40
DELUXE_COLLECT_DEACTIVATION_AUTHORIZED       equ $80
DELUXE_CHAMP_INLANE_LOCKED                   equ $00
DELUXE_CHAMP_INLANE_ARMED                    equ $01
DELUXE_CHAMP_INLANE_MASK                     equ $11
DELUXE_CHAMP_SKILL_LANE_MASK                 equ $0E
DELUXE_CHAMP_SKILL_H_TARGET                  equ $02
DELUXE_CHAMP_SKILL_A_TARGET                  equ $04
DELUXE_CHAMP_SKILL_M_TARGET                  equ $08
; The gameplay periodic hook runs twice per 60 Hz libpinmame frame; $00F0 is
; therefore approximately two seconds there. Physical timing still requires
; confirmation on the machine.
DELUXE_CHAMP_SKILL_TARGET_TICKS              equ $00F0

HOLE_BONUS_2X_STATE                          equ $01
HOLE_BONUS_3X_STATE                          equ $02
HOLE_BONUS_5X_STATE                          equ $04
HOLE_100000_STATE                            equ $08
HOLE_FLASH_STATE_MASK                        equ $0F
; $10C1 is shared: its low nibble drives saucer award flashing, while bit 7
; is the original per-player B-A-L-L Extra Ball/Special qualification state.
BALL_EXTRA_BALL_QUALIFIED_STATE              equ $80
; Active-low steady earned-multiplier lamps in HOLE_BONUS_LAMP_SHADOW. The
; low nibble remains off until the periodic refresh XORs in the relit next-award
; mask from $10C1.
HOLE_BONUS_5X_LAMP_SHADOW                    equ $BF
HOLE_BONUS_7X_LAMP_SHADOW                    equ $AF
HOLE_BONUS_8X_LAMP_SHADOW                    equ $9F
HOLE_BONUS_10X_LAMP_SHADOW                   equ $8F
; Blinking next-award combinations. Physical 7x/8x/10x are represented by
; combinations of the original 2x, 3x, and 5x lamps plus the 100K lamp.
HOLE_NEXT_7X_100000_FLASH_MASK                equ $0D
HOLE_NEXT_8X_100000_FLASH_MASK                equ $0E
HOLE_NEXT_10X_100000_FLASH_MASK               equ $0F

DELUXE_SPINNER_1000_LAMP                     equ $20
DELUXE_SPINNER_3000_LAMP                     equ $40
DELUXE_SPINNER_5000_LAMP                     equ $80
DELUXE_SPINNER_ALL_VALUE_LAMPS               equ $E0
DELUXE_SPINNER_DEFAULT_SECONDS              equ 12
DELUXE_SPINNER_TICKS_PER_SECOND             equ 120
; Visual timers use the shared 60 Hz divider, independently of the 120 Hz
; spinner scoring window above. $BF is about 3.2 seconds and begins bit 4 at the start of
; a complete visible blink phase instead of entering halfway through one.
DELUXE_SPINNER_PREVIEW_TICKS                 equ $BF
DELUXE_ORBIT_PREVIEW_TICKS                   equ DELUXE_SPINNER_PREVIEW_TICKS
; The divided visual timer step runs at about 60 Hz. $B4 is roughly three
; seconds; bit 4 supplies a clearly visible roughly half-second blink cycle.
DELUXE_SUNK_BALL_SCORE_DISPLAY_TICKS          equ $B4
; DELUXE_PERIODIC_TICK runs twice per 60 Hz video frame in libpinmame.
; 360 ticks therefore leave roughly three seconds for the startup speech.
DELUXE_STARTUP_MUSIC_GUARD_TICKS              equ $0168
DELUXE_CALLED_BALL_INITIAL_500S                equ $01
DELUXE_CALLED_BALL_MAXIMUM_500S                equ $0A
DELUXE_SUNK_BALL_SCORE_BLINK_BIT              equ $10
DELUXE_SUNK_BALL_SCORE_OVERLAY_ACTIVE         equ $A5
DELUXE_SCORE_DISPLAY_BLANK_DIGIT              equ $F0
DELUXE_SCORE_DISPLAY_BACKUP_OFFSET            equ DELUXE_SUNK_BALL_SCORE_DISPLAY_BACKUP-PLAYER_SCORE_DISPLAY_START
; Original C77D selects $03 for its fastest pool-ball multiplier pass.
; Use that cadence for every partial/completed rack, down to the last ball.
DELUXE_RACK_BONUS_STEP_DELAY                 equ $03
; Allow a complete digit refresh and segment decay before the first award
; of each phase. 100E runs at 120 Hz: 24 ticks is about 0.2 seconds.
DELUXE_BONUS_DISPLAY_SETTLE_TICKS            equ 24
DELUXE_BALL_BONUS_PASS_DELAY                 equ $0c
DELUXE_BALL_BONUS_STEP_DELAY                 equ $06
DELUXE_EIGHT_BONUS_LETTER_DELAY              equ $07
DELUXE_RACK_MORE_THRESHOLD                   equ $04
DELUXE_BALL_MORE_THRESHOLD                   equ $05
DELUXE_RACK_MORE_LAMP_MASK                    equ $60
; Phase-B $1041 bits 0-3 are B-A-L-L. Bits 4-7 are unrelated
; multiplier/special outputs and must never be included in this overlay.
DELUXE_BALL_MORE_LAMP_MASK                    equ $0F
SQUAWK_TALK_SUPER_COMMAND                    equ $6F
CENTER_ROLLOVER_500_SOUND_COMMAND            equ $31
LEFT_ORBIT_ACTIVE_SOUND_COMMAND              equ $29
RIGHT_ORBIT_ACTIVE_SOUND_COMMAND             equ $2A
ORBIT_SPECIAL_LAMP_BIT                       equ $10
ORBIT_SPECIAL_ALREADY_COLLECTED_BIT          equ $20
WORK_RAM_U4_6116_END                         equ $17FF
