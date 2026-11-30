# Eight Ball Champ Game-Rule Traces

This note records cross-function behavior for the Eight Ball Champ Deluxe
variation, building on the canonical original-ROM analysis in
`../originals/GAME_RULE_TRACES.md`. It follows physical events
through dispatchers, gameplay state, scoring, lamps, sounds, and output queues.
Physical addresses, player-memory allocations, switch-matrix positions, and
driver identities remain in [HARDWARE_MAP.md](HARDWARE_MAP.md).

Displayed Deluxe score examples use register 53 = 1 unless stated otherwise.
The default, register 53 = 0, keeps original award units without division.

Each trace should start with an input or scheduled event, identify its handler,
follow all material RAM changes and helper calls, and end at the observable
game behavior. Names are treated as final only after the manual and ROM agree.

The detailed names and instruction-level comments are applied to the Ghidra
program by `../../tools/ghidra_scripts/AnnotateEightBallChampRules.java`,
separately from the physical-I/O annotations in
`AnnotateEightBallChampHardware.java`.
This document is the readable index and cross-function explanation; it is not
a substitute for annotating the actual code. The canonical binary keeps the
original control flow intact. Functional modularization belongs in the
reassemblable source of a named variation when rule changes begin.

## Deluxe startup speech prefix

The canonical startup path tests speech-enable bit 6 at `$168D` from
`$C45B-$C460`. If speech is disabled it branches directly to `$C483`, so the
Deluxe prefix is skipped with the original announcement. When speech is
enabled, `$C462-$C46B` preserves the original `$0258`-tick pre-announcement
delay through countdown word `$10B3`, then the Deluxe hook at `$C46D` enters
`DELUXE_PREPEND_STARTUP_SUPER`.

The Deluxe helper sends Squawk & Talk command `$6F` through `$C27E`, restores
the displaced `LDAB $161F` without adding another countdown, and returns to
`$C470`. The canonical code immediately derives the configured ball-count
command and sends it at `$C47A`. The final sound-board sequence is therefore
`$6F` (Super), followed directly by the unchanged 3-ball or 5-ball Eight Ball
announcement. The sender at `$C28D-$C2B1` writes the low nibble through 6803
port 2, strobes port 3 bit 4, then writes the high nibble.

## Startup-safe first-ball background music

The canonical ball-start path sends command `$18` at `$C4F6-$C4FA`, then
loads background-music command `$11` at `$C558`. After the music-enable test
at `$C55A-$C560`, `$C562` originally jumped directly to the nibble sender at
`$C28D`. That transport has no sound-board busy acknowledgement or retry, so
a Start pressed while the boot announcement is still playing can lose the
only `$11` request for that ball.

`DELUXE_PREPEND_STARTUP_SUPER` loads 360 ticks at `$114C-$114D` and arms state
`$02` at `$114E` immediately before sending the startup speech. The existing
Deluxe periodic hook at `$C14E` decrements that private guard twice per
libpinmame video frame, including through attract. It does not alter the
hardware I/O interrupts. After a normal wait the guard is already zero before
Start; a rapid Start can still reach `$C562` with a short remainder.

The replacement `$C562` hook consumes the armed state and tests the guard. If
it is already zero, the game started normally and `$11` is sent immediately.
If it remains nonzero, Start was pressed inside the startup window; `$C562`
changes `$114E` to pending state `$01` and returns without touching the sound
board. The same periodic hook later expires the guard, waits for the canonical
pending-sound slot at `$1024` to be free, queues `$11`, and consumes its own
pending flag. The original sound service performs the hardware transfer in its
normal context. State remains zero thereafter, so later balls follow the
canonical immediate path.

## Switch 07: Rebound

Switch 07 is a useful first complete rule trace because the manual explicitly
calls it the **10 Point Rebound** (page 1-4) and its handler is small. The
canonical ROM path is:

```text
PIA0 scan E1F0 -> debounced event at 1026 mask 0x40
                  -> dispatcher E5BD -> table entry C013
                  -> Rebound handler CA95
                  -> sound command 0x22 + score gate
                  -> original 10/20/30-point queue at CA1B
                  -> pending score 0094-0099 -> displayed player score
```

The scan stores three related five-byte groups. Bytes run from strobe 0
through strobe 4; within each byte, bits 0 through 7 are returns 0 through 7:

| RAM | Meaning | Switch 07 location |
| --- | --- | --- |
| `1026-102A` | Latched, debounced new-closure events | `1026` mask `0x40` |
| `102C-1030` | Current raw samples | `102C` mask `0x40` |
| `1032-1036` | Previous raw samples | `1032` mask `0x40` |

At `E1FD-E213`, a closure is accepted only when it is present in the two most
recent samples and was absent in the older sample. The result is ORed into the
event byte, so the main loop cannot lose a short event before consuming it.

The normal-play dispatcher at `E5BD-E646` scans `1026-102A`, most-significant
bit first, clears one event bit, and uses its position to index the pointer
table at `C011`. Because Rebound is strobe 0 / return 6, it selects the word at
`C013`, which points to `CA95`.

`CA95` queues command `0x22` in `1024`; the periodic controller-to-sound-board
path consumes that byte. It then checks a common gate at `F4DF`: bits 7 and 6
of lamp-shadow byte `103A` must both be set or the handler exits without
scoring. `103A` is demonstrably part of the lamp refresh buffer, but the exact
physical lamp names represented by these two gate bits have not yet been
traced through the schematic, so they remain unnamed.

