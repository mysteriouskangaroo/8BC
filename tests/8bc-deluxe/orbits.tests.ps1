param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# Deluxe orbits: inactive orbit shots, the active left and right collects (score,
# sound, arrow chase, value advance, value preview), the 100,000/Special
# terminal state, and collection in both the opening and repeating orbit
# stages, all by play on one player's first two balls.
#
# Each orbit collect needs the collect cycle (collect-cycle.tests.ps1): after
# it, the spinner is inactive; a newly sunk ball activates it; its first pulse
# moves the location to orbit inactive; the next newly sunk ball activates the
# orbit. The "current value" an active orbit shows is read from the orbit-value
# arrows (GameNames.psd1 Lamps 'Rollover Lanes ...'): the printed legends of
# the lit arrows add up to it.
# Clauses of gamerules.md "Required gameplay verification" checked here
# (tools/tests/Test-DeluxeCoverage.ps1):
# Clause: Verify an inactive left-orbit shot
# Clause: Verify the left rollover advances
# Clause: Verify an inactive left rollover
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force

$Doc = 'src/8bc-deluxe/gamerules.md "Required gameplay verification"'
$Left = 'src/8bc-deluxe/gamerules.md "Left orbit"'
$Right = 'src/8bc-deluxe/gamerules.md "Right orbit"'
$Rules = 'src/8bc-deluxe/gamerules.md "Existing rules established in the original ROM"'
$Specials = 'src/8bc-deluxe/gamerules.md "Specials"'

# "Left orbit"/"Right orbit": either inactive orbit awards 500. Left always
# uses the center rollover's $31 sound. Right advances 10,000 with one $2A below
# maximum, but at 100,000 uses $31 and does nothing else.
$Unlit = 500
$CenterSound = 0x31
# "Required gameplay verification": the left collect advances the printed
# value by 10,000 (Deluxe 1,000), the right by 20,000 (Deluxe 2,000),
# saturating at 100,000/Special. Left scores the current printed value / 10;
# right scores twice that amount.
$LeftStep = 10000
$RightStep = 20000
$Terminal = 100000
# Activating promotes the 5,000 baseline to the printed 10,000.
$FirstValue = 10000
# "Left orbit": the active left collect keeps its "original single
# collect-sound path". The original ROM sends one command, $00: CB53 loads
# selector $29 into B and calls CAAA, which stores it at 1024 and calls F4DF;
# F4DF leaves B = (~103A) & C0, zero once the score gate passes; CB59-CB5B
# then do TBA / JSR C27E (src/originals/asm/modules, CB4F data bytes and
# CHECK_SCORE_GATE_LAMP_BITS). tests/compare/original-vs-deluxe-orbit-sound
# checks the Deluxe collect against the canonical source build. "Right orbit":
# every active collect sends "$2A twice back-to-back", including at 100,000.
$LeftSound = 0x00
$RightSound = 0x2A
# "Back-to-back": no other command between them and at most 30 frames apart
# (the brief's continuous-flow gap).
$BackToBackFrames = 30
# "Right orbit": the terminal collector sends $6F twice consecutively.
$SpecialSound = 0x6F
# "Specials": collecting any special also awards 25,000 at 1x, in addition to
# the orbit's own 10,000 ("Existing rules").
$SpecialPoints = 25000
# "approximately three seconds": FramesPerSecond x 3 +- 20%.
$Fps = (Get-EbcNames).FramesPerSecond
$BlinkMin = [int]($Fps * 3 * 0.8); $BlinkMax = [int]($Fps * 3 * 1.2)
# OPS manual p. 1-5 register 51, "Roll up lanes spcl flash with": 0 = 100K
# (fresh NVRAM holds FF and the special never lights; tests/originals/rollovers).
$SpecialRegister = 51
$SpecialSetting = 0
$AwardRegister = 25
$AwardReplay = 3
# The orbit preview timer (src/8bc-deluxe/asm/symbols.inc
# DELUXE_ORBIT_PREVIEW_TIMER, 1115), read only to find the frame the preview
# starts after the chase.
$PreviewTimer = 0x1115
# A spinner pulse: unlit 10 ("Spinner"); an active pulse starts spinner
# collecting, which defaults to twelve seconds without a pulse (register 52 = 0).
$SpinnerUnlit = 10
$SpinnerStopFrames = $Fps * 13

