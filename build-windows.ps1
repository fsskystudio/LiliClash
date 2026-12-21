# 狸哩clash Windows 桌面版构建脚本（build.sh 的 Windows 对应版本）。
# 脚本所在目录就是项目根，源码在 .\src，产物默认在 src\dist。
# 支持 Windows PowerShell 5.1 与 PowerShell 7（pwsh）。
#
# 用法：
#   .\build-windows.ps1                 构建 release 便携版并打成 zip
#   .\build-windows.ps1 -Installer      另外用 Inno Setup 打安装版 exe（需要 ISCC.exe）
#   .\build-windows.ps1 -SkipPubGet -VerboseBuild -SkipCaBundle
#
# 工具链（优先从 PATH 找，也可用环境变量覆盖；默认沿用 $HOME\workspace\tools 布局）：
#   flutter   FLUTTER_HOME   需要 Flutter 3.50.x（Windows 桌面 + native assets 构建钩子）
#   cargo     CARGO_HOME     需要 Rust；Concord 内核版本由 src\concord\rust-toolchain.toml
#   rustup    RUSTUP_HOME    钉在 1.100.0，rust_api 钉在 1.99.0，rustup 首次构建会自动安装
#   go        GO_HOME        src\concord\crates\tsnet\go\go.mod 钉死 go1.27.3（要求精确版本）
#   gcc                       tsnet 的 cgo 在 Windows x64 上需要 MinGW-w64 的 gcc 在 PATH 上
#   NASM / LLVM              推荐：BoringSSL 的 x64 汇编与 bindgen（LIBCLANG_PATH）
#   ISCC.exe                 仅 -Installer 需要（Inno Setup 6）
#
# 构建链路（对应 build.sh 里 gradle 的 :core:cargoCore / APK 打包）：
#   flutter build windows --release 会先执行 Flutter native assets 构建钩子：
#     src\plugins\setup\hook\build.dart
#       -> 在 src\concord 里跑 `cargo run --locked --target host-tuple -p xtask -- dist`，
#          产出 concord.exe（发布为 FlClashCore.exe）与 Tailscale 库 concord_tsnet.dll；
#       -> 在 src\services\helper 里跑
#          `cargo build --locked --release --target x86_64-pc-windows-msvc --features windows-service`，
#          产出 helper.exe（发布为 FlClashHelperService.exe）
#     src\plugins\rust_api\hook\build.dart
#       -> 构建 src\plugins\rust_api\rust 为 rust_api.dll（Flutter Rust Bridge / Native Assets）
#   钩子把这一组产物发布到 src\libclash\windows-<arch>\<id>\ 并更新 current；
#   windows\CMakeLists.txt 再把 manifest 里列的文件、EnableLoopback.exe、native assets、
#   flutter_windows.dll、data\（app.so、icudtl.dat、flutter_assets）等一起装进
#   src\build\windows\<x64|arm64>\runner\Release\。
#   最后本脚本校验必需文件、复制到 dist\lili-clash-windows-<arch>\ 并打 zip。
#
# 注意：本机没有 Flutter / Rust / Go 工具链时脚本会先报出缺什么，再退出。

[CmdletBinding()]
param(
  [switch]$SkipPubGet,
  [switch]$Installer,
  [switch]$VerboseBuild,
  [switch]$SkipCaBundle,
  [string]$Arch = '',
  [string]$OutDir = ''
)

$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$srcDir = Join-Path $scriptDir 'src'
if (-not (Test-Path $srcDir)) {
  Write-Host "❌ 找不到源码目录：$srcDir" -ForegroundColor Red
  exit 1
}

