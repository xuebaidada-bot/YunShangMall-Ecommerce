$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$local = Join-Path $PSScriptRoot '.local'
New-Item -Force -ItemType Directory $local | Out-Null
function Test-MallPort([int]$Port) {
    $client = [Net.Sockets.TcpClient]::new()
    try { $client.Connect('127.0.0.1', $Port); return $true } catch { return $false }
    finally { $client.Dispose() }
}
function Wait-MallPort([int]$Port, [Diagnostics.Process]$Process) {
    for ($i=0; $i -lt 120; $i++) {
        if ($Process.HasExited) { throw "Service on port $Port stopped. See .local logs." }
        if (Test-MallPort $Port) { return }
        Start-Sleep -Milliseconds 500
    }
    throw "Timeout waiting for $Port"
}
function Start-MallProcess($Name, $Exe, $Arguments, $Directory) {
    $proc = Start-Process -FilePath $Exe -ArgumentList $Arguments -WorkingDirectory $Directory -PassThru -WindowStyle Hidden -RedirectStandardOutput "$local\$Name.log" -RedirectStandardError "$local\$Name.err"
    $proc.Id | Set-Content "$local\$Name.pid"
    return $proc
}
function Get-MallSecret($Name) {
    $file = Join-Path $local "$Name.key"
    if (!(Test-Path $file)) { [guid]::NewGuid().ToString('N') | Set-Content $file -Encoding ascii }
    return (Get-Content $file -Raw).Trim()
}
$env:DB_PASSWORD = Get-MallSecret 'db'
$env:REDIS_PASSWORD = Get-MallSecret 'redis'
$env:DB_HOST = $env:REDIS_HOST = '127.0.0.1'
$env:DB_PORT = '23176'
$env:REDIS_PORT = '16389'
$env:DB_NAME = 'yunshang'
$env:DB_USER = 'root'
if (!(Test-MallPort 23176)) {
    $mysql = $env:MYSQL_BIN
    if (!$mysql) { $mysql = 'C:\Program Files\MySQL\MySQL Server 8.4\bin' }
    $exe = Join-Path $mysql 'mysqld.exe'
    if (!(Test-Path "$local\data\mysql")) {
        & $exe --no-defaults --initialize-insecure "--datadir=$local\data" --console
        if ($LASTEXITCODE) { throw 'MySQL initialization failed' }
    }
    @("ALTER USER 'root'@'localhost' IDENTIFIED BY '$env:DB_PASSWORD';", "CREATE DATABASE IF NOT EXISTS yunshang CHARACTER SET utf8mb4;") | Set-Content "$local\init.sql" -Encoding ascii
    $options = '--no-defaults --console --mysqlx=OFF --bind-address=127.0.0.1 --port=23176 --datadir="{0}\data" --init-file="{0}\init.sql" --pid-file="{0}\mysql.pid"' -f $local
    $db = Start-MallProcess db $exe $options $local
    Wait-MallPort 23176 $db
}
if (!(Test-MallPort 16389)) {
    $redis = (Get-Command redis-server.exe).Source
    @("bind 127.0.0.1","port 16389","requirepass $env:REDIS_PASSWORD","dbfilename mall.rdb","logfile redis.log") | Set-Content "$local\redis.conf" -Encoding ascii
    $cache = Start-MallProcess cache $redis 'redis.conf' $local
    Wait-MallPort 16389 $cache
}
