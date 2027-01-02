---
title: Roadmap
description: What 1.0.0 is and what it is not, what 1.1.0, 1.2.0, 1.3.0, 1.4.0, 1.5.0 and 1.6.0 add, what 1.7.0 brings, the last planned feature release, with the proof on AWS itself, what the patch release 1.7.1 fixes, 1.8.0 for Blood 0.0.27 and 1.8.1 for Blood 0.0.28, what 2.0.0 breaks and why, what 2.1.0 adds, on Blood 0.0.29, what 2.2.0 changes, on Blood 0.0.30, what follows them, what each release before held, and what remains - what no run on AWS has covered, and what waits on Blood and on aws-c-http.
---

# Roadmap

2.2.0 is the version these pages describe. 1.0.0 was the first that
[promises to keep programs compiling](/project/compatibility), 1.1.0 was the first minor
release under that promise, 1.2.0 is the one that follows Blood to 0.0.25, 1.3.0 adds a
runtime for AWS Lambda and a test layer for each client, 1.4.0 adds telemetry, more of
Lambda and newer models of AWS, 1.5.0 adds what 1.4.0 left: signing for Amazon CloudFront,
tokens for Amazon ElastiCache and Amazon MemoryDB, and the Lambda Extensions API, and 1.6.0 adds
the Lambda Telemetry API, metrics over OTLP, a sampler by the rules of AWS X-Ray and test
layers that script an upload. [1.7.0](#planned-1-7-0) follows Blood to 0.0.26 and is the release in
which the library was run against AWS itself. It is the last feature release that is planned:
[after it](#after-1-7-0) the library is kept up, not grown. [1.7.1](#released-1-7-1) is the
first release of that upkeep: a patch release, which fixes what a review of the code found
after 1.7.0 and adds nothing. [1.8.0](#released-1-8-0) is the second: a minor release that
follows Blood to 0.0.27, and adds nothing either. [1.8.1](#released-1-8-1) is the third: a
patch release that follows Blood to 0.0.28, which asks nothing of a program.
[2.0.0](#released-2-0-0) is a major release: it takes back every value the library made up, and breaks
programs for it. [2.1.0](#released-2-1-0) is a minor release: it adds what four
issues asked for, updates the models of AWS, and follows Blood to 0.0.29. [2.2.0](#released-2-2-0) is a
minor release: it adds one event field, makes one decoding rule stricter, and follows Blood to 0.0.30.
[What remains](#what-remains) says what separates blood-aws from an SDK you would run in production
without a second thought. Nothing to come has a date.

| Version | What it is about | Issue |
|---|---|---|
| 0.3.0 | Read a response as it arrives | <a :href="$facts.repository + '/issues/2'" target="_blank" rel="noreferrer">#2</a>, released |
| 0.4.0 | Send a stream, and speak HTTP/2 | <a :href="$facts.repository + '/issues/3'" target="_blank" rel="noreferrer">#3</a>, released, but for what is said [below](#streaming) |
| 0.5.0 | Typed errors, unions and defaults; the retry strategies of the SDKs, pagination and waiters; checksums and presigned URLs for Amazon S3; the endpoints of an account and endpoint discovery | <a :href="$facts.repository + '/issues/4'" target="_blank" rel="noreferrer">#4</a> and <a :href="$facts.repository + '/issues/5'" target="_blank" rel="noreferrer">#5</a>, and the parts of #6 and #7 named [below](#released-0-5-0). Released |
| 0.6.0 | Every feature that is left: the rest of Amazon S3 and of signing, the rest of credentials and of endpoints | <a :href="$facts.repository + '/issues/6'" target="_blank" rel="noreferrer">#6</a> and <a :href="$facts.repository + '/issues/7'" target="_blank" rel="noreferrer">#7</a>, but for the two items named [below](#released-0-6-0). Released |
| 0.7.0 | Distribution: every client one command away, the rule for versions, the CRT without building it by hand | <a :href="$facts.repository + '/issues/8'" target="_blank" rel="noreferrer">#8</a>, but for the two items named [below](#not-in-0-7-0). Released |
| 1.0.0 | The promise: a public API that was reviewed and is written down, a policy on what a version may change, fuzzing, and every protocol against AWS's emulator | <a :href="$facts.repository + '/issues/9'" target="_blank" rel="noreferrer">#9</a>, but for what is said [below](#not-in-1-0-0). Released |
| 1.1.0 | `baws`, the project's command-line tool, in every release and experimental; a generated client records its generator | Released. No program on 1.0.0 has anything to change: [below](#released-1-1-0) |
| 1.2.0 | Blood 0.0.25 | Released. A program moves to Blood 0.0.25 with it, and changes nothing else: [below](#released-1-2-0) |
| 1.3.0 | A Lambda runtime, a generated test layer for each client, tokens for a database, S3 presigned POST, and `baws` under the promise | <a :href="$facts.repository + '/issues/11'" target="_blank" rel="noreferrer">#11</a>, but for what moved to 1.4.0. Released. No program on 1.2.0 has anything to change: [below](#released-1-3-0) |
| 1.4.0 | Telemetry: a hook on every call, trace propagation, OpenTelemetry spans and metrics; more of Lambda: six more typed events and response streaming; the models of AWS of 23 December 2026 | <a :href="$facts.repository + '/issues/12'" target="_blank" rel="noreferrer">#12</a>, but for what moved to 1.5.0. Released. No program on 1.3.0 has anything to change, and an update of the models [changed seven declarations of generated clients](/guide/upgrading#models-1-4-0): [below](#released-1-4-0) |
| 1.5.0 | What 1.4.0 left: a signer for Amazon CloudFront, tokens for Amazon ElastiCache and Amazon MemoryDB, the Lambda Extensions API and seven more typed events, checks written in Blood, CI on arm64 | Released, but for what moved to 1.6.0. No program on 1.4.0 has anything to change: [below](#released-1-5-0) |
| 1.6.0 | The Lambda Telemetry and Logs APIs, the events that were left, test layers that script an upload, OpenTelemetry metrics over OTLP, X-Ray's sampling rules | Released, but for what moved to 1.7.0. No program on 1.5.0 has anything to change: [below](#released-1-6-0) |
| 1.7.0 | Blood 0.0.26; proof on AWS itself, and what its runs found put right; `scripts/add-client.sh` removed; the models of AWS of 28 December 2026. The last feature release that is planned | Released, but for the sampler of X-Ray, which stays experimental. Each part of the proof has passed on AWS, over three runs, and five of them again in a fourth. A program moves to Blood 0.0.26 with it: [below](#planned-1-7-0) |
| 1.7.1 | A patch release: what a review of the code found after 1.7.0, fixed. An upload after a write that failed, an internal extension of Lambda after `Connection: close`, which `Date` corrects the clock; the role that updated the stack of the proof on AWS removed from its template | Released. No public declaration added, changed or removed, and no program on 1.7.0 has anything to change. Nothing of it was run against AWS: [below](#released-1-7-1) |
| 1.8.0 | Blood 0.0.27, and nothing else: no feature. A minor release, since a new Blood asks something of a program's source or manifest | Released. No public declaration added, changed or removed. Most programs change the pin of Blood and the tag; one with telemetry changes its manifest and one line. Nothing of it was run against AWS: [below](#released-1-8-0) |
| 1.8.1 | Blood 0.0.28, and nothing else. A patch release, since this Blood asks nothing of a program's source or manifest | Released. No line of code changed, comments aside, and no public declaration added, changed or removed. A program changes the pin of Blood and the tag. Nothing of it was run against AWS: [below](#released-1-8-1) |
| 2.0.0 | Nothing made up: a value that is missing or wrong is told to the program or fails by name. A major release | Released. Programs change, and generate their own clients again: [From 1.x to 2.0.0](/guide/upgrading#to-2-0-0), and [below](#released-2-0-0) |
| 2.1.0 | More of what AWS sends a Lambda function, tumbling windows, retry settings from the environment, the models of AWS of 29 December 2026, and Blood 0.0.29. A minor release | Released. A program changes the pin of Blood and the tag, and [its code if it uses what Blood 0.0.29 changes](/guide/upgrading#blood-2-1-0). An update of the models [changed two declarations of the generated client of Amazon Connect](/guide/upgrading#models-2-1-0). [Sixteen of the seventeen parts of the proof](/project/aws-proof#ran-2-1-0) passed on AWS with its code, built with Blood 0.0.28: [From 2.0.0 to 2.1.0](/guide/upgrading#to-2-1-0), and [below](#released-2-1-0) |
| 2.2.0 | The payload format of API Gateway events, a DocumentDB update that has to have its description, the models of AWS of 30 December 2026, and Blood 0.0.30. A minor release | This release. A program changes the pin of Blood and the tag. Sixteen of the seventeen parts of [the proof on AWS](/project/aws-proof#ran-2-2-0) passed with its code: [From 2.1.0 to 2.2.0](/guide/upgrading#to-2-2-0), and [below](#released-2-2-0) |

The plan has fewer releases than it had. The issues were written when this work was planned as more
versions, and what was left moved up twice: 0.5.0 was released as one version where four were
planned, and 0.6.0 holds what issues #6 and #7 list, where each had a version of its own. An issue
may still carry an older number in its title. This page is the plan.

## 1.7.0 {#planned-1-7-0}

1.7.0 is the last feature release that is planned: [After 1.7.0](#after-1-7-0) says what
follows it. Nothing in it was to change a program on 1.6.0, and then Blood 0.0.26 arrived:
the first item is what following it costs. Each item says what came of it.

- **Blood 0.0.26, and a newer CRT.** Done. A program moves to Blood 0.0.26 with 1.7.0.
  Blood moved its OTLP exporters into a package of their own, so ten declarations of
  `aws.otlp` changed type, a project with telemetry changes its grants, and nothing else of
  the library changed: [From 1.6.0 to 1.7.0](/guide/upgrading#to-1-7-0). s2n-tls is v1.7.17
  and aws-c-http is v1.3.3: [the workflow that watches AWS's releases](/project/contributing)
  proposed both.

- **Proof on AWS itself.** Done for what its parts call, and said part by part. Through 1.6.0 no request of
  this library had been accepted by AWS with real credentials, no function or extension
  written with it had run on AWS Lambda, no telemetry of Lambda had reached it, and no token
  or signed URL it makes had been given to the service it is for: the project had no AWS
  account. It was planned for 1.5.0, as "a run on AWS Lambda itself", and then for 1.6.0.
  For 1.7.0 it was written, grew from ten parts to seventeen, and was run, in an account of
  the maintainer: a workflow that makes what it needs, asks it through the library and
  deletes it, with a CloudFormation template for the one role it assumes.
  [Proof on AWS itself](/project/aws-proof#ran) says in which run each part passed. Each of
  the seventeen has, over three runs of 29 December 2026 and not in one: ten in the first of
  them (a function and an extension on AWS Lambda, real events of ten sources, signing and
  presigned requests, the examples, a trace in AWS X-Ray, streams of events and HTTP/2,
  signed URLs of Amazon CloudFront, tokens for a cache and a database, a Multi-Region Access
  Point), and the other seven once what had failed was changed, in the library or in the
  proof (an application of functions that call AWS, credentials and their renewal, 300 MiB
  through Amazon S3, calls under load, one call to each of 377 services, a token for Amazon
  MemoryDB). A fourth run had five of the first ten pass again, on the code of the release.
  The runs found faults of the library, which 1.7.0 puts right
  ([what the parts found](/project/aws-proof#found)): a streamed upload with a checksum
  behind it that Amazon S3 refused, a function that calls AWS and could not start on Lambda
  when it was packaged on Ubuntu 24.04, a host name without an address reported as a
  connection that failed, and three things of credentials. What no part covers is still
  held against emulators and documentation alone: [Limits](/project/limits#not-verified).
- **`aws.xray_sampler` under the compatibility promise**, once it has met AWS X-Ray: once
  X-Ray has taken the statistics it writes and it has read the quotas X-Ray assigns. Not
  done. The first half happened: in the part `telemetry` of the proof, which passed, the
  sampler fetched the rules of the account and X-Ray took its statistics. The second is
  X-Ray's to choose, and a run passes without it: X-Ray assigned no quota in the first run,
  and on the run of 29 December 2026 in which the part passed it assigned one rule a quota,
  after which that rule no longer borrowed. That is one quota of one rule, whose size the
  log does not hold: it does not show that quotas are read as X-Ray means them.
  The package stays experimental,
  [outside the promise](/project/compatibility#xray-sampler).
- **`scripts/add-client.sh` is removed.** Done. [`baws add`](/reference/baws#add) does what
  the script did, and the project keeps one way to generate a client into a project without a
  clone, not two. The script was covered by the compatibility promise, so this is a removal
  the promise did not allow in a minor release:
  [Removals](/project/compatibility#deprecation) says so, and what to run instead.
- **Three things 1.6.0 named as not done, written for 1.7.0**, each small, and none of which
  has met AWS (no part of the proof runs the first two, and the third is asked of AWS Lambda
  as a question whose answer fails nothing):
  - **Metrics over OTLP as deltas.** `aws.otlp.Settings.from_env` reads
    `OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE` as the specification has it,
    `cumulative`, `delta` or `lowmemory`, and `Exporter.export_as` sends the one or the other:
    [Deltas](/guide/telemetry#otlp-deltas). The OpenTelemetry Collector takes them in CI. An
    exponential histogram is still refused, now by name and with the reason: the registry
    keeps no values to make one from.
  - **A function as an internal extension of itself.** `RuntimeApi.WithExtension` and
    `run_then` give a function time after its answer, with one task:
    [Work after the answer](/guide/lambda#after). AWS's emulator takes the registration.
  - **The Telemetry API over TCP.** `TelemetryOptions { protocol: .Tcp }`, with a bound on
    everything a stream can do: [Telemetry over TCP](/reference/lambda-runtime#telemetry-tcp).
    Tested against a server of the tests alone, since no released emulator sends telemetry.
- **The models of AWS of 28 December 2026.** Not in the plan: the daily job found them the
  day the release was prepared, and the update only adds. 458 services and 20,866
  operations, one service more (`kiro-admin`), and no checked-in client changed:
  [What stays](/guide/upgrading#stays-1-7-0).
- **What is still not done**, in [Limits](/project/limits#telemetry), and nothing of it is
  promised for 1.7.0: the sampling boost of a rule of X-Ray; for the metrics over OTLP,
  exemplars, exponential histograms and gRPC; and a structure for the event of a rule of AWS
  IoT, which is what the rule selects.

Not in the plan either, because it is done: **ECDSA keys for Amazon CloudFront**, which were to be
looked at "if CloudFront's documentation has them". It has them, and
[1.5.0 signs with a key of ECDSA on P-256](#released-1-5-0), beside RSA:
[The key](/guide/cloudfront#key).

## 2.2.0 {#released-2-2-0}

A minor release. It adds one field and makes one decoding rule stricter, both asked for in issues, and
follows Blood to 0.0.30. A correct program on 2.1.0 compiles without changes to its code.

- **Blood 0.0.30.** A program changes the pin of Blood with the tag. On arm64, Blood now needs a newer Clang:
  [What Blood 0.0.30 changes](/guide/upgrading#blood-2-2-0).
- **API Gateway events**: `ApiGatewayProxyRequest.version`
  (<a :href="$facts.repository + '/issues/44'" target="_blank" rel="noreferrer">#44</a>).
- **DocumentDB events**: an update without `updateDescription` fails to decode
  (<a :href="$facts.repository + '/issues/45'" target="_blank" rel="noreferrer">#45</a>).
- **The models of AWS of 30 December 2026.** Four models changed, none of a checked-in client, and the
  update only adds.
- **Two things behave differently**: [the list](/guide/upgrading#behaviour-2-2-0).
- **The proof on AWS**: [sixteen of its seventeen parts passed](/project/aws-proof#ran-2-2-0), one of them
  after a check was changed. `refresh` was not run, and no part tests the two event changes.

## 2.1.0 {#released-2-1-0}

A minor release. It adds what four issues asked for and a few settings of the retries, and follows
Blood to 0.0.29. Most programs on 2.0.0 have nothing to rewrite.

- **Blood 0.0.29.** A program changes the pin of Blood with the tag. No declaration of the library changed
  for it, but a program that uses Blood's `metrics` or `otel` directly can need a change:
  [What Blood 0.0.29 changes](/guide/upgrading#blood-2-1-0).
- **Lambda events**: client certificates of API Gateway
  (<a :href="$facts.repository + '/issues/31'" target="_blank" rel="noreferrer">#31</a>), the name of an EventBridge replay
  (<a :href="$facts.repository + '/issues/33'" target="_blank" rel="noreferrer">#33</a>), the data Amazon S3 adds for some operations
  (<a :href="$facts.repository + '/issues/37'" target="_blank" rel="noreferrer">#37</a>), and tumbling windows
  (<a :href="$facts.repository + '/issues/39'" target="_blank" rel="noreferrer">#39</a>).
- **Retries**: the policy of DynamoDB, `AWS_RETRY_MODE` and `AWS_MAX_ATTEMPTS`, each for a program that
  asks for it.
- **The models of AWS of 29 December 2026.** Seven models changed. Two declarations of Amazon Connect
  changed, and none of a checked-in client.
- **Seven things behave differently**: [the list](/guide/upgrading#behaviour-2-1-0).
- **It was run against AWS.** Sixteen of the seventeen parts of [the proof](/project/aws-proof#ran-2-1-0),
  all but `refresh`, passed with its code, in one run of 31 December 2026. That run was built with Blood 0.0.28,
  before the move to 0.0.29. No part tests what 2.1.0 adds:
  that is tested offline only.

## 2.0.0 {#released-2-0-0}

A major release, and no feature release. Up to 1.8.1 the library put something in the place of what was
not there: `""` for a member a service left out, a name for an error that had none, a status or a unit
nobody named. A program could not tell that from what AWS had said. 2.0.0 takes all of it back.

- **What it does follows a source.** The AWS SDK for Java v2 for the calls to AWS; Powertools for AWS
  Lambda, then the Lambda runtime for Rust, for a function. Where it differs on purpose, the page of the
  feature says so.
- **Every program on 1.x changes something.** A member of an answer is an `Option`, a required member of a
  request has no initial value, and a client in a project of your own is generated again.
- **Part of it the compiler does not show**: error codes, the pauses of the retries, the names of the
  attributes of a span. [What behaves differently](/guide/upgrading#behaviour-2-0-0) lists it.
- **Blood, the CRT and AWS's models are those of 1.8.1.**
- **It was run against AWS.** Sixteen of the seventeen parts of [the proof](/project/aws-proof#ran-2-0-0),
  all but `refresh`, passed with its code, over three runs of 31 December 2026 and not in one.

[From 1.x to 2.0.0](/guide/upgrading#to-2-0-0) has each change with what to write instead.

## 1.8.1 {#released-1-8-1}

A patch release of the [upkeep](#after-1-7-0), the kind that follows a Blood that breaks
nothing. It moves the library to Blood 0.0.28 and changes no line of code, comments aside:
1.7.0 remains the last feature release that is planned. No public declaration was added,
changed or removed: <SourceLink path="api/surface.txt" /> is the file of 1.7.1, which is that
of 1.7.0. The CRT and AWS's models are those of 1.7.0 too.

- **A program changes two things**: the pin of Blood (`blood toolchain use 0.0.28`) and the
  tag, then `blood pkg update`. That holds for a project with telemetry too: its manifest and
  its program stay as 1.8.0 has them.
- **Blood 0.0.28 removed two of its packages**, `crypto.openssl` and `tls.openssl`, for
  `crypto.awslc` and `tls.awslc`. The library uses none of them. A project that names one of
  the two for its own use changes that, as Blood's notes say.
- **1.8.0 was tried on Blood 0.0.28 as it is published.** A new project there fetches the
  tag `v1.8.0`, builds and runs, with the telemetry packages `baws add` adds and without.
- **Nothing of 1.8.1 was run against AWS.** It is tested offline, as 1.8.0 and 1.7.1 are:
  [the proof](/project/aws-proof#ran) ran the code of 1.7.0.

[From 1.8.0 to 1.8.1](/guide/upgrading#to-1-8-1) has the steps, and
[Moving your project to Blood 0.0.28](/guide/your-project#blood-0-0-28) what was tried.

## 1.8.0 {#released-1-8-0}

A minor release of the [upkeep](#after-1-7-0), the kind that follows a Blood that breaks
source. It moves the library to Blood 0.0.27 and adds no feature: 1.7.0 remains the last
feature release that is planned. No public declaration was added, changed or removed:
<SourceLink path="api/surface.txt" /> is the file of 1.7.1, which is that of 1.7.0. The CRT
and AWS's models are those of 1.7.0 too.

- **Most programs change two things**: the pin of Blood (`blood toolchain use 0.0.27`) and
  the tag, then `blood pkg update`. No code of the runtime, of the binding to the CRT, of the
  generator or of a generated client changed for Blood 0.0.27: comments only.
- **Two rules of Blood 0.0.27 may meet a program's own code.** A `fork` may not use
  `aws.crt.Live`, `aws.Call.Live` or `aws.Call.Retry` when the layer is provided inside the
  `scope` of the task, and a text that starts as a literal and is assigned later is owned.
- **A project with telemetry changes its manifest and one line.** Every grant names its
  `source`, Blood's `tls` becomes a dependency of the project in place of the grant on the way
  to it, and the program provides a layer of `tls.Tls` beside `http.ClientFetch`.
  `baws add otel` and `baws add otlp` write that.
- **Nothing of 1.8.0 was run against AWS.** It is tested offline, as 1.7.1 is:
  [the proof](/project/aws-proof#ran) ran the code of 1.7.0.

[From 1.7.1 to 1.8.0](/guide/upgrading#to-1-8-0) has each step, and
[Moving your project to Blood 0.0.27](/guide/your-project#blood-0-0-27) what Blood says
where a step is missing.

## 1.7.1 {#released-1-7-1}

A patch release, the first of the [upkeep](#after-1-7-0) 1.7.0 announced. After 1.7.0 the
code was read again, by five reviewers, and 1.7.1 fixes what they found. Nothing was found in
memory safety, in signing or in credentials. No public declaration was added, changed or
removed: <SourceLink path="api/surface.txt" /> is the file of 1.7.0. Blood is 0.0.26, the CRT
and AWS's models are those of 1.7.0, and a program on 1.7.0 changes its tag and nothing else:
[From 1.7.0 to 1.7.1](/guide/upgrading#to-1-7-1) has what behaves differently.

- **The library.** A `write` of a streamed upload that the transport failed
  [ends the upload](/guide/streams#refused-upload), where a program that wrote on could have an
  object stored with a piece missing or repeated; `aws.crt` closes the request such a write
  was for. Only [an HTTP date of a time a service can have](/guide/retries-logging#clock-skew)
  corrects the clock, and a correction that no longer holds is dropped. The message of an
  error whose body is not XML holds its first 4096 bytes. `IDPCommunicationError` of AWS STS
  is retried, as the AWS SDKs retry it. A URL that is presigned already is refused in any
  letter case of its parameters.
- **The Lambda runtime.** An [internal extension](/guide/lambda#after) whose registration
  Lambda answered with `Connection: close` goes on on a new connection, where it failed at its
  second invocation; `InvalidEvent` names what stopped the reading; a whole number written as
  `1.0` or `1.58E12` is read where an event has an integer.
- **`baws` and the scripts.** Scratch directories under a relative `TMPDIR`, what
  `baws crt verify` says when `gh` could not ask GitHub, a bound on what the glibc check of
  `baws lambda package --dynamic` reads.
- **The proof on AWS.** Its template no longer makes the role `blood-aws-proof-deployer`,
  with which a workflow updated the stack, and that workflow is gone: a review found that the
  role could give itself any policy. [The proof](/project/aws-proof#ran) was not run again:
  **nothing of 1.7.1 was run against AWS**, and its fixes are tested offline.

Not fixed, and written down under [Limits](/project/limits): the message of a service's
error that was parsed has no bound, a `binaryValue` of an SQS message attribute that is no
base64 is still refused, and the sampler of X-Ray stays experimental.

## After 1.7.0 {#after-1-7-0}

With 1.7.0 the library has the features it set out to have. No feature release is planned
after it. What follows is upkeep:

- **A minor release when a new Blood breaks source.** Blood is pre-alpha, and a new version of
  it can refuse code the last one took: [When Blood moves](/project/compatibility#blood). A job
  looks at Blood's releases once a day, and opens a pull request that makes the move to a
  newer one, for CI to try and a person to finish: [`watch-blood.sh`](/reference/scripts#watch-blood).
  [1.8.0](#released-1-8-0), for Blood 0.0.27, is the first such release. A new Blood that
  takes every program as it is gets a patch release: [1.8.1](#released-1-8-1), for Blood
  0.0.28.
- **A release when AWS's models bring something worth having.** A job looks at
  [AWS's models](https://github.com/aws/api-models-aws) once a day and opens a pull request that
  takes them, for a person to read and merge. Its CI is red when the update changes or removes
  something a program may name, until those lines are accepted, and the release is then a minor
  one: [`watch-models.sh`](/reference/scripts#watch-models).
- **A patch release for a bug**, and for a fix in the AWS Common Runtime. A job looks at the
  releases of the pinned C libraries once a day and opens a pull request that moves the pins,
  for a person to read and merge: [`watch-crt.sh`](/reference/scripts#watch-crt).
- **A new feature only when a user asks for one.** <a :href="$facts.repository + '/issues'" target="_blank" rel="noreferrer">An issue</a>
  is where to ask.

The upkeep is driven by those jobs and by Dependabot, which between them look every day at
what the repository pins: [Contributing](/project/contributing#blood-moves) has each. Four
more jobs keep the rest:

- [the tools the checks fetch at a pinned version](/project/contributing#tools-move) get a pull request when one has a newer release;
- [Dependabot's patch and minor updates](/project/contributing#dependabot-merges) are merged once their checks are green;
- [the proof on AWS](/project/contributing#proof-weekly) runs each week, once an account is set, and says in an issue when it failed;
- the links of the website are checked by every build, and those that leave it once a week.

None of them releases anything, and the only thing merged without a person is a patch or a
minor update of Dependabot.

The repository also looks after itself where nobody is watching: the schedules are
[kept switched on](/reference/scripts#keep-schedules), a run that failed for want of a runner
is [run again](/reference/scripts#rerun-unstarted), and a release is
[one button](/project/contributing#release-button), verified once it is published.

[Only the latest release is maintained](/project/compatibility#maintained), as before, and how
soon a release follows a bug, a new Blood or a request is not promised: the project has one
maintainer. [What remains](#what-remains) stays written down, so that a reader knows what is
missing.

## Released in 1.6.0 {#released-1-6-0}

1.6.0 changes nothing a program on 1.5.0 names in the hand-written packages:
<SourceLink path="api/surface.txt" /> has 460 lines more and none less or changed.
[From 1.5.0 to 1.6.0](/guide/upgrading#to-1-6-0) is the whole move, with
[what behaves differently](/guide/upgrading#behaviour-1-6-0) beside the library. It is written
for Blood 0.0.25, as 1.5.0 is, pins the models of AWS that 1.4.0 and 1.5.0 pin, and is built
on the CRT of 1.5.0 with the C file of 1.5.0. Each of its items was planned for it, but for
the two commands of `baws`.

- **The Lambda Telemetry API and the Logs API**, for an extension.
  [`TelemetryApi`](/guide/lambda#telemetry) subscribes to either, and its live layer listens for
  what Lambda sends while the extension waits for its events, and reads the events AWS documents
  into typed records. AWS's emulator takes the subscription and sends nothing, so a delivery
  has been read from a server of the tests alone, and **no telemetry of Lambda has reached this
  code**: [Limits](/project/limits#not-verified).
- **The triggers of an Amazon Cognito user pool that were left.** 1.5.0 reads seven: pre
  sign-up, post confirmation, pre and post authentication, pre token generation in its two
  forms, and custom message. The others (the three of a custom challenge, migrate user, the
  custom e-mail and SMS senders, inbound federation) have [structures](/guide/lambda#events-1-6-0)
  now, so every trigger AWS's guide lists has one.
- **Typed events for Amazon MQ, Amazon DocumentDB and AWS IoT**:
  [ActiveMQ and RabbitMQ, a change stream of DocumentDB, and the custom authorizer and the
  pre-provisioning hook of AWS IoT Core](/guide/lambda#events-1-6-0). A rule of AWS IoT with a
  Lambda action has no structure: its event is what the rule selects.
- **Generated test layers that script the operations whose request body is streamed.**
  Up to 1.5.0 the `_upload` form of an operation failed as `NotProvided` under a
  generated test layer, and a layer of the test's own answered it, with
  [`aws.Upload.discarding`](/guide/testing#upload-layer). The generated layer
  [scripts them now](/guide/testing#scripted-uploads): such an operation has an
  `aws.UploadScript`, which a test gives the output or the failure of each call, and which
  says afterwards what each upload was written, the first 16 MiB of a body and the count of
  all of it, with the input and the `aws.BodyOptions` of the call. It adds to the runtime
  and to the generated test layers and changes nothing a program names; a test layer
  generated before 1.6.0 still fails these operations as `NotProvided` until it is generated
  again.
- **OpenTelemetry metrics over OTLP.** A new package, `aws.otlp`, sends what the
  registry of `aws.metrics` holds to a collector over OTLP/HTTP, as protobuf or as JSON, by the
  `OTEL_EXPORTER_OTLP_*` variables: [Metrics over OTLP](/guide/telemetry#otlp-metrics). CI
  sends them to the OpenTelemetry Collector, which takes them and writes them out, and **no
  backend has stored or drawn them**. Cumulative sums, gauges and histograms; no deltas, no
  exemplars, no gRPC.
- **Sampling by the rules of AWS X-Ray.** A new package, `aws.xray_sampler`, fetches
  the sampling rules and the targets of X-Ray with the generated client, which is checked in as
  `aws.xray`, the thirteenth, and decides by them; `aws.otel.start_decided` starts a span by
  its decision: [Sampling by the rules of AWS X-Ray](/guide/telemetry#xray-sampling). It is
  held against the OpenTelemetry sampler for X-Ray, test by test, and **had not met X-Ray**
  when 1.6.0 was released: it did in [1.7.0](#planned-1-7-0), in part. The package
  is experimental, [outside the compatibility promise](/project/compatibility#xray-sampler).
  No sampling boost.
- **`baws add otlp` and `baws add xray_sampler`** add the two packages to a project, as
  `baws add otel` and `baws add metrics` add theirs: [the command](/reference/baws#add-telemetry).
- **`scripts/check-tools-port.sh` is gone**, with its step in CI. It held
  the four [tools written in Blood](/reference/scripts#tools) against the Python and the
  shell of 1.4.0 for one release, and 1.5.0 was that release.

What 1.6.0 leaves, of what was planned for it: proof on AWS itself, which needs an AWS
account. It is the first item of [1.7.0](#planned-1-7-0).

## Released in 1.5.0 {#released-1-5-0}

1.5.0 changes nothing a program on 1.4.0 names in the hand-written packages:
<SourceLink path="api/surface.txt" /> has 445 lines more and none less or changed.
[From 1.4.0 to 1.5.0](/guide/upgrading#to-1-5-0) is the whole move, with
[two things to read](/guide/upgrading#behaviour-1-5-0). It is written for Blood 0.0.25, as
1.4.0 is, and pins the models of AWS that 1.4.0 pins. Each of its items was planned for 1.4.0,
or before, but for the token of Amazon MemoryDB and the seven events.

- **A signer for Amazon CloudFront.**
  [`aws.cloudfront_signer`](/guide/cloudfront) makes signed URLs and signed cookies, with a
  canned or a custom policy, and `aws.crt.CloudFrontKey` signs them with a private key in
  PEM: RSA in PKCS#1 or PKCS#8, or ECDSA on P-256 in SEC 1 or PKCS#8, the two kinds of key
  CloudFront documents, over SHA-1 or, [when asked](/guide/cloudfront#hash), over SHA-256.
  That is one function more in [the C shim](/reference/shim), over aws-c-cal, since Blood's
  standard library has neither RSA nor ECDSA; it is the first change of that file since
  1.0.0, and [asks nothing of a program](/guide/upgrading#crt-1-5-0). With a key of RSA the
  URLs are byte for byte those of botocore's `CloudFrontSigner`; a signature of ECDSA is
  another each time, and is verified. A URL with a query parameter named as one of
  CloudFront's is refused, and so is a wildcard in the URL of a canned policy: two rules of
  the Developer Guide. **None had met CloudFront** in 1.5.0: a distribution took them in 1.7.0, in [the proof on AWS](/project/aws-proof#ran). Not in
  it: a key behind a passphrase, and [a policy without a resource](/guide/cloudfront#documented-not-made).
  It was planned for 1.3.0, and then for 1.4.0.
- **Tokens for Amazon ElastiCache.**
  [`aws.tokens.elasticache` and `aws.tokens.elasticache_serverless`](/guide/credentials#elasticache-tokens),
  made as those for a database are. They are the tokens the ElastiCache User Guide describes in
  [Authenticating with IAM](https://docs.aws.amazon.com/AmazonElastiCache/latest/dg/auth-iam.html),
  `ResourceType=ServerlessCache` for a serverless cache included, and the tests hold them byte
  for byte to what the Python sample of that page gives with botocore. **No cache had been
  given one** in 1.5.0: a serverless cache took one in 1.7.0, in [the proof on AWS](/project/aws-proof#ran). It was planned for 1.3.0, and then for 1.4.0.
- **A token for Amazon MemoryDB.**
  [`aws.tokens.memorydb`](/guide/credentials#memorydb-tokens): the token of ElastiCache for
  the service `memorydb`, as the two samples of the MemoryDB Developer Guide make it in
  [Authenticating with IAM](https://docs.aws.amazon.com/memorydb/latest/devguide/auth-iam.html). The tests hold it byte for byte to what the Python sample of
  that page gives with botocore, and to the signature the Java sample gave when it was run. **No cluster
  had been given one** in 1.5.0: a cluster took one in 1.7.0, in [the proof on AWS](/project/aws-proof#ran). It was not planned: it was added beside the tokens of ElastiCache.
- **`aws.Upload.discarding`.** An
  upload that takes and discards what is written, and answers with the output it was given:
  what a layer that stands in for a client
  [answers an `_upload` operation with](/guide/testing#upload-layer). The generated test
  layers of 1.5.0 do not script those operations: a layer of the test's own over one answers
  them, and [1.6.0](#released-1-6-0) has them scripted. It was planned for 1.4.0.
- **The Lambda Extensions API, and more typed events.**
  [`ExtensionsApi`](/guide/lambda#extensions) makes a Blood program an external extension, which
  registers, is told of invocations and of the shutdown, and reports a failure;
  `baws lambda package --extension` writes the layer. [Seven more
  sources](/guide/lambda#more-events) have typed events: the triggers of a Cognito user pool,
  CloudWatch Logs, Kafka, SES, a custom resource of CloudFormation, Data Firehose and a rotation
  of Secrets Manager. The extension ran under AWS's emulator on x86-64, and **nothing of it has
  run on AWS Lambda**. Left out: the Telemetry API and the Logs API, an internal extension, and
  the other triggers of Cognito.
- **A refusal seen under the bound.** For a function that asked for
  [the bound on a Runtime API that stalls](/reference/lambda-runtime#stall): an answer the
  Runtime API refuses early, on a connection it then neither reads nor closes, is the failure
  of its invocation when the bound runs out, where 1.4.0 ended the function as
  `RuntimeApiTimeout`. And after any early answer to a stream the connection is opened anew.
  [What behaves differently](/guide/upgrading#behaviour-1-5-0).
- **`baws add otel` and `baws add metrics`**, and a real Collector. The two commands write the
  grants Blood asks for and add [the telemetry packages](/reference/baws#add-telemetry) to a
  project. The check of the telemetry workspace sends the spans of the guide's program to the
  OpenTelemetry Collector, `otelcol` 0.167.0, and reads what it wrote out: **a real Collector
  takes the spans, and no tracing backend, no AWS X-Ray and no AWS service has.**
  [Limits](/project/limits#telemetry).
- **More of the repository's checks in Blood**, in place of the shell scripts, where Blood can do
  it. It was planned for 1.3.0, and then for 1.4.0. Four are, in a package of the workspace,
  [`aws.tools`](/reference/scripts#tools): the check of the public surface, the comparison of
  generated clients, the coverage of the generator check, and the table of the CRT that `baws`
  carries. The first three were Python, and the reader of Blood declarations they shared is Blood
  now, so no check behind the compatibility promise needs `python3`. Their scripts remain, and
  start the tools; for this release
  [a check](/reference/scripts#tools) held the tools against the Python of 1.4.0, byte
  for byte, and 1.6.0 removed it. [What stays in shell](/reference/scripts#tools) is said with them: what builds or
  installs the CRT, what people run before they have Blood, and the checks that only start
  programs and compare what they print.
- **A native arm64 leg in CI** for what a push ran for arm64 under QEMU alone: the Lambda
  function under AWS's emulator ([`scripts/check-lambda.sh`](/reference/scripts#check-lambda)).
  It was planned for 1.4.0. The job has two legs: the one on x86-64, which still runs the
  function for arm64 under QEMU, and one on `ubuntu-24.04-arm`, where the same script runs it as
  the machine does.
- **What AWS's documentation says, read and cited.** The statements about Amazon ElastiCache,
  Amazon RDS and Amazon CloudFront that were written from memory were held against AWS's
  guides on docs.aws.amazon.com, and the pages name the page each rests on.
- **Which CRT each release has, and why 1.4.0 counts fewer operations than 1.3.0**, written
  down: [the table of releases](/project/compatibility#crt-releases), from one checked-in
  file, and [the two services AWS took out of its models](/guide/upgrading#models-1-4-0).

What 1.5.0 leaves, of what was planned for it: a run on AWS Lambda itself, which needs an AWS
account. It was the first item of the plan for 1.6.0, with the rest of AWS, and is the first
of [1.7.0](#planned-1-7-0).

## Released in 1.4.0 {#released-1-4-0}

*Issue #12.* 1.4.0 changes nothing a program on 1.3.0 names in the hand-written packages:
<SourceLink path="api/surface.txt" /> has 311 lines more and none less or changed.
[From 1.3.0 to 1.4.0](/guide/upgrading#to-1-4-0) is the whole move, with
[three things to read](/guide/upgrading#behaviour-1-4-0). It is written for Blood 0.0.25, as
1.3.0 is.

- **Telemetry.** A service in the runtime, `aws.Telemetry`, that is told of the start and the end
  of each call and of each try of it, through two layers over `aws.Call` that a program
  provides: `Call.Observed` and `Call.Observed.Attempts`. A program that provides neither pays
  nothing. `Call.Traced` sends the trace a call belongs to: `traceparent` and `tracestate`,
  signed, and X-Ray's `X-Amzn-Trace-Id` when asked. [Telemetry](/guide/telemetry) is the guide.
- **`aws.otel` and `aws.metrics`.** Two packages written on Blood's own `otel` and `metrics`,
  in a second workspace, `telemetry/`, so that the root workspace still builds with nothing
  fetched: one CLIENT span for each call, named and attributed as the OpenTelemetry semantic
  conventions for AWS SDKs say, each try an event of it; and a histogram of durations with
  counters of tries and of errors. When 1.4.0 was released no span had reached an OpenTelemetry
  Collector: the tests are offline, and CI ran the guide's program against two local
  stand-ins. From [1.5.0](#released-1-5-0) the Collector takes the spans in CI, and **no
  tracing backend and no AWS X-Ray has**. [Limits](/project/limits#telemetry) says it in full.
- **More of Lambda.** Typed events for a REST API of API Gateway (payload format 1.0), an
  Application Load Balancer, Amazon SNS, DynamoDB Streams, Kinesis Data Streams and a job of S3
  Batch Operations, and the answers that report the failed items of a batch. An event with a
  `null` where its structure has a plain member is [read without that member](/guide/lambda#null)
  and no longer refused. [`run_streaming`](/guide/lambda#streaming) sends an answer as the
  function makes it, with the head of an HTTP answer for a function URL.
  `Context.trace_parent` reads the X-Ray header of an invocation. `RuntimeApi.Graceful.With`
  and `RuntimeApi.Live.Bounded` give up a Runtime API that
  [stalls](/reference/lambda-runtime#stall), for a function that asks for it. All of it was run under AWS's
  emulator, which hands a streamed answer over whole and says nothing of the trailers of a
  stream that failed. **None of it has run on AWS Lambda itself.**
- **The models of AWS of 23 December 2026.** 457 services and
  20,849 operations, each service generated with its test layer and
  type-checked. AWS took Amazon Lookout for Equipment and AWS Proton out of its models, and
  made `client_id` optional in three structures of Amazon Cognito user pools:
  [the seven lines](/guide/upgrading#models-1-4-0). The rest adds, 112 declarations, of which
  the checked-in clients have 46 instance types of Amazon EC2.
- **The release workflow writes the Homebrew formula into the tap**, once the files of a
  release are attached, and has Homebrew install it:
  [Releasing](/project/contributing#releasing), step 6. 1.4.0 is the first release it runs
  for: no rehearsal tries the push.

What 1.4.0 leaves, of what was planned for it: the signer for Amazon CloudFront, tokens for
Amazon ElastiCache, more of the repository's checks in Blood, and the Lambda Extensions API.
They are [in 1.5.0](#released-1-5-0).

## Released in 1.3.0 {#released-1-3-0}

*Issue #11.* 1.3.0 changes nothing a program on 1.2.0 names: <SourceLink path="api/surface.txt" />
has 213 lines more and none less or changed. [From 1.2.0 to 1.3.0](/guide/upgrading#to-1-3-0) is
the whole move. It is written for Blood 0.0.25, as 1.2.0 is.

- **A Lambda runtime.** The package [`aws.lambda_runtime`](/guide/lambda), to write an AWS Lambda
  function in Blood: the loop over Lambda's Runtime API, a handler that takes the event and
  answers, and failures reported as Lambda reads them. Typed events for an HTTP API of API
  Gateway (payload format 2.0), SQS, S3 notifications and EventBridge, and raw JSON or bytes for
  the rest. [`baws lambda package`](/reference/baws#lambda) writes the function as one program
  named `bootstrap`, in a zip: a program without a C library for a function that calls no service
  of AWS, and one linked to the machine's glibc for a function that links the CRT, which cannot
  be the former. An example function is run in CI under the emulator of the Runtime API that AWS
  publishes, on x86-64 and under QEMU on arm64. **It had not run on AWS Lambda itself** in 1.3.0: it did in 1.7.0, in [the proof on AWS](/project/aws-proof#ran). Not in it: a REST API (payload format 1.0) and the other sources,
  response streaming, and the Extensions API.
- **A generated test layer for each client.** A second layer, where a test scripts the answers
  and reads what was asked: `Sqs.Test` beside `Sqs.Live`, over `aws.Script`.
  [The test layer of a client](/guide/testing#test-layer) is the guide. `--test` on `baws add`, on
  `aws.codegen add` and on `scripts/generate.sh` writes it. The checked-in clients have theirs as
  packages of their own (`aws.sqstest`), Amazon EC2 excepted: its layer alone triples the time of
  a cold check, and `baws add ec2 --test` writes it into a project that wants it.
- **Tokens for a database.** `aws.tokens.rds`, `aws.tokens.dsql` and `aws.tokens.dsql_admin` sign
  the token Amazon RDS and Aurora DSQL take for a password:
  [A token for a database](/guide/credentials#database-tokens). Their tests hold botocore's
  expected signatures.
- **S3 presigned POST.** `aws.s3.presign.post_object` signs the form of an upload from a browser:
  [An upload from a browser](/guide/s3#presigned-post).
- **`baws` is under the compatibility promise**, and no longer experimental: its commands, its
  options and its exit statuses, as [its page](/reference/baws) documents them.
  [What the promise covers](/project/compatibility#baws) says it exactly. `baws.exe` is a required
  file of a release: the release workflow ends without signing anything when it cannot be built
  or does not run.
- **Upkeep.** A [dry run of the release workflow](/project/contributing#release-crt), started by
  hand on a branch, builds and checks what a release builds and publishes nothing. A workflow
  looks every day at AWS's models and keeps one issue open with what a newer commit would do to
  the checked-in clients: [`watch-models.sh`](/reference/scripts#watch-models).

What 1.3.0 leaves, of what issue #11 listed: the signer for Amazon CloudFront, tokens for Amazon
ElastiCache, and more of the repository's checks in Blood. They were planned for 1.4.0, and are [in 1.5.0](#released-1-5-0).
And no release carries a `baws` for a Mac with an Intel processor: Blood has no toolchain for
that system.

## Released in 1.2.0 {#released-1-2-0}

1.2.0 is written for Blood 0.0.25, and that is all of it. Since 0.0.24 Blood no longer lets an
owning part be taken out of a borrowed value, and refuses two lines of the runtime that did so, in
`aws/duplex.blood`. So neither 0.0.24 nor 0.0.25 takes a release from 0.4.0 to 1.1.0, and
[a release that follows Blood is a minor](/project/compatibility#blood).

- **Nothing that is declared changed.** `api/surface.txt` is the file of 1.0.0. The generator
  writes the checked-in clients as it did, but for the line that records it. Clients written by
  the generators of 1.0.0 and 1.1.0 compile against this runtime.
- **The CRT is the one of 1.1.0**: its libraries, their pins, the patch and the C file.
- **A program moves to Blood 0.0.25 and to 1.2.0 at once**:
  [From 1.1.0 to 1.2.0](/guide/upgrading#to-1-2-0). Its own code may meet the rule that stopped
  the runtime, and that page shows what to write.
- **No `baws` for a Mac with an Intel processor, and none can be built there.** Blood has no
  toolchain for that system. The pages, the bootstrap and the Homebrew formula said to build it
  from source; they say what is true now, and `scripts/install-baws.sh` ends there with status 3.

What 1.2.0 leaves is what 1.1.0 left, and [what Blood 0.0.24 and 0.0.25 did not change](/research#what-blood-0-0-25-changed).

## Released in 1.1.0 {#released-1-1-0}

1.1.0 changes nothing a program on 1.0.0 names: the public declarations of the runtime are those
of 1.0.0, and the checked-in clients declare what they declared.
[From 1.0.0 to 1.1.0](/guide/upgrading#to-1-1-0) is the whole move.

- **[`baws`](/reference/baws).** One program for a project outside this repository: `baws add`
  generates the client of a service without building a generator first, `baws list` reads the
  catalog, `baws doctor` checks what the project needs on its machine and ends each finding with
  the command that mends it, and `baws crt install`, `crt verify` and `crt remove` do what the
  prebuilt modes of `scripts/install-crt.sh` do. A release carries it for Linux x86-64 and arm64,
  macOS arm64 and Windows x86-64, in the same `SHA256SUMS` and under the same attestation as the
  archives of the CRT. On Linux it is one static file, and the same bytes at each build.
  [Three ways to get it](/reference/baws#install): the bootstrap of the release, Homebrew, and
  from source.
- **It was experimental.** `baws`, its bootstraps and its formula were
  [outside the promise](/project/compatibility#not-covered) in 1.1.0. The scripts it stands
  beside are covered as before.
- **A generated client records its generator**: one comment line in `service.blood`, with the
  release of the generator and the commit of AWS's models its model was held against.
  `baws doctor` reads it.
- **The generators of 1.0.0 and 1.1.0 are held against every later runtime.**
  `api/generator-compat.txt` lists `v1.0.0`, `v1.1.0`, `v1.2.0`, `v1.3.0`, `v1.4.0`, `v1.5.0` and `v1.6.0`, and CI builds clients with the generator
  of each against the runtime of each push.

What 1.1.0 left, for `baws`: the program for Windows was best effort in a release, no release
carries one for a Mac with an Intel processor, and it was experimental:
[1.3.0](#released-1-3-0) brought it under the promise and made `baws.exe` a required file. And the Blood that builds it is pinned by the SHA-256 of its
archives, in the commit of the tag, and [not proven further](/reference/baws#install): Blood's
releases carry no attestation to ask. Everything under
[What remains](#what-remains) is as 1.0.0 left it.

## Released in 1.0.0 {#before-1-0-0}

*Issue #9.* 1.0.0 adds no feature. It is what a promise takes, and the breaking changes that had
to come before one.

### What it is {#in-1-0-0}

- **A written promise.** [Compatibility](/project/compatibility) says which declarations are
  covered, what a patch, a minor and a major version may change, what an update of AWS's models
  may change, what happens when Blood moves, which platforms are supported, and that only the
  latest release is maintained. <SourceLink path="SECURITY.md" /> says where to report a
  vulnerability.
- **Three checks that hold the library to it.** The covered declarations are written down in
  `api/surface.txt`, and CI fails when the sources and the file differ. CI type-checks clients
  written by the generators of earlier releases of the major against the runtime: the list of
  those releases holds `v1.0.0` since the change that followed the release, and `v1.1.0` since
  the one that followed 1.1.0. And a script says whether an
  update of the models only adds. [What is tested](/project/testing) has each.
- **A reviewed public API.** What is covered and what is support is marked in the source. The
  names that were wrong are put right: `new` and `from_` for `of`, one retry layer under the short
  name, and 599 generated names, `etag` for `e_tag` among them. The error codes the library makes are
  constants of one namespace, `aws.error`, fifteen of them stable. Every generated operation has
  a body, so a fake writes the operations it uses and a patch release can add one.
- **What an instant is**, which was open since 0.6.0: a timestamp is Blood's own
  `std.time.Timestamp`. It is still a number of nanoseconds and still reaches
  [from 1677 to 2262](/project/limits#dates). What that costs is in
  [Limits](/project/limits#timestamps).
- **Fuzzing of everything that reads bytes from a service**: 28 targets, in `blood test` from a
  fixed seed and for as long as asked with `scripts/fuzz.sh`, three of them against decoders
  written apart from the library. [What is tested](/project/testing#fuzzing) says what they found.
  Left: the C side is not fuzzed.
- **Every protocol against AWS Emulator.** The emulator stands in for AWS as the proof for 1.0.0.
  CI calls generated pages and waiters there in each of the seven protocols, a client generated on
  the spot, the checksums and the presigned URLs of Amazon S3, Lambda with an answer in events
  and a throttled call that is retried, credentials of STS, and 21 requests that have to be
  refused or accepted by their signature. [What is tested](/project/testing#matrix) has the list,
  and [what the emulator cannot serve](/project/testing#emulator-cannot).

Code written for 0.7.0 needs changes: [Upgrading from 0.7 to 1.0](/guide/upgrading#to-1-0-0).

### What it is not {#not-in-1-0-0}

Three things the plan for 1.0.0 named are not in it. Each is said plainly on
[Limits](/project/limits).

- **A signed request accepted by AWS itself.** At 1.0.0 it had never happened: the project had no
  credentials. The decision for 1.0.0 was that the emulator stands in. An emulator is not AWS:
  see [below](#real-aws), which says what 1.7.0 changed.
- **A program that has run on it for a while.** None is known to. What the repository has is
  [a run under load](/project/testing#load), in CI: 64 tasks at once for some minutes against the
  emulator, every answer checked, with memory and descriptors watched. That is minutes on one
  machine beside an emulator, not weeks against AWS.
- **A call that goes both ways, answered by a service.** The emulator has no HTTP/2: see
  [the other half of streaming](#streaming). Amazon Transcribe answered one in 1.7.0.

And two that were planned for 0.7.0 still wait on others: [Windows](#windows) and
[aws-c-http](#aws-c-http).

## Done so far

Every protocol of AWS's models: the awsJson protocols, restJson1, restXml with Amazon S3, awsQuery,
ec2Query and rpcv2Cbor; idempotency tokens; endpoint rules; bearer tokens and operations without a
signature; answers [read as they arrive](/guide/streams), a body of any size and a stream of events;
request bodies [written piece by piece](/guide/streams#uploads), and
[calls that go both ways](/guide/streams#duplex) over HTTP/2; everything 0.5.0, 0.6.0 and 0.7.0 hold,
[below](#released-0-5-0); CI; the runs against AWS's own emulator, where the examples speak each
protocol; a client generated for {{ $n($t.generated_services) }} of {{ $n($t.services) }} services,
with every operation: {{ $n($t.generated_operations) }} of {{ $n($t.operations) }}. The last one, a
call that goes both ways of SageMaker Runtime HTTP/2, came after 0.7.0, with
[members of events that travel as headers](/guide/streams#event-headers).

## Released in 0.5.0 {#released-0-5-0}

0.5.0 holds what was planned for four versions. Each part is done, and each leaves something, which
[Limits](/project/limits) has in full. None of it had met AWS then: [Limits](/project/limits#not-verified) says what has since. The names are those of today: 1.0.0
[renamed some](/guide/upgrading#to-1-0-0).

### Typed errors, unions and defaults {#typed-errors-unions-and-defaults}

- **[The defaults of the models](/project/limits#defaults).** A required member whose model
  gives it a default other than the zero value started at that default. 2.0.0 took this back: a
  default of the model is neither sent nor read into an answer.
- **[NaN and the infinities in a JSON body](/project/limits#floats)**, written and read as
  the strings Smithy names them by.
- **[Unions](/project/limits#unions).** A union is an `enum` with one variant for each member,
  in the seven protocols and in the streams of events, read and sent:
  {{ $n($t.unions) }} unions in {{ $t.services_with_unions }} services. A member this client does not
  know is read as `Unknown`, with its name, in an `aws.UnknownMember` since 1.0.0. Left: its content is not kept, so it cannot be written
  back. An event this client does not know was passed over until 2.0.0, which hands it over as
  `Unknown` too. Code that builds or reads a
  union changes: see [Upgrading from 0.4.0](/guide/upgrading#unions-0-5).
- **[The errors of a model](/project/limits#errors), with their members**, in another form than
  planned. Each generated package has an enum of the errors its model names, each variant
  with the structure of its error, and `error.of(e)`, which reads the members from the response
  the error came with: {{ $n($t.modeled_errors) }} errors in
  {{ $t.services_with_modeled_errors }} services. Every operation still fails with one
  `aws.Error`, and no calling code changes. Left: a `fails` row for each operation, which
  [Blood 0.0.25 does not take](/project/limits#errors-rows), and the error members that travel in
  a header of an awsJson or rpcv2Cbor answer.

### Retries, pagination and waiters {#retries-pagination-and-waiters}

- **[The retry strategies of the SDKs](/guide/retries-logging).** The standard one has a pause
  with full jitter, honours the pause a service asks for, and draws on a retry quota of 500 tokens for
  each service. It was `aws.Call.Retry.Standard` and is `aws.Call.Retry` since 1.0.0.
  `aws.Call.Retry.Adaptive` adds a limit on the rate of sending to a service that throttles. Its
  constants were written from memory until 2.0.0, which takes them, and every other number of the
  retries, from the source of the AWS SDK for Java v2.
- **[What a model marks retryable](/guide/retries-logging#model-marks).** The generator
  reads the trait `smithy.api#retryable`: 276 errors in 125 services, 81 of them as throttling.
  An error with such a code is retried whatever its status, and one marked as throttling slows
  `aws.Call.Retry.Adaptive` down. 27 errors in 21 services were not retried before. Left: no
  test has seen a service send one.
- **[An error S3 sends after answering 200](/guide/retries-logging#late-errors)** is sent
  again by every retry layer when its code is a retryable one. Left:
  no test has seen S3 itself answer so.
- **[The pages of a paginated operation](/guide/pagination-concurrency#pages).** Each
  generated package has a function for each paginated operation of its model, which gives the
  next page or nothing after the last: {{ $n($t.generated_pages) }} of
  {{ $n($t.paginated_operations) }} operations, in {{ $t.services_with_pages }} packages. Left:
  no function gives the items of all pages one at a time. The functions of seven operations are
  called by a test, against a fake, and since 1.0.0 those of ten by the examples against AWS
  Emulator. The others are type-checked.
- **[Waiters](/guide/pagination-concurrency#waiters).** Each generated package has a
  function for each waiter of its model, which calls the operation until an acceptor of the model
  says success or failure, pausing as Smithy has it: {{ $n($t.generated_waiters) }} of
  {{ $n($t.waiters) }} waiters, on {{ $n($t.generated_waited_operations) }} operations, in
  {{ $t.services_with_waiters }} packages. Their paths are JMESPath, read by an evaluator in
  Blood of the forms the models use. Left: ten waiters are called by a test, against a fake,
  and since 1.0.0 fourteen by the examples against AWS Emulator. The others are type-checked.
  [Limits](/project/limits#pagination) has the rest.

### Checksums and presigned URLs {#s3-and-signing}

- **[Flexible checksums](/guide/s3#checksums).** A request whose body is at hand carries a
  CRC32, or the checksum of the algorithm it names: CRC32, CRC32C, CRC64NVME, SHA-1, SHA-256 or
  SHA-512, computed in Blood. An operation that requires a checksum is sent a CRC32 where 0.4.0
  sent `Content-MD5`. An answer that states a checksum is checked against its body: a whole one
  inside `aws.Call.Live`, where a retry layer sends the call again after a mismatch, and a streamed
  one at its end. `aws.Config.request_checksums` and `response_checksums` turn the defaults off.
  Left in 0.5.0: a checksum in a trailer, which [came with 0.6.0](#released-0-6-0), and the default
  puts new headers on `PutObject`, `UploadPart` and `GetObject`, which a store that speaks S3's
  protocol may refuse.
- **[Presigned URLs](/guide/s3#presigned), for Amazon S3.** `aws.s3.presign` has a function
  for each operation of S3 but the one that answers with events, and `aws.Call.presign` takes a
  request written by hand. The signatures are those of the example in the Amazon S3 API reference,
  of eleven `query-*` vectors of aws-c-auth and of URLs signed by botocore. The examples send a
  presigned `PUT` and `GET` to AWS Emulator in CI. Left in 0.5.0: the operations that take a
  presigned URL of themselves, which [came with 0.6.0](#released-0-6-0).

### Endpoints {#endpoints-and-credentials}

- **[A cache of rule sets](/guide/endpoints#cost).** `aws.Call.Live` parses the rule set of a
  service once and keeps it. Left: no resolved endpoint is kept, and `aws.Config.target` and
  `aws.rules.resolve`, which do not use the cache, parse for every call more slowly than before.
- **[The account of the credentials](/guide/endpoints#account)** as a parameter of the rules,
  with `aws.Config.account_id_endpoint_mode`, for the endpoints per account of DynamoDB, DynamoDB
  Streams, EventBridgeV2 and Kinesis. Left: with `aws.crt.Live` it costs a second resolution of the
  credentials for each call to one of them, the account has come out of the CRT's chain from
  `AWS_ACCOUNT_ID` only, and no call has been sent to such an endpoint.
- **[`smithy.rules#operationContextParams`](/guide/endpoints#request)**, for the five
  operations of DynamoDB that have them.
- **[Endpoint discovery](/guide/endpoints#discovery) where a model requires it**, for the
  {{ $n($t.discovered_operations) }} operations of {{ $list($t.services_with_discovered) }}: the
  layer `aws.Call.Discovery` asks `DescribeEndpoints`, keeps the answer for as long as it says, and
  sends the call there. Without the layer such an operation is refused before it is sent. Left:
  what Timestream really answers has not been seen.

### What the reviews found

Each of the four parts was reviewed independently before the release, and what the reviews found
was fixed. Among it:

- the pages of an operation whose answer has `IsTruncated` went on past a page that said false.
  S3 `ListParts` names a marker on its last page too, and its pages never ended. They now end
  there, for 53 operations of IAM, CloudFront, Route 53 and S3. (Since 2.0.0 the flag decides for
  [the operations of a table](/guide/pagination-concurrency#pages), the AWS SDK for Java's);
- the adaptive limiter took a token that was not there, and slept in one piece for a time worked
  out once. It now takes a token only when one is there, and sleeps in slices of at most
  `max_delay_ms`. Each sleep is bounded, the wait in all is not;
- a waiter trapped on a wait too long to count in milliseconds. A wait is now taken as at most
  1,000,000,000 seconds, some thirty years, and the pause is worked out safely for any input;
- a JMESPath expression nested deep enough overflowed the stack. One deeper than 64 is refused;
- the retry layers of the SDKs' strategies copied the request for every try and added their two `amz-sdk-*` headers
  to those it had. They copy it once, and set the two headers by name;
- an error document after a 200 was missed behind a byte-order mark or a comment. Both are
  passed over now, like the XML declaration;
- a presigned upload carried the checksum of a body nobody would send. A presigned request now
  carries what its input states in headers and nothing computed from a body;
- an operation that requires a checksum was sent `Content-MD5`, where the AWS SDKs send a CRC32.
  It is sent a CRC32;
- a whole answer with the wrong checksum was marked retryable and never retried. It is now checked
  beneath the retry layers, which send the call again;
- a range of an object was held against the checksum of the whole object. A range is not checked,
  and a read of a range asks for no checksum;
- an address a discovery gave was used as it came, with whatever scheme, port or path it named. It
  is taken as a host name and called over HTTPS, and it is kept for the caller it was found for;
- a full cache of rule sets was emptied, so a program with more than 64 services parsed every rule
  set again and again. A new rule set now takes one place;
- asking for the account of the credentials copied the secret key into Blood memory. The account
  and the access key id are read without it.

## Released in 0.6.0 {#released-0-6-0}

0.6.0 holds what issues #6 and #7 list: the rest of Amazon S3 and of signing, and the rest of
credentials and of endpoints. Every item of the two lists is in it but two, which are named at the
end of this section. None of it had met AWS then, and
[Limits](/project/limits#met) says what has met AWS Emulator, what has met AWS since, and what has met nothing.

### Amazon S3 and signing {#s3-and-signing-0-6-0}

- **[A checksum in a trailer](/guide/s3#trailer-checksums)** behind a body that is
  [written piece by piece](/guide/streams#uploads): the body goes out `aws-chunked` over TLS and
  ends with a CRC32, or with the checksum of the algorithm the caller names. Left: over plain
  HTTP, and behind a signed payload, no checksum follows the body.
- **[The presigned URL of a copy from another region](/guide/calling-services#presigned-copies)**,
  filled in for the ten operations of EC2, RDS, Neptune and DocumentDB that take a presigned URL
  of themselves.
- **[SigV4A](/guide/endpoints#sigv4a)**, signed by the CRT, for an endpoint that offers nothing
  else, and since 2.0.0 for one that offers it first: a Multi-Region Access Point of Amazon S3, a global endpoint of EventBridge and
  CloudFront KeyValueStore. Left: `aws.Signer.SigV4`, the signer in Blood, refuses such a call as
  `NoSigV4A`.
- **[S3 Express session authentication](/guide/s3#directory-buckets)** for directory buckets: the
  layer `aws.Call.S3Express` asks `CreateSession`, keeps the session and signs with it, and
  presigns with it.
- **[A transfer manager for Amazon S3](/guide/s3#transfer-manager)**, the package
  `aws.s3transfer`: an upload in parts and a download in ranges, several at once. Left: it
  resumes nothing, copies no directory and reports no progress.
- **[A redirect to the region of a bucket](/guide/s3#region-redirect)**: the layer
  `aws.Call.S3Redirect` sends a call that Amazon S3 refuses for the wrong region once more, to
  the region the answer names when it is one of the partition of the settings, and remembers the
  region once Amazon S3 has answered there. Left: it is a layer a program adds, where the AWS
  SDKs follow by themselves, and a streamed upload is not sent again.

### Credentials and endpoints {#credentials-and-endpoints-0-6-0}

- **[The endpoint settings of Amazon S3 and of STS](/guide/endpoints#s3-settings)**: Transfer
  Acceleration, the addressing style, the region of an ARN, a switch for Multi-Region Access
  Points, and regional or legacy endpoints. Access points on Outposts are reached by their ARN.
- **[SSO and `aws login` profiles](/guide/credentials#sso)** in the default chain of
  `aws.crt.Live`, with the token of an IAM Identity Center session renewed where it can be. Left:
  `role_arn` over a `source_profile` that signs in through IAM Identity Center
  [is not followed](/guide/credentials#sso-not-supported).
- **[A source of bearer tokens that renews them](/guide/credentials#token-provider)**:
  `aws.TokenProvider`, and the layer `aws.Call.Bearer.WithProvider`.
- **[The Outposts ARNs of Amazon S3 Control](/guide/endpoints#s3-control)**, with `aws.s3control`
  as the twelfth checked-in client. Left: it does not fill the account of a call from the ARN.
- **[Endpoint discovery where a model allows it](/guide/endpoints#discovery-settings)** and does
  not require it, which is 46 operations of DynamoDB: `aws.Config.endpoint_discovery`, read from
  `AWS_ENDPOINT_DISCOVERY_ENABLED`. It is off unless asked for, as in the AWS SDKs.

### What the reviews found {#reviews-0-6-0}

Each part was reviewed independently before the release, and what the reviews found was fixed.
Among it:

- an answer of Amazon S3 could name a region of another partition, and the redirect layer sent
  the call there with its session token and its body. A bucket is followed to a region of the
  partition of the settings alone;
- a region was remembered for a bucket before anything was sent there, and kept whatever came of
  it. It is remembered once Amazon S3 has answered there, and dropped when a call to it fails to
  connect, is refused before it is sent, or is answered that the bucket is elsewhere or does not
  exist;
- `Request.address` was a text any program could set once discovery was turned on. It is an
  `aws.DiscoveredAddress`, which only the discovery layer builds and which is good for its
  service alone;
- a discovery that was cancelled counted as a service that gave no answer, and was remembered
  for a minute. Only a connection that failed and a timeout count;
- the session of a directory bucket was held against a clock that may be minutes off. It is held
  for the time its bucket gave it, counted on the local clock, for ten minutes at most, and the
  session of a request is a sealed value of its bucket;
- a checksum the caller named for a streamed upload was dropped without a word where no trailer
  can carry it. Such an upload is refused before anything is sent;
- only the caller that renewed the token of an SSO session got credentials, and the others
  failed. Every caller asks the chain again once the token is renewed;
- an upload of the transfer manager read a whole round more of its source after a part had
  failed, and reported an upload as failed when only the answer to its completion was lost. It
  stops reading at once, and looks at the object;
- the shim lost a connection in two cases: an upload of no bytes whose peer answered at once,
  and a caller that came late for its outcome;
- the account id was sent twice with an Outposts ARN. A header the endpoint rules give replaces
  the one of the same name the input gave.

### Not in 0.6.0 {#not-in-0-6-0}

Two items of the two issues are not in it:

- **A decision on what an instant is** moved to the review of the public API, and
  [was made for 1.0.0](#in-1-0-0).
- **Signing and resolving credentials without holding a worker** waits for Blood: see
  [The rest of the waiting](#the-rest-of-the-waiting).

## Released in 0.7.0 {#distribution}

0.7.0 is distribution, issue #8. It was planned as 0.8.0. Blood has no registry: a package is
published by pushing a Git repository and tagging it, and it is fetched as source. Blood
{{ $facts.blood_version }} fetches this repository from GitHub, and its releases are tags. Of the
four items of the issue two are done and one is decided. The fourth and Windows are named at the
end of this section. No change of 0.7.0 breaks source code: the runtime, the binding and the
checked-in clients are those of 0.6.0 but for the version they carry.

- **All the clients.** <span class="capitalize">{{ $word($facts.clients.length) }}</span> are
  checked in, and [one command](/guide/your-project#any-service) generates the client of any of the
  {{ $n($t.services) }} services into a project: `blood run aws.codegen.main -- add kms` in a clone,
  `scripts/add-client.sh` without one (`baws add` from 1.1.0, and the script was removed in
  1.7.0). The model is fetched at the pinned commit and checked by its
  size and its SHA-256 against a [catalog](/guide/generating#catalog). Publishing every generated
  package, in a repository or a branch for each release, was the other way, and it is decided
  against: {{ $n($t.generated_lines) }} lines to host and to generate again at each release, for a
  convenience the command gives.
- **A rule for versions.** Decided. One version number covers the runtime, the generator and the
  checked-in clients. An update of the models alone is a patch release. A change to the public API of
  the runtime is a minor release until 1.0.0. From 1.0.0 on
  [Compatibility](/project/compatibility) is the rule, and it refines this one: an update of the
  models is a patch when it only adds.
- **The CRT without building it by hand.** Each release carries the CRT as archives for Linux
  x86-64 and arm64, macOS arm64 and Windows x86-64, with `SHA256SUMS`, built and attested by the
  workflow `release-crt.yml`. `scripts/install-crt.sh --prebuilt --version <tag>`
  [checks one and installs it](/guide/your-project#crt-archive): by its SHA-256, by its build
  provenance through `gh` when that is there, and file by file against its manifest. With `--vendor`
  it unpacks the archive into a clone, which is what Windows gets. Building from source stays the
  default. It is still a second step beside `blood pkg add`: that goes when Blood has a way to ship
  native libraries with a package, or for a package to build what it links.

### What the rehearsal showed {#rehearsal-0-7-0}

The way from a tag to an installed CRT was rehearsed on the pre-release `v0.7.0-rc.1`:

- the release workflow built the four archives, attested them and attached them to the release
  with `SHA256SUMS`;
- `scripts/install-crt.sh --prebuilt --version v0.7.0-rc.1` installed the archive on Linux x86-64,
  and a program outside the checkout linked against it;
- `gh attestation verify`, with [the arguments the guide gives](/guide/your-project#crt-archive),
  passed for the archives of Linux, macOS and Windows, and refused a wrong tag;
- the manifest of the Linux x86-64 archive says it was built on glibc 2.35 and names 2.33 as the
  oldest glibc it takes.

Left: no install from an archive has been run on macOS or on Windows outside CI.

### Not in 0.7.0 {#not-in-0-7-0}

Two things that were planned for it are not in it, and neither is in this project's hands:

- **Windows for a program of your own** waits for Blood: see [Windows](#windows).
- **aws-c-http as it is released** waits for a release of that library: see
  [aws-c-http](#aws-c-http).

## What remains

Most important first. None has a version, and after 1.7.0 none is planned: each is taken up
when what its first line names comes, or [when a user asks](#after-1-7-0).

### What no run on AWS has covered {#real-aws}

*Done in part in 1.7.0.* Through 1.6.0 no signed request of this library had been accepted by
AWS. The [proof on AWS itself](/project/aws-proof#ran) changed that for what its parts call:
each of the seventeen has passed, over three runs of 29 December 2026, in one account and one
region, and five of them again in a fourth run, on the code of 1.7.0. All but `refresh` have passed
with the code of 2.0.0 too, over three runs of 31 December 2026, and with the code of 2.1.0, in one run of
the same day. In the runs of 1.7.0 AWS answered in each of the seven protocols, and one call went to each of 377
services, most of which took its signature and refused the call, because the caller may not make it.
See [Limits](/project/limits#not-verified).

What remains is what no part calls. Of what the emulator cannot serve, SigV4A, the
addressing of a bucket by its host name, the web identity provider, a checksum in a trailer
that is really checked and the metadata service of an instance have met AWS in the proof.
Bearer tokens, endpoint discovery that is served, the endpoints of an account, which no
check looks at, and a profile of IAM Identity Center have met scripted peers alone.
[What is tested](/project/testing#emulator-cannot) has the list.

### The other half of streaming {#streaming}

*Left of 0.4.0.* A request body is
[written piece by piece](/guide/streams#uploads), the transport speaks
[HTTP/2](/guide/streams#http2) for the calls that ask for it, and a program sends a stream of
events while it is answered with one: [calls that go both ways](/guide/streams#duplex), for the
{{ $n($t.duplex_operations) }} operations whose input and output are both streams of events, and
Kinesis `SubscribeToShard`, which only receives, over HTTP/2.

Through 1.6.0 no such call had been answered by a service or an emulator, and over TLS, where
HTTP/2 is asked for in the handshake, the transport had not been run at all: AWS Emulator cannot
be that peer, since its port offers HTTP/1.1 alone. In 1.7.0 the part `streams` of the
[proof on AWS](/project/aws-proof#streams) passed: Amazon Transcribe answered
`StartStreamTranscription`, a call that goes both ways, over HTTP/2 and TLS, and Kinesis served
`SubscribeToShard`. The other operations that go both ways have been answered by nothing. All
of the operations are generated.

[Limits](/project/limits#streaming) has the whole list. What the reviews of 0.3.0 found and left
is still open too: a limit on
[a line that a server never ends](/project/limits#streaming) behind the head of an answer that is read as
it arrives, which takes a second patch to aws-c-http, and tests that call a generated client for the
two forms of event streams that no checked-in client has.

### Fuzzing the C side {#fuzzing-c}

*No version.* The readers written in Blood are [fuzzed](/project/testing#fuzzing). The shim is
driven under sanitizers with inputs written by hand, and neither it nor the CRT under it is given
inputs made by mutation. That takes a harness in C.

### Windows {#windows}

*When Blood allows it.* It was planned for 0.7.0, and is
[experimental](/project/compatibility#platforms) in 1.0.0. Linux and macOS are covered, and on
Windows the workspace builds and its tests pass in CI: see [Limits](/project/limits#platform).
Since 0.7.0 a clone needs no C build there: `scripts/install-crt.sh --prebuilt --vendor` with the
tag of a release unpacks its archive into the clone.
Two things are missing. A program outside a clone that depends on `aws.crt` from Git does not link:
Blood, as of 0.0.25, refuses a directory outside the package on Windows, wherever the CRT is put. CI tried
it then, and it was not tried again on 0.0.26. And a request waits for its response inside a C call, because Blood's poller takes sockets only
on Windows. Both wait on Blood: the first on a tree of Windows among those a package may name, or on
a way for a package to build what it links.

### aws-c-http as it is released {#aws-c-http}

*When a release of aws-c-http has the fix.* It was planned for 0.7.0.
`scripts/build-crt.sh` builds aws-c-http with [one patch](/reference/shim#answered-early), one line,
and the archives of a release are built the same way. The patch goes when a release of aws-c-http
has that check.

### A form of JSON for a timestamp {#timestamp-json}

*When Blood has one.* `std.Json` has no form for a `std.time.Timestamp`, so the generator writes
out the JSON of {{ $n($t.time_json_structures) }} structures that it would otherwise derive, and a
date beyond what the type holds fails the answer.
[anomalyco/blood#7262](https://github.com/anomalyco/blood/issues/7262) asks Blood for an
implementation of `std.Json` and a form that is said for each field, among other things. [Limits](/project/limits#timestamps) has what it costs until then.

### The rest of the waiting {#the-rest-of-the-waiting}

*When Blood allows it.* It was planned for 0.6.0 and moved out of it, and is a
[limit](/project/limits#blocking) until then. A request waits for its response on a descriptor,
which is a wait Blood's scheduler knows about. Signing and resolving credentials still wait inside a C call, and so
does a request on Windows. And a task that waits is still a parked thread. Blood has no public way yet
to say that a C call blocks
([anomalyco/blood#1558](https://github.com/anomalyco/blood/issues/1558)), nor one for a C thread to
complete a task without a descriptor
([anomalyco/blood#3776](https://github.com/anomalyco/blood/issues/3776)).

Signing was measured at a median of some 6 microseconds, which is not worth a wait. A lookup of
credentials holds its worker on the first call and when the credentials expire, and at no other
time.

### What each release left {#left}

The "Left" of each item [above](#released-0-5-0) is still left unless it says otherwise: a `fails`
row for each operation, the content of a union member the client does not know, a function that
gives the items of all pages, what
the transfer manager does not do.

## The main risk

Blood itself: pre-alpha, with an FFI and a capability model that may change. 2.2.0 is written for
Blood {{ $facts.blood_version }}, and [a minor version follows Blood](/project/compatibility#blood)
when it refuses code it took, with what a program has to change. The split used here
limits the exposure. The FFI surface is {{ $facts.native_functions }} C functions, the generated
packages contain no logic, and the generator's output format is the only contract between them.
