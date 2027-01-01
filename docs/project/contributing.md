---
title: Contributing and CI
description: How to work on blood-aws - the checks to run, where each kind of change goes, and what CI does on every push.
---

# Contributing and CI

## Working in a clone {#clone}

[Getting started](/guide/getting-started) is for a program that uses the library, and needs no
clone. This section is for building the library from source, running its tests and its examples,
and changing it. After it, everything is a command from the root of the repository.

You need Linux on x86-64 or arm64, or macOS on arm64: CI runs on all three. On Windows, CI takes
these steps in Git Bash, with Blood's installer for Windows, and
[Limits](/project/limits#platform) says what is different there. You also need `git`, `cmake`,
`ninja` or `make`, and Clang 16 or newer. On Linux and macOS on arm64, Blood 0.0.30 needs Clang 18 or
newer, or Apple Clang 17 or newer.

### 1. Blood and the repository {#clone-repository}

The repository pins the version of Blood it was written against, in `workspace.blood`. Install that
one:

<div class="language-sh"><pre><code>curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version {{ $facts.blood_version }}
export PATH="$HOME/.blood/bin:$PATH"</code></pre></div>

Then the repository:

<div class="language-sh"><pre><code>git clone {{ $facts.repository }}.git
cd {{ $facts.repository.split('/').pop() }}</code></pre></div>

### 2. Build the AWS Common Runtime {#clone-crt}

The library binds AWS's C libraries, which are built from source, once:

```sh
scripts/build-crt.sh
```

It fetches {{ $facts.crt.length }} libraries at pinned tags, builds them as static libraries and
installs them into `aws/crt/vendor`, which is not checked in. That takes
{{ $facts.measured.timings.build_crt }}. [Scripts](/reference/scripts#build-crt) lists the versions
and the options.

A clone at the tag of a release can take the same libraries from the release's archive in place of
this build, with no CMake and no C build. On Windows it is run in Git Bash:

```sh
scripts/install-crt.sh --prebuilt --version v2.2.0 --vendor
```

It checks the archive and unpacks it into `aws/crt/vendor`;
[`baws crt install --version v2.2.0 --vendor`](/reference/baws#crt) does the same. The archive has
to be of the libraries the checkout pins, so a clone of the `main` branch that has moved its pins
builds from source. [In a project of your own](/guide/your-project#crt-archive) says what is
checked and for which systems there is an archive.

### 3. Run the tests {#clone-tests}

```sh
blood test
```

That runs {{ $n($facts.tests.total) }} tests, none of which touches the network.
[What is tested](/project/testing) says what they cover.

### 4. Run the examples against AWS Emulator {#clone-examples}

[AWS Emulator](https://github.com/aws/aws-emulator) is AWS's own local emulator. The examples reach it
the way they reach AWS: over TLS, with keys it makes for the run, and it verifies the signature of
every request.

```sh
scripts/install-aws-emulator.sh    # once, on Debian or Ubuntu; checks the package's signature
scripts/integration.sh
```

`scripts/integration.sh` starts the emulator, runs the {{ $facts.examples.length }}
[example programs](/guide/examples) against it and stops it, and then generates the client of
Amazon Kinesis and calls it, for which it fetches one model from GitHub. It needs the
`aws-emulator` command, `curl`, the AWS CLI and `python3`: three examples need a role, a function
or credentials that the script makes with them. The install script also needs `gpg`. On another
system, install AWS Emulator the way its guide says. To run only some examples, name them:

```sh
scripts/integration.sh sqs s3
```

An example runs against a real account as well, with a region and credentials where the CRT's
[default chain](/guide/credentials) looks. This one only reads, and
[The example programs](/guide/examples) says what each of the others creates:

```sh
AWS_REGION=eu-west-1 blood run examples.list.main
```

None of these holds credentials of AWS. What does is [the proof on AWS itself](/project/aws-proof),
which no push starts: [What is tested](/project/testing#not-verified).

### A package of your own in the workspace {#in-a-package-of-your-own}

The quickest way to try a program of your own against a change to the library is as one more
package of this workspace. On Windows it is the only way for now: a program outside a clone
[does not link there](/guide/your-project#crt-windows).

1. Make a directory next to `examples`, say `myapp`, with a `package.blood` like the one of the
   examples. Name the package `myapp`, and keep the dependencies you use: `aws`, `aws.crt` with
   `allow_ffi: true`, and one package for each service. Each line hands on the
   [capabilities](/guide/your-project#capabilities) the packages declare.

   <<< @/.vitepress/excerpts/examples-package.blood

2. Add `"myapp"` to the `members` of `workspace.blood`.
3. Put your code in a file of that directory, in the namespace `myapp`, and run its `main` with
   `blood run myapp.main`. The program of
   [Getting started](/guide/getting-started#first) is in the examples as
   `examples.guide.first.main`.

### The telemetry workspace {#telemetry-workspace}

*New in 1.4.0.* `telemetry/` is a second workspace: `aws.otel` (`telemetry/otel`), `aws.metrics`
(`telemetry/metrics`), from 1.6.0 `aws.otlp` (`telemetry/otlp`), and [the program of the
guide](/guide/telemetry#example) (`telemetry/example`). They depend on packages of Blood's own repository, `otel`, `metrics` and
`http`, which Blood fetches and which need grants and a `package.lock`. The workspace at the root
depends on nothing that is fetched, and has to stay so: `blood check`, `blood test` and
`blood build baws.main` work straight from a clone, without `blood pkg fetch`, which is how `baws`
is built from source and how `baws add` builds the generator of another release. So nothing that
needs one of Blood's packages is a member of the root workspace, and `blood check` at the root
does not look at `telemetry/`.

The packages of `telemetry/` depend on the runtime, and Blood {{ $facts.blood_version }} takes a
package of the same repository only from inside the workspace: a `Dep` with `source: .Path` that
leaves the directory of `workspace.blood` is refused, and so are a member `../aws` and a symbolic
link to it. So `telemetry/workspace.blood` names `aws`, `aws/crt` and the clients the program
calls as members of its own, and `scripts/telemetry.sh` puts them there: `telemetry/aws` is a
copy of the files of `aws/`, made anew at every run and ignored by git. Run `blood` there
through the script, which copies first:

```sh
scripts/telemetry.sh pkg fetch     # once for a cache: Blood's otel, metrics and http, from GitHub
scripts/telemetry.sh check
scripts/telemetry.sh lint
scripts/telemetry.sh test otel metrics otlp example
scripts/check-telemetry.sh         # all four, then the program against two local stand-ins and the Collector
```

`cd telemetry && blood check` works too, on the copy of the runtime as the script last left it:
after a change under `aws/`, run the script again, and never edit `telemetry/aws`. Without the
copy, Blood says there that the member `aws` is missing. `telemetry/package.lock` pins Blood's
packages at the tag of the Blood that both `workspace.blood` files pin, which have to name the
same one: after moving to another Blood, `scripts/telemetry.sh pkg update` writes the lock anew.

## The checks

Run these before you push. CI runs the same ones.

```sh
blood check     # type-checks the whole workspace: this is the gate
blood test      # every test of every package
blood lint      # must print: ok: 0 lint findings
```

`blood test` type-checks only what its tests reach, so `blood check` is not optional.

Depending on what you touched:

| You changed | Also run |
|---|---|
| The telemetry of the runtime (`aws/telemetry.blood`, the retry layers), or anything under `telemetry/` | `scripts/check-telemetry.sh`: [the telemetry workspace](#telemetry-workspace) |
| A public declaration of `aws`, `aws.crt`, `aws.s3transfer`, `aws.lambda_runtime`, `aws.otel`, `aws.metrics` or `aws.otlp` | `scripts/check-surface.sh`. It fails when the declarations differ from `api/surface.txt`: read [Compatibility](/project/compatibility#rules) before you run it with `--update` |
| Something that reads bytes a service sends | `scripts/fuzz.sh TARGET 90s`, for the targets that reach it |
| The C shim, `aws/crt/shim.c` | `scripts/check-shim.sh` |
| The generator, `codegen/` | `scripts/generate.sh MODELS_DIR`, and commit what it writes |
| The runtime's protocols | `scripts/generate.sh --all MODELS_DIR OUT_DIR`, which type-checks every client |
| An example, or anything they exercise | `scripts/integration.sh` |
| A `package.blood`, or the C flags of `aws.crt` | `scripts/check-consumer.sh`, and for one under `telemetry/` also `scripts/check-consumer-telemetry.sh` |
| The Lambda runtime, `aws/lambda_runtime/`, its two examples, or `baws lambda` | `scripts/check-lambda.sh`, which needs `musl-dev`, `curl` and `unzip`, and fetches AWS's emulator |
| The generator's `add` or `list`, the catalog, or `COMMIT` of `scripts/fetch-models.sh` | `scripts/check-add-client.sh MODELS_DIR` |
| The release workflow, a workflow it calls, or a script they run | [A dry run](#rehearsal) of the release workflow on your branch, once it is pushed |
| `scripts/watch-models.sh`, or the workflow that runs it | `scripts/watch-models.sh --self-test` |
| `scripts/watch-blood.sh`, `scripts/watch-crt.sh`, `scripts/watch-tools.sh`, `scripts/watch-lib.sh`, `scripts/watch-pr-lib.sh`, or a workflow that runs one | `--self-test` of each of the three, then each with no argument, which asks GitHub and writes nothing |
| `scripts/proof-issue.sh`, `scripts/dependabot-merge.sh`, `scripts/watch-links.sh`, `docs/scripts/links.mjs`, or a workflow that runs one | `--self-test` of the script, which needs no network and no account |
| [The repository's tools](/reference/scripts#tools), `tools/` | `blood test tools`, then the scripts that run them: `scripts/check-surface.sh`, `scripts/check-models-update.sh --self-test` and `scripts/crt-pins.sh --check` |
| A pin of `scripts/build-crt.sh`, a patch under `aws/crt/patches`, or the script itself | `scripts/crt-pins.sh`, then `node docs/scripts/crt-history.mjs --write`: the first writes what `baws doctor` knows, the second [which CRT each release has](/project/compatibility#crt-releases). `scripts/crt-pins.sh --check` and the build of this site fail until both are checked in |
| This website, `docs/` | `cd docs && npm ci && npm run build` |

[Scripts](/reference/scripts) describes each of them.

## Where a change goes

**A new service.** Add a `generate` line to `scripts/generate.sh`, run it, and commit the new package:
[Generating a service](/guide/generating). Do not edit a generated file. To change what is generated,
change the generator and regenerate.

**The runtime** (`aws/`). Protocol logic lives here, in one place, and is tested here against a scripted
transport. A change to how something travels needs a test that asserts the bytes.

**The public API.** From 1.0.0 on a declaration that is covered is not removed, renamed or changed
within a major version: [Compatibility](/project/compatibility#rules) lists what a patch and a
minor may do. A new public item is covered unless its doc comment starts with `Support.`, so
decide which it is when you add it. A code of `aws.error` says `Stable.` or `Diagnostic.` in its
doc comment. `scripts/check-surface.sh --update` writes `api/surface.txt`, and the diff of that
file is what a reviewer reads. A new reader of bytes from the network gets a fuzz target in
<SourceLink path="aws/fuzz_tests.blood" />.

**The generator** (`codegen/`). The same model must always give the same bytes. CI regenerates the
checked-in packages and fails when the result differs from what is committed. Two more things
hold within a major version: the rules that name generated code do not change
(<SourceLink path="codegen/names_vectors_tests.blood" /> holds them to names of today's models),
and the runtime keeps compiling what an earlier generator of the major wrote, so what generated
code calls in `aws.internal` stays.

**The C shim.** Keep it small: plain calls that take slices and return numbers or handles, no CRT type
across the boundary, and no wait for the network inside a call that Blood makes on a path it uses for
every request. `aws/crt/shim_check.c` drives it from C under sanitizers; a new path through the shim
needs a case there. A change to the CRT's own sources is a patch in `aws/crt/patches`, with its reason
in its head and a case in `aws/crt/crt_check.c` that fails without it. See
[The C shim](/reference/shim).

**The guide's snippets.** Almost every Blood snippet on this site is a region of
<SourceLink path="examples/guide.blood" /> or <SourceLink path="examples/guide_tests.blood" />, or an
excerpt of the sources. To change a snippet, change the code. A few short fragments are typed into
a page, and those are not compiled: prefer a region. See
[This website](/project/website#snippets).

## Conventions

- Blood's version is pinned in `workspace.blood`. CI installs the version it names, and so should you.
- AWS's models are pinned by commit in `scripts/fetch-models.sh`, and the CRT's libraries by tag in
  `scripts/build-crt.sh`. A workflow looks every day whether the models have moved, and
  [keeps one pull request that takes them](#models-move).
- `blood lint` stays at zero findings.
- Generated packages are checked in, so that a program builds without the models or the generator.
- The numbers in the documentation are computed from the sources or read from
  `docs/data/coverage.json` and `docs/data/conformance.json`. The few that no program settles are in
  `docs/data/facts.json`, each with where it was measured; the research write-up carries its own.
- The picture a link to the website is shown with, `docs/public/social.png`, shows three of those
  numbers. `node docs/scripts/card.mjs` draws it, and the site does not build with a picture that
  was drawn from other numbers.

## CI {#ci}

<SourceLink path=".github/workflows/ci.yml" /> runs on every push, and on pull requests from forks. Its
jobs run side by side, except those that wait for what another job makes: the generated clients are
type-checked in parallel shards once they are generated, and one final job, the one to require, waits for all.

| Job | What it does |
|---|---|
| Check, test, lint | `blood check`, `blood test`, which runs the fuzz targets from a fixed seed, `scripts/check-surface.sh` and its `--self-test`, and the `--self-test` of `scripts/check-models-update.sh` (all new in 1.0.0) and of `scripts/watch-models.sh` (new in 1.3.0), on a branch that moves the pin of the models [the verdict on the update](#models-move) (new in 1.7.0), `blood lint`, the {{ $facts.examples.length }} examples built against the CRT, `scripts/check-real-aws.sh`, which sends one request to the real Amazon SQS, and `scripts/check-consumer.sh`, twice: a program outside the workspace that depends on the packages from a repository made out of the checkout, then from the pushed commit as GitHub serves it. For a pushed tag, a third time, by the tag's name. Also `scripts/check-add-client.sh`, with the models fetched by `scripts/fetch-models.sh`: the client of a service that is not checked in, generated into such a program. Since 1.1.0 also `baws`: built and run where there is nothing, `scripts/check-add-client.sh --baws`, `scripts/check-install-baws.sh`, `scripts/check-baws-runs.sh --tag` with the tag this commit would get, and `scripts/check-brew-formula.sh` |
| macOS (arm64), Linux (arm64), Windows (x86-64) | On the other platforms Blood publishes a toolchain for: `blood check`, `blood test`, the examples built, `scripts/check-real-aws.sh` and `scripts/check-consumer.sh`. The lint, `scripts/check-surface.sh`, the `--self-test` steps and `scripts/check-brew-formula.sh` run in the job above alone. Windows runs without `scripts/check-consumer.sh`: a fetched package [finds no CRT there](/project/limits#platform). The jobs of the other rows run on Linux x86-64, unless the row names another system. macOS and Linux also run `scripts/check-add-client.sh`, with the model fetched from GitHub, and Windows runs `blood run aws.codegen.main -- add kms` in the checkout. Since 1.1.0 each builds `baws` and runs it where there is nothing; Windows runs `scripts/check-install-baws-ps1.sh`, the check of the bootstrap for PowerShell, and macOS names `baws` as a release does and runs the named file |
| CRT archives / Build and pack | For Linux x86-64, Linux arm64 and Windows x86-64: `scripts/package-crt.sh --build`, the CRT built the way a release builds it and packed. The job runs nothing else, hands the archive over as an artifact and gives its SHA-256. The Linux archives are built on Ubuntu 22.04, the oldest system GitHub runs. The archive for macOS is built and checked by steps of the macOS job above |
| CRT archives / Install and link | On another machine, the artifact is compared with that SHA-256. Then `scripts/check-prebuilt.sh --install`: the installer refuses what it must, installs the archive under `/usr/local`, and `scripts/check-consumer.sh` links a program outside the workspace against it. Then `scripts/install-crt.sh --prebuilt --vendor` unpacks the archive into the clone, an example is built on it and `scripts/check-real-aws.sh` runs it. On Windows `check-prebuilt.sh` runs without `--install`, and the `--vendor` steps are the whole use of the archive. |
| CRT archives / Build baws (new in 1.1.0) | For Linux x86-64, Linux arm64 and Windows x86-64: `baws` built as a release carries it, on Linux against musl and twice, the two builds being the same bytes; named by `scripts/package-baws.sh`, handed over as an artifact, and its SHA-256 given. The macOS job above does the same in its own steps |
| CRT archives / baws runs where nothing was built (new in 1.1.0) | On another machine, without Blood: the artifact is compared with that SHA-256 and `scripts/check-baws-runs.sh` runs it in an empty directory with a bare environment |
| Clients written by an earlier generator still build (new in 1.0.0) | `scripts/check-generator-compat.sh`, twice. For each release that `api/generator-compat.txt` lists, it builds that release's generator, generates 27 clients with it, type-checks them against the runtime of the checkout, and compares the clients checked in at that release with today's. The list holds every earlier minor of the current major, so that run checks the generator of `v2.0.0` today. The second run does the same for the commit under test, so that a generator is checked before its release is listed |
| C shim under sanitizers | `scripts/check-shim.sh` |
| Examples against AWS Emulator | `scripts/install-aws-emulator.sh`, then `scripts/integration.sh` |
| Telemetry workspace (new in 1.4.0) | `scripts/check-telemetry.sh`: [the second workspace](#telemetry-workspace), `telemetry/`, is fetched, checked, linted and tested, and its program is built and run against a stand-in for Amazon SQS and one for an OpenTelemetry collector, and from 1.5.0 against the OpenTelemetry Collector, a pinned `otelcol` fetched from github.com. Then `scripts/check-consumer-telemetry.sh`, as `scripts/check-consumer.sh` is run: a program outside the repository gets `aws.otel` and `aws.metrics` with one `baws add otel metrics`, from a repository made out of the checkout, from the pushed commit, and for a pushed tag by its name |
| A function under AWS's Lambda emulator (new in 1.3.0), on x86-64 and, from 1.5.0, on arm64 | `scripts/check-lambda.sh --arm64`: a function written with `aws.lambda_runtime` is packaged by `baws` for x86-64 and for arm64, and started by `aws-lambda-rie`, the emulator of the Lambda Runtime API that AWS publishes: on the x86-64 runner both, the second under QEMU, and on the arm64 runner the one for arm64. From 1.5.0 an extension written with it is packaged and started beside the function, for the processor of each runner (`LAMBDA_CHECK_EXTENSION=require`; without it the script never tries `sudo`, which [`check-lambda-ways.sh`](/reference/scripts#check-lambda-ways) checks). Nothing runs on AWS Lambda |
| Generate every client | The checked-in packages are what the generator writes from the pinned models; then all {{ $n($t.generated_services) }} services are generated, and [the models' endpoint tests](/project/testing#endpoints) are run on the models and on the generated packages. `scripts/check-generator-compat.sh --coverage` then checks that the 27 clients of the job above reach every name generated code uses of the runtime |
| Type-check all clients (1 to {{ $facts.ci.shards }}) | <span class="capitalize">{{ $word($facts.ci.shards) }}</span> shards that type-check them |
| Type-check the test layers of all clients (1 to {{ $facts.ci.shards }}) | The same shards with the package of each client's test layer: `scripts/check-clients.sh --test`, which fails when a client has none |
| CI | Succeeds when every job above did: the one check to require on a branch |

A run takes {{ $facts.measured.timings.ci }}.

### The release workflow {#release-crt}

v0.7.0 is the first release it runs for. It was rehearsed on the pre-release
`v0.7.0-rc.1`: it built and attested the four archives and attached them to the release with
`SHA256SUMS`. From 1.1.0 it also builds, attests and attaches `baws` for each system. v1.1.0 is the
first release it did so for, after [the rehearsal](#rehearsal) below.

<SourceLink path=".github/workflows/release-crt.yml" /> runs when a release is published, a
pre-release too, and for its tag. It can be started again by hand for a tag that has a release:
`gh workflow run release-crt.yml --ref v1.3.0`. From 1.3.0, a run started by hand on a branch is
[a dry run](#rehearsal): it builds and checks what a release builds, and publishes nothing.
Before, such a run stopped at its first job.

| Job | For a tag | In a dry run | What it does |
|---|---|---|---|
| The run is for a tag, or is a dry run | runs | runs | For a tag: the ref is a version tag in the form the installers of `baws` take, the version it names is `aws.VERSION` of its commit, that commit is part of the default branch, and the tag has a release. In a dry run: the run was started by hand on a branch, and the version it builds under is `v`, `aws.VERSION` and `-dryrun.N`, as `v2.2.0-dryrun.7` |
| Archives | runs | runs | The four jobs of <SourceLink path=".github/workflows/crt-archives.yml" /> above, for the four systems, macOS included, without any cache: the Blood that builds `baws` is installed afresh. Each `baws` has to say the version of the tag, and in a dry run the version its tag would name |
| Nothing that is published would be replaced | runs | skipped | Before anything is signed: where the release already carries one of the files, or `SHA256SUMS`, this run has to have built that very file, and the release may carry no archive or `baws` this run did not build. It runs no code of the repository |
| Sign where the archives and baws were built | runs | skipped | Compares each file with the SHA-256 its build job gave, writes one `SHA256SUMS` for the archives and the programs, and stores a GitHub artifact attestation for each file. It runs no code of the repository |
| What is about to be attached installs as a user installs it | runs | skipped | Asks about each archive what an install asks, with `scripts/install-crt.sh --provenance` and the commit of the tag, and about each `baws` with the `gh attestation verify` command its installer prints. It makes one whole `--prebuilt` install into a scratch directory with `--attestation require`, and one install of `baws` by `scripts/install-baws.sh`, which is then run. It runs scripts of the tag and a program the run built, and may write nothing |
| Attach the archives and baws to the release | runs | skipped | Once the job before has passed: compares each file with the SHA-256 its build job gave once more, and attaches the eight files and `SHA256SUMS`. An asset that is already attached is left alone when it is the same file, and stops the run when it is another. It alone may write to the release, and it checks out nothing: no script of the repository and no program that was built runs in it |
| Dry run / The files are the ones that were built, and their sums (new in 1.3.0) | skipped | runs | What the signing job does, without the signing: compares each file with the SHA-256 its build job gave and writes `SHA256SUMS` as a release publishes it. It may read the repository and no more |
| Dry run / What was built installs as a user installs it (new in 1.3.0) | skipped | runs | The two whole installs of the job for a tag, by the scripts of the branch: the archive with `--attestation skip`, and `baws` by `scripts/install-baws.sh`, which is then run. Its summary has `SHA256SUMS` and says what was not tried. It may read the repository and no more |
| The Homebrew formula of baws, written and held against Homebrew's style (new in 1.4.0) | runs, not for a pre-release | runs | Once the files are attached, and in a dry run once the sums are written: `scripts/brew-formula.sh` of the ref writes the formula, from the `SHA256SUMS` the release serves, and in a dry run from the sums of the run. `brew style` of the Homebrew the runner carries then has to accept it; on a runner without Homebrew it is held against `ruby -c` and `scripts/check-brew-formula.sh`, with a warning. It may read the repository and no more, and is given no secret |
| Push the formula to the Homebrew tap (new in 1.4.0) | runs, not for a pre-release | skipped | Commits that formula to the default branch of `guizmaii-opensource/homebrew-tap` as `Formula/baws.rb`, with the message `baws X.Y.Z`, and then has Homebrew install `baws` from the tap and asks it for its version. A tap that has the formula already is left as it is, and so is one whose formula is of a later version. One step reads the secret `HOMEBREW_TAP_TOKEN` and does nothing but `git push`; the job checks out nothing. Nothing waits for this job: when it fails, the release is published and complete, and the formula is [written by hand](#releasing) |

The steps the two kinds of run share are written once in the workflow, so a dry run runs the
text a release runs. What decides the kind is the ref alone: a tag, or a branch.

What is strict and what is not:

- Everything ends the run when it fails, on every system. From 1.3.0 that holds for `baws` for
  Windows too: `baws.exe` is a required file of a release, and when it cannot be built, or does
  not run on the second machine, nothing is signed and nothing is attached. In 1.1.0 and 1.2.0
  it was best effort, and such a release would have had seven files.
- The two jobs of the Homebrew formula come after the release is complete, and nothing of the
  release depends on them. When one fails, the run is red and the release is whole: the job says
  that the tap still has the formula of the release before, and how to write the new one by
  hand. Without the secret `HOMEBREW_TAP_TOKEN` the last job fails in that way at its first
  step.
- A run that failed is finished with `gh run rerun RUN --failed`, which keeps what its build jobs
  made. A new run for the same tag builds other bytes on macOS and Windows, and stops before it
  signs anything when the release already carries a file: a person then deletes that file and
  `SHA256SUMS` from the release, and starts the run again.

The workflow, the scripts and the pins are those of the tag, never those of a branch. So a mistake
found in them after a tag cannot be corrected for that tag: the way out is the next version. That
is what the rehearsal is for.

#### The rehearsal {#rehearsal}

Before a release whose workflow, scripts or installers changed since the last one, run the
release workflow as a dry run on the commit that is to be released, with `aws.VERSION` already
set to the new version. It needs no tag, no release and nothing of your own machine but `gh`, or
the "Run workflow" button of the Actions page:

```sh
gh workflow run release-crt.yml --repo guizmaii-opensource/blood-aws --ref main
gh run watch --repo guizmaii-opensource/blood-aws \
  "$(gh run list --repo guizmaii-opensource/blood-aws --workflow release-crt.yml --event workflow_dispatch --limit 1 --json databaseId --jq '.[0].databaseId')"
```

The ref is a branch, `main` or the branch of a change to the workflow that is not merged yet: a
dry run does not ask that its commit be part of the default branch. It builds the four archives
and the four programs from an empty cache, as a release does, runs every check of them, writes
`SHA256SUMS` and installs the archive and `baws` of the runner's system from those files. From
1.4.0 it also writes the Homebrew formula from those sums and holds it against `brew style`;
the formula is an artifact of the run, `brew-formula`, and is pushed nowhere. The
summary of the job that installs has the sums. The files are artifacts of the run for seven days, under
the version `v2.2.0-dryrun.N`:

```sh
gh run download RUN --repo guizmaii-opensource/blood-aws --dir dry-run
```

A dry run publishes nothing and signs nothing. An attestation cannot be taken back, and one made
on a branch would still say that the release workflow of this repository built the file: only
the whole question the installers ask, with `--source-ref refs/tags/TAG`, would tell it from a
release's. So the jobs of a dry run have no permission to sign and none to write to the
repository.

That leaves five things a dry run does not try: the signing, what the installers ask GitHub about
it (`scripts/install-crt.sh --provenance`, `--attestation require`, `gh attestation verify`), the
comparison with what a release already carries, the attaching, and the push to the Homebrew tap.
No rehearsal tries that push: a pre-release is not for the tap either, so it runs for the first
time at a release, after the release is complete. When one of the jobs for a tag
only changed since the last release (the table above), or what `scripts/install-crt.sh`,
`scripts/install-baws.sh`, `scripts/install-baws.ps1` or `baws crt` do with an attestation,
rehearse on a pre-release as well, as every release before 1.3.0 was rehearsed.

**The fallback: a pre-release.** Publish a pre-release from the commit that is to be released.
The commit has to be on the default branch already: the first job refuses a tag, a rehearsal's
too, whose commit is not part of it. For 2.2.0:

```sh
gh release create v2.2.0-rc.1 --repo guizmaii-opensource/blood-aws --target COMMIT --prerelease \
  --title "blood-aws 2.2.0-rc.1 (rehearsal)" --notes "A rehearsal of the release workflow. Not a release."
gh run watch --repo guizmaii-opensource/blood-aws \
  "$(gh run list --repo guizmaii-opensource/blood-aws --workflow release-crt.yml --limit 1 --json databaseId --jq '.[0].databaseId')"
```

Then check, on a machine with `gh` logged in:

```sh
gh release view v2.2.0-rc.1 --repo guizmaii-opensource/blood-aws --json assets --jq '.assets[].name'
scripts/install-crt.sh --prebuilt --version v2.2.0-rc.1 --attestation require
BAWS_INSTALL_DIR="$PWD/rc-bin" scripts/install-baws.sh --version v2.2.0-rc.1
rc-bin/baws version        # baws 2.2.0
scripts/brew-formula.sh v2.2.0-rc.1 > /tmp/baws.rb && ruby -c /tmp/baws.rb
```

and run the `gh attestation verify` line the installer printed. The list has nine names: four
archives, four programs and `SHA256SUMS`; eight when the run warned that there is no `baws` for
Windows. On Windows, [the line for PowerShell](/reference/baws#install) with `v2.2.0-rc.1` in the
three places it names the version.

Afterwards delete the pre-release and its tag. The attestations stay, under the name of the
pre-release's tag, and cannot be deleted by the workflow:

```sh
gh release delete v2.2.0-rc.1 --repo guizmaii-opensource/blood-aws --cleanup-tag --yes
```

How it is put together:

- One composite action, <SourceLink path=".github/actions/setup/action.yml" />, installs the Blood
  version that `workspace.blood` pins and puts the CRT into `aws/crt/vendor`. Both are cached: the
  toolchain by version, the CRT by the hash of `scripts/build-crt.sh`. A job that asks for no
  cache (`cache: false`) reads and writes neither: the jobs of a release, and those of the proof
  on AWS, which hold credentials. A toolchain that is
  installed, and for a release it always is, is held against
  <SourceLink path=".github/actions/setup/blood-toolchain.sha256" />: the SHA-256 of Blood's
  archive for each system and of its two installers. When `workspace.blood` names another Blood,
  that file takes the sums of its release (`SHA256SUMS.txt`, and `sha256sum` of
  `tools/install/install.sh` and `install.ps1` at its tag); a test holds the two together.
- The sanitized copies of the CRT are cached too, by the hash of the two scripts that build them.
- The generated workspace is built once, packed, and handed to the {{ $word($facts.ci.shards) }} type-checking jobs as an
  artifact. The same job builds `aws.conformance.main` and runs it on the models and on that
  workspace; what it prints is in the job's summary.
- The workflow's token can only read the repository.
- Actions are pinned by commit, which Dependabot keeps current. It looks every day, at the actions
  and at the packages this site is built with. What it cannot see has a watch of its own, below:
  [AWS's models](#models-move), [Blood](#blood-moves), [the CRT](#crt-moves) and
  [the tools the checks fetch](#tools-move).
- A newer push to the same branch cancels the run of the older one.

### When AWS's models move {#models-move}

New in 1.3.0, and a pull request from 1.7.0. <SourceLink path=".github/workflows/models.yml" />
runs [`scripts/watch-models.sh`](/reference/scripts#watch-models) every day at 04:43 UTC. When the
latest commit of [AWS's models](https://github.com/aws/api-models-aws) is the pinned one, the run
ends and says nothing. When it is another, the script makes the update in a scratch copy of the
checkout, and the result is one pull request, `AWS models: <pinned> → <latest>`, from the branch
`deps/aws-models`. Its commit, by `github-actions[bot]`, holds everything a program can write for
the update:

- the pin, `COMMIT` in `scripts/fetch-models.sh`, and the same commit where tests of the
  generator and two pages of this site quote it;
- `codegen/index.blood`, the catalog of `baws add` and `baws list`, and the number of services
  `codegen/catalog_tests.blood` asserts;
- the checked-in clients, written anew by the generator of this repository;
- `docs/data/coverage.json` and `docs/data/conformance.json`, written from every client and from
  the endpoint tests of the newer models, and the date of the models in `docs/data/facts.json`.

The pull request is rewritten each day while the pin is behind, and closed, with its branch, when
the pin has caught up. Nothing is merged for you.

**It is red when the update breaks something.** AWS's models do not keep to
[what a minor version may change](/project/compatibility#generated): a service is withdrawn, a
member becomes optional, a value of an enum goes. So on every branch that moves the pin, the
workflow's or yours, a step of CI writes every client from the models the default branch pins
and from the newer ones, with the generator of the branch, and
[`scripts/check-models-update.sh`](/reference/scripts#check-models-update) compares them
(`scripts/watch-models.sh --verdict`). The step fails, and names each line, while a line that
changes or removes is not in <SourceLink path="api/models-accepted.txt" />. The text of the pull
request starts with those lines, and with what to do:

```sh
git fetch origin && git switch deps/aws-models
scripts/watch-models.sh --accept          # writes the lines into api/models-accepted.txt
git add api/models-accepted.txt && git commit -m "Accept what the models change or remove" && git push
```

The review then sees the lines in the diff, the release that carries them is a minor one, and its
notes list them. The step also fails on a line of that file that the update does not change: the
next update starts from the head of the file alone.

Four things to know about that pull request:

- **Nobody has read the newer models.** The job that runs the generator on them may write nothing
  and keeps no token. The job that pushes runs nothing the first one made: it takes the two
  commits, a date and a number, each held to its shape, and makes the edits of the pin itself;
  and it takes the generated files as text, only into the directories of the checked-in clients,
  `codegen/index.blood` and the two files of numbers, and refuses the whole update over a link,
  an executable file or any other path. It writes the text of the pull request itself, with
  what came out of the models inside code blocks. So the pull request cannot change a script, a
  workflow or a hand-written source. What it does carry is generated code that CI then compiles and runs. A
  green run says that it compiles and passes the tests, not that a model says what the service
  does: read the summary, and the diff of a client you use.
- **Its CI was started by the workflow**, as for [the CRT](#crt-moves): a push made with the token
  of a workflow starts none, and the `pull_request` runs GitHub lists as waiting for approval skip
  every job for a branch of this repository. The job starts CI and the build of this site on the
  branch, and a comment links the run.
- **The branch is the workflow's.** It is replaced as a whole when the models move again or the
  default branch goes on. Once somebody else has committed to it, to accept what it breaks or to
  bring a page up to date, the workflow leaves it alone, and says so in its log.
- **Closing it without merging is an answer.** A pull request of the same title is not opened
  again. The next commit of the models changes the title.

What stays yours before merging, and the text lists it: the numbers that prose states (the README
and [the research page](/research) say how many services and operations there are, per protocol
too; the text has the lines that still state the old ones), the picture of the link preview, and
the notes of the release in [Upgrading](/guide/upgrading). The picture is the one of these that
makes a run red: when the update moves the number of services, of operations or of protocols, the
build of the website fails on the branch until `node docs/scripts/card.mjs` has drawn
`docs/public/social.png` again, which takes a browser and is therefore no job's, and the picture
is pushed to the branch. The text says so when it is the case, and the daily job leaves the branch
alone once you have pushed to it.

When no tree can be written, there is no pull request to make: the generator refuses the newer
model of a checked-in client, or AWS withdrew a service this repository has a client of. Then one
issue says so, `AWS models moved: <pinned> → <latest>`, with the label `models`, as it did for
every update up to 1.6.0. It is closed when a pull request can be made again.

To see the same on your machine, to take the update there, or to try it on two `models`
directories:

```sh
scripts/watch-models.sh                 # asks GitHub, and prints the pull request when the models moved
scripts/watch-models.sh --apply         # and takes the update in this checkout; it commits nothing
scripts/watch-models.sh --verdict       # on a branch that moved the pin: what the update changes or removes
scripts/watch-models.sh --local OLD_MODELS NEW_MODELS
```

By hand, the update is these lines, on a branch:

```sh
sed -i.bak 's/^COMMIT=.*/COMMIT=NEW_COMMIT/' scripts/fetch-models.sh && rm scripts/fetch-models.sh.bak
git grep -l OLD_COMMIT -- codegen docs | xargs sed -i.bak 's/OLD_COMMIT/NEW_COMMIT/g' && find codegen docs -name '*.bak' -delete
models="${TMPDIR:-/tmp}/api-models-aws"
scripts/fetch-models.sh "$models"                 # every model, at the new commit
scripts/index-models.sh "$models/models"          # codegen/index.blood, the catalog of `add` and `list`
scripts/generate.sh "$models/models"              # the checked-in clients, and blood check
blood test && blood lint
scripts/check-add-client.sh "$models/models"
```

The second line moves the commit where tests of the generator and two pages of this site quote
it. [Numbers are computed](/project/website#numbers) has the two files of `docs/data`, and
[Releasing](#releasing), step 2, says which kind of release carries the update. The repository
has to let workflows open pull requests, [as for the CRT](#crt-moves).

### When Blood moves {#blood-moves}

New in 1.7.0. <SourceLink path=".github/workflows/blood.yml" /> runs
[`scripts/watch-blood.sh`](/reference/scripts#watch-blood) every day at 05:23 UTC. When
[Blood](https://github.com/anomalyco/blood) has no release newer than the one `workspace.blood`
pins, the run ends and says nothing. When it has, the workflow keeps **one pull request**,
`Blood: <pinned> → <latest>`, from the branch `deps/blood`.

The first job, which may write nothing, makes the whole move in a scratch copy of the checkout,
with the newest Blood in a scratch directory: the sums of the release in
`.github/actions/setup`, Blood's own migration rules (`blood rewrite`, in both workspaces), the
pin of both `workspace.blood` files, the version `baws doctor` and the README name, and the lock
file of `telemetry/`. It then runs `blood check` there. The second job runs nothing of that: it
holds the files it was handed to a list of paths (no workflow, no script, no link), and commits
them as `github-actions[bot]`. The text says whether `blood check` passed, with the end of what
it printed when it did not, what `blood rewrite` changed, the releases in between with their
notes, and what stays for a person.

**CI on the pull request is the verdict**, not the type check of the text: it builds and tests
everything with the new Blood on the four systems. What a green run does not tell is in the
checklist of the text. Blood is pre-alpha, and many sentences of these pages say what one
version of Blood does: those are tried again by a person, and the files that name the old
version are listed for it. Nothing is merged for you.

What [the pull request of the CRT](#crt-moves) says about its CI, its branch and closing it is
true of this one, and it needs the same setting of the repository. The same move on your
machine, which commits nothing:

```sh
scripts/watch-blood.sh          # asks GitHub, and prints the pull request when Blood is newer
scripts/watch-blood.sh --try    # and makes the move in a scratch copy, and type-checks it
scripts/watch-blood.sh --apply  # makes the move in this checkout
```

[When Blood moves](/project/compatibility#blood) says which kind of release follows.

### When the AWS Common Runtime moves {#crt-moves}

New in 1.7.0. <SourceLink path=".github/workflows/crt.yml" /> runs
[`scripts/watch-crt.sh`](/reference/scripts#watch-crt) every day at 05:37 UTC. It asks GitHub for
the release tags of each of the libraries `scripts/build-crt.sh` pins. When one has a release
newer than its pin, the workflow keeps **one pull request**, `AWS Common Runtime: <library> <tag>,
...`, from the branch `deps/aws-crt`, for all the libraries that moved. Its commit, by
`github-actions[bot]`, changes the four files that say which CRT this is: the table of
`scripts/build-crt.sh`, `baws/crt_pins.blood`, `docs/data/crt-history.json` and the table of the
README. The text has each library with its pinned and its newest release, the release notes to
read, whether each patch under `aws/crt/patches` still applies to the newer sources, and what to
look at before merging. When no pin is behind any more, the pull request is closed and the branch
deleted.

Nothing is merged for you, and a green run is not enough to merge on: a new CRT is new code under
every request. Before merging, the text asks for CI on the branch, the release notes, the patch
to aws-c-http, whose head says when it goes, and the first entry of `docs/data/crt-history.json`.

Three things to know about that pull request:

- **Its CI was started by the workflow, not by the pull request.** A push made with the token
  of a workflow starts no workflow. GitHub does list `pull_request` runs for such a pull
  request, waiting for an approval: they do not need it, since for a branch of this repository
  those runs skip every job. So the job starts CI and the build of this site on the branch itself, and a
  comment links the run of CI. That run builds the CRT from the new sources on the four systems and builds the
  archives. A commit you push to the branch starts CI as any push does.
- **The branch is the workflow's.** It is replaced as a whole when another release appears or
  the default branch goes on. Once somebody else has committed to it, the workflow leaves it
  alone, and says so in its log.
- **Closing it without merging is an answer.** A pull request of the same title is not opened
  again. The next release of a library changes the title.

The repository has to let workflows open pull requests: Settings, Actions, General, "Allow GitHub
Actions to create and approve pull requests". Without it the branch is pushed, and the run fails
and names the setting.

The same move on your machine, which commits nothing:

```sh
scripts/watch-crt.sh            # asks GitHub, and prints the pull request when a library is newer
scripts/watch-crt.sh --apply    # moves the pins in this checkout, and runs scripts/crt-pins.sh --check
```

### When a pinned tool moves {#tools-move}

New in 1.7.0. Three tools are fetched by the checks at a version written in a script, with a
SHA-256 or a digest beside it: the OpenTelemetry Collector (`scripts/fetch-otelcol.sh`), AWS's
emulator of the Lambda runtime interface (`scripts/check-lambda.sh`) and the AWS Distro for
OpenTelemetry Collector (`aws-proof/parts/telemetry.sh`). <SourceLink path=".github/workflows/tools.yml" />
runs [`scripts/watch-tools.sh`](/reference/scripts#watch-tools) every day at 05:52 UTC, and keeps
**one pull request**, `Pinned tools: <tool> <version>, ...`, from the branch `deps/tools`, while
one of them has a newer release. Its first job, which may write nothing, fetches each newer
release and takes its SHA-256, or asks the registry for the digest of the image. Its second
writes the versions and the sums into the three scripts, having held them to their shape.

**The sums are trust on first use, and the text says so.** They are those of what GitHub or the
registry served on that day. Where a release publishes its own file of checksums, the sum is held
against it, and the text says that it was; the releases of the collector have none today. CI on
the pull request runs `check-telemetry.sh` and `check-lambda.sh` with the new tools. The image is
run by [the proof on AWS](/project/aws-proof) only, which no pull request starts. A registry that
answers 429 five times leaves the image for the next day, and the text says so.

[The pull request of the CRT](#crt-moves) says the rest: its CI, its branch, closing it, and the
setting. AWS Emulator is not among the three: `scripts/install-aws-emulator.sh` installs the
latest package of AWS's LTS channel, which is no pin.

### When Dependabot opens a pull request {#dependabot-merges}

New in 1.7.0. Dependabot (<SourceLink path=".github/dependabot.yml" />) keeps two things up: the
actions the workflows pin, and the packages this website is built with.
<SourceLink path=".github/workflows/dependabot.yml" /> merges its pull requests by itself when
all of this holds, and [`scripts/dependabot-merge.sh`](/reference/scripts#dependabot-merge) is
what decides:

- the update is a **patch or a minor** one. A major one is left for you;
- the pull request is Dependabot's own: its author, its branch, every commit signed by it, and
  only the files such an update changes (workflow files, or `docs/package.json` and its lock);
- **"CI" and "Build the website" succeeded** for its commit, and no other check failed or is
  still running;
- the workflow said "patch or minor" of **that very commit**, not of an earlier one of the
  branch.

Dependabot looks every day, and proposes a release only once it is **a week old** (`cooldown`
in its file). Nobody reads these updates before they are merged, and a release that was
tampered with is most often withdrawn within days. A security update does not wait.

The merge is a squash, so the default branch gets one commit, by Dependabot. A workflow's merge
starts no workflow, so the same job then starts CI and the website on the default branch, and
says so in a comment. Nothing has to be switched on in the settings. The pull requests of the
jobs above (`deps/aws-crt`, `deps/aws-models`, `deps/blood`, `deps/tools`) are never merged this
way: the script takes no pull request that is not Dependabot's.

To keep one from being merged, push a commit to it or make it a draft. The label `automerge` says
what the workflow made of a pull request. Whoever may label can put it on by hand, and so let
through an update the workflow left for a person: it is still Dependabot's own commit of those
files, and not a major update that says it is one. If GitHub refuses the merge of an update of the actions
because a workflow may not change a workflow file, a comment says so, and the merge is one click.

### The proof on AWS, weekly {#proof-weekly}

New in 1.7.0. Once the repository variable `AWS_PROOF_ROLE_ARN` holds the role of
[the proof on AWS](/project/aws-proof#run), <SourceLink path=".github/workflows/aws-proof.yml" />
runs the parts of `quick` every Monday at 03:17 UTC, in `us-east-1`. Without the variable the
scheduled run ends green and says that it did nothing. A scheduled run that fails opens one
issue, **AWS proof failed** (label `aws-proof`), with the parts that failed and the run; the
next green one closes it. When the sweep could not show that the account is clean, the issue
says so first.

### With nobody watching {#unattended}

New in 1.7.0. Three workflows keep the others going, and none of them builds anything.

- **The schedules stay on.** GitHub switches the scheduled workflows of a public repository off
  after sixty days without activity. "Schedules" enables each of them once a week, and
  "Schedules (guard)", which has no schedule and is therefore never switched off, does the same
  at every push to `main`: [`keep-schedules.sh`](/reference/scripts#keep-schedules) says what
  is known of GitHub's rule and what is assumed. A workflow that a person switched off stays
  off.
- **A run that got no runner is run again.** When a run ends red or cancelled and no job of it
  ran a step that failed, nobody cancelled it, and GitHub says that a job was not acquired by a
  runner, "Run again what got no runner" runs its failed jobs again, up to four times:
  [`rerun-unstarted.sh`](/reference/scripts#rerun-unstarted). A run in which a real step failed
  is left as it is. A workflow you add is added to the list at the top of
  <SourceLink path=".github/workflows/rerun.yml" /> when a missing runner should not leave it red.
- **A release is verified after it is published**: [below](#after-release).

### The website's workflow

<SourceLink path=".github/workflows/website.yml" /> builds this site on every push. The build fails on
a dead link inside the site, on a link to an anchor its page does not have
(<SourceLink path="docs/scripts/links.mjs" />, the last step of `npm run build`), and on an excerpt
whose declaration was renamed or removed, so documentation that quotes code cannot fall behind it
silently. On the default branch it also publishes the site to GitHub Pages.
See [This website](/project/website#publishing).

The packages the site is built with are updated by [Dependabot](#dependabot-merges) with nobody
reading them, so the workflows install them without their install scripts
(`npm ci --ignore-scripts`; the build needs none), in a job that may only read the repository and
keeps no token in its checkout. The job that publishes runs none of them.

New in 1.7.0. The links that leave the site are asked for once a week, on Tuesdays at 04:11 UTC, by
<SourceLink path=".github/workflows/links.yml" />, which runs
[`scripts/watch-links.sh`](/reference/scripts#watch-links). A link is dead when its site answers 404
or 410 twice, or its host does not exist. A site that refuses a program or was asked too often
(401, 403, 429) is listed apart as "could not check", and is never counted. One issue,
**Website: dead links** (label `website`), is open while a link is dead.

## Releasing {#releasing}

Blood has no registry, so a release is a tag of this repository: `v` and the version every
`package.blood` and `aws.VERSION` carry. All the packages are released together, at one commit.

From 1.7.0 the release is [one button](#release-button), and the change that sets the version
starts with a script. The steps below say what both do, and what is still written by hand.

1. Set the new version. `scripts/prepare-release.sh X.Y.Z` makes the part of this step that
   follows from the number, in every file, starts the notes as a draft, and names what is left:
   [`prepare-release.sh`](/reference/scripts#prepare-release). Read what it wrote with
   `git diff`. By hand, it is: in `aws.VERSION` (<SourceLink path="aws/aws.blood" />), in the hand-written
   `package.blood` files, those of `telemetry/` among them, in the two packages the tests of the generator expect
   (<SourceLink path="codegen/render_tests.blood" />), and in the
   tests that expect it in the `user-agent` header (`aws/call_tests.blood`,
   `examples/guide_tests.blood`). Then run `scripts/generate.sh`, so that the generated packages carry
   it, and bring the README up to date where it names the tag: the two commands that fetch a release.
   `git grep -F` on the old version finds all of these. The pages of this site follow `aws.VERSION`,
   except the line of [In a project of your own](/guide/your-project#missing) that says which Blood
   each release was written against: add the new release to it.

   Then run `node docs/scripts/crt-history.mjs --write` and check in what it writes. It lists the
   new version in <SourceLink path="docs/data/crt-history.json" /> with the Blood it is written for
   and the CRT it is built on, and writes the table of the README from it, which is also
   [the table of Compatibility](/project/compatibility#crt-releases). Until then the build of this
   site fails: its newest release has to be `aws.VERSION`, and its first entry the CRT of the
   checkout. When a pin, a patch or `build-crt.sh` moved since the last release, say so in the
   notes, with the old and the new tag of each library.

   `render_package` of the generator writes `aws.VERSION` and does not hold the version
   itself.
2. Decide the kind of the release by [Compatibility](/project/compatibility#releases). When the
   pinned models moved since the last release, `scripts/check-models-update.sh` says whether the
   update only adds: CI compares the checked-in clients with those of the listed releases, and,
   from 1.7.0, every client on the branch that moved the pin, where
   <SourceLink path="api/models-accepted.txt" /> holds the lines the notes have to list. When `api/surface.txt` changed, its diff says what the
   notes have to name.
3. Push, and wait for CI to pass on that commit.
   When the release workflow, the scripts it runs or the installers changed since the last
   release, [rehearse it](#rehearsal) now: a dry run of the workflow on that commit, and a
   pre-release `vX.Y.Z-rc.1` of it as well when what a dry run leaves out changed.
4. Publish a release on GitHub at that commit, with what it holds and what changed since the one
   before. The notes are a file of the commit, `releases/X.Y.Z.md`, which
   `prepare-release.sh` starts as a draft from the notes of the release before:
   <SourceLink path="releases/1.7.0.md" /> has the form. They list, each under its own heading:
   what an update of the models changed or removed, what a new Blood forced, a default of the
   SDKs that changed, a diagnostic code or a support item that changed, and what is announced
   to go in the next major. [The button](#release-button) publishes them and creates the tag.
   By hand, it is:

   ```sh
   gh release create vX.Y.Z --target COMMIT --title "blood-aws X.Y.Z" --notes-file releases/X.Y.Z.md
   ```

   The notes also say how to install `baws` and how to check who built it, with the tag and the
   commit written out:

   ````md
   ## baws

   ```sh
   curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/vX.Y.Z/scripts/install-baws.sh | sh -s -- --version vX.Y.Z
   ```

   Each program and each archive of this release was built by the release workflow on GitHub's
   runners, from the tag, at commit COMMIT. To check one you downloaded:

   ```sh
   gh attestation verify baws-vX.Y.Z-linux-x86_64 --repo guizmaii-opensource/blood-aws \
     --signer-workflow guizmaii-opensource/blood-aws/.github/workflows/release-crt.yml \
     --source-ref refs/tags/vX.Y.Z --source-digest COMMIT --deny-self-hosted-runners
   ```
   ````

   [The release workflow](#release-crt) starts by itself and attaches the archives, the programs
   and `SHA256SUMS`. When it ends, read the summary of its last job: the release has eight
   files and its `SHA256SUMS` eight lines.

5. For a release a person published, CI runs once more for the tag, and this time
   `scripts/check-consumer.sh` also fetches the packages by the tag's name, which is the command
   [In a project of your own](/guide/your-project#from-git) gives. For a release the button
   published, GitHub starts no CI for the tag, and [the verification](#after-release) runs that
   check.

6. From 1.4.0 the release workflow writes the Homebrew formula itself, once the files are
   attached: its last two jobs write it from the release's `SHA256SUMS`, hold it against
   `brew style`, push it to the tap, `guizmaii-opensource/homebrew-tap`, as the commit
   `baws X.Y.Z`, and have Homebrew install it. Look at the tap, or at the summary of the run,
   which names the commit. Not for a pre-release.

   The push needs the Actions secret `HOMEBREW_TAP_TOKEN` of this repository: a fine-grained
   personal access token of the tap's owner, for that one repository, with "Contents: read and
   write" and nothing else. Such a token expires: when it has, or is not there, the job fails
   and says so, and the release is complete all the same. Store a new one and re-run the job
   (`gh run rerun RUN --failed`), or write the formula by hand, as every release before 1.4.0
   had it. In a clone of the tap:

   ```sh
   /path/to/blood-aws/scripts/brew-formula.sh vX.Y.Z > Formula/baws.rb
   git add Formula/baws.rb && git commit -m "baws X.Y.Z" && git push
   ```

   The script refuses, and writes nothing, when the release lacks one of the three programs
   Homebrew installs. On a machine with Homebrew, `brew install guizmaii-opensource/tap/baws` and
   `brew test baws` then try it.
7. For 1.0.0 and every later minor, the tag is in `api/generator-compat.txt` from the change that
   follows the release, so that CI keeps compiling what its generator wrote. From 1.7.0
   [`prepare-release.sh`](/reference/scripts#prepare-release) writes that line when it sets the
   next version, and its `--check` refuses a checkout whose list lacks an earlier minor.

A tag is never moved: `package.lock` pins the commit a tag named when it was fetched, and a program
that fetches it later has to get the same one.

### The button {#release-button}

New in 1.7.0. Once the commit that sets the version is on `main` and CI has passed for it,
steps 3 to 5 are one workflow, <SourceLink path=".github/workflows/release.yml" />: Actions,
"Release", "Run workflow", on `main`, with the version. Or:

```sh
gh workflow run release.yml --repo guizmaii-opensource/blood-aws --ref main -f version=X.Y.Z
```

It sets no version and writes no page: that is the commit of step 1, which a person makes.

| Job | What it does |
|---|---|
| The commit can be released as that version | Refuses any ref but `main`. Then `scripts/release.sh check`: the commit is the head of `main`, `scripts/prepare-release.sh --check` passes, the tag and the release are not there, the version is later than every release, CI passed for the commit, and the environment `release` is there. A Blood newer than the pinned one is a warning |
| The release workflow, as a dry run | [A dry run](#rehearsal) of the release workflow on `main`, waited for. Left out when the run is started with `rehearse` off |
| Publish the release, and start the release workflow for its tag | Waits for the approval of the environment `release`. Then creates the release at the commit, with `releases/X.Y.Z.md` as its notes, which creates the tag, and starts [the release workflow](#release-crt) for the tag |
| The files are attached, and the release is verified | Waits for that run, and starts [the verification](#after-release) when it did not start by itself |

[`release.sh`](/reference/scripts#release) has each step, and what each job may do. When the tag
is there already, nothing is done: a tag is never moved, and the next release is the next
version. When a job fails after the tag was made, the release is published, and the jobs that
failed are run again (`gh run rerun RUN --failed`): those of the release workflow by
[the workflow that does so](#unattended) when a runner was all that was missing, those of
"Release" itself by hand.

**Once, in the settings of the repository**: Settings, Environments, "New environment", named
`release`. Under "Deployment branches and tags" choose "Selected branches and tags" and add
`main`; under "Required reviewers" add yourself. The job that publishes names that environment,
so GitHub lets it start for a run on `main` alone and waits for your approval first. Without
the environment the first job refuses, and so it does when the environment lets any branch
deploy: GitHub would otherwise make an environment of that name by itself, with no rule.

The jobs of [the release workflow](#release-crt) that attach the files to a release and push the
formula to the tap name no environment: they start for a tag without an approval. Known, and
not changed in 1.7.1.

### After a release {#after-release}

New in 1.7.0. When the release workflow has ended for a tag,
<SourceLink path=".github/workflows/verify-release.yml" /> looks at the release as somebody who
installs it does: the nine files by their names, their SHA-256 against `SHA256SUMS`,
`gh attestation verify` for each, the formula of the tap, an install by the bootstrap on Linux,
`brew install` on a Mac, and a program that depends on the packages by the tag.
[`verify-release.sh`](/reference/scripts#verify-release) has each part. The run is green, or red
with one issue, "Release vX.Y.Z: verification failed", which the next run for that tag rewrites,
and closes when nothing fails. By hand, for any tag:

```sh
gh workflow run verify-release.yml --repo guizmaii-opensource/blood-aws -f tag=vX.Y.Z
```

## Licence

Apache License 2.0. By contributing you agree that your contribution is licensed under it.

The project is not affiliated with Amazon Web Services or Anomaly. Please do not add their logos, or
anything that suggests an endorsement.
