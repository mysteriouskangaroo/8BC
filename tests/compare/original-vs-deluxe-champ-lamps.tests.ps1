param([string]$Tree, [string]$VpmZip, [string]$ObserveTo)
# Trees: originals, 8bc-deluxe
# The C-H-A-M-P letter lamps for each letter state, played identically on the
# canonical source build and on Deluxe: A, C, H, M, the center rollover, then
# P (which completes the word), recording the five letter lamps after each step. The
# two observation lists must match exactly.
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force

# Compare the normal collected-letter display after Deluxe's separate ball-start
# skill-shot overlay has ended. A miss on A while H is the target records A
# normally; the canonical build receives the same A hit. Dedicated Deluxe
# skill-shot tests cover the served-ball blink and successful collection.
# The center rollover before P rearms Deluxe's C/P
# latch ("CHAMP"; a second new C or P waits for a qualifying shot) and only
# scores in the original, so both trees reach the same letters. Scores differ
# by design, so only the lamps are compared.
$Doc = 'src/8bc-deluxe/gamerules.md "Deluxe collect feature"; "CHAMP H-A-M skill shot"; "Required gameplay verification"'
$Letters = @('C', 'H', 'A', 'M', 'P')
# 'C'-'P' ROLLOVER (GameNames.psd1 Lamps, from the manual's lamp table).
$Lamps = @($Letters | ForEach-Object { Get-EbcLampNumber """$_"" Rollover" })
$SampleFrames = 32

# '<step>: <letter>=<frames lit of 32> ...'
function Add-Letters([string]$What) {
    $lit = @(0, 0, 0, 0, 0)
    for ($k = 0; $k -lt $SampleFrames; $k++) { Step-EbcFrames -Frames 1; for ($i = 0; $i -lt 5; $i++) { if (Get-EbcLamp -Number $Lamps[$i]) { $lit[$i]++ } } }
    Add-EbcObservation ("{0}: {1}" -f $What, ((0..4 | ForEach-Object { "$($Letters[$_])=$($lit[$_])" }) -join ' '))
}

Invoke-EbcComparedScenario -Name 'After the skill shot ends, the C-H-A-M-P collected-letter lamps match the canonical game' -Doc $Doc -Trees @('originals', '8bc-deluxe') -Scenario {
    Start-EbcGame
    Add-EbcCredit | Out-Null
    Start-EbcPlay | Out-Null
    Step-EbcFrames -Frames 120
    if ($Tree -eq '8bc-deluxe') {
        $targetAddress = Get-EbcRamAddress 'DELUXE_CHAMP_SKILL_ACTIVE_TARGET'
        $timerAddress = Get-EbcRamAddress 'DELUXE_CHAMP_SKILL_TIMER'
        # Wait for H with enough dwell remaining for A's switch debounce.
        # Read the state to time a real miss; never write it or mask the lamps.
        for ($frames = 0; ; $frames++) {
            if ($frames -gt 600) { throw 'no H skill target with sufficient dwell within 600 frames' }
            $timer = Read-EbcRam -Address $timerAddress -Count 2
            if ((Read-EbcByte $targetAddress) -eq 0x02 -and (($timer[0] -shl 8) -bor $timer[1]) -ge 180) { break }
            Step-EbcFrames -Frames 1
        }
    }
    Invoke-EbcScoredHit '"A" Top Lane' | Out-Null
    if ($Tree -eq '8bc-deluxe' -and (Read-EbcByte $targetAddress) -ne 0) { throw 'the A miss did not end the skill shot' }
    Add-Letters 'A lane (normal play)'
    foreach ($l in 'C', 'H', 'M') {
        Invoke-EbcScoredHit ('"{0}" {1}' -f $l, $(if ($l -eq 'C') { 'Return Lane' } else { 'Top Lane' })) | Out-Null
        Add-Letters "$l lane"
    }
    Invoke-EbcScoredHit 'Center Rollover Button' | Out-Null
    Add-Letters 'center rollover'
    Invoke-EbcScoredHit '"P" Return Lane' | Out-Null
    Add-Letters 'P lane (word complete)'
}
Complete-EbcTests
