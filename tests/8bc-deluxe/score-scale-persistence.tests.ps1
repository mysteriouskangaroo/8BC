param([string]$Tree, [string]$VpmZip, [string]$ObserveTo,
      [string]$ChildMode, [string]$MachineDirectory, [string]$ResultPath,
      [int]$Setting)
Import-Module (Join-Path $PSScriptRoot '../../tools/GameTest.psm1') -Force
$Doc='src/8bc-deluxe/gamerules.md "Deluxe score scale"; src/8bc-deluxe/README-registers.md "53"'
if($ChildMode) {
    $library=& (Join-Path $PSScriptRoot '../../tools/Get-LibPinmame.ps1')
    Start-EbcMachine -LibraryPath $library -VpmPath $MachineDirectory -PreserveNvram
    try {
        Set-EbcSwitch -Number (Get-EbcSwitch 'Outhole') -Closed $true
        Step-EbcFrames -Frames 1500
        Enter-EbcServiceMode | Out-Null
        if($ChildMode -eq 'write') {
            Set-EbcAdjustment -Number 52 -Value 5 | Out-Null
            Set-EbcAdjustment -Number 53 -Value $Setting | Out-Null
        } else {
            Invoke-EbcKey '5'; Invoke-EbcKey '3'; Invoke-EbcKey 'Enter'
            Step-EbcFrames -Frames 60
        }
        $display=[int](Get-EbcDisplayText (Get-EbcNames).Displays.Player1)
        Exit-EbcServiceMode | Out-Null
        [pscustomobject]@{
            Display=$display
            Stored=((Read-EbcByte 0x1690) -shr 4)
            High=(Read-EbcByte 0x1691)
            Signature=(Read-EbcByte 0x1692)
            Spinner=((Read-EbcByte 0x168E) -shr 4) -bor ((Read-EbcByte 0x168F) -band 0xF0)
        } | ConvertTo-Json | Set-Content -LiteralPath $ResultPath
    } finally { Stop-EbcMachine }
    exit 0
}
$repo=Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$root=[IO.Path]::GetFullPath((Join-Path $repo 'build/game-tests'))
$work=Join-Path $root ('score-scale-nvram-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $work 'roms') -Force | Out-Null
Copy-Item -LiteralPath $VpmZip -Destination (Join-Path $work 'roms/eballchp.zip')
$pwsh=(Get-Process -Id $PID).Path
function Invoke-PowerCycle([string]$Mode,[int]$Value) {
    $result=Join-Path $work "$Mode.json"
    & $pwsh -NoProfile -File $PSCommandPath -ChildMode $Mode -MachineDirectory $work -ResultPath $result -Setting $Value
    if($LASTEXITCODE -ne 0) { throw "$Mode process exited $LASTEXITCODE" }
    $observation=Get-Content -LiteralPath $result -Raw | ConvertFrom-Json
    Assert-EbcEqual $Value $observation.Display "$Mode register display"
    Assert-EbcEqual $Value $observation.Stored "$Mode saved mode"
    Assert-EbcEqual 0 $observation.High "$Mode binary high part"
    Assert-EbcEqual 0xA5 $observation.Signature "$Mode initialization signature"
    Assert-EbcEqual 5 $observation.Spinner "$Mode retains register 52 independently"
}
try {
    foreach($value in @(0,1,0)) {
        Test-EbcItem -Name "Register 53 = $value persists across a full emulator power cycle" -Doc $Doc -Body {
            Invoke-PowerCycle 'write' $value
            Invoke-PowerCycle 'read' $value
        }
    }
    foreach($fixture in @('legacy zero','invalid saved value')) {
        Test-EbcItem -Name "Register 53 defaults to zero for $fixture without changing spinner timeout" -Doc $Doc -Seeded -Body {
            # Deliberately seed only the new adjustment bytes in private NVRAM.
            # This models upgrade/uninitialized data and a corrupted setting.
            $path=Join-Path $work 'nvram/eballchp.nv'
            $bytes=[IO.File]::ReadAllBytes($path)
            if($fixture -eq 'legacy zero') {
                $bytes[0x690]=0; $bytes[0x691]=0; $bytes[0x692]=0
            } else {
                $bytes[0x690]=0xF0; $bytes[0x691]=0xF0; $bytes[0x692]=0xA5
            }
            [IO.File]::WriteAllBytes($path,$bytes)
            Invoke-PowerCycle 'read' 0
        }
    }
} finally {
    $resolved=[IO.Path]::GetFullPath($work)
    if(-not $resolved.StartsWith($root+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {
        throw 'Refusing to remove test folder outside build/game-tests.'
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
Complete-EbcTests
