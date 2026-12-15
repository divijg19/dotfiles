<#
.SYNOPSIS
    Dotfiles binary installer (Windows / PowerShell 5.1+)
.DESCRIPTION
    Discovers public projects from GitHub, prompts for interactive
    project selection and installation directory, resolves latest GitHub release assets
    without the GitHub API, installs direct binary or archive assets, offers fallback
    methods, accounts for every project as Installed/Skipped/Failed, and reports a
    final summary with a meaningful exit status.
#>

$ErrorActionPreference = "Stop"

# 1. Installer Constants
$GITHUB_OWNER = "divijg19"
$RELEASE_BASE_URL = "https://github.com"
$REPOSITORY_INDEX_URL = "https://raw.githubusercontent.com/$GITHUB_OWNER/dotfiles/repository-index/repositories.json"
$DEFAULT_INSTALL_DIR = Join-Path $HOME ".local\bin"

# 2. Architecture Detection
# PROCESSOR_ARCHITEW6432 reveals the native OS architecture when a 32-bit
# PowerShell process runs on 64-bit Windows (PROCESSOR_ARCHITECTURE=x86).
$processArch = $env:PROCESSOR_ARCHITECTURE
$nativeArch = $env:PROCESSOR_ARCHITEW6432

$ARCH = switch ($nativeArch) {
    "AMD64" { "amd64"; break }
    "ARM64" { "arm64"; break }
    default {
        switch ($processArch) {
            "AMD64" { "amd64"; break }
            "ARM64" { "arm64"; break }
            "x86"   { "386"; break }
            "ARM"   { "arm"; break }
            default {
                throw "Unsupported architecture: $processArch"
            }
        }
    }
}

# Public repository discovery; release resolution uses GitHub web redirects.
function Get-PublicRepositories {
    $seen = @{}
    try {
        $content = (Invoke-WebRequest -Uri $REPOSITORY_INDEX_URL -UseBasicParsing -TimeoutSec 30).Content
        if ($content -notmatch '^\s*\[') {
            throw "Expected a JSON repository list."
        }
        $repositories = ConvertFrom-Json -InputObject $content
    }
    catch {
        throw "Could not load the public repository index at ${REPOSITORY_INDEX_URL}: $($_.Exception.Message)"
    }
    foreach ($repo in $repositories) {
        $name = $repo.name
        if ($name -isnot [string] -or $name -notmatch '\A[a-zA-Z0-9_.-]+\z' -or
            $name -in '.', '..' -or $repo.archived -isnot [bool] -or $repo.fork -isnot [bool]) {
            throw "Invalid repository index entry."
        }
        if ($seen.ContainsKey($name)) { continue }
        $seen[$name] = $true
        $label = $name
        if ($repo.archived) { $label += " [archived]" }
        if ($repo.fork) { $label += " [fork]" }
        [pscustomobject]@{ Name = $name; Repository = "$GITHUB_OWNER/$name"; Label = $label }
    }
}

# 5. API-free Release Resolver
function Get-ReleaseHeaders {
    param([string]$url, [bool]$followRedirects, [int]$timeoutMs)

    $request = [Net.HttpWebRequest]::Create($url)
    $request.Method = "HEAD"
    $request.AllowAutoRedirect = $followRedirects
    $request.Timeout = $timeoutMs
    if ($request.RequestUri.IsLoopback) { $request.Proxy = $null }
    $response = $null
    try {
        try {
            $response = $request.GetResponse()
        }
        catch {
            $cause = $_.Exception.GetBaseException()
            if ($cause -isnot [Net.WebException] -or $null -eq $cause.Response) { throw }
            $response = $cause.Response
        }
        [pscustomobject]@{
            Status = [int]$response.StatusCode
            Location = $response.Headers["Location"]
        }
    }
    finally {
        if ($null -ne $response) { $response.Dispose() }
    }
}