# ---------------------------------------------------------------- 架构
if ($Arch -ne '' -and $Arch -ne 'amd64' -and $Arch -ne 'arm64') {
  Write-Host "❌ 不支持的 -Arch：$Arch（可用 amd64 / arm64）" -ForegroundColor Red
  exit 1
}
$hostArch = 'amd64'
if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') {
  $hostArch = 'arm64'
}
if ([string]::IsNullOrEmpty($Arch)) {
  $Arch = $hostArch
}
if ($Arch -ne $hostArch) {
  Write-Host "⚠️  本机是 $hostArch，只能在对应架构的 Windows 上原生构建（指定了 -Arch $Arch）。" -ForegroundColor Yellow
  exit 1
}
if ($Arch -eq 'arm64') {
  $flutterArch = 'arm64'
  $triple = 'aarch64-pc-windows-msvc'
  $innoArch = 'arm64'
} else {
  $flutterArch = 'x64'
  $triple = 'x86_64-pc-windows-msvc'
  $innoArch = 'x64'
}

# ---------------------------------------------------------------- 工具链环境变量与 PATH
$toolsHome = $env:TOOLS_HOME
if (-not $toolsHome) { $toolsHome = Join-Path $HOME 'workspace\tools' }

if (-not $env:FLUTTER_HOME) {
  $candidate = Join-Path $toolsHome 'flutter'
  if (Test-Path (Join-Path $candidate 'bin\flutter.bat')) { $env:FLUTTER_HOME = $candidate }
}
if (-not $env:CARGO_HOME) {
  $candidate = Join-Path $toolsHome 'cargo'
  if (Test-Path (Join-Path $candidate 'bin\cargo.exe')) { $env:CARGO_HOME = $candidate }
}
if (-not $env:RUSTUP_HOME) {
  $candidate = Join-Path $toolsHome 'rustup'
  if (Test-Path $candidate) { $env:RUSTUP_HOME = $candidate }
}
if (-not $env:GO_HOME) {
  $candidate = Join-Path $toolsHome 'go'
  if (Test-Path (Join-Path $candidate 'bin\go.exe')) { $env:GO_HOME = $candidate }
}

$prepend = New-Object System.Collections.Generic.List[string]
if ($env:FLUTTER_HOME) { $prepend.Add((Join-Path $env:FLUTTER_HOME 'bin')) }
if ($env:CARGO_HOME) { $prepend.Add((Join-Path $env:CARGO_HOME 'bin')) }
if ($env:GO_HOME) { $prepend.Add((Join-Path $env:GO_HOME 'bin')) }
$prepend.Add((Join-Path $HOME '.cargo\bin'))
$env:Path = ($prepend -join ';') + ';' + $env:Path

function Test-Tool([string]$name, [string]$hint) {
  $cmd = Get-Command $name -ErrorAction SilentlyContinue
  if (-not $cmd) {
    Write-Host "⚠️  找不到 $name：$hint" -ForegroundColor Yellow
    return $false
  }
  return $true
}

$missingTools = $false
if (-not (Test-Tool 'flutter' '安装 Flutter 3.50.x 并把 bin 加入 PATH（或设 FLUTTER_HOME）')) { $missingTools = $true }
if (-not (Test-Tool 'cargo' '安装 Rust（rustup），Concord 内核 / Helper / rust_api 由 cargo 构建')) { $missingTools = $true }
if (-not (Test-Tool 'go' '安装 Go 1.27.3（tsnet 要求精确版本），Tailscale 库由它构建')) { $missingTools = $true }
if ($missingTools) {
  Write-Host '❌ 缺少必需工具链，先装好再跑本脚本。' -ForegroundColor Red
  exit 1
}
if (-not (Get-Command 'gcc' -ErrorAction SilentlyContinue)) {
  Write-Host '⚠️  PATH 上没找到 gcc（MinGW-w64）：tsnet 的 cgo 需要它，构建可能在 Tailscale 库一步失败。' -ForegroundColor Yellow
}

Write-Host '== 工具链 ==' -ForegroundColor Cyan
& flutter --version
& cargo --version
& rustc --version
& go version

