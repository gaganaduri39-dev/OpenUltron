<#
.SYNOPSIS
    One-click setup for Ultron on Windows 10/11, run by "Install Ultron.cmd".

.DESCRIPTION
    Works from the folder this repo was cloned or unzipped into. It:
      1. installs uv (Python package manager) if it is missing; uv fetches
         a suitable Python by itself,
      2. installs Node.js LTS with winget if Node 22+ is missing,
      3. installs Ultron's Python packages (uv sync) and the HUD (npm install),
      4. asks once for a free NVIDIA API key if no AI provider is set up yet,
      5. puts an "Ultron" shortcut on the desktop and starts Ultron.

    Safe to run again: finished steps are skipped or just refreshed.
#>

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
Set-Location $Root

function Say  ($msg) { Write-Host "  $msg" -ForegroundColor Cyan }
function Good ($msg) { Write-Host "  [ok] $msg" -ForegroundColor Green }
function Warn ($msg) { Write-Host "  [!]  $msg" -ForegroundColor Yellow }
function Stop-Setup ($msg) {
    Write-Host ""
    Write-Host "  [x]  $msg" -ForegroundColor Red
    Write-Host ""
    throw $msg
}

# Tools installed during this run land on the User PATH, which this process
# did not inherit. Re-read it (expanding %VAR% entries) so they are found.
function Update-Path {
    $m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $u = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = [Environment]::ExpandEnvironmentVariables("$m;$u") +
        ";$env:USERPROFILE\.local\bin;$env:ProgramFiles\nodejs"
}

Write-Host ""
Write-Host "  ===== Ultron setup =====" -ForegroundColor Red
Write-Host "  Folder: $Root"
Write-Host "  The first run downloads about 2-3 GB and can take 10-20 minutes."
Write-Host ""

if (-not (Test-Path (Join-Path $Root 'pyproject.toml'))) {
    Stop-Setup "Run this from the unzipped OpenUltron folder (pyproject.toml not found)."
}
if ([Environment]::OSVersion.Version.Build -lt 17763) {
    Stop-Setup "Ultron needs Windows 10 (version 1809) or newer."
}

# -- 1. uv ------------------------------------------------------------------
Say "Step 1/5: uv (Python package manager)"
Update-Path
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    Say "Installing uv..."
    powershell -NoProfile -ExecutionPolicy Bypass -Command "irm https://astral.sh/uv/install.ps1 | iex"
    Update-Path
    if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
        Stop-Setup "Could not install uv. Install it from https://docs.astral.sh/uv/ and run this again."
    }
}
Good "uv $((uv --version) -replace '^uv ', '')"

# -- 2. Node.js 22+ ---------------------------------------------------------
Say "Step 2/5: Node.js 22 or newer"
function Get-NodeMajor {
    if (-not (Get-Command node -ErrorAction SilentlyContinue)) { return 0 }
    try { return [int]((node --version) -replace '^v(\d+)\..*', '$1') } catch { return 0 }
}
if ((Get-NodeMajor) -lt 22) {
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        Say "Installing Node.js LTS with winget..."
        winget install --id OpenJS.NodeJS.LTS --silent --accept-source-agreements --accept-package-agreements
        Update-Path
    }
    if ((Get-NodeMajor) -lt 22) {
        Stop-Setup "Node.js 22+ is needed. Install the LTS version from https://nodejs.org, then run this again."
    }
}
Good "Node.js $(node --version)"

# -- 3. Ultron itself -------------------------------------------------------
Say "Step 3/5: Ultron's Python packages (the longest step)"
uv sync --extra desktop --extra voice --extra ultron-desktop --extra browser
if ($LASTEXITCODE -ne 0) { Stop-Setup "Installing the Python packages failed (see the messages above)." }
Good "Python packages installed"

Say "Step 4/5: the HUD screen"
Push-Location (Join-Path $Root 'frontend')
try {
    npm install --no-audit --no-fund
    if ($LASTEXITCODE -ne 0) { Stop-Setup "npm install failed (see the messages above)." }
} finally { Pop-Location }
Good "HUD installed"

# -- 4. AI key --------------------------------------------------------------
Say "Step 5/5: the AI brain"
$Home2 = if ($env:OPENJARVIS_HOME) { $env:OPENJARVIS_HOME } else { Join-Path $env:USERPROFILE '.openjarvis' }
$Keys = Join-Path $Home2 'cloud-keys.env'
New-Item -ItemType Directory -Force -Path $Home2 | Out-Null
$existing = if (Test-Path $Keys) { Get-Content $Keys -Raw } else { '' }
$configured = $existing -match '(?m)^\s*(ULTRON_PROVIDER|NVIDIA_API_KEY|OPENROUTER_API_KEY)[ \t]*=[ \t]*\S'
$omniroute = Test-Path (Join-Path $env:APPDATA 'npm\omniroute.cmd')
if ($configured -or $omniroute) {
    Good "An AI provider is already set up ($Keys)"
} else {
    Write-Host ""
    Write-Host "  Ultron needs a free AI key to think. To get one:" -ForegroundColor White
    Write-Host "    1. Open https://build.nvidia.com and sign in (free)."
    Write-Host "    2. Open any Nemotron model and click 'Get API Key'."
    Write-Host "    3. Copy the key. It starts with nvapi-"
    Write-Host ""
    $key = (Read-Host "  Paste your nvapi- key here (or press Enter to skip)").Trim()
    if ($key) {
        if (-not $key.StartsWith('nvapi-')) { Warn "That doesn't start with nvapi-, saving it anyway." }
        $lines = @(
            '',
            '# Added by Install Ultron.cmd: talk to NVIDIA directly (no OmniRoute needed)',
            'ULTRON_PROVIDER=nvidia',
            "NVIDIA_API_KEY=$key"
        )
        # No byte-order mark: Ultron's key reader expects plain UTF-8.
        $text = ($lines -join "`r`n") + "`r`n"
        [IO.File]::AppendAllText($Keys, $text, (New-Object Text.UTF8Encoding $false))
        Good "Key saved to $Keys"
    } else {
        Warn "Skipped. Ultron will only answer from a local Ollama model until you add a key to $Keys"
    }
}

# -- 5. Shortcut + launch ---------------------------------------------------
$Start = Join-Path $Root 'Start Ultron.cmd'
try {
    $desktop = [Environment]::GetFolderPath('Desktop')
    $lnk = (New-Object -ComObject WScript.Shell).CreateShortcut((Join-Path $desktop 'Ultron.lnk'))
    $lnk.TargetPath = $Start
    $lnk.WorkingDirectory = $Root
    $lnk.WindowStyle = 7  # minimized: the .cmd window closes right away anyway
    $lnk.Description = 'Start Ultron'
    $lnk.Save()
    Good "Added an 'Ultron' shortcut to your desktop"
} catch {
    Warn "Could not create a desktop shortcut. Use 'Start Ultron.cmd' in $Root instead."
}

Write-Host ""
Write-Host "  ===== Done! Starting Ultron... =====" -ForegroundColor Green
Write-Host "  Look for the red orb and the tray icon near the clock."
Write-Host "  Say: 'Ultron, what's the weather?'"
Write-Host "  Next time, just double-click the Ultron shortcut on your desktop."
Write-Host ""
Start-Process -FilePath $Start -WorkingDirectory $Root
