param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# By play, with recall both off and on: each player earns their own orbit
# Special, keeps their collected latch on later turns/balls, and gets a fresh
# allowance in a new game. No RAM writes; live/saved latch reads are evidence.
# Clause: Verify the orbit Special is limited
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force
$Doc = 'src/8bc-deluxe/gamerules.md "Left orbit"; "Required gameplay verification"'
$Knocker = Get-EbcSolenoid 'Knocker'
$SpecialLamp = Get-EbcLampNumber 'Rollover Lanes Special'
$ArrowValues = @(10000,20000,30000,40000)
$ArrowLamps = @($ArrowValues | ForEach-Object { Get-EbcLampNumber ('Rollover Lanes {0:N0}' -f $_) })
$GroupOf = @{ 1='Drop Target 1,2,9,10'; 2='Drop Target 1,2,9,10'; 3='Drop Target 3,11'; 4='Drop Target 4,5,12,13'; 5='Drop Target 4,5,12,13'; 6='Drop Target 6,14'; 7='Drop Target 7,15' }
$LatchOf = @{ 'Drop Target 1,2,9,10'=0x01; 'Drop Target 3,11'=0x04; 'Drop Target 4,5,12,13'=0x08; 'Drop Target 6,14'=0x20; 'Drop Target 7,15'=0x40 }
$ResetBy = @{}
$standups = (Get-EbcNames).StandupDropGroups
foreach ($s in $standups.Keys) { $ResetBy[$standups[$s]] = $s }
function Get-Latch { (Read-EbcByte 0x10A0) -band 0x20 }
function Invoke-NewSink {
    $sunk = Get-EbcSunkBalls
    $next = @(1..7 | Where-Object { -not ($sunk -band (1 -shl ($_ - 1))) })
    if (-not $next.Count) { Invoke-EbcScoredHit 'Saucer' -AfterSolenoid 'Saucer' | Out-Null }
    else {
        $g = $GroupOf[$next[0]]
        if ((Read-EbcByte (Get-EbcRamAddress 'DROP_TARGET_SWITCH_CLOSURE_LATCHES')) -band $LatchOf[$g]) { Invoke-EbcScoredHit $ResetBy[$g] -AfterSolenoid $g | Out-Null }
        Invoke-EbcScoredHit $g | Out-Null
        Assert-EbcTrue ((Get-EbcSunkBalls) -ne $sunk) "$g sank no new ball"
    }
    Step-EbcFrames -Frames 30
}
function Invoke-ToActiveOrbit {
    for ($k=0; $k -lt 6; $k++) {
        $state = (Read-EbcByte 0x10FB) -band 7
        if (($state -band 4) -and ($state -band 3) -ne 2) { Step-EbcFrames -Frames 30; return }
        if ($state -eq 6) { Invoke-EbcScoredHit 'Spinner' | Out-Null; Step-EbcFrames -Frames 300 }
        else { Invoke-NewSink }
    }
    throw 'orbit did not activate through the collect cycle'
}
function Invoke-To100K {
    for ($k=0; $k -lt 6; $k++) {
        Invoke-ToActiveOrbit
        if ((Read-EbcByte 0x10FF) -eq 0) { return }
        Invoke-EbcScoredHit 'Right Rollover Button' | Out-Null
        Step-EbcFrames -Frames 300
    }
    throw 'orbit did not reach 100,000'
}
function Assert-OrbitCollect([bool]$Special) {
    Invoke-To100K
    $visible = $false
    for ($f=0; $f -lt 32; $f++) { Step-EbcFrames -Frames 1; if (Get-EbcLamp -Number $SpecialLamp) { $visible = $true } }
    Assert-EbcEqual -Expected $Special -Actual $visible -What 'orbit Special lamp qualification'
    $credits = Get-EbcCredits; $seen = Get-EbcEventCount
    $score = Invoke-EbcScoredHit 'Left Rollover Button'
    Step-EbcFrames -Frames 60
    $events = @(Get-EbcEvents -Since $seen)
    $count = if ($Special) { 1 } else { 0 }
    Assert-EbcEqual -Expected (100000/10 + $count * (250000/10)) -Actual $score -What 'terminal orbit score at 1x'
    Assert-EbcEqual -Expected $count -Actual ((Get-EbcCredits)-$credits) -What 'Special replay credits'
    Assert-EbcEqual -Expected $count -Actual @($events | Where-Object { $_ -match "^\d+ sol $Knocker 1$" }).Count -What 'Special knocker pulses'
    Assert-EbcEqual -Expected $count -Actual @($events | Where-Object { $_ -match '^\d+ snd \d+ 111$' }).Count -What 'Special sound commands'
    Assert-EbcEqual -Expected 0x20 -Actual (Get-Latch) -What 'active player collected latch'
}
function Invoke-NextPlayer([int]$From) {
    for ($k=0; $k -lt 10; $k++) {
        Invoke-EbcScoredHit 'Rebound' | Out-Null
        Assert-EbcEqual -Expected 'Served' -Actual (Invoke-EbcDrain) -What 'next serve'
        Step-EbcFrames -Frames 120
        if ((Get-EbcCurrentPlayer) -ne $From) { return }
        # Extra Balls retain this player's allowance just like numbered balls.
        Assert-EbcEqual -Expected 0x20 -Actual (Get-Latch) -What 'Special latch across an Extra Ball'
    }
    throw 'ten drains did not advance to the other player'
}
function Start-TwoPlayerGame {
    Add-EbcCredit -Count 4 | Out-Null
    Start-EbcPlay -Players 2 | Out-Null
    Step-EbcFrames -Frames 120
    foreach ($slot in @(0x10C7,0x10D4)) {
        Assert-EbcEqual -Expected 0 -Actual ((Read-EbcByte $slot) -band 0x20) -What 'new-game saved player Special allowance'
    }
    Assert-EbcEqual -Expected 0 -Actual (Get-Latch) -What 'new-game live player Special allowance'
}
Start-EbcGame -ScoreScale 1
foreach ($recall in @(0,1)) {
    Test-EbcItem -Name "Each player gets one orbit Special per game, independently across turns and balls (register 48 = $recall)" -Doc $Doc -Body {
        Enter-EbcServiceMode | Out-Null
        foreach ($setting in @(@(12,0),@(13,0),@(14,0),@(16,40),@(25,3),@(26,0),@(29,0),@(48,$recall),@(51,0))) { Set-EbcAdjustment -Number $setting[0] -Value $setting[1] | Out-Null }
        Exit-EbcServiceMode | Out-Null
        Start-TwoPlayerGame
        foreach ($p in 1..2) {
            Assert-EbcEqual -Expected $p -Actual (Get-EbcCurrentPlayer) -What 'player on first turn'
            Assert-EbcEqual -Expected 0 -Actual (Get-Latch) -What 'other player has not used this allowance'
            Assert-OrbitCollect $true
            Assert-OrbitCollect $false
            Invoke-NextPlayer $p
        }
        foreach ($p in 1..2) {
            Assert-EbcEqual -Expected $p -Actual (Get-EbcCurrentPlayer) -What 'player on later turn'
            Assert-EbcEqual -Expected 2 -Actual (Get-EbcBallInPlay) -What 'later numbered ball'
            Assert-EbcEqual -Expected 0x20 -Actual (Get-Latch) -What 'per-player latch restored on later ball'
            Invoke-ToActiveOrbit
            $shown = 0
            for ($i=0; $i -lt 4; $i++) { if (Get-EbcLamp -Number $ArrowLamps[$i]) { $shown += $ArrowValues[$i] } }
            $expected = if ($recall) { 100000 } else { 10000 }
            Assert-EbcEqual -Expected $expected -Actual $shown -What 'first activation respects orbit recall independently of Special latch'
            Assert-OrbitCollect $false
            Invoke-NextPlayer $p
        }
        Complete-EbcGame | Out-Null
        Step-EbcFrames -Frames 400
        Start-TwoPlayerGame
        foreach ($p in 1..2) {
            Assert-EbcEqual -Expected $p -Actual (Get-EbcCurrentPlayer) -What 'player in the new game'
            Assert-EbcEqual -Expected 0 -Actual (Get-Latch) -What 'new game renews each player allowance'
            Assert-OrbitCollect $true
            Invoke-NextPlayer $p
        }
        Complete-EbcGame | Out-Null
        Step-EbcFrames -Frames 400
    }
}
Complete-EbcTests