# ---------------------------------------------------------------- CA 证书包（Concord 内核与请求共用）
$caBundle = Join-Path $srcDir 'concord\assets\ca-certificates.crt'
$caUrl = 'https://curl.se/ca/cacert-2026-09-25.pem'
$caSha256 = 'a41b5d356aea97a529fe27e0f7316d2f9d946d75927476cf9cf1b90637d00505'
if (-not $SkipCaBundle) {
  $needCa = $true
  if (Test-Path $caBundle) {
    if ((Get-Item $caBundle).Length -gt 0) { $needCa = $false }
  }
  if ($needCa) {
    Write-Host "↓ 下载 CA 证书包 $caUrl" -ForegroundColor Cyan
    try {
      [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
      Invoke-WebRequest -Uri $caUrl -OutFile $caBundle -UseBasicParsing
      $caHash = (Get-FileHash -Algorithm SHA256 $caBundle).Hash.ToLowerInvariant()
      if ($caHash -ne $caSha256) {
        throw "SHA-256 不匹配：$caHash"
      }
      Write-Host '  ✓ CA 证书包校验通过'
    } catch {
      Write-Host "⚠️  CA 证书包下载/校验失败：$($_.Exception.Message)" -ForegroundColor Yellow
      Write-Host "    请检查网络后重试（或手动放到 $caBundle）。" -ForegroundColor Yellow
      exit 1
    }
  }
}

# ---------------------------------------------------------------- 构建
Push-Location $srcDir
try {
  if (-not $SkipPubGet) {
    Write-Host '== flutter pub get ==' -ForegroundColor Cyan
    & flutter pub get
    if ($LASTEXITCODE -ne 0) {
      Write-Host "❌ flutter pub get 失败（exit $LASTEXITCODE）" -ForegroundColor Red
      exit $LASTEXITCODE
    }
  }

  Write-Host '== flutter build windows --release ==' -ForegroundColor Cyan
  Write-Host '   Rust 组件（FlClashCore.exe、concord_tsnet.dll、FlClashHelperService.exe、rust_api.dll）'
  Write-Host '   由 Flutter native assets 构建钩子在本次构建中自动 cargo 构建。'
  $buildArgs = @('build', 'windows', '--release', '--dart-define=APP_ENV=stable')
  if ($VerboseBuild) { $buildArgs += '--verbose' }
  & flutter @buildArgs
  $buildExit = $LASTEXITCODE
  Write-Host "BUILD_EXIT=$buildExit"
  if ($buildExit -ne 0) {
    Write-Host "❌ 构建失败，看看 src\.dart_tool\setup_build_cache\hook.log 里的 Core / Helper 钩子输出。" -ForegroundColor Red
    exit $buildExit
  }
} finally {
  Pop-Location
}

# ---------------------------------------------------------------- 校验构建输出
$releaseDir = Join-Path $srcDir "build\windows\$flutterArch\runner\Release"
if (-not (Test-Path $releaseDir)) {
  Write-Host "❌ 找不到构建输出目录：$releaseDir" -ForegroundColor Red
  exit 1
}

$requiredFiles = @(
  'LiliClash.exe',
  'flutter_windows.dll',
  'FlClashCore.exe',
  'FlClashHelperService.exe',
  'concord_tsnet.dll',
  'EnableLoopback.exe',
  'manifest.json',
  'data\app.so',
  'data\icudtl.dat',
  'data\flutter_assets'
)
$missing = @()
foreach ($item in $requiredFiles) {
  if (-not (Test-Path (Join-Path $releaseDir $item))) { $missing += $item }
}
$rustApiDll = Get-ChildItem -Path $releaseDir -Filter 'rust_api*.dll' -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $rustApiDll) { $missing += 'rust_api*.dll' }
if ($missing.Count -gt 0) {
  Write-Host "❌ 构建目录缺少必需文件：$($missing -join ', ')" -ForegroundColor Red
  Write-Host "   看看 src\.dart_tool\setup_build_cache\hook.log 里 Core / Helper / rust_api 钩子的输出。" -ForegroundColor Red
  exit 1
}

