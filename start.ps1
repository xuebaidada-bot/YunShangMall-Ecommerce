param([switch]$Offline, [switch]$Rebuild)
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
if ($Rebuild -and (Test-Path '.local/api.pid')) { & .\stop.ps1 -ApiOnly }
New-Item -ItemType Directory -Force .local | Out-Null
$env:npm_config_cache="$PSScriptRoot\.local\npm"
if ($Offline) { $env:npm_config_offline='true' }
function Invoke-MallBuild([string]$Folder,[string]$Task,[string]$Output) {
    if (!$Rebuild -and (Test-Path $Output)) { return }
    if (!(Test-Path "$Folder\node_modules")) {
        npm ci --prefix $Folder --no-fund --no-audit
        if ($LASTEXITCODE) { throw "$Folder install failed" }
    }
    npm run --prefix $Folder $Task
    if ($LASTEXITCODE) { throw "$Folder $Task failed" }
}
Invoke-MallBuild mobile build:h5 mobile/dist/build/h5/index.html
Invoke-MallBuild mobile build:mp-weixin mobile/dist/build/mp-weixin/app.json
Invoke-MallBuild admin build admin/dist/index.html
if ($Rebuild -or !(Test-Path 'server/target/mall-1.0.0.jar')) {
    $flags=@("-Dmaven.repo.local=$env:USERPROFILE\.m2\repository")
    if ($Offline) { $flags+='-o' }
    mvn @flags -f server/pom.xml package
    if ($LASTEXITCODE) { throw 'Maven build failed' }
}
. .\services.ps1
$env:PORT='8088'
$env:BIND_ADDRESS='127.0.0.1'
if (!(Test-MallPort 8088)) {
    $api=Start-MallProcess api (Get-Command java.exe).Source '-Djdk.net.unixdomain.tmpdir=../.local/no-unix-sockets -Dfile.encoding=UTF-8 -jar target/mall-1.0.0.jar' "$PSScriptRoot\server"
    Wait-MallPort 8088 $api
}
for ($n=0; $n -lt 20; $n++) {
    try {
        Invoke-RestMethod 'http://127.0.0.1:8088/api/categories' -TimeoutSec 3 | Out-Null
        break
    } catch {
        if ($n -eq 19) { throw }
        Start-Sleep -Milliseconds 300
    }
}
Write-Output "H5 http://127.0.0.1:8088/    Admin http://127.0.0.1:8088/admin/"
