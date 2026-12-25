param([string]$Sapphire = "$PSScriptRoot\..\sapphire\sapphire.exe", [switch]$Test)
$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    New-Item -ItemType Directory -Force build | Out-Null
    & $Sapphire build --opt max -t win64_a64 -o build/chai_a64.exe cli/chai.asm
    if ($LASTEXITCODE) { throw 'ARM64 build failed' }
    & $Sapphire build --opt max -t sysv_x64 -D CHAI_WINDOWS_CORE -o build/chai_windows_core.bin cli/chai.asm
    if ($LASTEXITCODE) { throw 'x64 core build failed' }
    & $Sapphire build --opt max -t win64_x64 -o build/chai_x64.exe cli/windows_x64.asm
    if ($LASTEXITCODE) { throw 'x64 host build failed' }
    if ($Test) {
        & $Sapphire check --contracts --failures-only -t win64_a64 cli/chai.asm
        if ($LASTEXITCODE) { throw 'ARM64 contracts failed' }
        & $Sapphire check --contracts --failures-only -t sysv_x64 -D CHAI_WINDOWS_CORE cli/chai.asm
        if ($LASTEXITCODE) { throw 'x64 core contracts failed' }
        & $Sapphire check --contracts --failures-only -t win64_x64 cli/windows_x64.asm
        if ($LASTEXITCODE) { throw 'x64 host contracts failed' }
        $targets = @('x64')
        if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $targets += 'a64' }
        foreach ($arch in $targets) {
            $exe = ".\build\chai_$arch.exe"
            & $exe tests/windows_cli.py 'two words'
            if ($LASTEXITCODE) { throw "$arch script failed" }
            $output = 'print(sum(range(100)))' | & $exe -
            if ($LASTEXITCODE -or $output -ne '4950') { throw "$arch stdin failed" }
            & $exe -c 'import sys; sys.exit(256)'
            if ($LASTEXITCODE -ne 256) { throw "$arch exit status failed" }
        }
    }
} finally {
    Pop-Location
}