# ---------------------------------------------------------------- 整理产物并打 zip
$pubspecText = Get-Content (Join-Path $srcDir 'pubspec.yaml') -Raw
$versionMatch = [regex]::Match($pubspecText, '(?m)^version:\s*([^\s#]+)')
if (-not $versionMatch.Success) {
  Write-Host '❌ 读不到 src\pubspec.yaml 里的 version' -ForegroundColor Red
  exit 1
}
$fullVersion = $versionMatch.Groups[1].Value
$versionName = $fullVersion.Split('+')[0]

if ([string]::IsNullOrEmpty($OutDir)) {
  $OutDir = Join-Path $srcDir 'dist'
} elseif (-not [System.IO.Path]::IsPathRooted($OutDir)) {
  $OutDir = Join-Path $srcDir $OutDir
}
New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$OutDir = (Resolve-Path $OutDir).Path

$bundleName = "lili-clash-windows-$Arch"
$stageDir = Join-Path $OutDir $bundleName
if (Test-Path $stageDir) { Remove-Item $stageDir -Recurse -Force }
Copy-Item -Path $releaseDir -Destination $stageDir -Recurse

$zipPath = Join-Path $OutDir "$bundleName.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path (Join-Path $stageDir '*') -DestinationPath $zipPath -CompressionLevel Optimal
$zipHash = (Get-FileHash -Algorithm SHA256 $zipPath).Hash.ToLowerInvariant()
$zipSizeMb = [math]::Round((Get-Item $zipPath).Length / 1MB, 2)
Write-Host ""
Write-Host "ZIP: $zipPath ($zipSizeMb MB)" -ForegroundColor Green
Write-Host "SHA256: $zipHash"

