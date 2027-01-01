---
title: In a project of your own
description: How Blood packages are published and fetched - no registry, Git, source, a lock file, capabilities - and how a program outside this repository depends on the AWS packages and gets the client of any service.
---

# In a project of your own

[Getting started](/guide/getting-started) takes the shortest way to a program of your own that
calls AWS. This page is the long form of the same way: how Blood distributes packages, because that
decides the rest, then every way to get the CRT and the client of a service, with what each one
checks and trusts, and how a project moves to another release.

## How Blood packages travel {#packages}

- **There is no registry.** Blood has no Maven Central, no crates.io, no npm. A dependency is a Git
  repository at a tag, a branch or a commit, and publishing a library is pushing it and tagging it.
  `blood pkg add github:owner/repo@v2.2.0` adds one, with `--path` for a package in a folder of a
  larger repository.
- **Packages travel as source.** `blood pkg` keeps the files of a package in a cache of your own
  account, `~/.cache/blood/v1/pkgs` unless `BLOOD_PKG_CACHE` names another directory, and the compiler
  builds them with your program. Nothing is distributed compiled. `package.lock` pins each package to
  a commit and to a BLAKE3 hash of its files. Up to Blood 0.0.22 the files were under `.blood/pkgs/`
  of the project, and that is still how a message of the compiler names them.
- **Blood's own packages come the same way.** About a hundred live in Blood's repository: `http`,
  `tls`, `csv`, `cbor` and others. `blood pkg add csv` writes `Dep { name: "csv", source: .Blood }`,
  which is that repository at the tag of your compiler. Only the standard library comes with the
  compiler, already compiled.
- **A fetched package may do nothing it was not allowed.** Reading the clock, the environment, the
  network or the file system takes a capability, and a package from outside your workspace has none
  unless the `Dep` that names it lists them. `blood pkg add` does not add a package that wants some
  until you pass them, and prints the line to pass.
- **C code is compiled on your machine.** A package with C sources needs `allow_ffi: true` from you,
  and the libraries it links have to be there already: inside the package, or under a few system trees
  such as `/usr/local/include` and `/usr/local/lib`.

`blood guide packages` is Blood's own page on all of this.

## What these packages ask for {#capabilities}

Every package you can depend on declares the same three capabilities: the runtime uses them, and the
binding and each client depend on the runtime and have to hand them on:

| Capability | What it is used for |
|---|---|
| `.Clock` | The date a request is signed with, the pauses between retries, the duration in a log line |
| `.Env` | The region, the endpoint override, the credentials and bearer tokens of the environment, and `AWS_CA_BUNDLE`, which the binding reads |
| `.Random` | [Idempotency tokens](/guide/idempotency), and the pauses and the call ids of the [retry layers](/guide/retries-logging) |

<<< @/.vitepress/excerpts/runtime-package.blood

A generated client says the same and nothing more:

<<< @/.vitepress/excerpts/generated-package.blood

None of them asks for `.Net` or `.Fs`. `test_caps` is what a package's own tests may use; a program
that depends on the package is not asked for it. The connections, and the files the credential chain
reads, are the work of the AWS Common Runtime, which is C: that is what `allow_ffi: true` on `aws.crt`
lets in, and it is the grant that counts. C code runs with everything the process may do.

<<< @/.vitepress/excerpts/crt-package.blood

## Depending on them from Git {#from-git}

### 1. Put the CRT where a fetched package finds it {#crt}

