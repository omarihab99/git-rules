# One-time setup for Windows developers using PowerShell, run from the repository root:
#     powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1
# It runs the same setup-dev.sh through the shell bundled with Git for Windows,
# so both platforms get identical settings.
$ErrorActionPreference = 'Stop'

$git = (Get-Command git -ErrorAction Stop).Source          # ...\Git\cmd\git.exe
$gitRoot = Split-Path (Split-Path $git -Parent) -Parent     # ...\Git
$sh = Join-Path $gitRoot 'bin\sh.exe'
if (-not (Test-Path $sh)) { throw "Could not find Git for Windows' sh.exe at $sh" }

$root = git rev-parse --show-toplevel
Set-Location $root
& $sh 'scripts/setup-dev.sh'

# Mark hooks executable in the index so they also run on Linux/macOS clones
git update-index --chmod=+x .githooks/pre-commit .githooks/pre-merge-commit .githooks/commit-msg .githooks/pre-push
