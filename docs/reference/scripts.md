---
title: Scripts
description: The scripts of the repository - building the CRT, fetching models, generating clients, checking the shim, running the examples against AWS Emulator, fuzzing the readers, and the three checks behind the compatibility promise.
---

# Scripts

Everything a contributor or CI runs is a POSIX shell script in <SourceLink path="scripts" />, but for
one Python program, `fuzz-diff.py`, and one Python module that two of the scripts share,
[`blood_decls.py`](#blood-decls). Each one says what it does and what it needs in the comment at
its top. Run them from the root of the repository.

| Script | What it does |
|---|---|
| [`build-crt.sh`](#build-crt) | Builds the AWS Common Runtime into `aws/crt/vendor` |
| [`install-crt.sh`](#install-crt) | Copies that build to where a program outside the workspace finds it. Since 0.7.0 it also installs the archive of a release |
| [`package-crt.sh`](#package-crt) | Packs a built CRT into the archive a release carries. New in 0.7.0 |
| [`check-prebuilt.sh`](#check-prebuilt) | Checks such an archive and the installer that takes it. New in 0.7.0 |
| [`check-consumer.sh`](#check-consumer) | Makes such a program, and fetches, checks, builds and runs it |
| [`check-real-aws.sh`](#check-real-aws) | Sends one request to the real Amazon SQS, without an account |
| [`fetch-models.sh`](#fetch-models) | Fetches AWS's Smithy models at the pinned commit |
| [`generate.sh`](#generate) | Generates the checked-in clients, or every client |
| [`check-clients.sh`](#check-clients) | Type-checks a workspace of generated clients, whole or in shards |
| [`check-shim.sh`](#check-shim) | Runs the C shim's own checks, plain and under sanitizers |
| [`install-aws-emulator.sh`](#install-aws-emulator) | Installs AWS Emulator from AWS's Debian package |
| [`integration.sh`](#integration) | Runs the examples end to end against AWS Emulator |
| [`add-client.sh`](#add-client) | Generates the client of one service into a project of your own, without a clone. New in 0.7.0 |
| [`check-add-client.sh`](#check-add-client) | Makes such a project, generates a client into it, and checks, builds and runs it. New in 0.7.0 |
| [`index-models.sh`](#index-models) | Writes the catalog of the services the generator's `add` reads. New in 0.7.0 |
| [`fuzz.sh`](#fuzz) | Runs one fuzz target, or all of them, for as long as asked, and says how to get a failure again |
| [`fuzz-diff.py`](#fuzz-diff) | Holds the CBOR, JSON and event-stream readers against decoders written apart from the library |
| [`check-surface.sh`](#check-surface) | Compares the public declarations the compatibility promise covers with `api/surface.txt`, and says which kind of release a difference needs |
| [`check-models-update.sh`](#check-models-update) | Says whether a models update only adds to the generated clients, or changes or removes |
| [`check-generator-compat.sh`](#check-generator-compat) | Builds clients written by the generators of earlier releases, and by the one of the commit under test, against this runtime |
| [`blood_decls.py`](#blood-decls) | The reader of Blood declarations that `check-surface.sh`, `check-models-update.sh` and `check-generator-compat.sh` share |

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

*New in 0.7.0:*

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

*New in 0.7.0.* Everything from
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
sh install-crt.sh --prebuilt --version v0.7.0
sh -s -- --prebuilt --version v0.7.0 < install-crt.sh
```

| Option | What it does |
|---|---|
| `--version TAG` | The tag of the release, `v0.7.0` or `v0.7.0-rc.1`. Required, and not guessed |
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
   `--source-digest` when one was given. When GitHub has no such proof the script stops.
3. **The shape of the archive.** At most 64 MiB, at most 200 MiB unpacked, at most 2,000 entries.
   Only plain files, under the archive's own directory, with names of letters, digits, `.`, `_`,
   `+`, `-` and `/`. No link, no device, no name through `..`, no name twice.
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
write there can replace what every build on the machine links, whoever owns the files. Beside the libraries, `/usr/local/lib/blood-aws-crt` now also
holds `licenses/`, the licence and notice files of each library, and, after an install from an
archive, `MANIFEST.txt`. A copy of a build of this machine carries `licenses/` too, and no manifest.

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
scripts/install-crt.sh --prebuilt --version v0.7.0 --vendor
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
the libraries are put. Blood 0.0.23 resolves `/usr/local/include/blood-aws-crt` to the drive, no
longer counts it among the system directories a package may name, and stops with
`include directory C:/usr/local/include/blood-aws-crt resolves outside package root`.

## `package-crt.sh` {#package-crt}

*New in 0.7.0.*

```sh
scripts/package-crt.sh v0.7.0 OUT            # pack aws/crt/vendor (or $CRT_PREFIX) as it is
scripts/package-crt.sh --build v0.7.0 OUT    # build the way a release does, then pack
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

*New in 0.7.0.*

```sh
scripts/package-crt.sh v0.7.0 OUT
scripts/check-prebuilt.sh OUT v0.7.0                # the installer, into scratch directories
scripts/check-prebuilt.sh --install OUT v0.7.0      # and the archive under /usr/local, for real
scripts/check-prebuilt.sh --install OUT v0.7.0 github:OWNER/NAME COMMIT
```

Checks the archive that `package-crt.sh` made for this machine, and the installer that takes it.
Without `--install` nothing outside a temporary directory is touched: every install goes into a
directory of its own, or with `--vendor` into a scratch copy of what the installer reads of the
checkout.

- **What the installer has to refuse**, and that it then leaves nothing: an archive or sums that
  were changed, another sum given with `--sha256`, a file outside the archive's directory, an
  absolute name, a name through `..`, a symbolic link, a hard link, a pipe, too many bytes or too
  many files, a manifest that does not list a file or lists another sum, another version, a newer
  system than this one, a directory without an archive, a version that is none.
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

## `check-real-aws.sh` {#check-real-aws}

```sh
scripts/check-real-aws.sh           # builds examples.list.main, then runs it
scripts/check-real-aws.sh BINARY    # runs one that is already built
```

Sends one `ListQueues` to the real Amazon SQS in `us-east-1`, signed with the example credentials of
AWS's documentation, and expects AWS's own refusal: `UnrecognizedClientException`, with status 403.
That is as far as a machine without an AWS account gets, and it is a real exchange all the same: the
name is resolved, TLS is negotiated and the certificate verified against the trust store of the
machine, the request is in a form the service reads, and its error is decoded. No other check sends
a request of the library off the machine, or verifies a certificate against the system's trust
store: the examples talk to AWS Emulator, which brings a certificate authority of its own.

It depends on the network, so it tries three times before it fails. A proxy and a CA bundle are taken
from the environment, `HTTPS_PROXY` and `AWS_CA_BUNDLE`, as by any program of this library; the
switches for FIPS and dual-stack endpoints are not, so that the host named above is the one that
answers. CI runs it on every platform.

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
scripts/generate.sh --all [--no-check] MODELS_DIR OUT_DIR
```

The first form regenerates the service packages checked into the workspace, then type-checks it. To add
a service, add a `generate` line to the list near the end of the script: see
[Generating a service](/guide/generating). Since 0.7.0
`blood run aws.codegen.main -- add SERVICE` [does it in one command](/guide/generating#add), and the
line is for a client that is to be checked in.

The second form generates every service the generator supports into a scratch workspace at `OUT_DIR`,
next to a copy of the runtime, and type-checks the lot. With `--no-check` the workspace is only
written, and `check-clients.sh` type-checks it later. `OUT_DIR/report.tsv` says what became of each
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

## `check-clients.sh` {#check-clients}

```sh
scripts/check-clients.sh OUT_DIR          # every package
scripts/check-clients.sh OUT_DIR 2/8      # the second of eight shards
```

Type-checks a workspace written by `generate.sh --all`. Shard K/N is every Nth package in name order,
starting at the Kth, type-checked together with the runtime, by the Blood the workspace was generated
with. CI checks the shards in parallel jobs. A workspace or a shard without a package is an error,
because nothing would have been checked.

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

*New in 0.7.0.*

```sh
sh add-client.sh SERVICE [OPTIONS]
sh add-client.sh list [TEXT]
```

Generates the client of one service into a project that already depends on the runtime from Git. It
is the one script meant to be run outside this repository, from a copy of the file alone:
[In a project of your own](/guide/your-project#any-service) says how.

It looks for `package.lock` in the project, which is `--project DIR` or the current directory, and in
the directories above it. There it reads the address and the commit of the package `aws`. In a
scratch directory it makes a project with `blood new`, gives it the Blood the project pins, adds
`aws` and `aws.codegen` at that commit with `blood pkg add --rev`, writes a `main` that calls
`aws.codegen.run`, and builds it. Then it runs the program: with `list` as it is, and with `add`
before the arguments otherwise. `list` is built the same way, and so needs the `package.lock` too.
[Generating a service](/guide/generating#options) has the options and the exit statuses, which are
the generator's.

What the lock file says goes to commands, so the script checks it before it builds anything. The
address has to be an `https://`, `ssh://`, `git@host:path` or `file:///` address, as Blood writes
them, and the commit forty hexadecimal digits in lower case.

What the build prints is shown only when it fails: Blood's own output, then one line of the script,
which exits with status 1. It exits with status 2 when there is no `blood`, no project, no
`package.lock`, no `aws` with an address and a commit in it, or an address or a commit that fails
the check above. It also does so when there is no `curl` and the model would be downloaded: `list`,
`--model` and `--models` download nothing. `help`, `-h` and `--help` print its usage and exit with
status 0.

The whole script is one function, called on its last line: a copy that was cut short on its way, as
`curl ... | sh` can cut one, runs nothing. The scratch directory is removed at the end. Blood keeps
what it fetched in its package cache.

## `check-add-client.sh` {#check-add-client}

*New in 0.7.0.*

```sh
scripts/check-add-client.sh MODELS_DIR    # the models from a checkout
scripts/check-add-client.sh               # the models from GitHub
```

Checks that the client of a service that is not checked in can be generated into a project outside
this workspace, and that the project then builds and runs. As in `check-consumer.sh`, the repository
the project depends on is a copy of the checkout, committed and tagged in a scratch directory. The
project adds the runtime and the binding from there. Then:

- `add-client.sh kinesis` generates Amazon Kinesis into it, and the script checks the seven files,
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
- the refusals come through `add-client.sh` with the generator's statuses, 2, 5 and 4. The script's
  own are checked too, both with status 2: no `package.lock`, and a lock file whose address would be
  read as an option;
- a program that calls the client is checked, built and run with made-up credentials against a local
  port nothing listens on. It has to end with a `ConnectionError`: no request is sent;
- `blood run aws.codegen.main -- add kms` in the copy of the checkout writes the package `aws.kms`.

It also compares the commit of the catalog with `COMMIT` of `fetch-models.sh`, and the checked-in
services of the catalog with the list of `generate.sh`.

With `MODELS_DIR`, a whole checkout from `fetch-models.sh`, nothing is fetched from GitHub: the
models are served from the checkout through a `file://` address, which goes through the same download
and the same SHA-256 check. `codegen/index.blood` is compared with what the checkout gives. Three
more refusals are checked, each with status 1: a download with one byte changed, the model of another
service, and a file that is not JSON. A hostile model is refused with status 3: a copy of the
Kinesis model in which the name of a shape holds a carriage return and a function. A model read with
`--models` or `--model` has to be said to be unchecked, and the one fetched at the pinned commit
must not be. A directory outside the project has to be written and said not to be checked. Without
`MODELS_DIR` the model comes from `raw.githubusercontent.com` at the pinned commit, and all of these
are left out.

It needs the CRT that `install-crt.sh` installs. With `MODELS_DIR` it took 48 seconds on a Linux
machine with 4 CPUs.

## `index-models.sh` {#index-models}

*New in 0.7.0.*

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
scripts/check-surface.sh --self-test  # checks the script itself on a small tree
```

Checks that the public declarations [the compatibility promise covers](/project/compatibility#covered)
are those written down in <SourceLink path="api/surface.txt" />, and that none of them names a type
that is not covered. CI runs it on every push, and its `--self-test` too.

The surface is every `pub` declaration of the hand-written packages, `aws`, `aws.crt` and
`aws.s3transfer`, one fact a line, sorted. Left out is what is support:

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

`--self-test` writes a small tree with every form of declaration, compares what the script reads
of it with what it has to read, and then changes the tree one way after another, 89 cases in all,
to see that each change is put in its class and each uncovered type is named.

The exit status is 0, 1 when it fails, and 2 when a source cannot be read by the script. The
generated packages are not in the file. What a models update does to them is what the next script
says. It needs `python3`, reads the sources with [`blood_decls.py`](#blood-decls) without building
them, and its output does not depend on the locale.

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
of this repository. Both have to be written by the same generator.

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

`--self-test` makes pairs of small packages that differ in one way each, 25 comparisons, and
checks that each is put in its class. CI runs it on every push. CI also runs the comparison
itself, through [`check-generator-compat.sh`](#check-generator-compat): for each release listed in
`api/generator-compat.txt`, the clients checked in at that release against those of the commit
under test. When the pinned models move it is run by hand on every client, before the release is
cut. It needs `python3`, and builds nothing.

## `check-generator-compat.sh` {#check-generator-compat}

```sh
scripts/check-generator-compat.sh                  # every tag in api/generator-compat.txt
scripts/check-generator-compat.sh REF...           # these tags, commits or trees instead
scripts/check-generator-compat.sh --coverage OUT   # whether its services still reach every name
```

Checks that the runtime of the checkout still compiles what the generators of earlier releases
wrote, and that the checked-in clients still are what those releases promised. `add-client.sh`
writes generated code into a project, and that code stays as it was written when the project
moves to a newer release:
[A client in your project](/project/compatibility#generated-yours).

For each `REF` it:

1. takes the sources of the `REF`, with `git archive`. A tag that is not here is fetched;
2. builds the generator of the `REF`, from those sources, with the Blood the `REF` pins;
3. fetches the models of 26 services at the commit the `REF` pins, and generates their clients.
   `MODELS_DIR` names a `models` directory to generate from in place of the fetch;
4. type-checks those clients together with the runtime of the checkout;
5. compares the clients checked in at the `REF` with those of the checkout, with
   `check-models-update.sh`. A difference that changes or removes fails when the checkout has the
   minor version of the `REF`, read from `aws.VERSION`. When the minor differs it is printed, for
   the release notes.

The 26 services are chosen so that their clients together use every name generated code uses of
the runtime: the functions and types of `aws.internal`, the traits, the support namespaces, and
every key of an `@aws....(...)` attribute, with its value where the value picks a path of the
runtime. The first ten are the clients people use most, one for each protocol and kind of code,
and each of the others brings a name the first ten do not use. `--coverage OUT` checks the choice:
it reads a workspace written by `generate.sh --all`, collects those names over every service, 187
of them over the 459 models of today, 68 in `aws.internal`, and fails when the 26 clients reach
one of them by none, naming it and a service that uses it. CI runs it in the job that generates
every client.

<SourceLink path="api/generator-compat.txt" /> lists the tags, one a line, under the rule itself:
what generated code uses of the runtime only grows within a major version. It holds no tag today:
the list starts with the tag of 1.0.0, which is added in the change that follows that release. A
list without a tag passes, and the script says that nothing was checked. So CI runs it twice on
every push: for the list, and for the commit under test, which makes steps 1 to 5 run before
there is a release to list.

When step 4 fails, a change to the runtime broke generated code that users have. The fix is to
bring back what that code calls, where an old function can stay beside the new one, or to keep the
change for the next major version.

## `blood_decls.py` {#blood-decls}

No script to run: the Python module that `check-surface.sh` and `check-models-update.sh` read the
public declarations of Blood sources with, one fact a line, so that the two compare the same
things. `check-generator-compat.sh --coverage` uses its reader of comments and strings. It reads
the sources and builds nothing: it knows declarations on one line and on several, attributes,
doc comments, strings with `${...}` in them and raw strings. A source it cannot read stops the
script that asked, with status 2, and never gives half a list. The self-tests of the two scripts
are its tests.

## Fuzzing weekly {#fuzz-weekly}

<SourceLink path=".github/workflows/fuzz.yml" /> is no script, and is here because it runs one:
`fuzz.sh`, for every target, each Sunday at 03:17 UTC and by hand from the Actions page, with a
length and a seed where they are given. Four jobs share the targets, five minutes for each target
unless another length is given, and each job draws a seed and prints it first. The lines of a
failure are kept as the artifact `fuzz-failure-N`. [What is tested](/project/testing#fuzzing) has
the rest.

## The website's scripts

The scripts that build this site are in <SourceLink path="docs/scripts" /> and run on Node:
[This website](/project/website).
