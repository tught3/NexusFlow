# Flow 에뮬레이터 디스크 관리 (2026-10-08, NexusFlow 요구로 신설)
#
# 원칙: 각 앱 세션은 **자기 앱의 AVD/빌드 출력만** 다룬다. 이 스크립트는
# -App으로 지정된 앱의 것만 삭제하며, 타 앱 AVD는 총량 집계로만 보고한다.
#
#   (스위치 없음)              : 자기 앱 AVD·빌드 출력 용량 + 드라이브 여유 보고
#   -ClearAppData -App <앱> -Package <pkg> : 앱 데이터만 초기화(pm clear). 앱 설치·AVD 유지. 실행 중 필요.
#   -TrimGuest -App <앱>       : 게스트 fstrim(/data, /cache) — 삭제된 블록을 반영. 실행 중 필요.
#   -Compact -App <앱>         : 에뮬레이터 중지 상태에서 qcow2 이미지 압축(qemu-img convert).
#                                앱 설치·AVD 설정 보존하면서 실제 디스크 회수. TrimGuest 후에 쓴다.
#   -ClearSnapshots -App <앱>  : RAM 스냅샷(수 GB) 삭제. 앱 설치·데이터 보존, 다음 부팅만 콜드.
#   -WipeData -App <앱>        : (최후) AVD 전량 삭제. 앱 설치·데이터 모두 사라짐 — 재생성됨.
#   -CleanBuildOutputs -App <앱>: Flutter 빌드 중간산출물만 삭제(최종 APK/outputs 보존).
#   -MinFreeGb <N>             : E: 여유가 N GB 미만이면 보고에 경고 표시(기본 20).
#
# 용량 관리 의사결정 순서: 보존하며 회수 = TrimGuest → Compact.
# 앱 데이터까지 초기화해도 되면 + ClearAppData 후 다시 Trim/Compact.
# AVD가 깨졌거나 전부 처음부터면 WipeData(최후).

[CmdletBinding()]
param(
    [switch]$WipeData,
    [switch]$CleanBuildOutputs,
    [switch]$ClearAppData,
    [switch]$TrimGuest,
    [switch]$ClearSnapshots,
    [switch]$Compact,
    [string]$App,
    [string]$Package,
    [int]$MinFreeGb = 20
)

$ErrorActionPreference = 'Stop'

$emulatorsJson = 'E:\FluxStudio\.tools\flow-emulator\emulators.json'
$foreignAvdRoot = 'C:\Users\tught\.android\avd'
$managedBuildPaths = @{
    'NexusFlow' = 'E:\FluxStudio\NexusFlow\build'
}