$ArrowValues = @(10000, 20000, 30000, 40000)
$ArrowLamps = @($ArrowValues | ForEach-Object { Get-EbcLampNumber ('Rollover Lanes {0:N0}' -f $_) })
$SpecialLamp = Get-EbcLampNumber 'Rollover Lanes Special'
$Knocker = Get-EbcSolenoid 'Knocker'
$LampSampleFrames = 32

$GroupOf = @{ 1 = 'Drop Target 1,2,9,10'; 2 = 'Drop Target 1,2,9,10'; 3 = 'Drop Target 3,11'; 4 = 'Drop Target 4,5,12,13'
              5 = 'Drop Target 4,5,12,13'; 6 = 'Drop Target 6,14'; 7 = 'Drop Target 7,15' }
$LatchOf = @{ 'Drop Target 1,2,9,10' = 0x01; 'Drop Target 3,11' = 0x04; 'Drop Target 4,5,12,13' = 0x08; 'Drop Target 6,14' = 0x20; 'Drop Target 7,15' = 0x40 }
$ResetBy = @{}
$standups = (Get-EbcNames).StandupDropGroups
foreach ($s in $standups.Keys) { $ResetBy[$standups[$s]] = $s }

# Sound commands since event index $Since, as [frame, byte] pairs. Speech
# prompts (41-80, HARDWARE_MAP response map) are kept apart from the sound
# commands a hit's clause names. libpinmame
# reports each command twice, the byte then the byte shifted right four
# (GameNames.psd1 Sounds), so the shifted copy is dropped.
function Get-Commands([int]$Since) {
    $ev = @(Get-EbcEvents -Since $Since | Where-Object { ($_ -split ' ')[1] -eq 'snd' } | ForEach-Object { $f = $_ -split ' '; [PSCustomObject]@{ F = [int]$f[0]; B = [int]$f[3] } })
    for ($i = 0; $i -lt $ev.Count; $i++) {
        $ev[$i]
        if ($i + 1 -lt $ev.Count -and $ev[$i + 1].F -eq $ev[$i].F -and $ev[$i + 1].B -eq ($ev[$i].B -shr 4)) { $i++ }
    }
}
function Format-Commands($c) { (@($c | ForEach-Object { '{0:X2}' -f $_.B }) -join ' ') }
# The printed value the lit arrows show (steady, sampled once).
function Get-ArrowValue { $v = 0; for ($k = 0; $k -lt 4; $k++) { if (Get-EbcLamp -Number $ArrowLamps[$k]) { $v += $ArrowValues[$k] } }; $v }
function Get-ArrowPattern { (@(0..3 | ForEach-Object { if (Get-EbcLamp -Number $ArrowLamps[$_]) { '#' } else { '.' } }) -join '') }
function Get-SpecialLit { $n = 0; for ($k = 0; $k -lt $LampSampleFrames; $k++) { Step-EbcFrames -Frames 1; if (Get-EbcLamp -Number $SpecialLamp) { $n++ } }; $n }
function Format-Special([int]$n) { if ($n -eq 0) { 'dark' } elseif ($n -eq $LampSampleFrames) { 'steady' } else { 'flashing' } }

