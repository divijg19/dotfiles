$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot '../../install.ps1'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile(
    (Resolve-Path $installer).Path, [ref]$tokens, [ref]$errors)
if ($errors.Count) {
    $diagnostics = foreach ($errorItem in $errors) {
        '{0}:{1}:{2}: {3}' -f $errorItem.Extent.File, $errorItem.Extent.StartLineNumber,
            $errorItem.Extent.StartColumnNumber, $errorItem.Message
    }
    throw ($diagnostics -join "`n")
}

# Load definitions without running the interactive entry point.
foreach ($node in $ast.EndBlock.Statements) {
    if ($node -is [System.Management.Automation.Language.FunctionDefinitionAst]) {
        . ([scriptblock]::Create($node.Extent.Text))
    }
}

function Assert-Fails {
    param([scriptblock]$Operation, [string]$Message)
    try { & $Operation | Out-Null }
    catch {
        if ($_.Exception.Message -like $Message) { return }
        throw
    }
    throw "Expected failure matching '$Message'."
}

# Serve HEAD responses over loopback without requiring Windows HTTP URL ACLs.
$server = Start-Job -ScriptBlock {
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $listener.Start()
    try {
        $listener.LocalEndpoint.Port
        while ($true) {
            $client = $listener.AcceptTcpClient()
            try {
                $stream = $client.GetStream()
                $stream.ReadTimeout = 3000
                $reader = [IO.StreamReader]::new($stream)
                $request = $reader.ReadLine()
                while ($line = $reader.ReadLine()) {}
                $status = '404 Not Found'
                $headers = ''
                switch -Regex ($request) {
                    '^HEAD /owner/Pulse/releases/latest ' {
                        $status = '302 Found'
                        $headers = "Location: /owner/Pulse/releases/tag/v1`r`n"
                    }
                    '^HEAD /owner/Pulse/releases/download/v1/pulse-v1-windows-amd64\.exe ' {
                        $status = '302 Found'
                        $headers = "Location: /asset`r`n"
                    }
                    '^HEAD /asset ' { $status = '200 OK' }
                    '^HEAD /owner/Denied/' { $status = '503 Service Unavailable' }
                    '^HEAD /owner/Slow/' { Start-Sleep -Seconds 3 }
                }
                $response = [Text.Encoding]::ASCII.GetBytes(
                    "HTTP/1.1 $status`r`n${headers}Content-Length: 0`r`nConnection: close`r`n`r`n")
                $stream.Write($response, 0, $response.Length)
            }
            catch [IO.IOException] {}
            finally { $client.Dispose() }
        }
    }
    finally { $listener.Stop() }
}
try {
    $deadline = [Diagnostics.Stopwatch]::StartNew()
    do {
        $port = Receive-Job $server
        if ($port) { break }
        if ($server.State -in 'Failed', 'Stopped', 'Completed' -or $deadline.Elapsed.TotalSeconds -gt 15) {
            throw "Loopback HTTP fixture did not start."
        }
        Start-Sleep -Milliseconds 50
    } while ($true)
    $RELEASE_BASE_URL = "http://127.0.0.1:$port"
    if ((Resolve-LatestRelease owner/Pulse Pulse) -ne 'v1') { throw 'Tag redirect failed.' }
    $asset = Resolve-ReleaseAsset owner/Pulse Pulse v1 amd64
    if ($asset.AssetName -ne 'pulse-v1-windows-amd64.exe') { throw 'Asset redirect failed.' }
    Assert-Fails { Resolve-LatestRelease owner/Missing Missing } 'No published GitHub release*'
    Assert-Fails { Resolve-ReleaseAsset owner/Missing Missing v1 amd64 } 'No compatible Windows asset*'
    Assert-Fails { Resolve-ReleaseAsset owner/Denied Denied v1 amd64 } '*HTTP 503*'
    $timer = [Diagnostics.Stopwatch]::StartNew()
    Assert-Fails { Resolve-ReleaseAsset owner/Slow Slow v1 amd64 -budgetMs 500 } 'Could not verify Windows release assets*'
    if ($timer.Elapsed.TotalSeconds -ge 3) { throw 'Asset lookup exceeded its timeout budget.' }
}
finally {
    Remove-Job $server -Force
}

