param(
    [Parameter(Mandatory = $true)]
    [string]$KeyPath,

    [string]$User = "ubuntu",
    [string]$FeHost = "32.237.76.176",
    [string]$BeHost = "13.236.195.44",
    [string]$RemoteDir = "~/datsan-fe",
    [switch]$MultiStageInDocker
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent $PSScriptRoot
$FeRoot = Join-Path $RepoRoot "app_dat_san_master"
$TmpDir = Join-Path $PSScriptRoot ".tmp-deploy-fe"
$ImagesTar = Join-Path $TmpDir "datsan-fe-image.tar"
$ImagesTgz = Join-Path $TmpDir "datsan-fe-image.tar.gz"
$CfgArchive = Join-Path $TmpDir "datsan-fe-cfg.tar.gz"

function Assert-LastExit([string]$Step) {
    if ($LASTEXITCODE -ne 0) {
        throw "Buoc '$Step' that bai (exit code=$LASTEXITCODE)."
    }
}

if (-not (Test-Path $KeyPath)) {
    throw "Khong tim thay file key: $KeyPath"
}

New-Item -ItemType Directory -Path $TmpDir -Force | Out-Null

try {
    Write-Host "==> [1/4] Build Flutter Web release & dong goi Nginx image (~50MB)..." -ForegroundColor Cyan
    if ($MultiStageInDocker) {
        docker build -t datsan-frontend:pilot -f (Join-Path $FeRoot "Dockerfile") $FeRoot
        Assert-LastExit "docker build multi-stage datsan-frontend:pilot"
    } else {
        Push-Location $FeRoot
        try {
            flutter build web --release --dart-define=API_HOST=same-origin --dart-define=AI_HOST=same-origin --dart-define=GOOGLE_MAPS_API_KEY=
            Assert-LastExit "flutter build web"
        } finally {
            Pop-Location
        }
        docker build -t datsan-frontend:pilot -f (Join-Path $FeRoot "Dockerfile.web") $FeRoot
        Assert-LastExit "docker build datsan-frontend:pilot"
    }

    Write-Host "==> [2/4] Nen runtime image..." -ForegroundColor Cyan
    docker save -o $ImagesTar datsan-frontend:pilot
    Assert-LastExit "docker save frontend"

    Push-Location $TmpDir
    try {
        tar -czf $ImagesTgz (Split-Path -Leaf $ImagesTar)
        Assert-LastExit "tar compress frontend image"
    } finally {
        Pop-Location
    }
    Remove-Item $ImagesTar -Force -ErrorAction SilentlyContinue

    Push-Location $RepoRoot
    try {
        tar -czf $CfgArchive deploy/docker-compose.fe.yml deploy/Caddyfile.example
        Assert-LastExit "tar fe config"
    } finally {
        Pop-Location
    }

    Write-Host "==> [3/4] Tai image len EC2 FE ($User@$FeHost)..." -ForegroundColor Cyan
    $sshOpts = @("-i", $KeyPath, "-o", "StrictHostKeyChecking=accept-new")
    ssh @sshOpts "$User@$FeHost" "mkdir -p $RemoteDir"
    Assert-LastExit "ssh mkdir fe"

    scp @sshOpts $CfgArchive $ImagesTgz "${User}@${FeHost}:$RemoteDir/"
    Assert-LastExit "scp fe bundle"

    $remoteCmd = @"
set -e
cd $RemoteDir
tar -xzf datsan-fe-cfg.tar.gz
rm -f datsan-fe-cfg.tar.gz
if ! command -v docker >/dev/null 2>&1; then
  echo '==> Cai dat Docker Engine...'
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker $User || true
fi
echo '==> Don cache build cu tren EC2 FE...'
sudo docker builder prune -af || true
sudo docker image prune -af || true
echo '==> Nap Nginx + Flutter Web image...'
tar -xzf datsan-fe-image.tar.gz
rm -f datsan-fe-image.tar.gz
sudo docker load -i datsan-fe-image.tar
rm -f datsan-fe-image.tar
sudo BE_HOST=$BeHost docker compose -f deploy/docker-compose.fe.yml up -d --no-build
sudo docker compose -f deploy/docker-compose.fe.yml ps
df -h /
"@

    Write-Host "==> [4/4] Khoi dong FE tren EC2 ($FeHost)..." -ForegroundColor Cyan
    ssh @sshOpts "$User@$FeHost" ($remoteCmd -replace "`r`n", "`n")
    Assert-LastExit "remote fe docker compose up"

    Write-Host "==> Hoan tat deploy EC2 FE: http://$FeHost/" -ForegroundColor Green
} finally {
    Remove-Item $TmpDir -Recurse -Force -ErrorAction SilentlyContinue
}