function Resolve-LatestRelease {
    param(
        [string]$repository,
        [string]$proj
    )
    try {
        $response = Get-ReleaseHeaders "$RELEASE_BASE_URL/$repository/releases/latest" $false 10000
    }
    catch {
        throw "Could not resolve latest release for ${proj}: $($_.Exception.Message)"
    }
    if ($response.Status -eq 404) { throw "No published GitHub release for $proj." }
    if ($response.Status -in 301, 302, 303, 307, 308) {
        if ($response.Location -match '/releases/tag/([^/?#]+)$') { return $Matches[1] }
        throw "Could not resolve latest release tag from redirect location for $proj."
    }
    throw "Unexpected response resolving latest release for ${proj}: HTTP $($response.Status)"
}

function Get-ReleaseAssetCandidates {
    param(
        [string]$proj,
        [string]$tag,
        [string]$arch
    )
    $projLower = $proj.ToLower()
    $osVariants = @("windows", "win")

    $archVariants = @($arch)
    if ($arch -eq "amd64") {
        $archVariants = @("amd64", "x86_64")
    } elseif ($arch -eq "arm64") {
        $archVariants = @("arm64", "aarch64")
    }

    $candidates = @()
    foreach ($osV in $osVariants) {
        foreach ($archV in $archVariants) {
            $candidates += "$projLower-$tag-$osV-$archV"
            $candidates += "$projLower-$tag-$osV-$archV.exe"
            $candidates += "${projLower}_${tag}_${osV}_${archV}.exe"
            $candidates += "$projLower-$tag-$osV-$archV.zip"
            $candidates += "${projLower}_${tag}_${osV}_${archV}.zip"
        }
    }
    return $candidates
}

function Resolve-ReleaseAsset {
    param(
        [string]$repository,
        [string]$proj,
        [string]$tag,
        [string]$arch,
        [int]$budgetMs = 20000
    )
    $candidates = Get-ReleaseAssetCandidates -proj $proj -tag $tag -arch $arch
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $probeIssue = $null
    foreach ($candidate in $candidates) {
        $remaining = $budgetMs - $timer.ElapsedMilliseconds
        if ($remaining -le 0) {
            $probeIssue = "time limit exceeded"
            break
        }
        $candidateUrl = "$RELEASE_BASE_URL/$repository/releases/download/$tag/$candidate"
        try {
            $response = Get-ReleaseHeaders $candidateUrl $true ([Math]::Min(4000, $remaining))
            if ($response.Status -eq 200) {
                $kind = if ($candidate -match '\.zip$') { "Archive" } else { "Direct" }
                return [pscustomobject]@{
                    Tag       = $tag
                    AssetName = $candidate
                    AssetUrl  = $candidateUrl
                    Kind      = $kind
                }
            }
            if ($response.Status -notin 404, 410) { $probeIssue = "HTTP $($response.Status)" }
        }
        catch {
            $probeIssue = $_.Exception.GetBaseException().Message
        }
    }
    if ($probeIssue) { throw "Could not verify Windows release assets for ${proj}: $probeIssue" }
    throw "No compatible Windows asset found for $proj."
}

# 6. Binary Installation
# Repository names are not always valid CLI invocation names. Pulse ships the
# lowercase `pulse` executable, so install it under that name.
function Get-BinaryName {
    param([string]$Project)
    switch ($Project) {
        "Pulse" { "pulse" }
        default { $Project }
    }
}
function Publish-Binary {
    param([string]$source, [string]$destination)

    $item = Get-Item -LiteralPath $source -ErrorAction SilentlyContinue
    if (-not $item -or $item.PSIsContainer -or $item.Length -eq 0) {
        throw "Expected a non-empty executable at '$source'."
    }
    $destination = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($destination)
    $pending = Join-Path (Split-Path -Parent $destination) ".dotfiles-$([guid]::NewGuid()).tmp"
    try {
        [IO.File]::Copy($item.FullName, $pending)
        if ([IO.File]::Exists($destination)) {
            [IO.File]::Replace($pending, $destination, [System.Management.Automation.Language.NullString]::Value)
        } else {
            [IO.File]::Move($pending, $destination)
        }
    }
    finally {
        Remove-Item -LiteralPath $pending -Force -ErrorAction SilentlyContinue
    }
}