A fetched package holds what its repository holds, so it cannot carry libraries built on the spot.
`aws/crt/package.blood` names two directories outside itself, and the CRT has to be in them: the
headers in `/usr/local/include/blood-aws-crt`, the archives in `/usr/local/lib/blood-aws-crt`. They
are directories of their own, because the headers of AWS-LC are named like OpenSSL's and would
otherwise be found by every other build on the machine. This is for Linux and macOS: on Windows see
[below](#crt-windows).

There are two ways to fill them: [the archive of a release](#crt-archive), which one command
fetches, checks and installs, and [a build from source](#crt-source) in a checkout of this
repository, which trusts nothing but the pinned sources.

#### From the archive of a release {#crt-archive}

Each release from v0.7.0 on carries the CRT already built,
as one archive for each system and a file of their SHA-256 sums, `SHA256SUMS`. Two programs fetch
the archive of your system, check it and install it, with no clone, no CMake and no C build.

One is [`baws`](/reference/baws#crt), the project's command-line tool, which
[Getting started](/guide/getting-started#baws) installs. Its command line is under
[the compatibility promise](/project/compatibility#baws) from 1.3.0:

```sh
baws crt install --version v2.2.0
```

In a project that has its `package.lock`, `--version` may be left out: it is then the tag the
project depends on, and the first line printed says so.

Or the script, which is covered by the promise, and which `baws crt install` is written after:
the same options, the same checks in the same order, the same one command through `sudo`, the
same last line.

<div class="language-sh"><pre><code>curl -fsSLO {{ $facts.repository.replace('github.com', 'raw.githubusercontent.com') }}/v2.2.0/scripts/install-crt.sh
sh install-crt.sh --prebuilt --version v2.2.0</code></pre></div>

In a clone it is `scripts/install-crt.sh --prebuilt --version v2.2.0`. Write no `sudo` in front
of either. Both prepare everything as you, in a temporary directory only you can read, and ask for
`sudo` once, for one fixed command that copies the checked files into place and makes them root's. Where
the two directories are yours to write (a member of the group `staff` on
Debian, for one), they do not ask, and what is installed is then yours, not root's: the last lines say whose
it is, and warn when others than root can write where it was put.

What follows is written for the script, and holds for `baws crt install` with the same options;
[the reference](/reference/baws#crt-differs) lists where the two differ.

`--version` is the tag your project depends on. The script does not guess it: the C file of
`aws.crt` at that tag is compiled against these headers. The script needs `curl`, `tar`, `gzip`,
and `sha256sum` or `shasum`; `baws` reads the archive itself, and
[runs `curl` and little else](/reference/baws#crt-programs).

**Which systems.**

| System | Archive | Needs |
|---|---|---|
| Linux x86-64 | `linux-x86_64` | glibc, not older than the one the archive's manifest names: 2.33 in the archive of the rehearsal, `v0.7.0-rc.1` |
| Linux arm64 | `linux-arm64` | glibc, not older than the one the archive's manifest names |
| macOS arm64 | `macos-arm64` | macOS 15 or newer |
| Windows x86-64 | `windows-x86_64` | A clone, and `--vendor`: see [On Windows](#crt-windows) |

There is no archive for a Linux whose libc is musl or for another processor. There is none for
macOS on x86-64 either, where the library cannot be used at all: Blood has no toolchain for that
system. When no archive fits, the script says which case it is, installs nothing and ends with status 3. The
build [from source](#crt-source) remains.

**What is checked.** Each check that fails stops the install, and nothing is installed:

1. The SHA-256 of the archive is the one in the release's `SHA256SUMS`. That says the file is the
   one the release holds. It does not say who put it there: whoever can change the assets of a
   release can change both files.
2. When GitHub's CLI, `gh`, is installed and logged in, the script runs `gh attestation verify`.
   GitHub has to confirm that this file was built by the workflow `release-crt.yml` of this
   repository, on GitHub's own runners, from that tag. Somebody who can only edit a release cannot
   make that proof.
3. The archive holds only plain files under its own directory, at most 2,000 of them and at most
   200 MiB unpacked.
4. The archive's `MANIFEST.txt` names this version and this system and lists every file with its
   SHA-256, and each unpacked file matches. This system is not older than the one the archive was
   built for.

Without `gh`, or with a `gh` that is not logged in, the second check is left out and the install
goes ahead on the SHA-256 alone. The last line the script prints then starts with
`BUILD PROVENANCE: NOT CHECKED`. Three options change that:

```sh
scripts/install-crt.sh --prebuilt --version v2.2.0 --attestation require
scripts/install-crt.sh --prebuilt --version v2.2.0 --source-digest <the 40 digits of the tag's commit>
scripts/install-crt.sh --prebuilt --version v2.2.0 --sha256 <a sum you recorded>
```

- `--attestation require` stops when the provenance cannot be checked.
- `--source-digest` asks in addition that the tag was that commit when the archive was built. A tag
  can be moved, a commit cannot. It makes the provenance check required.
- `--sha256` takes the sum from you, and `SHA256SUMS` is not read. A sum written down at an earlier
  install is not the release's to change.

The same question can be asked of GitHub by hand, about a downloaded archive:

<div class="language-sh"><pre><code>gh attestation verify blood-aws-crt-v2.2.0-linux-x86_64.tar.gz \
  --repo {{ $facts.package_source.replace('github:', '') }} \
  --signer-workflow {{ $facts.package_source.replace('github:', '') }}/.github/workflows/release-crt.yml \
  --source-ref refs/tags/v2.2.0</code></pre></div>

The script adds `--deny-self-hosted-runners`, and `--source-digest` when you gave one.

**What you trust.** With the archive: this repository's release workflow and GitHub, which built
and signed it, and the script that checks. Take the script from the tag you install, and read it if
you have doubts. With the build from source: the pinned sources and your own compiler, and nobody
else. The build from source stays the default of `scripts/install-crt.sh`, and nothing that worked
before changed.

The archives of Linux are reproducible: two builds of the same sources with the same compiler gave
the same bytes. For macOS the same is meant and was not checked. The archive of Windows is not
reproducible.

**What is installed.** The headers, the static libraries, the licence and notice files of each
library in `/usr/local/lib/blood-aws-crt/licenses`, and the manifest in
`/usr/local/lib/blood-aws-crt/MANIFEST.txt`. The manifest records the version and the system, the
commit of this repository, each library with its tag and commit, the patches, the compiler and
flags, the oldest glibc or macOS the libraries run on, and the SHA-256 of every file. Directories
are `0755` and files `0644`. Everything is root's when it was installed through `sudo` or as root;
otherwise it is yours.

#### From source {#crt-source}

Build the CRT in a checkout of this repository, at the release you are going to depend on, and
copy it:

<div class="language-sh"><pre><code>git clone --depth 1 --branch v{{ $facts.library_version }} {{ $facts.repository }}.git
cd {{ $facts.repository.split('/').pop() }}
scripts/build-crt.sh
sudo scripts/install-crt.sh</code></pre></div>

It needs `git`, `cmake`, `ninja` or `make`, and a C compiler. Nothing is trusted but the pinned
sources: each library is fetched at a tag and refused when the tag is not the pinned commit.
[Scripts](/reference/scripts#install-crt) has the details.

#### Upgrading and removing {#crt-upgrade}

To move to another release, run the same command with the new tag. The two directories are replaced
whole, so nothing of the older version stays behind. A run that is interrupted leaves the install
that was there.

To remove the CRT, whichever way it was installed:

```sh
baws crt remove                        # asks for sudo itself
sudo scripts/install-crt.sh --remove   # or the script, in a clone
```

#### On Windows {#crt-windows}

On Windows the archive has one use, and it is inside
a clone of this repository. In Git Bash:

```sh
scripts/install-crt.sh --prebuilt --version v2.2.0 --vendor
```

That unpacks the checked archive into `aws/crt/vendor` of the clone, where `scripts/build-crt.sh`
would have built the same libraries. Programs built in that clone then link without CMake and
without a C build. `--vendor` works the same on Linux and macOS: see
[Scripts](/reference/scripts#install-crt-vendor) for what it refuses.

Nothing is installed outside a clone on Windows, and the script refuses to try. A program outside
the clone that depends on `aws.crt` from Git cannot link there, wherever the libraries are put:
Blood, as of 0.0.25, resolves `/usr/local/include/blood-aws-crt` to the drive, no longer counts it among the
directories a package may name, and stops with the line below. It was not tried again on 0.0.26.

```text
include directory C:/usr/local/include/blood-aws-crt resolves outside package root
```

So on Windows a program is built in a clone, as a package of its workspace: see
[Working in a clone](/project/contributing#in-a-package-of-your-own).

### 2. Add the packages

In your project:

<div class="language-sh"><pre><code>blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws     --caps Clock,Env,Random
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws/crt --name aws.crt --caps Clock,Env,Random --allow-ffi
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws/sqs --name aws.sqs --caps Clock,Env,Random</code></pre></div>

One line for the runtime, one for the binding to the CRT, one for each service. What follows the `@`
is the tag of a release, and `--name` is the name the package gives itself, which differs from its
folder. Without `--caps`, Blood answers with what the package wants and changes nothing:

```text
pkg: authority approval required (no files modified)
  direct dependency 'aws' requires caps: [.Clock, .Env, .Random]
    flags:    --caps Clock,Env,Random
```

Afterwards `package.blood` has three lines like this one, and `package.lock` the commit and the hash
of each package:

<div class="language-blood"><pre><code>Dep { name: "aws.sqs", source: .Git { url: "{{ $facts.repository }}.git", tag: "v{{ $facts.library_version }}", path: "aws/sqs" }, caps: [.Clock, .Env, .Random] }</code></pre></div>

Take every package at the same revision. The packages name each other without a version, and Blood
takes such a neighbour from the same commit.

A release is a tag and nothing else. To follow the branch between two releases, write
`--branch main` in place of the `@` and its tag; to name one commit, `--rev` and its full id, because
Blood does not take an abbreviated one. Whichever it is, `package.lock` pins the commit that was
fetched.

### 3. Write the program

The program of [Getting started](/guide/getting-started#first) is written for such a project: under
`namespace app` in `main.blood`, it compiles as it is.

```sh
blood check
blood build app.main -o app
```

`scripts/check-consumer.sh` does all of this on every push, twice: with a repository made out of the
checkout, and with the pushed commit as GitHub serves it. Each time it makes a program, adds the three
packages, and checks, builds and runs the program. When a release is tagged, it does so a third time,
with the tag.

## The client of any service {#any-service}

Only the checked-in clients can
be named from a project of your own. For the others, one command generates the client of any of
the {{ $n($t.services) }} services into your project. The generated clients are not published: the
command is the way to get one. [Generating a service](/guide/generating#add) has every option and the
exit statuses.

### What the project needs {#any-service-needs}

- The runtime and the binding, `aws` and `aws.crt`, from Git and at the same release, as
  [above](#from-git). The generator writes a client for the runtime of its own release. It reads the
  version of `aws` in the project's `package.lock`, and stops when there is none or when it is another
  one.
- `curl`, which fetches the model from `raw.githubusercontent.com`. It is not needed with `--model`
  or `--models`, which read a model of this machine.

### Three ways to run it {#any-service-ways}

**With `baws`**, the project's command-line tool, which
[Getting started](/guide/getting-started#baws) installs: one program that carries the generator of
its release, so that nothing is built first and no clone is needed. In the project:

```sh
baws add kinesis
```

`baws list kin` lists the services. `baws` is there from 1.1.0 on, and from 1.3.0 its command line is under
[the compatibility promise](/project/compatibility#baws), as the two ways below are. [Its page](/reference/baws#add) has the options, the exit
statuses and [which release of the runtime it writes for](/reference/baws#version-rule).

Where the project has the runtime of another release than this `baws`, or of a commit that is no
release, `baws add` builds the generator of that commit first, which needs `blood` and takes as long
as a build; `--build-generator` asks for that whatever the project has.

::: info `scripts/add-client.sh` was removed in 1.7.0
Up to 1.6.0 a script did the same without `baws`: it built the generator of the project's commit
on each run. `baws add` does what it did, and `baws add --build-generator` builds the generator the
way it did. The script is still in the tag `v1.6.0` and in the tags before it; from 1.7.0 on no
check runs it.
:::

**From a clone of this repository**, at the release the project depends on. `--project` names the
directory of your `package.blood`:

```sh
blood run aws.codegen.main -- add kinesis --project ../app
```

**By hand**, with a small project of your own next to the program. This is what
`baws add --build-generator` does. The generator is a package like the others, and `aws.codegen.run` is its command line:

<div class="language-sh"><pre><code>blood new generator
cd generator
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws     --caps Clock,Env,Random
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path codegen --name aws.codegen --caps Clock,Env,Random,Fs,Stdio,Process</code></pre></div>

```blood
namespace generator

pub fn main() -> u8 needs { std.sys.Host } {
    aws.codegen.run(std.os.args())
}
```

```sh
blood build generator.main -o aws-codegen
./aws-codegen add kinesis --project ../app
```

Take both packages at the revision the program has the runtime at, and give the generator project the
same Blood with `blood toolchain use`. The tag above is that of the latest release.

### What is written {#any-service-written}

```text
app.aws.kinesis: service Kinesis (Kinesis 2013-12-02), protocol awsJson1_1, 57 operations, 180 structures, 22 enums, 18 errors, 0 skipped, 4 paginated, 3 waiters
aws/kinesis: 7 files written
ok: check
The client is `app.aws.kinesis.Kinesis`, and its layer `app.aws.kinesis.Kinesis.Live`.
It is part of your package: nothing changes in `package.blood`. Running this again writes it again.
```

- **The files** go under `aws/<name>/` of the project: `service.blood`, `types.blood`, `enums.blood`,
  `errors.blood` and `endpoint_rules.blood`, and `pages.blood` and `waiters.blood` where the model has
  paginated operations and waiters. `--out` names another directory. One outside the project is
  written too, but `blood check` is not run on it, and the last line says so.
- **The client is a namespace of your own package**, `<package>.aws.<name>`: `app.aws.kinesis` in a
  package named `app`. It is not a package of its own, and it has no `package.blood`. In this
  repository the same client is the package `aws.kinesis`. In your project that name is not free: the
  generator's own account of it is that Blood {{ $facts.blood_version }} gives every name under `aws.`
  to the `aws` package the project fetches, so a package named `aws.<name>` cannot stand next to it.
  `--namespace` picks another name. One under `aws.` is refused, and so is the namespace of your
  package itself, `app` here: name one below it.
- **Nothing changes in `package.blood` or `package.lock`.** The client depends on `aws` alone, which
  the project already has.
- **`blood check` runs on what was written**, in the project. `--no-check` leaves it out.

Commit the files with your program. They are what a build reads: nothing is generated or fetched when
the program is compiled.

### Calling it {#any-service-calling}

The client is called like a checked-in one, by its longer name. This program is the one
`scripts/check-add-client.sh` builds and runs:

```blood
namespace app

priv fn streams() -> u64 needs { app.aws.kinesis.Kinesis } fails { aws.Error } {
    let page = app.aws.kinesis.Kinesis.list_streams(app.aws.kinesis.ListStreamsInput {})?
    let names = page.stream_names ?? []
    names.len()
}

pub fn main() -> u8 needs { std.sys.Host } {
    try {
        let config = aws.Config.from_env()?
        provide {
            aws.crt.Native,
            aws.crt.Live(aws.crt.Options.from_env()),
            aws.Call.Live(config),
            app.aws.kinesis.Kinesis.Live,
        } {
            let count = streams()?
            std.sys.Stdio.write_out("${count} streams\n") ?? ()
        }
        0
    } catch {
        e => {
            std.sys.Stdio.eprintln(e.describe())
            1
        },
    }
}
```

### Lint {#any-service-lint}

`blood lint` reads the generated files with the rest of your package, and gives the advice
`unmarked_copy` for a generated structure that holds only values that copy: four of them in the
client of KMS. This repository turns that rule off for the whole workspace, and its `blood-lint.json`
is these three lines:

```json
{
  "allow": ["unmarked_copy"]
}
```

With that file in the project, `blood lint` on a program that holds the client of KMS says
`ok: 0 lint findings`. It turns the rule off for your own code too.

### After moving to another release {#any-service-upgrade}

A generated client is written by the generator of one release. Whether it has to be generated
again when the project moves depends on the releases:

- **From 0.7.0 or earlier to 1.0.0: yes.** The traits generated code implements were renamed, and
  what the old generator wrote does not compile against the new runtime:
  [Upgrading](/guide/upgrading#move).
- **Between two releases of one major version, from 1.0.0 on: no.** The runtime keeps compiling
  what an earlier generator of the major wrote, which CI checks for the releases a list names:
  [Compatibility](/project/compatibility#generated-yours). Generating again is how the client gets
  the operations and members of newer models, and it can change what the client declares.
- **From 1.x to 2.0.0: yes.** What a generator of 1.x wrote does not compile against the runtime of
  2.0.0: [Upgrading](/guide/upgrading#to-2-0-0).

To generate again after
[moving the tags and running `blood pkg lock`](#moving), run the same command:

```sh
baws add kinesis          # with the baws of the new release
```

`baws` writes with
[the generator it carries](/reference/baws#version-rule). The second line of the output
says what the new generator changed: `up to date, 7 files unchanged`, or the files it changed, added
and removed. A change made by hand to a generated file is written over. A `.blood` file the generator
did not write stops the run with status 4, and nothing is written. So does the client of another
service, or the same client under another namespace, in the directory.

This was run between two tags of a scratch repository, not between two releases: 0.7.0 is the first
with the command.

### A service that is checked in {#any-service-checked-in}

The {{ $word($facts.clients.length) }} checked-in clients are packages already, and are not generated
into a project. The command answers with the line that adds the package, exits with status 5 and
writes nothing. `baws` starts the line with `baws:` instead:

```text
aws.codegen: `aws.sqs` is a package of this library already, and nothing was written. Depend on it:
    blood pkg add github:guizmaii-opensource/blood-aws@v2.2.0 --path aws/sqs --name aws.sqs --caps Clock,Env,Random
```

### On Windows {#any-service-windows}

A program that fetches `aws.crt` from Git does not link on Windows: see [step 1](#crt-windows). There
the program lives in a clone of this repository, and so does the client, as a package of the
workspace:

```sh
blood run aws.codegen.main -- add kinesis
```

CI runs it on Windows for one service, KMS, in a clone.

### Limits {#any-service-limits}

- **Where `baws add` builds a generator, it builds it on each run.** That is the case for a project
  whose runtime is [not of the release of that `baws`](/reference/baws#version-rule). A generator
  built by hand, the third way, is built once.
- **Fetching the generator from GitHub is not proven.** `scripts/check-add-client.sh --baws`
  has `baws add --build-generator` build it from a copy of the checkout, committed and tagged in a
  scratch directory and named by a `file://` address. No run has fetched `codegen` from GitHub yet.
- **A project on `v0.6.0` has to move first.** `baws add` then stops and says that the generator
  of that release has no `add` yet.

## Moving to another release {#moving}

The packages of this library are released together, so they move together.
[Compatibility](/project/compatibility) says what a patch, a minor and a major version may ask of
your code, and [Upgrading](/guide/upgrading) what the move [to 2.0.0](/guide/upgrading#to-2-0-0) and
[the one to 1.0.0](/guide/upgrading#to-1-0-0) ask.

1. In `package.blood`, write the new tag in the line of every package of this library.
2. Run `blood pkg lock`, which fetches that tag and writes `package.lock` again.

```sh
blood pkg lock
blood check
```

That is for a release written for the Blood the project is on already. Where the release moves
to another Blood as well, as 2.2.0, 2.1.0, 1.8.1, 1.8.0 and 1.7.0 do, the second step is `blood pkg update`, once the new
Blood is installed and pinned: Blood's own packages, where a project has some, then move to the
tag of the new compiler. [Moving your project to Blood 0.0.30](#blood-0-0-30) has those lines for 2.2.0,
[to Blood 0.0.29](#blood-0-0-29) those of 2.1.0,
[to Blood 0.0.28](#blood-0-0-28) those of 1.8.1,
[to Blood 0.0.27](#blood-0-0-27) those of 1.8.0, and [to Blood 0.0.26](#blood-0-0-26) those of 1.7.0.

The first step is needed either way: nothing else moves the tags. That was tried on Blood 0.0.25,
and not again on 0.0.26. `blood pkg add` with the new tag, for one package while the
others are at the old one, changed nothing, and `blood pkg update` alone kept what a tag pins:

```text
pkg: `aws` exceeds its package.blood edge: incompatible versions 0.3.0 and 0.2.0
pkg: update: unchanged
```

Once the tags are changed, `blood check` stops until the lock file is written again:

```text
error: package.lock: `aws` exceeds its package.blood edge: the ref pin
```

A release is written against one Blood, and pins the libraries of the CRT. Before the two steps,
install the Blood the release names and give the project that pin, with `blood toolchain use`, then
install the CRT of the new release: `baws crt install --version` or
`scripts/install-crt.sh --prebuilt --version` with the new tag,
[from the release's archive](#crt-upgrade). Or run `scripts/build-crt.sh` and
`scripts/install-crt.sh` again from a clone of the release: the first builds only what is no longer
up to date.

## Moving your project to Blood 0.0.30 {#blood-0-0-30}

The library is written for Blood 0.0.30 from `v2.2.0`. Install Blood 0.0.30, write `v2.2.0` in the lines of
`package.blood` that name this library, and run:

```sh
blood toolchain use 0.0.30
blood pkg update
blood check
```

The first line is required. Blood 0.0.30 refuses a project that is pinned to an older Blood:

```text
blood: ./package.blood pins Blood 0.0.29, which is older than the minimum allowed checkout pin 0.0.30
```

On Linux and macOS on arm64, Blood 0.0.30 needs Clang 18 or newer, or Apple Clang 17 or newer. The grants
in the workspace of the telemetry packages did not change for it.
[What Blood 0.0.30 changes](/guide/upgrading#blood-2-2-0) has the rest, and Blood's own list is in the
toolchain, in `share/migrations/UPGRADE.md`.

A project with the runtime of `v2.1.0` was tried with the first line alone: it type-checks with Blood 0.0.30,
and `blood pkg update` leaves its lock file as it was.

## Moving your project to Blood 0.0.29 {#blood-0-0-29}

`v2.1.0` was the first release written for Blood 0.0.29. Install Blood 0.0.29, write `v2.1.0` in the lines of
`package.blood` that name this library, and run:

```sh
blood toolchain use 0.0.29
blood pkg update
blood check
```

The first line is required. Blood 0.0.29 refuses a project that is pinned to an older Blood:

```text
blood: ./package.blood pins Blood 0.0.28, which is older than the minimum allowed checkout pin 0.0.29
```

The grants in the workspace of the telemetry packages did not change for it. A project that depends on
Blood's `crypto.awslc` itself adds `caps: [.Random]` to that dependency. Your code changes only if it
uses a part of Blood that 0.0.29 changed: [What Blood 0.0.29 changes](/guide/upgrading#blood-2-1-0) lists
those that a program with this library can meet. Blood's own list is in the toolchain, in
`share/migrations/UPGRADE.md`. `blood rewrite --to 0.0.29 --from 0.0.28` shows what Blood's migration rules
find in your code, and changes nothing without `--apply`.

## Moving your project to Blood 0.0.28 {#blood-0-0-28}

`v1.8.1` was the first release written for Blood 0.0.28, and no line of the library's code changed for
it: 1.8.1 is that move and nothing else, [From 1.8.0 to 1.8.1](/guide/upgrading#to-1-8-1).
`v2.0.0` is written for the same Blood, and changes what a program has to say:
[From 1.x to 2.0.0](/guide/upgrading#to-2-0-0). With Blood 0.0.28 installed, and `v1.8.1` written
in the lines of `package.blood` that name this library:

```sh
blood toolchain use 0.0.28
blood pkg update
blood check
```

Nothing else changes, in a project with telemetry either: Blood 0.0.28 takes the manifest,
the grants and the program that [0.0.27 asked for](#blood-0-0-27). That was tried on a
project with the runtime, the binding to the CRT and a client of `v1.8.0`, which is written
for Blood 0.0.27. Given the pin of 0.0.28 with the first line, its lock file stayed byte for
byte what it was, it type-checked, and its program was built. With one of Blood's own
packages in the lock file, `otel`, `blood check` stops until the second line has run:

```text
error: package.lock: `otel` exceeds its package.blood edge: the ref pin (expected refs/tags/v0.0.28 for toolchain 0.0.28; run blood pkg update)
```

**Blood's packages over OpenSSL.** Blood 0.0.28 removed `crypto.openssl` and `tls.openssl`,
and has `crypto.awslc` and `tls.awslc` in their place. This library depends on none of them,
and the layer of `tls.Tls` a program with telemetry provides, `tls.Unaudited` or
`tls.Disabled`, is of Blood's `tls`, which stays. A project that names one of the two removed
packages for its own use changes its dependencies, its grants and its `provide` before
`blood pkg update`: Blood's notes on 0.0.28 have the lines.

`blood rewrite --to 0.0.28 --from 0.0.27` shows what Blood's own migration rules would change
in your code. In this repository they changed nothing.

## Moving your project to Blood 0.0.27 {#blood-0-0-27}

`v1.8.0` is written for Blood 0.0.27, the one release that is; `v1.8.1` is written for
[Blood 0.0.28](#blood-0-0-28), which asks nothing more. Nothing the library declares changed
for 0.0.27: <SourceLink path="api/surface.txt" /> is the file of 1.7.1. 1.8.0 is that move and
nothing else: [From 1.7.1 to 1.8.0](/guide/upgrading#to-1-8-0). With Blood 0.0.27 installed,
and `v1.8.0` written in the lines of `package.blood` that name this library:

```sh
blood toolchain use 0.0.27
blood pkg update
blood check
```

A project that calls AWS and has no telemetry changes nothing else. That was tried from the
other side too: a project with the runtime, the binding to the CRT and a client of `v1.7.0`,
which is written for Blood 0.0.26, was given the pin of 0.0.27 with the first line, and its
lock file stayed byte for byte what it was, it type-checked, and its program was built. That
is no promise for `v1.7.0` on 0.0.27, which [is for the Blood a release
names](/project/compatibility#blood): it says that the move asks nothing of the calls.

What Blood 0.0.27 asks is of the project itself, in three places. The first two are rules of
the language that this repository ran into, in a test and in `baws`; the third is for a
project with telemetry.

**A `fork` and the `provide` of its layer.** A `fork` may no longer use a layer that has state
or a `defer`, when that layer is provided inside the `scope` the task belongs to: the block of
the layer could end before the task is joined. Of this library, those are the layers that are
given something: `aws.crt.Live(options)`, `aws.Call.Live(config)`, `aws.Call.Retry(policy)`
and the like. A layer that holds nothing, as the `Live` of a generated client, may stay where
it is. Blood 0.0.26 takes both of these, and Blood 0.0.27 refuses the first:

```blood
provide { std.tasks.PoolTasks } {
    scope {
        provide { aws.crt.Native, aws.crt.Live(aws.crt.Options.from_env()), aws.Call.Live(config), aws.sqs.Sqs.Live } {
            let task = fork { (try aws.sqs.Sqs.list_queues(aws.sqs.ListQueuesRequest {})).is_ok() }
            std.tasks.Task.join_ok(move task)
        }
    }
}

provide { std.tasks.PoolTasks } {
    provide { aws.crt.Native, aws.crt.Live(aws.crt.Options.from_env()), aws.Call.Live(config), aws.sqs.Sqs.Live } {
        scope {
            let task = fork { (try aws.sqs.Sqs.list_queues(aws.sqs.ListQueuesRequest {})).is_ok() }
            std.tasks.Task.join_ok(move task)
        }
    }
}
```

```text
rejected service_wiring: a `fork` body cannot use stateful or cleanup-bearing layer `aws.Call.Live` from a `provide` inside its enclosing `scope`, because the `provide` may exit before the task is joined: move `provide` outside `scope`, or wrap the `fork` in an inner `scope` inside `provide`
```

The second is how the examples and the pages of this guide were written already: `provide`
around the program, `scope` inside it. No example and no program of this repository had the
first form; one test of the binding had, to have a task still running when the runtime of its
layer is closed. The binding answers such a task as before, with `RuntimeClosed`: Blood now
keeps a program from getting there this way.

**A text that is assigned later is owned.** A local that starts as a literal and is assigned
or added to afterwards is owned text now, as if a function had returned it, so another text
that is assigned to it and used again is cloned where it is kept. Blood says where:

```blood
let how = ""
let install = "install gh (https://cli.github.com), ${login}"
if missing { how = install }   // Blood 0.0.27 refuses the function for these two lines,
if late { how = install }      // and takes it with `how = install.clone()` in both
```

```text
unsupported ownership: a value that is kept (stored, returned or moved on) must be owned, and copies are stated, never implicit: write `.clone()` where it is kept
```

`blood rewrite --to 0.0.27 --from 0.0.26` shows what Blood's own migration rules would change
in a project, and writes nothing without `--apply`. In this repository it changed no file, and
neither of the two rules above is one it rewrites: `blood check` finds them. It does not run
on a project that does not load, so a project with grants changes its manifest first.

### A project with telemetry {#blood-0-0-27-telemetry}

A project that depends on Blood's `http` and `otel.http`, for `aws.otel` or `aws.otlp`, has its
manifest to change before any `blood` command of 0.0.27 takes it, and one line of its program.

**Every grant says where its package comes from.** Blood 0.0.27 refuses a `Grant` without a
`source`, in `blood toolchain use 0.0.27` already (`Grant needs a field 'source'`), and Blood
0.0.26 refuses one with it. So the grants are changed by hand, and the commands above are run
after that. In the manifest the grants are in, `package.blood` or the `workspace.blood` of a
workspace:

```blood
grants: [
    Grant { via: ["http", "schedule"], caps: [.Clock] }                        // as 1.7.0 wrote them
    Grant { via: ["http", "tls"], caps: [.Fs] }
    Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
    Grant { via: ["otel.http", "log"], caps: [.Clock, .Env, .Fs, .Stdio] }
]

grants: [
    Grant { via: ["http", "schedule"], source: .Blood, caps: [.Clock] }        // for Blood 0.0.27
    Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    Grant { via: ["otel.http", "log"], source: .Blood, caps: [.Clock, .Env, .Fs, .Stdio] }
]
```

**`tls` becomes a dependency of the project, and its grant goes.** Blood's HTTP client asks
for a service, `tls.Tls`, where up to 0.0.26 it used Blood's own TLS without being told. The
program that provides `http.ClientFetch` provides a layer of it, so it names `tls`, and Blood
lets a package name only what its own manifest lists. Blood takes no grant on the way to a
package the project depends on itself: the line `via: ["http", "tls"]` is removed, as above,
and this one is added to `deps`:

```blood
Dep { name: "tls", source: .Blood, caps: [.Fs] }
```

Then `blood toolchain use 0.0.27`, `blood pkg update` and `blood check`. Done in another
order, Blood says which line is in the way:

```text
pkg: `tls` exceeds its package.blood edge: a direct dependency's authority stays on its Dep edge, not a grant; remove Grant { via: ["http", "tls"], source: .Blood, caps: [.Fs] } from grants
```

**The program names its TLS.** Where it provides `http.ClientFetch`, it provides a layer of
`tls.Tls` in the same `provide`:

```blood
provide { tls.Unaudited, http.DnsLookup, http.ClientFetch(to_collector) } {
    ...
}
```

```text
rejected missing_provider: layer `http.ClientFetch` needs `tls.Tls`, which nothing provides here — add a layer for `tls.Tls` to the same `provide { ... }`, or write `needs { tls.Tls }` on the enclosing definition and provide it one level up
```

`tls.Unaudited` is the TLS the client used before, and `tls.Disabled` is for a collector that
is reached without TLS: [TLS for the exporter](/guide/telemetry#otel-tls) says what each is.
Provide it once, around the program: Blood's notes say that a `tls.Unaudited` provided anew
around each helper type-checks and then fails its connections.

Nothing changed in `aws.otel`, `aws.metrics` and `aws.otlp` themselves, nor in what they ask
for. `baws add otel` and `baws add otlp` of 1.8.0 write the three grants and add `tls`
first; on a project that still has the lines of 0.0.26 they stop, name them, and change
nothing: `add` rewrites no grant that is there.

Two things Blood's own exporters do differently at run time, which no type check shows. The
`timeout` of an `otel.http.Config` now bounds a whole export of Blood's exporter, every try
and every pause between two together, where it bounded each try; and its pauses have jitter
unless `jitter: false` says otherwise. `aws.otlp.Exporter` sends the metrics with tries of
its own, as it did: there `timeout` is still for one try. And `otel.resource_from_env` puts
what the environment says over a resource that already has `service.name=unknown_service` and
three `telemetry.sdk.*` attributes, so a program that used it without naming its service now
sends that name.

## Moving your project to Blood 0.0.26 {#blood-0-0-26}

`v1.7.1` is written for Blood 0.0.26, as `v1.7.0` was, the first release that is; `v1.8.0` is
written for [Blood 0.0.27](#blood-0-0-27), `v1.8.1` and `v2.0.0` for [Blood 0.0.28](#blood-0-0-28), `v2.1.0` for [Blood 0.0.29](#blood-0-0-29), and `v2.2.0` for [Blood 0.0.30](#blood-0-0-30). A project on
`v1.6.0` moves to both at once: [From 1.6.0 to 1.7.0](/guide/upgrading#to-1-7-0) has the steps,
and [from 1.7.0 to 1.7.1](/guide/upgrading#to-1-7-1) there is nothing to change. With Blood 0.0.26 installed, and
`v1.7.1` written in the lines of `package.blood` that name this library:

```sh
blood toolchain use 0.0.26
blood pkg update
blood check
```

`blood pkg update` here, and not the `blood pkg lock` of [a move within one Blood](#moving):
Blood's own packages, where a project has some, move to the tag of the new compiler.

What decides it is telemetry. Blood 0.0.26 moved the OTLP exporters out of its package
`otel` into a new one, `otel.http`, with other types, so `aws.otlp` of `v1.6.0` does not
compile on 0.0.26 and that of `v1.7.0` does not compile on 0.0.25. A project that depends on
Blood's `otel` has [its manifest to change](/guide/upgrading#telemetry-manifest-1-7-0), and
one that calls `aws.otlp` has [a few lines of source](/guide/upgrading#otlp-1-7-0).

The rest did not need the move. The runtime, the binding, the generator, the clients, the
Lambda runtime and `baws` of `v1.6.0` type-check on Blood 0.0.26 as they are, and those of
`v1.7.0` on Blood 0.0.25: both were tried, with `blood check` in a clone. They are tested with
0.0.26 only, and [the promise](/project/compatibility#blood) is for the Blood a release names.

`blood rewrite --to 0.0.26 --from 0.0.25` shows what Blood's own migration rules would change
in a project, and writes nothing without `--apply`. In this repository it changed no file. It
does not run on a project that does not load, so a project with telemetry changes its
manifest first.

## Moving your project to Blood 0.0.25 {#blood-0-0-25}

Blood 0.0.25 does not compile `v1.1.0`. Since 0.0.24 Blood no longer lets an owning part be taken out of a borrowed
value, and the runtime did that in two lines of one function, so `blood check` stops in a program
that depends on `v1.1.0`. Every release since `v0.4.0` has those two lines:

```text
[access] rejected view_escapes: borrowed view (borrowed at expr 17) (aws:aws.duplex_write) at .blood/pkgs/…/duplex.blood:152:19 (expr 40)
error: 1 definition(s) refused
```

So a project moves to Blood 0.0.25 and to `v1.6.0`, which is written for it as `v1.5.0`, `v1.4.0`, `v1.3.0` and `v1.2.0` were, at once, or stays
on Blood 0.0.23 with `v1.1.0`. With Blood 0.0.25 installed, write `v1.6.0` in the lines of
`package.blood` that name this library, then:

```sh
blood toolchain use 0.0.25
blood pkg lock
blood check
```

Nothing this library declares changed, and no generated client did. Your own code can meet the
rule that stopped the runtime. Where `chunk` is borrowed, as what a `match` arm or a `for` binds and
an element taken with `[i]` are, Blood 0.0.25 refuses the first line and takes the second:

```blood
let bytes = (chunk.bytes ?? aws.Blob { bytes: [] }).bytes
let bytes = (chunk.bytes.clone() ?? aws.Blob { bytes: [] }).bytes
```

`blood rewrite --to 0.0.25 --from 0.0.23` shows what Blood's own migration rules would change in a
project, and writes nothing without `--apply`. The rules are those of Blood 0.0.24: 0.0.25 is a
patch release of it and adds none. Blood's notes write the same command with `--to 0.0.24`, which
leaves the pin at 0.0.24 for `blood toolchain use 0.0.25` to raise. In this repository either
changed the pin and nothing else.
The packages in the cache of your account stay where they are: a project whose tags do not change
needs no `blood pkg fetch`, and its `package.lock` stays byte for byte the same.

## Moving your project to Blood 0.0.23 {#blood-0-0-23}

Once Blood 0.0.23 is installed, a project on Blood 0.0.22 that depends on `v0.3.0` or `v0.2.0` moves
with three commands. The lines of `package.blood` that name this library stay as they are, and so
does `package.lock`:

```sh
blood toolchain use 0.0.23
blood pkg fetch
blood check
```

The first raises the pin of the project. Blood 0.0.23 refuses a project that pins an older Blood,
before it reads a source file:

```text
blood: ./package.blood pins Blood 0.0.22, which is older than the minimum allowed checkout pin 0.0.23; raise the pin, or set BLOOD_TOOLCHAIN=0.0.22 (or BLOOD_TOOLCHAIN=local) if you trust this checkout
```

The second fetches the packages into the cache of your account, where 0.0.23 keeps them. Without it
the check stops:

```text
error: package.lock: aws (blake3:fd2be1dd…): missing or invalid package provenance receipt for aws; run blood pkg fetch
```

The CRT under `/usr/local` is the one the release pins and stays too. The `.blood/` directory of the
project is not read any more and can be deleted.

## What is missing {#missing}

- **Only the checked-in clients can be named.** The clients of the other services are not
  published. [One command](#any-service) generates any of them into your project, and
  no fork is needed.
- **A release is written against one Blood.** `v2.2.0` is written against Blood 0.0.30, and
  pins it. `v2.1.0` was written against Blood 0.0.29. `v2.0.0` and `v1.8.1` were written against Blood 0.0.28. `v1.8.0` was written against Blood 0.0.27. `v1.7.1` and `v1.7.0` were written against Blood 0.0.26. `v1.6.0`, `v1.5.0`, `v1.4.0`, `v1.3.0` and `v1.2.0` were written against Blood 0.0.25. `v1.1.0` was written against Blood 0.0.23, as `v1.0.0`, `v0.7.0`, `v0.6.0`, `v0.5.0` and `v0.4.0` were. `v0.3.0` and `v0.2.0` were written against Blood
  0.0.22. Blood 0.0.23 takes both as they are in a project of your own: with `v0.3.0` a program was
  checked, built and run there, and with `v0.2.0` it was checked. A clone of either tag pins 0.0.22,
  and Blood 0.0.23 refuses a pin older than itself until `BLOOD_TOOLCHAIN=0.0.22` names an installed
  0.0.22. `v0.1.0` was written against 0.0.19: neither 0.0.22 nor
  0.0.23 compiles it, and it links on Linux only. Blood 0.0.24 and 0.0.25
  [refuse one function of the runtime](#blood-0-0-25) as every release from `v0.4.0` to `v1.1.0`
  has it; the three releases before those were not tried on them.
- **Not on Windows.** A program that depends on `aws.crt` from Git does not link there: Blood, as of
  0.0.25, refuses a directory outside the package on Windows, and it was not tried again on 0.0.26. So this way of depending on the library is for
  Linux and macOS: see [step 1](#crt-windows) and [Limits](/project/limits#platform).
- **The CRT is a second step.** It is taken from a release, which carries it
  [as an archive](#crt-archive) for Linux on glibc and for macOS 15 on arm64, or built
  [from source](#crt-source) by two scripts. Every other system builds it. An install from an archive was run on
  Linux x86-64, with the pre-release `v0.7.0-rc.1`. None was run on macOS outside CI.

Inside this repository none of this applies: a package next to `examples` is a member of the
workspace, and [Working in a clone](/project/contributing#in-a-package-of-your-own) shows that way.
