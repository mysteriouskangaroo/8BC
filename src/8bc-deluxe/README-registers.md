# Eight Ball Champ Deluxe registers

Operator register reference for the current Deluxe ROM. Original register
names and ranges follow the [operations manual](../../docs/Eight_Ball_Champ_OPS.pdf),
printed page **1-5** (PDF page 10). Deluxe-specific details follow the table.
For full gameplay behavior, see [game rules](gamerules.md).

Use the normal service keypad: enter the register number, press **ENTER**,
enter the new value, then press **ENTER** again. Audit entries below are
bookkeeping counters rather than gameplay adjustments; see the manual before
clearing them. All register numbers and entries are decimal.

| Register | Meaning | Entry / options |
| ---: | --- | --- |
| 1 | Total plays | Audit |
| 2 | Total replays | Audit |
| 3 | Coins, chute 1 | Audit |
| 4 | Coins, chute 2 | Audit |
| 5 | Coins, chute 3 | Audit |
| 6 | Times high score beaten | Audit |
| 7 | Game percentage | Audit |
| 8 | Game time, minutes | Audit |
| 9 | Service meter | Audit |
| 10 | Current credits / service-credit entry | `0–5` for service entry; accumulated credits can be higher |
| 11 | Specials awarded from panel | Audit |
| 12 | Score threshold 1 | `0–9,999,999`; `0` disables |
| 13 | Score threshold 2 | `0–9,999,999`; `0` disables |
| 14 | Score threshold 3 | `0–9,999,999`; `0` disables |
| 15 | High Score to Date | `0–9,999,999` |
| 16 | Maximum credits allowed | `1–40` |
| 17 | Coin pricing option | `0–99`; `0` selects custom pricing in registers 18–22 |
| 18 | Custom coin option, chute 1 | `1–50` |
| 19 | Custom coin option, chute 2 | `1–50` |
| 20 | Custom coin option, chute 3 | `1–50` |
| 21 | Custom coins factor | `1–50` |
| 22 | Custom bonus credits | `0–50` |
| 23 | Balls per game | `1–5` |
| 24 | Scoring-threshold award mode | `0` none; `1` novelty/points; `2` Extra Ball; `3` replay |
| 25 | Special award mode | `0` none; `1` novelty/points; `2` Extra Ball; `3` replay |
| 26 | High-score award | `0–3` credits |
| 27 | Sound mode | `0–3` |
| 28 | German only | `0–9,999,999` (manual designation) |
| 29 | Match | `0` off; `1` on |
| 30 | Display credits | `0` no; `1` yes |
| 31 | Replays allowed per player per game | `0` one; `1` unlimited |
| 32 | Specials awarded from threshold 1 | Audit |
| 33 | Specials awarded from threshold 2 | Audit |
| 34 | Specials awarded from threshold 3 | Audit |
| 35 | Specials awarded from 120K | Audit |
| 36 | Specials awarded from E-I-G-H-T | Audit |
| 37 | Specials awarded from roll-up lanes | Audit |
| 38 | Specials awarded from left outlane | Audit |
| 39 | Specials awarded from right outlane | Audit |
| 40 | Not used | — |
| 41 | Extra Balls awarded | Audit |
| 42 | Free play | `65` free play; any other entry coin operated |
| 43 | Extra Ball / B-A-L-L option | `1` B; `0` A; see Deluxe notes below |
| 44 | Rack Special at 120K / 240K | `1` award with 120K; `0` award with 240K |
| 45 | Number of Specials from 120K / 240K | `0` one per game; `1` unlimited |
| 46 | Recall C-H-A-M-P lights out | `0` no; `1` yes |
| 47 | Attract speech | `0` no; `1` yes |
| 48 | Recall roll-up / orbit values | `0` reset between balls; `1` retain between balls |
| 49 | Spinner starting value | `0` printed 100 points; `1` printed 1,000 points |
| 50 | Sound board | `0` Cheap Squeak; `1` Squawk & Talk |
| 51 | Roll-up lanes Special flashes with | `0` 100K; `1` 90K; `2` 80K; `3` 70K; `4` 60K; `5` 50K; `6` 10K; `7` 30K (printed values) |
| **52** | **Deluxe spinner scoring timeout** | **`0–60`; `0` = default 12 seconds; `1–60` = seconds** |
| **53** | **Deluxe divide-by-ten scoring** | **`0` off (default, original units); `1` on** |