# A newly sunk ball: the lowest unsunk ball 1-7 (re-arming its group when
# down), or the lit 8-ball at the saucer once 1-7 are sunk.
function Invoke-NewSink {
    $sunk = Get-EbcSunkBalls
    $next = @(1..7 | Where-Object { -not ($sunk -band (1 -shl ($_ - 1))) })
    if (-not $next.Count) { Invoke-EbcScoredHit 'Saucer' -AfterSolenoid 'Saucer' | Out-Null; Step-EbcFrames -Frames 30; return }
    $g = $GroupOf[$next[0]]
    if ((Read-EbcByte (Get-EbcRamAddress 'DROP_TARGET_SWITCH_CLOSURE_LATCHES')) -band $LatchOf[$g]) { Invoke-EbcScoredHit $ResetBy[$g] -AfterSolenoid $g | Out-Null }
    Invoke-EbcScoredHit $g | Out-Null
    if ((Get-EbcSunkBalls) -eq $sunk) { throw "$g sank no new ball" }
}
# From spinner inactive to an active orbit: checks the spinner is unlit,
# activates it, takes its first pulse, waits for spinner collecting to end,
# and activates the orbit. Returns the unlit spinner score.
function Step-ToActiveOrbit {
    $unlit = Invoke-EbcScoredHit 'Spinner'
    Invoke-NewSink
    Invoke-EbcScoredHit 'Spinner' | Out-Null
    Step-EbcFrames -Frames $SpinnerStopFrames
    Invoke-NewSink
    Step-EbcFrames -Frames 30
    $unlit
}
# An active orbit collect, read frame by frame for $Frames frames from the
# closure, then settled. Returns the value shown before it, the score change,
# the sound commands, the arrow patterns per frame, the preview's start frame,
# the last frame an arrow was lit, and the knocker pulses.
function Invoke-Collect([string]$Side, [int]$Frames = 420) {
    $shown = Get-ArrowValue
    $p = [int](Get-EbcCurrentPlayer)
    $addr = Get-EbcRamAddress "ScoreBuffer$p"
    $read = { $t = Get-EbcScoreBufferText $addr; if ($t -eq '') { [long]0 } else { [long]$t } }
    $before = & $read
    $credits = Get-EbcCredits
    $seen = Get-EbcEventCount
    $n = Get-EbcSwitch "$Side Rollover Button"
    $trace = @(); $previewAt = -1; $lastLit = -1
    for ($k = 0; $k -lt $Frames; $k++) {
        if ($k -eq 0) { Set-EbcSwitch -Number $n -Closed $true }
        if ($k -eq 4) { Set-EbcSwitch -Number $n -Closed $false }
        Step-EbcFrames -Frames 1
        $pat = Get-ArrowPattern
        $trace += $pat
        if ($previewAt -lt 0 -and (Read-EbcByte $PreviewTimer) -ne 0) { $previewAt = $k }
        if ($pat -ne '....') { $lastLit = $k }
    }
    # Settle: the pending score (0094-0099) empty and the score unchanged for
    # 150 frames, as Invoke-EbcScoredHit waits.
    $pendingAt = Get-EbcRamAddress 'PENDING_SCORE_10S'
    $last = & $read; $stable = 0
    for ($w = 0; $stable -lt 150; $w++) {
        if ($w -gt 3000) { throw "the $Side collect did not settle" }
        Step-EbcFrames -Frames 1
        $now = & $read
        if ($now -eq $last -and @(Read-EbcRam -Address $pendingAt -Count 6 | Where-Object { $_ -ne 0 }).Count -eq 0) { $stable++ } else { $stable = 0; $last = $now }
    }
    $all = @(Get-Commands $seen)
    [PSCustomObject]@{
        Side = $Side; Shown = $shown; Award = (& $read) - $before; Credits = (Get-EbcCredits) - $credits
        Commands = @($all | Where-Object { $_.B -lt 0x41 -or $_.B -gt 0x80 }); AllCommands = $all; Trace = $trace; PreviewAt = $previewAt; LastLit = $lastLit
        Knocks = @(Get-EbcEvents -Since $seen | Where-Object { $_ -match "^\d+ sol $Knocker 1$" }).Count
    }
}
# The chase: the four arrows light one at a time from 10,000 up to 40,000.
function Test-Chase($c) {
    $want = @('#...', '.#..', '..#.', '...#'); $i = 0
    foreach ($t in $c.Trace) { if ($i -lt 4 -and $t -eq $want[$i]) { $i++ } }
    $i -eq 4
}
# The preview: the arrows after the preview starts show one pattern, blinking.
# The lamp outputs lag the timer by a frame or two, so the chase's last arrow
# can still show at the preview's start; that leading run is skipped.
function Get-PreviewValue($c) {
    $tail = @($c.Trace[$c.PreviewAt..($c.Trace.Count - 1)])
    $chaseEnd = $c.Trace[$c.PreviewAt - 1]
    $final = @($tail | Where-Object { $_ -ne '....' })[-1]
    $i = 0; if ($chaseEnd -ne $final) { while ($i -lt $tail.Count -and $tail[$i] -eq $chaseEnd) { $i++ } }
    $pats = @($tail[$i..($tail.Count - 1)] | Where-Object { $_ -ne '....' } | Select-Object -Unique)
    if ($pats.Count -ne 1) { return "patterns [$($pats -join ', ')]" }
    $v = 0; for ($k = 0; $k -lt 4; $k++) { if ($pats[0][$k] -eq '#') { $v += $ArrowValues[$k] } }
    $v
}
function Get-BlinkFrames($c) { if ($c.PreviewAt -lt 0) { -1 } else { $c.LastLit - $c.PreviewAt + 1 } }
function Format-Collect($c) {
    "{0} collect of {1}: award {2}, chase {3}, preview shows {4}, arrows dark after {5}" -f $c.Side, $c.Shown, $c.Award, (Test-Chase $c), (Get-PreviewValue $c), ($c.Trace[-1] -eq '....')
}
function Want-Collect([string]$Side, [int]$From, [int]$To) {
    $award = if ($Side -eq 'Right') { $From / 5 } else { $From / 10 }
    "{0} collect of {1}: award {2}, chase True, preview shows {3}, arrows dark after True" -f $Side, $From, $award, $To
}