function Install-DirectBinary {
    param(
        [string]$assetUrl,
        [string]$proj,
        [string]$targetDir
    )
    $tempFile = [System.IO.Path]::GetTempFileName()
    try {
        Invoke-WebRequest -Uri $assetUrl -OutFile $tempFile -UseBasicParsing
        if (-not (Test-Path $tempFile) -or (Get-Item $tempFile).Length -eq 0) {
            throw "Downloaded binary for $proj is empty or missing."
        }
        $destPath = Join-Path $targetDir "$(Get-BinaryName $proj).exe"
        Publish-Binary -source $tempFile -destination $destPath
        Write-Host "Successfully installed $proj to $destPath" -ForegroundColor Green
    }
    finally {
        if (Test-Path $tempFile) {
            Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue
        }
    }
}

function Install-ArchiveAsset {
    param(
        [string]$assetUrl,
        [string]$proj,
        [string]$targetDir
    )
    $tempZip = Join-Path ([System.IO.Path]::GetTempPath()) "$([System.Guid]::NewGuid().ToString()).zip"
    $tempExtractDir = Join-Path ([System.IO.Path]::GetTempPath()) ([System.Guid]::NewGuid().ToString())
    try {
        Invoke-WebRequest -Uri $assetUrl -OutFile $tempZip -UseBasicParsing
        if (-not (Test-Path $tempZip) -or (Get-Item $tempZip).Length -eq 0) {
            throw "Downloaded archive for $proj is empty or missing."
        }
        New-Item -ItemType Directory -Force -Path $tempExtractDir | Out-Null
        Expand-Archive -Path $tempZip -DestinationPath $tempExtractDir -Force

        $exeName = "$(Get-BinaryName $proj).exe"
        $foundExe = Get-ChildItem -Path $tempExtractDir -Recurse -File | Where-Object { $_.Name -ieq $exeName } | Select-Object -First 1

        if (-not $foundExe) {
            throw "Archive for $proj did not contain an executable named '$exeName'."
        }

        $destPath = Join-Path $targetDir "$exeName"
        Publish-Binary -source $foundExe.FullName -destination $destPath
        Write-Host "Successfully installed $proj to $destPath" -ForegroundColor Green
    }
    finally {
        if (Test-Path $tempZip) {
            Remove-Item -Path $tempZip -Force -ErrorAction SilentlyContinue
        }
        if (Test-Path $tempExtractDir) {
            Remove-Item -Path $tempExtractDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Install-ReleaseAsset {
    param(
        [pscustomobject]$resolved,
        [string]$proj,
        [string]$targetDir
    )
    switch ($resolved.Kind) {
        "Direct"  { Install-DirectBinary -assetUrl $resolved.AssetUrl -proj $proj -targetDir $targetDir }
        "Archive" { Install-ArchiveAsset -assetUrl $resolved.AssetUrl -proj $proj -targetDir $targetDir }
        default   { throw "Unknown asset kind: $($resolved.Kind)" }
    }
}

# 7. Fallback Machinery
function Test-CommandExists {
    param([string]$name)
    return $null -ne (Get-Command $name -ErrorAction SilentlyContinue)
}

function Invoke-Fallback {
    param(
        [string]$proj,
        [string]$repoUrl,
        [string]$targetDir
    )

    Write-Host ""
    Write-Host "Could not fetch a pre-compiled binary for $proj."
    Write-Host "Choose a fallback method:"
    Write-Host "  1) go build (shallow-clone source and compile)"
    Write-Host "  2) go install (remote Go module proxy installation)"
    Write-Host "  3) Custom URL (provide a direct download link)"
    Write-Host "  4) Skip this project"

    $fallbackChoice = $null
    while ($null -eq $fallbackChoice) {
        $choiceInput = Read-Host "Enter choice [1-4] (default 1)"
        if ([string]::IsNullOrWhiteSpace($choiceInput)) {
            $choiceInput = "1"
        }
        if ($choiceInput -in @("1", "2", "3", "4")) {
            $fallbackChoice = $choiceInput
        } else {
            Write-Host "Invalid choice. Please enter 1-4."
        }
    }

    switch ($fallbackChoice) {
        "1" {
            return Invoke-FallbackGoBuild -proj $proj -repoUrl $repoUrl -targetDir $targetDir
        }
        "2" {
            return Invoke-FallbackGoInstall -proj $proj -targetDir $targetDir
        }
        "3" {
            return Invoke-FallbackCustomUrl -proj $proj -targetDir $targetDir
        }
        "4" {
            Write-Host "Skipping $proj."
            return [pscustomobject]@{
                Status  = "Skipped"
                Message = "User selected skip."
            }
        }
    }
}

function Invoke-FallbackGoBuild {
    param(
        [string]$proj,
        [string]$repoUrl,
        [string]$targetDir
    )

    if (-not (Test-CommandExists "go")) {
        Write-Host "Go is not available on this system."
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "Go is not available; cannot build $proj."
        }
    }

    $tempDir = Join-Path ([IO.Path]::GetTempPath()) "dotfiles-$([guid]::NewGuid())"
    $srcDir = Join-Path $tempDir "source"
    try {
        if (-not (Test-CommandExists "git")) { throw "Git is required to fetch source." }
        New-Item -ItemType Directory -Path $tempDir | Out-Null
        Write-Host "Cloning repository for $proj from $repoUrl..."
        & git clone --depth 1 -- $repoUrl $srcDir | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "Failed to clone repository for $proj." }
        if (-not (Test-Path -LiteralPath (Join-Path $srcDir "go.mod") -PathType Leaf)) {
            throw "Source for $proj has no go.mod."
        }

        $buildTarget = "."
        $cmdDir = Join-Path $srcDir "cmd"
        if (Test-Path $cmdDir) {
            $sub = Get-ChildItem -Path $cmdDir -Directory | Select-Object -First 1
            if ($sub) {
                $buildTarget = ".\cmd\$($sub.Name)"
            }
        }

        $targetInput = Read-Host "Enter build target [Default: $buildTarget]"
        if ($targetInput) {
            $buildTarget = $targetInput.Trim()
        }

        $dirInput = Read-Host "Override install path for $proj? [Default: $targetDir]"
        $projInstallDir = if ($dirInput) { $dirInput.Trim() } else { $targetDir }
        New-Item -ItemType Directory -Force -Path $projInstallDir | Out-Null

        $binaryName = Get-BinaryName $proj
        $outPath = Join-Path $projInstallDir "$binaryName.exe"
        $staged = Join-Path $tempDir "$binaryName.exe"
        Write-Host "Building $proj locally from $buildTarget..."

        Push-Location $srcDir
        try {
            if ($buildTarget.StartsWith("-")) { throw "Enter a Go package path, not a flag." }
            $packages = @(& go list -f '{{.Name}}' $buildTarget)
            if ($LASTEXITCODE -ne 0 -or $packages.Count -ne 1 -or $packages[0] -cne "main") {
                throw "Go target '$buildTarget' must resolve to one main package."
            }
            & go build -o $staged $buildTarget | Out-Host
            $buildRc = $LASTEXITCODE
        }
        finally {
            Pop-Location
        }

        if ($buildRc -eq 0) {
            Publish-Binary -source $staged -destination $outPath
            Write-Host "Successfully built and installed $proj to $outPath"
            return [pscustomobject]@{
                Status  = "Installed"
                Message = "Installed via go build."
            }
        }
        Write-Host "Failed to build $proj from $buildTarget."
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "Failed to build $proj from $buildTarget."
        }
    }
    catch {
        Write-Host "go build fallback failed: $($_.Exception.Message)"
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "go build failed: $($_.Exception.Message)"
        }
    }
    finally {
        if ($tempDir -and (Test-Path $tempDir)) {
            Remove-Item -Path $tempDir -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

function Invoke-FallbackGoInstall {
    param(
        [string]$proj,
        [string]$targetDir
    )

    if (-not (Test-CommandExists "go")) {
        Write-Host "Go is not available on this system."
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "Go is not available; cannot go install $proj."
        }
    }

    $modPath = Read-Host "Enter Go module path (e.g., github.com/$GITHUB_OWNER/$proj@latest)"
    if ([string]::IsNullOrWhiteSpace($modPath)) {
        Write-Host "Module path cannot be empty."
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "Module path cannot be empty."
        }
    }
    $modPath = $modPath.Trim()

    $oldGOBIN = $env:GOBIN
    $buildDir = Join-Path ([IO.Path]::GetTempPath()) "dotfiles-$([guid]::NewGuid())"
    $projInstallDir = $targetDir
    try {
        $dirInput = Read-Host "Override install path for $proj? [Default: $targetDir]"
        if ($dirInput) {
            $projInstallDir = $dirInput.Trim()
        }
        New-Item -ItemType Directory -Force -Path $projInstallDir | Out-Null

        New-Item -ItemType Directory -Path $buildDir | Out-Null
        $env:GOBIN = $buildDir
        Write-Host "Running go install for $modPath..."
        & go install $modPath | Out-Host
        $installRc = $LASTEXITCODE
        $destPath = Join-Path $projInstallDir "$(Get-BinaryName $proj).exe"
        if ($installRc -eq 0) {
            $executables = @(Get-ChildItem -LiteralPath $buildDir -File -Filter '*.exe')
            if ($executables.Count -ne 1) { throw "go install did not produce exactly one executable." }
            Publish-Binary -source $executables[0].FullName -destination $destPath
            Write-Host "Successfully installed $proj via go install to $projInstallDir"
            return [pscustomobject]@{
                Status  = "Installed"
                Message = "Installed via go install."
            }
        }
        Write-Host "Failed to install $proj via go install."
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "go install failed: $modPath."
        }
    }
    catch {
        Write-Host "go install fallback failed: $($_.Exception.Message)"
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "go install failed: $($_.Exception.Message)"
        }
    }
    finally {
        $env:GOBIN = $oldGOBIN
        Remove-Item -LiteralPath $buildDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Invoke-FallbackCustomUrl {
    param(
        [string]$proj,
        [string]$targetDir
    )

    $customUrl = Read-Host "Enter download URL"
    if ([string]::IsNullOrWhiteSpace($customUrl)) {
        Write-Host "URL cannot be empty."
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "URL cannot be empty."
        }
    }
    $customUrl = $customUrl.Trim()

    $tempFile = [System.IO.Path]::GetTempFileName()
    try {
        Write-Host "Downloading binary from $customUrl..."
        Invoke-WebRequest -Uri $customUrl -OutFile $tempFile -UseBasicParsing
        if (-not (Test-Path $tempFile) -or (Get-Item $tempFile).Length -eq 0) {
            Write-Host "Downloaded binary is empty or missing."
            return [pscustomobject]@{
                Status  = "Failed"
                Message = "Downloaded binary from custom URL is empty or missing."
            }
        }
        $destPath = Join-Path $targetDir "$(Get-BinaryName $proj).exe"
        Publish-Binary -source $tempFile -destination $destPath
        Write-Host "Successfully downloaded and installed $proj to $destPath"
        return [pscustomobject]@{
            Status  = "Installed"
            Message = "Installed via custom URL."
        }
    }
    catch {
        Write-Host "Custom URL download failed: $($_.Exception.Message)"
        return [pscustomobject]@{
            Status  = "Failed"
            Message = "Custom URL download failed: $($_.Exception.Message)"
        }
    }
    finally {
        if (Test-Path $tempFile) {
            Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue
        }
    }
}