When the gate passes, `CA1B` adds one unit to the lowest pending-score digit
at `0094`. This remains an original-unit 10-point queue. `FA1A` carries
decimal overflow through `0094-0098`, and `F38C` transfers pending units
through the original low/high BCD adders at `F411`/`F41C` over main-loop passes.
Both adders converge at `F425`, where `DELUXE_PREPARE_SCORE_ADDEND` applies
the shared scale policy to the packed BCD addend at `0087-008A`. A four-bit
logical right shift removes one decimal digit, so 10 becomes **1 displayed
point**, before the unchanged addition and seven-digit score encoding.
End-of-ball calls at `C7F0-C7FB` and `C906-C90B` use the same boundary with
original 10,000 + 5,000 per pool ball and 10,000 per E-I-G-H-T bonus step.
They no longer need separately scaled constants.

`modules/76_deluxe_score_scale.asm` owns the scale operation and its policy
entry, `DELUXE_GET_SCORE_SCALE_MODE`. The latter reads register 53 at `1690`:
zero preserves original units and one divides by ten. Temporary sunk-ball and
Called ball formatters build original-unit digits, then use the same policy
through an adapter for their unpacked seven-digit display representation.
Periodic redraws bypass that adapter to avoid repeated division. Thresholds
and saved high scores already contain displayed units and never enter the
award conversion. Changing register 53 does not convert those records or
existing player scores. Its type-2 service descriptor limits entries to 0/1;
`1690-1691` store the split binary value. Startup uses the private `A5`
signature at `1692` to initialize older NVRAM to zero once, then preserves
explicitly saved zero or one. Invalid saved values also return to zero.

This trace establishes a reusable analysis pattern for the other playfield
switches: locate the event bit, resolve its `C011` table entry, follow the
handler's RAM changes and helper calls, then follow queued score, sound, lamp,
and solenoid work to their periodic output routines.

## Pool-ball drop targets: Called ball or scaled first-sink award

The five switch groups numbered 25, 27, 28, 30, and 31 feed two shared rule
handlers. Their entries in the normal-play table are ordered by the
dispatcher's bit-7-to-bit-0 scan, not by ascending switch number:

| Switch | Page 1-18 name | Handler | Sunk-ball bit(s) |
| ---: | --- | --- | --- |
| 25 | Drop Target 1,2,9,10 | `CDD8`, paired | balls 1 then 2 (`10C3` bits 0, 1) |
| 27 | Drop Target 3,11 | `D005`, single | ball 3 (`10C3` bit 2) |
| 28 | Drop Target 4,5,12,13 | `CDD8`, paired | balls 4 then 5 (`10C3` bits 3, 4) |
| 30 | Drop Target 6,14 | `D005`, single | ball 6 (`10C3` bit 5) |
| 31 | Drop Target 7,15 | `D005`, single | ball 7 (`10C3` bit 6) |

The important state bytes have separate jobs:

| RAM | Meaning |
| --- | --- |
| `10C3` | Persistent seven-bit record of pool balls 1 through 7 already sunk |
| `10C4` | Current called-ball speech ID (`51-57` for odd players, `59-5F` for even players) |
| `10C5` | Physical-closure latch for the five drop-target switch groups |
| `10BF` | Mask for the five physical 5,000 drop-target lamp effects |

The original ball-start speech path loads `10B3` with `03C0`, and the call
selector at `C37F-C382` refuses to choose a target until that countdown reaches
zero. Deluxe hooks the accepted normal-play switch event at `E63A`, where B is
the even handler-table offset, and clears `10B3` on the first genuine scoring
or playfield closure while `10C4` is still zero. The offset filter excludes
outhole, credit/coin, tilt/slam, unused positions, and the cabinet Lane Change
button. The dispatcher then resolves and calls the original switch handler as
before. Because the hook is disabled as soon as `10C4` contains the selected
speech ID, later reminders retain the original timer behavior.

On a new physical closure, either handler first sets the corresponding bit in
`10C5`. If that bit was already set, it returns without scoring again while
the switch remains closed. For a ball not yet recorded in `10C3`, the path at
`CE07` calls `DELUXE_AWARD_POOL_BALL_FIRST_SINK` before recording the ball's
bit. The helper reproduces the canonical `CE1A-CE28` conversion from target bit
to the current player's speech ID and compares it with `10C4`.

When the IDs differ, it applies the register-53 score scale to the
normal 2,500 playfield value and awards **250 Deluxe points** with register 53
set to one, through the
current CHAMP playfield multiplier. When the IDs match, it instead awards that
player's Called ball score through the same multiplier. The per-player value
starts at 5,000 playfield / 500 displayed and advances by 5,000 playfield /
500 displayed after each successful call, saturating at 50,000 playfield /
5,000 displayed. The collected 8-ball path at
`CFAE` also awards and advances this value. After restoring any reversible
called-lamp overlay, that hook clears both the stale call ID at `10C4` and the
16-bit reminder delay at `10B3-10B4`; the canonical selector can therefore
choose the new rack's first solid or stripe immediately instead of interpreting
the 8-ball reminder as a numbered target. Active state is at `110E`; parallel
player values are at `110F-1112` and use the existing `C4E6` new-game and
`C603` player-restore hooks, so drains preserve the value while a new game
resets every player to 5,000. Award normalizes a zero legacy record to the
initial value and clamps an earlier revision's above-cap value before scoring,
allowing existing NVRAM to migrate without a zero or over-limit award.