Start-EbcGame -ScoreScale 1
Enter-EbcServiceMode | Out-Null
Set-EbcAdjustment -Number $SpecialRegister -Value $SpecialSetting | Out-Null
Set-EbcAdjustment -Number $AwardRegister -Value $AwardReplay | Out-Null
Exit-EbcServiceMode | Out-Null
Add-EbcCredit | Out-Null
Start-EbcPlay | Out-Null
Step-EbcFrames -Frames 120

# ---- Ball 1: inactive shots at the opening orbit stage ----
$seen = Get-EbcEventCount
$center = Invoke-EbcScoredHit 'Center Rollover Button'
$centerCmds = @(Get-Commands $seen | Where-Object { $_.B -lt 0x41 -or $_.B -gt 0x80 })   # speech excluded
$seen = Get-EbcEventCount
$inactiveLeft = Invoke-EbcScoredHit 'Left Rollover Button'
$inactiveLeftCommands = @(Get-Commands $seen | Where-Object { $_.B -lt 0x41 -or $_.B -gt 0x80 })
$inactiveRightAdvance = Invoke-Collect 'Right'
# The first newly sunk ball activates the opening orbit stage.
Invoke-NewSink
Step-EbcFrames -Frames 30
$c = @()
$c += Invoke-Collect 'Left'                       # opening stage, 10K -> 20K
$spin = @(Step-ToActiveOrbit)
$c += Invoke-Collect 'Right'                      # repeating stage, 20K -> 40K
$spin += Step-ToActiveOrbit
$c += Invoke-Collect 'Right'                      # 40K -> 60K
$spin += Step-ToActiveOrbit
$c += Invoke-Collect 'Right'                      # 60K -> 80K
$spin += Step-ToActiveOrbit
$c += Invoke-Collect 'Left'                       # repeating stage, 80K -> 90K
$spin += Step-ToActiveOrbit
$c += Invoke-Collect 'Right'                      # 90K -> 100K, no wrap

