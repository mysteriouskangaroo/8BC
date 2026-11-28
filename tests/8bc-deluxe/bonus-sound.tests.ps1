param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# Drain through the real switch dispatcher. Check the interval before the
# first bonus tick as well as both countdown phases; no RAM writes.
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force
$Doc = 'src/8bc-deluxe/GAME_RULE_TRACES.md "Quiet transition into end-of-ball bonus"'

function Get-DrainCommands {
    $seen = Get-EbcEventCount
    Invoke-EbcDrain | Out-Null
    $events = @(Get-EbcEvents -Since $seen | Where-Object { $_ -match '^\d+ snd ' } | ForEach-Object {
        $parts = $_ -split ' '
        [PSCustomObject]@{ Frame = [int]$parts[0]; Command = [int]$parts[3] }
    })
    # Sound transport callbacks report the full command followed by its high
    # nibble. Count each command once, as in the existing bonus tests.
    @(for ($i = 0; $i -lt $events.Count; $i++) {
        $events[$i].Command
        if ($i + 1 -lt $events.Count -and $events[$i + 1].Frame -eq $events[$i].Frame -and
            $events[$i + 1].Command -eq ($events[$i].Command -shr 4)) { $i++ }
    })
}

Start-EbcGame
foreach ($speech in 1, 0) {
    Enter-EbcServiceMode | Out-Null
    Set-EbcAdjustment -Number 23 -Value 3 | Out-Null
    Set-EbcAdjustment -Number 27 -Value 3 | Out-Null
    Set-EbcAdjustment -Number 50 -Value $speech | Out-Null
    Exit-EbcServiceMode | Out-Null
    Add-EbcCredit -Count 2 | Out-Null
    Start-EbcPlay | Out-Null
    foreach ($phase in 'empty', 'pool', 'pool and letter') {
        Step-EbcFrames -Frames 180
        if ($phase -eq 'empty') {
            Invoke-EbcScoredHit 'Rebound' | Out-Null
        } else {
            Invoke-EbcScoredHit 'Drop Target 1,2,9,10' | Out-Null
            if ($phase -eq 'pool and letter') {
                $letter = 'Drop Target "I"'
                Invoke-EbcScoredHit $letter -AfterSolenoid (Get-EbcNames).StandupDropGroups[$letter] | Out-Null
            }
        }
        Step-EbcFrames -Frames 120
        $commands = @(Get-DrainCommands)
        Write-Output ('INFO {0}/bonus-sound :: speech {1}, {2}: {3}' -f $Tree, $speech, $phase,
            (($commands | ForEach-Object { '${0:X2}' -f $_ }) -join ' '))
        Test-EbcItem -Name "No orbit squeal before or during $phase bonus with speech $speech" -Doc $Doc -Body {
            Assert-EbcEqual -Expected 0 -Actual @($commands | Where-Object { $_ -eq 0x2A }).Count -What 'unwanted $2A drain sound'
            Assert-EbcEqual -Expected 0x15 -Actual $commands[0] -What 'original drain sound'
            Assert-EbcEqual -Expected $speech -Actual @($commands | Where-Object { $_ -eq 0x65 }).Count -What 'original speech-controlled Scratch callout'
            Assert-EbcEqual -Expected ($phase -ne 'empty') -Actual ($commands -contains 0x37) -What 'pool-bonus tick presence'
            Assert-EbcEqual -Expected ($phase -eq 'pool and letter') -Actual ($commands -contains 0x38) -What 'letter-bonus tick presence'
        }
    }
}
Complete-EbcTests