Both first-sink outcomes also start the reversible sunk-ball award display.
The uncalled branch formats 250/500/750 directly from authoritative multiplier
state `10C0`. The called-ball helper treats the pre-advance value at `110E` as
500-point units, multiplies it by the same 1x/2x/3x state, converts the resulting
5-150 displayed-hundreds value to the canonical seven digit-byte format at
`111F-1125`, and then queues the real score normally. Thus the visual value is
the exact award for that hit, including the collected 8-ball path, rather than
the later incremented Called ball value.

On the first popup, `DELUXE_BEGIN_SUNK_BALL_SCORE_DISPLAY` copies the four
seven-byte score buffers at `1046-1061` to `112B-1146` and records the scoring
player at `1127`. The periodic `C14E` hook alternates the formatted award and
blank digits on only the other three buffers for roughly three seconds. The
scoring player's buffer is never replaced, so pending-score transfer continues
to update and display it. Expiry, the `C765` end-of-ball bonus entry, or
`DELUXE_INITIALIZE_BALL` restores only the three displaced buffers. Restoring at
`C765` also guarantees later bonus, replay, and high-score logic cannot inspect
temporary display values. A second sink while active retains the original
backup, replaces the formatted value, and reloads the full timer, preventing an
overlay from being saved as another player's real score.

`C14E` runs twice per 60 Hz libpinmame frame. The shared visual-clock phase at
`1158` divides those calls by two for the spinner preview (`1114`), orbit
preview (`1115`), and sunk-ball score overlay (`1126`). This gives the byte
timers their intended roughly three-second duration and bit-4 blink cadence.
Previously they decremented on every callback and ended after about 90 frames.
The phase is normalized to bit 0 on every call, so older saved RAM cannot
leave it stuck. Spinner register 52's 16-bit scoring timer, startup-music and
skill-shot guards, and the Extra Ball continuation still run at 120 Hz.
The new tail hooks preserve fixed addresses and do not change hardware I/O
refresh, interrupt timing constants, switch scanning or solenoid pulse code.

The visual call indication uses the same authoritative `10C4` ID and hooks the
original lamp-flash block at `C1AC`, after its established divider and gameplay
gates. This is important: toggling from the earlier `C14E` periodic entry can
run faster than PinMAME's lamp-smoothing boundary and appear steady. The hook
first reproduces the displaced five-lamp `103F`/`10BF` operation, then overlays
the individual called lamp at the canonical visible cadence. Byte `1113`
records which called ID is currently XORed into the shadow, allowing the next
edge to restore it before the call moves or ends.

The manual/PinWiki lamp rows identify fourteen individual Phase-A lamps: Drop
Target 1-7 and Drop Target 9-15. PinMAME's Bally 6803 connector conversion and
the ROM serializer at `E107-E1EF` map targets 1-7 to `103B` bits 0-6 and
targets 9-15 to `103C` bits 0-6. Called speech IDs `51-57` select the first
byte and `59-5F` select the second; the low three ID bits select the exact lamp
bit. The five shared 5,000 target lamps remain at `103F` bits 0-4. A ball
already set in `10C3` is masked out of the active player's numbered-target
shadow after every called-lamp edge. This both omits the called overlay and
forces the collected target dark when the original steady lamp state would
otherwise relight it. Odd players mask `103B` (balls 1-7) and even players mask
`103C` (balls 9-15). The live Phase-A output is active-low, so the helper ORs
the sunk bits into the selected shadow; unsunk lamp effects and bit 7 remain
unchanged. The complete physical and emulator mapping is recorded in
[HARDWARE_MAP.md](HARDWARE_MAP.md).

## Deluxe Phase-B "more" indicators

The directional orbit sweep has been removed. Orbit collect activation no
longer starts a timer or substitutes an H/A/M output pattern; `1040` remains
the continuously displayed authoritative C-H-A-M-P state.

The Phase-B serializer hook at `E111` remains because extended completed-rack
and B-A-L-L counts still need output-only "more" blinks. Only when either
counter exceeds its physical lamps does `DELUXE_SELECT_PHASE_B_LAMP_OUTPUT`
copy `1040-1045` to `1119-111E`. It preserves copied byte `1040` exactly and
changes only the applicable rack or B-A-L-L bits before returning the temporary
buffer to the unchanged serializer. With neither extended indication active,
the helper returns live `1040` directly, matching the original fast path.

The paired switches require two first-sink hits. Switch 25 records ball 1 on
its first eligible hit and ball 2 on its next eligible hit; switch 28 does the
same for balls 4 and 5. Only after both bits belonging to the pair are set is
the group in its later-value state. The single switches need only their one
corresponding bit.

When the relevant sunk bit or bits are already set, the branch at `D034`
calls `C9EF`, awarding **500 Deluxe points** (original 5,000), again through
the current playfield multiplier. It also updates the physical 5,000 lamp effect through `10BF`
and lamp shadow `103F`.

The reset sequence explains how the physical target's return changes the next
hit without losing the sunk-ball state. `C6C9-C6F6` pulses reset selectors
`M0`, `M1`, `M2`, `M3`, and `M4`. After each pulse, `C6F7-C6FC` clears that
group's bit in `10C5`, rearming the switch for another closure. It deliberately
does **not** clear `10C3`. Consequently, the reset target comes back up, its
next closure is accepted, and the preserved sunk-ball bit selects the scaled
500 and the physical 5,000 lamp effect instead of the scaled 250 first-sink
award.
This is the ROM implementation of the observed rule, with the two paired groups
entering that later state only after both balls in the pair have first been
sunk.