Test-EbcItem -Name 'An inactive left orbit scores 500 without advancing and uses the center rollover sound ($31)' -Doc "$Doc; $Left" -Body {
    $seen = "center [$(Format-Commands $centerCmds)]; inactive left $inactiveLeft [$(Format-Commands $inactiveLeftCommands)]"
    $want = 'center [{0:X2}]; inactive left {1} [{0:X2}]' -f $CenterSound, $Unlit
    Assert-EbcEqual -Expected $want -Actual $seen -What 'inactive left orbit at the start of ball 1'
}
Test-EbcItem -Name 'Below maximum, an inactive right orbit scores 500, advances 10,000 with one $2A, and previews the new value without activating the collect' -Doc "$Doc; $Right" -Body {
    $seen = "award $($inactiveRightAdvance.Award); sounds [$(Format-Commands $inactiveRightAdvance.Commands)]; preview $(Get-PreviewValue $inactiveRightAdvance); first activation $($c[0].Shown)"
    $want = "award $Unlit; sounds [{0:X2}]; preview $FirstValue; first activation $FirstValue" -f $RightSound
    Assert-EbcEqual -Expected $want -Actual $seen -What 'inactive right advance at the start of ball 1'
}
Test-EbcItem -Name 'The left rollover advances by 10,000 and scores the current value; the right advances by 20,000 and scores double the current value, with one chase and preview' -Doc "$Doc; $Left; $Right; $Rules" -Body {
    $seen = @($c | ForEach-Object { Format-Collect $_ })
    $want = @(
        (Want-Collect 'Left' $FirstValue ($FirstValue + $LeftStep)),
        (Want-Collect 'Right' 20000 (20000 + $RightStep)),
        (Want-Collect 'Right' 40000 (40000 + $RightStep)),
        (Want-Collect 'Right' 60000 (60000 + $RightStep)),
        (Want-Collect 'Left' 80000 (80000 + $LeftStep)),
        (Want-Collect 'Right' 90000 $Terminal))
    Assert-EbcEqual -Expected $want -Actual $seen -What 'collects on ball 1 (each value shown is the previous preview)'
    $displayedSteps = @(
        ((Get-PreviewValue $c[0]) - $c[0].Shown) / 10
        ((Get-PreviewValue $c[1]) - $c[1].Shown) / 10
    )
    Assert-EbcEqual -Expected @((10000 / 10), (20000 / 10)) -Actual $displayedSteps -What 'Deluxe-scaled left and right value advances'
}
Test-EbcItem -Name 'Every active right rollover award is exactly twice the lit arrow value under the Deluxe scale' -Doc "$Doc; $Right" -Body {
    $seen = @($c | Where-Object { $_.Side -eq 'Right' } | ForEach-Object { "shown $($_.Shown), award $($_.Award)" })
    $want = @($c | Where-Object { $_.Side -eq 'Right' } | ForEach-Object { "shown $($_.Shown), award $($_.Shown / 5)" })
    Assert-EbcEqual -Expected $want -Actual $seen -What 'right-side score before each 20,000 advance'
}
Test-EbcItem -Name 'A right advance from 90,000 stops at 100,000/Special with no wrap' -Doc "$Doc; $Right" -Body {
    Assert-EbcEqual -Expected $Terminal -Actual (Get-PreviewValue $c[5]) -What 'value previewed after the right collect of 90,000 (90,000 + 20,000 saturates)'
}
Test-EbcItem -Name 'Every orbit collect moves the collect to spinner inactive' -Doc "$Doc; $Left; $Right" -Body {
    # Read by the first spinner pulse after each collect.
    Assert-EbcEqual -Expected (@($SpinnerUnlit) * $spin.Count) -Actual $spin -What 'spinner score after each collect'
}
Test-EbcItem -Name 'The active left collect uses only its original single collect sound' -Doc "$Doc; $Left" -Body {
    $seen = @($c | Where-Object { $_.Side -eq 'Left' } | ForEach-Object { "left collect of $($_.Shown): [$(Format-Commands $_.Commands)]" })
    $want = @($c | Where-Object { $_.Side -eq 'Left' } | ForEach-Object { "left collect of $($_.Shown): [{0:X2}]" -f $LeftSound })
    Assert-EbcEqual -Expected $want -Actual $seen -What 'sound commands of each active left collect'
}
Test-EbcItem -Name 'The active right collect sends $2A twice back-to-back before the terminal value' -Doc "$Doc; $Right" -Body {
    $seen = @($c | Where-Object { $_.Side -eq 'Right' } | ForEach-Object {
        $r = @($_.Commands | Where-Object { $_.B -eq $RightSound })
        $first2 = @($_.Commands | Select-Object -First 2)
        $b2b = $r.Count -eq 2 -and $first2.Count -eq 2 -and $first2[0].B -eq $RightSound -and $first2[1].B -eq $RightSound -and ($first2[1].F - $first2[0].F) -le $BackToBackFrames
        "right collect of $($_.Shown): `$2A sent $($r.Count) times, first two commands back-to-back $b2b" })
    $want = @($c | Where-Object { $_.Side -eq 'Right' } | ForEach-Object { "right collect of $($_.Shown): `$2A sent 2 times, first two commands back-to-back True" })
    Assert-EbcEqual -Expected $want -Actual $seen -What "right collects below 100,000 (commands: $(($c | Where-Object { $_.Side -eq 'Right' } | ForEach-Object { '[' + (Format-Commands $_.Commands) + ']' }) -join ' '))"
}
Test-EbcItem -Name "The left and right advances blink the new value for about three seconds (timing window: $BlinkMin-$BlinkMax frames)" -Doc "$Doc; $Left; $Right" -Body {
    $seen = @($c | ForEach-Object { $f = Get-BlinkFrames $_; "$($_.Side) collect of $($_.Shown): " + $(if ($f -ge $BlinkMin -and $f -le $BlinkMax) { 'in window' } else { "$f frames" }) })
    $want = @($c | ForEach-Object { "$($_.Side) collect of $($_.Shown): in window" })
    Assert-EbcEqual -Expected $want -Actual $seen -What 'frames from the preview start to the last lit arrow'
}

