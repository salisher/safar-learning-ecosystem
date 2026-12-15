param(
    [ValidateRange(1024, 65535)] [int] $ApiPort = 8000,
    [ValidateRange(1024, 65535)] [int] $WebPort = 5180,
    [switch] $BackendOnly,
    [switch] $SkipSeed
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$backend = Join-Path $repo 'backend'
$python = Join-Path $backend '.venv\Scripts\python.exe'
$apiUrl = "http://127.0.0.1:$ApiPort"
$webUrl = "http://127.0.0.1:$WebPort"

function Invoke-DevCommand {
    param([string] $Step, [string] $Command, [string[]] $CommandArgs)
    Write-Host $Step
    & $Command @CommandArgs
    if ($LASTEXITCODE -ne 0) { throw "$Step failed (exit $LASTEXITCODE)." }
}

function Assert-DevPortAvailable {
    param([int] $Port)
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, $Port)
    try { $listener.Start() }
    catch { throw "Port $Port is unavailable. Stop the service using it or choose a different port." }
    finally { $listener.Stop() }
}

function Wait-DevHttp {
    param([string] $Url, [string] $Step, [Diagnostics.Process] $Process)
    $deadline = [DateTime]::UtcNow.AddSeconds(30)
    do {
        if ($Process -and $Process.HasExited) { throw "$Step exited. See the backend logs listed above." }
        try {
            $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 2
            if ($response.StatusCode -eq 200) { return }
        } catch { Start-Sleep -Milliseconds 300 }
    } while ([DateTime]::UtcNow -lt $deadline)
    throw "$Step did not become ready at $Url."
}

Get-Command docker -ErrorAction Stop | Out-Null
if (-not $BackendOnly) {
    Get-Command flutter -ErrorAction Stop | Out-Null
    if ($WebPort -eq $ApiPort) { throw 'Choose different ports for the API and Flutter.' }
    Assert-DevPortAvailable $WebPort
}
Assert-DevPortAvailable $ApiPort

# Scope the Compose endpoints to this launch, even if the shell points at another environment.
$localSettings = @{
    ENV = 'development'
    SMS_PROVIDER = 'log'
    DATABASE_URL = 'postgresql+psycopg://learning:learning@127.0.0.1:5433/learning_ecosystem'
    MINIO_ENDPOINT = '127.0.0.1:9000'
    MINIO_ROOT_USER = 'minioadmin'
    MINIO_ROOT_PASSWORD = 'minioadmin'
    PYTHONDONTWRITEBYTECODE = '1'
}
$previousSettings = @{}
$server = $null

Push-Location $repo
try {
    foreach ($name in $localSettings.Keys) {
        $previousSettings[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, $localSettings[$name])
    }
    Invoke-DevCommand 'Starting PostgreSQL and Silo (Docker Desktop must be running)' docker @(
        'compose', '-f', 'docker-compose.yml', '-f', 'docker-compose.local.yml',
        'up', '-d', '--wait', '--wait-timeout', '60'
    )
    Wait-DevHttp 'http://127.0.0.1:9000/minio/health/live' 'Silo'

    Set-Location $backend
    if (-not (Test-Path -LiteralPath $python)) {
        Invoke-DevCommand 'Creating the backend virtual environment' python @('-m', 'venv', '.venv')
    }
    try {
        & $python -c 'import alembic.config; import app.main; import uvicorn' 2>$null
        $backendReady = $LASTEXITCODE -eq 0
    } catch { $backendReady = $false }
    if (-not $backendReady) {
        Invoke-DevCommand 'Installing backend dependencies' $python @('-m', 'pip', 'install', '-e', '.[dev]')
    }
    Invoke-DevCommand 'Applying database migrations' $python @('-m', 'alembic', 'upgrade', 'head')
    if (-not $SkipSeed) {
        Invoke-DevCommand 'Loading fictional development accounts' $python @('-m', 'app.dev_seed')
    }

    $logs = Join-Path ([IO.Path]::GetTempPath()) ('safar-dev-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $logs | Out-Null
    Write-Host "Backend logs are in $logs"
    $server = Start-Process -FilePath $python -WorkingDirectory $backend -PassThru -WindowStyle Hidden `
        -ArgumentList @('-m', 'uvicorn', 'app.main:app', '--reload', '--host', '127.0.0.1', '--port', "$ApiPort") `
        -RedirectStandardOutput (Join-Path $logs 'backend.out.log') `
        -RedirectStandardError (Join-Path $logs 'backend.err.log')
    Wait-DevHttp "$apiUrl/health" 'FastAPI' $server
    Write-Host "API $apiUrl/docs | Silo console http://127.0.0.1:9001"

    if ($BackendOnly) {
        Write-Host 'Press Ctrl+C to stop the API.'
        Wait-Process -Id $server.Id
        if ($server.ExitCode -ne 0) { throw "FastAPI exited (exit $($server.ExitCode))." }
    } else {
        Set-Location (Join-Path $repo 'app')
        Invoke-DevCommand "Starting Flutter at $webUrl" flutter @(
            'run', '-d', 'chrome', '--web-hostname=127.0.0.1', "--web-port=$WebPort",
            "--dart-define=API_BASE_URL=$apiUrl"
        )
    }
} finally {
    if ($server -and -not $server.HasExited) {
        & taskkill.exe /PID $server.Id /T /F | Out-Null
    }
    foreach ($name in $previousSettings.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previousSettings[$name])
    }
    Pop-Location
}
