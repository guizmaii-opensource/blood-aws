---
title: Getting started
description: Install Blood and baws, install the AWS Common Runtime from a release, create a project, add the client of a service, and make a first call.
---

# Getting started

From nothing to a program of your own that calls AWS, in a project of your own. Nothing on this
page needs a clone of this repository: the tool for it is [`baws`](/reference/baws), the project's
command-line tool, which is written in Blood.

To build the library from source, run its tests or change it, see
[Working in a clone](/project/contributing#clone) instead.

## What you need

- Linux on x86-64 or arm64 with glibc, or macOS 15 or newer on arm64.
- `curl`, and Clang: Blood builds a program with it, and compiles the one C file of the binding on
  your machine. On x86-64 you need Clang 16 or newer. On arm64, Blood 0.0.30 needs Clang 18 or newer, or
  Apple Clang 17 or newer.
- Not Windows, for this page: a program outside a clone of this repository
  [does not link there yet](/project/limits#platform). On Windows a program is built
  [in a clone](/project/contributing#in-a-package-of-your-own).
- Not a Mac with an Intel processor: Blood has no toolchain for that system.

## 1. Install Blood {{ $facts.blood_version }}

Each release of this library is written against one version of Blood. `v{{ $facts.library_version }}`
is written against Blood {{ $facts.blood_version }}:

<div class="language-sh"><pre><code>curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version {{ $facts.blood_version }}
export PATH="$HOME/.blood/bin:$PATH"</code></pre></div>

## 2. Install `baws` {#baws}

There are three ways, and each gives the same program:

```sh
# The bootstrap of the release: needs no Blood and no clone
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.sh | sh -s -- --version v2.2.0

# Or Homebrew, on macOS (arm64) and Linux (x86-64 and arm64)
brew install guizmaii-opensource/tap/baws

# Or from source, in a clone of this repository at the tag
blood build baws.main --release -o baws
```

The bootstrap checks the program against the SHA-256 the release lists and puts it into
`$HOME/.local/bin`; its last line says so when that directory is not on your `PATH`. A release
carries a `baws` for Linux x86-64 and arm64, macOS arm64 and Windows x86-64, and
[Getting it](/reference/baws#install) has the line for PowerShell and what each way checks. There
is no `baws` for a Mac with an Intel processor: Blood has no toolchain for that system.

```sh
baws version
```

::: info Under the promise from 1.3.0
The commands of `baws`, their options and their exit statuses are under
[the compatibility promise](/project/compatibility#baws) from 1.3.0; what it prints is not.
[`scripts/install-crt.sh --prebuilt`](/reference/scripts#install-crt), the script `baws crt install`
stands for, remains and is covered as well:
[In a project of your own](/guide/your-project) shows the same step with it.
:::

## 3. Install the AWS Common Runtime {#crt}

The library binds AWS's C libraries, the AWS Common Runtime (CRT). The CRT has no version of its
own: each release of blood-aws pins one tag of each of its {{ $word($facts.crt.length) }} libraries,
and [Compatibility](/project/compatibility#crt-releases) lists them for every release. Each release
carries them built, as an archive for each system:

```sh
baws crt install --version v2.2.0
```

Write no `sudo` in front. `baws` fetches the archive of your system, checks it as you, and then
asks for `sudo` once, for one fixed command that copies the checked files into
`/usr/local/include/blood-aws-crt` and `/usr/local/lib/blood-aws-crt`, which is where a fetched
package finds them. What it checks, and it installs nothing when a check fails:

- the SHA-256 of the archive is the one in the release's `SHA256SUMS`;
- when GitHub's CLI, `gh`, is installed and logged in, GitHub confirms that the release workflow
  of this repository built the file from that tag. Without `gh` the install goes ahead, and its
  last line starts with `BUILD PROVENANCE: NOT CHECKED`. `--attestation require` stops instead;
- the archive holds only plain files, each as its manifest lists it, for this system and for a
  glibc or a macOS that is not newer than yours.

[`baws crt`](/reference/baws#crt) has every option, the step as root, and `baws crt remove`.
When no archive fits the machine, a Linux with musl say, it ends with status 3, and the CRT is
[built from source](/guide/your-project#crt).

## 4. Create a project {#project}

<div class="language-sh"><pre><code>blood new app
cd app
blood toolchain use {{ $facts.blood_version }}</code></pre></div>

Blood has no registry: a package is a folder of a Git repository, fetched as source at a tag.
Add the runtime, the binding to the CRT, and the client of a service, all at the same release:

<div class="language-sh"><pre><code>blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws     --caps Clock,Env,Random
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws/crt --name aws.crt --caps Clock,Env,Random --allow-ffi
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws/sqs --name aws.sqs --caps Clock,Env,Random</code></pre></div>

Each command writes one `Dep` line into `package.blood`, and `package.lock` pins the commit and a
hash of the files. After a change made to those lines by hand, `blood pkg lock` writes the lock
file again. `--caps` hands a package the [capabilities](/guide/your-project#capabilities)
it declares, and `--allow-ffi` lets the binding compile its C file.
[In a project of your own](/guide/your-project#from-git) explains each part, and
[how to move to a later release](/guide/your-project#moving).

## 5. The client of a service {#client}

{{ $facts.clients.length }} clients are packages of the repository, and Amazon SQS above is one of
them: each is one more `blood pkg add` line, with its folder and its name.

<ClientList />

The client of any other of the {{ $n($t.services) }} services is generated into your project, by
one command. `baws list` finds a service, and `baws add` writes its client:

```sh
baws list kinesis
baws add kinesis
```

```text
app.aws.kinesis: service Kinesis (Kinesis 2013-12-02), protocol awsJson1_1, 57 operations, 180 structures, 22 enums, 18 errors, 0 skipped, 4 paginated, 3 waiters
aws/kinesis: 7 files written
ok: check
The client is `app.aws.kinesis.Kinesis`, and its layer `app.aws.kinesis.Kinesis.Live`.
It is part of your package: nothing changes in `package.blood`. Running this again writes it again.
```

It fetches the model of the service from GitHub at a pinned commit, checks it against the catalog
it carries, and writes the client under `aws/kinesis` of the project, as a namespace of your own
package. Commit those files with your program.
[The client of any service](/guide/your-project#any-service) says what is written and
[how it is called](/guide/your-project#any-service-calling). Asked for a service that is a
package already, `baws add sqs` writes nothing and answers with the `blood pkg add` line.

## 6. A first program {#first}

This is a whole program but for its first line: it lists the SQS queues of a region. Put it into
`main.blood` of the project, under the line `namespace app`, in place of what `blood new` wrote
there.

<<< @/../examples/guide.blood#first{blood}

```sh
blood check
AWS_REGION=eu-west-1 blood run app.main
```

`blood check` needs no account. `blood run` calls Amazon SQS, so it needs credentials of AWS, or
an emulator to call: [step 8](#run) says where the credentials are looked for, and how to point the
program at AWS Emulator.

Reading it from the bottom:

- `main` needs `std.sys.Host`, which is what the operating system gives a program: the clock, random
  numbers, the environment, standard output.
- `aws.Config.from_env()` reads the region from `AWS_REGION`. Without one the program stops with
  `config error NoRegion: set AWS_REGION or AWS_DEFAULT_REGION`.
- `provide { ... }` lists the layers, innermost first: the C runtime, the one service every client
  calls through, and the client. [Wiring a program](/guide/wiring) explains each.
- `run` knows nothing of that. It needs `aws.sqs.Sqs`, and can fail with `aws.Error`.

`blood build app.main -o app` makes one program of it. The same code is compiled with this site,
in <SourceLink path="examples/guide.blood" />.

## 7. When something is off: `baws doctor` {#doctor}

```sh
baws doctor
```

It looks at the project and at the machine: the Blood the project pins, `curl` and `gh`, the CRT
under `/usr/local` and whether it is the one the project's binding is built on, the packages in
`package.lock`, and the clients `baws add` wrote. It changes nothing. A line that starts with
`finding` ends with the command that mends it, and the exit status is 1 when there is one:

```text
finding: the project does not depend on the runtime: it has no `package.lock`: blood pkg add github:guizmaii-opensource/blood-aws@v2.2.0 --path aws --caps Clock,Env,Random
```

With nothing to mend, the last line is `ok: nothing to mend`. [`baws doctor`](/reference/baws#doctor)
lists everything it looks at.

## 8. Run it {#run}

**Against a real account.** Set a region, and have credentials where the CRT's default chain looks:
the `AWS_*` environment variables, a profile in `~/.aws`, a web identity token, or a container or
instance role.

```sh
AWS_REGION=eu-west-1 blood run app.main
```

The program only reads: it lists queues. [Credentials](/guide/credentials) has the details. The
chain reads [IAM Identity Center (SSO) and `aws login` profiles](/guide/credentials#sso).

::: tip What has run against AWS
A program like this one has: `examples.list.main`, which lists the queues of Amazon SQS and the
tables of DynamoDB, is one of the examples the [proof on AWS itself](/project/aws-proof#ran)
runs in a real account, in a part that passed. Through 1.6.0 the project had no AWS credentials,
and what no part of that proof calls has still met an emulator alone. See
[What is tested](/project/testing#not-verified).
:::

**Against AWS Emulator.** [AWS Emulator](https://github.com/aws/aws-emulator) is AWS's own local
emulator, and what this project's examples run against on every push: it is reached the way AWS
is, over TLS, and it verifies the signature of every request. Install and start it the way its
guide says, and point the program at it with the variables the library and the CRT read:
`AWS_ENDPOINT_URL` for its address, `AWS_CA_BUNDLE` for its certificate, and credentials it
accepts. [Environment variables](/reference/environment) lists them, and
[`scripts/integration.sh`](/reference/scripts#integration) is how this repository does it for
its own examples.

## Where to go next

- [In a project of your own](/guide/your-project): how Blood packages travel, every way to get the
  CRT and a client, and moving to another release.
- [Blood in ten minutes](/guide/blood-concepts), then [Wiring a program](/guide/wiring) and
  [Calling services](/guide/calling-services).
- [The example programs](/guide/examples): {{ $facts.examples.length }} programs that run end to
  end in CI.
- To build from source, run the test suite or work on the library:
  [Working in a clone](/project/contributing#clone).