function Get-FreeGb([string]$DriveRoot) {
    return [Math]::Round((Get-PSDrive -Name $DriveRoot.TrimEnd('\').TrimEnd(':')).Free / 1GB, 1)
}

function Get-DirSizeGb([string]$Path) {
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    $bytes = (Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue |
        Measure-Object -Property Length -Sum).Sum
    if ($null -eq $bytes) { return 0.0 }
    return [Math]::Round($bytes / 1GB, 2)
}

function Get-AppEntry([string]$Name) {
    if (-not (Test-Path -LiteralPath $emulatorsJson)) { throw "EMULATORS_JSON_MISSING:$emulatorsJson" }
    $config = Get-Content -LiteralPath $emulatorsJson -Raw | ConvertFrom-Json
    foreach ($prop in $config.PSObject.Properties) {
        if ($prop.Name -ne $Name) { continue }
        if ($prop.Value -isnot [PSCustomObject]) { return $null }
        return $prop.Value
    }
    return $null
}

function Show-Report([string]$AppName) {
    Write-Host '== 디스크 여유 =='
    foreach ($d in @('C:\', 'E:\')) {
        $free = Get-FreeGb $d
        $flag = if ($d -eq 'E:\' -and $free -lt $MinFreeGb) { '  <-- 에뮬레이터 기동 경고' } else { '' }
        Write-Host ("  {0} 여유 {1} GB{2}" -f $d, $free, $flag)
    }
    Write-Host ''
    Write-Host ("== [{0}] 내 AVD ==" -f $AppName)
    $entry = Get-AppEntry $AppName
    if ($entry) {
        $homeProp = $entry.PSObject.Properties['avdHome']
        $nameProp = $entry.PSObject.Properties['avdName']
        if ($homeProp -and $nameProp) {
            $avdDir = Join-Path $homeProp.Value "$($nameProp.Value).avd"
            $s = Get-DirSizeGb $avdDir
            $shown = if ($null -eq $s) { '없음(미생성)' } else { "$s GB" }
            Write-Host ("  {0}  {1}  port={2}" -f $nameProp.Value, $shown, $entry.PSObject.Properties['port'].Value)
        } else {
            Write-Host '  (avdHome/avdName 미등록 — Start-FlowEmulator.ps1이 생성합니다)'
        }
    } else {
        Write-Host '  (emulators.json에 미등록)'
    }
    if ($managedBuildPaths.ContainsKey($AppName)) {
        $build = $managedBuildPaths[$AppName]
        $s = Get-DirSizeGb $build
        $shown = if ($null -eq $s) { '없음' } else { "$s GB" }
        Write-Host ("  Flutter 빌드 출력  {0}  ({1})" -f $shown, $build)
    }
    Write-Host ''
    Write-Host '== 타 앱 AVD (집계만 — 이 스크립트가 다루지 않음) =='
    if (Test-Path -LiteralPath $foreignAvdRoot) {
        $foreign = Get-ChildItem -LiteralPath $foreignAvdRoot -Directory -Filter '*.avd'
        $total = 0.0
        foreach ($dir in $foreign) { $total += (Get-DirSizeGb $dir.FullName) }
        Write-Host ("  C: 관리 밖 AVD {0}개  총 {1} GB — 각 앱 소유이므로 여기서 삭제하지 않는다" -f $foreign.Count, [Math]::Round($total, 1))
    }
}

if (-not $WipeData -and -not $CleanBuildOutputs -and -not $ClearAppData -and -not $TrimGuest -and -not $Compact -and -not $ClearSnapshots) {
    Show-Report $App
    exit 0
}

if (-not $App) { throw 'APP_REQUIRED: 파괴/정리 스위치에는 -App이 필요합니다' }
$appEntry = Get-AppEntry $App
if (-not $appEntry) { throw "APP_NOT_REGISTERED:$App — emulators.json에 등록된 앱만 관리합니다" }
$homeProp = $appEntry.PSObject.Properties['avdHome']
$nameProp = $appEntry.PSObject.Properties['avdName']
$portProp = $appEntry.PSObject.Properties['port']

function Get-AvdDirFor([string]$AppName, $hProp, $nProp) {
    if (-not $hProp -or -not $nProp) { throw "NO_AVD_SPEC:$AppName — avdHome/avdName이 등록되지 않은 앱입니다" }
    $h = $hProp.Value
    if (-not $h.StartsWith('E:\', [StringComparison]::OrdinalIgnoreCase)) { throw "E_PATH_REQUIRED:$h" }
    return (Join-Path $h "$($nProp.Value).avd")
}

# ── 보존형: ClearAppData / TrimGuest (에뮬레이터 실행 중 필요) ─────
if ($ClearAppData -or $TrimGuest) {
    if (-not $portProp) { throw "NO_PORT:$App" }
    $serial = "emulator-$($portProp.Value)"
    if ($ClearAppData) {
        if (-not $Package) { throw "PACKAGE_REQUIRED:-ClearAppData에는 -Package가 필요합니다" }
        Write-Host "pm clear $Package ($serial)"
        & 'C:\platform-tools\adb.exe' -s $serial shell pm clear $Package
        if ($LASTEXITCODE -ne 0) { throw "PM_CLEAR_FAILED:exit=$LASTEXITCODE" }
        Write-Host '완료 — 앱 데이터 초기화(앱 설치·AVD는 유지). 이어서 -TrimGuest 권장.'
    }
    if ($TrimGuest) {
        foreach ($vol in @('/data', '/cache')) {
            Write-Host "fstrim $vol ($serial)"
            & 'C:\platform-tools\adb.exe' -s $serial shell fstrim -v $vol
        }
        Write-Host '완료 — 삭제 블록 반영. 이제 Stop 후 -Compact로 실제 파일 회수.'
    }
    exit 0
}

# ── 보존형: ClearSnapshots (에뮬레이터 중지 상태, RAM 스냅샷 삭제) ──
if ($ClearSnapshots) {
    $avdDir = Get-AvdDirFor $App $homeProp $nameProp
    $snapDir = Join-Path $avdDir 'snapshots'
    if (-not (Test-Path -LiteralPath $snapDir)) { Write-Host '삭제할 스냅샷이 없습니다.'; exit 0 }
    $before = Get-DirSizeGb $snapDir
    Write-Host ("삭제: $snapDir ($before GB) — 앱·데이터 보존, 다음 부팅만 콜드 부팅입니다.")
    Remove-Item -LiteralPath $snapDir -Recurse -Force
    Write-Host ("완료 — {0} GB 회수" -f $before)
    exit 0
}

# ── 보존형: Compact (에뮬레이터 중지 상태, qcow2 압축) ─────────────
if ($Compact) {
    $qemuImg = 'C:\Users\tught\AppData\Local\Android\Sdk\emulator\qemu-img.exe'
    if (-not (Test-Path -LiteralPath $qemuImg)) { throw "QEMU_IMG_MISSING:$qemuImg" }
    $avdDir = Get-AvdDirFor $App $homeProp $nameProp
    if (-not (Test-Path -LiteralPath $avdDir)) { Write-Host "압축할 AVD가 없습니다: $avdDir"; exit 0 }
    $lockFile = Join-Path $avdDir 'hardware-qemu.ini.lock'
    if (Test-Path -LiteralPath $lockFile) { throw "EMULATOR_RUNNING:$App — Stop-FlowEmulator.ps1 -App $App 으로 먼저 닫으십시오" }
    $before = Get-DirSizeGb $avdDir
    $growable = Get-ChildItem -LiteralPath $avdDir -File | Where-Object {
        $_.Extension -in @('.qcow2', '.img') -and $_.Name -notmatch 'snapshot|\.lock$' -and $_.Length -gt 50MB
    }
    foreach ($img in $growable) {
        $tmp = "$($img.FullName).compact-tmp"
        if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force }
        Write-Host "압축: $($img.Name) ($([Math]::Round($img.Length / 1GB, 2)) GB)"
        & $qemuImg convert -O qcow2 $img.FullName $tmp
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $tmp)) { throw "QEMU_CONVERT_FAILED:$($img.Name)" }
        $newSize = (Get-Item -LiteralPath $tmp).Length
        if ($newSize -lt $img.Length) {
            $bak = "$($img.FullName).bak"
            Move-Item -LiteralPath $img.FullName -Destination $bak -Force
            Move-Item -LiteralPath $tmp -Destination $img.FullName -Force
            Remove-Item -LiteralPath $bak -Force
            Write-Host ("  {0} GB -> {1} GB" -f [Math]::Round($img.Length / 1GB, 2), [Math]::Round($newSize / 1GB, 2))
        } else {
            Remove-Item -LiteralPath $tmp -Force
            Write-Host "  건너뜀(압축 이득 없음): $($img.Name)"
        }
    }
    $after = Get-DirSizeGb $avdDir
    Write-Host ("완료 — AVD 용량 {0} GB -> {1} GB (앱 설치·데이터 보존)" -f $before, $after)
    exit 0
}

if ($WipeData) {
    $avdDir = Get-AvdDirFor $App $homeProp $nameProp
    if (-not (Test-Path -LiteralPath $avdDir)) { Write-Host "초기화할 AVD가 없습니다: $avdDir"; exit 0 }
    $lockFile = Join-Path $avdDir 'hardware-qemu.ini.lock'
    if (Test-Path -LiteralPath $lockFile) { throw "EMULATOR_RUNNING:$App — Stop-FlowEmulator.ps1 -App $App 으로 먼저 닫으십시오" }
    $size = Get-DirSizeGb $avdDir
    Write-Host "삭제: $avdDir ($size GB) — 다음 Start-FlowEmulator.ps1 -App $App 실행 때 새로 생성합니다."
    Remove-Item -LiteralPath $avdDir -Recurse -Force
    Write-Host ("완료 — {0} GB 회수" -f $size)
    exit 0
}

if ($CleanBuildOutputs) {
    if (-not $managedBuildPaths.ContainsKey($App)) { throw "NO_BUILD_PATH:$App — 이 스크립트에 등록되지 않은 프로젝트입니다" }
    $targets = @(
        (Join-Path $managedBuildPaths[$App] 'app\.intermediates'),
        (Join-Path $managedBuildPaths[$App] 'app\intermediates'),
        (Join-Path $managedBuildPaths[$App] '.gradle')
    )
    $freed = 0.0
    foreach ($t in $targets) {
        if (Test-Path -LiteralPath $t) {
            $s = Get-DirSizeGb $t
            Write-Host "삭제: $t ($s GB)"
            Remove-Item -LiteralPath $t -Recurse -Force
            $freed += $s
        }
    }
    Write-Host ("완료 — {0} GB 회수 (최종 APK/outputs는 보존)" -f [Math]::Round($freed, 2))
    exit 0
}