## Left/right orbit value advancement

Switch 13 (right rollover) enters at `CB4F` with sound selector `2A`; switch 12
(left rollover) enters at `CB53` with selector `29`. Both reach the Deluxe hook
at `CB55`. `DELUXE_HANDLE_ORBIT` passes those selectors through the common
score gate, then uses the selector stored at `1024` to recover the side after
the gate has overwritten B. An inactive left hit takes the unlit 500-point path
without changing the retained value and substitutes command `31`, the command
loaded by switch 29's 500-point center-rollover handler at `CAA3`. Below the
terminal value, an inactive right hit applies one state-only 10,000 step to
`10FF`, loads preview timer `1115`, shows the new numeric arrows, sends one `2A`,
and then takes the same 500-point award without changing `10FB`. At terminal
`10FF = 00`, it applies no step or preview and instead uses that ordinary `31`
inactive sound. Active orbit hits keep their side-specific `29`/`2A` selectors
at every value, including a right-side collect at the terminal orbit value.

Both the opening (`03`) and repeating (`01`) active orbit encodings accept
either physical rollover. An active hit on either side calls the canonical
lit-orbit routine at `CB5C`,
which awards the current value and runs the fast upward arrow chase. The right
path sends its existing command `2A` directly through `C27E`, reloads B with `2A` because
the sender clobbers it, and enters the common helper that sends `2A` again
immediately before `CB5C`. This double-value sound also plays at terminal value
`00`, including repeat collects after the player's Special has been consumed.
The right path sets the context byte at `1116` around that same helper call
at every value, then clears it. Only an actual canonical Special collection
invokes the context-aware hook at `C1D6`, which sends `$6F` twice consecutively.
The common hook at `C1DB` then adds
the Deluxe Special points once and runs the original adjustment-controlled
Special/knocker continuation once. The canonical collector changes its
collected latch and lamp state once. Every other Special retains one sound.
Removing the terminal-tone substitution and duplicate collect branch reclaims
25 bytes at `D687-D69F`; the following pool-ball award entry stays at `D6A0`.
Before every right-side call to `CB5C`, Deluxe dispatches one
additional score award from retained value `10FF`; `CB5C` then awards the same
shown value again. The helper accepts the routine's next low-nibble value from `1044`
and copies it to retained Deluxe state `10FF`, advancing the printed value by
10,000 playfield points. The left path now keeps that one canonical step. The
right path applies one additional state-only step after the canonical routine,
so it advances 20,000 and scores the pre-advance arrow value twice without
replaying the chase.

The retained encodings for 10K through 100K are
`E,D,B,7,6,5,3,2,1,0`. `DELUXE_ADVANCE_ORBIT_VALUE_EXTRA_STEP` handles the
three nonconsecutive transitions (`D->B`, `B->7`, and `5->3`) explicitly and
otherwise decrements once. It returns immediately at `00`, which clamps every
right-side advance at the 100,000/Special state instead of wrapping.

Both active-collect paths move to spinner inactive and load timer `1115` with
`BF`; a below-terminal inactive right advance loads the same timer but leaves
the collect location unchanged. `DELUXE_PERIODIC_TICK` uses
timer bit 4 to alternate `1044`'s low nibble between the retained value at
`10FF` and all-off for roughly 3.2 seconds, matching the E-I-G-H-T spinner
preview cadence. The preview changes only lamp output; scoring and collect
location continue to use the retained value and `10FB`. Activating either an
orbit or the spinner cancels the preview before showing that collect's lamps.
The left path preserves the original post-gate B value and enters the canonical
helper without forcing another selector, matching the earlier working collect
sound path. It does not execute the right path's extra `2A` send or its second
value step.

At the terminal 100,000 state, the orbit Special remains hidden while the
numeric arrow value is previewed because the collect has already moved to the
spinner. The canonical `10A0` already-collected latch is deliberately not
cleared, so collection cannot repeat the original Special during that player's
game even though the arrow value itself remains at the terminal state. `C591`
saves `10A0` at offset zero of that player's 13-byte record, and `C5D8`
restores it on the next turn. Other players retain their own latch values.
The new-game initializer clears `10A0` at `C4A8` and saves fresh records for
all players. Later balls, Extra Balls, and register-48 value resets never
clear the collected bit.

Register 48's canonical check at `C545-C54A` runs after Deluxe's `C521`
initializer captured the restored orbit value in `10FF`. With recall off,
`C555` resets the live `1044` nibble, so its Deluxe continuation must also
reset `10FF`; otherwise activation restores the previous ball's hidden value.
With recall on, the canonical branch bypasses this reset and preserves each
player's restored value. The continuation preserves the shared upper bonus
bits and leaves the per-player Special latch untouched.

## Saucer multiplier progression and 100,000 relight qualification

The low saucer nibble in `10C1` still progresses through 2x (`01`), 3x (`02`),
5x (`04`), and the post-5x/100,000 state (`08`). Bit 7 of the same byte is the
independent original B-A-L-L Extra Ball qualifier, which later participates in
the Special progression. The canonical player save/restore copies the whole
byte into each player's 13-byte record, so every Deluxe low-nibble writer must
merge its saucer mask with the existing bit 7. `DELUXE_HANDLE_HOLE_STATE`
records the actually collected multiplier numerically at `1149`: 1x initially,
then 2x, 3x, and 5x. When the player collects 5x, the handler clears any stale
waiting flag and sets the authorization before the original dispatch advances
`10C1` to `08`. The first 100,000 therefore lights immediately, independent of
the collect feature.

