---
title: Scripts
description: The scripts of the repository - building the CRT, fetching models, generating clients, checking the shim, running the examples against AWS Emulator, fuzzing the readers, and the three checks behind the compatibility promise.
---

# Scripts

Everything a contributor or CI runs is a script in <SourceLink path="scripts" />: POSIX shell, but
for two Python programs, `fuzz-diff.py` and `telemetry-stand-ins.py`. From 1.5.0 four of them are
written in Blood, in the package [`aws.tools`](#tools), and their scripts only start it:
`check-surface.sh`, `check-models-update.sh`, `check-generator-compat.sh --coverage` and
`crt-pins.sh`. [The tools in Blood](#tools) says which scripts stay in shell, and why. Each script
says what it does and what it needs in the comment at its top. Run them from the root of the
repository.

| Script | What it does |
|---|---|
| [`build-crt.sh`](#build-crt) | Builds the AWS Common Runtime into `aws/crt/vendor` |
| [`install-crt.sh`](#install-crt) | Copies that build to where a program outside the workspace finds it. It also installs the archive of a release |
| [`package-crt.sh`](#package-crt) | Packs a built CRT into the archive a release carries. |
| [`check-prebuilt.sh`](#check-prebuilt) | Checks such an archive and the installer that takes it. |
| [`check-consumer.sh`](#check-consumer) | Makes such a program, and fetches, checks, builds and runs it |
| [`telemetry.sh`](#telemetry) | Runs a `blood` command in the telemetry workspace, `telemetry/`, after copying the runtime into it. New in 1.4.0 |
| [`check-telemetry.sh`](#check-telemetry) | Fetches, checks, lints and tests the telemetry workspace, and runs its program against two local stand-ins and, from 1.5.0, against the OpenTelemetry Collector; from 1.6.0 with the metrics over OTLP and the sampling rules of X-Ray. New in 1.4.0 |
| [`telemetry-stand-ins.py`](#telemetry-stand-ins) | The two stand-ins, for Amazon SQS and for an OpenTelemetry collector, and what is checked of what they received; from 1.5.0 also of what a real Collector received. New in 1.4.0 |
| [`fetch-otelcol.sh`](#fetch-otelcol) | Fetches the pinned release of the OpenTelemetry Collector that `check-telemetry.sh` runs, held against a SHA-256. New in 1.5.0 |
| [`check-consumer-telemetry.sh`](#check-consumer-telemetry) | `check-consumer.sh` for `aws.otel` and `aws.metrics`: from 1.5.0, with `baws add otel metrics`; from 1.6.0 for `aws.otlp` and `aws.xray_sampler` too. New in 1.4.0 |
| [`check-real-aws.sh`](#check-real-aws) | Sends one request to the real Amazon SQS, without an account |
| [`check-lambda.sh`](#check-lambda) | Packages a function written with `aws.lambda_runtime`, and from 1.5.0 an extension, and runs them under AWS's emulator of the Lambda Runtime API. New in 1.3.0 |
| [`check-lambda-ways.sh`](#check-lambda-ways) | Checks that `check-lambda.sh` asks for root only when told to, and takes a temporary directory with a space in its name. New in 1.5.0 |
| [`fetch-models.sh`](#fetch-models) | Fetches AWS's Smithy models at the pinned commit |
| [`generate.sh`](#generate) | Generates the checked-in clients, or every client |
| [`check-clients.sh`](#check-clients) | Type-checks a workspace of generated clients, whole or in shards |
| [`check-shim.sh`](#check-shim) | Runs the C shim's own checks, plain and under sanitizers |
| [`install-aws-emulator.sh`](#install-aws-emulator) | Installs AWS Emulator from AWS's Debian package |
| [`integration.sh`](#integration) | Runs the examples end to end against AWS Emulator |
| [`check-add-client.sh`](#check-add-client) | Makes such a project, generates a client into it, and checks, builds and runs it. |
| [`index-models.sh`](#index-models) | Writes the catalog of the services the generator's `add` reads. |
| [`fuzz.sh`](#fuzz) | Runs one fuzz target, or all of them, for as long as asked, and says how to get a failure again |
| [`fuzz-diff.py`](#fuzz-diff) | Holds the CBOR, JSON and event-stream readers against decoders written apart from the library |
| [`check-surface.sh`](#check-surface) | Compares the public declarations the compatibility promise covers with `api/surface.txt`, and says which kind of release a difference needs |
| [`check-models-update.sh`](#check-models-update) | Says whether a models update only adds to the generated clients, or changes or removes |
| [`watch-models.sh`](#watch-models) | Says whether AWS's models have moved past the pinned commit, makes the update, and says what it changes or removes. Run daily by a workflow, which keeps one pull request that takes it, red when it breaks something. New in 1.3.0, a pull request from 1.7.0 |
| [`watch-blood.sh`](#watch-blood) | Says whether Blood has a release newer than the pinned one, and makes the mechanical part of the move to it. Run daily by a workflow, which keeps one pull request that carries it. New in 1.7.0 |
| [`watch-crt.sh`](#watch-crt) | Says whether a library of the CRT has a release newer than its pin, and moves the pins. Run daily by a workflow, which keeps one pull request that does. New in 1.7.0 |
| [`watch-tools.sh`](#watch-tools) | Says whether a tool the checks fetch at a pinned version has a newer release, and moves the pins and their sums. Run daily by a workflow, which keeps one pull request that does. New in 1.7.0 |
| [`proof-issue.sh`](#proof-issue) | Keeps one issue about a scheduled proof on AWS that failed. New in 1.7.0 |
| [`dependabot-merge.sh`](#dependabot-merge) | Merges a patch or a minor update of Dependabot whose checks are green, and nothing else. New in 1.7.0 |
| [`watch-links.sh`](#watch-links) | Asks for every address the website links to, and keeps one issue about those that are gone. Run weekly by a workflow. New in 1.7.0 |
| [`check-generator-compat.sh`](#check-generator-compat) | Builds clients written by the generators of earlier releases, and by the one of the commit under test, against this runtime |
| [`tools/`](#tools) | No script: the package `aws.tools`, in Blood, which `check-surface.sh`, `check-models-update.sh`, `check-generator-compat.sh --coverage` and `crt-pins.sh` run. New in 1.5.0 |
| [`crt-pins.sh`](#crt-pins) | Writes the table of the CRT that `baws doctor` carries. New in 1.1.0 |
| [`install-baws.sh`, `install-baws.ps1`](#install-baws) | Install `baws` from the program a release carries, without Blood and without a clone. New in 1.1.0 |
| [`check-install-baws.sh`](#check-install-baws) | Checks `install-baws.sh` against releases made up in a temporary directory. New in 1.1.0 |
| [`check-install-baws-ps1.sh`](#check-install-baws-ps1) | Checks `install-baws.ps1` with `pwsh`, the same way. New in 1.1.0 |
| [`package-baws.sh`](#package-baws) | Names a built `baws` as a release carries it, and gives its SHA-256. New in 1.1.0 |
| [`check-baws-runs.sh`](#check-baws-runs) | Runs a built `baws` where there is nothing, and holds its version against the checkout or a tag. New in 1.1.0 |
| [`brew-formula.sh`](#brew-formula) | Writes the Homebrew formula of `baws` from the `SHA256SUMS` of a release. New in 1.1.0 |
| [`check-brew-formula.sh`](#check-brew-formula) | Checks `brew-formula.sh` on sums made up for it. New in 1.1.0 |
| [`keep-schedules.sh`](#keep-schedules) | Enables every scheduled workflow, so that GitHub does not switch the schedules of a quiet repository off for good. Run weekly, and at every push to the default branch. New in 1.7.0 |
| [`rerun-unstarted.sh`](#rerun-unstarted) | Runs the failed jobs of a run again when a runner was all that was missing, at most four times. Run by a workflow whenever a run ends. New in 1.7.0 |
| [`prepare-release.sh`](#prepare-release) | Sets the version of the next release in a checkout, and says whether a checkout is ready to be released as a version. New in 1.7.0 |
| [`release.sh`](#release) | Publishes a release from the head of the default branch: the steps of the workflow "Release". New in 1.7.0 |
| [`verify-release.sh`](#verify-release) | Looks at a published release as somebody who installs it does, and keeps one issue about what fails. Run by a workflow when the release workflow has ended. New in 1.7.0 |

[Compatibility](/project/compatibility#covered) says which of these scripts keep their names,
options and exit statuses from one release to the next. What a script prints is not kept.

## `build-crt.sh` {#build-crt}

```sh
scripts/build-crt.sh            # fetch the pinned sources, build, install
CRT_JOBS=8 scripts/build-crt.sh # parallelism (default: number of CPUs)
```

Builds the C libraries that the package `aws.crt` binds, as static libraries, into `aws/crt/vendor`:
headers in `include/`, archives in `lib/`. Blood lets a package name directories inside itself and
under a few system trees, and nothing else: this is the one inside. The directory is not checked in.

It needs `git`, `cmake` 3.15 or newer, `ninja` or `make`, and a C compiler. It needs neither Go nor
Perl. It takes {{ $facts.measured.timings.build_crt }}, once.

On Windows it runs in Git Bash and leaves the generator to CMake, which takes Visual Studio's: that
one finds the compiler itself. Seven of the libraries below are built there. The CRT uses Windows's
own TLS and cryptography, so s2n-tls and AWS-LC are left out.

The libraries it builds. Each is pinned by its tag and by the commit that tag named when it was pinned
here:

<table>
  <thead><tr><th>Library</th><th>Tag</th><th>Commit</th></tr></thead>
  <tbody>
    <tr v-for="lib in $facts.crt" :key="lib.name">
      <td><a :href="lib.repository" target="_blank" rel="noreferrer">{{ lib.name }}</a></td>
      <td><code>{{ lib.tag }}</code></td>
      <td><a :href="lib.repository + '/commit/' + lib.commit" target="_blank" rel="noreferrer"><code>{{ lib.commit.slice(0, 12) }}</code></a></td>
    </tr>
  </tbody>
</table>

[Compatibility](/project/compatibility#crt-releases) has the same table for every release, and says
what a release promises about these libraries.

A tag can be moved, and this is the code that speaks TLS and signs requests. So after it has fetched a
tag, the script compares the commit it got with the pinned one, and builds nothing from a checkout that
differs. To move to another release, change the tag and the commit together; the comment above the
table in the script shows the `git ls-remote` that prints the commit of a tag.

The sources are built as they are released, but for the patches in `aws/crt/patches`. Those in the
directory of a library's name are applied to its sources, in the order of their names, after the
commit was compared; a patch that does not apply stops the build. So does anything in
`aws/crt/patches` that nothing would apply: a directory that is not named like a library of the
table, or a file that is not a `.patch`. Each patch says in its head why it is there and when to drop
it. There is one,
<SourceLink path="aws/crt/patches/aws-c-http/shutdown-without-a-stream.patch" />: a line without
which a peer can end the process, as [The C shim](/reference/shim#answered-early) tells.

A second run builds only what is out of date. A library is built again, from nothing, when its pin,
its patches or its options, those of a library built before it, the compiler `CC` names, `CRT_CFLAGS`
or `CRT_BUILD_TYPE` are no longer what its installed copy was built from.

`CRT_PREFIX` and `CRT_CFLAGS` build a second copy elsewhere, for example one that ThreadSanitizer can
see into:

```sh
CRT_PREFIX=/tmp/crt-tsan CRT_CFLAGS=-fsanitize=thread CC=clang scripts/build-crt.sh
```

Sources and build trees go to `CRT_WORK_DIR`, `~/.cache/blood-aws/crt` by default. One build at a
time uses that directory: a second one that is started meanwhile says so and stops.

It can also say what it would build:

```sh
scripts/build-crt.sh --pins     # print the table of what is built, and build nothing
```

`--pins` prints one line for each library, `name|repository|tag|commit`, in the order they are
built. `package-crt.sh` writes those lines into the manifest of an archive, and
`install-crt.sh --vendor` compares an archive with them.

The build also copies the licence and notice files of each library into `licenses/NAME`, beside
`include/` and `lib/`, with those of the code a library bundles and compiles in. When the directory
holds a `MANIFEST.txt` whose first line is `blood-aws-crt-manifest: 1`, and no `.built-NAME` file,
it was filled from an archive by `install-crt.sh --vendor`: the script then clears it and builds
all of it. Any other `MANIFEST.txt`, or one beside a build, stops it with status 1 and nothing is
deleted.

## `install-crt.sh` {#install-crt}

```sh
scripts/build-crt.sh && sudo scripts/install-crt.sh
sudo scripts/install-crt.sh --remove
```

Copies the build of `build-crt.sh` to `/usr/local/include/blood-aws-crt` and
`/usr/local/lib/blood-aws-crt`, replacing what is there. A program that
[depends on `aws.crt` from Git](/guide/your-project) needs it: a fetched package holds only what its
repository holds, and these are the two directories outside itself that `aws/crt/package.blood` names.
They are directories of their own because the headers of AWS-LC are named like OpenSSL's.

Work on this workspace does not need it. `aws/crt/vendor` is named first, so the workspace builds
against its own copy even when another one is installed.

The headers and the archives are copied next to their place. Then the install that is there is moved
aside, the copies are moved in, and the old one is deleted last, so a run that is interrupted leaves
the install that was there, both directories of it. They are made readable by everyone, whatever
`umask` root has.

`CRT_PREFIX` names another build to copy. Write it after `sudo`, which does not hand the variables of
your shell to the command it runs:

```sh
sudo CRT_PREFIX=/tmp/crt-debug scripts/install-crt.sh
```

### From the archive of a release {#install-crt-prebuilt}

Everything from
here to the end of this section is new there. Copying a build of this machine, above, stays the
default and works as before.

```sh
scripts/install-crt.sh --prebuilt --version vX.Y.Z [--vendor] [--from DIR] [--sha256 HEX]
                       [--attestation auto|require|skip] [--source-digest COMMIT]
scripts/install-crt.sh --provenance FILE --version vX.Y.Z [--source-digest COMMIT]
scripts/install-crt.sh --remove
```

`--prebuilt` fetches `blood-aws-crt-VERSION-PLATFORM.tar.gz` from the release `VERSION` of this
repository, checks it, and installs it in the same two directories. `PLATFORM` is `linux-x86_64`,
`linux-arm64`, `macos-arm64` or `windows-x86_64`. [`package-crt.sh`](#package-crt) makes the archive
and the workflow [`release-crt.yml`](/project/contributing#release-crt) attaches it.
[In a project of your own](/guide/your-project#crt-archive) is the page for a user. This one lists
every option.

The mode reads no other file of the repository. The script alone is enough, as a file or on the
standard input of `sh`:

```sh
sh install-crt.sh --prebuilt --version v2.1.0
sh -s -- --prebuilt --version v2.1.0 < install-crt.sh
```

| Option | What it does |
|---|---|
| `--version TAG` | The tag of the release, `v2.1.0` or `v2.1.0-rc.1`. Required, and not guessed |
| `--attestation auto` | The default. The build provenance is checked when `gh` is installed and `gh auth status` succeeds. Otherwise the install goes ahead on the SHA-256 alone |
| `--attestation require` | Stops when the provenance cannot be checked |
| `--attestation skip` | Never asks GitHub |
| `--source-digest COMMIT` | Also asks that the tag was this commit, 40 hexadecimal digits, when the archive was built. Makes the provenance check required. Refused together with `--attestation skip` |
| `--sha256 HEX` | The SHA-256 the archive has to have, 64 hexadecimal digits. `SHA256SUMS` is then not read |
| `--from DIR` | Takes the archive and `SHA256SUMS` from a directory of this machine in place of the release: for a machine without a network, and for the checks of this repository |
| `--vendor` | Unpacks into `aws/crt/vendor` of the clone in place of `/usr/local`: see [below](#install-crt-vendor) |

The checks, in order. Each one that fails stops the script, and nothing is installed. The status is
1, except where no archive fits: a release without `SHA256SUMS` or without an archive for this
system, and the system check (5), end with status 3:

1. **The SHA-256.** The archive has the sum that `SHA256SUMS` of the release gives it, or the one
   given with `--sha256`. The download is HTTPS only, with a bound on its size, and `curl` does not
   read `~/.curlrc`.
2. **The build provenance.** `gh attestation verify` is run with `--repo`, with `--signer-workflow`
   naming `.github/workflows/release-crt.yml` of this repository, with
   `--source-ref refs/tags/VERSION` and with `--deny-self-hosted-runners`, and with
   `--source-digest` when one was given. When `gh` does not confirm it the script stops: it says
   that GitHub has no such proof where `gh` found no attestation, and that the archive could not
   be verified for any other failure, one that could not reach GitHub among them.
3. **The shape of the archive.** At most 64 MiB, at most 200 MiB unpacked, at most 2,000 entries.
   Only plain files, under the archive's own directory, with names of letters, digits, `.`, `_`,
   `+`, `-` and `/`. No link, no device, no name through `..`, no name twice. From 1.1.0 the
   archive also has to be what `package-crt.sh` writes and no more: one gzip member whose
   checksum holds (`gzip -t`), with nothing behind it, and a ustar archive that ends where the
   entries `tar` lists end, with zeros and nothing else from there on. An archive that hides
   bytes from `tar` (a second gzip member, an entry behind the end, a stream cut short or
   changed) is refused as `is not a gzipped tar archive`, with status 1. A release's archives
   are not affected. One thing the script does not tell apart: a gzip member that holds nothing,
   in front of the one that holds the archive, which adds no byte to what is read.
   [`baws crt install`](/reference/baws#crt-checks) refuses that too.
4. **The manifest.** `MANIFEST.txt` names this version and this platform. Every unpacked file is a
   header, a library or a licence file, is listed in the manifest with its SHA-256, and has that
   sum. The manifest lists no other file.
5. **The system.** On Linux the libc is glibc, and not older than `glibc-min` of the manifest. On
   macOS the system is not older than `macos-min`.

When the provenance was not checked, the script says so on standard error, and the last line it
prints starts with `BUILD PROVENANCE: NOT CHECKED`, followed by the reason and by what to do to
check it.

**How root comes into it.** Run it without `sudo` in front. Everything above happens as you, in a
temporary directory of mode `0700`. Then one command is run through `sudo`: `/bin/sh`, with an empty
environment, a fixed `PATH` and a text that is written in the script. It takes the prepared
directory and the two places as arguments, copies, sets owner and modes, and moves into place. The
script itself is never run again as root. That command copies into directories it has just made
itself (`mktemp -d`), never into a name that could be told beforehand. `sudo` is not used when you
are root, or where both places are yours to replace: the directory each is in is yours to write,
and so is the place itself if it is there. `--remove` goes the same way.

What is installed is root's when it was installed through `sudo` or as root; otherwise it is yours.
Directories are `0755` and files `0644`, whatever the `umask` and whatever modes the archive gives.
The line that ends an install says whose the two directories are. A warning follows when
`/usr/local/include` or `/usr/local/lib` does not belong to root or can be written by its group or
by everybody, as with Homebrew on an Intel Mac or Debian's `root:staff` `/usr/local`: whoever can
write there can replace what every build on the machine links, whoever owns the files. Beside the
libraries, `/usr/local/lib/blood-aws-crt` now also holds `licenses/`, the licence and notice files
of each library, and, after an install from an archive, `MANIFEST.txt`. A copy of a build of this
machine carries `licenses/` too, and no manifest.

`--provenance FILE` does check 2 alone, on any archive of that release whatever system it is for,
and installs nothing. It needs `gh`. The release workflow asks it about each archive before it
attaches them.

`CRT_REPOSITORY` names another repository than `guizmaii-opensource/blood-aws` to take the release
and the provenance from. `CRT_INSTALL_ROOT` is a directory to install under, as `DESTDIR` is, for a
look at what would be installed: Blood finds nothing there.

| Status | Meaning |
|---|---|
| 0 | Installed, removed or verified |
| 1 | Refused or failed. Nothing was installed |
| 2 | Called wrongly: an unknown option, no `--version`, a version that is none, a digest of the wrong length |
| 3 | No archive fits: another system or processor, a libc that is not glibc, a glibc or a macOS that is too old, a release without archives. Build from source |

Run against `v0.6.0`, which carries no archive, it ends with status 3:

```text
install-crt.sh: the release v0.6.0 of guizmaii-opensource/blood-aws has no SHA256SUMS: it carries no archives of the CRT.
install-crt.sh: nothing was installed. Build the CRT from source instead, in a clone of the release:
    scripts/build-crt.sh && sudo scripts/install-crt.sh
```

### Into a clone, with `--vendor` {#install-crt-vendor}

```sh
scripts/install-crt.sh --prebuilt --version v2.1.0 --vendor
```

The archive, checked as above, is unpacked into `aws/crt/vendor` of the checkout the script is in,
in place of `scripts/build-crt.sh`. Nothing leaves the clone, and nothing needs `sudo`, CMake or a
C build. It works on Linux, macOS and Windows, and on Windows it is the only form of `--prebuilt`.
It is run as the file of that clone, not from the standard input of `sh`.

It refuses, with status 1:

- **An archive of other libraries than the checkout pins.** Every library the manifest names has to
  be, at that tag and that commit, a line of `scripts/build-crt.sh --pins`, and the patches the
  manifest names have to be the files of `aws/crt/patches`, byte for byte. Otherwise `aws/crt/shim.c`
  of the checkout would be compiled against the headers of other versions. Check out the tag of the
  archive, or build.
- **A vendor directory that holds a build of this machine.** Remove it first:
  `rm -rf aws/crt/vendor`.
- **A vendor directory that is a symbolic link.** The script would replace the link, not fill what
  it points to, and does not look behind it for a build. Remove the link first.

That `shim.c` of the checkout is not the one of the tag is not refused: it is the usual state of a
clone between two releases, and the script says it in one line.

`aws/crt/vendor` is replaced whole, by `include/`, `lib/`, `licenses/` and `MANIFEST.txt` of the
archive. A later `scripts/build-crt.sh` finds the manifest, clears the directory and builds all of
it.

### On Windows {#install-crt-windows}

In Git Bash, two forms exist: `--prebuilt` with `--vendor`, and `--provenance`. Every other form,
the copy of a build and `--remove` included, is refused with status 1. Nothing is installed outside
a clone there, because a program that depends on `aws.crt` from Git cannot link on Windows wherever
the libraries are put. Blood, as of 0.0.25, resolves `/usr/local/include/blood-aws-crt` to the drive, no
longer counts it among the system directories a package may name, and stops with
`include directory C:/usr/local/include/blood-aws-crt resolves outside package root`. It was not
tried again on 0.0.26.

## `package-crt.sh` {#package-crt}

```sh
scripts/package-crt.sh v2.1.0 OUT            # pack aws/crt/vendor (or $CRT_PREFIX) as it is
scripts/package-crt.sh --build v2.1.0 OUT    # build the way a release does, then pack
```

Packs a built CRT into the archive that `install-crt.sh --prebuilt` installs. It writes
`OUT/blood-aws-crt-VERSION-PLATFORM.tar.gz` for the machine it runs on and, over every archive `OUT`
then holds, `OUT/SHA256SUMS`. One archive holds, in a directory of its name:

| Entry | What it is |
|---|---|
| `include/` | The headers, as `build-crt.sh` installed them |
| `lib/` | The static libraries: `lib*.a`, on Windows `*.lib` |
| `licenses/NAME/` | The licence and notice files of each library, and under their own paths those of the code it bundles. A licence that refers to a file that is not packed stops the script |
| `MANIFEST.txt` | What the archive was built from |

The manifest records the version and the platform, the commit of this repository, how it was
packed, and in CI the workflow and the runner's image. It records the SHA-256 of
`scripts/build-crt.sh` and of `aws/crt/shim.c`, each library with its tag, commit and repository,
the SHA-256 of each patch, and the compiler and flags each library was built with. On Linux it
records the glibc it was built on and `glibc-min`, the oldest glibc that has every function the
libraries call, with the function that sets it. On macOS it records `macos-min`. Last comes the
SHA-256 of every file.

`--build` builds in a place of its own, `CRT_ARCHIVE_DIR`, `~/.cache/blood-aws/crt-archive` by
default. It takes the directory of the build out of the file names the compiler writes into the
objects, and on macOS it builds for macOS 15.0 unless `MACOSX_DEPLOYMENT_TARGET` says otherwise.

What is the same from one run to the next:

- The archive of a given build is: names in order, one date, that of the commit, and no owner.
- Two `--build` runs on Linux with the same compiler give the same bytes. That was checked.
- Another compiler, or another version of it or of the system's headers, gives other objects. The
  manifest says which were used.
- On macOS the same is meant and was not checked.
- On Windows nothing is done for it: MSVC writes the paths and times of the build into the objects.

It needs `git`, `tar`, `gzip`, and `sha256sum` or `shasum`. On Linux it needs `nm` and `objdump`
too. `--build` needs what `build-crt.sh` needs.

## `check-prebuilt.sh` {#check-prebuilt}

```sh
scripts/package-crt.sh v2.1.0 OUT
scripts/check-prebuilt.sh OUT v2.1.0                # the installer, into scratch directories
scripts/check-prebuilt.sh --install OUT v2.1.0      # and the archive under /usr/local, for real
scripts/check-prebuilt.sh --install OUT v2.1.0 github:OWNER/NAME COMMIT
scripts/check-prebuilt.sh --baws PROGRAM [--install] OUT v2.1.0   # the same, for a built baws
```

Checks the archive that `package-crt.sh` made for this machine, and the installer that takes it.
Without `--install` nothing outside a temporary directory is touched: every install goes into a
directory of its own, or with `--vendor` into a scratch copy of what the installer reads of the
checkout.

- **What the installer has to refuse**, and that it then leaves nothing: an archive or sums that
  were changed, another sum given with `--sha256`, a file outside the archive's directory, an
  absolute name, a name through `..`, a symbolic link, a hard link, a pipe, too many bytes or too
  many files, a manifest that does not list a file or lists another sum, another version, a newer
  system than this one, a directory without an archive, a version that is none. And what `tar`
  and `gzip` pass over without a word: a checksum that does not hold, bytes behind the gzip
  stream, a tar cut into two gzip members, a second member with an entry of its own, a tar
  without its end or with half of it, an entry or other bytes behind its end; a manifest or sums
  whose lines end as Windows ends them. The archives the check packs are ustar, as a release's.
- **Provenance.** `gh` is played by a script. What is checked is what the installer asks it and
  does with its answer, not GitHub: a `gh` that is not there, one that is not logged in, one that
  finds nothing, one that verifies, and the last line in capitals when nothing was checked.
- **`--vendor`.** The directory becomes what the archive holds and nothing else. A directory with a
  build of the machine, an archive of other pins or other patches, and the script on the standard
  input of `sh` are refused.
- **What a good install leaves.** The bytes of the archive, file for file, as `0755` directories and
  `0644` files. Nothing of an interrupted install beside it. `--remove` takes it all away.

On Windows the installer has `--vendor` and nothing else, so every attempt is made with it.

With `--install`, which is not for Windows, the archive is then installed for real under
`/usr/local`, through `sudo` where needed. The CRT that is installed there is replaced for the time
of the check. [`check-consumer.sh`](#check-consumer), with the arguments that follow the version,
builds and runs a program outside the workspace on the archive. Afterwards what was installed
before is put back, or the archive is removed again. CI passes `--install`.

*New in 1.1.0.* With `--baws PROGRAM` every attempt is made with
[`baws crt install`, `crt verify` and `crt remove`](/reference/baws#crt) in place of the script,
and has to end with the same status and the same words behind the name of the program. The
archives the check packs are then packed as ustar, as a release's are: `baws` reads no other
format. What only the script has is left out and said in a line each: copying a build of the
clone under `/usr/local`, `CRT_PREFIX`, and the script on the standard input of `sh`. In their
place `--vendor` outside a clone and without a version are tried. Without the option the check is
what it was. CI runs both.

*New in 1.1.0.* Until `--install` gets to its install, the check looks after every attempt at what
`/usr/local/include/blood-aws-crt` and `/usr/local/lib/blood-aws-crt` hold, name by name with sizes
and times, and ends at once with status 1 when that is not what it was at the start: an attempt
that installed there, where every one has a directory of the check to install into, would
otherwise replace the CRT of the machine without a word when the check is run as root.

## `check-consumer.sh` {#check-consumer}

```sh
scripts/check-consumer.sh
```

Checks that a program outside this workspace can depend on the packages the way a user would. It
commits the tracked files of the checkout to a repository in a scratch directory, tags it, makes a
program with `blood new`, and adds the runtime, the binding to the CRT and the SQS client with
`blood pkg add`: first without capabilities, which Blood has to refuse while naming them, then with.
The program is checked, built and run with made-up credentials against a local port nothing listens
on, so it gets as far as a signed request and a refused connection.

The scratch repository is made with SHA-1 object ids whatever Git's default is on the machine: Blood
{{ $facts.blood_version }} reads commit ids of forty hexadecimal digits and finds no revision in a
repository with SHA-256 ids.

The program pins the Blood that `workspace.blood` pins, as a project of your own would. Without a pin
it would be checked by whichever Blood is the default on the machine. To check an older release with
the Blood it was written for, say which one: `BLOOD_TOOLCHAIN=0.0.19 scripts/check-consumer.sh ...`.

```sh
scripts/check-consumer.sh github:OWNER/NAME COMMIT
```

With a repository and the full id of one of its commits, the packages are fetched from there instead
of from a scratch copy, which is what a user's `blood pkg add` does. CI runs the script both ways on
every push, the second time with the pushed commit as GitHub serves it.

```sh
scripts/check-consumer.sh github:OWNER/NAME TAG
```

Anything that is not forty hexadecimal digits is taken for a tag. CI runs the script this way when a
tag is pushed, so the command the documentation gives for a release is run against that release.

In every form it needs the CRT that `install-crt.sh` installs.

## `telemetry.sh` {#telemetry}

*New in 1.4.0.*

```sh
scripts/telemetry.sh pkg fetch
scripts/telemetry.sh check
scripts/telemetry.sh test otel metrics example
scripts/telemetry.sh build telemetry.example.main -o telemetry-example
scripts/telemetry.sh
```

Runs `blood` with the arguments it is given in `telemetry/`, [the second
workspace](/project/contributing#telemetry-workspace), where `aws.otel`, `aws.metrics` and the
program of the guide's page on telemetry live. Before that it makes `telemetry/aws` anew: a copy
of the runtime and of the packages of `aws/` that `telemetry/workspace.blood` names as members
(`aws/crt` and the clients the program calls), and of `blood-lint.json`. Both are ignored by git.
Without arguments it only copies.

Of the runtime it copies the files `aws/*.blood`. Of each other member it copies what git tracks
in its directory and what git neither tracks nor ignores, as it stands in the working tree: a new
file that is not added yet goes along, and what `.gitignore` names does not, so the leftovers of
a build (`aws/crt/vendor.new.*`, `aws/crt/vendor.old.*`, a `*.log`) stay out. In a tree that is no
git checkout it copies the whole directory of a member, less `vendor*`. The CRT of
`aws/crt/vendor`, which git ignores and the program links, is the exception: when there is one,
it is put into the copy as hard links (`cp -Rl`), which takes neither time nor room, and copied
only where the file system makes no such links. The sources are copied at every run, whether one
changed or not: a copy made anew cannot hold a file that is gone from `aws/`.

The copy is there because Blood {{ $facts.blood_version }} takes a package of the same repository
only from inside the workspace, and the root workspace cannot hold packages that depend on
Blood's own, which are fetched: the comment at the top of the script has the three refusals. A
path given to `-o` is taken from `telemetry/`, where the command runs. The script fails when the
two `workspace.blood` files pin different toolchains. Its exit status is that of `blood`.

## `check-telemetry.sh` {#check-telemetry}

*New in 1.4.0.*

```sh
scripts/check-telemetry.sh
OTELCOL=/path/to/otelcol scripts/check-telemetry.sh
scripts/check-telemetry.sh --no-collector
```

Checks the telemetry workspace with the runtime of the checkout, through `telemetry.sh`:
`blood pkg fetch`, which is the one step that needs a network, and only while the package
cache does not hold Blood's `otel`, `metrics`, `http` and `proto` as `telemetry/package.lock` pins them,
and which has to leave that lock as it was: where the fetch changed it, the script shows the
change, puts the file back as it was, says so, and fails;
`blood check`; `blood lint`, which has to end with `ok: 0 lint findings`; `blood test` of the two
packages and of the program; `blood build telemetry.example.main`; and one run of that program
through [`telemetry-stand-ins.py`](#telemetry-stand-ins). It needs the CRT, in `aws/crt/vendor` or
installed, and `python3`. CI runs it in the job "Telemetry workspace".

*New in 1.5.0.* It then runs the program against the OpenTelemetry Collector itself, through
`telemetry-stand-ins.py --collector`. The Collector is the program `OTELCOL` names, or, without
that variable, the pinned release that [`fetch-otelcol.sh`](#fetch-otelcol) fetches from
github.com into a scratch directory, about 50 MB, which is the second step that needs a network.
That script has a pin for Linux on x86-64 alone: on another system the check fails at this step
unless `OTELCOL` names a Collector that is installed, or `--no-collector` says to leave the step
out, which the last line then says. The option and the variable are those of a check of the
repository: [the promise](/project/compatibility) covers the scripts a program's author runs, and
this is none of them.

*New in 1.6.0.* The tests are those of three packages, `aws.otlp` with them, and the program
does two things more in every run, which the same steps check: it sends its metrics over OTLP,
and it asks AWS X-Ray for its sampling rules, which the stand-in for SQS answers. The Collector
has to take the metrics, as protobuf and as JSON, and to write them out. No step was added, and
the job of CI is the one it was.

*New in 1.7.0.* The Collector is given the program four times in place of two: as protobuf and
as JSON as before, then as protobuf with `OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE=delta`
and as JSON with `lowmemory`. In the last two it has to write the sum and the histogram out as
[deltas](/guide/telemetry#otlp-deltas), with the same two tries and the same one call, which
is what a first export of deltas carries.

## `telemetry-stand-ins.py` {#telemetry-stand-ins}

*New in 1.4.0.*

```sh
scripts/telemetry-stand-ins.py PROGRAM
scripts/telemetry-stand-ins.py --collector OTELCOL PROGRAM
```

Starts two servers on ports of the machine that the system picks, runs `PROGRAM`, the built
`telemetry.example.main`, once against them with made-up credentials, and checks what each
received. One answers as Amazon SQS: a 500 `InternalFailure` first, which the retry layer gets
past, then two queues. The other takes what is posted to `/v1/traces`, as a collector takes spans
over OTLP/HTTP, here as JSON.

What has to hold: the two requests are tries 1 and 2 of one call, each signed with `traceparent`
among the signed headers, with one `traceparent`, the same on both, and no other trace header; one
export of two spans of one trace, the span of the program and under it the CLIENT span
`SQS.ListQueues`, whose trace and span ids are the ones the requests carried, with `rpc.system`,
`rpc.service`, `rpc.method`, `cloud.region`, the status and the request id of the answer, no
error, and one `blood_aws.attempt` event a try, numbered 1 and 2; and the lines the program prints, with the metrics of
one call that took two tries. Each stand-in answers every connection on a thread of its own
(`ThreadingHTTPServer`), and gives up a connection that says nothing for 30 seconds. Neither
stand-in is the real thing: what Amazon SQS, AWS X-Ray or a
collector make of what the program sends, [nothing here shows](/project/limits#telemetry).

*New in 1.5.0.* With `--collector OTELCOL`, the second server is not started: `OTELCOL`, the
`otelcol` of a release of the OpenTelemetry Collector, is, with a configuration this script
writes into a scratch directory: an OTLP/HTTP receiver on a port of this machine, a `file`
exporter that writes each batch of spans it accepted as one line of OTLP/JSON, and no port of
its own telemetry. The program is run twice, sending protobuf (`http/protobuf`) and then JSON
(`http/json`), each time against the stand-in for SQS. What has to hold is what holds above,
read from what the Collector wrote out and not from what the program sent: two spans of one
trace from the resource `blood-aws-example`, the CLIENT span `SQS.ListQueues` under the span of
the program, its trace and span ids those of the `traceparent` the stand-in for SQS saw, the
attributes, and the `blood_aws.attempt` events. Then the Collector scrapes the metrics the program
printed, which this script serves on one more port, with its `prometheus` receiver, and the
counter of the two tries and the histogram of the one call have to be in what it read. A
Collector that does not listen, write or scrape within 30 seconds fails the run, with the end of
what it logged. The Collector is ended and the scratch directory removed whatever the outcome.

*New in 1.6.0.* The server that answers as Amazon SQS answers as AWS X-Ray too, where the
program asks for its sampling rules (`POST /GetSamplingRules`): with the `Default` rule and one
that names the service of the program and records everything. And the second server takes what
is posted to `/v1/metrics` as well. What has to hold besides: one request for the rules, signed
for `xray`, with no trace header, that is no span and no count among the calls of the program;
the lines `sampling by 2 rules of AWS X-Ray` and
`the trace is recorded, by the rule example-queues`; and one export of two metrics from the
resource of the program, made by `blood-aws`: `aws_call_attempts_total`, a sum that is
cumulative and monotonic, with the value 2 for `SQS` `ListQueues`, and
`aws_call_duration_seconds`, a cumulative histogram in seconds that counted one call in one
more bucket than it has bounds, each point with a start and a time; and no
`aws_call_errors_total`. With `--collector`, the Collector gets a second pipeline, from its
OTLP receiver to a `file` exporter of its own, and the same has to hold of the metrics it took
and wrote out, for the run that sent protobuf and for the one that sent JSON. The stand-in is
never asked for sampling targets: the program ends before a report is due.

The exit status is 0, 1 when a check fails or the program or the Collector does, 2 for a wrong
command line. It needs Python 3.8 or later and nothing outside its standard library.

## `fetch-otelcol.sh` {#fetch-otelcol}

*New in 1.5.0.*

```sh
scripts/fetch-otelcol.sh DIR
```

Fetches `otelcol`, the core distribution of the OpenTelemetry Collector, of the release the
script pins, from the assets of
[opentelemetry-collector-releases](https://github.com/open-telemetry/opentelemetry-collector-releases)
on github.com, over HTTPS; holds the archive against the SHA-256 the script carries; and only
then unpacks the one file `otelcol` into `DIR`, and prints its path. An archive with another sum
is not unpacked.

The pin is for Linux on x86-64, where CI runs it. The release carries no file of sums beside its
archives, so the sum was taken from the archive as GitHub served it on the day the pin was
written, when the program in it was run: it says that the archive is still that one, not who
built it. On another system the script ends with status 3; name a Collector that is installed
to the check with `OTELCOL`. The exit status is otherwise 0, 1 when the archive could not be
fetched or is another, 2 for a wrong command line. It needs `curl`, `tar`, and `sha256sum` or
`shasum`.

## `check-consumer-telemetry.sh` {#check-consumer-telemetry}

*New in 1.4.0.*

```sh
scripts/check-consumer-telemetry.sh
scripts/check-consumer-telemetry.sh github:OWNER/NAME COMMIT
scripts/check-consumer-telemetry.sh github:OWNER/NAME TAG
```

[`check-consumer.sh`](#check-consumer) for the packages of `telemetry/`, with the same three
forms and the same scratch repository. Without arguments that repository holds the files git
tracks in the checkout, each as it stands in the working tree: a change to a tracked file is in
it whether it is committed or not, a file that is not tracked is not, and a tracked file that is
deleted but still in the index fails the script, as does any other failure of the copying.

*From 1.5.0* the packages are added by [`baws add otel metrics`](/reference/baws#add-telemetry),
with a `baws` the script builds from the checkout and tells the repository (`--repository`, and
`--tag` or `--rev`). In a program `blood new` just made, with no dependency and no grant:

1. `baws add otel metrics --dry-run` has to name [the three grants of the
   guide](/guide/telemetry#otel), which is what Blood asks for, and to change no file.
2. `baws add otel metrics`, that one command, has to leave a `package.blood` with the three
   grants, and no other, and with Blood's `tls`, `http`, `otel`, `otel.http` and `metrics`, the runtime, `aws.otel` and `aws.metrics` among
   its `deps`. So it shows that the two packages are found in a directory that is no member of
   the root workspace, and that the runtime they depend on is the one of the same commit.
3. A program that provides `aws.otel.Tracing` and `aws.metrics.Recorded` is checked, built and
   run on that alone: no CRT is linked and no client added.
4. The command is run again, and `package.blood` and `package.lock` have to stay byte for byte.
5. With the binding and the SQS client added by `blood pkg add`, the program of 1.4.0's check,
   which calls a service, is checked, built and run against a local port nothing listens on: it
   has to make one span `SQS.ListQueues`, count one call that failed with `ConnectionError`, and
   end with that error.

*From 1.6.0*, between steps 4 and 5: `baws add otlp xray_sampler` has to add `aws.otlp`,
`aws.xray` and `aws.xray_sampler` to the project, which has the runtime by then, and to leave
its three grants three. A program that makes an exporter of metrics from the environment and
provides `aws.xray_sampler.Sampler.Live` over `aws.Call.Offline` is then checked, built and
run: it has to name the address of the collector with `/v1/metrics` added, and, with no rules
to be had, to record its first request by the default; it also calls `export`, which sends
nothing for a registry without a series. And after step 5: `baws add otlp`, alone, in a second
new project has to write the three grants and add Blood's `tls`, `http`, `otel`, `otel.http` and `metrics` and `aws.otlp`,
and no runtime, on which `aws.otlp` does not depend; a program that counts something and calls
`export` there is checked, built and run against a local port nothing listens on, and has to
say that its one metric did not arrive. A file git does not track is not in
the scratch repository, so a package that is new has to be added to the index (`git add`)
before this check sees it.

Blood's own packages come from Blood's repository on GitHub unless the package cache holds them,
in every form. It needs the CRT that `install-crt.sh` installs. CI runs it as it runs
`check-consumer.sh`.

## `check-real-aws.sh` {#check-real-aws}

```sh
scripts/check-real-aws.sh           # builds examples.list.main, then runs it
scripts/check-real-aws.sh BINARY    # runs one that is already built
```

Sends one `ListQueues` to the real Amazon SQS in `us-east-1`, signed with the example credentials of
AWS's documentation, and expects AWS's own refusal: `UnrecognizedClientException`, with status 403.
That is as far as a machine without credentials of AWS gets, and it is a real exchange all the same: the
name is resolved, TLS is negotiated and the certificate verified against the trust store of the
machine, the request is in a form the service reads, and its error is decoded. No other check sends
a request of the library off the machine, or verifies a certificate against the system's trust
store: the examples talk to AWS Emulator, which brings a certificate authority of its own.

It depends on the network, so it tries three times before it fails. A proxy and a CA bundle are taken
from the environment, `HTTPS_PROXY` and `AWS_CA_BUNDLE`, as by any program of this library; the
switches for FIPS and dual-stack endpoints are not, so that the host named above is the one that
answers. CI runs it on every platform.

## `check-lambda.sh` {#check-lambda}

*New in 1.3.0.*

```sh
scripts/check-lambda.sh             # the function for this machine's processor
scripts/check-lambda.sh --arm64     # on x86-64: the function for arm64 as well, or fail
```

Runs a function written with [`aws.lambda_runtime`](/guide/lambda) the way AWS Lambda runs one,
as far as that goes without an account: under `aws-lambda-rie`, the emulator of the Lambda
Runtime API that [AWS publishes](https://github.com/aws/aws-lambda-runtime-interface-emulator).
The function is <SourceLink path="examples/lambda_function" />. The script builds `baws`, has
[`baws lambda package`](/reference/baws#lambda) write the archive, unpacks it with `unzip`, checks
that it holds one program named `bootstrap` with the mode 0755 that asks for no dynamic loader,
and starts the emulator on that program, directly: no Docker and no image. Then it sends events
to the emulator the way `aws lambda invoke` would, and holds each answer against what the function
has to say:

| What is sent | What has to come back |
|---|---|
| An event of an HTTP API, with a name in its query | Status 200 and a greeting by that name, with the id of the invocation and a time left that is not 0 |
| The same for the path the handler fails | The error of that invocation, with the handler's code as `errorType` |
| An event that is no HTTP request | The error of that invocation, `InvalidEvent` |
| An event of an HTTP API of 8,518 bytes, then one of 1,000,518 bytes | Status 200 and the event's name, byte for byte: the emulator sends an event over about 2 KB in chunks |
| An event of an HTTP API again | Status 200: the function went on, and the six events were answered by one process |
| A SIGTERM, to the function while it waits | The function ends with the status 0, as the emulator's log says it |
| An event, to a function started without the variable it needs | The failure to start, with its type and its message |
| *New in 1.4.0.* An event, to the function set to [stream its answer](/guide/lambda#streaming) (`GREETING_MODE=stream`) | The head of an HTTP answer as JSON, eight bytes of 0, and the greeting: the emulator takes the streamed answer and hands it over whole |
| The same for the path the handler fails before it writes | The error of that invocation |
| The same for the path the handler fails after its first bytes | Those bytes and no more. The emulator says nothing of the trailers the stream ends with |
| An event again | The greeting, streamed: the connection is in order after a stream that ended with trailers |

| *New in 1.7.0.* Two events, to the function set to be [an internal extension of itself](/guide/lambda#after) (`GREETING_MODE=after`) | Both greetings, from one process. The log of the emulator, which is started at the level `info` for this, has to say that it registered `greeter-after` as an internal extension for `INVOKE`, and has to have the line the function writes after each answer before the `END` of that invocation |

That it is one process, and the SIGTERM, need a `pgrep` to find the function with, and are left
out without one. The SIGTERM is the script's, because the emulator sends none. The emulator
freezes no environment: that Lambda waits for an internal extension before it does is not
something this script can show.

*New in 1.5.0.* Then an [external extension](/guide/lambda#extensions),
<SourceLink path="examples/lambda_extension" />, beside that function, for the processor of the
machine. `baws lambda package --extension watcher` writes the content of a layer, which has to be
one program named `extensions/watcher` with the mode 0755, and the script unpacks it as Lambda
unpacks a layer:

| What happens | What the log of the emulator has to have |
|---|---|
| An event is sent, and the emulator starts the extension and the function | The extension registered by its file name, and was told which function it is beside |
| The function answers that event, and a second one | The extension was told of each invocation, with the id the function's answer has |
| The emulator is ended | The extension was told of the shutdown, and had counted two invocations |
| An event, with the extension set not to start (`WATCHER_MODE=broken`) | `Extension.InitError`: the extension told the emulator it could not start |
| *New in 1.6.0.* Two events, with the extension set to take telemetry (`WATCHER_TELEMETRY=1`) | Both are answered, and the extension said that its subscription to the Telemetry API was taken with 202 and that nothing is sent |
| The emulator is ended | That extension was told of the shutdown |

The emulator does not serve the [Telemetry API](/guide/lambda#telemetry): it answers a
subscription with 202 and `Telemetry.NotSupported`, and sends no telemetry. Those two rows show
that the extension listens, that its subscription is one the emulator takes, and that it serves
its events all the same. What it reads of a delivery is checked by the tests of
`aws.lambda_runtime`, against a server that plays Lambda.

The emulator looks for extensions in `/opt/extensions` and nowhere else. The script writes
nothing there. It starts the emulator in a mount namespace of its own, in which a directory of
the script stands at `/opt`: with `unshare -m`, as root or as a user who may make such a
namespace. Where that does not work the extension is packaged and not run, and the script says
so.

**Nothing is run as root unless you ask for it.** `sudo -n unshare -m` is tried only with
`LAMBDA_CHECK_EXTENSION=require`, which also says the extension has to run and is what CI sets,
or with `LAMBDA_CHECK_SUDO=1`, which says no more than that `sudo` may be tried. `sudo -n` never
asks for a password: it works where you may use `sudo` without one, and fails otherwise.
`LAMBDA_CHECK_UNSHARE` names a command of your own to try first, as `doas unshare -m`. The
extension for arm64 is not run under QEMU.

### `check-lambda-ways.sh` {#check-lambda-ways}

*New in 1.5.0.* Runs `check-lambda.sh` with a temporary directory whose name has a space, three
times with stand-ins for `unshare` and `sudo` first on `PATH`: with nothing set `sudo` is not
asked and the extension is left out; with `LAMBDA_CHECK_SUDO=1` `sudo` is asked, each path as
one argument; with `LAMBDA_CHECK_EXTENSION=require` it is asked and the script fails, as nothing
made a namespace. A fourth run, with the real `unshare` where this user may make a mount
namespace, has the extension run. It takes the variables of `check-lambda.sh`, and about four
minutes. CI does not run it.

```sh
scripts/check-lambda-ways.sh
```

**This is the emulator, not the service.** Nothing here runs on AWS Lambda. The emulator has no
sandbox, freezes nothing between two invocations and has none of the limits of the service.

The emulator is one program. The script fetches it from the release it names, `RIE_TAG`, into a
temporary directory, and holds it against the SHA-256 written in the script before it is run; a
program with another sum is not run. `AWS_LAMBDA_RIE` names a copy that is on the machine already,
which is held against the same sum.

On x86-64 the function for arm64 is checked as well when there is a way to: it is built with the
musl for aarch64 under the directory `LAMBDA_CHECK_ARM64_SYSROOT` names, and run by
`qemu-aarch64-static` or `qemu-aarch64` under the same emulator. Without one of the two that part
is left out, and the script says so; with `--arm64` it has to run. CI runs it with `--arm64`, with
the `musl-dev` package Ubuntu builds for arm64, unpacked and held against its SHA-256. On an arm64
machine the script checks the function for arm64 alone, as the machine runs it and under the
emulator AWS publishes for arm64. From 1.5.0 a second leg of the same job does that, on
`ubuntu-24.04-arm`, with the `musl-dev` of the machine: there is no QEMU between the emulator and
the function there, which is how AWS Lambda runs a function for arm64.

It needs Linux, `blood`, `curl`, `unzip`, for the extension `unshare`, and a musl to link with (`musl-dev` on Debian and
Ubuntu). `LAMBDA_CHECK_PORT`, 9871 when it is not set, and the port after it must be free on
127.0.0.1. It does not need the CRT. The exit status is 0 when everything held, 1 when something
did not, 2 for wrong arguments.

## `fetch-models.sh` {#fetch-models}

```sh
scripts/fetch-models.sh DIR [SERVICE...]
```

Fetches [aws/api-models-aws](https://github.com/aws/api-models-aws) at the commit the checked-in
packages were generated from, into `DIR/models`. With services (directories of `models/`, such as
`sqs` or `dynamodb`) only those are checked out, and without any, all of them, also in a directory
that held only some before. Running it again with the same arguments does nothing.

The pinned commit is <code>{{ $facts.models_commit }}</code>. `MODELS_COMMIT` picks another one, to try
newer models.

## `generate.sh` {#generate}

```sh
scripts/generate.sh MODELS_DIR
scripts/generate.sh --all [--test] [--no-check] MODELS_DIR OUT_DIR
```

The first form regenerates the service packages checked into the workspace, and beside each the
package of its [test layer](/reference/generated-packages#test-blood) (`aws/sqstest` beside
`aws/sqs`), then type-checks it. To add
a service, add a `generate` line to the list near the end of the script: see
[Generating a service](/guide/generating).
`blood run aws.codegen.main -- add SERVICE` [does it in one command](/guide/generating#add), and the
line is for a client that is to be checked in.

The second form generates every service the generator supports into a scratch workspace at `OUT_DIR`,
next to a copy of the runtime, and type-checks the lot. With `--no-check` the workspace is only
written, and `check-clients.sh` type-checks it later. With `--test` the package of each client's
test layer is written beside the client, `OUT_DIR/aws/sqstest`. `OUT_DIR/report.tsv` says what became of each
model, one line each: `generated` or `refused`, the model's directory, and the generator's summary of
the package or its reason for refusing.

A model the generator refuses is counted, and the run goes on. Anything else that goes wrong with a
model stops the run: the generator tells the two apart by its exit status, 3 for a model it refuses
and 1 for a file it cannot read or write. A directory of `MODELS_DIR` that holds no model where the
script looks for one stops it too. `OUT_DIR` is new, empty, or what an earlier run wrote. The
packages of that run are removed first, so that none stays from a service that is no longer
generated; a directory with anything else in it is refused.

The script builds the generator from a copy of its sources in a workspace of its own, so that it builds
whatever state the generated packages are in. The sources of
the runtime are copied with them, because the generator reads the paths of the waiters with the
runtime's JMESPath. That workspace and the one at `OUT_DIR` pin the Blood that `workspace.blood` pins.

*New in 1.1.0.* Each `service.blood` it writes records the generator and what vouches for the model,
in [the generator's line](/reference/generated-packages#generator-line). The generator holds each
model file against its catalog by name, size and SHA-256, so the packages of a checkout at the pinned
commit name that commit, and those of any other checkout say that the model was not checked.

## `check-clients.sh` {#check-clients}

```sh
scripts/check-clients.sh OUT_DIR              # every package
scripts/check-clients.sh OUT_DIR 2/8          # the second of eight shards
scripts/check-clients.sh --test OUT_DIR 2/8   # the same clients, each with its test layer
```

Type-checks a workspace written by `generate.sh --all`. Shard K/N is every Nth package in name order,
starting at the Kth, type-checked together with the runtime, by the Blood the workspace was generated
with. CI checks the shards in parallel jobs. A workspace or a shard without a package is an error,
because nothing would have been checked.

The package of a client's test layer is no client, and is not counted as one. A shard leaves the
layers out, and `--test` checks the layer of each client it picks with that client: CI does both,
in jobs of their own, because the layer of a large service takes minutes. Without a shard and
without `--test`, everything the workspace holds is checked. `--test` on a shard with a client
that has no layer is an error.

## `check-shim.sh` {#check-shim}

```sh
scripts/check-shim.sh
```

Runs <SourceLink path="aws/crt/shim_check.c" />, a C program that drives the shim directly, four
times: plain, plain again with the end of every exchange held up for 30 ms on its event loop thread
(which shows what otherwise depends on which thread is first), under AddressSanitizer with
UndefinedBehaviorSanitizer, and under ThreadSanitizer.
Before each, <SourceLink path="aws/crt/crt_check.c" /> drives that copy of the CRT alone through what
the patches in `aws/crt/patches` are there for: a CRT built without them ends it in a crash, and a run
that did not get as far as the patched code fails and says that nothing was checked. The script keeps
its two sanitizer copies up to date and not the copy in `aws/crt/vendor`: after a patch was added or
changed, `build-crt.sh` builds that one again, and the script says so when the check ends badly.

The sanitizer runs link their own copies of the CRT, built with the same sanitizer, so that the checks
reach into the CRT. Those copies are built on first use, a minute or two each, into `SHIM_CHECK_CACHE`,
and `build-crt.sh` builds them again whenever it finds them out of date.

The shim and the program are compiled with five of the shim's [limits](/reference/shim#limits) made
small: a response body, its headers, the pools a runtime keeps, how long a pool lets a call wait for a
connection, and how much of a streamed body waits to be taken. The program can then go past each of
them with kilobytes, six servers and a second.

One check needs every local port of the machine to be in use, and uses them up itself. Where the
limit on open files does not allow that many sockets, the program says that it left the check out.

It needs clang with its sanitizer runtimes (on Debian and Ubuntu, `libclang-rt-dev`) and what
`build-crt.sh` needs. See [The C shim](/reference/shim#checked).

## `install-aws-emulator.sh` {#install-aws-emulator}

```sh
scripts/install-aws-emulator.sh
```

Installs [AWS Emulator](https://github.com/aws/aws-emulator) from AWS's Debian package, for Debian and
Ubuntu on x86-64 and arm64. It takes the current long-term-support release.

Before anything is installed, the package's signature is checked against the key AWS publishes beside
it, and that key against the fingerprint the AWS Emulator User Guide gives:

<p><code>{{ $facts.emulator_key }}</code></p>

A signature of that key which GnuPG does not call good, because the key has expired or was revoked,
is refused like one of another key.

It needs `curl`, `gpg` and root, through `sudo` when it is not run as root. `apt-get remove
aws-emulator` takes it away again.

## `integration.sh` {#integration}

```sh
scripts/integration.sh [EXAMPLE...]
```

Runs the examples end to end against AWS Emulator on localhost. Without arguments it runs these, in
this order: `handwritten`, `sqs`, `dynamodb`, `list`, `scheduler`, `s3`, `iam`, `sns`, `ec2`,
`bedrock`, `eventbridgev2`, `signatures`, `waits`, `s3checks`, `lambda`, `session` and `kinesis`.
That is every program of the `examples` package but one, and one that is not in it. The one it
leaves out is `load`, which runs for minutes and is run by its name: `scripts/integration.sh load`.
[The example programs](/guide/examples) says what each does.

The examples reach the emulator the way they reach AWS: over TLS, trusting the certificate it
publishes, with the access key it makes for the run. The emulator verifies the Signature Version 4 of
every request with the signer of the AWS SDK for Rust. `signatures` shows that it looks, with
requests that are signed wrongly, changed after they were signed or past their time. And whatever
names it was given, the script ends with one more: a whole example run with another secret, which
has to be refused as `SignatureDoesNotMatch`.

It also enforces what the services enforce: a schedule needs an IAM role that exists, and the script
makes that role with the AWS CLI.

Five of the names stand for more than `blood run`:

- **`load`** (new in 1.0.0) is read from outside while it runs. The [example](/guide/examples#load)
  reads its own memory and descriptors, at moments when no call is under way, and fails on its own
  bounds, which are the fine ones. The script reads the same process every ten seconds: its
  resident memory with `ps -o rss=`, and its open descriptors by counting `/proc/PID/fd`, where
  there is a `/proc`. It cannot tell a moment of rest, so its bounds are coarse, and are there for
  what the example's own readings would miss if they were wrong. The run fails when the process
  ever holds more descriptors than its tasks and pools account for (four for each task, twice the
  16 connections of a pool, and 64), or when the memory of the last reading is more than
  `BLOOD_AWS_LOAD_OUTSIDE_MARGIN_MIB` (128) above the first reading taken thirty seconds into the
  run or later. `BLOOD_AWS_LOAD_SECONDS` (120) and `BLOOD_AWS_LOAD_TASKS` (64) set how long and how
  wide the run is, and the other variables of the example pass through. A run with the defaults
  takes some three minutes.

- **`kinesis`** is no checked-in example, since its client is not checked in. The script copies
  the workspace (`workspace.blood`, `aws`, `codegen`, `conformance` and `examples`) into its
  temporary directory, and works in that copy: it generates the client there with
  `blood run aws.codegen.main -- add kinesis`, which downloads one model from GitHub, puts
  <SourceLink path="scripts/emulator/kinesis.blood" /> among the examples of the copy, and runs
  the program. The clone is not touched, so a run that is killed leaves nothing in it. The price
  is one build of the examples away from the clone's cache.
- **`s3checks`** is followed by curl. The example writes presigned URLs as files of curl options
  (`examples.s3checks.main -- urls DIR`). curl puts an object with one and reads it back with
  another, and the script compares what came back with what was put. A URL that was good for one
  second has to be refused with status 403 and `AccessDenied`. Then
  `examples.s3checks.main -- clean` deletes the object and the bucket.
- **`lambda`** is followed by a look at the bytes of one answer. The emulator answers
  `DeleteFunction` in a way the HTTP client of the examples refuses as a protocol error. So the
  script makes a second function with the AWS CLI, deletes it with `curl --http1.1`, which signs
  the request itself, and prints the head of the answer and what curl received. A 204 that
  announces a body is the emulator's doing, and the script says so. The run fails in one case
  only: the example met the transport error and curl's answer has nothing wrong in it, which
  makes the refusal the client's. Where the example met no error and the answer is a clean 204,
  the emulator no longer announces a body: the script says that too, and passes. See
  [What is tested](/project/testing#emulator-bug).
- **`session`** is followed by the container credentials of the default chain. The script asks the
  emulator's STS for session credentials with the AWS CLI, serves them on a local port the way a
  container agent does, and runs `examples.list.main` with no other credentials than that address
  (`AWS_CONTAINER_CREDENTIALS_FULL_URI`). The run fails unless the chain fetched them.

Before the examples it asks the emulator, with `curl --http2`, which HTTP version it answers with,
and prints the answer. Nothing depends on it: the calls that need HTTP/2 are not run here.

What it needs is said before anything starts:

| What | For |
|---|---|
| The `aws-emulator` command | Everything. `AWS_EMULATOR_BIN` names another one |
| `curl` | Everything: the script asks the emulator with it whether it is ready |
| `blood` on `PATH` or in `~/.blood/bin` | Everything |
| The CRT built by `build-crt.sh`, or installed by `install-crt.sh` | Everything |
| The AWS CLI, `aws` | `scheduler`, `lambda` and `session` |
| `python3` | `lambda` and `session` |
| A network that reaches GitHub | `kinesis` |

The emulator runs for the duration of the script, on `AWS_EMULATOR_PORT` (9297 unless set), with
its telemetry off, and is stopped however the script ends. The server of container credentials
listens on `AWS_EMULATOR_CREDENTIALS_PORT` (9298 unless set). A run that fails prints the emulator's
log.

Nothing of the caller's own AWS configuration reaches the examples. The script unsets the keys
and the session token, the profile, the variables of a web identity and of a role, those of the
instance metadata service, the switches for FIPS and dual-stack endpoints, the settings of
endpoints, of Amazon S3, of checksums and of retries, and every variable whose name starts with
`AWS_CONTAINER_`, `AWS_ENDPOINT_URL_` or `AWS_BEARER_TOKEN_`: the comment at its top has the list.
It adds `127.0.0.1` to `NO_PROXY`, so that a proxy of the environment is not asked for the
emulator.

No secret is put on a command line. Where curl signs a request, it reads the emulator's key from
a file of options that only the user can read, and what the script prints of a presigned URL, or
of a curl that failed, is shown without its query.

What it sets for each example is what a program of your own needs to reach an emulator:

| Variable | Value |
|---|---|
| `AWS_REGION` | `us-east-1` |
| `AWS_ENDPOINT_URL` | the emulator's address on localhost |
| `AWS_CA_BUNDLE` | the certificate the emulator publishes |
| `AWS_SHARED_CREDENTIALS_FILE`, `AWS_CONFIG_FILE` | the files with the keys the emulator made |

## `add-client.sh` {#add-client}

*Removed in 1.7.0.* Up to 1.6.0 this script generated the client of one service into a project of
your own, without a clone: it built the generator at the commit of the project's `package.lock` and
ran it. [`baws add`](/reference/baws#add) does that now, and
[`baws add --build-generator`](/reference/baws#version-rule) builds the generator the way the
script did. [In a project of your own](/guide/your-project#any-service) has the ways there are.

## `check-add-client.sh` {#check-add-client}

```sh
scripts/check-add-client.sh MODELS_DIR    # the models from a checkout
scripts/check-add-client.sh               # the models from GitHub
scripts/check-add-client.sh --baws PROGRAM [MODELS_DIR]   # the same, for a built baws
```

Checks that the client of a service that is not checked in can be generated into a project outside
this workspace, and that the project then builds and runs. As in `check-consumer.sh`, the repository
the project depends on is a copy of the checkout, committed and tagged in a scratch directory. The
project adds the runtime and the binding from there. Then:

- the generator of the copy of the checkout, `blood run aws.codegen.main -- add kinesis --project DIR`,
  generates Amazon Kinesis into it, and the script checks the seven files,
  the namespace `app.aws.kinesis`, and that `package.blood` and `package.lock` did not change;
- a second run changes nothing, a run over an older client says what changed, and a directory with
  someone else's file in it is left alone, with status 4. So is one with a file that starts with the
  generator's line under a name the generator does not write, one with the client of another
  service, and one with the same client under another namespace;
- an unknown service and a project without the runtime are refused with status 2, a checked-in
  service with status 5;
- the names: `list monitoring` prints the one service with that endpoint prefix, a name of several
  services picks none, and `aws` alone is no service and gets no suggestion;
- the options: the usage with status 0, and with status 2 a value glued to `--no-check`, a
  `--models-url` without a host or with a user name, and the package's own namespace;
- a program that calls the client is checked, built and run with made-up credentials against a local
  port nothing listens on. It has to end with a `ConnectionError`: no request is sent;
- `blood run aws.codegen.main -- add kms` in the copy of the checkout writes the package `aws.kms`.

It also compares the commit of the catalog with `COMMIT` of `fetch-models.sh`, and the checked-in
services of the catalog with the list of `generate.sh`.

*New in 1.1.0.* The client it generates has to record its generator and the pinned commit in the
third line of `service.blood`, [the generator's line](/reference/generated-packages#generator-line),
and in no other file; and [`crt-pins.sh --check`](#crt-pins) has to pass.

*New in 1.1.0.* The check installs no CRT, and holds itself to it: after every step it looks at
what `/usr/local/include/blood-aws-crt` and `/usr/local/lib/blood-aws-crt` hold, and ends at once
with status 1 when that changed.

*New in 1.1.0.* With `--baws PROGRAM`, a [`baws`](/reference/baws) built from the checkout, every
step that runs the generator of the clone on the project runs `PROGRAM` in its
place and has to come to the same. The scratch repository is then tagged as the release the checkout
is, `v<aws.VERSION>`, so that the project is pinned as a user's is and `baws` writes with the
generator it carries. One step has it build the generator from source, `--build-generator`, which
has to write the same bytes. Four things are checked this way alone: `baws add` run inside the project, without
`--project`, where the refusals come with the generator's statuses, 2, 5 and 4; a project without a
lock file, which is refused in the generator's words; a lock file whose address would be read as an
option, which is refused where a generator would be built from it; and in the copy of the checkout
`baws add` names the command to run and ends with status 2. `baws version` has to name the `VERSION` of
`aws/aws.blood`, the Blood `workspace.blood` pins and the commit of the catalog, `baws list` has to
print the catalog of the checkout, and `baws doctor` has to find the project in order. CI runs the
script both ways.

With `MODELS_DIR`, a whole checkout from `fetch-models.sh`, nothing is fetched from GitHub: the
models are served from the checkout through a `file://` address, which goes through the same
download and the same SHA-256 check. `codegen/index.blood` is compared with what the checkout gives.
Three more refusals are checked, each with status 1: a download with one byte changed, the model of
another service, and a file that is not JSON. A hostile model is refused with status 3: a copy of
the Kinesis model in which the name of a shape holds a carriage return and a function. A model read
with `--models` or `--model` has to be said to be unchecked, and the one fetched at the pinned
commit must not be; the client written from it has to say the same in the generator's line, which is
the one line a run over the fetched client changes. A directory outside the project has to be
written and said not to be checked. Without `MODELS_DIR` the model comes from
`raw.githubusercontent.com` at the pinned commit, and all of these are left out.

It needs the CRT that `install-crt.sh` installs. With `MODELS_DIR` it took 48 seconds on a Linux
machine with 4 CPUs.

## `index-models.sh` {#index-models}

```sh
scripts/fetch-models.sh DIR
scripts/index-models.sh DIR/models
```

Writes <SourceLink path="codegen/index.blood" />, the [catalog](/guide/generating#catalog) the
generator's `add` and `list` read: the pinned commit, and for each service its directory, API
version, sdkId, title, service shape, endpoint prefix, signing name, ARN namespace, and the size and
SHA-256 of its model file. Run it when
`COMMIT` changes in `fetch-models.sh`, in the same change.

`MODELS_DIR` has to be a whole checkout at that commit. The script asks Git, and refuses a checkout
of another commit, one narrowed to some services, and one with changed files. `MODELS_COMMIT` names
another commit, as it does for `fetch-models.sh`. It builds the generator from a copy of its sources,
as `generate.sh` does, and says whether the file was written or was up to date.

## `fuzz.sh` {#fuzz}

```sh
scripts/fuzz.sh                          # lists the targets
scripts/fuzz.sh TARGET [LENGTH] [SEED]   # one target
scripts/fuzz.sh all 20m                  # each target in turn
```

Runs one of the fuzz targets for longer than `blood test` does, or from another seed. A target is a
test named `fuzz <target>: ...` in the files `aws/fuzz_*_tests.blood` and in
<SourceLink path="aws/crt/fuzz_tests.blood" />. `blood test` runs each for a fixed number of cases
from a fixed seed. [What is tested](/project/testing#fuzzing) says what the targets cover and what
they assert.

`LENGTH` is a time, `90s`, `20m` or `2h`, or a number of cases, `500000`. It is 60 seconds when
left out. `SEED` is a number. One is drawn and printed when it is left out. The same target, the
same length in cases and the same seed run the same cases on any machine.

A case depends on the seed and on its own number alone, so a failure is run again by itself:

```sh
AWS_FUZZ_SEED=7 AWS_FUZZ_FROM=38425 AWS_FUZZ_CASES=1 scripts/fuzz.sh json.decode
AWS_FUZZ_INPUT=7b2261223a317d scripts/fuzz.sh json.decode     # these bytes, hexadecimal
```

- A rule that fails prints the rule, the seed, the case and the input in hexadecimal, and the
  script exits with status 1.
- A trap, a hang or memory that ran out kills the test before it can say which case it was in. The
  script then runs the cases from the last checkpoint again with every input printed first
  (`AWS_FUZZ_TRACE`), and the last one printed is the one.
- An unknown target, and a length it cannot read, exit with status 2.

The bounds of a run:

| Bound | Default | Set with |
|---|---|---|
| One case | 2 seconds | `AWS_FUZZ_SLOW_MS` |
| The address space of the test | 4 GiB | `FUZZ_MEMORY_KB`, 0 for no bound |
| The whole run, for a time | the time asked for and two minutes | |
| The whole run, for a number of cases | an hour | `FUZZ_TIMEOUT`, in seconds |
| An input | 16 KiB | the constant `MAX_INPUT` of <SourceLink path="aws/fuzz_tests.blood" /> |

`blood test` holds the database of the workspace for as long as a test runs, so two runs at once
wait for each other. `FUZZ_DB` names a database directory for one run alone:

```sh
FUZZ_DB=/tmp/fuzz-1 scripts/fuzz.sh cbor.decode 20m & FUZZ_DB=/tmp/fuzz-2 scripts/fuzz.sh xml.parse 20m
```

`AWS_FUZZ_DUMP=1` prints every input and what the reader made of it, for `fuzz-diff.py`.

On a push CI does not run this script: it runs the same targets in `blood test`, with their fixed
seeds. [A weekly workflow](#fuzz-weekly) runs the script for every target, from a fresh seed.

## `fuzz-diff.py` {#fuzz-diff}

```sh
AWS_FUZZ_DUMP=1 scripts/fuzz.sh cbor.decode 200000 | scripts/fuzz-diff.py check
scripts/fuzz-diff.py vectors > aws/fuzz_vectors_tests.blood
```

Holds three readers of the library against implementations written apart from it.

`check` reads the lines a target prints with `AWS_FUZZ_DUMP`: an input, and what the reader of
blood-aws made of it. It reads the same input with the implementation it has and says where the
two part. It knows three targets:

| Target | Compared with |
|---|---|
| `cbor.decode` | A decoder of RFC 8949 written in the script, from the RFC and not from `aws/cbor.blood`, with the limits the SDK documents: a map key is a text, an integer fits an `i64`, nesting stops at 128, and the simple values other than false, true, null and undefined are refused |
| `json.decode` | The `json` module of Python, told to keep the text of a number and every key of an object, and to refuse NaN and Infinity |
| `eventstream.decode` | A decoder written in the script from the description of the format, with the CRC-32 of zlib |

`vectors` writes <SourceLink path="aws/fuzz_vectors_tests.blood" />: inputs made by the script,
with a generator of its own and a fixed seed, and what the script reads them as. `blood test` holds
the readers against that file every time. The script writes the same file every time it is run.

It needs Python 3.8 or later, and nothing outside its standard library.

## `check-surface.sh` {#check-surface}

```sh
scripts/check-surface.sh              # compares, and fails with the difference
scripts/check-surface.sh --update     # writes api/surface.txt from the sources
scripts/check-surface.sh --print      # prints the surface, and changes nothing
scripts/check-surface.sh --self-test  # checks the check itself on a small tree
```

Checks that the public declarations [the compatibility promise covers](/project/compatibility#covered)
are those written down in <SourceLink path="api/surface.txt" />, and that none of them names a type
that is not covered. CI runs it on every push, and its `--self-test` too.

The surface is every `pub` declaration of the hand-written packages, `aws`, `aws.crt`,
`aws.s3transfer`, `aws.lambda_runtime`, and those of the
telemetry workspace, `aws.otel` and `aws.metrics` (`telemetry/otel`, `telemetry/metrics`) and
from 1.6.0 `aws.otlp` (`telemetry/otlp`), one fact a line, sorted. A type of Blood's `otel`,
`metrics` or, from 1.6.0, `http` package in a signature is no finding: like a type of std, it
is Blood's to keep. A constant is listed with its value, but for `aws.VERSION`, which moves with every release,
and `aws.otel.SEMCONV_VERSION` and `aws.otel.SCHEMA_URL`, which move with the OpenTelemetry
conventions. Left out is what is support:

- a declaration whose doc comment starts with `Support.`;
- a field of a structure, a variant of an enum, or a function of a trait or a service, whose own
  doc comment starts with `Support.`: that member alone;
- a function `Type.name` of a type whose doc comment starts with `Support.`;
- everything in a namespace whose `namespace` line has a doc comment that starts with `Support.`:
  `aws.cbor`, `aws.checksum`, `aws.eventstream`, `aws.jmespath`, `aws.query`, `aws.rules`,
  `aws.sigv4` and `aws.xml`;
- everything in `aws.internal`.

A line is the declaration as a caller meets it:

| Line | What it holds |
|---|---|
| `const NAME: type = value` | The value too, since a program compares with it, and in `aws.error` `stable` or `diagnostic`. `aws.VERSION` is without its value, which moves with every release |
| `fn`, `layer` | The whole signature: type parameters and bounds, parameters and their defaults, the result, `needs` and `fails` |
| `struct`, `enum`, `trait`, `service` | With `linear`, `shareable` and `extern` where the declaration has them, and its type parameters |
| `derive TYPE: Trait` | One line for each trait of an `@derive(...)` |
| `impl Trait for TYPE` | Which covered traits a type implements, and which traits, std's included, a covered type implements |
| `field TYPE.name: type = default` | Each public field, with its default as it is written |
| `private TYPE: ...` | The structure has private fields without a default, so no program writes a literal of it |
| `variant TYPE.Name(...)` | With what the variant holds |
| `op TYPE.name(...) { .. }` | Each function of a service or a trait, and `{ .. }` where it has a body, so that a layer may leave it out |
| `support TYPE: N ...` | How many `Support.` fields without a default, or `Support.` operations without a body, the type has: a literal or a layer has to give them |
| `bundle NAME = { ... }` | The layers it groups |

It fails in two cases.

**The sources differ from the file.** Each difference is put in one of three classes, and the
script says which kind of release the whole needs:

| Class | What is in it |
|---|---|
| Breaking: a major version | A line that went or changed: a signature, a `needs` or a `fails` in either direction, a modifier, a derived trait or an implementation that went, the value of a constant. A field added without a default, an operation added without a body, a first private field without a default |
| Breaks only a program that does not follow [the rules](/project/compatibility#your-side): a minor version | A variant that was added, where the rule is a `match` that ends with `_`. A default that changed, which is allowed when it follows the AWS SDKs. A diagnostic error code that was renamed or went |
| Additive: a minor version | Everything else that is only added |

When the difference is meant, run it with `--update` and commit the file with the change, so that
the review sees both. A declaration that is not meant for programs starts its doc comment with
`Support.` instead.

**A covered signature names a type that is not covered.** The type of a field, a parameter, a
result, a bound, a `needs`, a `fails` or what a variant holds is a `Support.` type, a private one
or one that is declared nowhere. A program that uses the declaration would then depend on
something a minor version may change. The fix is to cover the type, or to mark the member
`Support.`. There is no list of exceptions: every finding fails, and 1.0.0 has none. A type of a
checked-in generated client, such as `aws.s3.ChecksumAlgorithm` in `aws.s3transfer`, is no
finding: [the promise for generated code](/project/compatibility#generated) covers it.

`--self-test` writes a small tree with every form of declaration, compares what the check reads
of it with what it has to read, and then changes the tree one way after another, 89 cases in all,
to see that each change is put in its class and each uncovered type is named. From 1.5.0 those are
tests of the package [`aws.tools`](#tools), in <SourceLink path="tools/surface_tests.blood" />,
with the tests of the reader beside them: `--self-test` runs the two files, and `blood test` runs
them with every other test.

The exit status is 0, 1 when it fails, and 2 when a source cannot be read by the script. The
generated packages are not in the file. What a models update does to them is what the next script
says. From 1.5.0 the check is written in Blood, [`surface` of `aws.tools`](#tools), and the
script starts it: what it prints, the file it writes and its statuses are those of the Python it
was. It needs Blood and nothing else, reads the sources without building them, and its output
does not depend on the locale.

## `check-models-update.sh` {#check-models-update}

```sh
scripts/generate.sh --all --no-check OLD_MODELS OLD_OUT
scripts/generate.sh --all --no-check NEW_MODELS NEW_OUT
scripts/check-models-update.sh OLD_OUT NEW_OUT
scripts/check-models-update.sh --adds OLD_OUT NEW_OUT    # names what was added, too
scripts/check-models-update.sh --self-test
```

Says what an update of AWS's models does to programs written against the generated clients, and so
[which kind of release may carry it](/project/compatibility#generated). `OLD_OUT` and `NEW_OUT` are
directories with generated packages under `aws/`: what `generate.sh --all` writes, or two checkouts
of this repository. The packages of test layers are compared like the clients. Both have to be
written by the same generator.

It compares the public declarations as `check-surface.sh` writes them, with the same reader:
types with their modifiers and their `@derive` lists, the implementations of traits, members with
their type and their default, variants with what they hold, constants with their type and their
value, and the operations of the service and the functions with their whole signature, `needs`
and `fails` included. The exit status is the answer:

| Status | Meaning |
|---|---|
| 0 | Nothing changed, or the update only adds: a package, a type, a constant, a function, an operation with a default body, a member with a default, a variant, a derived trait or an implementation, a default or a body where there was none. A patch release may carry it |
| 1 | The update changes or removes something a program may name: something that went, a member whose type changed (required to optional included), a member that lost its default, whose default changed or that came without one, a variant that holds another type, a constant whose type or value changed, a type that became `linear` or a service that is no longer `shareable`, an operation that came without a body, an operation or a function whose signature, `needs` or `fails` changed. It needs a minor release, and the notes of that release list every line the script prints under "Changes or removes" |
| 2 | It could not compare: a directory is missing or holds no generated package, or a source is not what the reader knows |

`--self-test` makes pairs of small packages that differ in one way each, 30 comparisons, and
checks that each is put in its class. CI runs it on every push. CI also runs the comparison
itself, through [`check-generator-compat.sh`](#check-generator-compat): for each release listed in
`api/generator-compat.txt`, the clients checked in at that release against those of the commit
under test. When the pinned models move it is run on every client: from 1.7.0 by CI, on the
branch that moves the pin ([`watch-models.sh --verdict`](#watch-models)). From 1.5.0 the comparison is written in Blood, [`models-update` of `aws.tools`](#tools);
`--self-test` is still the script's own, in shell, and runs the tool on the trees it writes. It
needs Blood, and builds nothing of what it compares.

## `watch-models.sh` {#watch-models}

New in 1.3.0. From 1.7.0 it makes the update and keeps a pull request, where it kept an issue.

```sh
scripts/watch-models.sh                                  # asks GitHub where AWS's models are
scripts/watch-models.sh --local OLD_MODELS NEW_MODELS    # two directories of this machine, no network
scripts/watch-models.sh --out DIR ...                    # keeps what it found, and the update, in DIR
scripts/watch-models.sh --apply [DIR]                    # takes the update in this checkout
scripts/watch-models.sh --pr DIR                         # makes the pull requests say what DIR says
scripts/watch-models.sh --print DIR                      # prints what --pr would push and ask of `gh`
scripts/watch-models.sh --verdict [BASE]                 # what the update of this branch changes or removes
scripts/watch-models.sh --accept [BASE]                  # writes those lines into api/models-accepted.txt
scripts/watch-models.sh --self-test
```

Says whether [AWS's models](https://github.com/aws/api-models-aws) have moved past the commit
[`fetch-models.sh`](#fetch-models) pins, makes the update in a scratch copy of the checkout, and
says what it does to the clients. [A workflow](#models-daily) runs it once a day and keeps one
pull request that takes the update. Without `--apply` and `--accept` it changes nothing in the
checkout.

Without `--local` it asks GitHub for the latest commit of the models' default branch. When that is
the pinned commit it says so and ends. Otherwise it fetches the models at both commits with
`fetch-models.sh`, into `$MODELS_WATCH_DIR` (default `~/.cache/blood-aws/models-watch`). `--local`
takes two `models` directories as they are: `OLD_MODELS` stands for the pinned models,
`NEW_MODELS` for the latest. `MODELS_OLD_COMMIT` and `MODELS_NEW_COMMIT` name the two commits;
without them it compares and makes no update, and it makes one when `NEW_MODELS` is a whole Git
checkout at `MODELS_NEW_COMMIT`, which [`index-models.sh`](#index-models) asks for.

The update has four steps:

1. It reads every model of both directories and counts the services and their operations, the
   way the [coverage of this site](/services/) counts them. It names the services that came or
   went and the models that changed. When no model changed, it ends here.
2. It makes the edits that need no program, in the copy: `COMMIT` in `fetch-models.sh`; the same
   commit in the tracked files of `codegen/` and `docs/` that quote it; the date of the models in
   `docs/data/facts.json`; the number of services `codegen/catalog_tests.blood` asserts; and
   `api/models-accepted.txt`, which goes back to its head.
3. It runs the repository's own programs on the newer models, in the copy:
   [`index-models.sh`](#index-models) for `codegen/index.blood`, [`generate.sh`](#generate) for
   the checked-in clients, with its `blood check`, then `generate.sh --all` for every client,
   from which `docs/scripts/coverage.mjs` writes `docs/data/coverage.json`, and
   `aws.conformance.main` with `docs/scripts/conformance.mjs` writes `docs/data/conformance.json`.
   The last two need `node`; without it they are left, and the text says so.
4. [`check-models-update.sh --adds`](#check-models-update) judges, twice: the checked-in clients
   of the checkout against those of the copy, and every client written from the pinned models
   against every client written from the newer ones (`generate.sh --all --test`, both by the
   generator of the copy). Its status is the answer: the update only adds, or it changes or
   removes something a program may name. `check-surface.sh` is run on the copy as well.

`api/surface.txt` is not written: it holds the hand-written packages, which no model changes.
What no program writes is listed in the text for a person: the numbers the README and the
research page state in prose, the picture of the link preview, the notes of the release. The
picture, `docs/public/social.png`, shows how many services, operations and protocols are
generated, and it takes a browser to draw: when an update moves one of those numbers, the build
of the website fails on the branch (`cardProblem` of `docs/scripts/pages.mjs`) until
`node docs/scripts/card.mjs` has drawn it again and the picture is pushed to the branch. The text
of the pull request then has that as a line of its list, with the sentence the build stops at.

With `--out DIR`, the directory holds what was found:

| File | What it holds |
|---|---|
| `state` | `current`: the pin is the latest commit, or no model changed since. `moved` otherwise |
| `class` | For `moved`, what the update does to the checked-in clients. `same`, `adds`, `breaking`. `gone`: a service this repository has a client of is no longer among the models, and the generator was not run. `failed`: the generator refuses the newer model of a checked-in client, the catalog cannot be written, the clients only gained something and the workspace no longer type-checks, or the comparison cannot read what was generated |
| `how` | For `moved`. `pr`: an update was made. `issue`: `gone` or `failed`, so there is no tree to commit, and an issue says why. `text`: a `--local` run without commits, the comparison alone |
| `every` | For `pr`, what the update does to every client: `same`, `adds`, `breaking`, or `unknown` |
| `old`, `new`, `date` | For `pr`: the two commits, and the day of the newer one |
| `update.tar`, `deleted` | For `pr`: the files step 3 changed, and the files of a checked-in client that went |
| `checks` | `no` when the clients were written and the workspace did not type-check with them: code of this repository names something that went |
| `title` | `AWS models: <pinned> → <latest>`, seven digits of each commit; for `issue`, `AWS models moved: ...` |
| `body.md` | The text of the pull request. It starts with the verdict, and for an update that breaks with every line that changes or removes. Then both commits, the services and operations before and after, what the commit changes, what to do before merging, what the person who merges is trusting, and what `check-models-update.sh` printed |
| `summary` | One line, for a log |
| `counts.txt`, `generate.log`, `update.out`, `every.out`, `stat`, `refused`, `numbers`, `card`, `notes` | What the text was written from |

`--apply DIR` takes that update in the checkout, and `--apply` alone looks first. The pin of the
checkout has to be `old`. It makes the edits of step 2 again, itself, from `old`, `new`, `date` and
the number of services, each held to its shape: forty hexadecimal digits, a day, a number. Then
it reads `update.tar`, with its own reader and not with `tar`, and refuses the whole archive,
writing nothing, unless every entry is:

- a plain file: no symbolic or hard link, no directory, no device;
- not executable, at most 32 MiB, UTF-8 text without control characters, and there once;
- at a path that is `codegen/index.blood`, `docs/data/coverage.json`, `docs/data/conformance.json`,
  or `aws/<package>/<name>.blood` or `aws/<package>test/<name>.blood` for a `<package>` of the
  `generate` lines of the checkout's `generate.sh`.

A file keeps the mode it has, and nothing is written through a link of the checkout. So what an
update can change is generated Blood, two files of numbers and five edits the script made itself:
no script, no workflow, and no source outside the directories of the generated clients.

`--pr DIR` is for the workflow, and keeps one pull request, from the branch `deps/aws-models`:

- For `moved` with an update, it takes the update as `--apply` does, commits it as
  `github-actions[bot]`, and pushes that one commit to the branch, which it makes or replaces. It
  pushes to no other branch, and only when the files of the branch would change. It opens the
  pull request, or rewrites its title and text. Both are written again by `--pr` itself, from
  the two commits and from the lists of `DIR`, each inside a code block: the `title` and
  `body.md` that `DIR` came with are not used. When it
  pushed, it starts CI and the build of the site on the branch (`gh workflow run`), since a push
  made with the token of a workflow starts none, and a comment links the run and says when the
  run is expected to be red. An open issue `AWS models moved:` is closed, with the number of the
  pull request.
- For `moved` without one (`gone`, `failed`), it keeps the issue
  `AWS models moved: <pinned> → <latest>`, with the label `models`, the way
  [`watch-links.sh`](#watch-links) keeps its own. A pull request that is open stays as it is.
- For `current` it closes the pull request, deletes the branch, and closes the issue.

A branch that holds a commit of somebody else is left as it is, and a pull request of the same
title that was closed without merging is not opened again. When the repository does not let
workflows open pull requests, it fails and names the setting. It needs `gh`, `GH_TOKEN`, `GH_REPO`
and a checkout that may push. `--print DIR` runs the commands that read and prints the push and
the commands that would write.

`--verdict [BASE]` is the step of CI that makes a pull request red when its update breaks
something; `BASE` is a Git revision, `origin/main` by default. When the checkout pins the models
`BASE` pins, there is nothing to judge, and it says so in a second. Otherwise it fetches both
model sets, writes every client from each with the generator of the checkout, and runs
`check-models-update.sh`. It ends with the status 1, naming each line:

- when the update changes or removes something a program may name and
  <SourceLink path="api/models-accepted.txt" /> does not have that line;
- when that file has a line the update does not change or remove.

`--accept [BASE]` makes the same comparison and writes its lines under "Changes or removes" below
the head of that file. Commit it on the branch: the review sees what is accepted, and
[the release is a minor one](/project/compatibility#generated) whose notes list those lines.

Everything that comes out of a model goes into the text inside code blocks, cut to a length GitHub
takes, and never into a command: a name in a model cannot mention a person or start a link.

The exit status is 0 whenever the script could say what it found. A breaking update and a
generator that refuses a newer model are findings, and the text says them. It is 1 when the
self-test fails or `--verdict` finds a line that is not accepted, and 2 when the script could not
look or could not write: a usage error, no `python3`, no Blood when models changed, GitHub did not
answer, a directory that holds no models, a generator that did not build, crashed or was killed,
a `DIR` that was written for another pin or holds something that is refused, `git` or `gh`
refused.

`--self-test` needs no models, no Blood and no network. It counts models it writes itself, writes
the text for each thing an update can do and checks that the lines that break come first and that
nothing of a model is outside a code block, and judges lines that are accepted, accepted in part,
and of an earlier update. It takes an update in a repository it makes, and holds what `--apply`
changed against a list. It has archives refused, each for its reason and with nothing
written: a workflow, a script, a hand-written source, a path that climbs out, an absolute one, a
symbolic link, a hard link, an executable file, a file that is no text, a file of more than
32 MiB, a list that deletes a script. And it runs `--pr` against that repository and a `gh` of its
own: a first pull request, the day after, a default branch that went on, an update that breaks,
a pull request a person closed, an archive that is refused, an update that could not be made, a
branch somebody committed to, and a pin that caught up. CI runs it on every push.

It needs `python3`, `git` and `tar`, and for models that changed what `generate.sh` needs.

## `watch-blood.sh` {#watch-blood}

New in 1.7.0.

```sh
scripts/watch-blood.sh                # asks GitHub which releases Blood has
scripts/watch-blood.sh --try          # and makes the move to the newest in a scratch copy, and type-checks it
scripts/watch-blood.sh --out DIR ...  # keeps what it found in DIR
scripts/watch-blood.sh --apply        # makes the move in this checkout, and commits nothing
scripts/watch-blood.sh --pr DIR       # makes the pull requests say what DIR says
scripts/watch-blood.sh --print DIR    # prints what --pr would push and ask of `gh`
scripts/watch-blood.sh --self-test
```

Says whether [Blood](https://github.com/anomalyco/blood) has a release newer than the one
`workspace.blood` pins, and makes the mechanical part of the move to it. What it finds is the
title, the text and the files of one pull request, and [a workflow](#blood-daily) runs it once a
day.

A release is a tag `vX.Y.Z`, read with `git ls-remote`. Any other tag is not looked at, so a
pre-release is never the latest. When no release is newer than the pin, it says so and ends.

**The move** (`--try`, `--apply`). It fetches the archive of the newest release for this system
and the `SHA256SUMS.txt` of the same release, holds the one against the other, and unpacks the
archive into a scratch directory, with a scratch `HOME`. Then, with that toolchain, in a copy of
the files of the checkout (`--try`) or in the checkout (`--apply`):

| What | How |
|---|---|
| `.github/actions/setup/blood-toolchain.sha256` | The sums of the four archives, from `SHA256SUMS.txt`, and of the two installers, computed over what is served at the tag |
| `.github/actions/setup/blood-earlier.sha256` | Gains the sum of the old archive for Linux, which [`check-generator-compat.sh`](#check-generator-compat) installs |
| `telemetry/package.lock` | [`telemetry.sh pkg update`](#telemetry), then `pkg fetch`: Blood's own packages at the new tag. Before the rules, since 1.8.0: the `blood rewrite` of 0.0.27 refuses a workspace whose lock file is behind |
| Whatever Blood's migration rules change | `blood rewrite --to NEW --from OLD --apply`, in the telemetry workspace and then at the root |
| `workspace.blood`, `telemetry/workspace.blood` | The pin |
| `baws/main.blood`, `README.md` | The version `baws doctor` is written for, the badge and the install lines |

With `--try`, `blood check` then runs in the copy. A step that fails is a finding and not an
error: the text says it, with the end of what was printed inside a code block, and the rest of
the move is made. That Blood is one this repository pins no sum for, so `--try` belongs where
nothing can be written.

The move writes no manifest. When the new Blood refuses a `workspace.blood` as it is, which
0.0.27 did for a `Grant` without a `source`, no `blood` command runs in that workspace, the
lock file and the rules among them. The text then says that Blood's migration rules could not
run, in which workspace, and the lines in which Blood says why; `--apply` prints the same. A
person changes the manifest and runs `--apply` again.

With `--out DIR`, the directory holds `state` (`current`, `moved`, or `waiting` when the release
has no archive yet), and for `moved` the `versions`, the `title` (`Blood: <pinned> → <latest>`),
`body.md`, `summary`, `try` (`passed`, `failed` or `not tried`) with `try.log`, and under `move/`
the paths the move changed and those files.

**`--pr DIR`** keeps one pull request from the branch `deps/blood`, the way
[`watch-crt.sh`](#watch-crt) keeps its own; <SourceLink path="scripts/watch-pr-lib.sh" /> is what
the two newer scripts share. It runs nothing of `DIR` and nothing of Blood. It takes the two
versions, held to their shape, and the files, each held first: a path git tracks in the checkout,
of a kind a move changes (the two files of sums, `README.md`, `telemetry/package.lock`, a `.blood`
file, a file under `scripts/` or `docs/`), a regular file and no link, within a size and a count.
A workflow is never among them. The sums have to be the six lines of the new release, and
`workspace.blood` has to pin it. The commit is by `github-actions[bot]`, and CI and the website
are started on the branch, with a comment that links the runs.

`BLOOD_WATCH_PINNED` stands for the pinned version, to see what the script says of another pin.
The exit status is 0 whenever it could say what it found, a newer Blood that refuses this
repository included; 1 when the self-test fails; 2 when it could not look, or was handed
something it does not take. `--self-test` needs no network and no Blood, and CI runs it on every
push. `watch-blood.sh`, `watch-crt.sh`, `watch-tools.sh` and `watch-links.sh` share
<SourceLink path="scripts/watch-lib.sh" />: how release tags are read, and how one issue is kept.

## `watch-crt.sh` {#watch-crt}

New in 1.7.0.

```sh
scripts/watch-crt.sh                # asks GitHub which releases each pinned library has
scripts/watch-crt.sh --out DIR      # keeps what it found in DIR
scripts/watch-crt.sh --apply        # moves the pins of this checkout to the newest releases
scripts/watch-crt.sh --apply DIR    # moves them to what DIR says
scripts/watch-crt.sh --pr DIR       # makes the branch and the pull request say what DIR says
scripts/watch-crt.sh --print DIR    # prints what --pr would push and ask of `gh`
scripts/watch-crt.sh --self-test
```

Says whether a library of the AWS Common Runtime has a release newer than its pin in the table
of [`build-crt.sh`](#build-crt), moves the pins, and keeps one pull request that does so.
[A workflow](#crt-daily) runs it once a day.

Without an option it reads the release tags of each library with `git ls-remote`, and changes
nothing. A release is a tag such as `v1.3.3`; any other tag is not looked at. For a library
that moved and has patches under `aws/crt/patches`, it fetches the newer sources, without
building them, and says whether each patch still applies. It prints the title and the text of
the pull request.

`--apply` writes the four files that say which CRT this is:

| File | What is written |
|---|---|
| `scripts/build-crt.sh` | The tag and the commit of each library that moved, in the table |
| `baws/crt_pins.blood` | The same rows, and the SHA-256 of `build-crt.sh`. The rows are rewritten in place, so that a job without Blood can do it. Where Blood is installed, [`crt-pins.sh --check`](#crt-pins) then has to agree, and CI runs that check in any case |
| `docs/data/crt-history.json`, `README.md` | `node docs/scripts/crt-history.mjs --write`: the new CRT is listed as that of the next release |

It commits nothing, and touches nothing else. A patch, and the sentences that name the release a
patch was written against, are a person's to change.

`--pr DIR` is for the workflow. It makes the move in the checkout, commits it as
`github-actions[bot]`, and pushes that one commit to the branch `deps/aws-crt`, which it makes or
replaces. It pushes to no other branch. Then it opens the pull request, or rewrites its title
and text, and starts CI and the build of the site on the branch with `gh workflow run`, since a
push made with the token of a workflow starts none; a comment links the run of CI. It pushes only when the files of the
branch would change, so a pin that stays behind is one push. For `current` it closes the pull
request and deletes the branch. A branch that holds a commit of somebody else is left as it is,
and a pull request of the same title that was closed without merging is not opened again. When
the repository does not let workflows open pull requests, it fails and names the setting.

What comes from a library's repository is tags and commits. Each is held to its shape where it
is read, and again before `--apply` and `--pr` write it anywhere: a `v`, digits and dots; forty
hexadecimal digits. The names and the addresses of the libraries are those of `build-crt.sh`.

`CRT_WATCH_PINS` names a file that stands for the table, to see what the script says of other
pins. The exit status is 0 whenever it could say what it found, 1 when the self-test fails, 2
when it could not look or could not write. `--self-test` makes a repository with a remote and a
`gh` of its own, and runs the move and `--pr` there for a first pull request, the day after, a
default branch that went on, a pull request a person closed, moves that are not versions, a
branch somebody committed to, and pins that caught up. CI runs it on every push.

It needs `git`; `node` for the last two files; `gh` for `--pr`.

## `watch-tools.sh` {#watch-tools}

New in 1.7.0.

```sh
scripts/watch-tools.sh                # asks GitHub which releases each pinned tool has, and takes the sums of a newer one
scripts/watch-tools.sh --out DIR      # keeps what it found in DIR
scripts/watch-tools.sh --apply [DIR]  # moves the pins in this checkout, and commits nothing
scripts/watch-tools.sh --pr DIR       # makes the pull requests say what DIR says
scripts/watch-tools.sh --print DIR    # prints what --pr would push and ask of `gh`
scripts/watch-tools.sh --self-test
```

Says whether a tool that the checks fetch at a pinned version has a newer release, and moves the
pin and its sums. There are three, and Dependabot sees none of them, since each is a version and
a sum written in a script:

| Tool | Pinned in | Used by |
|---|---|---|
| The OpenTelemetry Collector, `otelcol` | `VERSION` and `SHA256_LINUX_X86_64` of [`fetch-otelcol.sh`](#fetch-otelcol) | [`check-telemetry.sh`](#check-telemetry) |
| AWS's emulator of the Lambda runtime interface | `RIE_TAG` and the two `RIE_SHA256_*` of [`check-lambda.sh`](#check-lambda) | The same script |
| The AWS Distro for OpenTelemetry Collector | `COLLECTOR_IMAGE` and `COLLECTOR_DIGEST` of `aws-proof/parts/telemetry.sh` | [The proof on AWS](/project/aws-proof) |

**The sums are computed here**, over the bytes that were fetched: the archive of `otelcol`, the
two programs of `aws-lambda-rie`, and for the image the index that `public.ecr.aws` answers for
the tag, whose SHA-256 is the digest Docker pulls by. That is trust on first use: a sum says the
file is the one served that day, and not who built it. A file of checksums the release publishes
is looked for, and the sum is held against it when it is there. The registry answers 429 at
times: it is asked five times, with a new anonymous token each time, and a tool whose files
could not be fetched is left for the next run and named in the text. Nothing that was fetched is
run.

[A workflow](#tools-daily) keeps one pull request, `Pinned tools: <tool> <version>, ...`, from
the branch `deps/tools`. `--pr DIR` takes from `DIR` one line a tool and the day, each held to
its shape (a name of the three, two tags, sums of 64 hexadecimal digits), and writes them into
the three scripts itself: no file of `DIR` reaches the checkout. AWS Emulator is not watched:
`install-aws-emulator.sh` installs the latest package of AWS's LTS channel. The exit status is 0
whenever it could say what it found, 1 when the self-test fails, and 2 when it could not look.
`--self-test` needs no network, and CI runs it on every push.

## `proof-issue.sh` {#proof-issue}

New in 1.7.0.

```sh
scripts/proof-issue.sh --jobs FILE [--out DIR]   # reads how the jobs of a run ended
scripts/proof-issue.sh --issue DIR               # makes the issues say what DIR says
scripts/proof-issue.sh --print DIR               # prints the `gh` commands --issue would run
scripts/proof-issue.sh --self-test
```

Keeps one issue, **AWS proof failed** (label `aws-proof`), about a scheduled run of
[the proof on AWS](/project/aws-proof#schedule). `FILE` is the jobs of the run as GitHub's API
gives them, one JSON object a line. When every job succeeded, the state is `current` and an open
issue is closed. Otherwise the text names the parts that failed and links the run. When the job
that sweeps the account did not succeed, the text begins by saying that the account is not known
to be clean and that what is left may cost money. It reads no log and asks AWS nothing.
`--self-test` needs `jq` and no network, and CI runs it on every push.

## `dependabot-merge.sh` {#dependabot-merge}

New in 1.7.0.

```sh
scripts/dependabot-merge.sh --verdict NUMBER          # puts the label `automerge` on a pull request, or takes it off
scripts/dependabot-merge.sh --merge BRANCH COMMIT     # merges the pull request of that commit, when it may be
scripts/dependabot-merge.sh --merge-all               # the same, for every open one that has the label
scripts/dependabot-merge.sh --print ...               # prints the `gh` commands that write, and runs those that read
scripts/dependabot-merge.sh --self-test
```

What <SourceLink path=".github/workflows/dependabot.yml" /> runs:
[Contributing](/project/contributing#dependabot-merges) says when a pull request is merged.

`--verdict` is told the ecosystem and the kind of the update by the workflow
(`DEPENDABOT_ECOSYSTEM`, `DEPENDABOT_UPDATE_TYPE`, which `dependabot/fetch-metadata` reads). The
label goes on for a patch or a minor update of `github_actions` or `npm_and_yarn`, and comes off
for anything else, an update whose kind is not known included.

`--merge` trusts the label for the kind of the update only, and holds the rest again: the author
is `dependabot[bot]`; the branch is `dependabot/github_actions/...` or
`dependabot/npm_and_yarn/...` of this repository, and its head is `COMMIT`; it is no draft; every
commit is Dependabot's, made by GitHub (`web-flow`) and signed; the check
"Is it a patch or a minor update" ended well for `COMMIT`, so the label is of this head and not
of one Dependabot has replaced since; and the files are workflow files only, or `docs/package.json`
and its lock only. Then the checks of the commit: `CI` and `Build the website` succeeded, and no
other failed or is still running. The merge is a squash that names the commit it read the checks
of, so a branch that moved in between is not merged. After it the script starts `ci.yml` and
`website.yml` on the default branch, deletes the branch and comments.

The exit status is 0 whenever it could say what it did, "nothing" included, and 2 when `gh`
refused. `--self-test` runs every case on a `gh` it writes itself, and CI runs it on every push.

## `watch-links.sh` {#watch-links}

New in 1.7.0.

```sh
cd docs && npm ci && npm run build && cd ..
scripts/watch-links.sh [--out DIR]    # asks for every address the built site links to
scripts/watch-links.sh --issue DIR    # makes the issues say what DIR says
scripts/watch-links.sh --print DIR    # prints the `gh` commands --issue would run
scripts/watch-links.sh --self-test
```

Runs `node docs/scripts/links.mjs --external` on the built site, and keeps one issue,
**Website: dead links** (label `website`). <SourceLink path="docs/scripts/links.mjs" /> has two
uses. Without an argument it is the last step of `npm run build`: every link inside the site has
to lead to a page or a file, and to an element with that id when it names an anchor, which
VitePress does not look at. With `--external` it asks for each address that leaves the site,
once:

| Answer | Counted as |
|---|---|
| 200 to 399, after redirections | Alive |
| 404 or 410 twice, or a host that does not exist | Dead |
| 401, 403, 429, an error of a server, no answer in time, each after three tries | Could not check: listed apart, and never dead |

The links into this repository on GitHub, several hundred, are not asked of GitHub: the path is
looked for in the checkout. No more than two requests are open to one host. On a machine that
resolves no host name at all, a host that does not resolve is "could not check". The exit status
is 0 whenever it could say what it found, and 2 when there is no built site. `--self-test` makes
a site and a server on this machine, needs Node and no package, and CI runs it on every push.

## `check-generator-compat.sh` {#check-generator-compat}

```sh
scripts/check-generator-compat.sh                  # every tag in api/generator-compat.txt
scripts/check-generator-compat.sh REF...           # these tags, commits or trees instead
scripts/check-generator-compat.sh --coverage OUT   # whether its services still reach every name
```

Checks that the runtime of the checkout still compiles what the generators of earlier releases
wrote, and that the checked-in clients still are what those releases promised. `baws add`
writes generated code into a project, and that code stays as it was written when the project
moves to a newer release:
[A client in your project](/project/compatibility#generated-yours).

For each `REF` it:

1. takes the sources of the `REF`, with `git archive`. A tag that is not here is fetched;
2. builds the generator of the `REF`, from those sources, with the Blood the `REF` pins;
3. fetches the models of 27 services at the commit the `REF` pins, and generates their clients,
   with their test layers when the `REF`'s generator writes those.
   `MODELS_DIR` names a `models` directory to generate from in place of the fetch;
4. type-checks those clients together with the runtime of the checkout;
5. compares the clients checked in at the `REF` with those of the checkout, with
   `check-models-update.sh`. A difference that changes or removes fails when the checkout has the
   minor version of the `REF`, read from `aws.VERSION`. When the minor differs it is printed, for
   the release notes.

The 27 services are chosen so that their clients together use every name generated code uses of
the runtime: the functions and types of `aws.internal`, the traits, the support namespaces, and
every key of an `@aws....(...)` attribute, with its value where the value picks a path of the
runtime. The first ten are the clients people use most, one for each protocol and kind of code,
and each of the others brings a name the first ten do not use. `--coverage OUT` checks the choice:
it reads a workspace written by `generate.sh --all --test`, collects those names over every service
and its test layer, 205 of them over the 458 models of today, 78 in `aws.internal`, and fails when the 27 clients reach
one of them by none, naming it and a service that uses it. CI runs it in the job that generates
every client. From 1.5.0 it is written in Blood, [`coverage` of `aws.tools`](#tools); the rest of
the script is shell, as it was.

<SourceLink path="api/generator-compat.txt" /> lists the tags, one a line, under the rule itself:
what generated code uses of the runtime only grows within a major version. It holds the first release
of the major and every minor since, which is `v2.0.0` today: the tag of a minor is added in the change
that follows its release, by [`prepare-release.sh`](#prepare-release) from 1.7.0, when it sets
the next version. A list without a tag would pass, and the script would say that nothing was
checked. CI runs it twice on every push: for the list, and for the commit under test, which makes
steps 1 to 5 run for a generator before its release is listed. CI's checkout is shallow and has no
tags: the script fetches each listed tag it does not find, alone, from `origin`.

When step 4 fails, a change to the runtime broke generated code that users have. The fix is to
bring back what that code calls, where an old function can stay beside the new one, or to keep the
change for the next major version.

## `crt-pins.sh` {#crt-pins}

*New in 1.1.0.*

```sh
scripts/crt-pins.sh           # write baws/crt_pins.blood again
scripts/crt-pins.sh --check   # fail when it is not what this would write
```

Writes <SourceLink path="baws/crt_pins.blood" />: the libraries of the table of
[`build-crt.sh`](#build-crt), each with its tag and its commit, and the SHA-256 of every patch under
`aws/crt/patches`. Those are what the manifest of an archive says the archive was built from, in its
`library:` and `patch:` lines, and [`baws doctor`](/reference/baws#doctor) holds the manifest of an
installed CRT against them to tell the same CRT under another release's number from another CRT.
With them it writes the SHA-256 of `scripts/build-crt.sh` itself, which a manifest has in its
`build-script:` line: the same libraries built with other flags are another CRT. The patches are
listed in the order of their names as bytes, so that the same file is written on every machine. A
program runs no script, so `baws` carries the table as a constant; this script keeps the two one.
Run it after a pin or a patch changes. `check-add-client.sh` runs it with `--check`, and ends with
status 1 and the lines that differ when the file is stale. From 1.5.0 it is written in Blood,
[`crt-pins` of `aws.tools`](#tools), and writes the file the shell script wrote, byte for byte;
it still asks `build-crt.sh --pins` for the table, and so needs `sh` as well as Blood.

`--check` also reads <SourceLink path="docs/data/crt-history.json" />, the file behind
[the table of which CRT each release was built on](/project/compatibility#crt-releases): its first
entry has to name the same libraries, tags, commits and patches, and the same `build-crt.sh`. So a
pin that moves fails here until `node docs/scripts/crt-history.mjs --write` has been run and what
it wrote is checked in.

## `install-baws.sh` and `install-baws.ps1` {#install-baws}

*New in 1.1.0.*

```sh
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.1.0/scripts/install-baws.sh | sh -s -- --version v2.1.0
scripts/install-baws.sh --version v2.1.0     # the same, from a clone
```

```powershell
$f = Join-Path $env:TEMP 'install-baws-v2.1.0.ps1'; try { irm https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.1.0/scripts/install-baws.ps1 -OutFile $f; powershell -NoProfile -ExecutionPolicy Bypass -File $f -Version v2.1.0 } catch { throw }
```

The line for PowerShell saves the script under a name of its own in the temporary directory and
runs that file in a PowerShell of its own with `-ExecutionPolicy Bypass`: a Windows as it is
installed runs no script file. When the download fails, nothing is run. In a clone:
`powershell -NoProfile -ExecutionPolicy Bypass -File scripts\install-baws.ps1 -Version v2.1.0`.

Install [`baws`](/reference/baws#install) from the program a release carries for this system. No
Blood, no clone and no build are needed. `--version vX.Y.Z` (`-Version` in PowerShell) is required
and is the tag of a release: there is no "latest". `baws version` prints the line with its own tag.

| System | Script | The program of the release | Where it goes by default |
|---|---|---|---|
| Linux x86-64 | `install-baws.sh` | `baws-<version>-linux-x86_64` | `$HOME/.local/bin/baws` |
| Linux arm64 | `install-baws.sh` | `baws-<version>-linux-arm64` | `$HOME/.local/bin/baws` |
| macOS arm64 | `install-baws.sh` | `baws-<version>-macos-arm64` | `$HOME/.local/bin/baws` |
| Windows x86-64 | `install-baws.ps1` | `baws-<version>-windows-x86_64.exe` | `%LOCALAPPDATA%\blood-aws\bin\baws.exe` |

What both do, in this order:

1. Hold the version to the form of a tag, `vX.Y.Z` or `vX.Y.Z-rc.1`, before it becomes part of an
   address or of a file name. Anything else is a usage error, status 2: no version at all, and
   an argument the script does not have, as well.
2. Say which program this system takes. On any other system they end with status 3 and the line
   that builds `baws` from source, `blood build baws.main --release -o baws`. On a Mac with an
   Intel processor `install-baws.sh` names no build: there is no `baws` for it, because Blood has
   no toolchain for that system.
3. Fetch `SHA256SUMS` and the program from
   `https://github.com/OWNER/NAME/releases/download/<version>/`, over HTTPS alone with TLS 1.2 or
   newer, through the redirect as well (`curl --proto '=https' --proto-redir '=https' --tlsv1.2`,
   with `-q` so that no `~/.curlrc` adds an option; in PowerShell the script follows each
   redirect itself, at most five, and takes none that is not `https://`). No more than 1 MiB
   of `SHA256SUMS` and 256 MiB of the program are read: the transfer is ended there. Both go
   into a temporary directory.
4. Refuse the program when `SHA256SUMS` has no line for it, more than one, or another SHA-256 than
   the file that was fetched has (`sha256sum` or `shasum`; `Get-FileHash` on Windows).
5. Only then make the directory, when it is not there, and put the program in place: the file
   is copied beside its place under a name nobody could tell, read again and held to the same
   SHA-256, made `0755`, and renamed over the `baws` that was there, which is one step: that
   `baws` is replaced whole or stays as it was. On Windows a `baws.exe` that is there is replaced
   with `ReplaceFile` (`[System.IO.File]::Replace`), which leaves the old program or the new
   one and fails, with status 1, where the old one is running. A run that is refused or
   interrupted leaves nothing behind, not a directory either.
6. Print where it is, its SHA-256, the `gh attestation verify` command that asks GitHub who built
   it, and, when the directory is not on the `PATH`, the line that puts it there.

The SHA-256 says that the file is the one the release holds. Who built it is what the command of
the last step answers: it names the repository, the release workflow, the tag and
`--deny-self-hosted-runners`. The scripts do not run it, because it needs `gh`, logged in.

| Variable | Meaning |
|---|---|
| `BAWS_INSTALL_DIR` | The directory `baws` goes into, by its full path. It is made when it is not there |
| `BAWS_REPOSITORY` | `OWNER/NAME` of the repository whose release is taken. Default: `guizmaii-opensource/blood-aws` |
| `BAWS_RELEASE_BASE` | For the tests of the scripts only: a directory of this machine that stands in for GitHub's address, as `file:///DIR` (in PowerShell the directory by its full path). No address of another machine is taken, `https://` neither: status 2. Only with it is anything but GitHub read, and the run says so in its first line |

| Status | Meaning |
|---|---|
| 0 | Installed |
| 1 | Refused, or a step failed. Nothing was installed |
| 2 | The arguments were wrong |
| 3 | No release carries a `baws` for this system |

`install-baws.sh` is one function that its last line calls, so a download that breaks off runs
nothing. `baws.exe` needs the Visual C++ runtime (`VCRUNTIME140.dll`), which the Visual Studio
Build Tools bring.

From 1.3.0 a release is not published without a `baws` for Windows. In 1.1.0 and 1.2.0 it was
best effort: for a release whose `SHA256SUMS` has no line for it, `install-baws.ps1` ends with
status 1 and says so. A release before 1.1.0 carries no `baws` at all: both scripts say so where `SHA256SUMS`
has no line for the program, or there is no such file. See [the release
workflow](/project/contributing#release-crt).

To check by hand who built a program that was downloaded, with the commit of the tag as well:

```sh
gh attestation verify baws-v2.1.0-linux-x86_64 --repo guizmaii-opensource/blood-aws \
  --signer-workflow guizmaii-opensource/blood-aws/.github/workflows/release-crt.yml \
  --source-ref refs/tags/v2.1.0 --deny-self-hosted-runners
```

## `check-install-baws.sh` {#check-install-baws}

*New in 1.1.0.*

```sh
scripts/check-install-baws.sh                  # the script, against releases made up here
scripts/check-install-baws.sh --baws PROGRAM   # and the line `PROGRAM version` prints
```

Checks `install-baws.sh`. Nothing outside a temporary directory is touched and nothing is fetched:
the releases are directories the check makes, read through `BAWS_RELEASE_BASE`.

- **A good install.** The bytes of the release, `0755`, and the lines that follow it: the SHA-256
  and the `gh attestation verify` command with the repository, the workflow and the tag.
- **What it has to refuse**, and that it then leaves nothing, not the directory it would have
  made either: a program that is another than `SHA256SUMS` lists; `SHA256SUMS` without a line
  for it (it then names 1.1.0 as the first release with a `baws`), with two, with one that is
  no SHA-256, with lines for names that only contain the program's; a release without the
  program or without `SHA256SUMS`.
- **Versions that are none**: `latest`, no version, a path, a blank, a line end, a command. Status
  2, before anything is read. The same for a `BAWS_REPOSITORY` that is no `OWNER/NAME`, or
  whose name is `.` or `..`.
- **Another system.** `uname` is played by a script: each system a release has a `baws` for takes
  its own, and any other ends with status 3 and the line that builds from source. A Mac with an
  Intel processor ends with status 3 and the line that says there is no `baws` for it, and no
  build is named.
- **A `baws` that is there** is replaced by a rename and left as it was by a refused run; a
  symbolic link in its place is not written through; an interrupted run ends with 143 and leaves
  nothing.
- **A directory with blanks and a quote** in its name: the two commands the script prints are run
  as a shell reads them. **The hint about `PATH`** is there when the directory is not on it.
- **The address.** Without the test variable `curl` is asked for GitHub's address and no other,
  with the options above; a test variable that is not `file:///DIR`, an `https://` address
  among them, is refused with status 2 and `curl` is not asked.
- **On the standard input of `sh`**, beside a program called `sh` that nothing may run; and the
  script cut short at any tenth, or without its last line, installs nothing.
- **With `--baws PROGRAM`**: `PROGRAM version` prints the line with its own tag; what follows the
  `|` installs `PROGRAM` from a release of that tag, and what precedes it asks `curl` over HTTPS
  with TLS 1.2.

CI runs it with `--baws` on Linux and macOS.

## `check-install-baws-ps1.sh` {#check-install-baws-ps1}

*New in 1.1.0.*

```sh
scripts/check-install-baws-ps1.sh                  # the script, against releases made up here
scripts/check-install-baws-ps1.sh --baws PROGRAM   # and PROGRAM, installed by it, runs
```

Checks `install-baws.ps1` with the PowerShell of the machine, `pwsh`; on Windows it runs in Git
Bash, as the steps of CI do. It is shorter than the check above: what the two scripts share in
words is checked there. The releases are directories it makes, read through `BAWS_RELEASE_BASE`.

- **On any system that has `pwsh`**: the script is PowerShell that `pwsh` reads whole; a version
  that is none, no version, an argument it does not have, or a `BAWS_REPOSITORY` that is none,
  ends with status 2 before anything is read. The line of the documentation is run as it is
  written there, with a `powershell` and an `irm` that are played: a download that fails runs
  nothing, not the file an earlier run left under that name, and a download that succeeds runs
  that file with `-ExecutionPolicy Bypass` and the version.
  On a system that is not Windows the script then ends with status 3 and the line that builds from
  source, and the check stops there.
- **A good install**, on Windows: `baws.exe` is the file of the release; the lines that follow say
  where it is, its SHA-256 and the `gh attestation verify` command with the repository, the
  workflow and the tag. With `--baws PROGRAM` the installed program is run.
- **What it has to refuse**, with status 1, leaving nothing and leaving a `baws.exe` that was there
  as it was: a program that is another than `SHA256SUMS` lists; `SHA256SUMS` without a line for
  it, with two, or with one that
  is no SHA-256; a release without the program or without `SHA256SUMS`. A refused run makes
  no directory.
- **A `baws.exe` that is there** is replaced by a good install, and nothing is left beside it.
- A `BAWS_RELEASE_BASE` that is not a directory by its full path, an `https://` address among
  them: status 2.

CI runs it with `--baws` in the Windows job.

## `package-baws.sh` {#package-baws}

*New in 1.1.0.*

```sh
scripts/package-baws.sh VERSION PROGRAM OUT
```

Copies `PROGRAM`, which `blood build baws.main --release` wrote on this machine, to
`OUT/baws-VERSION-PLATFORM`, where the platform is the one of this machine as the installers name
it, with `.exe` after it on Windows. It prints the line of `SHA256SUMS` for that file. The file is
the program byte for byte: nothing is packed, stripped or signed. `VERSION` has the form the
installers take, `v2.1.0` or `v2.1.0-rc.1`; anything else is status 2. The job that builds `baws`
for a release calls it, and CI does on every push.

## `check-baws-runs.sh` {#check-baws-runs}

*New in 1.1.0.*

```sh
scripts/check-baws-runs.sh PROGRAM                # `version` is held against the checkout
scripts/check-baws-runs.sh PROGRAM --tag v2.1.0   # and against the tag of a release
```

Runs a built `baws` in an empty directory, with an empty home and a bare environment:

- `PROGRAM version` says `baws X.Y.Z`, the `aws.VERSION` of the checkout, and the Blood that
  `workspace.blood` pins.
- With `--tag`, that version is also the one the tag names: `v2.1.0` and its rehearsal
  `v2.1.0-rc.1` both name 2.1.0. A tag of another version ends with status 1.
- `PROGRAM list sqs` prints the line of Amazon SQS.
- Nothing was written into the directory or the home.

It builds nothing and needs no Blood. The release workflow runs it on each program, on a machine
that did not build it, before anything is signed.

## `brew-formula.sh` {#brew-formula}

*New in 1.1.0.*

```sh
scripts/brew-formula.sh VERSION [SHA256SUMS-file]
scripts/brew-formula.sh v2.1.0 > Formula/baws.rb     # in a clone of the tap
```

Prints the Homebrew formula of `baws` for a release: the class `Baws`, with one address and one
SHA-256 for each of `baws-VERSION-macos-arm64`, `-linux-x86_64` and `-linux-arm64`. The sums are
those of the release's `SHA256SUMS`: the file given, or without one the release's own, fetched
over HTTPS alone. With `BAWS_REPOSITORY` another repository is asked.

- A formula is written only when the sums name each of the three programs once, with a SHA-256.
  Otherwise nothing is printed and the status is 1. So it runs after the release workflow has
  attached its files.
- The file of a release is the bare program, so `install` puts the file of the download into
  `bin` as `baws` and makes it executable.
- There is no `baws` for a Mac with an Intel processor: Blood has no toolchain for that system.
  The formula loads there, and its `install` ends with a line that says so.
- For a pre-release the formula's test asks for the version the program names: 2.1.0 for
  `v2.1.0-rc.1`. A formula of a pre-release is for a rehearsal, not for the tap.
- From 1.4.0 [the release workflow](/project/contributing#release-crt) runs it once the files of
  a release are attached, holds what it wrote against `brew style` and pushes it to the tap. A
  dry run of that workflow runs it on the sums of the run, and pushes nothing. By hand it is
  for a release whose run could not push.

| Status | Meaning |
|---|---|
| 0 | The formula was written |
| 1 | Refused, or the sums could not be fetched. Nothing was written |
| 2 | The arguments were wrong |

[Releasing](/project/contributing#releasing) says when to run it by hand.

## `check-brew-formula.sh` {#check-brew-formula}

*New in 1.1.0.*

```sh
scripts/check-brew-formula.sh
```

Checks `brew-formula.sh` on a `SHA256SUMS` it makes, with the eight lines a release has. Nothing
is fetched.

- The formula has the three programs, each address followed by the SHA-256 of that very program,
  and nothing of Windows or of the CRT. The program for macOS stands twice, once for each
  processor, and no address stands in `on_macos` or `on_linux` itself: Homebrew's style refuses
  one there.
- It is refused, and nothing is printed, when the line of one of the three programs is missing,
  is there twice, or holds no SHA-256; a version that is none is status 2.
- When `ruby` is installed, the formula is valid Ruby (`ruby -c`), and it is run against a stand-in
  for Homebrew's `Formula` that plays each system: each gets the address and the sum of its own
  program, `install` puts the download into `bin/baws`, the formula's test passes with a `baws` of
  that version and fails with another, and on a Mac with an Intel processor `install` ends with the
  line that says there is no `baws` for it, and names no build. Without `ruby` this part is left
  out, and the check says so.

This check does not run Homebrew itself. CI runs it in the Linux x86-64 job. From 1.4.0 the
release workflow runs `brew style` on the formula of a release and of a dry run, and falls back
on this check, with a warning, on a runner that has no Homebrew.

## `keep-schedules.sh` {#keep-schedules}

New in 1.7.0. GitHub switches the scheduled workflows of a public repository off "when no
repository activity has occurred in 60 days", and a repository in upkeep has such stretches. This
script enables every workflow that has a `schedule:` in the checkout, and every one GitHub says it
switched off for inactivity, with the call `PUT /repos/{owner}/{repo}/actions/workflows/{id}/enable`.
It makes no commit and pushes nothing.

```sh
GH_REPO=guizmaii-opensource/blood-aws scripts/keep-schedules.sh --print   # what it would do; reads only
scripts/keep-schedules.sh --list                                          # the scheduled workflows of the checkout
scripts/keep-schedules.sh --self-test                                     # against a stand-in for gh
```

| State GitHub gives a workflow | What the script does |
|---|---|
| `active` | Enables it again: the call is the sign of life |
| `disabled_inactivity` | Enables it, and says so as a warning of the run |
| `disabled_manually` | Leaves it off, and says so: a person switched it off |
| Any other | Leaves it, and fails |
| Not known to GitHub | Says so: a workflow that is not yet on the default branch |

The scheduled workflows are found, not listed: each file under `.github/workflows` whose `on:`
has a `schedule:`, which `--list` prints. On 2026-12-28 those are the four watches, the weekly
fuzzing, proof on AWS and look at the website's links, and "Schedules" itself. One that is added
is kept without a change to the script.

After the calls it asks again, and fails when one of them is not `active`. Status 0, 1 when a
scheduled workflow is not active, 2 when it could not look or could not write.

**What is assumed.** GitHub documents the sixty days, and that the call sets a workflow to
`active`. It does not say what "repository activity" is, nor that enabling a workflow that is
active starts the sixty days anew: that is what the script counts on, and it has not been seen
here. So two workflows run it:

| Workflow | When | What its one job may do |
|---|---|---|
| <SourceLink path=".github/workflows/schedules.yml" />, "Schedules" | Mondays at 06:11 UTC, and by hand | Read the repository, write to Actions |
| <SourceLink path=".github/workflows/schedules-guard.yml" />, "Schedules (guard)" | At every push to `main`, at every release a person publishes, and by hand | The same |

The second has no schedule, so GitHub never switches it off for inactivity. Should the
assumption be wrong, the schedules go off after sixty quiet days, the first among them, and
the next push to `main` switches all of them on again. Without a push, a person starts "Schedules
(guard)" from the Actions page: GitHub says by e-mail when it switches a schedule off.

## `rerun-unstarted.sh` {#rerun-unstarted}

New in 1.7.0. GitHub's runners for macOS on arm64 are short at times: a job waits fifteen
minutes, is ended as cancelled without having run a step, and the run is red though nothing
of the repository failed. This script reads a run that has ended and runs its failed jobs
again (`POST /repos/{owner}/{repo}/actions/runs/{id}/rerun-failed-jobs`) when that is all that
happened.

```sh
GH_REPO=guizmaii-opensource/blood-aws scripts/rerun-unstarted.sh --print RUN   # what it would do, and why; reads only
scripts/rerun-unstarted.sh --self-test
```

A run is run again when all of this holds:

1. It ended as a failure or as cancelled.
2. It has had fewer than five attempts (`RERUN_MOST`), the first one counted.
3. No job of it ran a step that failed or was cancelled. A job that is no success has to be one
   that has no step at all, one whose first step, "Set up job", failed and no other ran, or the
   job `CI` of `ci.yml`, which only reports the others.
4. Nobody cancelled it. GitHub writes on a job why it ended, and a job that was not started is
   read for "The run was canceled by @…" and for "Canceling since a higher priority waiting
   request … exists", which is a newer push taking the run's place.
5. Something says that a runner was missing: "The job was not acquired by Runner" on a job
   that was not started, or a job that failed in "Set up job". The second is run again once
   only: a set-up that fails twice is more likely an action that cannot be fetched.

**What it cannot tell.** GitHub serves those reasons (the annotations of a job) to anybody for a
public repository. Where they cannot be read, a job that was queued and not started is taken to
have had no runner when it waited fourteen minutes or more, and a person who cancels a run at
that very moment is then taken for a missing runner.

<SourceLink path=".github/workflows/rerun.yml" />, "Run again what got no runner", runs it
when a run of one of the workflows it names has ended as a failure or as cancelled: CI, the
website, the release workflow, "Verify a release", the fuzzing, the four watches (of AWS's
models, of Blood, of the CRT and of the pinned tools), "Website links", "Schedules" and
"Schedules (guard)". A workflow that is added to the repository is added to that list when a
missing runner should not leave it red. Three are not on it: "Release", whose publishing job
waits for an approval; the proof on AWS, which makes things in an account; and "Dependabot
merges", which merges, and is started again by the next run of CI or of the website that ends
for the pull request, or by hand, for every open one. The watches are there with the job that pushes a branch: a job is run
again only when no step of it ran, so it has pushed nothing, and it forces its one branch to one
commit and edits its one pull request, which done twice is done once. It is a `workflow_run` workflow: it runs the
file of the default branch with a token that may write to Actions, for runs of any branch. So it
takes the number of the run and nothing else from it, checks out the default branch, and runs
nothing of the run that ended. Its one job may read the repository and write to Actions.

## `prepare-release.sh` {#prepare-release}

New in 1.7.0. The change that sets the version of a release was made by hand until then, with
`git grep` on the old version. This script makes the part of it that follows from the number,
and says what is left. It commits nothing.

```sh
scripts/prepare-release.sh X.Y.Z           # set the version in this checkout, then check it
scripts/prepare-release.sh --check X.Y.Z   # change nothing: is this checkout ready to be released as X.Y.Z?
scripts/prepare-release.sh --self-test
```

With OLD the version of the checkout and NEW the one it is given, it reads every tracked file
of text but those that are history (`api/generator-compat.txt`, `docs/guide/upgrading.md`,
`docs/data/crt-history.json`, the notes under `releases/`):

- a tag `vOLD` becomes `vNEW`, but not on a line of a page that also names the tag of another
  release, which is a list of releases and for a person;
- a bare OLD becomes NEW where it is the version of the checkout: between quotes and after
  `blood-aws/`, `aws.codegen ` and `baws ` in a file of Blood, which covers every `package.blood`,
  the generated ones too; the same in a page, with a few sentences that say what the current
  version is; and everywhere in a script or a workflow but after "new in", "from", "since" and
  the like. "New in OLD" stays;
- `api/generator-compat.txt` gains `vOLD` as its last line, when OLD is a minor (`X.Y.0`) of the
  major of NEW and is not there yet: the change that sets NEW is the one that follows the
  release of OLD. At a new major the list starts again, by hand, and the script says so;
- then `node docs/scripts/crt-history.mjs --write` lists the version, and `releases/NEW.md` is
  started as a draft: the notes of OLD with the tag changed, under a first line that says so.

What it leaves to a person, and names when it ends: the section of
[Upgrading](/guide/upgrading), the roadmap, which Blood the release is written for, the
sentences that count tests and declarations, and the notes. Tried on the change that made 1.6.0:
of its 91 files the script wrote 81 as they were committed, and in the ten others, which are
pages written for that release, 60 of the 61 lines it changed. The one it got wrong was a tag
that was history. So what it writes is read, with `git diff`, before it is committed.

`--check` holds that `aws.VERSION` is the version, that every tracked `package.blood` carries it
and every generated client names its generator, that the README installs the tag, that
Upgrading has a section for it, that `docs/data/crt-history.json` lists it, that
`api/generator-compat.txt` has every earlier minor of its major which that file lists, and that
`releases/X.Y.Z.md` is there, is no draft and is short enough for GitHub. It builds nothing: CI
does. Status 0 when the checkout is ready, 1 when something is missing, 2 for usage.

## `release.sh` {#release}

New in 1.7.0. The steps of <SourceLink path=".github/workflows/release.yml" />, "Release", which
a person starts on `main` with a version: [Releasing](/project/contributing#release-button) says
how. It sets no version, moves no tag and deletes none.

| Step | What it does | What its job may do |
|---|---|---|
| `check X.Y.Z [COMMIT]` | Reads only. The checkout is the head of the default branch, and the commit that was given, when one was; `prepare-release.sh --check` passes; the tag and the release are not there; the version is later than every release; CI passed for the push of the commit; the environment `release` is there and held to chosen branches. A Blood newer than the pinned one is a warning | Read the repository, the runs and the environment |
| `rehearse COMMIT` | Starts the release workflow as [a dry run](/project/contributing#rehearsal) on the default branch and waits for it: it has to succeed, for that commit | Start a workflow, read its run |
| `publish X.Y.Z COMMIT` | Sees once more that the tag is not there, creates the release `vX.Y.Z` at the commit, which creates the tag, with `releases/X.Y.Z.md` as its notes, sees that the tag names the commit, and starts the release workflow for the tag | Write to the contents of the repository, start a workflow. The job waits for the approval the environment `release` asks |
| `follow X.Y.Z RUN` | Waits for that run, and starts [the verification](#verify-release) when it has not started by itself after two minutes | Start a workflow, read runs |

A release that a job creates with its own token starts no workflow: GitHub makes no `release`
event of it. A workflow that is started by name is the exception, and the release workflow takes
a run started by hand for a tag that has a release, so `publish` starts it. CI does not run once
more for the tag, as it does when a person publishes a release: what that run adds, a program
that depends on the packages by the tag, is a part of the verification.

A run it waits for is asked for once a minute, for three hours at most. One that ends without
success is given five minutes to be started again, by [`rerun-unstarted.sh`](#rerun-unstarted)
or by a person, before the wait ends as a failure.

## `verify-release.sh` {#verify-release}

New in 1.7.0. The release workflow checks what it is about to attach. This script asks
afterwards, of what GitHub then serves, and reads only.

```sh
GH_REPO=guizmaii-opensource/blood-aws scripts/verify-release.sh v2.1.0 files tap install
scripts/verify-release.sh --print v2.1.0 DIR files=success   # the issue DIR's results would make
scripts/verify-release.sh --self-test
```

| Part | What it holds |
|---|---|
| `files` | The release is published and carries the nine files by their names, and no other `baws` or archive; `SHA256SUMS` has a line for each of the eight, and each file as it is downloaded has that SHA-256; `gh attestation verify` says of each that the release workflow built it from the tag, at the commit of the tag, on GitHub's runners |
| `tap` | `Formula/baws.rb` of `guizmaii-opensource/homebrew-tap` names the version, and gives each of the three programs Homebrew installs the SHA-256 of the release. Skipped for a pre-release |
| `install` | The bootstrap of the tag, fetched and run as the README says, installs into a scratch directory, and the program says `baws X.Y.Z` |
| `brew` | `brew install guizmaii-opensource/tap/baws` works, and the program says `baws X.Y.Z`. Skipped for a pre-release |
| `consumer` | [`check-consumer.sh`](#check-consumer) with the repository and the tag: a program depends on the packages by the tag, and builds |

Status 0 when every part passed or was skipped, 1 when one failed. `--issue TAG DIR` then makes
the issues say it: the issue "Release vX.Y.Z: verification failed", with the label `release`, is
opened, or rewritten when it is open, and closed by the first run in which nothing fails. What a
command that failed said is in a code block of the issue.

<SourceLink path=".github/workflows/verify-release.yml" />, "Verify a release", runs it when a
run of the release workflow for a tag has ended, however it ended, and by hand:
`gh workflow run verify-release.yml -f tag=v2.1.0`. The script is the one of the default branch,
also for an old tag.

| Job | What it does | What it may do |
|---|---|---|
| Which release | Holds the tag to the form of a version and asks GitHub whether it is one. A dry run of the release workflow is for a branch, and ends the run here | Read the repository |
| The files, who built them, the tap, and an install on Linux | `files`, `tap` and `install` | Read the repository and the attestations |
| A project depends on the tag | `consumer`, in a checkout of the tag, with the Blood it pins | Read the repository |
| Homebrew installs baws on a Mac | `brew`, on `macos-15`. Not for a pre-release | Read the repository |
| One issue says what failed | `--issue` on the results of the three. It builds nothing and runs nothing of the release | Write issues |

Not looked at: the bootstrap for PowerShell and `baws.exe` on Windows, and Homebrew on Linux,
which the release workflow's own last job tries.

## The tools in Blood {#tools}

*New in 1.5.0.*

```sh
blood run aws.tools.main -- surface [--update | --print]
blood run aws.tools.main -- models-update [--adds] OLD_OUT NEW_OUT
blood run aws.tools.main -- coverage OUT_DIR SERVICE...
blood run aws.tools.main -- crt-pins [--check]
blood run aws.tools.main -- decls [--every] ROOT DIR...
blood test tools
```

No script: <SourceLink path="tools" /> is the package `aws.tools`, a member of the workspace as
`conformance/` is, and no part of `baws`, which is for the users of the library and not for its
contributors. It holds what four scripts did in Python or in shell up to 1.4.0:

| Command | The script that runs it | What it was |
|---|---|---|
| `surface` | [`check-surface.sh`](#check-surface) | Python inside the script |
| `models-update` | [`check-models-update.sh`](#check-models-update) | Python inside the script |
| `coverage` | [`check-generator-compat.sh --coverage`](#check-generator-compat) | Python inside the script |
| `crt-pins` | [`crt-pins.sh`](#crt-pins) | Shell, with `awk`, `sort` and `diff` |

The scripts are kept, each a few lines that start the tool in the root of the repository: their
names are in `api/surface.txt`, in `baws/crt_pins.blood`, in the messages and in what people have
written down, and nothing that runs one has to change. A tool says what its script said, on the
same stream and with the same status, and writes the same bytes: for 1.5.0, and for that
release alone, a script held the tools against the Python of 1.4.0 on every push, byte for byte
(`check-tools-port.sh`, which 1.6.0 removed; the tag `v1.5.0` has it). `decls` has no script: it prints
the lines the reader gives for a directory, which is how to look at what `surface` and
`models-update` compare.

<SourceLink path="tools/decls.blood" /> is the reader of Blood declarations the first three
share, which was the Python module `scripts/blood_decls.py`: it reads the sources and builds
nothing, and knows declarations on one line and on several, attributes, doc comments, strings
with `${...}` in them and raw strings. A source it cannot read stops the tool that asked, with
status 2, and never gives half a list. Blood's standard library has no regular expressions, so
what the Python matched with them is read byte by byte here.

The package depends on Blood's standard library alone: it links no CRT and nothing of the
runtime, so a job that has Blood and no CRT runs it. The first run builds it, which takes some
seconds, and Blood keeps the build. Its tests, which `blood test` runs with the others, read and
write an in-memory file system and no file of the checkout.

What stays as it is, and why:

| Script | Why it is not in Blood |
|---|---|
| `build-crt.sh`, `install-crt.sh`, `package-crt.sh` | They build and install what Blood links, with CMake and a C compiler, and run on a machine before anything of this repository is built |
| `install-baws.sh`, `install-baws.ps1` | People run them from a URL on a machine that may have no Blood, to get what would run them |
| `install-aws-emulator.sh`, `fetch-models.sh` | A download, a signature or a sum, and a package manager: programs of the system, called one after another |
| `brew-formula.sh`, `package-baws.sh` | The release workflow runs them in jobs that have no Blood, and the first is run by hand in a clone of the tap |
| The `check-*.sh` that make a project, a release or a machine up and run `blood`, `baws` or an installer in it; `integration.sh`, `fuzz.sh`, `generate.sh`, `telemetry.sh`, `watch-models.sh`, `watch-blood.sh`, `watch-crt.sh`, `watch-tools.sh`, `watch-links.sh`, `proof-issue.sh`, `dependabot-merge.sh` | They start programs, mostly `blood` itself, and hold what those print and how they end against what is expected. That is what a shell is for, and a port would be the same calls with more words |
| `fuzz-diff.py` | Its decoders are written apart from the library, in another language, on purpose: a reader in Blood held against a reader in Blood shares what it gets wrong |
| `telemetry-stand-ins.py` | Two HTTP servers that stand in for a service and a collector, written against Python's own server so that they share nothing with the client under test |

## Fuzzing weekly {#fuzz-weekly}

<SourceLink path=".github/workflows/fuzz.yml" /> is no script, and is here because it runs one:
`fuzz.sh`, for every target, each Sunday at 03:17 UTC and by hand from the Actions page, with a
length and a seed where they are given. Four jobs share the targets, five minutes for each target
unless another length is given, and each job draws a seed and prints it first. The lines of a
failure are kept as the artifact `fuzz-failure-N`. [What is tested](/project/testing#fuzzing) has
the rest.

## The models, daily {#models-daily}

New in 1.3.0, and a pull request from 1.7.0. <SourceLink path=".github/workflows/models.yml" /> is
no script either. It runs [`watch-models.sh`](#watch-models) every day at 04:43 UTC, and by hand
from the Actions page.

| Job | What it does | What it may do |
|---|---|---|
| Where AWS's models are | Installs Blood and runs `watch-models.sh --out`: it fetches the models, runs the generator on them and builds what the generator wrote. What it found is in the summary of the run and in the artifact `models-watch`, kept 14 days, with the update in it | Read the repository. Its checkout keeps no token |
| One pull request takes them | `watch-models.sh --pr` on that artifact, on the default branch only. It builds nothing and runs nothing the other job made: it makes the edits of the pin from two commits, a date and a number it has held to their shape, and takes the generated files as text, into the directories of the generated clients and nowhere else | Push the branch `deps/aws-models`, write pull requests and issues, start a workflow |

The run is green whatever the models did. An update that breaks is still a pull request, and it is
CI on that pull request that is red: the step "An update of AWS's models changes or removes
nothing a program may name" of <SourceLink path=".github/workflows/ci.yml" /> runs
`watch-models.sh --verdict` on every branch but the default one, and fails until
`api/models-accepted.txt` has each line. The run of this workflow is red only when it could not
look or could not write, so a red run is about this repository and not about AWS. Nothing is
merged by it. [Contributing](/project/contributing#models-move) has what to look at before
merging, what the person who merges is trusting, and the one setting of the repository the
workflow needs.

## Blood, daily {#blood-daily}

New in 1.7.0. <SourceLink path=".github/workflows/blood.yml" /> runs
[`watch-blood.sh`](#watch-blood) every day at 05:23 UTC, and by hand from the Actions page.

| Job | What it does | What it may do |
|---|---|---|
| Where Blood is | Runs `watch-blood.sh --try --out`: it reads Blood's release tags and, when one is newer, makes the move in a scratch copy of the checkout with it and type-checks the copy. What it found is in the summary of the run and in the artifact `blood-watch`, kept 14 days | Read the repository |
| One pull request makes the move | `watch-blood.sh --pr` on that artifact, on the default branch only. It builds nothing and runs nothing that was fetched: it holds the files of the artifact to a list of paths and commits them | Push the branch `deps/blood`, write pull requests, start a workflow |

The run is green whatever Blood did: a newer Blood that refuses this repository is said in the
pull request, and CI on its branch is the verdict. It is red only when it could not look.
[Contributing](/project/contributing#blood-moves) has what stays for a person.

## The CRT, daily {#crt-daily}

New in 1.7.0. <SourceLink path=".github/workflows/crt.yml" /> runs [`watch-crt.sh`](#watch-crt)
every day at 05:37 UTC, and by hand from the Actions page.

| Job | What it does | What it may do |
|---|---|---|
| Where the libraries are | Runs `watch-crt.sh --out`: it reads the release tags of each pinned library and, for one that has a patch, holds the patch against the newer sources, which it does not build. What it found is in the summary of the run and in the artifact `crt-watch`, kept 14 days | Read the repository |
| One pull request moves the pins | `watch-crt.sh --pr` on that artifact, on the default branch only. It builds nothing and fetches nothing from the libraries: it writes four files from tags and commits it has held to their shape, with `git`, `gh` and `docs/scripts/crt-history.mjs` of the checkout | Push the branch `deps/aws-crt`, write pull requests, start a workflow |

The branch is pushed with the token of the workflow, which starts no CI, and the `pull_request`
runs GitHub lists for the pull request wait for an approval they do not need: the second job
starts CI and the build of the site on the branch, and a comment links the run of CI.
[Contributing](/project/contributing#crt-moves) has what to look at before merging, and the one
setting of the repository the workflow needs.

## The pinned tools, daily {#tools-daily}

New in 1.7.0. <SourceLink path=".github/workflows/tools.yml" /> runs
[`watch-tools.sh`](#watch-tools) every day at 05:52 UTC, and by hand from the Actions page. Its
first job reads the release tags of three repositories, fetches what a newer release is pinned
by and takes its sums, and may only read this repository. Its second moves the pins on the
branch `deps/tools` and keeps the pull request: it may push that branch, write pull requests and
start a workflow. [Contributing](/project/contributing#tools-move) says what the sums are worth.

## The other workflows that keep the repository up {#upkeep}

New in 1.7.0. Each runs one script of this page, and none uses a secret but the token GitHub
gives a job.

| Workflow | When | Jobs, and what each may do |
|---|---|---|
| <SourceLink path=".github/workflows/dependabot.yml" /> | A pull request of Dependabot; the end of a run of CI or of the website on one of its branches; by hand | "Is it a patch or a minor update" runs [`dependabot-merge.sh --verdict`](#dependabot-merge): read the repository, write pull requests. "Merge when every check is green" runs `--merge`: merge and delete the branch, comment, start a workflow, read checks |
| <SourceLink path=".github/workflows/aws-proof.yml" />, on its schedule | Mondays at 03:17 UTC, when the variable `AWS_PROOF_ROLE_ARN` is set | The jobs of [the proof](/project/aws-proof#run), then "One issue says how a scheduled run ended", which runs [`proof-issue.sh`](#proof-issue): read the repository and the jobs of the run, write issues. It has no credentials of AWS |
| <SourceLink path=".github/workflows/links.yml" /> | Tuesdays at 04:11 UTC, and by hand | "Where the links lead" builds the site and runs [`watch-links.sh --out`](#watch-links): read the repository. "One issue says it" runs `--issue`: write issues |

## The website's scripts

The scripts that build this site are in <SourceLink path="docs/scripts" /> and run on Node:
[This website](/project/website).
