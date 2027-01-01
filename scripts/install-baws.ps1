# Installs `baws`, the command-line program of blood-aws, on Windows, from the program a
# release carries: no Blood toolchain, no clone and no build. It is scripts/install-baws.sh
# for Windows, and does the same checks in the same order.
#
#   $f = Join-Path $env:TEMP 'install-baws-v2.2.0.ps1'; try { irm https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.ps1 -OutFile $f; powershell -NoProfile -ExecutionPolicy Bypass -File $f -Version v2.2.0 } catch { throw }
#
# That is one line, for Windows PowerShell 5.1 and for PowerShell 7. It fetches this script
# into a file of your temporary directory and runs it from there with
# `-ExecutionPolicy Bypass`, for that one run: under the policy Windows starts with
# (Restricted) no script file runs at all. Both happen inside one `try`, so a fetch that
# fails runs nothing, and never a file an earlier run left. Where the policy is set by your
# organisation (Group Policy), `-ExecutionPolicy` does not override it: read the script and
# run what it does by hand, or build baws from source.
#
# -Version vX.Y.Z is required, and is the tag of a release: there is no "latest". Without
# it, or with anything more, the script ends with status 2. `baws version` prints the line
# above with its own version in it.
#
# What it does, and it stops at the first that fails:
#
#   1. takes baws-<version>-windows-x86_64.exe, the one program a release carries for
#      Windows. On another processor it ends with status 3 and the line that builds baws
#      from source;
#   2. fetches SHA256SUMS and that program from
#      https://github.com/$env:BAWS_REPOSITORY/releases/download/<version>/, over HTTPS with
#      TLS 1.2 or newer. It follows a redirect itself, five at most, and only to an
#      address that is HTTPS again: none is left to the system, which in Windows PowerShell
#      5.1 would follow one to plain HTTP. What it reads is counted while it is read, and
#      the transfer is ended at the size no file of a release has (1 MiB for SHA256SUMS,
#      256 MiB for the program);
#   3. refuses the program when SHA256SUMS has no line for it, more than one, or another
#      SHA-256 than the file it fetched has (Get-FileHash);
#   4. puts it in place: written beside its place under a name nobody could tell, then
#      renamed into it. Where a baws.exe is there already, Windows replaces it by one call
#      (ReplaceFile, through [System.IO.File]::Replace), not by a delete and a rename. A
#      run that is refused before that makes no file and no directory where baws goes;
#   5. prints where it is, its SHA-256, and the command that asks GitHub who built it.
#
# The program needs the Visual C++ runtime (VCRUNTIME140.dll), which the Visual Studio Build
# Tools that Blood itself needs on Windows bring, and so does the "Visual C++
# Redistributable" of Microsoft.
#
# Environment:
#
#   BAWS_INSTALL_DIR   where baws.exe goes. Default: %LOCALAPPDATA%\blood-aws\bin.
#   BAWS_REPOSITORY    OWNER/NAME of the repository. Default: guizmaii-opensource/blood-aws.
#   BAWS_RELEASE_BASE  FOR THE TESTS OF THIS SCRIPT ONLY: a directory of this machine, by
#                      its full path, that stands in for
#                      https://github.com/OWNER/NAME/releases/download. It takes no
#                      address: no variable sends an install to another host than GitHub.
#                      The run says so in its first line.
#
# Status: 0 installed; 1 refused, or a step failed (nothing was installed); 2 usage;
# 3 no release carries a baws for this machine.
param([string]$Version = '')

Set-StrictMode -Version 2
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Called wrongly: no version, or more than a version. Nothing is asked at a prompt. The
# parameters are plain ones, so that what is no parameter of this script comes here, in
# $args, and is not PowerShell's own error with its own status.
if (-not $Version -or $args.Count -gt 0) {
    if (-not $Version) {
        [Console]::Error.WriteLine('install-baws.ps1: -Version is required: the tag of the release to install, as v2.2.0. There is no "latest".')
    } else {
        [Console]::Error.WriteLine("install-baws.ps1: it takes -Version vX.Y.Z and nothing else: '$($args -join ' ')' was given too")
    }
    [Console]::Error.WriteLine('usage: install-baws.ps1 -Version vX.Y.Z')
    [Console]::Error.WriteLine('       $env:BAWS_INSTALL_DIR = DIR (default: %LOCALAPPDATA%\blood-aws\bin), $env:BAWS_REPOSITORY = OWNER/NAME')
    exit 2
}

