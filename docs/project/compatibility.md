---
title: Compatibility
description: What 1.0.0 promises - which code keeps compiling and keeps working, what a patch, a minor and a major release may change, what an update of AWS's models may change, what happens when Blood moves, which platforms are supported, how long a release is maintained, and what is not covered.
---

# Compatibility

From 1.0.0 on, a program written against one release of blood-aws keeps compiling and keeps working
with every later release of the same major version. This page says what that covers, what each kind
of release may change, what a program has to do on its side, and what is outside the promise.

The promise is made to programs that use blood-aws as the guide shows: they depend on the packages,
provide the layers, call the operations and read the answers.

Three things limit it, and each has a section of its own:

- **Blood is pre-alpha** and makes no such promise itself. A release of blood-aws is written for
  one version of Blood: [When Blood moves](#blood).
- **AWS changes its models**, and a generated client follows its model:
  [Generated code](#generated).
- **Only the latest release is maintained**: [Support](#maintained).

Releases before 1.0.0 made no promise. [Upgrading from 0.7 to 1.0](/guide/upgrading#to-1-0-0) lists what a
program written for 0.7.0 has to change.

## What is covered {#covered}

| What | Covered |
|---|---|
| The runtime, package `aws` | Every public declaration of the namespace `aws`, but for [support items](#not-covered) |
| The binding, package `aws.crt` | `aws.crt.Live`, `aws.crt.Live.WithProvider`, `aws.crt.Options` and `aws.crt.Native` |
| The transfer manager, package `aws.s3transfer` | All of it |
| The Lambda runtime, package `aws.lambda_runtime`, new in 1.3.0 | All of it: the service `RuntimeApi` and its layers, `run`, `run_raw` and `start`, the structures a handler is given, the events of `aws.lambda_runtime.events`, and the values of its six error codes. [What that does not say](#lambda) |
| Telemetry, packages `aws.otel` and `aws.metrics`, new in 1.4.0 | Their declarations: the layers `aws.otel.Tracing` and `aws.metrics.Recorded`, their settings and the names of the three metrics. Not covered: the types of Blood's `otel` and `metrics` packages they take, which are Blood's to keep, and the names of the attributes and of the event of a span, which follow OpenTelemetry's conventions where those are still in development, and with them the values of `aws.otel.SEMCONV_VERSION` and `aws.otel.SCHEMA_URL`, which say which version that is: [Limits](/project/limits#telemetry) |
| Metrics over OTLP, package `aws.otlp`, new in 1.6.0 | Its declarations: the exporter, its settings from the environment, and the two encoders. Not covered: the types of Blood's `otel` and `metrics` it takes and gives, and the bytes of a request beyond what [the guide](/guide/telemetry#otlp-metrics) says a metric becomes |
| The {{ $word($facts.clients.length) }} checked-in clients | Every public declaration, under [the rules for generated code](#generated) |
| A client you generate into your project | The runtime keeps compiling it: [A client in your project](#generated-yours) |
| Errors | `aws.Error`, its kinds, and [the codes marked stable](#errors) |
| The package manifests | The names of the packages, and the capabilities each one asks for |
| The environment | The variables in [Environment variables](/reference/environment) that the library reads, and what each means |
| The generator | Its commands, their options and their exit statuses |
| `baws`, the command-line tool, from 1.3.0 | Its commands, their options and their exit statuses, as [its page](/reference/baws) documents them, and that a release carries it for four systems: [`baws`](#baws) |
| The scripts a program's author runs | The names, the options and the exit statuses of `install-crt.sh`, `build-crt.sh`, `fetch-models.sh` and `generate.sh`. `add-client.sh` was among them up to 1.6.0: [Removals](#deprecation) |
| Where the CRT is installed | `/usr/local/include/blood-aws-crt` and `/usr/local/lib/blood-aws-crt` |

Covered means two things:

- **Source.** The program compiles against the later release without a change.
- **Behaviour.** What the reference and the guide say a function, a layer or a setting does, it
  still does. [Behaviour](#behaviour) says where that ends.

The covered declarations of the hand-written packages are written down, one a line, in
<SourceLink path="api/surface.txt" />: 400 lines in 1.0.0, one for each declaration, field,
variant, operation, derived trait and implementation. 1.3.0 adds 213, of which
`aws.lambda_runtime` has 183, and changes none of the 400. 1.4.0 adds 311, of which
`aws.lambda_runtime` has 239, [telemetry](/guide/telemetry) in `aws` 50, and `aws.otel` and
`aws.metrics` 11 each, and changes none of the 613 of 1.3.0. 1.5.0 adds 445, of which
`aws.lambda_runtime` has 423 (388 of them the [events of seven more sources](/guide/lambda#more-events),
35 the [Extensions API](/guide/lambda#extensions)), [`aws.cloudfront_signer`](/guide/cloudfront)
17, `aws.tokens` 3, and `aws.crt.CloudFrontKey` and `aws.Upload.discarding` one each, and
changes none of the 924 of 1.4.0. 1.6.0 adds 460, of which `aws.lambda_runtime` has 412 (305 of
them the [events of four more sources](/guide/lambda#events-1-6-0), 107 the
[Telemetry API and the Logs API](/guide/lambda#telemetry)), [`aws.otlp`](/guide/telemetry#otlp-metrics)
25, [`aws.UploadScript`](/guide/testing#scripted-uploads) and what it keeps 22, and
`aws.otel.start_decided` one, and changes none of the 1,369 of 1.5.0. 1.7.0 has 1,870, and the
releases after it in 1.x the same. 2.0.0 is a major, and changes them: 340 lines of the 1,870 are gone or
written otherwise, and the file has 1,965. 2.1.0 adds 102 and changes none of them, and
2.2.0 adds one. That file is the list. A declaration that is
not in it is not covered, whatever its `pub` says.

## The three kinds of release {#releases}

One version number covers the runtime, the binding, the transfer manager, the generator and the
checked-in clients. They are released together, at one commit.

| Release | May | A program that moves to it |
|---|---|---|
| **A patch**, 1.0.x | Fix. Carry an update of AWS's models that [only adds](#generated) to the checked-in clients. Follow a new Blood that [asks nothing of a program](#blood) | Compiles unchanged, if it follows [the rules below](#your-side) |
| **A minor**, 1.x.0 | Add. Carry an update of the models that changes or removes, listed line by line. Follow a new Blood. Change a default that follows the AWS SDKs. Rename a diagnostic error code or a support item | Compiles unchanged, but for the changes its release notes list under the models and under Blood |
| **A major**, 2.0.0 | Change or remove anything | Follows a page that says how to move, as [Upgrading](/guide/upgrading#to-1-0-0) does for 1.0.0 and [for 2.0.0](/guide/upgrading#to-2-0-0) |

So a minor is not free of breaks. It breaks source in two cases and no other: AWS changed a model
in a way that is no addition, or Blood refused code it took before. Both are listed in the notes
of the release, each with what to write instead. blood-aws itself removes and renames nothing
that is covered within a major version, with [one exception, in 1.7.0](#deprecation).

### What a patch and a minor may do {#rules}

Blood decides what breaks a program, and these rules follow from what Blood
{{ $facts.blood_version }} accepts. Each was tried with a small library and a program of another
package before it was written here.

A minor may:

- add a function, a type, a constant, a layer, a service, a namespace, a package;
- add a field to a structure, when the field has a default;
- add a parameter at the end of a function, when the parameter has a default;
- add an operation to a service, when the operation has a body;
- add a variant to an enum, of the library or of generated code: `aws.ErrorKind`,
  `aws.s3transfer.UploadAnswer`, `aws.s3transfer.ObjectChecksum` and the enums of the settings may
  each gain one, which is why [a `match` ends with `_`](#your-side);
- add a method with a body to a trait, or an implementation of a trait to a type;
- add an error code, and rename, split or move a [diagnostic](#errors) one;
- read one more environment variable, or one more setting of a profile;
- change a default that follows the AWS SDKs, when they change it;
- change or remove a [support item](#not-covered);
- announce that something will go in the next major.

A patch adds nothing to the covered declarations, but for what an update of the models adds to the
checked-in clients: operations, types, members with defaults, constants, variants, pages and
waiters.

No patch and no minor may, but for what a model or Blood forces:

- remove or rename a covered item, or move it to another namespace;
- add a field without a default, remove a default, change the type of a field, or make a public
  field private;
- change the parameters of a function, but for a new last one with a default, or what it returns;
- change the `needs` or the `fails` of a function, in either direction. An operation that fails
  with `aws.Error` fails with `aws.Error` and nothing else;
- add an operation without a body to a service, or change the signature of one;
- change a layer: its name, its parameters, what it needs, or which services it gives. New
  behaviour is a new layer, or a new field with a default in a structure the layer takes;
- remove a variant from an enum;
- remove `Copy`, `Eq` or `Default` from a type, or make a type `linear`;
- add a capability to a package. The runtime asks for `.Clock`, `.Env` and `.Random`, and that
  list does not grow within a major version;
- change the meaning of an environment variable, of a setting, or of a stable error code.

### What your code has to do {#your-side}

Blood {{ $facts.blood_version }} has no way to state these in a signature, so they are stated
here. A program that follows them stays inside the promise. One that does not may stop compiling
at a patch, and that is not a break of the promise.

| Rule | Write | And not | Why |
|---|---|---|---|
| End a `match` on an enum or a union of blood-aws with `_` | `match value { .S(s) => ..., _ => ... }` | A `match` that names every variant, or ends in `.Unknown(_)` | A release adds variants: AWS adds members to its unions and errors to its services. Blood has no enum that is open to new variants, and refuses a `_` after every variant, so the `_` has to stand in place of the last one. This holds for every enum of the library and of generated code: every generated union, `error.Modeled`, `aws.ErrorKind`, `aws.s3transfer.UploadAnswer`, `aws.s3transfer.ObjectChecksum` and the enums of the settings |
| Treat an error code you do not know by its kind | `if e.failed_as(aws.error.TIMEOUT) { ... } else if e.kind == .Transport { ... }` | A list of codes that is meant to be all of them | A minor may add a code |
| A layer that stands in for a generated service lists only what it uses | `layer Fake: aws.s3.S3 { fn get_object(...) { ... } }` | Every operation of the service, written out to be complete | Every generated operation has a body, which fails as `NotProvided`. A layer that names them all changes nothing by it, and one that copies their signatures breaks when a model changes one |
| A layer that wraps `aws.Call`, `aws.Transport`, `aws.Signer` or a generated service to pass calls on ends in `..` | `layer Mine: aws.Call needs { aws.Call } { fn send(...) { ... } .. }` | The operations listed, with no `..` | An operation that is added later has a body. Without `..` the call gets that body and not the layer underneath, and nothing fails to compile: this one breaks at run time |
| Name the fields in a structure literal, and leave out what you do not set | `aws.RetryPolicy { max_attempts: 5 }` | A copy of every field with its default | New fields come with defaults |
| Define nothing under `aws` | Your own namespace: `add` writes a client under your package | A function `aws.helper` in your package | Blood lets any package write into any namespace, and a name blood-aws adds later would collide with yours |
| Do not build an `aws.UnknownMember` or an `Unknown` variant outside a test | Read `member.name` | `.Unknown(aws.UnknownMember { name: "x" })` in a program | It cannot be sent, and the structure may gain fields |

## Generated code {#generated}

A client is generated from the model AWS publishes for a service. What a client declares follows
that model, and AWS changes its models every day. Most changes add. Some do not: AWS removes
`required` from a member, renames a shape, or changes the type of a member.

Each release pins one commit of AWS's models, and the checked-in clients are generated from it.

| An update of the models that | Is a | What a program sees |
|---|---|---|
| Only adds: a service, an operation, a type, a constant, a member with a default, a variant of a union or of `error.Modeled`, a page, a waiter | **Patch** | Nothing, if it follows [the rules above](#your-side). A `match` without `_` on a union that gained a variant stops compiling |
| Changes or removes something a client declared: a member that became optional or required, a member whose type changed, a shape that was renamed or went, an operation whose input or output changed | **Minor** | The release notes list every such change by its name, with the line that changed |

[`scripts/check-models-update.sh`](/reference/scripts#check-models-update) decides which of the two
an update is. It compares the public declarations of the clients before and after: the members
and their types and defaults, what a variant holds, the types and values of constants, the
modifiers, the derived traits, the implementations, and the `needs` and `fails` of operations. Its
exit status is the answer. From 1.7.0 CI runs it on every client when the pin moves: on the branch
that moves it, which is the one of [the daily pull request](/project/contributing#models-move)
or yours, a step fails, naming each line that changes or removes, until
<SourceLink path="api/models-accepted.txt" /> has that line. The file is the list the notes of the
minor release are written from. CI
also runs the comparison on the checked-in clients on every push, in the job of
[`scripts/check-generator-compat.sh`](/reference/scripts#check-generator-compat): for each release
listed in <SourceLink path="api/generator-compat.txt" /> it compares the clients checked in at
that release with those of the commit under test, and fails on a difference that changes or
removes when the two have the same minor version. The list holds `v2.0.0`, the one earlier minor of 2.x. The script's own test of the comparison
runs in CI as well.

A member follows its model: a required member is a plain field, an optional one an `Option`, an
integer has the width the model gives. No release keeps a member as an earlier model had it.

The [test layer](/reference/generated-packages#test-blood) of a client follows the client. Its
script has a field for each operation, with a default, and its own service one operation with a
body: a model that gains an operation adds to both, and one that loses or renames an operation
changes them the way it changes the client. `check-models-update.sh` compares the packages of
the test layers with the clients. What the layer keeps its state in is private, and may change
in any release. 1.6.0 added a field to each script for an operation that had none, the
`_upload` forms: a script written field by field, `aws.s3.S3Script {}` with the fields a
test needs, is not touched by it.

### Names {#names}

The names of generated types, fields, operations, constants and packages come from the names of the
model by rules that do not change within a major version. A test holds the rules to
1,095 names (<SourceLink path="codegen/names_vectors_tests.blood" />): one for each rule, every
name of today's models that holds a word the rules keep whole (`vCPU`, `IoT`, `FSx`, `DDoS`,
`OTel` and their like), each of those words at the start, in the middle and at the end of a
name, and every service. A form of an operation that the generator adds, `get_object_stream` or
`put_object_upload`, keeps its name as well: an operation that a later model gives that very name
takes `_2`.

A name that collides with a keyword of Blood is written raw, and that follows Blood:
[below](#blood).

### A client in your project {#generated-yours}

[`add`](/guide/your-project#any-service) writes a client into your project. It is your code from
then on, and it is not generated again when you move to a newer release.

- **It keeps compiling.** Within a major version, the runtime keeps compiling what the generator
  of any earlier release of that major wrote. You can move the runtime without generating again.
  [`scripts/check-generator-compat.sh`](/reference/scripts#check-generator-compat) checks it in
  CI, for the releases listed in <SourceLink path="api/generator-compat.txt" />. The list holds
  every earlier minor of the current major, so `v2.0.0` today. It started again with 2.0.0: a client
  written by a generator of 1.x does not compile against 2.0.0, and is
  [generated again](/guide/upgrading#to-2-0-0).
- **Generating again can change it.** A later generator reads later models. What it writes can
  differ in the ways a minor allows for a checked-in client, whatever the kind of the release.
  `--models-commit` generates from the models you had.
- **The same model and the same generator give the same bytes.** A later generator may write other
  bytes for the same model: other private helpers, another order, other doc comments, an `impl`
  that was derived and is written out. The public declarations are what is covered, not the text.

Generated code calls `aws.internal`. That namespace is kept for generated code, as this section
says, and for nothing else: [What is not covered](#not-covered).

**What generated code uses of the runtime only grows within a major version.** The functions and
types of `aws.internal` that a generator of this major has written a call to, the derive
attributes with their keys and values, the traits those derive, and the items of the support
namespaces that generated code names are append-only: a later generator may use something new,
which is added beside the old, and nothing an earlier generator used is renamed, removed or given
another signature before the next major. That is narrower than "support may change in a minor",
which holds for the rest. The rule is at the top of
<SourceLink path="api/generator-compat.txt" />. `check-generator-compat.sh` holds it on every
push, for the listed releases and for the commit under test: it builds that generator from its own
sources, generates 27 clients that between them reach every name generated code uses of the
runtime, 205 today, and type-checks them against the runtime of the checkout. A generator that
writes test layers writes those of the 27 as well, and their names count.

## Errors {#errors}

Every operation fails with `aws.Error` and nothing else. Its fields and the variants of
`aws.ErrorKind` are covered. The codes of the errors the library makes itself are the constants of
`aws.error`, and each says in its doc comment which promise it has:

| Promise | Meaning | In 2.0.0 |
|---|---|---|
| **Stable** | A program may react to it. For the whole of a major version the code keeps its value and its meaning, and the failure it names keeps this code | 16 codes: `Timeout`, `ConnectionError`, `Cancelled`, `ResponseTooLarge`, `ChecksumMismatch`, `ChecksumNotVerified`, `NoCredentials`, `NoToken`, `CredentialsChanged`, `NoRegion`, `StreamEnded`, `UploadCut`, `WaiterTimeout`, `WaiterFailed`, `Offline`, `NotProvided`. The 17 names 1.x gave [an error response without a code](/guide/errors#status-codes), `NotFound` and the others, are gone: such an error has no code |
| **Diagnostic** | It tells a person what went wrong, and a test what it provoked. A minor may rename it, split it or make the failure another code | The 50 others |

A new code may appear in a minor. [Errors](/guide/errors#codes-made-on-this-side) lists every
code with its promise.

`e.failed_as(code)` matches a code the client made, and `e.is(code)` a code of a service.

The codes of an error a service answers with are the service's own, and come from its model.
`aws.Error.message` and what `describe()` prints are for people: their text is not covered.

## Behaviour {#behaviour}

What the reference and the guide state as what a thing does is covered. What a program can only
observe is not.

**A default that follows the AWS SDKs may change in a minor**, when the SDKs change it, with a line
in the release notes. That is what makes it the SDKs' default. Today these are the defaults of
`aws.RetryPolicy` (three tries, 50 ms, a second after a throttling error, 20 seconds, a quota of 500), which checksum is computed
when none is named, when an answer is checked against a checksum, and the settings that
`aws.Config.from_env` reads the way the SDKs read them. A program that needs one of them to stay
names the value.

**A fix is not a break.** Where blood-aws did something else than the reference says, or else than
AWS accepts, a patch corrects it, and the release notes say what a program may notice. A fix for
a vulnerability may change behaviour that was covered, when the behaviour was the fault.

### Not specified {#unspecified}

These may change in any release:

- when a retry is made and how long a pause lasts, the costs of the retry quota, the constants of
  the adaptive limiter, how long a waiter sleeps;
- how long a discovered endpoint, an S3 Express session or the region of a bucket is remembered;
- which requests a layer makes of its own, how many and when: `DescribeEndpoints`, `CreateSession`,
  `HeadBucket`, and the requests the transfer manager turns one upload or download into;
- the request as it goes out: the order of headers and of query parameters, which optional headers
  are sent, the `User-Agent`, the order of members and the white space of a body, whether a member
  at its default is sent, the size of the pieces of a streamed body, whether a connection is used
  again;
- the text of `aws.Error.message` and of `aws.Error.describe()`, and the diagnostic codes;
- the limits built in: how much of an error body is kept, the size of a piece, how deep a
  document may nest, how long a message of an event stream may be. [Limits](/project/limits#readers)
  has today's values;
- what a reader does with an answer no service is meant to send, where no page says it. What
  the pages do say is covered: [a JSON member given twice](/project/limits#json-twice) and a union
  with more than one member set are refused, by every reader;
- which text a date in an answer may have beside the form of its member. That a date beyond what a
  timestamp holds [is refused](/project/limits#dates) is covered.

## When Blood moves {#blood}

Each release names one version of Blood, in <SourceLink path="workspace.blood" />, and is built
and tested with that one. 2.2.0 is written for Blood {{ $facts.blood_version }}. A release is
promised for the Blood it names and for no other.

<table>
  <thead><tr><th>Release</th><th>Written for</th><th>AWS Common Runtime</th></tr></thead>
  <tbody>
    <tr v-for="row in $facts.crt_releases.filter((r) => !r.pending && r.releases.some((v) => !v.startsWith('0.')))" :key="row.releases[0]">
      <td>{{ row.releases.filter((v) => !v.startsWith('0.')).join(', ') }}</td>
      <td>Blood {{ row.blood }}</td>
      <td><a href="#crt-releases">its {{ $word(row.libraries.length) }} pinned libraries</a></td>
    </tr>
  </tbody>
</table>

[The CRT](#crt-releases) has the same table from 0.1.0 on, with the libraries a release was built on.

1.2.0 is the first release that followed a Blood this way. Blood 0.0.24 began to refuse two lines
of the runtime, and 0.0.25 refuses them too, so neither takes a release before 1.2.0 back to
0.4.0, and 1.2.0 changed nothing that is declared: [From 1.1.0 to 1.2.0](/guide/upgrading#to-1-2-0).

1.7.0 is the second. Blood 0.0.26 moved its OTLP exporters into a package of their own and
renamed their types, which forced ten declarations of `aws.otlp` to change:
[From 1.6.0 to 1.7.0](/guide/upgrading#otlp-1-7-0) lists them with what to write instead.

Blood 0.0.27 is the third such move, in 1.8.0. It forced no declaration to
change: <SourceLink path="api/surface.txt" /> is the file of 1.7.1, and 1.8.0 adds no
feature. What it asks is of the project, and for one with telemetry of its manifest:
[From 1.7.1 to 1.8.0](/guide/upgrading#to-1-8-0) and
[Moving your project to Blood 0.0.27](/guide/your-project#blood-0-0-27).

Blood 0.0.28 is the fourth, in 1.8.1, and the first that asked nothing: no line of code
changed for it, comments aside, and a program changes its pin and its tag.
[From 1.8.0 to 1.8.1](/guide/upgrading#to-1-8-1). So 1.8.1 is a patch.
2.0.0 is written for the same Blood: its breaks are the library's own.

Blood 0.0.29 is the fifth, in 2.1.0. No declaration of the library changed for it. Blood changed some of its
own packages, so a program that uses `metrics` or `otel` directly can need a change:
[What Blood 0.0.29 changes](/guide/upgrading#blood-2-1-0).

Blood 0.0.30 is the sixth, in 2.2.0. No declaration of the library or of Blood's packages changed for it. On
arm64 it needs a newer Clang: [What Blood 0.0.30 changes](/guide/upgrading#blood-2-2-0). 2.2.0 is a minor
because it adds a field.

Blood is pre-alpha. A new version of it can refuse code the last one took.

- **A release of blood-aws follows a new version of Blood.** It is a minor when the new Blood
  asks for a change in a program's source or in its manifest, beyond the pin, and a patch
  when it asks for none.
- **Where the new Blood takes the same code**, nothing else changes, and the promise holds across
  the move.
- **Where the new Blood forces a change in what blood-aws declares**, that minor carries it, and
  the release notes list each forced change with what to write instead. A keyword or a reserved
  name that Blood adds can rename a generated field or type, and is listed the same way.
- **The release before it gets nothing more**: only the latest release is
  [maintained](#maintained). A program that stays on an older Blood stays on the release
  written for it.

How soon a release follows a new Blood is not promised. The project has one maintainer.

Blood could also give back what 1.0.0 had to write around.
[anomalyco/blood#7262](https://github.com/anomalyco/blood/issues/7262) asks for a form of
`std.Json` for a timestamp. Should Blood take it, generated clients would derive again what they
write out today, which changes their text and not their declarations.

This section goes away when Blood makes a promise of its own.

## Removals {#deprecation}

Blood {{ $facts.blood_version }} has no attribute that marks a declaration as deprecated, and no
alias that keeps an old name for a type. So:

- **Nothing that is covered is removed or renamed within a major version**, but for what a model
  or Blood forces.
- **A removal happens in a major version only**, and is announced before it, in the release notes
  of a minor of the major before.
- **An item that will go says so** in the first line of its doc comment, from that minor on, and
  keeps working as it did until the major.

Nothing is announced to go today.

**One removal did not follow these rules.** `scripts/add-client.sh` was covered from 1.0.0, and
this page said from 1.1.0 that it would stay through 1.x. 1.7.0 removed it, in a minor release
and without an announcement in the release before. [`baws add`](/reference/baws#add) does what
it did, and the project keeps one way to do it and not two. A script or a CI job that ran
`sh add-client.sh SERVICE [OPTIONS]` runs `baws add SERVICE [OPTIONS]`: the options and the exit
statuses are the generator's in both. Where the script built the generator of the project's
commit on every run, `baws add --build-generator` does the same, and
[`baws add` alone does it when it has to](/reference/baws#version-rule). `list` differs:
`baws list` prints the catalog of its own release, and says so when the project has another.
Nothing else that is covered was removed.

## Platforms {#platforms}

| Platform | | What CI does for it on every push |
|---|---|---|
| Linux x86-64 | Supported | Everything: the tests, the shim under sanitizers, every generated client, the examples against AWS Emulator, the archives, a program outside the workspace |
| Linux arm64 | Supported | Builds the CRT, type-checks, runs the tests, builds the examples, sends one request to the real Amazon SQS, builds and runs a program outside the workspace, generates a client into one, builds and installs the archive |
| macOS arm64 | Supported | The same as Linux arm64 |
| Windows x86-64 | Experimental | Builds the CRT, type-checks, runs the tests, builds the examples and sends the one request, inside a clone. A program outside a clone does not link there, which waits on Blood: [Limits](/project/limits#platform) |

**Supported** means that the checks of the table pass for a release before it is cut, and that a
failure on that platform is a bug of the release. It does not mean that the examples ran against
the emulator there, or that the shim ran under sanitizers there: both run on Linux x86-64 alone.
And on no platform does it mean that AWS itself accepted a request: the proof on AWS runs on
Linux x86-64, for what its parts call, and is no check of a release:
[Limits](/project/limits#not-verified).

**Experimental** means that it is built and tested as the table says, and that nothing is promised
for it. It may stop working in a minor.

A minor may add a platform. Only a major removes a supported one. Any other system or processor,
Linux with musl and macOS on x86-64 among them, is not supported.

## The CRT {#crt}

The AWS Common Runtime has no version number of its own. It is
{{ $word($facts.crt.length) }} C libraries that AWS releases one by one, and a release of blood-aws
targets one tag of each: it pins the tag and the commit, builds them with
{{ $facts.crt_since.patches }},
and is built and tested with that CRT and no other. {{ $facts.crt_since.newest }} targets these:

<table>
  <thead><tr><th>Library</th><th>Tag</th><th>Commit</th><th>Patches</th></tr></thead>
  <tbody>
    <tr v-for="lib in $facts.crt_released.libraries" :key="lib.name">
      <td><a :href="lib.repository" target="_blank" rel="noreferrer">{{ lib.name }}</a></td>
      <td><a :href="lib.url" target="_blank" rel="noreferrer"><code>{{ lib.tag }}</code></a></td>
      <td><a :href="lib.repository + '/commit/' + lib.commit" target="_blank" rel="noreferrer"><code>{{ lib.commit.slice(0, 12) }}</code></a></td>
      <td><span v-for="patch in lib.patches" :key="patch"><a :href="$facts.repository + '/blob/v' + $facts.crt_since.newest + '/' + patch" target="_blank" rel="noreferrer">{{ patch.split('/').pop() }}</a> </span></td>
    </tr>
  </tbody>
</table>

On Windows the CRT uses the system's own TLS and cryptography, so s2n-tls and AWS-LC are left out
there.

### The CRT of each release {#crt-releases}

<table>
  <thead><tr><th>Release</th><th>Blood</th><th>AWS Common Runtime</th></tr></thead>
  <tbody>
    <tr v-for="row in $facts.crt_releases" :key="row.releases[0] || 'next'">
      <td>{{ row.pending ? 'The next release (the main branch)' : row.releases.join(', ') }}</td>
      <td>{{ row.blood }}</td>
      <td>
        <template v-if="row.same_crt">The same CRT.</template>
        <template v-else-if="row.same">The same {{ $word(row.libraries.length) }} tags. {{ row.note_text }}</template>
        <template v-else>
          <span v-for="(lib, at) in row.libraries" :key="lib.name"><a :href="lib.url" target="_blank" rel="noreferrer">{{ lib.name }} {{ lib.tag }}</a>{{ lib.patches.length > 0 ? ' (patched)' : '' }}{{ at === row.libraries.length - 1 ? '. ' : ', ' }}</span>{{ row.note_text }}
        </template>
      </td>
    </tr>
  </tbody>
</table>

{{ $facts.crt_since.sentence }} The archives of releases with the same CRT were built from the
same sources in the same way.

The table is <SourceLink path="docs/data/crt-history.json" />, which is written when a version is
set and which the build of this site holds against the checkout:
[Releasing](/project/contributing#releasing). The authority for a release is its own tag:

- `scripts/build-crt.sh --pins`, in a clone at the tag, prints each library with its tag and its
  commit. It is the table at the top of <SourceLink path="scripts/build-crt.sh" />, and
  <SourceLink path="aws/crt/patches" /> holds the patches.
- Each archive says what it was built from in its `MANIFEST.txt`, in the lines `library:`, `patch:`
  and `build-script:`. Installed, it is `/usr/local/lib/blood-aws-crt/MANIFEST.txt`.

### What the promise says {#crt-promise}

- **Each release pins each library of the AWS Common Runtime** by its tag and its commit:
  `scripts/build-crt.sh --pins` prints them. A pin may move in any release, a patch included,
  which is how a fix in one of those libraries arrives. The release notes say so, and
  [the table above](#crt-releases) gets a row.
- **A release is promised with the CRT it pins**, built by `build-crt.sh` or installed from the
  archives of that release. One machine has one `/usr/local/lib/blood-aws-crt`: two projects on
  two releases share it, and whether the CRT of a later release serves an earlier one is not
  tested. Install the CRT of the release a project is on.
- **Each release carries the CRT as archives** for Linux x86-64 and arm64, macOS arm64 and Windows
  x86-64, with `SHA256SUMS` and an attestation of where each was built.
- **The archives of a release are never replaced.** A fault in one is fixed by a patch release
  with archives of its own. The sums a program recorded stay good.
- **One patch to aws-c-http is carried**, a check that is missing upstream:
  [Limits](/project/limits#http). It goes when a release of aws-c-http has the check.

### A CRT of your own {#crt-own}

"Targets" means built with and tested with. Nothing is tested with another tag of any of the
libraries, so the pinned ones are the only ones known to work, and the promise is made with them
alone.

- **Another tag may build and may work.** The binding is one C file compiled against the headers of
  the pinned tags, and nothing in the build refuses others. No one has tried them.
- **`baws doctor` reads the manifest of an installed archive**, and only that. One that names the
  release the project's binding is at settles it. One of another release is held against the pins
  of the release that `baws` is of: the libraries with their tags and commits, the patches with
  their SHA-256, and the SHA-256 of `build-crt.sh`. The same CRT under another number is a note,
  and another CRT is a finding that names the first thing that differs:
  [`baws doctor`](/reference/baws#doctor).
- **A CRT built on the machine has no manifest.** `doctor` notes that, and has nothing to hold its
  files against: it does not look into the libraries to tell their versions. What was built is then
  what `scripts/build-crt.sh --pins` printed in the checkout that built it.

## `baws` {#baws}

[`baws`](/reference/baws) was experimental in 1.1.0 and 1.2.0. From 1.3.0 its command line is
covered, as the generator's and the scripts' are. A script or a CI job written against the
`baws` of one release keeps working with the `baws` of every later release of the same major
version.

Covered:

- **The commands**: `add`, `list`, `doctor`, `crt install`, `crt verify`, `crt remove`,
  `lambda package`, `version` and `help`. None is removed or renamed.
- **Their options**, as [the page of `baws`](/reference/baws) documents them: the name of each,
  whether it takes a value, and what it means. None is removed or renamed, and none changes its
  meaning.
- **Their exit statuses**, as the same page documents them for each command. A status keeps the
  meaning it has.
- **That a release carries it.** Each release has `baws-<version>-linux-x86_64`, `-linux-arm64`,
  `-macos-arm64` and `-windows-x86_64.exe`, each with a line in `SHA256SUMS` and under the
  attestation of the release. `baws.exe` is a required file from 1.3.0: the release workflow
  signs and attaches nothing when one of the four cannot be built or does not run on a second
  machine. In 1.1.0 and 1.2.0 the one for Windows was best effort.

A minor may add a command, an option, and a finding of `baws doctor`. A patch fixes.

Not covered: what `baws` prints, which is for people, as for the scripts and the generator; the
bytes of the archive `baws lambda package` writes; the bootstraps and the formula, and what
`aws.codegen` declares for `baws`, which [What is not covered](#not-covered) lists. What is said
of `baws` [on Windows](/reference/baws#windows) and of a Mac with an Intel processor, for which no
release carries a `baws`, is as its page says: the promise adds no system.

## Support {#maintained}

**Only the latest release is maintained.**

**1.7.0 is the last feature release that is planned.** After it a release is upkeep: a minor
when a new Blood breaks source or when AWS's models bring something worth having, a patch for a
bug or for a new Blood that breaks nothing, and a new feature only when a user asks for one.
[After 1.7.0](/project/roadmap#after-1-7-0) says it in full. 1.7.1 was such a patch, and
1.8.0 is such a minor: it follows Blood to 0.0.27 and adds no feature. 1.8.1 is such a patch:
it follows Blood to 0.0.28, which breaks nothing. 2.0.0 is a major and no feature release: it takes back
what the library made up, and [breaks programs for it](/guide/upgrading#to-2-0-0). 1.x gets nothing more.
2.1.0 is a minor release. It follows Blood to 0.0.29, adds what four issues asked for and a few settings of the retries, and updates AWS's models, which
[changes two declarations of the generated client of Amazon Connect](/guide/upgrading#models-2-1-0).
2.2.0 is a minor release. It follows Blood to 0.0.30, adds a field to the API Gateway events, requires
`updateDescription` in a DocumentDB update, and updates AWS's models, which only adds.

- A fix goes into a new release on top of the latest one. No earlier release gets one, a security
  fix included, and there is no window during which an older line is kept.
- Moving up within a major is what the rest of this page is for.
- When a major is released, the major before it gets nothing more.
- Releases before 1.0.0 get nothing.

That is what one maintainer can keep.

## Security {#security}

- **Report a vulnerability in private**, through
  [the repository's security advisories](https://github.com/guizmaii-opensource/blood-aws/security/advisories/new),
  and not in an issue. <SourceLink path="SECURITY.md" /> says what is in scope.
- **A fix is a release on top of the latest one**, like any fix.
- **A fault in one of the CRT's libraries** is fixed by AWS. blood-aws then moves its pin, in a
  patch with new archives.

## What is not covered {#not-covered}

- **Support items.** An item of `aws` whose doc comment starts with `Support.`, every function of a
  type that is marked so, and the namespaces `aws.cbor`, `aws.checksum`, `aws.eventstream`,
  `aws.jmespath`, `aws.query`, `aws.rules`, `aws.sigv4` and `aws.xml`. They are the types the
  derivers and the generated code use, and what the layers hand to each other. They are
  documented, [in the reference](/reference/api/), and they work. They may change in a minor, and
  the release notes say so.
- **Members marked `Support.`** A field of a structure, a variant of an enum or an operation of a
  service whose own doc comment starts with `Support.` is out of the promise, in a type that is
  otherwise covered. In 1.0.0 these are `aws.Api.endpoint_params`, the fields `address`, `copy`,
  `session` and `bucket_region` of `aws.Request`, `aws.Call.begin_events`, `aws.Call.frame` and
  `aws.Signer.sign_event`. 1.4.0 adds `stream_open`, `stream_write` and `stream_close` of
  `aws.lambda_runtime.RuntimeApi`, which [`run_streaming`](/reference/lambda-runtime#streaming)
  calls. Each field has a default and each operation a body, so a literal and
  a layer leave them out, and a wrapping layer passes the operations on with `..`.
- **The functions of `aws.EventInput`, `aws.EventUnion` and `aws.RestOutput`.** The three traits
  are promised as bounds only: a program may name one where a signature asks for it
  (`aws.Duplex<I, O, E>`, `aws.Events<O, E>`, `aws.Upload<O>`), and gets its implementations from
  generated code. Their functions are marked `Support.`: do not call them, and do not implement
  the traits by hand.
- **`aws.internal`.** It is what generated code calls. Do not call it. One case makes a program
  do so: [a JSON structure with a timestamp that is declared by hand](/guide/handwritten-service#timestamps).
- **The rest of `aws.crt`**: everything but the four names [above](#covered).
- **The C side.** The symbols of `shim.c`, its functions and their arguments, which libraries of
  the CRT are linked, and the patch to one of them.
- **The exact bytes of generated code**, as [above](#generated-yours) says.
- **What a script or the generator prints.** Their names, options and exit statuses are covered
  for those [listed above](#covered). The text is for people.
- **The scripts for contributors**, the fuzzing and the three checks of this page among them, and
  the caches under `~/.cache/blood-aws`.
- **Of [`baws`](/reference/baws), what is not its command line.** Its commands, options and
  exit statuses are [covered from 1.3.0](#baws). What it prints is not, nor are the bytes of the
  archive that `baws lambda package` writes. Nor is what `aws.codegen` declares for it: `run_as`,
  `Front`, `RuntimeCheck`, `models_commit`, `client_note`, `ClientNote`, `generator_note` and
  `GeneratorNote`. Nor are the ways `baws` is installed: the bootstraps `scripts/install-baws.sh`
  and `scripts/install-baws.ps1`, and `scripts/brew-formula.sh` with the Homebrew formula it
  writes. They may change in a minor release. `install-crt.sh`, which `baws crt install` stands beside, is not affected: it is
  [covered](#covered) as before, and stays through 2.x. `add-client.sh` was
  [removed in 1.7.0](#deprecation).
- **The sampler of AWS X-Ray, package `aws.xray_sampler`.** <a id="xray-sampler"></a>*New in
  1.6.0, and experimental.* Nothing is promised for it: its
  declarations, the values of its constants and which requests a set of rules records may all
  change in a minor release, and the release notes say so. It is documented, tested and added
  with `baws add xray_sampler` like the covered packages, and its declarations are not in
  `api/surface.txt`. It was put outside the promise until it had met AWS X-Ray. In 1.7.0 it
  did, in the proof on AWS: X-Ray gave it the rules of an account and took its statistics, and
  in one run assigned one rule a quota, which the sampler took. The promise was not
  widened in 1.7.0: [Limits](/project/limits#telemetry). `aws.otel.start_decided`, which
  starts a span by a decision, takes no type of the sampler and is covered with `aws.otel`.
- **That a function runs on AWS Lambda.** <a id="lambda"></a>The promise for `aws.lambda_runtime`
  is the one for any package: a program that uses it keeps compiling, and what its reference says
  a declaration does, it still does. It is run under the emulator of the Lambda Runtime API
  that AWS publishes on every push, and ran on AWS Lambda in the proof of 1.7.0, on the day of
  a run: [A Lambda function](/guide/lambda). The promise
  does not say that Lambda takes the archive, starts the program or reads its answers as the
  emulator does. The event structures follow the events AWS documents: a member AWS adds is
  added in a minor release, with a default. One AWS stops sending stays: it is `.None` where it is an
  `Option`, and an event without it is refused where it is required.
- **The line a generated client records its generator in**, new in 1.1.0: the
  `// Generator: aws.codegen ...` comment in [`service.blood`](/reference/generated-packages).
  Neither its presence nor its format is covered. It is a comment: no program compiles
  differently for it.
- **The examples, the tests and `aws.conformance`.** `examples.Traced` is a layer of the examples.
- **The behaviours listed as [not specified](#unspecified).**
- **What Blood decides**: [When Blood moves](#blood).
- **What AWS does.** A promise that a program keeps compiling is not a promise that a service
  keeps answering as it did, and what AWS answered in the proof of 1.7.0 it answered on the day
  of a run: [Limits](/project/limits#not-verified).

## How the promise is checked {#checked}

| Check | Runs | What it holds |
|---|---|---|
| [`scripts/check-surface.sh`](/reference/scripts#check-surface) | In CI, on every push | The covered declarations of `aws`, `aws.crt`, `aws.s3transfer`, `aws.lambda_runtime`, `aws.otel`, `aws.metrics` and `aws.otlp` are those in `api/surface.txt`, with their modifiers, derived traits, implementations, defaults and the values of constants. A change to one fails the build until the file is changed with it, and the script says which kind of release the change needs. It also fails when a covered signature names a type that is not covered |
| [`scripts/check-generator-compat.sh`](/reference/scripts#check-generator-compat) | In CI, on every push | Clients written by the generator of the commit under test, and by those of the releases in `api/generator-compat.txt`, type-check against the runtime: 27 clients that reach every name generated code uses. And the clients checked in at each listed release differ from today's only as a release of that kind may. The list holds every earlier minor of the current major, `v2.0.0` today; the tag of each later minor is added in the change that sets the version after it |
| [`scripts/check-models-update.sh`](/reference/scripts#check-models-update) | In CI: through the check above and its own test on every push, and, from 1.7.0, over every client on a branch that moves the pinned models ([`scripts/watch-models.sh --verdict`](/reference/scripts#watch-models)) | Whether the update only adds, and so whether it may go in a patch. A line that changes or removes fails the branch until `api/models-accepted.txt` has it |
| The test of the names | In `blood test` | The rules that name generated code give the names they gave |
| [`scripts/check-consumer.sh`](/reference/scripts#check-consumer) | In CI, on Linux and macOS | A program outside the workspace that depends on the packages from Git is built and run |
| [`scripts/check-lambda.sh`](/reference/scripts#check-lambda), new in 1.3.0 | In CI, on Linux x86-64 and, from 1.5.0, on Linux arm64 | A function written with `aws.lambda_runtime` is packaged and answers under AWS's emulator of the Lambda Runtime API, for both processors; from 1.5.0 an extension beside it, on both machines. Not on AWS Lambda |

What these do not see:

- **Behaviour that no test states.** A break of it that gets through is a bug: report it, and a
  release restores what was promised.
- **The checked-in clients between two updates of the models.** `api/surface.txt` does not hold
  them. They change only when the pin moves or the generator does, and the first has its script.
  A change to the generator that changes a declaration of a client is seen in the diff of the
  checked-in code, by whoever reviews it.
- **A program that was written for the last release.** No check builds the examples of the last
  release against the new one.
