<div align="center">

<a href="https://guizmaii-opensource.github.io/blood-aws/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/banner-dark.svg">
    <img src="docs/assets/banner-light.svg" alt="blood-aws: AWS, native in Blood." width="440">
  </picture>
</a>

<p>
  <b>blood-aws</b> is an unofficial AWS SDK and a Lambda runtime for the <a href="https://github.com/anomalyco/blood">Blood</a> language:<br>
  one client for each AWS service, generated from AWS's Smithy models and provided as a layer,<br>
  on top of the AWS Common Runtime, and a runtime that makes a Blood program an AWS Lambda function.
</p>

<p>
  <a href="https://github.com/guizmaii-opensource/blood-aws/actions/workflows/ci.yml"><img src="https://github.com/guizmaii-opensource/blood-aws/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI"></a>
  <a href="https://github.com/guizmaii-opensource/blood-aws/actions/workflows/website.yml"><img src="https://github.com/guizmaii-opensource/blood-aws/actions/workflows/website.yml/badge.svg?branch=main" alt="Website"></a>
  <a href="https://github.com/guizmaii-opensource/blood-aws/releases/latest"><img src="https://img.shields.io/github/v/release/guizmaii-opensource/blood-aws?color=dc1f3a" alt="Latest release"></a>
  <a href="https://github.com/anomalyco/blood"><img src="https://img.shields.io/badge/Blood-0.0.30-dc1f3a" alt="Blood 0.0.30"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache_2.0-blue" alt="License: Apache 2.0"></a>
</p>

<p>
  <a href="https://guizmaii-opensource.github.io/blood-aws/"><b>Documentation</b></a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/guide/getting-started">Getting started</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/services/">All 458 services</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/guide/your-project">In your project</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/project/limits">Limits</a>
</p>

</div>