`114B` records the terminal multiplier stage to display on the next qualifying
transition. The first
standalone 100,000 collection copies 5 from `114B` to the earned multiplier at
`1149`, then advances `114B` to 7. A later relit 7x+100,000 collection copies
7 to `1149` and advances the pending stage to 8; the following collections
similarly produce earned/pending 8/10 and then 10/10. This preserves the original
rule that a lit multiplier is earned when that stage is collected, not when it
first appears.

The active-low steady lamp shadow at `1043` represents the multiplier already
earned: 5x (`BF`), 7x as 2x+5x (`AF`), 8x as 3x+5x (`9F`), and 10x as
2x+3x+5x (`8F`). While waiting, the `10C1` low nibble is the dormant `08` and
the periodic helper suppresses only that nibble, so the next-award lamps remain
dark while bit 7 can still blink the B-A-L-L Extra Ball/Special lamp. A
qualifying transition loads the complete low-nibble mask into `10C1`: `0D` for
7x+100,000, `0E` for 8x+100,000, or `0F` for 10x+100,000, always preserving bit
7. Once 10x has been earned, it loads low-nibble `08` and therefore blinks
100,000 alone. The numeric byte at `1149`, never `114B` or a combined/blinking
lamp mask, controls bonus scoring.

The three physical paths that end an active collect call
`DELUXE_RELIGHT_100000_ON_COLLECT_DEACTIVATION` only after storing the next
inactive state: either orbit chase advances to spinner inactive, and spinner
first-pulse collection advances the main location to orbit inactive. That same
pulse sets the active flag at `10FC` and loads the big-endian 16-bit inactivity
timer at `1117-1118` from service register **52**, creating a separate
spinner-collecting scoring overlay. The binary setting is split
across the high nibbles at `168E-168F` (low nibble first): 12 stores `C0,00`
and 60 stores `C0,30`. It accepts 0-60 seconds; zero/unset means 12.
Each continuing pulse
retains the lit value and reloads `seconds * 120` ticks (1440 by default,
7200 maximum). The observed cadence is two ticks per 60 Hz libpinmame frame;
the previous fixed 600 ticks lasted five emulator seconds despite earlier
ten-second hardware comments. The operator reports different timing on the
actual machine; register 52 allows local tuning without another ROM change.

The `E709` lookup hook selects a five-byte descriptor for register 52 in
previously unused ROM at `FA56`; all other registers retain their original
lookup tables. Canonical `E96E` code reads, validates (maximum BCD `60`),
writes and displays the setting. The `E5B2` hook validates the new NVRAM
value after startup RAM recovery and on service Cancel, resets invalid
legacy values to zero, then tail-calls the displaced `EA7F` initialization.
The reload entry keeps its old address and jumps into the high-ROM helper,
which preserves B/X and uses one fixed-cost MUL instruction. No low-level I/O
interrupt or output timing routine is edited.

Because the location is already orbit inactive, a newly sunk pool ball can activate it
before the spinner stops. The pulse hook at `D50E-D513` passes the masked
main collect state to `DELUXE_CONSUME_QUALIFIED_SPINNER`: only state `06`
consumes a spinner collect and releases the orbit. This check is independent
of the timer flag, so another newly qualified spinner can be consumed while
a previous scoring window is still running. Activation itself does not call
the relight helper. If the saucer award is collected during a spinner window,
further pulses without a newly qualified collect keep it dark: they refresh
the timer but cannot clear the waiting flag or set authorization.
A pulse with only that old window
active preserves any newer orbit state and cannot qualify a saucer award.
Previously the hook skipped the transition whenever the old timer flag was
set, leaving a requalified spinner stuck active until the window expired.
Timer expiration ends only the overlay and never
overwrites the possibly reactivated orbit state.
`DELUXE_RELIGHT_100000_ON_COLLECT_DEACTIVATION` requires both
`10C1` bit `08`
and the waiting flag, then clears waiting, sets the generic
collect-deactivation authorization, and installs the next full blinking mask.
Consequently, every active collect can reveal exactly one pending award after
its predecessor has been collected, while a completion during an already-lit
award is a no-op. The inactive-to-active pool-ball helper has no saucer-relight
side effect.

Collecting 100,000 awards the existing scaled 10,000 through its original
playfield-multiplier-aware path, plays the original 100,000 sound, advances the
bonus stage if it is below 10x, clears the authorization, and restores the
waiting flag while restoring the `10C1` low nibble to dormant `08` without
changing the saved B-A-L-L bit. The next active-to-inactive transition at any
collect stage can therefore reveal exactly one more award.
After 10x+100,000, the revealed award is 100,000 alone and that qualify/collect
cycle repeats until drain. An unarmed saucer hit bypasses the original terminal
5x speech dispatch, scores only the ordinary saucer value, and cannot advance
the multiplier.

The original drain dispatchers inferred at most 5x from one-hot lamps. Deluxe
hooks the rack phase at `C776` and the B-A-L-L/E-I-G-H-T phase at `C869`.
Each loads the authoritative `1149` value, runs the complete bonus pass that
many times, and uses `114A` only as a temporary countdown. This applies the
same 1x/2x/3x/5x/7x/8x/10x multiplier to both bonus phases.

