param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# Real switch play in two-, three-, and four-player games, on every player's
# first and second turns. RAM is read only.
# Score plus pending-score units permits rapid pulses without display settling.
# Clause: Verify the first active-spinner pulse
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force
$Doc = 'src/8bc-deluxe/gamerules.md "Spinner"; "Deluxe collect feature"'
$SpinnerLamps = @(1000,3000,5000 | ForEach-Object { Get-EbcLampNumber ('Spinner {0:N0}' -f $_) })
$Groups = @{1='Drop Target 1,2,9,10';2='Drop Target 1,2,9,10';3='Drop Target 3,11';4='Drop Target 4,5,12,13';5='Drop Target 4,5,12,13';6='Drop Target 6,14';7='Drop Target 7,15'}
$Latches = @{'Drop Target 1,2,9,10'=1;'Drop Target 3,11'=4;'Drop Target 4,5,12,13'=8;'Drop Target 6,14'=32;'Drop Target 7,15'=64}
$Standups = (Get-EbcNames).StandupDropGroups
$ResetBy = @{}; foreach ($s in $Standups.Keys) { $ResetBy[$Standups[$s]]=$s }
$Awards=@(100,300,400,500,600,800,900)
$Masks=@(0x20,0x40,0x60,0x80,0xA0,0xC0,0xE0)
function Hit-Letter([string]$Letter) {
    $before=Read-EbcByte 0x1045
    Invoke-EbcScoredHit $Letter -AfterSolenoid $Standups[$Letter] | Out-Null
    if((Read-EbcByte 0x1045) -ne $before) { $script:AdvanceIndex=[Math]::Min(6,$script:AdvanceIndex+1) }
}
function Get-Location { (Read-EbcByte 0x10FB) -band 7 }
function Get-Timer {
    $b=Read-EbcRam -Address 0x1117 -Count 2
    ([int]$b[0] -shl 8) -bor [int]$b[1]
}
function Get-Total {
    $s=Get-EbcScoreBufferText (Get-EbcRamAddress ('ScoreBuffer'+(Get-EbcCurrentPlayer)))
    $total=if($s){[long]$s}else{[long]0}
    $weight=1
    foreach($d in (Read-EbcRam -Address 0x94 -Count 6)) { $total += $d*$weight; $weight*=10 }
    $total
}
function Invoke-Spin {
    $before=Get-Total
    Set-EbcSwitch -Number (Get-EbcSwitch 'Spinner') -Closed $true
    Step-EbcFrames -Frames 4
    Set-EbcSwitch -Number (Get-EbcSwitch 'Spinner') -Closed $false
    Step-EbcFrames -Frames 4
    (Get-Total)-$before
}
function Invoke-NewSink {
    $sunk=Get-EbcSunkBalls
    $next=@(1..7 | Where-Object { -not ($sunk -band (1 -shl ($_-1))) })
    if(-not $next.Count) { Invoke-EbcScoredHit 'Saucer' -AfterSolenoid 'Saucer' | Out-Null }
    else {
        $group=$Groups[$next[0]]
        if((Read-EbcByte 0x10C5) -band $Latches[$group]) { Hit-Letter $ResetBy[$group] }
        Invoke-EbcScoredHit $group | Out-Null
        Assert-EbcTrue ((Get-EbcSunkBalls) -ne $sunk) 'a new pool ball was sunk'
    }
}
function Qualify-Spinner {
    for($k=0;$k -lt 8;$k++) {
        $state=Get-Location
        if($state -eq 6) { return }
        if($state -in @(5,7)) { Invoke-EbcScoredHit 'Left Rollover Button' | Out-Null }
        else { Invoke-NewSink }
    }
    throw 'spinner did not qualify through the collect cycle'
}
function Upgrade-Spinner {
    $before=$script:AdvanceIndex
    foreach($letter in @('Drop Target "E"','Drop Target "I"','Drop Target "G"','Drop Target "H"','Drop Target "T"')) {
        $group=$Standups[$letter]
        if(-not ((Read-EbcByte 0x10C5) -band $Latches[$group])) { Invoke-EbcScoredHit $group | Out-Null }
        Hit-Letter $letter
        if($script:AdvanceIndex -ne $before) { return }
    }
    throw 'no new E-I-G-H-T letter advanced the spinner'
}
function Assert-SpinnerLamps([bool]$Lit) {
    Step-EbcFrames -Frames 16
    $seen=@{}
    for($f=0;$f -lt 32;$f++) {
        Step-EbcFrames -Frames 1
        foreach($lamp in $SpinnerLamps) { if(Get-EbcLamp -Number $lamp) { $seen[$lamp]=$true } }
    }
    $expected=@(if($Lit){for($i=0;$i -lt 3;$i++){if($Masks[$script:AdvanceIndex] -band (1 -shl ($i+5))){$SpinnerLamps[$i]}}})
    Assert-EbcEqual -Expected @($expected | Sort-Object) -Actual @($seen.Keys | Sort-Object) -What 'physical spinner value lamps follow collected letters while active, all dark otherwise'
}
function Assert-Reload([int]$Ticks) {
    $remaining=Get-Timer
    Assert-EbcEqual -Expected 1 -Actual (Read-EbcByte 0x10FC) -What 'spinner scoring overlay remains active'
    Assert-EbcTrue ($remaining -ge $Ticks-16 -and $remaining -le $Ticks) "full timeout reload: $remaining of $Ticks ticks"
}