# ---------------------------------------------------------------- 安装版 exe（Inno Setup）
if ($Installer) {
  $iscc = $null
  if ($env:INNO_SETUP_PATH) {
    $candidate = Join-Path $env:INNO_SETUP_PATH 'ISCC.exe'
    if (Test-Path $candidate) { $iscc = $candidate }
  }
  if (-not $iscc) {
    foreach ($dir in @('C:\Program Files (x86)\Inno Setup 6', 'C:\Program Files\Inno Setup 6')) {
      $candidate = Join-Path $dir 'ISCC.exe'
      if (Test-Path $candidate) { $iscc = $candidate; break }
    }
  }
  if (-not $iscc) {
    $cmd = Get-Command 'iscc' -ErrorAction SilentlyContinue
    if ($cmd) { $iscc = $cmd.Source }
  }
  if (-not $iscc) {
    Write-Host '⚠️  没找到 Inno Setup 6 的 ISCC.exe：装好 Inno Setup 6（或设 INNO_SETUP_PATH）后再跑 -Installer。' -ForegroundColor Yellow
    exit 1
  }

  # 读 windows\packaging\exe\make_config.yaml（简单的 key: value 平面结构）
  $configPath = Join-Path $srcDir 'windows\packaging\exe\make_config.yaml'
  $cfg = @{}
  foreach ($line in Get-Content $configPath -Encoding UTF8) {
    $m = [regex]::Match($line, '^\s*([A-Za-z0-9_]+)\s*:\s*(.*?)\s*$')
    if ($m.Success) {
      $value = $m.Groups[2].Value
      if ($value.Length -ge 2 -and $value.StartsWith('"') -and $value.EndsWith('"')) {
        $value = $value.Substring(1, $value.Length - 2)
      }
      $cfg[$m.Groups[1].Value] = $value
    }
  }

  $installDirName = '{autopf64}\' + $cfg['app_name']
  if ($cfg.ContainsKey('install_dir_name') -and $cfg['install_dir_name']) {
    $installDirName = $cfg['install_dir_name']
  }
  $outBaseName = "$bundleName-setup"
  $issStageDir = Join-Path $OutDir ($outBaseName + '_exe')
  if (Test-Path $issStageDir) { Remove-Item $issStageDir -Recurse -Force }
  Copy-Item -Path $releaseDir -Destination $issStageDir -Recurse

  $templateName = $cfg['script_template']
  $issTemplatePath = Join-Path $srcDir ('windows\packaging\exe\' + $templateName)
  $template = Get-Content $issTemplatePath -Raw -Encoding UTF8
  $vars = @{
    APP_ID = $cfg['app_id']
    APP_NAME = $cfg['app_name']
    APP_VERSION = $fullVersion
    DISPLAY_NAME = $cfg['display_name']
    AUTOSTART_ID = 'FlClash'
    PUBLISHER_NAME = $cfg['publisher']
    PUBLISHER_URL = $cfg['publisher_url']
    INSTALL_DIR_NAME = $installDirName
    EXECUTABLE_NAME = $cfg['executable_name']
    OUTPUT_BASE_FILENAME = $outBaseName
    SOURCE_DIR = (Split-Path -Leaf $issStageDir)
    SETUP_ICON_FILE = (Join-Path $srcDir ($cfg['setup_icon_file'] -replace '/', '\'))
    WIZARD_IMAGE_FILE = (Join-Path $srcDir ($cfg['wizard_image_file'] -replace '/', '\'))
    WIZARD_SMALL_IMAGE_FILE = (Join-Path $srcDir ($cfg['wizard_small_image_file'] -replace '/', '\'))
    CHINESE_SIMPLIFIED_MESSAGES = (Join-Path $srcDir 'windows\packaging\exe\ChineseSimplified.isl')
    ARCH = $innoArch
  }
  $rendered = $template
  foreach ($key in $vars.Keys) {
    $rendered = $rendered.Replace('{{' + $key + '}}', $vars[$key])
  }
  $leftover = [regex]::Match($rendered, '\{\{[A-Z_]+\}\}')
  if ($leftover.Success) {
    Write-Host "❌ inno_setup.iss 还有未替换的占位符：$($leftover.Value)" -ForegroundColor Red
    Remove-Item $issStageDir -Recurse -Force -ErrorAction SilentlyContinue
    exit 1
  }
  $issPath = Join-Path $OutDir "$outBaseName.iss"
  $utf8Bom = New-Object -TypeName System.Text.UTF8Encoding -ArgumentList $true
  [System.IO.File]::WriteAllText($issPath, $rendered, $utf8Bom)

  Write-Host '== Inno Setup: ISCC.exe ==' -ForegroundColor Cyan
  Push-Location $OutDir
  try {
    & $iscc $issPath
    $isccExit = $LASTEXITCODE
  } finally {
    Pop-Location
  }
  Remove-Item $issStageDir -Recurse -Force -ErrorAction SilentlyContinue
  Remove-Item $issPath -Force -ErrorAction SilentlyContinue
  if ($isccExit -ne 0) {
    Write-Host "❌ Inno Setup 编译失败（exit $isccExit）" -ForegroundColor Red
    exit $isccExit
  }
  $setupPath = Join-Path $OutDir "$outBaseName.exe"
  if (-not (Test-Path $setupPath)) {
    Write-Host "❌ 没看到 Inno Setup 输出：$setupPath" -ForegroundColor Red
    exit 1
  }
  $setupHash = (Get-FileHash -Algorithm SHA256 $setupPath).Hash.ToLowerInvariant()
  $setupSizeMb = [math]::Round((Get-Item $setupPath).Length / 1MB, 2)
  Write-Host ""
  Write-Host "安装版: $setupPath ($setupSizeMb MB)" -ForegroundColor Green
  Write-Host "SHA256: $setupHash"
}

Write-Host ""
Write-Host "✓ 狸哩clash Windows v$versionName ($Arch) 构建完成，产物在 $OutDir" -ForegroundColor Green
Get-ChildItem $OutDir -File | Format-Table Name, @{Name = 'MB'; Expression = { [math]::Round($_.Length / 1MB, 2) } }, LastWriteTime -AutoSize
exit 0