# ---- The 100,000/Special terminal state ----
# At spinner inactive after the 90K -> 100K collect.
$specSpinner = Get-SpecialLit
$spin2 = Invoke-EbcScoredHit 'Spinner'
Invoke-NewSink                                  # spinner active
Invoke-EbcScoredHit 'Spinner' | Out-Null        # orbit inactive
Step-EbcFrames -Frames $SpinnerStopFrames
$specInactive = Get-SpecialLit
$seen = Get-EbcEventCount
$inactiveLeft = Invoke-EbcScoredHit 'Left Rollover Button'
$inactiveKnocks = @(Get-EbcEvents -Since $seen | Where-Object { $_ -match "^\d+ sol $Knocker 1$" }).Count
$specAfterInactive = Get-SpecialLit
$seen = Get-EbcEventCount
$inactiveRightMax = Invoke-EbcScoredHit 'Right Rollover Button'
$inactiveRightMaxCommands = @(Get-Commands $seen | Where-Object { $_.B -lt 0x41 -or $_.B -gt 0x80 })
$inactiveRightMaxPreview = Read-EbcByte $PreviewTimer
$inactiveRightMaxArrows = Get-ArrowValue
Invoke-NewSink                                  # orbit active at 100K
Step-EbcFrames -Frames 30
$specActive = Get-SpecialLit
$special = Invoke-Collect 'Right'
$specAfterCollect = Get-SpecialLit
$spin3 = Step-ToActiveOrbit
$specRelit = Get-SpecialLit
$after = Invoke-Collect 'Left'

Test-EbcItem -Name 'An inactive left rollover at the retained 100,000/Special state scores only 500 and does not consume the special' -Doc "$Doc; $Left" -Body {
    $seen = "inactive left: $inactiveLeft, knocks $inactiveKnocks; special after it $(Format-Special $specAfterInactive), then $(Format-Special $specActive) once the orbit activates"
    $want = "inactive left: $Unlit, knocks 0; special after it dark, then flashing once the orbit activates"
    Assert-EbcEqual -Expected $want -Actual $seen -What 'left rollover with the orbit inactive at 100,000'
}
Test-EbcItem -Name 'At 100,000/Special, an inactive right rollover scores only 500 with $31 and starts no advance preview' -Doc "$Doc; $Right" -Body {
    $seen = "award $inactiveRightMax; sounds [$(Format-Commands $inactiveRightMaxCommands)]; preview timer $inactiveRightMaxPreview; arrows $inactiveRightMaxArrows"
    $want = "award $Unlit; sounds [{0:X2}]; preview timer 0; arrows 0" -f $CenterSound
    Assert-EbcEqual -Expected $want -Actual $seen -What 'maxed inactive right rollover'
}
Test-EbcItem -Name 'The special indication is hidden while neither orbit is active, blinks when the orbit activates, and hides again when that collect advances' -Doc "$Doc; $Left; $Right" -Body {
    $seen = "spinner inactive: $(Format-Special $specSpinner); orbit inactive: $(Format-Special $specInactive); orbit active: $(Format-Special $specActive); after the collect: $(Format-Special $specAfterCollect)"
    $want = 'spinner inactive: dark; orbit inactive: dark; orbit active: flashing; after the collect: dark'
    Assert-EbcEqual -Expected $want -Actual $seen -What 'Rollover Lanes Special lamp with 100,000 retained'
}
Test-EbcItem -Name 'The active right orbit at 100,000 scores double arrow value and retains one complete Special award' -Doc "$Doc; $Rules; $Right; $Specials" -Body {
    # Double the orbit's 10,000 plus one copy of the 25,000 Special points;
    # register 25 = replay proves the original adjustment award ran once.
    $six = @($special.AllCommands | Where-Object { $_.B -eq $SpecialSound }).Count
    $seen = "value shown $($special.Shown); score $($special.Award); credits +$($special.Credits); `$6F sent $six"
    $want = "value shown $Terminal; score $(2 * ($Terminal / 10) + $SpecialPoints); credits +1; `$6F sent 2"
    Assert-EbcEqual -Expected $want -Actual $seen -What "right collect at 100,000 (commands [$(Format-Commands $special.Commands)])"
}
Test-EbcItem -Name 'At 100,000 the right collect sends $2A twice and then two consecutive $6F Super commands' -Doc "$Doc; $Right" -Body {
    $six = @($special.AllCommands | Where-Object { $_.B -eq $SpecialSound })
    $backToBack = $six.Count -eq 2 -and ($six[1].F - $six[0].F) -le $BackToBackFrames
    $seen = "commands [$(Format-Commands $special.Commands)], `$6F sent $($six.Count), back-to-back $backToBack"
    Assert-EbcEqual -Expected 'commands [2A 2A], $6F sent 2, back-to-back True' -Actual $seen -What 'right collect at 100,000'
    Assert-EbcEqual -Expected @(0x2A, 0x2A, 0x6F, 0x6F) -Actual @($special.AllCommands | Select-Object -First 4 | ForEach-Object { $_.B }) -What 'double-value sound before Special speech'
}
Test-EbcItem -Name 'A right advance from 100,000 stays at 100,000/Special, and a later orbit activation restores 100,000' -Doc "$Doc; $Right; $Left" -Body {
    # The special was collected, so it is not relit this ball ("Left orbit":
    # the 10A0 latch); the value still scores.
    $seen = "preview after the right collect of 100,000: $(Get-PreviewValue $special); spinner $spin3; next activation shows $($after.Shown), special $(Format-Special $specRelit); left collect scores $($after.Award)"
    $want = "preview after the right collect of 100,000: $Terminal; spinner $SpinnerUnlit; next activation shows $Terminal, special dark; left collect scores $($Terminal / 10)"
    Assert-EbcEqual -Expected $want -Actual $seen -What 'after the 100,000 collect'
}