$temp = Join-Path ([IO.Path]::GetTempPath()) "dotfiles-check-$([guid]::NewGuid())"
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    $destination = Join-Path $temp 'Pulse.exe'
    $zipSource = Join-Path $temp 'zip-source'
    New-Item -ItemType Directory -Path $zipSource | Out-Null
    Set-Content -LiteralPath (Join-Path $zipSource 'pulse.exe') -Value 'archive payload'
    $zip = Join-Path $temp 'fixture.zip'
    Compress-Archive -LiteralPath $zipSource -DestinationPath $zip

    $GITHUB_OWNER = 'divijg19'
    $REPOSITORY_INDEX_URL = 'https://example.invalid/repositories.json'
    function Invoke-WebRequest {
        param($Uri, $OutFile, [switch]$UseBasicParsing, $TimeoutSec)
        switch ($Uri) {
            $REPOSITORY_INDEX_URL {
                [pscustomobject]@{ Content = '[{"name":"Pulse","archived":false,"fork":true}]' }
            }
            'https://example.invalid/direct' { Set-Content -LiteralPath $OutFile -Value 'direct payload' }
            'https://example.invalid/zip' { Copy-Item -LiteralPath $zip -Destination $OutFile }
            default { throw "Simulated download failure: $Uri" }
        }
    }

    $projects = @(Get-PublicRepositories)
    if ($projects.Count -ne 1 -or $projects[0].Label -ne 'Pulse [fork]') { throw 'Index parsing failed.' }
    Install-DirectBinary 'https://example.invalid/direct' Pulse $temp
    if ((Get-Content -LiteralPath $destination) -ne 'direct payload') { throw 'Direct install failed.' }
    Install-ArchiveAsset 'https://example.invalid/zip' Pulse $temp
    if ((Get-Content -LiteralPath $destination) -ne 'archive payload') { throw 'ZIP replacement failed.' }

    $failed = $false
    try { Install-DirectBinary 'https://example.invalid/fail' Pulse $temp }
    catch { $failed = $_.Exception.Message -like '*Simulated download failure*' }
    if (-not $failed -or (Get-Content -LiteralPath $destination) -ne 'archive payload') {
        throw 'Failed download did not preserve the installed executable.'
    }
    if ($env:OS -eq 'Windows_NT') {
        $replacement = Join-Path $temp 'replacement.exe'
        Set-Content -LiteralPath $replacement -Value 'replacement payload'
        $locked = [IO.File]::Open($destination, 'Open', 'Read', 'Read')
        try {
            $replaceFailed = $false
            try { Publish-Binary $replacement $destination }
            catch {
                if ($_.Exception.GetBaseException() -isnot [IO.IOException]) { throw }
                $replaceFailed = $true
            }
            if (-not $replaceFailed) { throw 'Expected a sharing violation replacing the locked executable.' }
        }
        finally { $locked.Dispose() }
        if ((Get-Content -LiteralPath $destination) -ne 'archive payload' -or
            (Get-ChildItem -LiteralPath $temp -Force -Filter '.dotfiles-*.tmp')) {
            throw 'Failed replacement did not preserve the executable or clean up staging.'
        }
    }

    function Read-Host {
        param($Prompt)
        if ($Prompt -like '*module path*') { 'example.invalid/pulse@v1' } else { '' }
    }
    function go {
        $global:LASTEXITCODE = 0
        'No fresh executable produced'
    }
    $result = @(Invoke-FallbackGoInstall Pulse $temp)
    if ($result.Count -ne 1 -or $result[0].Status -ne 'Failed' -or
        (Get-Content -LiteralPath $destination) -ne 'archive payload') {
        throw 'Stale Go output incorrectly counted as installed.'
    }
    function git {
        New-Item -ItemType Directory -Path $args[-1] | Out-Null
        Set-Content -LiteralPath (Join-Path $args[-1] 'go.mod') -Value 'module example.invalid/library'
        $global:LASTEXITCODE = 0
    }
    function go {
        if ($args[0] -ne 'list') { throw 'Library validation failed to stop go build.' }
        $global:LASTEXITCODE = 0
        'library'
    }
    $result = @(Invoke-FallbackGoBuild Pulse 'https://example.invalid/library.git' $temp)
    if ($result.Count -ne 1 -or $result[0].Status -ne 'Failed' -or
        $result[0].Message -notlike '*must resolve to one main package*' -or
        (Get-Content -LiteralPath $destination) -ne 'archive payload') {
        throw 'A non-main Go target was not rejected before replacement.'
    }

    # Drive the actual entry point, replacing only external operations and prompts.
    $replacements = @{
        'Get-PublicRepositories' = 'function Get-PublicRepositories { foreach ($name in "Pulse", "Sage") { [pscustomobject]@{ Name = $name; Repository = "divijg19/$name"; Label = $name } } }'
        'Resolve-LatestRelease' = 'function Resolve-LatestRelease { throw "Simulated release failure" }'
        'Invoke-Fallback' = 'function Invoke-Fallback { param($proj, $repoUrl, $targetDir) if ($proj -eq "Pulse" -and $env:DOTFILES_CHECK_FAIL -eq "1") { throw "Simulated fallback failure" }; [pscustomobject]@{ Status = "Skipped"; Message = "Fixture skip" } }'
    }
    $body = Get-Content -LiteralPath $installer -Raw -Encoding UTF8
    foreach ($node in ($ast.EndBlock.Statements | Sort-Object { $_.Extent.StartOffset } -Descending)) {
        if ($node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and
            $replacements.ContainsKey($node.Name)) {
            $body = $body.Remove($node.Extent.StartOffset, $node.Extent.Text.Length).Insert(
                $node.Extent.StartOffset, $replacements[$node.Name])
        }
    }
    $entry = Join-Path $temp 'entry.ps1'
    $prefix = 'function Read-Host { param($Prompt) if ($Prompt -like "Install *") { "y" } else { $PSScriptRoot } }'
    Set-Content -LiteralPath $entry -Value ($prefix + "`n" + $body) -Encoding UTF8
    $engine = (Get-Process -Id $PID).Path
    foreach ($expected in 0, 1) {
        $env:DOTFILES_CHECK_FAIL = [string]$expected
        $output = & $engine -NoProfile -NonInteractive -File $entry | Out-String
        if ($LASTEXITCODE -ne $expected -or $output -notmatch 'Installation Summary' -or
            $output -notmatch '(?m)^Skipped:\s*\r?\n(?:  .*\r?\n)*?  Sage\r?$') {
            throw "Unexpected installer result for exit $expected`n$output"
        }
    }
    "PowerShell $($PSVersionTable.PSVersion) smoke checks passed."
}
finally {
    Remove-Item Env:\DOTFILES_CHECK_FAIL -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $temp -Recurse -Force
}

# The last child intentionally exits 1; do not propagate it from a passing suite.
exit 0
