param(
    [Parameter(Mandatory = $true)]
    [string]$KeyPath,

    [string]$User = "ubuntu",
    [string]$BeHost = "13.236.195.44",
    [string]$RemoteDir = "~/datsan-be"
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$EnvFile = Join-Path $PSScriptRoot ".env.be"
$TmpDir = Join-Path $PSScriptRoot ".tmp-deploy"
$ImagesTar = Join-Path $TmpDir "datsan-be-images.tar"
$ImagesTgz = Join-Path $TmpDir "datsan-be-images.tar.gz"
$CfgArchive = Join-Path $TmpDir "datsan-be-cfg.tar.gz"

function Assert-LastExit([string]$Step) {
    if ($LASTEXITCODE -ne 0) {
        throw "Buoc '$Step' that bai (exit code=$LASTEXITCODE)."
    }
}

if (-not (Test-Path $KeyPath)) {
    throw "Khong tim thay file key: $KeyPath"
}
if (-not (Test-Path $EnvFile)) {
    throw "Chua co file $EnvFile. Hay sao chep .env.be.example thanh .env.be va dien thong tin cau hinh truoc khi deploy."
}

New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null

try {
    Write-Host "==> [1/4] Build multi-stage Docker images (backend + ai-service) tren may local..." -ForegroundColor Cyan
    docker build -t datsan-backend:pilot -f (Join-Path $RepoRoot "demo\Dockerfile") (Join-Path $RepoRoot "demo")
    Assert-LastExit "docker build datsan-backend:pilot"

    docker build -t datsan-ai:pilot -f (Join-Path $RepoRoot "ai-service\Dockerfile") (Join-Path $RepoRoot "ai-service")
    Assert-LastExit "docker build datsan-ai:pilot"

    Write-Host "==> [2/4] Dong goi va nen image runtime..." -ForegroundColor Cyan
    if (Test-Path $ImagesTar) { Remove-Item $ImagesTar -Force }
    if (Test-Path $ImagesTgz) { Remove-Item $ImagesTgz -Force }
    if (Test-Path $CfgArchive) { Remove-Item $CfgArchive -Force }

    docker save -o $ImagesTar datsan-backend:pilot datsan-ai:pilot
    Assert-LastExit "docker save"

    Push-Location $TmpDir
    try {
        tar -czf $ImagesTgz (Split-Path -Leaf $ImagesTar)
        Assert-LastExit "tar compress images"
    } finally {
        Pop-Location
    }
    Remove-Item $ImagesTar -Force -ErrorAction SilentlyContinue

    Push-Location $RepoRoot
    try {
        tar -czf $CfgArchive deploy/docker-compose.be.yml deploy/.env.be
        Assert-LastExit "tar config"
    } finally {
        Pop-Location
    }

    Write-Host "==> [3/4] Tai config & runtime images len EC2 BE ($User@$BeHost)..." -ForegroundColor Cyan
    $sshOpts = @("-i", $KeyPath, "-o", "StrictHostKeyChecking=accept-new")
    ssh @sshOpts "$User@$BeHost" "mkdir -p $RemoteDir/deploy/backups"
    Assert-LastExit "ssh mkdir"

    scp @sshOpts $CfgArchive $ImagesTgz "${User}@${BeHost}:$RemoteDir/"
    Assert-LastExit "scp bundle"

    $remoteCmd = @"
set -e
cd $RemoteDir
tar -xzf datsan-be-cfg.tar.gz
rm -f datsan-be-cfg.tar.gz
if ! command -v docker >/dev/null 2>&1; then
  echo '==> Cai dat Docker Engine...'
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker $User || true
fi
echo '==> Don cache build cu tren EC2 BE...'
sudo docker builder prune -af || true
sudo docker image prune -f || true
echo '==> Nap runtime images...'
tar -xzf datsan-be-images.tar.gz
rm -f datsan-be-images.tar.gz
sudo docker load -i datsan-be-images.tar
rm -f datsan-be-images.tar
echo '==> Khoi dong SQL Server + Qdrant + Java BE + AI Service...'
sudo docker compose --env-file deploy/.env.be -f deploy/docker-compose.be.yml up -d --no-build
sudo docker compose --env-file deploy/.env.be -f deploy/docker-compose.be.yml ps
df -h /
"@

    Write-Host "==> [4/4] Nap image & khoi dong stack tren EC2 BE..." -ForegroundColor Cyan
    ssh @sshOpts "$User@$BeHost" ($remoteCmd -replace "`r`n", "`n")
    Assert-LastExit "remote docker compose up"

    Write-Host "==> Hoan tat deploy EC2 BE ($BeHost)!" -ForegroundColor Green
} finally {
    Remove-Item $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
