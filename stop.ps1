param([switch]$ApiOnly)
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$local=Join-Path $PSScriptRoot '.local'
if (Test-Path "$local\api.pid") {
    $launcher=[int](Get-Content "$local\api.pid")
    $java=Get-CimInstance Win32_Process -Filter "Name='java.exe' AND (ProcessId=$launcher OR ParentProcessId=$launcher)" |
        Where-Object { $_.CommandLine -like '*target/mall-1.0.0.jar*' -and $_.CommandLine -like '*no-unix-sockets*' }
    foreach($process in ($java | Sort-Object { $_.ProcessId -eq $launcher })) {
        if(Get-Process -Id $process.ProcessId -ErrorAction SilentlyContinue) { Stop-Process -Id $process.ProcessId }
    }
}
if ($ApiOnly) { return }
if (Test-Path "$local\db.pid") {
    $dbId=[int](Get-Content "$local\db.pid")
    $db=Get-CimInstance Win32_Process -Filter "Name='mysqld.exe' AND ProcessId=$dbId"
    if ($db -and $db.CommandLine.Contains("$local\data")) {
        $mysql=Join-Path (Split-Path $db.ExecutablePath) 'mysqladmin.exe'
        $previous=$env:MYSQL_PWD
        try {
            $env:MYSQL_PWD=(Get-Content "$local\db.key" -Raw).Trim()
            & $mysql --no-defaults --host=127.0.0.1 --port=23176 --user=root shutdown
            if ($LASTEXITCODE) { throw 'MySQL shutdown failed' }
        } finally { $env:MYSQL_PWD=$previous }
    }
}
if (Test-Path "$local\cache.pid") {
    $cacheId=[int](Get-Content "$local\cache.pid")
    $cache=Get-CimInstance Win32_Process -Filter "Name='redis-server.exe' AND ProcessId=$cacheId"
    if ($cache -and $cache.CommandLine -like '*redis.conf*') {
        $secret=(Get-Content "$local\redis.key" -Raw).Trim()
        @("AUTH $secret","SHUTDOWN SAVE") | redis-cli.exe -h 127.0.0.1 -p 16389
    }
}
