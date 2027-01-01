---
title: baws
description: The command-line tool of blood-aws - generating the client of a service into a project, listing the catalog, checking what a project needs on its machine, installing the CRT archive of a release, and packaging a function for AWS Lambda, with the options, the exit statuses, and which generator writes a client for which release of the runtime.
---

# `baws`

*New in 1.1.0. Under the compatibility promise since 1.3.0.* `baws` is one program that generates the client of a service into a project outside this repository,
without building a generator first, that looks at what such a project needs on its machine, and that
installs the CRT archive of a release as [`scripts/install-crt.sh
--prebuilt`](/reference/scripts#install-crt) does. It is written in Blood (<SourceLink path="baws"
/>, the package `baws`) and carries the generator of its own release.

```sh
baws add kinesis          # the client of a service, into the project here
baws add otel metrics     # the telemetry packages, aws.otel and aws.metrics, into the project here
baws list kin             # the services of the catalog with `kin` in a name
baws doctor               # what the project needs on this machine, and how to mend it
baws crt install          # the CRT archive of the release the project pins, checked, under /usr/local
baws lambda package app.main   # a function for AWS Lambda, as the archive Lambda takes
baws version
```

::: info Under the promise from 1.3.0
`baws` was experimental in 1.1.0 and 1.2.0. From 1.3.0 its commands, their options and their
exit statuses, as this page documents them, are under
[the compatibility promise](/project/compatibility#baws): a minor release may add to them, and
removes, renames and redefines none. What `baws` prints is for people and is not covered. It is
built and run in CI on Linux x86-64 and arm64, macOS and Windows; the suite
that generates a client into a project runs on Linux and macOS. Of the two scripts it stood beside, `install-crt.sh` is unchanged, covered, and stays through 2.x.
`add-client.sh` was [removed in 1.7.0](/project/compatibility#deprecation): `baws add` does what
it did.
:::

## Getting it {#install}

A release from 1.1.0 on carries a prebuilt `baws` for each system it carries an archive of the CRT
for: `baws-<version>-linux-x86_64`, `-linux-arm64`, `-macos-arm64` and `-windows-x86_64.exe`, each
with a line in the release's `SHA256SUMS`. There are three ways to get it: the bootstrap of the
release, Homebrew, and from source. The bootstraps and the formula are
[outside the compatibility promise](/project/compatibility#not-covered). There is no
`baws` for a Mac with an Intel processor: Blood has no toolchain for that system.

**The bootstrap of the release.** It needs no Blood and no clone. The version is required, and is
the tag of a release: there is no "latest", so the line installs the same program today and in a
year.

```sh
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.sh | sh -s -- --version v2.2.0
```

On Windows, in PowerShell:

```powershell
$f = Join-Path $env:TEMP 'install-baws-v2.2.0.ps1'; try { irm https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.ps1 -OutFile $f; powershell -NoProfile -ExecutionPolicy Bypass -File $f -Version v2.2.0 } catch { throw }
```

The line saves the bootstrap under a name of its own in your temporary directory and runs that
file in a PowerShell of its own, which is allowed to run it: a Windows as it is installed runs no
script file (its execution policy is `Restricted`), and `-ExecutionPolicy Bypass` holds for that
one process. A policy your administrator set through Group Policy still wins. When the download
fails nothing is run: not a file of that name left by an earlier day either.

[`install-baws.sh`](/reference/scripts#install-baws) fetches the program and `SHA256SUMS` over
HTTPS alone, refuses a program whose SHA-256 is not the one the release lists, and only then
puts it into `$HOME/.local/bin` (`BAWS_INSTALL_DIR` names another directory), by one rename over
the program that was there. It then prints the `gh attestation verify` command that asks GitHub
who built the file: the SHA-256 says which file it is, not who made it. `install-baws.ps1` does
the same into `%LOCALAPPDATA%\blood-aws\bin`; over a `baws.exe` that is there it asks Windows
to replace the file (`ReplaceFile`), which leaves the old program or the new one, and fails
where the old one is running.
`baws version` prints the line of its own version, for the system it runs on.

The programs are built by [the release workflow](/project/contributing#release-crt), in the run
that builds the archives of the CRT, on GitHub's own runners: Linux x86-64 and arm64 against musl,
so that one static file runs on any Linux; macOS arm64; Windows x86-64. Each is run on a second
machine, where `baws version` has to name the version of the tag, and gets a GitHub artifact
attestation before it is attached. To ask GitHub who built a program you downloaded:

```sh
gh attestation verify baws-v2.2.0-linux-x86_64 --repo guizmaii-opensource/blood-aws \
  --signer-workflow guizmaii-opensource/blood-aws/.github/workflows/release-crt.yml \
  --source-ref refs/tags/v2.2.0 --deny-self-hosted-runners
```

What the attestation says is which workflow built the file, from which commit, on whose machine.
The bytes of `baws` also depend on what that build ran: Blood's compiler and standard library.
Blood publishes its toolchain as archives of a release, with a `SHA256SUMS.txt` and no attestation
of its own. The build does not take the release's word alone for them: the commit of the tag
holds the SHA-256 of the archive of each system and of Blood's two installers
(<SourceLink path=".github/actions/setup/blood-toolchain.sha256" />), and a toolchain or an
installer that is another is not run. So a `baws` of a release was built by the Blood whose sums
you can read in the tag, and a Blood release that was changed afterwards stops the build. What
that does not say is who built Blood: the sums were taken from Blood's release when the pin was
written, and trusting `baws` includes trusting that release of Blood, as building it from source
with the same Blood does.

From 1.3.0 `baws.exe` is a required file of a release: a run that cannot build it, or cannot run
it on a second machine, signs and attaches nothing. In 1.1.0 and 1.2.0 the program for Windows
was best effort, because Blood calls its toolchain for Windows experimental: for a release whose
`SHA256SUMS` has no line for it, `install-baws.ps1` ends with status 1.

On Windows `baws.exe` needs the Visual C++ runtime (`VCRUNTIME140.dll`). The Visual Studio Build
Tools, which Blood itself needs there, bring it, and so does Microsoft's Visual C++
Redistributable.

**Homebrew**, from 1.1.0, on macOS (arm64) and Linux (x86-64 and arm64):

```sh
brew install guizmaii-opensource/tap/baws
```

The formula installs the same program of the release, held against the SHA-256 the release lists
for it; Homebrew builds nothing. It is written by
[`scripts/brew-formula.sh`](/reference/scripts#brew-formula) after each release, from 1.4.0 by
[the release workflow](/project/contributing#release-crt), which pushes it to the tap. On a Mac with an
Intel processor the install ends with a line that says there is no `baws` for it.

**From source**, at any commit, in a clone, with the Blood the clone pins and nothing else: it
links no CRT. It needs Blood, so it is a way only where Blood has a toolchain.

```sh
blood build baws.main --release -o baws
```

On Linux a program that needs nothing of the machine it runs on is linked against musl
(`musl-dev` on Debian and Ubuntu):

```sh
blood build baws.main --release -o baws --target x86_64-unknown-linux-musl
```

That is one static file of about 2 MB. CI builds it twice, the second time from an empty cache, and
the two have to be the same bytes. `baws` needs no Blood and no `~/.blood` to start: `version` and
`list` run in an empty directory with an empty environment. `add` runs `curl` to download a model
and `blood` to check what it wrote, and both are looked for on the `PATH`. What `crt` runs is
[listed below](#crt-programs).

On Windows `baws` finds each of those programs itself, in the directories of the `PATH` that are
named in full (`C:\...`, `\\server\...`), as `NAME.exe` or `NAME.com`, and starts it by its whole
path. Windows would otherwise look in the directory `baws` runs in before the `PATH`, and a
project's directory is not a place to take `curl.exe` from. A `PATH` entry that is relative, or
`.`, is passed over.

## Which generator writes the client {#version-rule}

A client is written for one release of the runtime, and a `baws` carries the generator of one
release: its own, which `baws version` prints. So `add` first reads which runtime the project has,
in the entry of `aws` in its `package.lock`.

| The project's `package.lock` has `aws` | `baws add` |
|---|---|
| At the tag of the release this `baws` is of, `refs/tags/vX` | Writes with the generator it carries, and says nothing of it |
| At the tag of a later release of the same major version | Writes with the generator it carries, which that runtime [still compiles](/project/compatibility#generated-yours), and says so in one line: the `baws` of that release reads later models |
| At the tag of an earlier release, or of another major version | Builds the generator of the project's commit from source, and runs it |
| From a branch, at a commit named with `--rev`, or at a tag that is not that of its version | The same: that commit's generator may be any |
| Not at all | Is refused by the generator, with the two `blood pkg add` lines, status 2 |

Which row applies is read from the tag and the version of the entry, and not from its address:
a fork of this repository that keeps the tag of a release gets the generator this `baws` carries,
which is the generator of that release here, not the fork's. `--build-generator` builds the fork's.

Building from source is what `scripts/add-client.sh` did up to 1.6.0: a scratch project that depends on `aws` and
`aws.codegen` at the address and the commit of the lock file, built with the Blood the project pins,
and removed afterwards. The scratch project is a directory only you can read, made under a name
nobody could tell in the temporary directory, and never one that was there. A run that is
[interrupted](#interrupted) removes it too. It needs `blood` on the `PATH` and takes as long as a build. What the lock
file says is checked before any of it goes to a command: the address has to be one of the forms
Blood writes, and the commit a full commit id. `--build-generator` asks for this path whatever the
project has.

In a clone of this repository, a workspace that holds the runtime itself, `baws add` writes
nothing: it names the command that runs the generator of the clone's sources,
`blood run aws.codegen.main -- add ...`, and ends with status 2.

`list` prints the catalog `baws` carries, that of its release. Run in a project that has the
runtime of another release, it says so in one line on standard error.

## `baws add` {#add}

```text
baws add SERVICE [--project DIR] [--out DIR] [--namespace NAME]
                 [--models-commit COMMIT] [--models-url URL] [--models DIR] [--model FILE]
                 [--test] [--skip-runtime-check] [--no-check] [--build-generator]
```

The options are [the generator's](/guide/generating#options), with the same meaning, and one more:

| Option | Meaning |
|---|---|
| `--build-generator` | Build the generator of the commit the project has the runtime at, and run that, as [above](#version-rule) |

`--skip-runtime-check` has `baws` write with the generator it carries without reading the lock
file. The exit statuses are [the generator's](/guide/generating#exit), 0 to 6. When a generator is
built, 1 also says that it did not build, with Blood's own words above the message, and 2 that the
lock file names no runtime, no `blood` was found, or what the lock file says is not to be trusted.

### `baws add otel` and `baws add metrics` {#add-telemetry}

*New in 1.5.0.*

```text
baws add otel|metrics|otlp|xray_sampler [--project DIR] [--dry-run] [--no-check]
                      [--repository ADDRESS] [--tag TAG | --rev COMMIT]
```

*New in 1.6.0:* `otlp` and `xray_sampler` are two more names of the same kind, and what this
section says of the two holds for the four. `baws add otlp` makes the project depend on
[`aws.otlp`](/guide/telemetry#otlp-metrics), the metrics over OTLP (`--path telemetry/otlp`):
it adds Blood's `otel` and `metrics` first, with the grants of `otel`, since `aws.otlp` depends
on both. It does not depend on the runtime, so `baws add otlp` by itself adds no `aws` to a
project that has none. `baws add xray_sampler` makes it depend on
[`aws.xray_sampler`](/guide/telemetry#xray-sampling) (`--path aws/xray_sampler`), after the
client of AWS X-Ray it asks through, `aws.xray` (`--path aws/xray`): in that order, since
Blood asks for a grant for a package whose dependency the project does not have. A project
that has an `aws.xray` among its `deps` keeps it, and only the sampler is added.
`xray_sampler` writes no grant and asks Blood for none. No service of the catalog is called
`otlp` or `xray_sampler`. `baws add xray` names the client of the service, which is
[checked in](/guide/your-project#any-service-checked-in) from 1.6.0: where the `baws` of 1.5.0
generated it into the project, that of 1.6.0 writes nothing, names the `blood pkg add` that
adds the package `aws.xray`, and ends with status 5, as for the other twelve. A runtime before
1.6.0 has neither package: there the `blood pkg add`
of the package fails, the project is put back as it was, and Blood's own words say that the
path is not in that commit.

`otel` and `metrics` are no services: they name the two [telemetry packages](/guide/telemetry)
of this library, `aws.otel` and `aws.metrics`, and `add` then generates nothing. It makes the
project at `DIR`, or in the current directory, depend on the one that is named, or on both when
both are (`baws add otel metrics`). No service of the catalog is called `otel` or `metrics`,
which a test of `baws` holds the catalog to; in 1.4.0 either name ended with status 2. What it
does, in this order:

1. **Asks Blood which grants it wants**, for `otel` and `otlp` alone, before each of the two
   steps that need one: `blood pkg add http --dry-run`, and, once `http` and `otel` are added,
   `blood pkg add otel.http --dry-run`. Either changes nothing, and stops and prints the grants
   for a project that has not granted what `otel.http` sends spans with.
2. **Writes those grants** into the `grants` of the manifest Blood reads them from: the
   `workspace.blood` of the workspace the project is in, else the project's `package.blood`. The
   list is made where there is none, and lines are added to one that is there; everything else
   in the file stays byte for byte, in the indentation and with the line ends the file has.
3. **Runs `blood pkg add`** for Blood's `http`, `otel` and `otel.http`, in that order, and
   `metrics`, then for the runtime, `aws`, where
   the project's `package.blood` does not name it and a package that is asked for depends on
   it (all but `otlp`), then for `aws.otel` (`--path telemetry/otel`)
   and `aws.metrics` (`--path telemetry/metrics`).
4. **Runs `blood check`** in the project, unless `--no-check` is given.

| Option | Meaning |
|---|---|
| `--project DIR` | The project, as for a client |
| `--dry-run` | Say which grants would be written into which file and which commands would be run, and change nothing. Blood is still asked, as in step 1, about the project as it is: of what it then asks for `otel.http`, with `http` and `otel` not added yet, the grant of the guide is said, and the grants on ways that the two commands before make needless are not |
| `--no-check` | Do not run `blood check` at the end |
| `--repository ADDRESS`, `--tag TAG`, `--rev COMMIT` | For a project that has no runtime yet: where this library is taken from, as `blood pkg add` takes an address, a tag and a full commit id. Without them: this repository, at the tag of the release this `baws` is of. For a fork, and for [the check that runs the command against a checkout](/reference/scripts#check-consumer-telemetry) |

- **The packages are of the commit of the runtime.** A project whose `package.lock` records
  `aws` gets the two packages from the same address, at the same tag, or at the same commit where
  the lock file names no tag: they depend on the runtime, and the three have to be of one
  commit. `--repository`, `--tag` and `--rev` are refused there. What the lock file says is
  checked before it goes to a command, as for [a generator that is built](#version-rule). A
  runtime before 1.4.0 has no telemetry packages, and the command says so.
- **Only the three grants of the guide are written.** A grant hands a package capabilities. `baws`
  writes a grant Blood asks for when it is [one of the three the guide
  gives](/guide/telemetry#otel), and for any other it stops, shows the line, and changes
  nothing: that one is yours to approve. A project that depends on `http` itself is not asked
  about `http`, and gets the one grant of `otel.http`. Blood's `tls` is added first, which
  needs no grant and makes the one on the way from `http` to it needless: up to Blood 0.0.26
  that grant was the fourth.
- **A project set up for Blood 0.0.26 is not added to.** Blood 0.0.27 refuses a grant that does
  not say where its package comes from, and refuses `tls` as a dependency of a project that
  grants on the way from `http` to it. `baws add otel` and `baws add otlp` stop with status 2
  before Blood is asked, name each such grant with what to do about it, and change nothing.
  The message says the rest too: `blood toolchain use 0.0.30`, the same command again, which
  adds `tls` first, and the layer of `tls.Tls` the program gets beside `http.ClientFetch`.
  [Moving your project to Blood 0.0.27](/guide/your-project#blood-0-0-27-telemetry) has it
  in full.
- **A project set up for Blood 0.0.25 is not added to.** There `otel` had the exporters that are
  `otel.http` from Blood 0.0.26, and what that left is refused by Blood 0.0.26: the four grants
  on the way from `otel` to `http`, an `otel` with the capabilities of the exporters, an
  `aws.otlp` with no `otel.http` beside it. `baws add otel` and `baws add otlp` stop with status
  2 before Blood is asked, name each such line, and change nothing: `add` rewrites no grant and
  no dependency that is there. [Upgrading](/guide/upgrading#telemetry-manifest-1-7-0) says what to change by hand.
- **Running it again changes nothing.** Blood asks for no grant that is there and answers a
  `blood pkg add` that is done with "unchanged".
- **A run that fails puts the project back.** The command reads the project's `package.blood`,
  the `workspace.blood` of its workspace and the `package.lock` before it writes the grants.
  The lock file is the one Blood writes: beside `workspace.blood`, or beside `package.blood`
  where the project is in no workspace. One in a directory further up is not touched.
  When a `blood pkg add` then does not pass, it puts the three back, byte for byte, removes a
  lock file that was not there before, and says which files it put back: a project is not left
  with grants for a package it did not get. `blood check` failing at the end is not such a
  failure: the packages are added then, and stay.
- **It writes over nothing it did not write.** Before a file is put back it is read again. One
  that is neither as it was before the run nor as the run last left it was written by
  something else in between, an editor for one: it is left as it is, and the message names
  it and says that the project is not as it was.
- **A manifest or a lock file that is a symbolic link is refused**, with status 2, before
  anything is written: `package.blood`, `workspace.blood` or `package.lock`. Blood refuses
  such a project too ("is a symbolic link, and a manifest is a regular file inside the
  checkout"), and writing the grants would put a file where the link was.
- **A manifest it cannot place lines in is left alone**: a `Package { ... }` written on one line,
  or a `grants` that already has a line for the same way with other capabilities. The command
  prints the lines to write by hand.
- **In a clone of this repository nothing is added**: the two packages are members of its second
  workspace, [`telemetry/`](/project/contributing#telemetry-workspace).
- The options of a client (`--out`, `--namespace`, `--model`, `--test` and the others) are
  refused with status 2, and so is a service named beside `otel` or `metrics`.

| Status | Meaning |
|---|---|
| 0 | The project depends on the packages; with `--dry-run`, what would be done was printed |
| 1 | Blood asked for a grant that is not one of the three, the grants could not be put into the manifest, a `blood pkg add` did not pass, or a file could not be read or written. Blood's own words are in the message, and the project's manifests and lock file are as they were before the run |
| 2 | The arguments were wrong; there is no project or no `package.blood` at `DIR`; it is a clone; its runtime is before 1.4.0 or its lock file is not to be trusted; or no `blood` was found |
| 6 | The packages are added, and `blood check` did not pass |

## `baws list` {#list}

```text
baws list [TEXT]
```

One line for each service of the catalog, or for those one of whose names holds `TEXT`: the
directory of its model, the package, the sdkId and the title, with tabs between, and `checked in`
on the services this library has as packages.

| Status | Meaning |
|---|---|
| 0 | The services were printed |
| 1 | The catalog could not be read, or standard output could not be written |
| 2 | The arguments were wrong, or no service has `TEXT` in a name |

## `baws doctor` {#doctor}

```text
baws doctor [--project DIR]
```

Looks at the project in `DIR`, or in the current directory, and at this machine. `doctor` itself
writes nothing and changes nothing. The programs it asks do what they do when they are asked:
`blood --version` and `blood toolchain list` keep Blood's own cache (`~/.cache/blood`) as any run
of `blood` does. Every line it prints starts with what it is:

- `ok`: something that is in place;
- `note`: something worth knowing that asks for nothing;
- `warning`: one of the warnings [`install-crt.sh`](/reference/scripts#install-crt) gives of
  places that are not root's alone to write. It does not change the exit status;
- `finding`: something to mend. The line ends with the command that mends it.

A command a line ends with is written to be pasted into the shell of this system: `sh` on Linux and
macOS, PowerShell on Windows. With `--project DIR` a command of the project starts with
`cd DIR &&` (`cd DIR;` on Windows). Whatever comes from the project is in it as one quoted word, or
not at all: a directory, the name of a tag or of a branch. The address of the lock file is in a
command only when it is this repository's; for any other, the command names this repository and the
line says that the lock file has another address. What is no release number, no commit id or has a
control character in it is never part of a command.

| Status | Meaning |
|---|---|
| 0 | Nothing to mend |
| 1 | At least one finding |
| 2 | The arguments were wrong, or there is no directory at `DIR` |

What it looks at, in this order:

1. **Blood.** That `blood` is on the `PATH`; that the project pins one, in the `toolchain` of the
   workspace above it or of its `package.blood`; that the pin is not older than the Blood this
   `baws` is written for, which is asked first, because a `blood` refuses to build a project that
   pins an older one whichever is installed: the line is then `blood toolchain use`; and that the
   pinned Blood is installed, which `blood toolchain list` says. What `blood --version` prints is
   not what decides it: run in a project, it can be the number of another Blood than the one that
   builds the project. A later pin is a note.
2. **What fetches.** That `curl` runs, which `add` downloads a model with: a finding when it does
   not. That `gh` runs and that `gh auth status` passes: where it does not, a note says that build
   provenance cannot be checked on this machine. A project builds and runs without `gh`, and the
   SHA-256 of a release's archive is checked without it, so it is nothing to mend and does not
   change the exit status.
3. **The CRT.** That `/usr/local/include/blood-aws-crt` and `/usr/local/lib/blood-aws-crt` are
   there. A place that is a symbolic link to a directory is followed, as the compiler follows it,
   and a note says where it leads and that `crt install` puts a directory in its place. Where a
   release's archive was installed, its `MANIFEST.txt` is read: it has to be for this system, and
   every file it lists has to be there with the SHA-256 it lists. Only plain files are read, the
   manifest up to 1 MiB and a file up to 200 MiB: a link, a device or a larger file where a file of
   the CRT is listed is a finding, not something to read. A CRT built on the machine has no
   manifest, which is a note. The owners and the modes of the two places, of where a link leads,
   and of the directories they are in are read with `ls -ldn`, for the warnings. In a clone it looks
   for `aws/crt/vendor` instead. [On Windows](#windows) outside a clone it looks for nothing.
4. **The project.** That it has a `package.blood`; that its `package.lock` has `aws` and
   `aws.crt`; that the two are at one commit; and that the installed CRT is the one the binding is
   built on. A manifest that names the binding's release settles it. One that names another
   release is held against what identifies a CRT: the libraries with their tags and commits, the
   patches with their SHA-256, and the SHA-256 of the `scripts/build-crt.sh` that built it (the
   flags it was built with), as the manifest lists them and as this release builds them
   (<SourceLink path="baws/crt_pins.blood" />, the table of `build-crt.sh`). The same CRT under
   another release's number is a note; another CRT is a finding that names the first thing that
   differs. `baws` knows the table of its own release: for a binding of another release, and for
   a manifest that names no library, the other number stays a finding, and the line says why. The
   line that installs the CRT is `baws crt install --version` for a release from 0.7.0 on, the
   first with archives, and for an earlier one the lines that build it in a clone of that tag. A
   runtime of another release than this `baws` is a note, which says what `add` will do.
   This is all `doctor` knows of a CRT: it reads a manifest and never the libraries, so
   [a CRT of your own](/project/compatibility#crt-own) with other tags is not told apart by it.
5. **Generated clients.** Every directory of the project, five levels down and hidden ones left
   out, that holds a `service.blood` the generator wrote. Each is read for its model and for
   [the generator's line](/reference/generated-packages#generator-line):

   | The client | It is |
   |---|---|
   | Of a service the release has as a package | A finding, with the `blood pkg add` line |
   | Written by an earlier generator than the runtime the project has | A finding, with the `baws add` line. Where `baws add` would write it with the same generator again, because this `baws` is older than the project's runtime and [writes with the generator it carries](#version-rule), a note that says which `baws` writes it anew |
   | Written by a later generator than that runtime | A finding, with the same line: `add` writes with [the generator of the project's runtime](#version-rule) |
   | Written from another model file than the catalog has for the service | A finding, with the `baws add` line |
   | Held against the models of another commit than this `baws` pins, or against none | A note, with the `baws add` line |
   | Without the generator's line: written before 1.1.0 | A note, with the `baws add` line, or without it where the project's runtime is before 1.1.0 itself |
   | Of a model the catalog does not have | A note, which also says when its generator is not that of the project's runtime |
   | Saying it was written by a generator whose version is no release number | A note: nothing is held against it |

   A `service.blood` is read whether its lines end as Unix or as Windows ends them. One that is a
   symbolic link is not read, and a note says so; a directory with a control character in its name
   is not looked into and not printed, and a note counts those.

What it does not find: a file under `/usr/local` that the manifest does not list, and a client
written by another build of the same release's generator.

### On Windows {#windows}

A program outside a clone of this repository [does not link there](/project/limits#platform),
wherever the CRT is put. So outside a clone `doctor` looks for no CRT, asks `ls` nothing, and
says so in a note: there is no command that mends it. Everything else is looked at as on Linux and
macOS, and in a clone `aws/crt/vendor` is looked for as anywhere. The commands a finding ends with
are those of Windows: Blood's installer for PowerShell, `winget` for `curl`, and
`sh scripts/build-crt.sh` for the clone's CRT, which runs in Git Bash. A `blood` that is installed
and not on the `PATH` is looked for under `~/.blood/bin` on Linux and macOS only. A generator that
`add` builds from source is `aws-codegen.exe` there.

Which system this is, `baws` reads once, and its tests hand it each of the three: what is
described here is tested on every system the tests run on. It has not been run on Windows by hand.

## `baws crt` {#crt}

```text
baws crt install [--version vX.Y.Z] [--vendor] [--from DIR] [--sha256 HEX]
                 [--attestation auto|require|skip] [--source-digest COMMIT] [--project DIR]
baws crt verify FILE [--version vX.Y.Z] [--source-digest COMMIT] [--project DIR]
baws crt remove
```

The three are [`scripts/install-crt.sh`](/reference/scripts#install-crt) `--prebuilt`,
`--provenance` and `--remove`, written again in Blood: the same options under the same names, the
same environment, the same checks in the same order, the same exit statuses, and the same last
line. Where [the guide](/guide/your-project#crt-archive) writes
`scripts/install-crt.sh --prebuilt --version v2.2.0`, `baws crt install --version v2.2.0` does the
same, and needs no clone and no script.

What it installs is the AWS Common Runtime that release was built and tested with: one tag of each
of its libraries, built by the release workflow.
[Compatibility](/project/compatibility#crt-releases) lists them for every release, and the
installed `MANIFEST.txt` says the same of the archive itself.

| Option | Meaning |
|---|---|
| `--version vX.Y.Z` | The release. In a project it may be left out: it is then the tag the project's `package.lock` has `aws.crt` at (or `aws`), and the first line printed says so. Elsewhere, and for a project that pins a branch or a commit, it has to be given |
| `--vendor` | Unpack into `aws/crt/vendor` of a clone of this repository instead of installing: the clone in the current directory, or at `--project DIR` |
| `--from DIR` | Take the archive and `SHA256SUMS` from a directory instead of the release |
| `--sha256 HEX` | The archive has to have this SHA-256, which you give in place of the release's `SHA256SUMS`: that file is then not fetched and not read |
| `--attestation auto\|require\|skip` | Whether the build provenance is asked for: [as the script](/guide/your-project#crt-archive) |
| `--source-digest COMMIT` | The commit the tag has to have been when the archive was built; it makes provenance required |
| `--project DIR` | The project `--version` is read from, and with `--vendor` the clone. The script has no such option: it is a file of the clone it fills |

`CRT_REPOSITORY` and `CRT_INSTALL_ROOT` are read [as the script reads them](/reference/environment#read-by-the-scripts).

| Status | Meaning |
|---|---|
| 0 | Installed, verified or removed |
| 1 | Refused: the message ends with `nothing was installed.` |
| 2 | The arguments were wrong, `--version` could not be told, or `CRT_INSTALL_ROOT` is no full path |
| 3 | There is no archive for this machine, or for this release: build the CRT from source |

### What `crt install` checks {#crt-checks}

In this order, and it stops at the first that fails:

1. The archive of this system and `SHA256SUMS` are fetched with `curl`, over HTTPS alone, also
   after a redirect, and no larger than 64 MiB and 64 KiB. They go into a temporary directory
   only you can read.
2. The SHA-256 of the archive is the one `SHA256SUMS` has for its name, once. With `--sha256`
   it is the one you gave instead: `SHA256SUMS` is then neither fetched nor read, and a
   directory given with `--from` needs none.
3. The build provenance, with `gh attestation verify` and the script's arguments: the workflow
   `release-crt.yml` of the repository, the tag, GitHub's own runners, and the commit when one is
   given. `auto` installs unchecked where there is no `gh` or it is not logged in, and says so in
   capitals in the last line; `require` stops there; `skip` asks nothing.
4. The archive itself, read in memory before a single file is written. It has to be a gzip stream
   of one member that holds a ustar archive and nothing behind it, of at most 200 MiB and 2000
   entries. Every entry has to be a plain file under the one directory named after the archive:
   no link of either kind, no device, no pipe, no directory, no absolute name, no `..`, no name
   twice. A file may be a header under `include/`, a library `lib/*.a` (`lib/*.lib` for Windows),
   a licence under `licenses/`, or `MANIFEST.txt`.
5. The manifest: it is for this version and this system, it lists every file with its SHA-256 and
   no other, and the glibc or the macOS it names is not newer than this machine's.

`baws` reads the archive with a reader of its own (<SourceLink path="baws/ustar.blood" />), not
with `tar`. Both refuse, as `is not a gzipped tar archive`, what `tar` and `gzip` pass over without
a word: a gzip checksum that does not hold, bytes behind the gzip stream, a second gzip member,
an archive without its end, an entry or other bytes behind it. `baws` is stricter still in two
things: a header that is not ustar (GNU's and pax's own formats among them) and a tar checksum
that does not hold are refused by name, and a gzip member that holds nothing counts as a
member. A release's archives are packed as ustar. On macOS and Windows two names that differ in case alone
are refused too. A manifest or a `SHA256SUMS` whose lines end as Windows ends them (CR LF) is
refused as by the script: such a manifest is one `baws` does not read (status 1), and such sums
name no archive (status 3).

The version is a tag, `vX.Y.Z` or `vX.Y.Z-rc.N`. `baws` refuses a number written with a zero
in front (`v09.9.9`, `v1.01.0`, `v2.2.0-rc.01`), which is the tag of no release; the script takes any
digits there, and then finds no such release.

The temporary directory is made in `TMPDIR` (`TEMP` on Windows), or in `/tmp`. A `TMPDIR` that
is not there is not made: the command fails and says so, as `mktemp -d` does in the script.

### The step as root {#crt-sudo}

Everything above runs as you. Then the checked files are laid out in the temporary directory, and
one command puts them in place: `/bin/sh` with a fixed text, which copies them beside the two
directories, makes them root's with modes 0755 and 0644, and moves both into place, or puts back
what was there. The text is the script's, word for word
(<SourceLink path="baws/crt_root.blood" />; a test holds the two together).

- As root, it is run as it is.
- Where both places, or the directories they would be made in, are yours to write, it is run as
  it is as well, and what is installed is yours: the line that ends the install says whose it is.
- Otherwise it is run through `sudo`, once: `sudo /usr/bin/env -i /bin/sh -c TEXT ...`, with an
  empty environment. A line starting `== sudo, for` comes first. Write no `sudo` in front of
  `baws`: nothing else runs as root, and no byte of the archive is read by root before it was
  checked.

A `WARNING` follows when a directory the CRT was put in is not root's alone to write, with the
script's words. An install that fails at any point leaves what was there; `crt remove` runs the
script's other text the same way, and takes both directories away.

### `crt verify` {#crt-verify}

Asks GitHub who built one archive, a file you name, and installs nothing: the question an install
asks, required. Status 0 says the workflow of the repository built it from the tag; 1 that GitHub
has no such proof, that `gh` could not verify it, that `gh` is missing, or that it is not logged
in; its last line is then `baws: not verified.`, where an install says that nothing was installed.
"GitHub has no proof that ..." is said only when `gh` answers that it found no attestation. Any
other failure of `gh attestation verify`, one that could not reach GitHub among them, is said as
"... could not be verified as built by ...", under what `gh` itself said. It is the script's
`--provenance`, and it is there on Windows too.

### What `crt` runs {#crt-programs}

Blood's standard library reads and writes files, hashes and inflates. For the rest `baws` runs
programs of the machine: `curl`; `gh`; `getconf GNU_LIBC_VERSION` on Linux and `sw_vers` on macOS;
`id`, `test -w` and `ls -ldn` to tell whose the places are; `/bin/sh`, and `sudo` where it is
needed; `find` with `chmod` for `--vendor`, so that the modes do not follow your umask. No `tar`,
no `gzip`, no `sha256sum`.

### Where it differs from the script {#crt-differs}

- `--version` has a default in a project, and `--project` exists.
- With `--vendor` the pins of the clone are read from the table in its `scripts/build-crt.sh`,
  which `baws` does not run.
- The script's first mode, copying a CRT that `build-crt.sh` built in the clone under
  `/usr/local` (`sudo scripts/install-crt.sh`, `CRT_PREFIX`), stays the script's.
- A message starts with `baws:` where the script's starts with `install-crt.sh:`, and a usage
  error prints the usage of `baws`.
- `baws` finds `curl`, `gh` and the rest on the `PATH` itself [on Windows](#install).

### Interrupted {#interrupted}

`baws add`, every `baws crt` command and `baws lambda package` hold the signals that end a program from outside: Ctrl-C
(SIGINT), SIGTERM and SIGHUP. `baws` uses the signals of Blood's standard library
(`std.sys.Signals`) for it. A signal does not end `baws` on the spot. The program it is running
ends, by the same signal when it came from a terminal, or when it is done; `baws` starts no other,
puts nothing in place, removes the temporary directory it made (the copies of an archive, or the
scratch project of a generator, the program of a function), says `baws: interrupted`, and ends with the status a shell gives
the signal: 130, 143 or 129. The step as root undoes itself, as in the script.

A signal can come too late for that: while the one command of the step as root makes its last
move, or after it. The CRT is then installed, and `baws` says so before it ends: the lines an
install ends with (whose the files are, read with `id` and `ls` although a signal came; the
warnings; the notice on provenance), then `baws: a signal asked this run to end while the install
was put in place: it is installed, as said above, and this run ends with the status of the signal`.
The status is the signal's, as the script's is at that moment, which ends there without those
lines. Where `id` or `ls` gives no answer, the line says that whose they are could not be read; it
never says they are yours without having read it.

A pipe that closes is not among them: `std.sys.Signals` has no SIGPIPE to hold. `baws crt install
| head -n 1` ends `baws` where it next writes, as it ends any program, and the temporary directory
`crt-install.*` stays, as after `kill -9`. Nothing is half installed by it: the step as root is one
`/bin/sh` that is not written to the pipe and undoes itself. Do not pipe an install into a
program that stops reading.

What no program can do is clean up after `kill -9` or a machine that stops: a directory
`crt-install.*` or `aws-baws.*` then stays in the temporary directory. It holds copies of an
archive or of a generator's sources, nothing of yours, and only you can read it; remove it.
`doctor`, `list` and `version` make no such directory and end on a signal as any program does.

### On Windows {#crt-windows}

As [with the script](/project/limits#platform): nothing is installed outside a clone there, so
`crt install` without `--vendor` and `crt remove` end with status 1 and say so, and
`crt install --vendor` and `crt verify` are what exists. No program of a Unix is asked for there.
It has not been run on Windows by hand.

## `baws lambda package` {#lambda}

*New in 1.3.0.*

```text
baws lambda package ENTRY [--arch x86_64|arm64] [--out FILE] [--dynamic] [--project DIR]
                          [--extension NAME]
```

Builds the entry point `ENTRY` of the project in `DIR`, or in the current directory, as a function
for AWS Lambda, and writes the archive of it: the code of a function of the runtime
`provided.al2023`, written with [`aws.lambda_runtime`](/guide/lambda). Nothing is sent anywhere,
and no AWS account is read: the archive is for whatever deploys.

| Option | Meaning |
|---|---|
| `--arch x86_64` or `arm64` | The processor of the function, as Lambda names its two. `x86_64` when it is not given, whatever machine `baws` is on. `amd64` and `x64`, `aarch64` are read as the two |
| `--out FILE` | Where the archive is written. `function.zip` in the current directory when it is not given. A file that is there is replaced |
| `--dynamic` | Build for the machine `baws` is on and its C library, for [a function that links the CRT](/guide/lambda#calling-aws). Refused, with status 2, on a machine that is not Linux with the processor of `--arch`. *New in 1.7.0:* the program is held against the glibc 2.34 of `provided.al2023` before the archive is written, [as below](#lambda-glibc) |
| `--project DIR` | The project `blood build` is run in |
| `--extension NAME` | *New in 1.5.0.* The program is an [external extension](/guide/lambda#extensions), and the archive is the content of a layer: the program as `extensions/NAME`, where Lambda looks for the extensions of a function, in place of `bootstrap`. `NAME` is the name the extension registers by: letters, digits, `.`, `_` and `-`, not starting with a `.`; anything else is refused, with status 2. Without `--out` the archive is `extension.zip` |

What it does:

1. It runs `blood build ENTRY --release --target x86_64-unknown-linux-musl`, or
   `aarch64-unknown-linux-musl` for arm64, into a scratch directory that is removed afterwards.
   The program is one that needs no C library. With `--dynamic` there is no `--target`, and
   `blood` is started with `BLOOD_NO_RELR=1` beside the environment of `baws`.
2. It writes the archive itself, with no `zip` on the machine: one file, `bootstrap`, deflated,
   with the mode 0755 and the date 1980-01-01, so that the same program gives the same archive
   byte for byte.
3. It prints what it wrote: the entry point, the processor, the two sizes, and the runtime and
   architecture the function is to be created with.

What the build needs is Blood's to say, and `baws` passes its words on:

- **A musl to link with.** Blood {{ $facts.blood_version }} links a program for
  `*-unknown-linux-musl` with the musl of the machine: the package `musl-dev` on Debian and
  Ubuntu, or the directory `BLOOD_MUSL_SYSROOT` names, which has `usr/lib/x86_64-linux-musl` or
  `usr/lib/aarch64-linux-musl` with `crt1.o` and `libc.a` in it.
- **For arm64 on x86-64**, a musl for aarch64 in such a directory. CI unpacks the `musl-dev`
  package Ubuntu builds for arm64 and names it in `BLOOD_MUSL_SYSROOT` for that one build. The
  linker also needs the compiler's files for arm64, `crtbeginT.o` and `libgcc`: the package
  `libgcc-13-dev-arm64-cross` on Ubuntu 24.04.
- **From macOS or Windows** it has not been tried.
- **A program that links C**, the CRT above all, does not link this way: the linker does not find
  what only glibc has. `baws` then adds a line that names `--dynamic`.

### What `--dynamic` checks {#lambda-glibc}

*New in 1.7.0.* A program linked to the C library
of the machine starts on AWS Lambda only if Lambda's has all it asks for, and
`provided.al2023` has glibc 2.34. `baws` reads the program Blood built, as `readelf -V` and
`readelf -d` would, with no tool of the machine, and writes no archive, with status 1, when:

- a function of glibc it asks for is of a later version than 2.34. The message names the
  version and up to five of the functions:
  ``it asks for glibc 2.38, for `__isoc23_sscanf`, `__isoc23_strtol` `` is what a CRT built on
  Ubuntu 24.04 gives. [The CRT archive of a release](#crt) is built against an older glibc;
- its relocations are packed (`DT_RELR` in its dynamic section, or a need of
  `GLIBC_ABI_DT_RELR`), which glibc reads from 2.36 on. `BLOOD_NO_RELR=1` is there so that
  they are not: Blood {{ $facts.blood_version }} reads the variable and documents it nowhere,
  so a later Blood may stop reading it, and `baws` would then refuse every such program and
  say that this is why.

A program that fits is said to: `The program asks for glibc 2.34 at most and for no packed
relocations`. What is read is an ELF file for a 64-bit little-endian processor; a program
`baws` cannot read as one is packaged, with a line that says it was not checked. Nothing is
checked without `--dynamic`: such a program asks for no C library. The check knows the one
runtime, so a program meant for a container image with a later glibc is not packaged by this
command.

### Exit status {#lambda-status}

| Status | Meaning |
|---|---|
| 0 | The archive was written |
| 1 | Blood did not build the program, with its own words above the message; or the program built with `--dynamic` asks for more than the C library of Lambda has; or the archive could not be written |
| 2 | The arguments were wrong, `DIR` is no project, `--dynamic` is not for this machine, or no `blood` was found |
| 129, 130, 143 | [Interrupted](#interrupted): the scratch directory is removed |

A program of more than 250 MB and an archive of more than 50 MB are written, and a line says
which of Lambda's limits, as AWS documents them, each is beyond.

The archive has been unpacked by `unzip` and its program started by the emulator of the Lambda
Runtime API that AWS publishes, for both processors
([`scripts/check-lambda.sh`](/reference/scripts#check-lambda)). AWS Lambda took it, for both
processors, and started its program, in the part `lambda` of the
[proof on AWS](/project/aws-proof#ran), which passed; that was a static program. An archive of
`--dynamic`, of a function that links the CRT, started on AWS Lambda in the part `app`, on
x86-64, written on Ubuntu 24.04 and linked against a CRT built in a container of Ubuntu
22.04. Those of 1.6.0 could not start when they were built on Ubuntu 24.04. For arm64 no
such archive was started anywhere.
The archive of an extension has been unpacked the same way and its program started by the
same emulator, for the processor of the machine; published as a layer, AWS Lambda started it
beside a function in the same part `lambda`.

## `baws version` and `baws help` {#version}

`baws version` prints four things: the release this `baws` is of, the Blood it is written for, the
commit of AWS's models repository its catalog describes, and the line that installs this very
version on the system it runs on: [the bootstrap](#install) of its release with its own tag, for
`sh` or for PowerShell, or, on a system no release carries a `baws` for, the line that builds it.
`baws help`, `-h` and `--help` print the usage, after a command as well. All end with
status 0. Without a command, or with one `baws` does not have, the usage goes to standard error
and the status is 2.

## How it is checked {#checked}

- The tests of the package, `blood test baws`: the arguments and the statuses, which generator a
  lock file leads to, and every finding of `doctor`, present and absent, on a disk and with
  programs that are part of the test. The system is part of the test too: what `baws` does on
  Linux, on macOS and on Windows is tested on each of them.
- [`scripts/check-consumer-telemetry.sh`](/reference/scripts#check-consumer-telemetry) runs
  `baws add otel metrics` for real, from 1.5.0: in a project `blood new` just made, with Blood's
  own packages fetched from GitHub, and then builds and runs a program on what the command
  added. In CI on Linux x86-64. The tests of the package play Blood: every answer it can give
  to the question for grants, and each manifest the grants go into.
- [`scripts/crt-pins.sh --check`](/reference/scripts#crt-pins) holds the table of the CRT that
  `doctor` carries against `build-crt.sh` and the patches; `check-add-client.sh` runs it.
- [`scripts/check-add-client.sh --baws PROGRAM`](/reference/scripts#check-add-client) runs the
  suite of the generator of a clone with a built `baws` in its place, in CI on Linux and macOS.
- [`scripts/check-prebuilt.sh --baws PROGRAM`](/reference/scripts#check-prebuilt) runs the suite
  of `install-crt.sh --prebuilt` with a built `baws` in its place: every archive the script has to
  refuse, the sums, the provenance with a `gh` that is played, the decisions about `sudo` with a
  `sudo` that is played, and with `--install` the install under `/usr/local` for real. In CI on
  Linux x86-64 and arm64, on macOS and on Windows, where a `gh.exe` compiled by the suite plays
  `gh`, because `baws` starts no script there. The same workflow holds `aws/crt/vendor` as `baws`
  fills it against the one the script fills. For a release these steps do not decide the run on
  Windows.
- [`scripts/check-install-baws.sh --baws PROGRAM`](/reference/scripts#check-install-baws) checks
  the bootstrap against releases made up in a temporary directory, and runs the line
  `baws version` prints. In CI on Linux and macOS.
  [`scripts/check-install-baws-ps1.sh`](/reference/scripts#check-install-baws-ps1) checks
  `install-baws.ps1` with `pwsh` in the Windows job: a good install of the `baws.exe` built there,
  and what it has to refuse.
- [`scripts/check-brew-formula.sh`](/reference/scripts#check-brew-formula) checks the script that
  writes the Homebrew formula. Homebrew itself runs in the release workflow alone, from 1.4.0:
  `brew style` on the formula it wrote, and after a release one `brew install` from the tap.
- Both of those suites end at once when what is under `/usr/local` of a CRT changes during a part
  of them that installs nothing there.
- [`scripts/check-lambda.sh`](/reference/scripts#check-lambda) has a built `baws` package a
  function, unpacks the archive with `unzip`, and has AWS's emulator of the Lambda Runtime API
  start the program in it. In CI on Linux x86-64, for both processors. The tests of the package
  read an archive back byte by byte, and play the builds that fail.
- A test feeds hostile text through every place a project's text reaches a command `doctor`
  prints, on the three systems: no such text is outside quotes.
- A test holds the two texts root runs against those of `install-crt.sh`, byte for byte.
- CI builds it on the four systems and runs `version` and `list sqs` in an empty directory with an
  empty environment (<SourceLink path=".github/actions/baws/action.yml" />,
  [`scripts/check-baws-runs.sh`](/reference/scripts#check-baws-runs)). On every push it is also
  built, named and run on a second machine the way a release does it.