## Deluxe details

### 53 — Divide-by-ten scoring (new)

- `0` awards original playfield/manual point values (**default**).
- `1` divides every gameplay and end-of-ball bonus award by ten. Temporary
  award displays use the same setting.
- Fresh NVRAM and the first upgrade from an older ROM initialize this register
  to `0`, without division. An explicitly saved `0` or `1`
  survives games and power cycles. Entries above `1` are rejected.

For example, an uncalled sunk ball awards **2,500** with `0`, or **250** with
`1`, before playfield multipliers. The setting changes score units; the ROM
still drives seven-digit displays. Existing scores, high scores and registers
12–15 are not converted when this setting changes. Set thresholds in the
desired displayed units and begin a new game after changing the setting.

### 52 — Spinner scoring timeout (new)

Sets how long the spinner keeps its active scoring value after the last
scoring pulse. The first hit of a qualified spinner starts the timer; every
subsequent pulse while it is scoring restarts the full countdown.

- `0`, including an unset register, means **12 seconds**. The service display
  still shows `0`.
- `1–60` selects that many seconds. Values above `60` are rejected.
- The setting survives games and power cycles.
- Expiration ends the spinner scoring window. It preserves any orbit collect
  that has since been activated.
- Further pulses during the same scoring window do not relight the saucer's
  7x/8x/10x progression. A newly qualified spinner can be collected once,
  including while a previous scoring window is still running.

For example, `30` keeps the active value for 30 seconds after the last pulse.
Seconds are based on the game's 120-tick-per-second timer as measured in
libpinmame. Actual-machine timing can differ; this register allows adjustment
without changing the ROM.

### 48 — Orbit-value recall

`1` retains each player's orbit value for their next ball. `0` resets it so
the next orbit activation starts at the printed **10,000** value (**1,000
displayed points with register 53 = 1**). The same choice applies to both orbits.

This setting controls value recall only. Each player can collect **one orbit
Special per game**, shared by the left and right orbits. Later balls, Extra
Balls, and disabling recall preserve that player's collected-Special latch.
Other players have their own allowance; a new game resets it for everyone.

### 43 — B/A Extra Ball option

The manual calls this “X-ball option”: `1` flashes Extra Ball at the beginning;
`0` flashes it when B of B-A-L-L is made. Deluxe carries that choice through
its extended B-A-L-L count:

- `1` (B): odd-numbered letters **1, 3, 5, …** award an Extra Ball.
- `0` (A): even-numbered letters **2, 4, 6, …** award an Extra Ball.

### Score entries and printed values

With register **53 = 1**, Deluxe scores gameplay awards at **one tenth** of the
original playfield/manual values. With **53 = 0**, it uses original units.
Registers **12–15** always use the actual displayed score: enter **150,000**
for an original 1,500,000 threshold with division enabled, or **1,500,000**
with division disabled. Register **49** selects **10 / 100** displayed points
with division enabled, or **100 / 1,000** with it disabled. Register **51**
uses the printed insert values listed in the table.

### Special awards

Register **25** still selects the original Special award action. Deluxe also
adds its Special points and fires the knocker once for every collected
Special, including when credits are already at the register **16** limit.
The credit limit still applies. Register **31** does not renew a player's
orbit Special allowance.

## Service test functions

These are keypad function numbers, separate from the register table.

| Function | Test |
| ---: | --- |
| 90 | Lamps |
| 91 | Displays |
| 92 | Solenoids |
| 93 | Sound |
| 94 | Stuck switches |