# Repeat at 100K after the player's once-per-game Special has been consumed.
$null = Step-ToActiveOrbit
$repeatRight = Invoke-Collect 'Right'
Test-EbcItem -Name 'The active right collect keeps its double-value sound at 100,000 after the Special has been collected' -Doc "$Doc; $Right; $Specials" -Body {
    Assert-EbcEqual -Expected '2A 2A' -Actual (Format-Commands $repeatRight.Commands) -What 'repeat terminal right-orbit sound'
    Assert-EbcEqual -Expected ($Terminal / 5) -Actual $repeatRight.Award -What 'double displayed arrow value without another Special'
    Assert-EbcEqual -Expected 0 -Actual @($repeatRight.AllCommands | Where-Object { $_.B -eq $SpecialSound }).Count -What 'no repeated Special speech'
    Assert-EbcEqual -Expected 0 -Actual $repeatRight.Credits -What 'no repeated Special credit'
    Assert-EbcEqual -Expected 0 -Actual $repeatRight.Knocks -What 'no repeated Special knock'
}

# ---- Ball 2: the right rollover collects the opening stage ----
Invoke-EbcDrain | Out-Null
Step-EbcFrames -Frames 120
Invoke-EbcScoredHit 'Rebound' | Out-Null
Invoke-NewSink
Step-EbcFrames -Frames 30
$open = Invoke-Collect 'Right'
$spin4 = Invoke-EbcScoredHit 'Spinner'
Test-EbcItem -Name 'Either rollover collects during both the opening and the repeating active orbit stages' -Doc "$Doc; $Left; $Right" -Body {
    # Ball 1: left in the opening stage, right and left in the repeating
    # stage (above). Ball 2: right in the opening stage, scoring the value its
    # arrows show, then spinner inactive.
    $seen = "opening right collect: shows a value $($open.Shown -ge $FirstValue), award = shown / 5 $($open.Award -eq $open.Shown / 5), chase $(Test-Chase $open); spinner $spin4"
    $want = "opening right collect: shows a value True, award = shown / 5 True, chase True; spinner $SpinnerUnlit"
    Assert-EbcEqual -Expected $want -Actual $seen -What "ball 2 opening stage (shown $($open.Shown), award $($open.Award))"
}
Complete-EbcTests