The canonical dispatcher at `C77D-C7A6` chooses pool-ball wait selectors
`$03`, `$05`, `$07`, `$09`, then `$0B` for successive multiplier passes.
`C7A6` saves the selector in `$10BB`; after each sunk-ball award, `C801`
loads it into B and calls `C919`. That wait stores B in `$100E`, services
coin events while waiting, and ends when the input-capture interrupt at
`E07B-E081` has counted the timer down to zero. The outhole rule reaches this
bonus from `C71D`, with the drain-state snapshots taken before `C765`.

Deluxe uses the original fastest selector, `$03`, on every pool-ball pass
(previously fixed at `$08`). Partial racks and all eight balls of each
completed rack keep this rate down to the last ball, at every multiplier.
The existing pass/rack transition pauses remain. Pool-ball steps still update
`$10C3`, the selected lamp shadow through `$10B7`/`C83F`, and `$103D`'s
8-ball indication before the `C7F0` score and `$37` sound. The sound helper
at `C27E` retains its port `$0002`/`$0003` transfer and strobe timing; the
lamp serializer still drives PIA0 independently in periodic I/O refresh.
No interrupt, lamp-refresh, switch-scan or momentary-solenoid code changes.

B-A-L-L and E-I-G-H-T retain their preceding Deluxe timing: pass `$0C`,
completed-letter `$06`, individual-letter `$07`. Counters, score addends,
lamp order, sounds, and multiplier pass counts are unchanged in both phases.

## E-I-G-H-T stand-up targets: scaled 2,500 per hit

Switches 33-37 share the handler at `CC7C`. Its score call at `CC85` occurs
before the active-low letter-state test at `CC8D`, so every switch hit scores
whether or not that letter was already collected in the current round. Deluxe
redirects `CC85` to `DELUXE_AWARD_SCALED_2500`: the 2,500 playfield value is
divided by ten and awarded as **250 displayed points** through the current
CHAMP playfield multiplier (250 / 500 / 750 at 1x / 2x / 3x).

Only a new letter reaches the hook at `CC91`, clears its bit in `1045`, and
advances the Deluxe spinner value. An already-lit letter branches around that
hook, so it still scores 250 through `CC85` but does not advance the spinner.
When the collect state at `10FB` is not spinner-active, the hook also loads the
temporary preview timer at `1114`. `DELUXE_PERIODIC_TICK` alternates the live
lamp mask at `10B1` between the accumulated value in `10FE` and zero for about
three seconds, then leaves it hidden. The `$BF` reload also aligns bit 4 so the
preview begins with a complete visible phase. This is output state only: the switch-32
handler continues to authorize the accumulated award solely from `10FB`, so a
spinner pulse during the preview follows the unlit 10-point path. Activating
spinner clears `1114` before displaying `10FE` steadily.

## End-of-ball bonus count display

The `C765` bonus entry saves the credit output at `106C-106D` in `1102-1103`
and formats the current player's completed rack count there. All rack bonus
passes use that same count. The `C75C` continuation replaces it with the
completed B-A-L-L letter count; after the entire `C859` phase returns, the
`C762` continuation restores the saved credit display. Stored credit accounting
at `1627-1628` is never used as overlay scratch.

The original Deluxe constants incorrectly named `1069-106A` as the credit
display. Those bytes drive ball/match/service status, so the requested counts
appeared on status while the real credit display retained its credit value.
Canonical `F735-F738` and a controlled libpinmame digit-write probe establish
`106C-106D` as the credit output; the test display indices were correct.

Digit scanning and segment persistence make the rendered display lag the
digit RAM. A controlled `04` to `05` transition produces `09` briefly in
libpinmame; measured transitions settle within eight frames. Both bonus phases
therefore publish their count, then wait 24 ticks of the canonical `100E`
timer (120 Hz, roughly 0.2 seconds) before the first award. This happens once
per phase, outside all multiplier passes, leaving per-award cadence unchanged.
Display checks span the first through last award of each phase. The gap
between the final rack award and first letter award is the count changeover,
and the interval after the final letter award is credit restoration; neither
belongs to a stable bonus-count display window.

If both the active-low partial E-I-G-H-T bits at `1045` and the authoritative
completed B-A-L-L count at `1104` are empty, `C75C` skips the letter count
display/changeover wait and `C762` bypasses `C859` and all letter multiplier
passes. Credits are restored immediately after the rack phase. A completed
B-A-L-L letter still runs the phase even when all E-I-G-H-T inserts are dark;
partial E-I-G-H-T letters still run it when the completed B-A-L-L count is zero.
The initial rack-display wait and all nonempty-phase timing are unchanged.

## Quiet transition into end-of-ball bonus

The matrix dispatcher at `E63A` selects the Outhole handler through `C011`:
`F8A8` waits for the accepted drain, then calls `C615` through the pointer at
`C098`. The score gate and speech adjustment lead to the original `$65`
Scratch callout at `C62D-C631`. Originally, `C632-C636` then sent `$2A`, the
same effect selected by the right orbit at `CB4F`, before `C637` called the
bonus setup at `C71D`. This extra effect could squeal before countdown.

Deluxe replaces only the five-byte `LDAA #$2A` / `JSR $C27E` with NOPs.
The drain sound, speech adjustment, Scratch callout, lamp setup, bonus steps
(`$37` for pool balls and `$38` for letters), and ball transition remain on
their existing paths. The change does not alter the sound transport, interrupt,
PIA, or solenoid timing helpers. Tests exercise empty, pool-only, and
pool-plus-letter bonuses with speech enabled and disabled, including the
last-ball drain, and require no `$2A` command throughout each drain.

