param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# Real service entry and play: both scale modes, queued and direct bonus
# additions, playfield multipliers, award popups, and Player 2. RAM is read only.
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force
$Doc='src/8bc-deluxe/gamerules.md "Deluxe score scale"; src/8bc-deluxe/README-registers.md "53"'
function Get-Mode { (Read-EbcByte 0x1690) -shr 4 }
function Count-Bits([int]$value) {
    $count=0
    while($value) { $count += $value -band 1; $value=$value -shr 1 }
    $count
}

Start-EbcGame
Test-EbcItem -Name 'Unset register 53 defaults to original scoring on fresh NVRAM' -Doc $Doc -Body {
    Assert-EbcEqual 0 (Get-Mode) 'default scoring scale'
    Assert-EbcEqual 0xA5 (Read-EbcByte 0x1692) 'persistent initialization signature'
    Add-EbcCredit | Out-Null
    Start-EbcPlay | Out-Null
    Step-EbcFrames -Frames 120
    Assert-EbcEqual 10 (Invoke-EbcScoredHit 'Rebound') 'unset register does not divide a manual 10-point award'
    Complete-EbcGame | Out-Null
    Step-EbcFrames -Frames 600
}
foreach($mode in @(0,1,0)) {
    $factor=if($mode -eq 1){1}else{10}
    Test-EbcItem -Name "Register 53 = $mode is readable, rejects 2, and survives service restart" -Doc $Doc -Body {
        Enter-EbcServiceMode | Out-Null
        foreach($pair in @(@(12,0),@(13,0),@(14,0),@(26,0),@(29,0),@(43,0),@(48,0),@(52,12),@(53,$mode))) {
            Set-EbcAdjustment -Number $pair[0] -Value $pair[1] | Out-Null
        }
        Assert-EbcEqual $mode ([int](Get-EbcDisplayText (Get-EbcNames).Displays.Player1)) 'register readback'
        Invoke-EbcKey '2'; Invoke-EbcKey 'Enter'
        Step-EbcFrames -Frames 60
        Assert-EbcEqual $mode (Get-Mode) 'out-of-range 2 leaves the saved value intact'
        Exit-EbcServiceMode | Out-Null
        Assert-EbcEqual $mode (Get-Mode) 'scale survives Cancel/startup validation'
        Assert-EbcEqual 0 (Read-EbcByte 0x1691) 'high part of binary setting'
        Assert-EbcEqual 0xC0 (Read-EbcByte 0x168E) 'neighboring spinner register remains 12'
    }
    Add-EbcCredit -Count 2 | Out-Null
    Start-EbcPlay -Players 2 | Out-Null
    Step-EbcFrames -Frames 120
    Test-EbcItem -Name "Register 53 = $mode scales ordinary awards, sunk-ball popup, orbit and spinner" -Doc $Doc -Body {
        Assert-EbcEqual $factor (Invoke-EbcScoredHit 'Rebound') 'manual 10-point award'
        Assert-EbcEqual (10*$factor) (Invoke-EbcScoredHit 'Spinner') 'manual 100-point unlit spinner'
        $call=(Read-EbcByte 0x10C4) -band 15
        Assert-EbcTrue ($call -ge 1 -and $call -le 7) 'a solids ball has been called'
        $first=if($call -in @(1,2)){'Drop Target 3,11'}else{'Drop Target 1,2,9,10'}
        $second=if($first -eq 'Drop Target 3,11'){'Drop Target 1,2,9,10'}else{'Drop Target 3,11'}
        Assert-EbcEqual (250*$factor) (Invoke-EbcScoredHit $first -SettleFrames 30) 'manual 2500-point uncalled first sink'
        Assert-EbcEqual ([string](250*$factor)) (Get-EbcScoreBufferText 0x111F) 'award popup uses the same scale exactly once'
        Assert-EbcEqual (1000*$factor) (Invoke-EbcScoredHit 'Left Rollover Button') 'manual 10000-point active orbit'
        Invoke-EbcScoredHit $second | Out-Null
        Assert-EbcEqual (100*$factor) (Invoke-EbcScoredHit 'Spinner') 'manual 1000-point first active spinner'
        Assert-EbcEqual (100*$factor) (Invoke-EbcScoredHit 'Spinner') 'continuing spinner uses the same scale'
        $letter=if($first -eq 'Drop Target 3,11'){'Drop Target "G"'}else{'Drop Target "I"'}
        Assert-EbcEqual (250*$factor) (Invoke-EbcScoredHit $letter -AfterSolenoid $first) 'manual 2500-point EIGHT letter'
    }
    Test-EbcItem -Name "Register 53 = $mode scales direct end-of-ball bonus and Player 2 scoring" -Doc $Doc -Body {
        Step-EbcFrames -Frames 180
        $sunk=Count-Bits ((Get-EbcSunkBalls) -band 127)
        $letters=Count-Bits ((-bnot (Read-EbcByte 0x1045)) -band 31)
        Assert-EbcEqual 1 $letters 'one partial EIGHT letter earned for bonus'
        $before=Get-EbcScore -Player 1
        Invoke-EbcDrain | Out-Null
        Step-EbcFrames -Frames 120
        Assert-EbcEqual 2 (Get-EbcCurrentPlayer) 'Player 2 begins its first ball'
        Assert-EbcEqual (($sunk*1500+$letters*1000)*$factor) ((Get-EbcScore -Player 1)-$before) 'pool-ball and EIGHT bonus share the score gate'
        Assert-EbcEqual $factor (Invoke-EbcScoredHit 'Rebound') 'Player 2 uses the selected scale'
        Complete-EbcChamp -RearmWith 'Spinner' | Out-Null
        Complete-EbcChamp -RearmWith 'Spinner' | Out-Null
        Assert-EbcEqual (2*$factor) (Invoke-EbcScoredHit 'Rebound') 'manual 10-point rebound with double playfield'
        Complete-EbcChamp -RearmWith 'Spinner' | Out-Null
        Complete-EbcChamp -RearmWith 'Spinner' | Out-Null
        Assert-EbcEqual (3*$factor) (Invoke-EbcScoredHit 'Rebound') 'manual 10-point rebound with triple playfield'
    }
    Complete-EbcGame | Out-Null
    Step-EbcFrames -Frames 600
}
Complete-EbcTests