function Install-Baws {
    param([string]$Version)

    $me = 'install-baws.ps1'
    $buildLine = 'blood build baws.main --release -o baws.exe'

    function Refuse([string[]]$Lines) {
        foreach ($line in $Lines) { [Console]::Error.WriteLine("${me}: $line") }
        [Console]::Error.WriteLine("${me}: nothing was installed.")
        exit 1
    }
    # A word as PowerShell takes it for one: between single quotes, each quote in it twice.
    function Quoted([string]$Word) {
        if ($Word -cmatch '^[A-Za-z0-9_./:\\+=-]+$') { return $Word }
        return "'" + ($Word -replace "(['\u2018\u2019\u201A\u201B])", '$1$1') + "'"
    }

    # The tag of a release and nothing else: it becomes part of an address and of a file name.
    if ($Version -cnotmatch '\Av[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?\z') {
        [Console]::Error.WriteLine("${me}: -Version takes the tag of a release, as v2.2.0: what it was given is none")
        exit 2
    }
    $repository = if ($env:BAWS_REPOSITORY) { $env:BAWS_REPOSITORY } else { 'guizmaii-opensource/blood-aws' }
    # OWNER/NAME, and no NAME that is `.` or `..`: it becomes part of an address.
    if ($repository -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9_.-]*/[A-Za-z0-9_.-]+\z' -or $repository -cmatch '/\.\.?\z') {
        [Console]::Error.WriteLine("${me}: BAWS_REPOSITORY takes OWNER/NAME, as guizmaii-opensource/blood-aws: what it holds is none")
        exit 2
    }

    # The processor of the system, which a program of 32 bits finds in the second variable.
    $processor = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    $onWindows = [System.Environment]::OSVersion.Platform -eq [System.PlatformID]::Win32NT
    if (-not $onWindows -or $processor -notin @('AMD64', 'x86_64', 'x64')) {
        $what = if ($onWindows) { "Windows on $processor" } else { 'this system (this script is for Windows; scripts/install-baws.sh is for Linux and macOS)' }
        [Console]::Error.WriteLine("${me}: no release carries a baws for $what.")
        [Console]::Error.WriteLine("${me}: nothing was installed. Build it from source instead, in a clone of $Version (it needs Blood):")
        [Console]::Error.WriteLine("    $buildLine")
        exit 3
    }
    $asset = "baws-$Version-windows-x86_64.exe"

    $base = "https://github.com/$repository/releases/download"
    $fromDirectory = $false
    if ($env:BAWS_RELEASE_BASE) {
        # A directory, and no address: the environment alone sends no install to another host.
        if ($env:BAWS_RELEASE_BASE -notmatch '://' -and [System.IO.Path]::IsPathRooted($env:BAWS_RELEASE_BASE) -and (Test-Path -LiteralPath $env:BAWS_RELEASE_BASE -PathType Container)) {
            $base = $env:BAWS_RELEASE_BASE.TrimEnd('\', '/')
            $fromDirectory = $true
        } else {
            [Console]::Error.WriteLine("${me}: BAWS_RELEASE_BASE, which is for the tests of this script, takes a directory of this machine by its full path, and no address")
            exit 2
        }
        [Console]::Error.WriteLine("${me}: BAWS_RELEASE_BASE IS SET: the release is read from $base, NOT from GitHub. That is for the tests of this script.")
    }

    $dir = if ($env:BAWS_INSTALL_DIR) { $env:BAWS_INSTALL_DIR } else {
        if (-not $env:LOCALAPPDATA) { Refuse @('neither BAWS_INSTALL_DIR nor LOCALAPPDATA is set: there is no place to install to') }
        Join-Path $env:LOCALAPPDATA 'blood-aws\bin'
    }
    if (-not [System.IO.Path]::IsPathRooted($dir)) { Refuse @("BAWS_INSTALL_DIR takes a directory by its full path: $dir is none") }
    $target = Join-Path $dir 'baws.exe'
    if (Test-Path -LiteralPath $target -PathType Container) { Refuse @("$target is a directory: baws cannot be put there") }

    # TLS 1.2 and newer, and nothing older, whatever this PowerShell would take by default.
    $protocols = [System.Net.SecurityProtocolType]::Tls12
    if ([System.Enum]::GetNames([System.Net.SecurityProtocolType]) -contains 'Tls13') {
        $protocols = $protocols -bor [System.Net.SecurityProtocolType]::Tls13
    }
    [System.Net.ServicePointManager]::SecurityProtocol = $protocols

    # The exception of the network in what PowerShell caught, which wraps it; none when it is another.
    function Web-Failure($Caught) {
        $e = $Caught.Exception
        while ($e -and -not ($e -is [System.Net.WebException])) { $e = $e.InnerException }
        return $e
    }

    # Get NAME TO LIMIT: the file NAME of the release into TO, at most LIMIT bytes of it.
    function Get-ReleaseFile([string]$Name, [string]$To, [long]$Limit) {
        $tooLarge = "$Name is larger than $Limit bytes: not what a release holds"
        if ($fromDirectory) {
            $from = Join-Path (Join-Path $base $Version) $Name
            if (-not (Test-Path -LiteralPath $from -PathType Leaf)) { Refuse @("the release $Version has no file $Name (looked for $from)") }
            if ((Get-Item -LiteralPath $from -Force).Length -gt $Limit) { Refuse @($tooLarge) }
            Copy-Item -LiteralPath $from -Destination $To -Force
            return
        }
        $first = "$base/$Version/$Name"
        $url = $first
        $response = $null
        $in = $null
        $out = $null
        try {
            # Every redirect is followed here, and only to HTTPS: left to the system, Windows
            # PowerShell 5.1 follows one to plain HTTP. GitHub answers with one, to where it
            # keeps the files of a release.
            $hops = 0
            while ($true) {
                if ($url -cnotmatch '\Ahttps://') { Refuse @("$first leads to $url, which is not an address over HTTPS: it is not read") }
                $request = [System.Net.HttpWebRequest][System.Net.WebRequest]::Create($url)
                $request.AllowAutoRedirect = $false
                $request.Timeout = 60000
                $request.ReadWriteTimeout = 60000
                $request.UserAgent = 'install-baws.ps1'
                try {
                    $response = $request.GetResponse()
                } catch {
                    $failure = Web-Failure $_
                    $status = $null
                    if ($failure -and $failure.Response) {
                        $status = [int]$failure.Response.StatusCode
                        $failure.Response.Close()
                    }
                    if ($status -eq 404) {
                        Refuse @("the release $Version of $repository has no file $Name ($first answers 404)",
                            '    Releases before 1.1.0 carry no baws.')
                    }
                    if ($status) { Refuse @("$url answers HTTP $status") }
                    Refuse @("could not fetch ${url}: $($_.Exception.Message)")
                }
                $status = [int]$response.StatusCode
                if ($status -ge 300 -and $status -lt 400) {
                    $location = $response.Headers['Location']
                    $response.Close()
                    $response = $null
                    $hops += 1
                    if (-not $location) { Refuse @("$url answers HTTP $status without saying where to") }
                    if ($hops -gt 5) { Refuse @("$first leads through more than 5 redirects") }
                    $url = (New-Object System.Uri((New-Object System.Uri($url)), $location)).AbsoluteUri
                    continue
                }
                if ($status -ne 200) { Refuse @("$url answers HTTP $status") }
                break
            }
            # Counted while it is read: a file made to fill the disk costs no more than the limit.
            $in = $response.GetResponseStream()
            $out = [System.IO.File]::Open($To, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
            $buffer = New-Object byte[] 65536
            [long]$total = 0
            $started = [System.Diagnostics.Stopwatch]::StartNew()
            while ($true) {
                $read = $in.Read($buffer, 0, $buffer.Length)
                if ($read -le 0) { break }
                $total += $read
                if ($total -gt $Limit) { Refuse @($tooLarge) }
                if ($started.Elapsed.TotalSeconds -gt 600) { Refuse @("could not fetch ${url}: it took more than 600 seconds") }
                $out.Write($buffer, 0, $read)
            }
        } catch {
            Refuse @("could not fetch ${url}: $($_.Exception.Message)")
        } finally {
            if ($out) { $out.Dispose() }
            if ($in) { $in.Dispose() }
            if ($response) { $response.Close() }
        }
    }

    $work = Join-Path ([System.IO.Path]::GetTempPath()) ('baws-install.' + [System.IO.Path]::GetRandomFileName())
    $new = $null
    try {
        New-Item -ItemType Directory -Path $work | Out-Null
        $sums = Join-Path $work 'SHA256SUMS'
        Get-ReleaseFile 'SHA256SUMS' $sums 1048576
        # The lines of this file and no other: a sum, two blanks (or a blank and a star), the name.
        $found = @()
        foreach ($line in [System.IO.File]::ReadAllLines($sums)) {
            $words = @($line -split '\s+' | Where-Object { $_ -ne '' })
            if ($words.Count -eq 2 -and ($words[1] -creplace '^\*', '') -ceq $asset) { $found += $words[0] }
        }
        if ($found.Count -eq 0) {
            Refuse @("SHA256SUMS of $Version has no line for ${asset}: there is nothing to hold the program against",
                '    Releases before 1.1.0 carry no baws.')
        }
        if ($found.Count -gt 1) { Refuse @("SHA256SUMS of $Version has more than one line for $asset") }
        $expected = $found[0]
        if ($expected -cnotmatch '\A[0-9a-f]{64}\z') { Refuse @("what SHA256SUMS of $Version has for $asset is no SHA-256") }

        # Into the temporary directory first: a run that is refused makes nothing where baws goes.
        $fetched = Join-Path $work $asset
        Get-ReleaseFile $asset $fetched 268435456
        $actual = (Get-FileHash -LiteralPath $fetched -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -cne $expected) {
            Refuse @("$asset is not the file that was expected.", "    its SHA-256:  $actual", "    SHA256SUMS:   $expected")
        }
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        # Beside its place, so that the rename is on one volume, under a name nobody could tell.
        $new = Join-Path $dir ('.baws.new.' + [System.IO.Path]::GetRandomFileName())
        try {
            Copy-Item -LiteralPath $fetched -Destination $new
            if ((Get-FileHash -LiteralPath $new -Algorithm SHA256).Hash.ToLowerInvariant() -cne $expected) { throw 'the copy beside its place is not the file that was checked' }
            if (Test-Path -LiteralPath $target -PathType Leaf) {
                # One call of Windows (ReplaceFile): no delete and then a rename, between which
                # there would be no baws.exe. One that is running cannot be replaced, and the
                # call then says so.
                [System.IO.File]::Replace($new, $target, [NullString]::Value)
            } else {
                Move-Item -LiteralPath $new -Destination $target
            }
        } catch {
            Refuse @("could not put $target in place: $($_.Exception.Message)")
        }
        $new = $null

        Write-Output "installed: $target"
        Write-Output "SHA-256:   $actual  (as SHA256SUMS of $Version lists it for $asset)"
        Write-Output 'To ask GitHub who built it (needs gh, logged in):'
        Write-Output "    gh attestation verify $(Quoted $target) --repo $repository --signer-workflow $repository/.github/workflows/release-crt.yml --source-ref refs/tags/$Version --deny-self-hosted-runners"
        $onPath = @($env:PATH -split ';' | Where-Object { $_.TrimEnd('\') -ieq $dir.TrimEnd('\') }).Count -gt 0
        if (-not $onPath) {
            Write-Output "$dir is not on your PATH. For this PowerShell:"
            Write-Output "    `$env:PATH = $(Quoted ($dir + ';')) + `$env:PATH"
        }
    } finally {
        # Also when the run is refused or interrupted: nothing of it stays behind.
        if ($new -and (Test-Path -LiteralPath $new)) { Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    }
}

Install-Baws -Version $Version
