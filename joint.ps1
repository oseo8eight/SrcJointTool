# Source Code Merger - Windows PowerShell 5.1
$ErrorActionPreference = "Stop"

function Get-RelativePath {
    param([string]$BasePath, [string]$TargetPath)

    $base = [IO.Path]::GetFullPath($BasePath).TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar
    $target = [IO.Path]::GetFullPath($TargetPath)

    if ($target.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) {
        return $target.Substring($base.Length).Replace('/', '\')
    }

    return $target
}

function Test-ExcludedName {
    param([string]$RelativePath, [string]$Name, [object[]]$Patterns)

    foreach ($entry in $Patterns) {
        if ($null -eq $entry) { continue }

        $p = ([string]$entry).Trim().Replace('/', '\').TrimStart('\')
        if ([string]::IsNullOrWhiteSpace($p)) { continue }

        if ($p.Contains('\')) {
            if ($RelativePath.Equals($p, [StringComparison]::OrdinalIgnoreCase)) {
                return $true
            }
        }
        elseif ($Name.Equals($p, [StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }

    return $false
}

function Test-ExcludedDirectory {
    param(
        [string]$Path,
        [string]$Root,
        [string]$Output,
        [object[]]$ExcludeNames
    )

    $full = [IO.Path]::GetFullPath($Path)
    $outFull = [IO.Path]::GetFullPath($Output)

    if ($full.Equals($outFull, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }

    $outPrefix = $outFull.TrimEnd('\','/') + [IO.Path]::DirectorySeparatorChar

    if ($full.StartsWith($outPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        return $true
    }

    $rel = Get-RelativePath $Root $full
    $leaf = Split-Path -Path $full -Leaf

    return (Test-ExcludedName $rel $leaf $ExcludeNames)
}

function Get-NextOutputFile {
    param(
        [string]$Directory,
        [string]$Prefix,
        [int]$Digits
    )

    $max = 0
    $regex = '^' + [regex]::Escape($Prefix) + '(\d+)\.txt$'

    Get-ChildItem -LiteralPath $Directory -File -Filter ($Prefix + '*.txt') |
        ForEach-Object {
            if ($_.Name -match $regex) {
                $n = [int]$Matches[1]
                if ($n -gt $max) {
                    $max = $n
                }
            }
        }

    $next = ($max + 1).ToString('D' + $Digits)

    return (Join-Path $Directory ($Prefix + $next + '.txt'))
}

try {
    $scriptDir = $PSScriptRoot
    $configPath = Join-Path $scriptDir 'config.json'

    if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
        throw 'config.json not found.'
    }

    $cfg = Get-Content -LiteralPath $configPath -Raw |
        ConvertFrom-Json

    # Root directory
    $rootSetting = [string]$cfg.RootDirectory

    if ([string]::IsNullOrWhiteSpace($rootSetting)) {
        $rootSetting = '.'
    }

    if ([IO.Path]::IsPathRooted($rootSetting)) {
        $root = [IO.Path]::GetFullPath($rootSetting)
    }
    else {
        $root = [IO.Path]::GetFullPath(
            (Join-Path $scriptDir $rootSetting)
        )
    }

    if (-not (Test-Path -LiteralPath $root -PathType Container)) {
        throw ('RootDirectory not found: ' + $root)
    }

    # Output directory
    $outSetting = [string]$cfg.OutputDirectory

    if ([string]::IsNullOrWhiteSpace($outSetting)) {
        $outSetting = 'output'
    }

    if ([IO.Path]::IsPathRooted($outSetting)) {
        $output = [IO.Path]::GetFullPath($outSetting)
    }
    else {
        $output = [IO.Path]::GetFullPath(
            (Join-Path $root $outSetting)
        )
    }

    if (-not (Test-Path -LiteralPath $output -PathType Container)) {
        New-Item -ItemType Directory -Path $output -Force |
            Out-Null
    }

    # Configuration
    $includeDirs = @($cfg.IncludeDirectories)
    $includeFiles = @($cfg.IncludeFiles)

    $extensions = @(
        $cfg.IncludeExtensions |
        ForEach-Object {
            ([string]$_).ToLowerInvariant()
        }
    )

    $excludeDirs = @($cfg.ExcludeDirectories)
    $excludeFiles = @($cfg.ExcludeFiles)

    $makeSnapshots = $true

    if ($null -ne $cfg.GenerateVersionedSource) {
        $makeSnapshots = [bool]$cfg.GenerateVersionedSource
    }

    $makeTree = $true

    if ($null -ne $cfg.GenerateDirectoryTree) {
        $makeTree = [bool]$cfg.GenerateDirectoryTree
    }

    $prefix = [string]$cfg.VersionPrefix

    if ([string]::IsNullOrWhiteSpace($prefix)) {
        $prefix = 'Source_'
    }

    $digits = 3

    if ($null -ne $cfg.VersionDigits) {
        $digits = [int]$cfg.VersionDigits
    }

    if ($digits -lt 1 -or $digits -gt 8) {
        throw 'VersionDigits must be between 1 and 8.'
    }

    $stateFile = Join-Path $output 'Source_State.json'
    $treeFile = Join-Path $output 'Directory_Tree.txt'

    # Collect files
    $fileMap = @{}

    foreach ($dirEntry in $includeDirs) {
        if ($null -eq $dirEntry) {
            continue
        }

        $dirText = [string]$dirEntry

        if ([string]::IsNullOrWhiteSpace($dirText)) {
            continue
        }

        if ([IO.Path]::IsPathRooted($dirText)) {
            $scanRoot = [IO.Path]::GetFullPath($dirText)
        }
        else {
            $scanRoot = [IO.Path]::GetFullPath(
                (Join-Path $root $dirText)
            )
        }

        if (-not (Test-Path -LiteralPath $scanRoot -PathType Container)) {
            Write-Warning ('Include directory not found: ' + $dirText)
            continue
        }

        $stack = New-Object 'System.Collections.Generic.Stack[string]'
        $stack.Push($scanRoot)

        while ($stack.Count -gt 0) {
            $current = $stack.Pop()

            if (Test-ExcludedDirectory $current $root $output $excludeDirs) {
                continue
            }

            foreach ($f in (Get-ChildItem -LiteralPath $current -File)) {
                $rel = Get-RelativePath $root $f.FullName
                $ext = $f.Extension.ToLowerInvariant()

                $extensionOK = (
                    $extensions.Count -eq 0 -or
                    $extensions -contains $ext
                )

                if (
                    $extensionOK -and
                    -not (Test-ExcludedName $rel $f.Name $excludeFiles)
                ) {
                    $fileMap[$f.FullName.ToLowerInvariant()] = $f
                }
            }

            foreach ($d in (Get-ChildItem -LiteralPath $current -Directory)) {
                if (-not (Test-ExcludedDirectory $d.FullName $root $output $excludeDirs)) {
                    $stack.Push($d.FullName)
                }
            }
        }
    }

    # Add explicitly listed files
    foreach ($fileEntry in $includeFiles) {
        if ($null -eq $fileEntry) {
            continue
        }

        $fileText = [string]$fileEntry

        if ([string]::IsNullOrWhiteSpace($fileText)) {
            continue
        }

        if ([IO.Path]::IsPathRooted($fileText)) {
            $fullFile = [IO.Path]::GetFullPath($fileText)
        }
        else {
            $fullFile = [IO.Path]::GetFullPath(
                (Join-Path $root $fileText)
            )
        }

        if (-not (Test-Path -LiteralPath $fullFile -PathType Leaf)) {
            Write-Warning ('Include file not found: ' + $fileText)
            continue
        }

        $item = Get-Item -LiteralPath $fullFile
        $rel = Get-RelativePath $root $item.FullName

        if (-not (Test-ExcludedName $rel $item.Name $excludeFiles)) {
            $fileMap[$item.FullName.ToLowerInvariant()] = $item
        }
    }

    $files = @($fileMap.Values | Sort-Object FullName)

    # Calculate SHA-256 hashes
    $currentState = @{}

    foreach ($f in $files) {
        $rel = Get-RelativePath $root $f.FullName

        $currentState[$rel] = (
            Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256
        ).Hash
    }

    # Load previous state
    $previousState = @{}
    $hasPrevious = Test-Path -LiteralPath $stateFile -PathType Leaf

    if ($hasPrevious) {
        $stateObj = Get-Content -LiteralPath $stateFile -Raw |
            ConvertFrom-Json

        if ($null -ne $stateObj.files) {
            foreach ($prop in $stateObj.files.PSObject.Properties) {
                $previousState[$prop.Name] = [string]$prop.Value
            }
        }
    }

    # Detect changes
    $changed = $false

    foreach ($key in $currentState.Keys) {
        if (
            -not $previousState.ContainsKey($key) -or
            $previousState[$key] -ne $currentState[$key]
        ) {
            $changed = $true
            break
        }
    }

    if (-not $changed) {
        foreach ($key in $previousState.Keys) {
            if (-not $currentState.ContainsKey($key)) {
                $changed = $true
                break
            }
        }
    }

    if (-not $hasPrevious) {
        $changed = $true
    }

    # Display status
    Write-Host '=========================================='
    Write-Host '      Source Code Merger'
    Write-Host '=========================================='
    Write-Host ('Files: ' + $files.Count)

    # Generate full snapshot only when changed
    if ($makeSnapshots -and $changed) {
        $snapshot = Get-NextOutputFile $output $prefix $digits
        $builder = New-Object Text.StringBuilder

        [void]$builder.AppendLine('SOURCE CODE SNAPSHOT')
        [void]$builder.AppendLine(
            ('Generated: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
        )
        [void]$builder.AppendLine(('Root: ' + $root))
        [void]$builder.AppendLine(('File count: ' + $files.Count))

        foreach ($f in $files) {
            $rel = Get-RelativePath $root $f.FullName

            [void]$builder.AppendLine('')
            [void]$builder.AppendLine('============================================================')
            [void]$builder.AppendLine(('FILE: ' + $rel))
            [void]$builder.AppendLine('============================================================')
            [void]$builder.AppendLine('')

            $body = Get-Content -LiteralPath $f.FullName -Raw

            if ($null -ne $body) {
                [void]$builder.AppendLine($body)
            }
        }

        $utf8 = New-Object Text.UTF8Encoding($true)

        [IO.File]::WriteAllText(
            $snapshot,
            $builder.ToString(),
            $utf8
        )

        Write-Host ('[SUCCESS] Snapshot created: ' + $snapshot)
    }
    elseif ($makeSnapshots) {
        Write-Host '[INFO] No changes. Snapshot was not created.'
    }

    # Generate directory tree
    if ($makeTree) {
        $tree = New-Object Text.StringBuilder

        [void]$tree.AppendLine('DIRECTORY TREE')
        [void]$tree.AppendLine(('Root: ' + $root))
        [void]$tree.AppendLine('')

        foreach ($f in $files) {
            $rel = Get-RelativePath $root $f.FullName
            $parts = $rel -split '\\'
            $indent = '    ' * ($parts.Count - 1)

            [void]$tree.AppendLine(
                $indent + '|-- ' + $parts[$parts.Count - 1]
            )
        }

        $utf8 = New-Object Text.UTF8Encoding($true)

        [IO.File]::WriteAllText(
            $treeFile,
            $tree.ToString(),
            $utf8
        )

        Write-Host ('[SUCCESS] Tree created: ' + $treeFile)
    }

    # Save current state
    if ($makeSnapshots) {
        $stateData = @{
            files = $currentState
        }

        $json = $stateData | ConvertTo-Json -Depth 10
        $utf8 = New-Object Text.UTF8Encoding($true)

        [IO.File]::WriteAllText(
            $stateFile,
            $json,
            $utf8
        )
    }

    Write-Host '[DONE]'
}
catch {
    Write-Host ('[ERROR] ' + $_.Exception.Message) -ForegroundColor Red
    exit 1
}