> [!WARNING]
> **On a pre-alpha language, and run against AWS itself in part.** Blood makes no compatibility
> promise, and this is written against 0.0.30. Since 1.7.0 the library has been run against AWS
> itself, by [a workflow that makes real things in a real account][site-aws-proof]: each of its
> seventeen parts has passed there, over three runs of 29 December 2026, in one account and one
> region, with the code of 1.7.0, and all but one, `refresh`, over three runs of 31 December 2026
> with the code of 2.0.0. The same sixteen passed in one run of that day with the code of 2.1.0,
> built with Blood 0.0.28, before 2.1.0 moved to 0.0.29. The same sixteen passed
> with the code of 2.2.0 on 2 January 2027, one of them after a check of the proof was changed.
> What no part covers has met AWS Emulator, AWS's own local emulator, or scripted peers alone,
> and the emulator still stands in for AWS on every push.
> Linux and macOS, and Windows inside a clone only. [Limits](#limits) has the rest, and
> [Compatibility][site-compatibility] says what 1.0.0 promises and what it cannot.

**1.7.0 is the last feature release that is planned.** After it the library is kept up, not
grown: a minor release when a new Blood breaks source or when AWS's models bring something
worth having, a patch release for a bug, and a new feature only when a user asks for one.
[The roadmap][site-roadmap-after] says it in full. 1.7.1 is such a patch release: it fixes what
a review of the code found after 1.7.0. 1.8.0 is such a minor release: it follows Blood to
0.0.27 and adds no feature. 1.8.1 is a patch release that follows Blood to 0.0.28, which asks
nothing of a program. 2.0.0 is a major release: it takes back every value the library made up, and
[a program on 1.x changes for it][site-upgrading-2-0-0]. 2.1.0 is a minor release that follows
Blood to 0.0.29, adds what four issues asked for and [updates the models of AWS][site-upgrading-2-1-0]. 2.2.0 is a minor release that follows Blood to
0.0.30, [adds one event field and makes one decoding rule stricter][site-upgrading-2-2-0]. What has run
against AWS is the code of 1.7.0, 2.0.0 and 2.1.0, and nothing of the other releases since 1.7.0.

## What it looks like

A function says which services it needs and how it fails. What stands behind them is decided
once, in `main`.

```blood
fn run(bucket: str, queue_url: str) needs { aws.s3.S3, aws.sqs.Sqs } fails { aws.Error } {
    let put = aws.s3.S3.put_object(aws.s3.PutObjectRequest {
        bucket: bucket.clone(),
        key: "notes/hello.txt",
        body: .Some(aws.Blob.from_text("hello from Blood")),
        content_type: .Some("text/plain"),
    })?

    let _ = aws.sqs.Sqs.send_message(aws.sqs.SendMessageRequest {
        queue_url: queue_url.clone(),
        message_body: "notes/hello.txt is there, ETag ${put.etag ?? "?"}",
    })?
}

pub fn main() -> u8 needs { std.sys.Host } {
    try {
        let config = aws.Config.from_env()?
        provide {
            // Transport, SigV4 and credentials: the AWS Common Runtime.
            aws.crt.Native,
            aws.crt.Live(aws.crt.Options.from_env()),
            // Endpoint rules, headers, error decoding. The retry wraps every call, the way
            // the AWS SDKs retry: full jitter, a retry quota, the pause a service asks for.
            aws.Call.Live(config),
            aws.Call.Retry(aws.RetryPolicy {}),
            // The clients, derived at compile time.
            aws.s3.S3.Live,
            aws.sqs.Sqs.Live,
        } {
            run("my-bucket", "https://sqs.eu-west-1.amazonaws.com/123456789012/my-queue")?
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

An answer does not have to be whole before it is read. A model on Amazon Bedrock answers a
few words at a time, and an S3 object of any size comes piece by piece, the same way:

```blood
fn ask(request: aws.bedrockruntime.ConverseStreamRequest) needs { aws.bedrockruntime.BedrockRuntime, aws.Call, std.sys.Stdio } fails { aws.Error } {
    let answer = aws.bedrockruntime.BedrockRuntime.converse_stream(request)?
    defer answer.close()
    loop {
        let .Some(event) = answer.next()? else { break }
        if event is .ContentBlockDelta(block) {
            if block.delta is .Some(.Text(piece)) {
                std.sys.Stdio.write_out(piece) ?? ()
            }
        }
    }
}
```

A union of a model, such as the events here and the text inside one, is an `enum`:
see [Limits](#limits).

A listing comes a page at a time, from a function generated for each paginated operation:

```blood
fn queue_urls() -> Vec<str> needs { aws.sqs.Sqs } fails { aws.Error } {
    let all: Vec<str> = []
    let pages = aws.Pages.new(aws.sqs.ListQueuesRequest { max_results: .Some(100) })
    while aws.sqs.pages.list_queues(mut pages)? is .Some(page) {
        for url in page.queue_urls ?? [] {
            all.push(url.clone())
        }
    }
    all
}
```

A request body does not have to be whole before it is sent either. This copies an object of
any size from one bucket to another, with a piece of it in memory at a time:

```blood
fn copy(from: str, to: str, key: str) needs { aws.s3.S3, aws.Call } fails { aws.Error } {
    let object = aws.s3.S3.get_object_stream(aws.s3.GetObjectRequest { bucket: from.clone(), key: key.clone() })?
    defer object.close()
    let size = (object.output.content_length ?? 0).to_u64()
    let upload = aws.s3.S3.put_object_upload(
        aws.s3.PutObjectRequest { bucket: to.clone(), key: key.clone() },
        aws.BodyOptions { length: .Some(size) },
    )?
    defer upload.close()
    loop {
        let .Some(piece) = object.next()? else { break }
        upload.write(piece)?
    }
    let _ = upload.finish()?
}
```

## What you get

- **Every AWS service.** A generator written in Blood turns
  [AWS's Smithy models](https://github.com/aws/api-models-aws) into Blood packages: 458 of 458
  services and 20,867 of 20,867 operations. Clients for S3, EC2, IAM,
  STS, SQS, SNS, DynamoDB, Lambda, Bedrock Runtime, EventBridge Scheduler, EventBridgeV2,
  X-Ray and S3 Control are checked in, and the others are [one command away](#every-service).
- **All seven protocols, in pure Blood.** awsJson 1.0 and 1.1, restJson1, restXml, awsQuery,
  ec2Query and rpcv2Cbor, with an XML and a CBOR reader and writer of their own.
- **Response streaming.** An S3 object of any size is read piece by piece, and a stream of
  events one event at a time: Bedrock `ConverseStream`, Lambda `InvokeWithResponseStream`,
  CloudWatch Logs `StartLiveTail`. A slow reader slows the server down instead of filling
  memory.
- **Request streaming.** A request body that is a stream of bytes is written piece by piece:
  an upload to S3 of any size with `put_object_upload`, and the same for 14 operations in 10
  services. A slow service slows the writer down. Such an upload is sent once, and never
  retried.
- **Calls that go both ways, over HTTP/2.** An operation that is sent events while it answers
  with events returns an `aws.Duplex`: `send`, `end`, `answer`, `close`. Each event is signed
  after the one before it. Generated for 10 operations in 7 services, Amazon Transcribe's
  `StartStreamTranscription` among them, which Amazon Transcribe
  answered in the proof on AWS; the nine others have met no service: see [Limits](#limits).
- **Pagination and waiters, generated.** A function that gives the next page for each of the
  4,063 paginated operations of AWS's models, and one for each of their 434 waiters.
- **Typed errors.** Every operation fails with one `aws.Error`, and `error.of(e)` of each
  generated package tells which error of the model it is, with its members: 6,049 errors in
  456 services. A union of a model is an `enum`.
- **Retries like the SDKs'.** `aws.Call.Retry` is the standard retry strategy of the AWS SDKs:
  full jitter, the pause a service asks for, a retry quota, with the numbers of the AWS SDK for Java. `aws.Call.Retry.Adaptive` adds a rate limit for a
  service that throttles, and `aws.Call.Retry.Simple` is a retry with nothing shared between
  calls. An error a model marks retryable is retried, and so is one Amazon S3 sends after a
  200.
- **Flexible checksums and presigned URLs for Amazon S3.** A request whose body is at hand
  carries a CRC32, or the checksum of the algorithm it names, and an answer that states a
  checksum is checked, or refused when the client cannot compute it. `aws.s3.presign` has a function for each of 114 operations.
- **AWS's C runtime underneath.** HTTP, TLS, Signature Version 4 and the default credential
  chain are the AWS Common Runtime, the code under most official AWS SDKs. The whole boundary
  is one C file, with 39 functions for Blood to call.
- **Clients made of declarations.** A generated package holds types and a `service`. The
  `aws.Client` deriver writes the client from them at compile time, and does the same for a
  service you declare by hand.
- **Layers all the way.** Retries, logging and endpoint discovery are layers that wrap every call of every service
  at once. To test, swap one: a fake `aws.Call`, a virtual clock, fixed randomness. No mocking
  library, no network.
- **Endpoints from the models.** Each client carries the endpoint rule set of its service, and
  an interpreter of Smithy's rules language resolves every call: global services, FIPS, dual
  stack, the ways S3 addresses a bucket, the endpoints of an account for DynamoDB and three
  other services.
- **The rest of S3 and of signing.** Signature Version 4A through the CRT, for S3
  Multi-Region Access Points and the few other endpoints that ask for it. S3 directory
  buckets, with a layer that asks for their sessions. A checksum in a trailer behind a body
  that is written piece by piece to S3. A transfer manager for S3, `aws.s3transfer`. A layer
  that follows an S3 bucket to the region it is in, `aws.Call.S3Redirect`. The presigned URL
  that EC2 `CopySnapshot` and nine operations of RDS, Neptune and DocumentDB take for a copy
  from another region.
- **The rest of credentials and of endpoints.** Profiles that sign in through IAM
  Identity Center (SSO) or `aws login`, and a bearer token from an IAM Identity Center
  session. The S3 and STS endpoint settings of the AWS SDKs: acceleration, addressing style,
  `use_arn_region`, regional endpoints. Endpoint discovery for the operations of DynamoDB that
  allow it, when `endpoint_discovery` asks for it. A twelfth checked-in client,
  `aws.s3control`, with the Outposts ARNs of S3 Control.
- **Distribution.** The client of any of the 458 services in one command:
  `blood run aws.codegen.main -- add <service>` in a clone, `baws add <service>` in a project
  of your own. The model is fetched at a pinned commit and checked by size and SHA-256 against
  a catalog. The AWS Common Runtime built with each release, for Linux x86-64 and arm64, macOS
  arm64 and Windows x86-64: `scripts/install-crt.sh --prebuilt --version v2.2.0` checks an
  archive and installs it. One rule for versions.
- **New in 1.0.0: a promise, and what stands behind it.** [Compatibility][site-compatibility] says
  what a patch, a minor and a major version may change, and three checks hold the library to
  it: the public declarations are written down in `api/surface.txt`, a script says whether an
  update of AWS's models only adds, and clients written by earlier generators are compiled
  against the runtime. A timestamp is Blood's own `std.time.Timestamp`. The names that 0.7.0
  got wrong are put right, `etag` for `e_tag` among them. Code written for 0.7.0 needs changes:
  [Upgrading from 0.7 to 1.0][site-upgrading] lists them.
- **New in 1.1.0: `baws`, the project's command-line tool.** One program, without Blood and
  without a clone, for a project of your own: `baws add kinesis` writes the client of a service
  into it, `baws list` reads the catalog, `baws doctor` says what the project needs on its
  machine and how to mend it, and `baws crt install` installs the CRT archive of a release. Each
  release carries it for Linux x86-64 and arm64, macOS arm64 and Windows x86-64
  ([how to get it][site-baws]). It was experimental in 1.1.0 and 1.2.0.
  A generated client now records which generator wrote it. Nothing changes for a program on
  1.0.0.
- **New in 1.2.0: Blood 0.0.25.** The release follows Blood, and brings nothing else. Since
  0.0.24 Blood refuses two lines of the runtime as 1.1.0 has them, so a program moves to Blood
  0.0.25 and to 1.2.0 at once, and changes nothing that names this library:
  [From 1.1.0 to 1.2.0][site-upgrading-1-2-0].
- **New in 1.3.0: a Lambda runtime, test layers, and `baws` under the promise.**
  `aws.lambda_runtime` makes a Blood program an AWS Lambda function, and `baws lambda package`
  writes the zip Lambda takes; it was run under AWS's emulator of the Lambda Runtime API, and never
  on AWS Lambda until 1.7.0. Each generated client has a test layer, `aws.sqs.Sqs.Test`, which answers what a
  test scripted and records what it was asked. `aws.tokens` signs the tokens Amazon RDS and
  Aurora DSQL take for a password, and `aws.s3.presign.post_object` the form of an upload from a
  browser. The commands, options and exit statuses of `baws` are under the compatibility
  promise, and `baws.exe` is a required file of a release. Nothing changes for a program on
  1.2.0: [From 1.2.0 to 1.3.0][site-upgrading-1-3-0].
- **New in 1.4.0: telemetry, more of Lambda, and the models of 23 December 2026.**
  `aws.Telemetry` is told of each call and of each try of it, and `aws.Call.Traced` sends the
  trace a call belongs to, `traceparent` and `tracestate` signed. `aws.otel` makes OpenTelemetry
  spans of the calls and `aws.metrics` a histogram and counters, in a workspace of their own,
  `telemetry/`; no span reached a tracing backend or AWS X-Ray until 1.7.0, when one trace
  reached X-Ray in the proof on AWS. The Lambda runtime has typed
  events for a REST API of API Gateway, an Application Load Balancer, Amazon SNS, DynamoDB
  Streams, Kinesis and S3 Batch Operations, reads an event whose members are `null`, and sends
  an answer as a stream (`run_streaming`); on AWS Lambda itself since 1.7.0. Nothing changes for a
  program on 1.3.0. AWS's models took out two services and made three members of Amazon Cognito
  optional, which a client generated again shows: [From 1.3.0 to 1.4.0][site-upgrading-1-4-0].
- **New in 1.5.0: signing for Amazon CloudFront, tokens for ElastiCache and MemoryDB, and Lambda
  extensions.** `aws.cloudfront_signer` makes signed URLs and signed cookies, with a canned or
  a custom policy, under an RSA key of 2048 to 4096 bits or an ECDSA key on P-256, over SHA-1
  or SHA-256. `aws.tokens` makes the tokens Amazon ElastiCache and Amazon MemoryDB take for a
  password. Since 1.7.0 a distribution of CloudFront, a serverless cache of ElastiCache
  and a cluster of MemoryDB have taken what is made for them, in the proof on AWS. A Blood program can be an external extension
  of AWS Lambda (`ExtensionsApi`, `run_extension`, `baws lambda package --extension`), and the
  Lambda runtime has typed events for seven more sources, the triggers of a Cognito user pool,
  Kafka and Data Firehose among them; run under AWS's emulator, and the extension, since
  1.7.0, on AWS Lambda.
  `baws add otel` and `baws add metrics` add the telemetry packages with their grants, and the
  OpenTelemetry Collector itself takes the spans in CI. `aws.Upload.discarding` answers an
  upload in a test. Four of the repository's checks are written in Blood. Nothing changes for
  a program on 1.4.0, and AWS's models are those of 1.4.0: [From 1.4.0 to 1.5.0][site-upgrading-1-5-0].
- **New in 1.6.0: the Lambda Telemetry API, metrics over OTLP, and test layers that script an
  upload.** An extension subscribes to the Lambda Telemetry API or the Logs API and is handed
  what Lambda sends it (`TelemetryApi`, `run_telemetry_extension`); AWS's emulator does not
  serve either API, so on every push a delivery is read from a server of the tests alone;
  since 1.7.0 one event of the Telemetry API, `platform.report`, has been read from AWS
  Lambda. The Lambda runtime has typed events for the seven triggers of a Cognito user
  pool that were left, Amazon MQ, a change stream of Amazon DocumentDB and AWS IoT Core.
  `aws.otlp` sends the metrics of a program to a collector over OTLP/HTTP, as protobuf or as
  JSON, and the OpenTelemetry Collector itself takes them in CI. `aws.xray_sampler` decides
  which traces are recorded by the sampling rules of AWS X-Ray, through a thirteenth checked-in
  client, `aws.xray`: it is experimental, outside the compatibility
  promise; since 1.7.0 it has fetched its rules from X-Ray and reported to it, in the proof on
  AWS. `baws add otlp` and `baws add xray_sampler` add the two. A generated
  test layer scripts an operation whose request body is streamed (`aws.UploadScript`) and
  keeps what the upload was written. Nothing changes for a program on 1.5.0, and AWS's models
  are those of 1.5.0: [From 1.5.0 to 1.6.0][site-upgrading-1-6-0].
- **New in 1.7.0: run against AWS itself, on Blood 0.0.26.** [A workflow][site-aws-proof]
  runs the library against a real AWS account, in seventeen parts: a function and an
  extension on AWS Lambda, real events of ten sources, a small application of functions that
  call AWS, the sources of credentials and their renewal, signing and presigned requests, the
  examples, a trace in AWS X-Ray, streams of events and HTTP/2, 300 MiB through Amazon S3,
  minutes of calls at once, one call to each of 377 services, signed URLs of CloudFront,
  tokens for two caches and a database, and a Multi-Region Access Point. Each part has passed
  there, over three runs of 29 December 2026, and five ran again in a fourth, on the code of
  the release. What the runs found is put
  right: a streamed upload with a checksum behind it goes to Amazon S3 in chunks of 64 KiB or
  more, `baws lambda package --dynamic` writes only a function AWS Lambda can start, a call
  refused because the clock of the machine is wrong is signed again by the service's time,
  and a profile can be named by the program and its region read. Metrics over OTLP can be
  sent as deltas, a function can work after its answer as an internal extension of itself,
  and the Telemetry API can be read over TCP. `scripts/add-client.sh` is gone: `baws add`
  does what it did. AWS's models are those of 28 December 2026: 458 services, one more than
  in 1.6.0 (`kiro-admin`), and nothing a program may name changed or went. A program moves to
  Blood 0.0.26 with it, and one that uses `aws.otlp` has
  lines to change: [From 1.6.0 to 1.7.0][site-upgrading-1-7-0].
- **New in 1.7.1: fixes, and nothing else.** A patch release, of what a review of the code
  found after 1.7.0. A `write` of a streamed upload that the transport failed ends the
  upload, where a program that wrote on could have an object stored with a piece missing or
  repeated. A function that is an internal extension of itself goes on after Lambda answered
  its registration with `Connection: close`. Only an HTTP date of a time a service can have
  corrects a clock that is wrong. The template of [the proof on AWS][site-aws-proof] no
  longer makes the role that updated its stack. No public declaration was added, changed or
  removed, a program on 1.7.0 changes its tag and nothing else, and nothing of 1.7.1 was run
  against AWS: [From 1.7.0 to 1.7.1][site-upgrading-1-7-1].
- **New in 1.8.0: Blood 0.0.27, and nothing else.** A minor release that follows Blood, with
  no feature, and no public declaration added, changed or removed. A program changes the pin
  of Blood and its tag: `blood toolchain use 0.0.27`, then `blood pkg update`. Two rules of
  Blood 0.0.27 may meet its own code: a `fork` may not use `aws.crt.Live`, `aws.Call.Live`
  or `aws.Call.Retry` provided inside its `scope`, and a text that starts as a literal and is
  assigned later is owned. A project with telemetry changes its manifest and one line: a
  `source` in every grant, Blood's `tls` as a dependency in place of the grant on the way to
  it, and a layer of `tls.Tls` beside `http.ClientFetch`; `baws add otel` and
  `baws add otlp` write that. Nothing of 1.8.0 was run against AWS:
  [From 1.7.1 to 1.8.0][site-upgrading-1-8-0].
- **New in 1.8.1: Blood 0.0.28, and nothing else.** A patch release: no line of code changed,
  comments aside, and no public declaration was added, changed or removed. A program changes
  the pin of Blood and its tag, `blood toolchain use 0.0.28`, then `blood pkg update`, and
  nothing else, with telemetry or without. Blood 0.0.28 removed its packages
  `crypto.openssl` and `tls.openssl`, which this library does not use: a project that names
  them itself moves to `crypto.awslc` and `tls.awslc`. Nothing of 1.8.1 was run against AWS:
  [From 1.8.0 to 1.8.1][site-upgrading-1-8-1].
- **New in 2.0.0: nothing made up.** A major release, which breaks programs. Every member of an
  answer is an `Option` and a required member of a request has to be named; an error without a code
  has none; retries have the numbers of the AWS SDK for Java; Lambda events are read strictly, and
  what a function answers is checked by the compiler. A client in your own project is generated
  again. Sixteen of the seventeen parts of [the proof on AWS][site-aws-proof] have passed with it.
  Blood is 0.0.28, as in 1.8.1: [From 1.x to 2.0.0][site-upgrading-2-0-0].
- **New in 2.1.0: more of what AWS sends a Lambda function.** Client certificates of API Gateway, the
  name of an EventBridge replay, the data Amazon S3 adds for some operations, and tumbling windows of
  Kinesis and DynamoDB Streams. A program can also take its retry settings from `AWS_RETRY_MODE` and
  `AWS_MAX_ATTEMPTS`. The models of AWS are those of 29 December 2026. Blood is 0.0.29: a
  program changes the pin of Blood and its tag, `blood toolchain use 0.0.29`, then `blood pkg update`,
  and its code only where it uses something Blood 0.0.29 changed. Seven things behave differently.
  Sixteen of the seventeen parts of [the proof on AWS][site-aws-proof] passed with its code, built with
  Blood 0.0.28, but none of them tests what it adds:
  [From 2.0.0 to 2.1.0][site-upgrading-2-1-0].
- **New in 2.2.0: the payload format of API Gateway events, and Blood 0.0.30.**
  `ApiGatewayProxyRequest.version` contains the payload format of an HTTP API. A DocumentDB update without
  `updateDescription` now fails to decode. The models of AWS are those of 30 December 2026. A program
  changes the pin of Blood and its tag, `blood toolchain use 0.0.30`, then `blood pkg update`. Sixteen of
  the seventeen parts of [the proof on AWS][site-aws-proof] passed with its code, but none of them tests
  the two event changes: [From 2.1.0 to 2.2.0][site-upgrading-2-2-0].
- **Tested.** 1,839 tests, AWS's SigV4 test vectors, Smithy's protocol tests, the 14,889 endpoint
  tests of AWS's models, 28 fuzz targets for everything that reads what a service sends, the C
  code under sanitizers, and seventeen example programs against AWS Emulator on every push, one of
  them a run under load. And, since 1.7.0, against AWS itself: each of the seventeen parts of
  [the proof][site-aws-proof] has passed, over three runs with the code of 1.7.0, and all but
  `refresh` over three with the code of 2.0.0, and in one with the code of 2.1.0.

## Quick start

In a project of your own, with no clone of this repository. You need Linux (x86-64 or arm64,
glibc) or macOS 15 (arm64), `curl`, and Clang 16 or newer, or on arm64 Clang 18 or Apple Clang 17 or
newer. [`baws`][site-baws] is the project's
command-line tool, written in Blood.

```sh
# 1. Blood 0.0.30
curl -fsSLO https://github.com/anomalyco/blood/raw/HEAD/tools/install/install.sh
sh install.sh --version 0.0.30
export PATH="$HOME/.blood/bin:$PATH"

# 2. baws: the bootstrap of the release, into ~/.local/bin
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.sh | sh -s -- --version v2.2.0
#    or: brew install guizmaii-opensource/tap/baws

# 3. The AWS Common Runtime, from the archive of the release, checked, into
#    /usr/local/{include,lib}/blood-aws-crt. No sudo in front: it asks for it once, for the copy.
baws crt install --version v2.2.0

# 4. A project: the runtime, the binding to the CRT, and one line for each service
blood new app && cd app && blood toolchain use 0.0.30
REPO=github:guizmaii-opensource/blood-aws@v2.2.0
blood pkg add $REPO --path aws     --caps Clock,Env,Random
blood pkg add $REPO --path aws/crt --name aws.crt --caps Clock,Env,Random --allow-ffi
blood pkg add $REPO --path aws/sqs --name aws.sqs --caps Clock,Env,Random

# 5. The client of a service that is not one of the thirteen checked in, into the project
baws add kinesis

# 6. What the project needs on this machine, and the command that mends what is missing
baws doctor
```

[Getting started][site-getting-started] goes through each step, with a first program to put into
`main.blood` and to run with `AWS_REGION=eu-west-1 blood run app.main`.

From 1.3.0 the commands of `baws`, their options and their exit statuses are under the
compatibility promise. [scripts/install-crt.sh](scripts/install-crt.sh) `--prebuilt`, which
`baws crt install` stands for, remains and is covered by it too:
[In a project of your own](#in-a-project-of-your-own) has it. `scripts/add-client.sh`, the
other script `baws` stood for, was removed in 1.7.0: `baws add` does what it did. On Windows the bootstrap is
`install-baws.ps1`, and [`baws`][site-baws] has the line that fetches and runs it in PowerShell;
a program outside a clone does not link on Windows yet. There is no `baws` for a Mac with an Intel
processor: Blood has no toolchain for that system.

### In a clone

To build the library from source, run its tests and its examples. You need Blood as above, `git`,
`cmake`, `ninja` or `make`, and Clang as above.

```sh
git clone https://github.com/guizmaii-opensource/blood-aws.git
cd blood-aws

# The AWS Common Runtime, built from pinned tags into aws/crt/vendor.
# About a minute on four cores, once.
scripts/build-crt.sh

# The tests of every package
blood test

# Sixteen of the examples against AWS Emulator, AWS's own local emulator; the seventeenth,
# a run under load of some minutes, is `scripts/integration.sh load`.
# The installer is for Debian and Ubuntu, and checks the package's signature.
scripts/install-aws-emulator.sh
scripts/integration.sh
```

`scripts/integration.sh` needs the `aws-emulator` command, `curl`, the AWS CLI and `python3`. On
another system, install [AWS Emulator](https://github.com/aws/aws-emulator) the way its guide
says. Its last step generates the client of Amazon Kinesis, for which it fetches one model from
GitHub. [Contributing][site-contributing-clone] has the rest.

To run an example against a real account, set a region and have credentials where the CRT's
default chain looks: the `AWS_*` environment variables, a profile in `~/.aws` (static keys,
`role_arn`, `credential_process`), a web identity token, or a container or instance role.

```sh
AWS_REGION=eu-west-1 blood run examples.list.main
```

The chain reads a profile that signs in through IAM Identity Center (SSO) or
`aws login`, and renews the token of an `sso-session`. No such profile has been answered with
credentials in a test. A role assumed over such a profile (`role_arn` with a `source_profile`
that signs in through IAM Identity Center) is not resolved. For that one, hand the credentials
over through the environment:

```sh
eval "$(aws configure export-credentials --profile my-profile --format env)"
```

<details>
<summary><b>The seventeen examples, and what each one writes to an account</b></summary>

<br>

| Example | What it does | Writes to the account |
|---|---|---|
| `examples.list.main` | Lists SQS queues and DynamoDB tables, a page at a time, with the generated `pages` functions | No |
| `examples.handwritten.main` | KMS `GenerateRandom` and `ListKeys`, from a service declared by hand | No |
| `examples.sqs.main` | Sends, sends three more in parallel, receives, deletes, matches an error by its code | Creates and deletes the queue `blood-aws-example` |
| `examples.dynamodb.main` | Puts and reads an item, has a conditional put refused and reads the item that was there from the error, with `error.of` | Creates and deletes the table `blood-aws-example` |
| `examples.scheduler.main` | Creates, reads, updates, lists, tags and deletes a schedule | Creates and deletes the schedule group `blood-aws-example`. Needs an IAM role of that name that EventBridge Scheduler may assume |
| `examples.s3.main` | Puts, heads and reads an object, a range of it, the object once more through a presigned URL, tags, a copy, a two-part multipart upload read back as it arrives, an object written as it comes and read back, a paged listing, a batch delete, and an object of 5 MiB moved up and down with the transfer manager | Creates and deletes a bucket: name one of your own with `BLOOD_AWS_EXAMPLE_BUCKET` |
| `examples.iam.main` | Asks STS who is calling; creates, reads, tags, lists and assumes a role, gives it an inline policy, has a second role of that name refused | Creates and deletes the role `/blood-aws/blood-aws-example-role` |
| `examples.sns.main` | Subscribes a queue to a topic, publishes with message attributes, receives the message from the queue, lists the subscription | Creates and deletes a topic and a queue named `blood-aws-example-fanout` |
| `examples.ec2.main` | Lists regions and zones; creates a VPC, a subnet and a security group with two ingress rules, finds them by tag and filter | Creates and deletes them. Starts no instance |
| `examples.bedrock.main` | Asks a model on Amazon Bedrock a question with `ConverseStream` and with `InvokeModelWithResponseStream`, and reads both answers event by event; has a model that does not exist refused | No. Against AWS itself the two calls are paid for: name a model the account may use with `BLOOD_AWS_EXAMPLE_MODEL` |
| `examples.eventbridgev2.main` | Creates an event bus with EventBridgeV2, an rpcv2Cbor service; waits for it, reads it back, lists it, tags it, puts an event on it, has a second bus of that name refused | Creates and deletes the event bus `blood-aws-example` |
| `examples.signatures.main` | Sends 21 requests signed by hand: the fourteen signed wrongly, changed after they were signed, not signed or past their time have to be refused, and the seven others answered, six left intact and one that reads back an object whose changed upload was refused | Creates and deletes the bucket `blood-aws-example-signatures` |
| `examples.waits.main` | Calls generated pages and waiters of DynamoDB, S3, IAM, EC2, EventBridgeV2 and EventBridge Scheduler, and waits for a bucket, a role and a VPC that do not come, which has to end as `WaiterTimeout` | Creates and deletes tables, a bucket, roles, a VPC, event buses and schedule groups named after `blood-aws-example-waits` |
| `examples.s3checks.main` | Puts and gets with each checksum of S3, has a wrong one refused and catches a body that changed on the way for each of the five algorithms, uploads a body of unknown length, and uses presigned URLs alone | Creates and deletes the bucket `blood-aws-example-s3checks`, or the one `BLOOD_AWS_EXAMPLE_BUCKET` names |
| `examples.lambda.main` | Makes two Lambda functions, invokes one, reads its answer as a stream of events, lists both over two pages, and sees a throttled call retried three times | Creates and deletes a role and two functions, `blood-aws-example-lambda` and `blood-aws-example-lambda-2` |
| `examples.session.main` | Assumes a role with STS and signs with the temporary credentials; the same without the session token has to be refused | Creates and deletes the role `blood-aws-example-session` |
| `examples.load.main` | Runs 64 tasks at once for minutes through one client stack: messages, items and objects of up to 2 MiB there and back, each answer held against what was sent; then calls that have to be refused, and calls that are cut off. Fails on a failed call, a wrong answer, memory that grows or descriptors that are lost | Creates and deletes 65 queues, a table and a bucket named after `blood-aws-example-load` |

`scripts/integration.sh` runs one more program, which is not in the package because its client
is not checked in: it generates the client of Amazon Kinesis and calls it.

</details>

## In a project of your own

Blood has no registry. A package is a folder of a Git repository, `blood pkg add` fetches it
as source at a tag, and `package.lock` pins the commit and a hash of the files. A fetched
package gets no capability it was not handed: every package here asks for `.Clock`, `.Env` and
`.Random`, and `aws.crt`, which compiles C, for `allow_ffi`.

The [quick start](#quick-start) is the short form of this section, with `baws`. The CRT has to be
where a fetched package finds it, in `/usr/local/{include,lib}/blood-aws-crt`. Each release carries
it built, as an
archive for Linux x86-64 and arm64 (glibc), macOS arm64 (macOS 15 or newer) and Windows x86-64,
with a `SHA256SUMS` file and a GitHub attestation of where it was built. `baws crt install` and
the script `scripts/install-crt.sh --prebuilt` fetch the archive of your system, check it and
install it, with no CMake and no C build, and take the same options:

```sh
# Linux, macOS. No sudo in front: baws asks for it once, for the copy, and so does the script.
baws crt install --version v2.2.0
scripts/install-crt.sh --prebuilt --version v2.2.0
scripts/install-crt.sh --prebuilt --version v2.2.0 --attestation require   # stop if the provenance cannot be checked
sudo scripts/install-crt.sh --remove

# Linux, macOS, Windows (Git Bash): into aws/crt/vendor of a clone, in place of scripts/build-crt.sh
scripts/install-crt.sh --prebuilt --version v2.2.0 --vendor
```

The archive's SHA-256 has to be the one in the release's `SHA256SUMS`, and every file inside has
to match the archive's manifest. When GitHub's CLI `gh` is installed and logged in, GitHub also
has to confirm that the file was built by this repository's release workflow, on GitHub's
runners, from that tag. Without `gh` the install goes ahead on the SHA-256 alone, which says the
file is the release's and not who built it, and the last line says
`BUILD PROVENANCE: NOT CHECKED`. `--source-digest COMMIT` also pins the commit of the tag, and
`--sha256 HEX` a sum you recorded. When no archive fits the system (musl, an older glibc, another
processor, macOS on x86-64) the script installs nothing and exits with status 3. Building from
source stays the default of the script and trusts only the pinned sources:

```sh
git clone --depth 1 --branch v2.2.0 https://github.com/guizmaii-opensource/blood-aws.git
(cd blood-aws && scripts/build-crt.sh && sudo scripts/install-crt.sh)
```

On Windows the archive has one use,
`--vendor` in a clone: a program outside the clone that depends on `aws.crt` from Git does not
link there, because Blood, as of 0.0.25, refuses a directory outside the package on Windows; it
was not tried again on 0.0.26.
[In a project of your own](https://guizmaii-opensource.github.io/blood-aws/guide/your-project)
has the details.

Then the packages, in your project:

```sh
REPO=github:guizmaii-opensource/blood-aws@v2.2.0
blood pkg add $REPO --path aws     --caps Clock,Env,Random
blood pkg add $REPO --path aws/crt --name aws.crt --caps Clock,Env,Random --allow-ffi
blood pkg add $REPO --path aws/sqs --name aws.sqs --caps Clock,Env,Random
```

`scripts/check-consumer.sh` does this on every push with a program of its own, which it then
checks, builds and runs. Only the thirteen checked-in clients can be named this way.
One command generates the client of any other of the 458 services into
your project, as the namespace `<package>.aws.<name>` of your own package: `baws add kinesis` in
the project, or from a clone
`blood run aws.codegen.main -- add kinesis --project DIR`. The clients are
not published generated.
[In a project of your own][site-your-project] explains each step.

`baws`, the project's command-line tool since 1.1.0, needs no clone and builds no generator. Its
command line is under the compatibility promise from 1.3.0. Of the two scripts it stands in for, `scripts/install-crt.sh` stays;
`scripts/add-client.sh` was removed in 1.7.0.
There are three ways to get it:

```sh
# The bootstrap of the release: no Blood, no clone (Linux x86-64 and arm64, macOS arm64)
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v2.2.0/scripts/install-baws.sh | sh -s -- --version v2.2.0

# Homebrew (macOS arm64, Linux x86-64 and arm64)
brew install guizmaii-opensource/tap/baws

# From source, in a clone, with the Blood the clone pins
blood build baws.main --release -o baws
```

On Windows the bootstrap is `install-baws.ps1`, and [`baws`][site-baws] has the line that
fetches and runs it in PowerShell, every command and what each way checks.
There is no `baws` for a Mac with an Intel processor: Blood has no toolchain for that system.

## Which AWS Common Runtime a release targets

The AWS Common Runtime (CRT) has no version number of its own. It is nine C libraries that AWS
releases one by one, and a release of blood-aws targets one tag of each: it pins the tag and the
commit, builds them with one patch to aws-c-http, and is tested with that build and no other.

<!-- crt-releases:start (written by docs/scripts/crt-history.mjs --write, from docs/data/crt-history.json) -->
| blood-aws | Blood | AWS Common Runtime |
|---|---|---|
| 2.2.0 | 0.0.30 | [aws-lc v5.19.0](https://github.com/aws/aws-lc/releases/tag/v5.19.0), [s2n-tls v1.7.17](https://github.com/aws/s2n-tls/releases/tag/v1.7.17), [aws-c-common v1.0.8](https://github.com/awslabs/aws-c-common/releases/tag/v1.0.8), [aws-c-cal v1.0.0](https://github.com/awslabs/aws-c-cal/releases/tag/v1.0.0), [aws-c-io v1.1.5](https://github.com/awslabs/aws-c-io/releases/tag/v1.1.5), [aws-c-compression v1.0.0](https://github.com/awslabs/aws-c-compression/releases/tag/v1.0.0), [aws-c-http v1.3.3](https://github.com/awslabs/aws-c-http/releases/tag/v1.3.3) + [one patch](aws/crt/patches/aws-c-http/shutdown-without-a-stream.patch), [aws-c-sdkutils v1.0.1](https://github.com/awslabs/aws-c-sdkutils/releases/tag/v1.0.1), [aws-c-auth v1.2.1](https://github.com/awslabs/aws-c-auth/releases/tag/v1.2.1). |
| 2.1.0 | 0.0.29 | The same CRT. |
| 2.0.0, 1.8.1 | 0.0.28 | The same CRT. |
| 1.8.0 | 0.0.27 | The same CRT. |
| 1.7.1, 1.7.0 | 0.0.26 | The same CRT. |
| 1.6.0, 1.5.0, 1.4.0, 1.3.0, 1.2.0 | 0.0.25 | [aws-lc v5.19.0](https://github.com/aws/aws-lc/releases/tag/v5.19.0), [s2n-tls v1.7.16](https://github.com/aws/s2n-tls/releases/tag/v1.7.16), [aws-c-common v1.0.8](https://github.com/awslabs/aws-c-common/releases/tag/v1.0.8), [aws-c-cal v1.0.0](https://github.com/awslabs/aws-c-cal/releases/tag/v1.0.0), [aws-c-io v1.1.5](https://github.com/awslabs/aws-c-io/releases/tag/v1.1.5), [aws-c-compression v1.0.0](https://github.com/awslabs/aws-c-compression/releases/tag/v1.0.0), [aws-c-http v1.3.2](https://github.com/awslabs/aws-c-http/releases/tag/v1.3.2) + [one patch](aws/crt/patches/aws-c-http/shutdown-without-a-stream.patch), [aws-c-sdkutils v1.0.1](https://github.com/awslabs/aws-c-sdkutils/releases/tag/v1.0.1), [aws-c-auth v1.2.1](https://github.com/awslabs/aws-c-auth/releases/tag/v1.2.1). |
| 1.1.0, 1.0.0, 0.7.0 | 0.0.23 | The same CRT. |
| 0.6.0, 0.5.0, 0.4.0 | 0.0.23 | The same nine tags. Built from source only, by an earlier `build-crt.sh`: 0.7.0 is the first release with archives. |
| 0.3.0, 0.2.0 | 0.0.22 | The same CRT. |
| 0.1.0 | 0.0.19 | The same nine tags. Built from source only. Each library was pinned by its tag alone, with no commit, and aws-c-http was built without the patch. |

The nine tags of 2.2.0 are those of every release since 1.7.0, and its CRT, with the commits, the patch and the script that builds it, is that of every release since 1.7.0.
<!-- crt-releases:end -->

- **The archive of a release is that CRT.** What `baws crt install --version v2.2.0` and
  `scripts/install-crt.sh --prebuilt` install was built by the release workflow from exactly
  these tags, at the pinned commits, with the patch. On Windows the archive holds seven of the
  nine: the CRT uses Windows's own TLS and cryptography there, so s2n-tls and AWS-LC are left out.
- **Where the list is.** `scripts/build-crt.sh --pins`, in a clone at the tag, prints each
  library with its tag and its commit: the table at the top of
  [scripts/build-crt.sh](scripts/build-crt.sh) is the authority, and
  [aws/crt/patches](aws/crt/patches) holds the patch. Each archive says the same of itself in its
  `MANIFEST.txt`, in the lines `library:`, `patch:` and `build-script:`; installed, that file is
  `/usr/local/lib/blood-aws-crt/MANIFEST.txt`.
- **A CRT you build yourself.** Only the pinned tags are built and tested, so they are the only
  ones known to work: the binding is compiled against these headers, and nothing says what
  another tag of a library does. `baws doctor` reads the manifest of an installed archive. One
  of another release than the project's is held against the pins of the release `baws` is of:
  the same CRT under another number is a note, and another CRT is a finding that names the
  first library, patch or build script that differs. A CRT built on the machine has no manifest:
  `doctor` notes that, and has nothing to hold it against.
- **When a pin moves** the release notes say so, and this table gets a row.
  [Compatibility][site-compatibility-crt] has the table with the commits and what the promise
  says about the CRT.

## Every service

The runtime speaks all the protocols of AWS's models, so every service can be generated. On
the models of 2026-12-30:

| Protocol | Services | Operations | Among them |
|---|---:|---:|---|
| restJson1 | 274 | 10,756 | Lambda, API Gateway, EKS, Bedrock, IoT, EventBridge Scheduler |
| awsJson1_1 | 102 | 5,663 | KMS, ECS, Kinesis, Secrets Manager, SSM, CloudWatch Logs |
| awsJson1_0 | 54 | 1,600 | DynamoDB, SQS, Step Functions |
| awsQuery | 15 | 1,197 | IAM, STS, SNS, RDS, CloudFormation, Auto Scaling, ELB, SES, Redshift, ElastiCache |
| ec2Query | 1 | 869 | EC2 |
| restXml | 4 | 462 | S3, S3 Control, CloudFront, Route 53 |
| rpcv2Cbor | 8 | 320 | EventBridgeV2, CloudWatch Omni, AWS Context, AWS Assurance |
| **Generated** | **458 of 458** | **20,867 of 20,867** | 2.05 million lines of Blood |

No operation is left out. The 23 operations that only receive a stream of events are
generated, Kinesis `SubscribeToShard` over HTTP/2 among them, and so are the 10 that send
events while they receive them, and a second function for each of the 29 whose answer is a stream of bytes and each of the 14 whose request body is one: see
[Streams][site-streams]. CI type-checks every generated client on every push; generated does
not mean called. [The website][site-services] has a searchable table of every
service.

```sh
# AWS's models, at the pinned commit
scripts/fetch-models.sh api-models-aws

# The checked-in clients, in place
scripts/generate.sh api-models-aws/models

# All 458, into a workspace of their own
scripts/generate.sh --all api-models-aws/models /tmp/all-aws
```

`scripts/generate.sh` lists the services to check in: add a line for a new one, and depend on
its package. `blood run aws.codegen.main -- add kms` fetches the
model of one service at the pinned commit, checks its size and its SHA-256, writes `aws/kms`
and type-checks it, and `blood run aws.codegen.main -- list` prints the 458 services. The
line in `scripts/generate.sh` is then for a client that is to be checked in.
The same model always gives the same bytes, so after a model update `git diff`
shows what changed in the API. Or declare the operations you need by hand, as
[examples/handwritten.blood](examples/handwritten.blood) does for KMS.

## How it fits together

```text
        your code            needs { aws.s3.S3 }
            |
     aws.s3.S3.Live          derived at compile time from the service declaration
            |
        aws.Call             Call.Live(config), wrapped by a retry layer, Call.Logged
            |
 aws.Signer + aws.Transport  interfaces, in pure Blood
            |
      aws.crt.Live           one C file (aws/crt/shim.c) over the AWS CRT
```

Each protocol is one module of the runtime, and the generated code only says where things go:

```blood
@derive(aws.RestInput)
pub struct DeleteScheduleInput {
    @aws.Http(label: "Name")                        // a segment of the path
    pub name: str
    @aws.Http(query: "groupName")                   // a query parameter
    pub group_name: Option<str> = .None
    @aws.Http(query: "clientToken", token: true)    // made by the client when left unset
    pub client_token: Option<str> = .None
}

@derive(aws.Client)
@aws.api(
    sdk_id: "Scheduler", endpoint_prefix: "scheduler", signing_name: "scheduler",
    protocol: "restJson1", version: "2021-06-30", endpoint_rules: aws.scheduler.endpoint_rules,
)
pub shareable service Scheduler {
    @aws.op(name: "DeleteSchedule", method: "DELETE", uri: "/schedules/{Name}")
    fn delete_schedule(input: DeleteScheduleInput) -> DeleteScheduleOutput fails { aws.Error } { fail aws.internal.not_provided("aws.scheduler.Scheduler.delete_schedule") }
    // ...
}
```

The body of an operation is what a layer answers that does not write it. `Scheduler.Live`
writes every one. A fake in a test writes those it needs.

| Path | Package | What it is |
|---|---|---|
| `aws/` | `aws` | The runtime, in pure Blood: the protocols, the endpoint rules engine, retries, pagination and waiters, checksums, idempotency tokens, a SigV4 signer that also presigns, bearer tokens, answers read as they arrive, request bodies written piece by piece, the event-stream codec, errors, configuration, and the derivers |
| `aws/crt/` | `aws.crt` | The binding to the CRT: `shim.c`, and the layers that provide transport, signing and credentials |
| `aws/s3transfer/` | `aws.s3transfer` | A transfer manager for Amazon S3, written by hand over the generated client. |
| `aws/lambda_runtime/` | `aws.lambda_runtime` | A runtime for AWS Lambda, written by hand: a Blood program as a Lambda function. Run under AWS's emulator of the Lambda Runtime API on every push, and on AWS Lambda in the proof on AWS. New in 1.3.0 |
| `telemetry/otel/` | `aws.otel` | The calls as OpenTelemetry spans, written by hand on Blood's `otel` package: one CLIENT span for each call, by the semantic conventions for AWS SDKs, and its context on the requests. The runtime has the hook, `aws.Telemetry`, and does not depend on `otel`. Tested offline and against a stand-in; the OpenTelemetry Collector takes the spans in CI, and one trace reached AWS X-Ray in the proof on AWS. `telemetry/` is a workspace of its own, since its packages depend on packages of Blood's that are fetched, and the workspace at the root depends on nothing that is. New in 1.4.0 |
| `telemetry/metrics/` | `aws.metrics` | The calls as metrics, written by hand on Blood's `metrics` package: a histogram of durations and counters of tries and of errors, as Prometheus text. New in 1.4.0 |
| `aws/xray_sampler/` | `aws.xray_sampler` | A sampler by the sampling rules of AWS X-Ray, written by hand over the generated client of X-Ray: it fetches the rules and the targets, and says which traces are recorded. Held against the OpenTelemetry sampler for X-Ray test by test, and run against X-Ray in the proof on AWS, where it fetched the rules of an account and X-Ray took its statistics. **Experimental**: outside the compatibility promise, so it may change in a minor release. New in 1.6.0 |
| `telemetry/otlp/` | `aws.otlp` | The metrics of a registry of Blood's `metrics`, those of `aws.metrics` among them, sent to a collector as OpenTelemetry metrics over OTLP/HTTP, in protobuf or JSON. The OpenTelemetry Collector takes them, in CI. New in 1.6.0 |
| `aws/s3/`, `aws/sqs/`, ... | `aws.s3`, `aws.sqs`, ... | The thirteen checked-in clients; the thirteenth, `aws.xray`, from 1.6.0, for the sampler. Generated: do not edit |
| `aws/s3test/`, `aws/sqstest/`, ... | `aws.s3test`, `aws.sqstest`, ... | The test layer of each checked-in client but Amazon EC2's, `aws.sqs.Sqs.Test`: the client for a test, which answers what the test scripted. Generated: do not edit. New in 1.3.0 |
| `codegen/` | `aws.codegen` | The generator: Smithy JSON in, a Blood package out |
| `conformance/` | `aws.conformance` | Runs the endpoint tests AWS's models carry |
| `baws/` | `baws` | The command-line tool: `baws add kinesis` in a project, `list`, `doctor`, `crt install`, `lambda package`. New in 1.1.0 |
| `tools/` | `aws.tools` | The repository's own tools, which the scripts run: the check of the public surface and three more. New in 1.5.0 |
| `examples/` | `examples` | Seventeen runnable programs, and the snippets the website shows |
| `scripts/` | | Building the CRT, generating, fuzzing, and the checks below |
| `api/` | | The public declarations the compatibility promise covers, written down, and the releases whose generated code is kept compiling |
| `docs/` | | The [website][site], and the [research write-up](docs/research.md) that started this |

### Where a call goes

The model of a service says where it lives, as an endpoint rule set: a small decision tree
over the region, FIPS, dual stack, a custom endpoint and, for a few services, members of the
request. The generator writes it next to the client (`aws/iam/endpoint_rules.blood`), and
`aws.Call.Live` evaluates it for every call with `aws.rules`, an interpreter of the rules
language in pure Blood. The answer is the URL and what to sign for:

| Call | Goes to | Signed for |
|---|---|---|
| IAM, from any commercial region | `iam.amazonaws.com` | `us-east-1` |
| IAM, from `cn-northwest-1` | `iam.cn-north-1.amazonaws.com.cn` | `cn-north-1` |
| SQS in `us-east-1` with `use_fips` | `sqs-fips.us-east-1.amazonaws.com` | `us-east-1` |
| Lambda in `eu-west-1` with `use_dual_stack` | `lambda.eu-west-1.api.aws` | `eu-west-1` |
| S3, bucket `my-bucket` | `my-bucket.s3.eu-west-1.amazonaws.com` | `eu-west-1` |
| S3, bucket `my.bucket` | `s3.eu-west-1.amazonaws.com/my.bucket` | `eu-west-1` |
| S3, an access point ARN in `us-west-2` as the bucket | `name-123456789012.s3-accesspoint.us-west-2.amazonaws.com` | `us-west-2` |
| S3 Control, account `123456789012` | `123456789012.s3-control.eu-west-1.amazonaws.com` | `eu-west-1` |
| Kinesis `PutRecord` with a stream ARN | `123456789012.data-kinesis.eu-west-1.amazonaws.com` | `eu-west-1` |
| Anything, with `endpoint_url` | that URL, an S3 bucket in its host name, or in its path when the host is an IP address or `s3_addressing_style` is `.Path` | the client's region |

The regional pattern `https://{service}.{region}.amazonaws.com` is wrong for 103 of the 458
services in some partition, and for 96 of them in the commercial one, so this is what makes
IAM, Route 53, CloudFront, WAF and the newer `api.aws` services reachable without an override.
`aws.Config.from_env` reads `AWS_USE_FIPS_ENDPOINT` and `AWS_USE_DUALSTACK_ENDPOINT` next to
the region and `AWS_ENDPOINT_URL`, and `AWS_ACCOUNT_ID_ENDPOINT_MODE`,
`AWS_REQUEST_CHECKSUM_CALCULATION` and `AWS_RESPONSE_CHECKSUM_VALIDATION`. A switch among them is
`true` or `false`, and anything else is refused.

A call to DynamoDB, DynamoDB Streams, EventBridgeV2 or Kinesis goes to the endpoint of the
account of the credentials, `{account}.ddb.{region}.amazonaws.com` for DynamoDB, when the
credentials name one: `account_id_endpoint_mode: .Disabled` keeps it on the regional
endpoint. The 32 operations of Amazon Timestream that go to a discovered endpoint need the
layer `aws.Call.Discovery`.

`endpoint_discovery: .Enabled`, or
`AWS_ENDPOINT_DISCOVERY_ENABLED=true`, has that layer discover an endpoint for the 46
operations of DynamoDB that allow it too, and a discovered address then stands in for the
endpoint of the account. It is off by default, as in the AWS SDKs. The layer
`aws.Call.S3Redirect` sends a call that S3 refuses because its bucket is in another region
once more, to that region when it is in the partition of the settings, and remembers the
region once S3 has answered there. Nothing is followed without it. `aws.s3control` sends the ARN
of an access point or a bucket on an outpost to `s3-outposts.{region}.amazonaws.com`.

## What is tested

| What | How | What it shows |
|---|---|---|
| The runtime | `blood test aws` | The protocols, against Smithy's own protocol tests for awsQuery, ec2Query and rpcv2Cbor; the CBOR reader on the examples of RFC 8949; the event-stream codec on the test vectors the AWS SDKs share; the rules engine on Smithy's tests of its functions; retries, tokens, errors, configuration, answers read as they arrive, bodies written piece by piece, calls that send events while they are answered. All against a scripted transport, with no network |
| SigV4 | `blood test aws`, `blood test aws/crt` | The signer in Blood and the CRT's both reproduce AWS's published signatures, the Amazon S3 examples included, and agree with each other. The signatures of the events of a stream, computed in Blood, are those of the test vector of the CRT's signer. A presigned URL has the signature of the example in the Amazon S3 API reference and of eleven `query-*` vectors of aws-c-auth |
| The binding | `blood test aws/crt` | Requests over a real socket to a server inside the test, error mapping, refusal of malformed input, responses read while the server is still sending, and HTTP/2 without TLS against a peer the test plays |
| The generator | `blood test codegen` | Reading models, naming, rendering, and the twelve generated clients called against a fake `aws.Call`, most of them with the requests and responses of their API references |
| The C shim | `scripts/check-shim.sh` | `shim.c` driven from C, concurrently, through its timeout and failure paths, through responses read as they arrive and through HTTP/2 without TLS, under ASan + UBSan and under TSan. No reports |
| Every client | `scripts/generate.sh --all`, `scripts/check-clients.sh` | All 458 generated services type-check together with the runtime |
| Endpoints | `blood run aws.conformance.main` | The 14,889 endpoint tests AWS's models carry pass on the models, and again on the rule sets the generated packages carry |
| Fuzzing | `blood test aws`, `scripts/fuzz.sh` | 28 targets give the readers of CBOR, JSON, XML, event streams, headers, dates and endpoint rules inputs made by mutation, from a fixed seed in `blood test` and for as long as asked with the script. Three readers are held against decoders written apart from the library |
| End to end | `scripts/integration.sh` | The seventeen examples, and a client generated on the spot, against [AWS Emulator](https://github.com/aws/aws-emulator), over TLS. One of them is a run under load, `scripts/integration.sh load`: two minutes of verified calls from 64 tasks at once, then refusals and cancellations. Each protocol is spoken there, and generated pages and waiters are called in each. The emulator verifies every signature itself: of 21 requests signed by hand it has to refuse the fourteen that are signed wrongly, changed, not signed or past their time, and answer the seven others |
| The public surface | `scripts/check-surface.sh`, `scripts/check-generator-compat.sh` | New in 1.0.0. The declarations the compatibility promise covers are those written down in `api/surface.txt`, and none of them names a type that is not covered. Clients written by the generator of the commit under test, and by those of the releases listed in `api/generator-compat.txt`, type-check against the runtime: the list holds every earlier minor of the current major, `v2.0.0` today |
| AWS itself, without an account | `scripts/check-real-aws.sh` | One request to the real Amazon SQS, signed with credentials AWS does not know. AWS answers over TLS, verified against the system's trust store, and refuses them |
| The telemetry workspace | `scripts/check-telemetry.sh` | New in 1.4.0. `telemetry/` is fetched, checked, linted and tested with the runtime of the checkout, and its program is run against a stand-in for Amazon SQS and one for an OpenTelemetry collector, and then against the OpenTelemetry Collector itself, a pinned `otelcol` whose output is read. `scripts/check-consumer-telemetry.sh` adds `aws.otel` and `aws.metrics` to a program outside the repository with `baws add otel metrics` |
| From another project | `scripts/check-consumer.sh` | A program outside the workspace fetches the packages with `blood pkg add`, is refused until it grants their capabilities, then builds and sends a signed request |
| The client of any service | `scripts/check-add-client.sh` | The client of Amazon Kinesis is generated into a program outside the workspace, which then builds and runs as far as the connection, to a port nothing listens on. The refusals come with their exit statuses |
| The CRT archives | `scripts/package-crt.sh --build`, `scripts/check-prebuilt.sh --install` | The CRT is built and packed as a release does it, for Linux x86-64 and arm64, macOS arm64 and Windows x86-64. The installer refuses what it must, installs the archive, and a program outside the workspace links against it. With `--vendor` the archive is unpacked into the clone, and an example built on it sends one request to the real Amazon SQS. On Windows only the refusals and the `--vendor` steps run |
| The website | `blood test examples` | Every snippet of the guide compiles and does what its page says |

[`.github/workflows/ci.yml`](.github/workflows/ci.yml) runs all of it on every push, except the longer
runs of `scripts/fuzz.sh`, which are weekly, on Linux x86-64, in about five minutes once its caches are warm. The type check, the tests, the build of
the examples, the request to AWS itself and the program outside the workspace run again on
Linux arm64 and on macOS arm64, and all of those but the last on Windows x86-64. A whole run
is over after about ten minutes.
[What is tested][site-testing] and
[Contributing and CI][site-contributing] have the details.

None of that holds credentials of AWS. On every push AWS Emulator stands in for AWS, and the
request CI sends to the real Amazon SQS is answered by AWS with
`UnrecognizedClientException`, which exercises TLS, the request format and error decoding
against the real service. What runs with real credentials is [the proof on AWS
itself][site-aws-proof], new in 1.7.0: a workflow started by hand, and once a week for five of
its parts where a repository names a role. It makes real things in an account, asks them
through the library and deletes them. Each of its seventeen parts has passed, in one account
and one region, over three runs of 29 December 2026 and not in one, with the code of 1.7.0; all
but `refresh` have passed with the code of 2.0.0, over three runs of 31 December 2026,
and with the code of 2.1.0, in one run of the same day. That page has each
part, what it shows, and what the runs found. What no part calls, bearer tokens and endpoint
discovery among them, has met the emulator or scripted peers alone.

## Limits

- **Run against AWS itself in part**, as said above: each of the seventeen parts of the proof
  has passed, and a part shows nothing of the operations it does not call. Whatever the items
  below do not say was run on AWS, was not.
- **Blood is early pre-alpha** and makes no compatibility promise. A later Blood may not
  compile this. When Blood breaks source, a minor version of blood-aws follows it and lists
  what a program has to change: [Compatibility][site-compatibility].
- **Calls that go both ways, and HTTP/2, have met two services.** The 10 operations that send
  events while they are answered, and Kinesis `SubscribeToShard`, go over HTTP/2. On AWS, in
  the proof, Amazon Transcribe answered `StartStreamTranscription`, one of the 10, and Kinesis
  served `SubscribeToShard`, over HTTP/2 and TLS (ALPN `h2`). The other nine have been
  answered by nothing: AWS Emulator has no HTTP/2, and on every push HTTP/2 runs against
  scripted peers on the loopback address, without TLS. A connection of HTTP/2 carries one exchange at a time: nothing is
  multiplexed. The events are signed in Blood, not by the CRT, and checked against the CRT's
  test vector. A member of an event that travels as a header of its message is written and read,
  and nothing has run against SageMaker, the one service that has such members. Such a call is
  never retried.
- **Events that are only read** have met AWS Emulator for two services, Amazon Bedrock
  Runtime and AWS Lambda, and on AWS, in the proof, AWS Lambda, Kinesis and CloudWatch Logs;
  for the others they have met scripted servers. A message of an event
  stream is at most 25,296,912 bytes.
- **A body written piece by piece gets a checksum from the client in one case**: in a
  trailer, for S3 over HTTPS. It is never retried. Amazon S3 wants its length first; a service that signs the
  body, as Glacier and Lambda do, wants its SHA-256 first.
- **SigV4A needs the CRT.** The layers of `aws.crt` sign SigV4A, for S3
  Multi-Region Access Points and the few other endpoints that ask for it. The signer
  written in Blood refuses a call that takes nothing else. A bearer token is one you bring, or one read from an
  IAM Identity Center session.
- **Presigned URLs for Amazon S3 only.** `aws.s3.presign` has a function for
  each of 114 operations, and `aws.Call.presign` takes a request written by hand. The
  signatures are those of the example in the Amazon S3 API reference, of eleven vectors of
  aws-c-auth and of URLs signed by botocore. A presigned `PUT` and `GET` have met AWS Emulator,
  sent by the client and by curl, and Amazon S3 in the proof on AWS, as has a presigned POST. Ten operations of EC2, RDS, Neptune and DocumentDB that take a presigned URL of
  themselves, EC2 `CopySnapshot` among them, are given one.
- **S3 has layers you add.** Directory buckets need the layer `aws.Call.S3Express`. A
  redirect to the region of a bucket is followed with the layer `aws.Call.S3Redirect` and
  not without it, to a region of the same partition alone, and never for a body written
  piece by piece. The transfer manager, `aws.s3transfer`, resumes nothing, copies no
  directory and reports no progress.
  A request
  whose body is at hand carries a CRC32, or the checksum of the algorithm it names, and an
  answer that states a checksum is checked against its body, or refused when it states only one the
  client cannot compute. That puts new headers on
  `PutObject`, `UploadPart` and `GetObject` by default: a store that speaks S3's protocol and
  refuses them needs `request_checksums: .WhenRequired` and
  `response_checksums: .WhenRequired` in `aws.Config`. An operation that requires a checksum
  is sent a CRC32 either way.
- **Pagination and waiters are generated, and mostly only type-checked.** 4,063 page
  functions and 434 waiters on today's models. Ten waiters and the pages of seven operations
  are called by tests, against a fake. Fourteen waiters and the pages of ten operations are
  called by the examples against AWS Emulator, at least one in each protocol. On AWS, in the
  proof, a waiter of DynamoDB and pages and waiters of Amazon S3 ran, and no more than a few.
- **The retry strategies have met little of AWS.** They run against scripted answers. Against
  AWS Emulator one throttled call of Lambda is sent three times, and on AWS Lambda, in the
  proof, the same. The part `load` of the proof held `Simple`, the standard strategy and a
  retry quota to their tries and their pauses on a table DynamoDB throttles; of the adaptive
  strategy it records what it did and holds it to nothing. That was 1.7.0, and the pauses and the
  costs have changed since, to those of the AWS SDK for Java. A
  default that follows the AWS SDKs may change in a minor version.
- **The endpoints of an account and endpoint discovery have met no service in a check**, AWS or
  emulator: no part of the proof on AWS looks at either. Timestream needs the layer `aws.Call.Discovery`, and without it its 32 discovered
  operations are refused. There is discovery for the 46 operations of DynamoDB that
  allow it, off unless `endpoint_discovery` is `.Enabled`. It needs the permission
  `dynamodb:DescribeEndpoints`.
- **Some of it has met Amazon S3 in the proof, and some nothing but scripted peers.** The checksum in a trailer and the transfer manager have met AWS Emulator,
  through the S3 example in CI, and Amazon S3 in the proof on AWS, whose part `transfer` passed:
  S3 refused the streamed uploads of 1.6.0, whose chunks were too small, and took those of
  1.7.0. SigV4A has met a Multi-Region Access Point of S3, in the proof; a directory bucket
  and the redirect to the region of a bucket have met Amazon S3 there, each in one check. The
  SSO and login profiles where they are answered with credentials, the presigned URL of a
  copy and optional endpoint discovery have met nothing but scripted peers, and so has
  `aws.s3control` but for the access points the proof makes and deletes.
- **Unions are `enum`s.** A member this client does not know is read as `Unknown`,
  without its content. End a `match` on a union or an enum of the library with `_`: a patch
  release may add a variant.
- **Dates from 1677 to 2262.** A timestamp is a `std.time.Timestamp`. A date beyond it, the
  `9999-12-31` a service sends for "never", fails the call as `MalformedResponse`, with the name of
  the member.
- **Not fuzzed: the C side.** The readers written in Blood are fuzzed. The shim and the CRT
  under it are not: that needs a harness in C.
- **One error type.** Every operation fails with one `aws.Error`, and no signature says which
  errors an operation has. `error.of(e)` of each generated package gives the structure of
  the error, with its members.
- **No futures.** A call returns when AWS has answered. The wait keeps no worker of Blood's
  pool, but signing and resolving credentials do.
- **rpcv2Cbor has met AWS Emulator, and two services of AWS**: EventBridgeV2 answers two examples on the emulator, and in the proof on AWS it answered one of them, and Amazon CloudWatch one call.
- **Windows only inside a clone**: the workspace builds there and its tests pass, but a program
  of your own cannot depend on the packages yet: Blood, as of 0.0.25, refuses the directory the CRT is
  installed in, and it was not tried again on 0.0.26. The CRT is built from source by a script, or taken from the archive
  of a release. No install from an archive has been run on macOS or Windows outside CI.

[Limits][site-limits] has every one of them in detail, and the [roadmap][site-roadmap] says
what 1.7.0 brought, what 1.7.1 fixes, what 1.8.0 and 1.8.1 move to, what 2.0.0 breaks, what 2.1.0 adds and [what follows them][site-roadmap-after].

## Documentation

The [website][site] has a guide, a page for each checked-in client and each file of the
runtime, a searchable table of all 458 services, and the research write-up. Its numbers are
computed from the sources, and its code is quoted from files the Blood compiler checks.

- **[Getting started][site-getting-started]**: from nothing to a first program.
- **[Blood in ten minutes][site-blood-concepts]**: services, layers, failures and derivers, for
  readers new to Blood.
- **Using the library**: [wiring a program][site-wiring], [credentials][site-credentials],
  [calling services][site-calling-services], [errors][site-errors], [Amazon S3][site-s3],
  [streams][site-streams], [AWS Lambda][site-lambda], [telemetry][site-telemetry],
  [testing your code][site-guide-testing].
- **More services**: [generating one][site-generating] of the 458, or
  [declaring one by hand][site-handwritten].
- **Moving to another release**: [from 2.0.0 to 2.1.0][site-upgrading-2-1-0],
  [from 1.x to 2.0.0][site-upgrading-2-0-0],
  [from 1.8.0 to 1.8.1][site-upgrading-1-8-1],
  [from 1.7.1 to 1.8.0][site-upgrading-1-8-0],
  [from 1.7.0 to 1.7.1][site-upgrading-1-7-1],
  [from 1.6.0 to 1.7.0][site-upgrading-1-7-0],
  [upgrading from 0.7 to 1.0][site-upgrading], and
  [compatibility][site-compatibility]: what a release may change, which platforms are supported,
  and that only the latest release is maintained.
- **The project**: [architecture][site-architecture], [what is tested][site-testing],
  [limits][site-limits], [roadmap][site-roadmap], and the [research][site-research] that
  started it: why the CRT, why Smithy, and what was learnt on the way.
- **[Coming from zio-aws][site-zio-aws]**: the two side by side, for Scala developers.

The site is [`docs/`](docs/), built with VitePress:

```sh
cd docs
npm ci
npm run dev      # or: npm run build && npm run preview
```

## Security

Report a vulnerability in private, through
[GitHub's advisories](https://github.com/guizmaii-opensource/blood-aws/security/advisories/new),
and not in a public issue. [SECURITY.md](SECURITY.md) says what is in scope. Only the latest
release gets fixes.

## License

[Apache License 2.0](LICENSE). The generated clients derive from AWS's
[API models](https://github.com/aws/api-models-aws), which are under the same license: see
[NOTICE](NOTICE). Programs built with `aws.crt` link the AWS Common Runtime, s2n-tls and
AWS-LC, which carry their own licenses.

<div align="center">
<br>
<sub>
An unofficial project. Not affiliated with, endorsed by or sponsored by Amazon Web Services or Anomaly.<br>
Made with 🩸 by <a href="https://github.com/guizmaii">Jules Ivanic</a>
</sub>
</div>

[site]: https://guizmaii-opensource.github.io/blood-aws/
[site-getting-started]: https://guizmaii-opensource.github.io/blood-aws/guide/getting-started
[site-contributing-clone]: https://guizmaii-opensource.github.io/blood-aws/project/contributing#clone
[site-blood-concepts]: https://guizmaii-opensource.github.io/blood-aws/guide/blood-concepts
[site-calling-services]: https://guizmaii-opensource.github.io/blood-aws/guide/calling-services
[site-wiring]: https://guizmaii-opensource.github.io/blood-aws/guide/wiring
[site-credentials]: https://guizmaii-opensource.github.io/blood-aws/guide/credentials
[site-errors]: https://guizmaii-opensource.github.io/blood-aws/guide/errors
[site-s3]: https://guizmaii-opensource.github.io/blood-aws/guide/s3
[site-streams]: https://guizmaii-opensource.github.io/blood-aws/guide/streams
[site-lambda]: https://guizmaii-opensource.github.io/blood-aws/guide/lambda
[site-telemetry]: https://guizmaii-opensource.github.io/blood-aws/guide/telemetry
[site-guide-testing]: https://guizmaii-opensource.github.io/blood-aws/guide/testing
[site-generating]: https://guizmaii-opensource.github.io/blood-aws/guide/generating
[site-handwritten]: https://guizmaii-opensource.github.io/blood-aws/guide/handwritten-service
[site-your-project]: https://guizmaii-opensource.github.io/blood-aws/guide/your-project
[site-services]: https://guizmaii-opensource.github.io/blood-aws/services/
[site-architecture]: https://guizmaii-opensource.github.io/blood-aws/project/architecture
[site-testing]: https://guizmaii-opensource.github.io/blood-aws/project/testing
[site-contributing]: https://guizmaii-opensource.github.io/blood-aws/project/contributing
[site-limits]: https://guizmaii-opensource.github.io/blood-aws/project/limits
[site-roadmap]: https://guizmaii-opensource.github.io/blood-aws/project/roadmap
[site-roadmap-after]: https://guizmaii-opensource.github.io/blood-aws/project/roadmap#after-1-7-0
[site-zio-aws]: https://guizmaii-opensource.github.io/blood-aws/project/zio-aws
[site-research]: https://guizmaii-opensource.github.io/blood-aws/research
[site-compatibility]: https://guizmaii-opensource.github.io/blood-aws/project/compatibility
[site-compatibility-crt]: https://guizmaii-opensource.github.io/blood-aws/project/compatibility#crt
[site-upgrading]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-0-0
[site-upgrading-1-2-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-2-0
[site-upgrading-1-3-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-3-0
[site-upgrading-1-4-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-4-0
[site-upgrading-1-5-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-5-0
[site-upgrading-1-6-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-6-0
[site-upgrading-1-7-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-7-0
[site-upgrading-1-7-1]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-7-1
[site-upgrading-1-8-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-8-0
[site-upgrading-1-8-1]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-8-1
[site-upgrading-2-0-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-2-0-0
[site-upgrading-2-1-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-2-1-0
[site-upgrading-2-2-0]: https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-2-2-0
[site-aws-proof]: https://guizmaii-opensource.github.io/blood-aws/project/aws-proof
[site-baws]: https://guizmaii-opensource.github.io/blood-aws/reference/baws
