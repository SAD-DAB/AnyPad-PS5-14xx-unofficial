# Unofficial Windows cross-build script for unmodified AnyPad PS5 v0.9.5-beta
# against ps5-payload-dev/sdk commit dfcd88c5b30c6afd60a8ee771e46fef23e6a6aa0.
#
# Mirrors ps5.mk, tools/build-elf-docker.sh, and ps5-payload-sdk/bin/{prospero-clang,prospero-lld}.

[CmdletBinding()]
param(
    [string]$SourceRoot = '',
    [string]$SdkRoot    = $env:PS5_PAYLOAD_SDK,
    [string]$LlvmBin    = $env:LLVM_BIN,
    [string]$GitExe     = 'git',
    [string]$SdkTag     = 'dfcd88c'
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrEmpty($SourceRoot)) {
    $SourceRoot = $PSScriptRoot
}
if ([string]::IsNullOrEmpty($SdkRoot)) {
    throw 'Pass -SdkRoot or set $env:PS5_PAYLOAD_SDK.'
}
if ([string]::IsNullOrEmpty($LlvmBin)) {
    throw 'Pass -LlvmBin or set $env:LLVM_BIN.'
}

$Clang    = Join-Path $LlvmBin 'clang.exe'
$Lld      = Join-Path $LlvmBin 'ld.lld.exe'
$LdScript = Join-Path $SdkRoot 'ldscripts\elf_x86_64.x'
$SrcDir   = Join-Path $SourceRoot 'src'
$VerHdr   = Join-Path $SrcDir 'version.h'
$Crt1     = Join-Path $SdkRoot 'target\lib\crt1.o'
$LibDir   = Join-Path $SdkRoot 'target\lib'

foreach ($p in @($Clang, $Lld, $LdScript, $VerHdr, $Crt1)) {
    if (-not (Test-Path -LiteralPath $p)) {
        throw "Required input missing: $p"
    }
}

$VerText = Get-Content -LiteralPath $VerHdr -Raw
if ($VerText -notmatch '#define\s+ANYPAD_VERSION\s+"([^"]+)"') {
    throw "Could not parse ANYPAD_VERSION from $VerHdr"
}
$Version = $Matches[1]

$GitRev = '44b8312'
$gitCmd = Get-Command $GitExe -ErrorAction SilentlyContinue
if ($gitCmd) {
    $revOut = & $gitCmd.Source -C $SourceRoot describe --always --dirty --abbrev=7 2>$null
    if ($LASTEXITCODE -eq 0 -and $revOut) {
        $GitRev = ($revOut | Select-Object -First 1).Trim()
    }
}
$BuildId = "$GitRev-unofficial-sdk-$SdkTag"

$BuildDir = Join-Path $PSScriptRoot 'build\ps5'
$DistDir  = Join-Path $PSScriptRoot 'dist'
$OutElf   = Join-Path $DistDir "AnyPad-PS5-$Version-unofficial-sdk-$SdkTag.elf"
$OutSha   = "$OutElf.sha256"

if (Test-Path -LiteralPath $BuildDir) {
    Remove-Item -LiteralPath $BuildDir -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $BuildDir, $DistDir | Out-Null

# Generated build identifier included via -I$BuildDir (keeps upstream src/ unmodified).
$BuildIdHdr = Join-Path $BuildDir 'build_id.h'
Set-Content -LiteralPath $BuildIdHdr -Encoding Ascii -Value "#define ANYPAD_BUILD_ID `"$BuildId`""

# Exact 25 translation units from ps5.mk / tools/build-elf-docker.sh.
$Sources = @(
    'util.c', 'log.c', 'crc32.c', 'smp_crypto.c', 'profiles.c', 'generic.c',
    'host.c', 'le.c',
    'web.c', 'web_page.c',
    'config.c', 'evstream.c', 'hotkey.c', 'lock.c', 'netinfo.c', 'usb_desc.c',
    'hci_usb.c', 'ps5_power.c', 'ps5_ui.c', 'ps5_apps.c', 'ps5_sysinfo.c',
    'launcher.c', 'icon_data.c', 'ps5_vpad.c', 'ps5_main.c'
)

$CommonFlags = @(
    '-target', 'x86_64-sie-ps5',
    '-fvisibility-nodllstorageclass=default',
    '-isysroot', $SdkRoot,
    '-isystem', (Join-Path $SdkRoot 'target\include'),
    '-fno-stack-protector',
    '-fno-plt',
    '-femulated-tls'
)

$CFlags = @(
    '-std=c11',
    '-Wall',
    '-Wextra',
    '-O2',
    '-I', $SrcDir,
    '-I', $BuildDir
)

$Objs = @()
Write-Host "Building AnyPad PS5 $Version ($BuildId)..."
foreach ($name in $Sources) {
    $srcPath = Join-Path $SrcDir $name
    if (-not (Test-Path -LiteralPath $srcPath)) {
        throw "Source file missing: $srcPath"
    }
    $objPath = Join-Path $BuildDir ([IO.Path]::ChangeExtension($name, '.o'))
    $Objs += $objPath
    & $Clang @CommonFlags @CFlags '-c' $srcPath '-o' $objPath
    if ($LASTEXITCODE -ne 0) {
        throw "Compile failed for $name (exit $LASTEXITCODE)"
    }
}

# Invoke ld.lld directly using the exact flags from bin/prospero-lld + crt1.o
# + ps5.mk/prospero-clang libs. Avoids win/prospero-lld.exe unquoted-space bug.
# crt1.o is placed after $Objs so _start / e_entry is non-zero.
$LinkArgs = @(
    '-m', 'elf_x86_64',
    '-pie',
    '-T', $LdScript,
    '--eh-frame-hdr',
    '-z', 'max-page-size=0x4000',
    '-mllvm', '-emulated-tls',
    '-L', $LibDir
) + $Objs + @(
    '-lc',
    '-lScePad',
    '-lSceUserService',
    '-lSceSystemService',
    '-lSceAppInstUtil',
    '-ldl',
    $Crt1,
    '-lkernel_web',
    '-lSceLibcInternal',
    '-lSceNet',
    '--hash-style=gnu',
    '-o', $OutElf
)

Write-Host "Linking $OutElf..."
& $Lld @LinkArgs
if ($LASTEXITCODE -ne 0) {
    throw "Link failed (exit $LASTEXITCODE)"
}

$Hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $OutElf).Hash.ToLower()
$FileName = Split-Path -Leaf $OutElf
Set-Content -LiteralPath $OutSha -Encoding Ascii -Value "$Hash  $FileName"

$Size = (Get-Item -LiteralPath $OutElf).Length
Write-Host ("OK: {0} ({1} bytes)" -f $OutElf, $Size)
Write-Host ("SHA256: {0}" -f $Hash)