## Special knocker at maximum credits

All confirmed Special routes converge at `C1DB`, including the direct-entry
120K/240K rack award. After adding the existing scaled multiplier-aware
points, `DELUXE_COMPLETE_SPECIAL_WITH_KNOCKER` checks the selected Special
action at `1680` bits `30`. A replay uses `F6F8`: its `F73C` comparison
returns carry clear at/above the credit limit, so it returns at `F709`
without adding credit or calling the knocker pointer at `C085`.

Below the limit, the Deluxe continuation leaves that normal replay knock
alone. At the limit, or for a non-replay Special action, it calls the same
`D3A6` knocker routine once, restores the `165F` audit pointer, and resumes
`C1DE`. The original award and audit processing still occur once. This keeps
credits capped, preserves the sound (including the right-orbit double sound),
and also knocks when a Special selects points, Extra Ball, or no operator
award. Ordinary credit/replay paths are unchanged.

`D3A6` selects M14 (Knocker, J7-2) through the unchanged blocking helper at
`F5C2`, with its existing ten-tick pulse and twelve-tick recovery delay.
The PIA writes and interrupt-driven release are unchanged. The build checks
these exact pulse bytes, and local tests check one on/off event pair per
Special. That evidence does not establish physical-machine I/O safety.

## Repeating B-A-L-L Extra Ball and Special awards

The completed-word hook at `CCD4` increments the authoritative active-player
B-A-L-L count at `1104`, writes it through to the selected player's byte at
`110A-110D`, and copies the new nonzero count to the transient award byte at
`114F`. If the counter is already saturated at `$FF`, `114F` stays zero so a
later E-I-G-H-T completion cannot repeatedly collect awards for a count that
did not advance.

After the canonical physical-lamp shift, the variation jump at `CCE9` replaces
the original one-shot `$10BE/$10C1` state machine with
`DELUXE_AWARD_BALL_LETTER_COMPLETION`. OPS manual register 43 is packed in
`$168B` bit `$40`: set is the B/start-of-game mode, clear is the A/delayed
mode. The handler tests `1104 & 1`; B mode awards Extra Ball on odd counts,
while A mode awards it on even counts. It enters the canonical Extra Ball
award path at `C1E9`, preserving the original ball-management behavior.

Both the direct B-A-L-L entry at `C1E9` and operator-configured
Special-to-Extra-Ball awards reach `C239` with canonical action `$20` selected.
Stock code used `$103A/$009A` to change later requests to fallback action `$10`
while one Extra Ball was already pending. Deluxe replaces that suppression
block with `DELUXE_PREPARE_EXTRA_BALL_ACTION`, which increments the shared
saturating counter and retains `$20`; every request therefore continues through
the original `C24D` `$009A/$103A` state changes and `$6E/$1A` sound sequence.
The separate award-history qualifier at `C220-C231` remains canonical. At `C4F6`,
`DELUXE_BEGIN_BALL` consumes one count when an Extra Ball is served. If the
count remains nonzero, the normal periodic hook reached through `C14E`
reasserts the non-audio state tuple from canonical
Extra Ball action `C24D`: `$009A` bit 6 clear with bit 7 retained, plus `$103A`
bits 0-1 clear. This is intentionally later than `C521`, because canonical
transition code can still rewrite those bytes after per-ball initialization.
The next drain therefore keeps the same player and ball number once for every
stored award. The new-game hook at `C4A4` clears `1150`; ordinary player
changes can occur only after the count has reached zero.

Independently, every new count of two or greater enters the Special collector
at `C1D6`. Thus count 3 in B mode and count 2 in A mode execute both award
paths. The common Deluxe hook at `C1DB` still adds multiplier-aware Special
points exactly once, and the canonical operator award and knocker remain in
the same call. `$10C1` bit 7 is rebuilt to blink Extra Ball when the *next*
count has the selected parity; `$10BE` bit 7 remains set after B so the
E-I-G-H-T Special indication stays qualified from A onward. These bytes remain
per-player through the original save/restore slots, but award authority is the
stable Deluxe count rather than either blinking output state.

## Playfield Scores Double and Triple

The authoritative gameplay byte is `CHAMP_COMPLETION_STATE` at `10C0`. New
rules should read this byte, not the blinking lamp-shadow byte at `1041`:

```c
if ((CHAMP_COMPLETION_STATE & 0x20) != 0) {
    /* Playfield Scores Triple is active. */
}
else if ((CHAMP_COMPLETION_STATE & 0x10) != 0) {
    /* Playfield Scores Double is active. */
}
else {
    /* The normal, single playfield value is active. */
}
```

Testing triple first makes the intended precedence explicit. Deluxe's
`DELUXE_CHAMP_COMPLETION_COUNT` is the per-ball milestone counter; it writes
only the scoring states below to `10C0`:

| Value at `10C0` | Meaning for scoring |
| ---: | --- |
| `00` | Normal playfield value; fewer than two CHAMP completions this ball |
| `10` | **Double**; reached on the second CHAMP completion |
| `20` | **Triple**; reached on the fourth CHAMP completion |
| `E0` | **Triple** remains active; reached on the fifth completion and lights both outlane specials |

