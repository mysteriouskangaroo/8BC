param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# Real four-player play covers empty, partial-word and completed-word phases.
# The final case seeds only the 10x multiplier to bound empty-phase timing.
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force
$Doc = 'src/8bc-deluxe/GAME_RULE_TRACES.md "End-of-ball bonus count display"'
function Count-Bits([int]$value) {
    $count = 0
    while ($value) { $count += $value -band 1; $value = $value -shr 1 }
    $count
}
function Invoke-Letter([string]$letter) {
    $target = 'Drop Target "' + $letter + '"'
    $group = (Get-EbcNames).StandupDropGroups[$target]
    Invoke-EbcScoredHit $group | Out-Null
    Invoke-EbcScoredHit $target -AfterSolenoid $group | Out-Null
}
function Measure-Drain {
    $player = Get-EbcCurrentPlayer
    $address = Get-EbcRamAddress "ScoreBuffer$player"
    $before = [long](Get-EbcScoreBufferText $address)
    $poolSteps = 8 * (Read-EbcByte 0x1100) + (Count-Bits ((Get-EbcSunkBalls) -band 127))
    $partial = Count-Bits ((-bnot (Read-EbcByte 0x1045)) -band 31)
    $completed = Read-EbcByte 0x1104
    $multiplier = Read-EbcByte 0x1149
    $credits = Get-EbcCredits
    $savedDisplay = @(Read-EbcRam -Address 0x106C -Count 2)
    $seen = Get-EbcEventCount
    Invoke-EbcDrain | Out-Null
    Step-EbcFrames -Frames 30
    $events = @(Get-EbcEvents -Since $seen | Where-Object { $_ -match '^\d+ snd ' } | ForEach-Object {
        $p = $_ -split ' '
        [pscustomobject]@{ Frame = [int]$p[0]; Command = [int]$p[3] }
    })
    $commands = @(for ($i = 0; $i -lt $events.Count; $i++) {
        $events[$i]
        if ($i+1 -lt $events.Count -and $events[$i+1].Frame -eq $events[$i].Frame -and
            $events[$i+1].Command -eq ($events[$i].Command -shr 4)) { $i++ }
    })
    $pool = @($commands | Where-Object { $_.Command -eq 0x37 })
    $letters = @($commands | Where-Object { $_.Command -eq 0x38 })
    if (-not $pool.Count) { throw 'Scenario did not collect a pool-ball bonus.' }
    $end = @($commands | Where-Object { $_.Frame -ge $pool[-1].Frame -and $_.Command -notin @(0x37,0x38) })
    if (-not $end.Count) { throw 'No end-of-bonus sound observed.' }
    [pscustomobject]@{
        Partial = $partial; Completed = $completed; Multiplier = $multiplier
        PoolSteps = $pool.Count; LetterSteps = $letters.Count
        ExpectedPoolSteps = $poolSteps * $multiplier
        ExpectedLetterSteps = ($partial + 5*$completed) * $multiplier
        ExpectedScore = ($poolSteps*15000 + ($partial + 5*$completed)*10000) * $multiplier
        Score = [long](Get-EbcScoreBufferText $address) - $before
        EndGap = $end[0].Frame - $pool[-1].Frame
        Credits = $credits; CreditsAfter = Get-EbcCredits
        CreditDisplay = $savedDisplay; CreditDisplayAfter = @(Read-EbcRam -Address 0x106C -Count 2)
        NextPlayer = Get-EbcCurrentPlayer
    }
}
function Assert-Collection($result, [int]$nextPlayer) {
    Assert-EbcEqual $result.ExpectedPoolSteps $result.PoolSteps 'all pool awards retained'
    Assert-EbcEqual $result.ExpectedLetterSteps $result.LetterSteps 'all letter awards retained'
    Assert-EbcEqual $result.ExpectedScore $result.Score 'bonus score'
    Assert-EbcEqual $result.Credits $result.CreditsAfter 'credit accounting'
    Assert-EbcEqual $result.CreditDisplay $result.CreditDisplayAfter 'credit display restored'
    Assert-EbcEqual $nextPlayer $result.NextPlayer 'next player served'
}
Start-EbcGame -ScoreScale 0
Enter-EbcServiceMode | Out-Null
# A mode awards its first Extra Ball on the second completed word, so the
# completed-word case below advances normally to Player 4 after its drain.
Set-EbcAdjustment -Number 43 -Value 0 | Out-Null
Set-EbcAdjustment -Number 50 -Value 0 | Out-Null
Exit-EbcServiceMode | Out-Null
Add-EbcCredit -Count 4 | Out-Null
Start-EbcPlay -Players 4 | Out-Null
foreach ($player in 1..4) {
    Step-EbcFrames -Frames 120
    if ($player -eq 3) {
        foreach ($letter in 'E','I','G','H','T') { Invoke-Letter $letter }
    } else {
        Invoke-EbcScoredHit 'Drop Target 1,2,9,10' | Out-Null
        if ($player -eq 2) { Invoke-EbcScoredHit 'Drop Target "I"' -AfterSolenoid 'Drop Target 1,2,9,10' | Out-Null }
    }
    $result = Measure-Drain
    Write-Output ("INFO $Tree/bonus-empty-phase :: player $player, multiplier $($result.Multiplier), partial $($result.Partial), completed $($result.Completed), end gap $($result.EndGap) frames")
    $nextPlayer = if ($player -eq 4) { 1 } else { $player+1 }
    Test-EbcItem -Name "Player $player collects its earned bonus and restores credits" -Doc $Doc -Body {
        Assert-Collection $result $nextPlayer
        if ($player -eq 2) {
            Assert-EbcEqual 1 $result.Partial 'partial E-I-G-H-T letter'
            Assert-EbcEqual 0 $result.Completed 'no completed B-A-L-L letters'
        } elseif ($player -eq 3) {
            Assert-EbcEqual 0 $result.Partial 'E-I-G-H-T cleared after completion'
            Assert-EbcEqual 1 $result.Completed 'completed B-A-L-L letter still collects'
        } else {
            Assert-EbcEqual 0 $result.Partial 'no partial letters'
            Assert-EbcEqual 0 $result.Completed 'no completed letters'
            Assert-EbcTrue ($result.EndGap -le 5) "empty letter phase delayed bonus completion by $($result.EndGap) frames"
        }
    }
}
Step-EbcFrames -Frames 120
Invoke-EbcScoredHit 'Drop Target 1,2,9,10' | Out-Null
Test-EbcItem -Name 'An empty letter phase has no multiplier-pass pause at 10x' -Doc $Doc -Seeded -Body {
    Write-EbcRam -Address 0x1149 -Bytes @(10)
    $result = Measure-Drain
    Write-Output ("INFO $Tree/bonus-empty-phase :: 10x end gap $($result.EndGap) frames")
    Assert-Collection $result 2
    Assert-EbcEqual 0 $result.Partial 'no partial letters'
    Assert-EbcEqual 0 $result.Completed 'no completed letters'
    Assert-EbcEqual 10 $result.Multiplier '10x multiplier'
    Assert-EbcTrue ($result.EndGap -le 5) "10x empty letter phase delayed bonus completion by $($result.EndGap) frames"
}
Complete-EbcTests