# Main Execution Flow
try {
    Write-Host "=========================================="
    Write-Host "      Dotfiles Binary Installer           "
    Write-Host "=========================================="
    Write-Host "Detected OS: windows"
    Write-Host "Architecture: $ARCH"
    Write-Host ""
    Write-Host "Fetching public repositories for $GITHUB_OWNER..."

    $projects = @(Get-PublicRepositories)

    if ($null -eq $projects -or $projects.Count -eq 0) {
        throw "No public repositories found for $GITHUB_OWNER."
    }

    # Interactive Project Selection
    $selected = @()
    foreach ($p in $projects) {
        $choice = Read-Host "Install $($p.Label)? (y/N)"
        if ($choice -match '^[Yy]$') {
            $selected += $p
        }
    }

    if ($selected.Count -eq 0) {
        Write-Host ""
        Write-Host "No projects selected. Exiting."
        exit 0
    }

    # Installation Directory Selection
    Write-Host ""
    $dirInput = Read-Host "Enter installation directory [Default: $DEFAULT_INSTALL_DIR]"
    $targetDir = if ([string]::IsNullOrWhiteSpace($dirInput)) { $DEFAULT_INSTALL_DIR } else { $dirInput.Trim() }

    try {
        New-Item -ItemType Directory -Force -Path $targetDir | Out-Null
    }
    catch {
        throw "Failed to create installation directory '$targetDir': $($_.Exception.Message)"
    }

    # Outcome State
    $installed = @()
    $skipped = @()
    $failed = @()
    $notes = @{}

    # Installation Execution
    Write-Host ""
    Write-Host "Installing selected projects..."
    foreach ($project in $selected) {
        $projectName = $project.Name
        $repository = $project.Repository
        Write-Host ""
        Write-Host "Installing $projectName..."
        $outcome = $null
        $note = ""
        try {
            $tag = Resolve-LatestRelease -repository $repository -proj $projectName
            Write-Host "  -> Resolved tag: $tag"

            $resolved = Resolve-ReleaseAsset -repository $repository -proj $projectName -tag $tag -arch $ARCH
            Write-Host "  -> Resolved asset: $($resolved.AssetName) ($($resolved.Kind))"

            Install-ReleaseAsset -resolved $resolved -proj $projectName -targetDir $targetDir
            $outcome = "Installed"
            $note = "Installed from release asset."
        }
        catch {
            $note = $_.Exception.Message
            Write-Host "  ! $note"
            try {
                $fallbackResult = Invoke-Fallback -proj $projectName -repoUrl "https://github.com/$repository.git" -targetDir $targetDir
            }
            catch {
                $fallbackResult = [pscustomobject]@{ Status = "Failed"; Message = $_.Exception.Message }
            }
            $outcome = $fallbackResult.Status
            $note = "$note; Fallback: $($fallbackResult.Message)"
        }

        switch ($outcome) {
            "Installed" { $installed += $projectName }
            "Skipped"   { $skipped += $projectName }
            default     { $failed += $projectName }
        }
        if ($note) {
            $notes[$projectName] = $note
        }
    }

    # Final Summary
    Write-Host ""
    Write-Host "=========================================="
    Write-Host "Installation Summary"
    Write-Host "=========================================="
    Write-Host ""
    Write-Host "Installed:"
    if ($installed.Count -gt 0) {
        foreach ($p in $installed) { Write-Host "  $p" }
    } else {
        Write-Host "  None"
    }
    Write-Host "Skipped:"
    if ($skipped.Count -gt 0) {
        foreach ($p in $skipped) { Write-Host "  $p" }
    } else {
        Write-Host "  None"
    }
    Write-Host "Failed:"
    if ($failed.Count -gt 0) {
        foreach ($p in $failed) { Write-Host "  $p" }
    } else {
        Write-Host "  None"
    }
    Write-Host ""
    Write-Host "Installation directory:"
    Write-Host "  $targetDir"
    Write-Host ""
    if ($notes.Count -gt 0) {
        Write-Host "Notes:"
        foreach ($key in $notes.Keys) {
            Write-Host "  ${key}: $($notes[$key])"
        }
        Write-Host ""
    }
    if ($failed.Count -gt 0) {
        Write-Host "Installation completed with issues."
    } else {
        Write-Host "Installation completed successfully."
    }
    Write-Host "Make sure $targetDir is in your PATH."
    Write-Host ""

    if ($failed.Count -gt 0) {
        exit 1
    } else {
        exit 0
    }
}
catch {
    Write-Error $_.Exception.Message
    exit 1
}