Switches 17 through 21 share the CHAMP-lane handler at `CAD4`. Each lane first
receives its scaled 300-point award (original 3,000) through `C9F3`, using the multiplier that was
already active. The hook at `CADD` first resolves the ball-start H/A/M skill
shot described below. If normal letter handling continues and the letter is
new, the hook at `CAE4` checks its bit mask.
H (`02`), A (`04`), and M (`08`) always continue directly to the original
recording path. Only C (`01`) and P (`10`) test
`DELUXE_CHAMP_INLANE_REARMED` at `1148`. A locked C/P exits without changing
`1040`; its already-awarded lane score remains. An accepted C/P clears the
latch before the original handler records its bit. Because the test occurs
after the original already-lit check at `CAE0`, repeating an existing C/P does
not consume a valid rearm.

The normal-play dispatcher hook at `E63A` rearms `1148` only for verified
C011 table offsets belonging to either thumper/pop bumper, the saucer,
left/right orbit rollover, center rollover, spinner, numbered pool-ball drops,
and E-I-G-H-T targets. It excludes slings, the rebound, CHAMP lanes, outlanes,
cabinet/service and ball-management switches, and unused matrix positions. The
first new C/P of a ball is armed by `DELUXE_INITIALIZE_BALL`; thereafter one
qualifying shot permits one new C/P. H/A/M neither test nor consume this state.

### Ball-start H-A-M skill shot

`DELUXE_INITIALIZE_BALL` calls `DELUXE_START_CHAMP_SKILL_SHOT` for every ball
served through `C4F6`, including stacked Extra Balls. The current 1-based
player number in `008F` selects one remembered target byte at `1151-1154`.
New-game initialization sets all four bytes to H (`02`). The active target at
`1155` and big-endian timer at `1156-1157` are shared current-ball work only.

The periodic hook decrements the timer and advances `02 -> 04 -> 08 -> 02`
at approximately two-second intervals. Each transition is written immediately
to the active player's byte, so another player's turn cannot overwrite it.
The accepted Outhole event clears only the live target/timer, freezing the
remembered position before bonus and player transition. Every next ball reloads
that player's saved target and a full dwell timer.

The Phase-B serializer at `E111` uses its scratch copy at `1119-111E` whenever
the skill shot is active. On the canonical flash phase it XORs only the selected
H/A/M bit in scratch byte `1119`; authoritative `CHAMP_LANE_STATE` at `1040`
is never changed by the blink.

After the common lane score, `CADD` routes through
`DELUXE_HANDLE_CHAMP_LANE_AFTER_SCORE`. C and P continue without affecting the
opportunity. The first H/A/M clears the live target and timer. A mismatch then
rejoins the original already-collected/new-letter test. A match plays the
CHAMP-completion sound, saves the complete `1040` byte, temporarily sets all
five CHAMP bits, and executes the canonical nine-phase `0C`-delay toggle loop
used at `CAF5-CB05`. It then restores the exact saved byte before calling
`DELUXE_ADVANCE_CHAMP`, so the prior partial letters and the shared spinner-lamp
bits both survive the visible all-green celebration. The matched lane is not
separately added to partial letter progress.

The accepted-switch hook at `E63A` normally clears the initial Called Ball
delay on the first playfield closure. While the skill opportunity is live it
exempts H/A/M handler offsets `48`, `4A`, and `4C`; the resolving lane therefore
cannot make the `Get the ... ball` prompt replace the CHAMP-complete sound.
Called Ball remains on its original ball-start countdown, while a later normal
playfield closure after a miss retains the established immediate-call rule.

When all five accepted letters are complete, the hook at `CB07` calls
`DELUXE_ADVANCE_CHAMP`. Its first action rearms the C/P latch at `1148`, so a
completed word makes the next new C or P immediately available irrespective
of which letter completed that word. Completion 1 raises switch 01 Right
Thumper Bumper to the scaled 3,000 path, completion 2 selects double,
completion 3 raises switch 02 Left Thumper Bumper to the same 3,000 path,
completion 4 selects triple, and completion 5 selects `E0`, lights both
outlane specials, and sends a 30,000 base through the authoritative playfield
multiplier. Every later completion repeats that multiplier-aware base award.
Because 3x was earned on completion 4, completion 5 and later award 90,000 for
the milestone. The CHAMP lane itself scores first, so its normal 3,000 base at
3x adds another 9,000 and makes the complete switch-event movement 99,000.
The qualification path has no call or branch to the Special collectors at
`C1D6/C1DB`; it does not add the separate Special-collection award, sound,
knocker, or adjustment behavior.

The two thumper pointers at `C01D` and `C01F` lead to separate Deluxe
handlers. Each preserves sound command `20` and the common score/tilt gate,
then chooses the stock scaled 1,000 or upgraded scaled 3,000 value from
`DELUXE_CHAMP_COMPLETION_COUNT`. Both values pass through the authoritative
`10C0` multiplier helper, producing 3,000/6,000/9,000 after qualification.
The counter saturates at completion 5 and is cleared by the per-ball
initialization path, preventing an overflow from removing the pop upgrades.

The periodic lamp-animation code at `C1B3-C1B8` XORs `10C0` into `1041`,
making the corresponding Double/Triple and later-completion lamps blink.
Because `1041` alternates as part of that animation, it is only an output
shadow and is not a safe rule condition. `10C0` is the stable source of truth.

The per-ball initialization entry at `C4F6` clears `10C0` at `C507`, while
`DELUXE_INITIALIZE_BALL` clears `DELUXE_CHAMP_COMPLETION_COUNT`. Double,
triple, outlane qualification, and the upgraded thumper values therefore last
only for the current ball; they are not persistent per-player state restored
on a later ball.