Start-EbcGame -ScoreScale 1
foreach($playerCount in @(2,3,4)) {
foreach($setting in @(0,30)) {
    Enter-EbcServiceMode | Out-Null
    foreach($pair in @(@(12,0),@(13,0),@(14,0),@(23,3),@(26,0),@(29,0),@(43,0),@(48,0),@(52,$setting))) {
        Set-EbcAdjustment -Number $pair[0] -Value $pair[1] | Out-Null
    }
    Exit-EbcServiceMode | Out-Null
    Add-EbcCredit -Count 4 | Out-Null
    Start-EbcPlay -Players $playerCount | Out-Null
    $ticks=$(if($setting -eq 0){12}else{$setting})*120
    foreach($round in 1..2) {
        foreach($player in 1..$playerCount) {
            Test-EbcItem -Name "$playerCount-player game, player $player ball ${round}: spinner refresh, expiry, overlap and turn reset (register 52 = $setting)" -Doc $Doc -Body {
                Step-EbcFrames -Frames 120
                Assert-EbcEqual -Expected $player -Actual (Get-EbcCurrentPlayer) -What 'current player'
                Assert-EbcEqual -Expected $round -Actual (Get-EbcBallInPlay) -What 'numbered ball'
                $script:AdvanceIndex=0
                Assert-EbcEqual -Expected 3 -Actual (Get-Location) -What 'fresh opening orbit stage'
                Assert-EbcEqual -Expected 0 -Actual (Read-EbcByte 0x10FC) -What 'previous turn scoring flag cleared'
                Assert-EbcEqual -Expected 0 -Actual (Get-Timer) -What 'previous turn timer cleared'
                Assert-SpinnerLamps $false
                Assert-EbcEqual -Expected 10 -Actual (Invoke-Spin) -What 'ordinary spin before qualification'
                Upgrade-Spinner
                Qualify-Spinner
                Assert-EbcEqual -Expected $Masks[$script:AdvanceIndex] -Actual (Read-EbcByte 0x10FE) -What 'upgraded spinner value'
                Assert-EbcEqual -Expected $Awards[$script:AdvanceIndex] -Actual (Invoke-Spin) -What 'first advanced-value pulse'
                Assert-EbcEqual -Expected 1 -Actual (Get-Location) -What 'first pulse releases orbit inactive'
                Assert-Reload $ticks
                Assert-SpinnerLamps $true
                # A pulse near the old deadline must get the same full window.
                Step-EbcFrames -Frames ([int][Math]::Floor((Get-Timer)/2)-8)
                foreach($pulse in 1..3) {
                    Assert-EbcEqual -Expected $Awards[$script:AdvanceIndex] -Actual (Invoke-Spin) -What "continuing advanced-value pulse $pulse"
                    Assert-Reload $ticks
                }
                # Verify the player's actual display as well as the fast-pulse
                # score queue, including Player 2's first-ball reproduction.
                $earned=Get-Total
                Step-EbcFrames -Frames 120
                Assert-EbcEqual -Expected $earned -Actual (Get-EbcScore -Player $player) -What 'all continuing spinner awards reach the current player display'
                $remaining=Get-Timer
                Step-EbcFrames -Frames ([int][Math]::Floor($remaining/2)-1)
                Assert-EbcEqual -Expected 1 -Actual (Read-EbcByte 0x10FC) -What 'active just before expiry'
                Step-EbcFrames -Frames 2
                Assert-EbcEqual -Expected 0 -Actual (Read-EbcByte 0x10FC) -What 'inactive just after expiry'
                Assert-EbcEqual -Expected 0 -Actual (Get-Timer) -What 'expired timer is zero'
                Assert-SpinnerLamps $false
                Assert-EbcEqual -Expected 10 -Actual (Invoke-Spin) -What 'ordinary scoring after timeout'
                Qualify-Spinner
                Assert-EbcEqual -Expected $Awards[$script:AdvanceIndex] -Actual (Invoke-Spin) -What 'newly qualified first pulse'
                Invoke-NewSink
                Assert-EbcEqual -Expected 5 -Actual (Get-Location) -What 'new ball activates orbit while spinner scores'
                Assert-EbcEqual -Expected $Awards[$script:AdvanceIndex] -Actual (Invoke-Spin) -What 'continuing pulse with active orbit'
                Assert-EbcEqual -Expected 5 -Actual (Get-Location) -What 'continuing pulse preserves active orbit'
                Assert-Reload $ticks
                Assert-SpinnerLamps $true
                # Leave a live window behind at drain; the next player's
                # start assertions check that it cannot leak across the turn.
                Invoke-EbcDrain | Out-Null
            }
        }
    }
}
}
Complete-EbcTests
