$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
node tests.mjs
if ($LASTEXITCODE) { throw 'Integration tests failed' }
