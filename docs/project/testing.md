---
title: What is tested
description: The tests behind blood-aws - unit tests, SigV4 test vectors, fuzzing, the C shim under sanitizers, every generated client, the endpoint tests of the models, what the examples prove against AWS Emulator and what the emulator cannot serve - and the one thing that is not verified.
---

# What is tested

`blood test` runs {{ $n($facts.tests.total) }} tests, and none of them touches the network.

| Package | Tests |
|---|---:|
| `aws` (the runtime) | {{ $n($facts.tests.aws) }} |
| `aws.crt` (the binding) | {{ $n($facts.tests['aws.crt']) }} |
| `aws.s3transfer` (the transfer manager) | {{ $n($facts.tests['aws.s3transfer']) }} |
| `aws.lambda_runtime` (the Lambda runtime) | {{ $n($facts.tests['aws.lambda_runtime']) }} |
| `aws.xray_sampler` (the sampler by the rules of AWS X-Ray, new in 1.6.0) | {{ $n($facts.tests['aws.xray_sampler']) }} |
| `aws.codegen` (the generator, and the generated clients) | {{ $n($facts.tests['aws.codegen']) }} |
| `examples` (the snippets of this site, and the function for AWS Lambda) | {{ $n($facts.tests.examples) }} |
| `baws` (the command-line tool) | {{ $n($facts.tests.baws) }} |
| `aws.tools` (the repository's own tools, new in 1.5.0) | {{ $n($facts.tests['aws.tools']) }} |
| `proof` (the programs of [the proof on AWS](/project/aws-proof), new in 1.7.0) | {{ $n($facts.tests.proof) }} |

The three packages of [the telemetry workspace](/project/contributing#telemetry-workspace), new in
1.4.0, have {{ $n($facts.tests.telemetry) }} more, {{ $n($facts.tests['aws.otel']) }} of `aws.otel`,
{{ $n($facts.tests['aws.metrics']) }} of `aws.metrics` and {{ $n($facts.tests['aws.otlp']) }} of `aws.otlp`, which is
new in 1.6.0, and `blood test` at the root does not run them:
`scripts/check-telemetry.sh` does. The tests of the hook they are written on, `aws.Telemetry`, are
among those of the runtime.

1.0.0 had 1,220 tests. What 1.1.0 added is mostly the tests of `baws`, and 1.2.0 adds none. What
1.3.0 adds is the tests of the Lambda runtime and of `baws lambda package`, of the generated test
layers and `aws.Script`, of the tokens for a database and of S3 presigned POST. What 1.4.0 adds
is the tests of `aws.Telemetry` and of the trace headers, of the events of six more sources and
of an event with `null` members, and of response streaming: 1,490 tests. 1.5.0 has 1,614. What
it adds is the tests of the signer for Amazon CloudFront, of the tokens for Amazon ElastiCache
and Amazon MemoryDB and of `aws.Upload.discarding`, of the Extensions API and of the events of
seven more sources, of `baws add otel` and `baws lambda package --extension`, and those of
[the repository's own tools](/reference/scripts#tools): what `scripts/check-surface.sh
--self-test` ran in Python up to 1.4.0 is among them. 1.6.0 has 1,697. What it adds is the tests
of the Telemetry API and the Logs API, of the events of four more sources, of `aws.UploadScript`
and of the generated test layers that script an upload, of the sampler by the rules of AWS X-Ray,
and of `baws add otlp` and `baws add xray_sampler`. 1.7.0 has 1,740: the tests of what the
runs on AWS found (the chunks of an upload, a clock that is wrong, a profile the program names
and its region, a host name without an address, what `baws lambda package --dynamic` refuses,
an invocation handed over with `Connection: close`), and those of an internal extension, of
telemetry over TCP and of the programs of the proof on AWS. 1.7.1, a patch release, has
1,762: the 22 more are the tests of its fixes (an upload after a write that failed, the date
that corrects the clock, an error whose body is not XML, an internal extension after
`Connection: close`, an event with a whole number written as `1.0`, what `baws` reads of a
program). 1.8.0, which is 1.7.1 on Blood 0.0.27, has 1,764: one test of `baws add otel` on a
project that still has the grants of Blood 0.0.26, and one that the end of the block of
`aws.crt.Live` closes the runtime, which Blood 0.0.27 no longer lets a task see. 1.8.1, which
is 1.8.0 on Blood 0.0.28, has the same 1,764. 2.0.0 has 1,820: the tests of what 1.x made up and 2.0.0
tells or refuses, and of the runtime, the retries and the events as it has them, many of them in the place
of a test that held the old behaviour. 2.1.0 has 1,838: the tests of the events it adds, and of the
values it reads otherwise. 2.2.0 has 1,839: one more, of a DocumentDB update without its description.

With the other checks:

| Check | Command | What it shows |
|---|---|---|
| Runtime | `blood test aws` | Endpoint rules (Smithy's own tests of the rules language's functions among them), headers, error decoding, retry policy and timing, idempotency tokens, configuration and credentials from the environment, the protocols (members in the path, the query, the headers, a JSON, an XML or a CBOR body, payloads, forms), the XML and the CBOR reader and writer, the derivers, clients called from parallel tasks; answers read as they arrive, a body in pieces and a stream of events in each protocol that has one, through errors in the stream, a timeout, a connection that breaks and a stream that is closed early; request bodies written piece by piece, with a length, with a hash and with neither, through a service that refuses one half way, a transport that takes a body whole, and the layers around a call; calls that go both ways against a transport the tests play, their events signed each after the one before, unsigned under a token, refused by the service, ended and answered once, through a client declared for them and through a fake of it; the signatures of events against the vector of the CRT's own signer. The awsQuery, ec2Query and rpcv2Cbor tests are Smithy's own protocol tests, the CBOR reader also reads the examples of RFC 8949, and the event-stream codec reads the test vectors the AWS SDKs share and those of aws-c-event-stream. All against a scripted transport, with no network |
| SigV4 test vectors | `blood test aws`, `blood test aws/crt` | The signer written in Blood and the CRT's signer both reproduce AWS's published signatures, including the Amazon S3 examples, and agree with each other on SDK-shaped requests. `aws.sigv4.presign` gives the signature of the presigned `GET` in the Amazon S3 API reference and of eleven cases of the suite signed into the query string, the `query-*` files aws-c-auth checks its own signer against |
| Tokens and signed URLs that are not requests | `blood test aws`, `blood test aws/crt` | The tokens of Amazon RDS and Aurora DSQL are those of botocore's own tests, and those of Amazon ElastiCache (new in 1.5.0) what the Python sample of the [ElastiCache User Guide](https://docs.aws.amazon.com/AmazonElastiCache/latest/dg/auth-iam.html) gives with botocore; the token of Amazon MemoryDB (new in 1.5.0) is what the Python sample of the [MemoryDB Developer Guide](https://docs.aws.amazon.com/memorydb/latest/devguide/auth-iam.html) gives with botocore, with the signature the Java sample of that page gave when it was run. The signed URLs of Amazon CloudFront (new in 1.5.0) are byte for byte those of botocore's `CloudFrontSigner` under a key of RSA made for the tests, from the key in PKCS#1 and in PKCS#8, over SHA-1 and over SHA-256, each signature made a second time by the `openssl` command; the signed cookies hold the parts of those URLs; under a key of ECDSA on P-256, in SEC 1 and in PKCS#8, with its public key and without, each signature is verified under the public key, since it is another each time; a key of ECDSA whose document is damaged, holds more than a key or names no curve is refused, with the same words on every system; a URL without `http://` or `https://`, one with a parameter named as one of CloudFront's in any spelling, and a wildcard in the URL of a canned policy are refused; and what is no private key of either kind is refused without a word of it. No test gives any of them to a database, a cache, a cluster or a distribution. In the [proof on AWS](/project/aws-proof#ran), a PostgreSQL instance of Amazon RDS, a serverless cache of ElastiCache, a cluster of MemoryDB and a distribution of CloudFront took what is made for them, in the parts `rds`, `elasticache`, `memorydb` and `cloudfront`, which passed |
| CRT binding | `blood test aws/crt` | Requests over a real socket to a server inside the test, error mapping, refusal of malformed input; responses read as they arrive from a server that is still sending, by a reader that takes its time, through a timeout, a cancellation and the end of the layer, and a client that reads the events of an answer over a real connection; request bodies written piece by piece, with a length and in chunks, megabytes through a client, an upload the server refuses at once, and one nobody answers; HTTP/2 without TLS against a peer the tests play on the loopback address: a request and its answer, an exchange read while it is written, by one task and by two, a server that speaks HTTP/1.1 only, and a call that goes both ways whose signed events come back as the events of its answer |
| Generator | `blood test codegen` | Reading models, naming, breaking recursive structures, skipping what cannot be generated, rendering; the generated {{ $list($facts.clients.filter((c) => c.package !== 'aws.xray').map((c) => c.sdk_id)) }} clients called against a fake `aws.Call`, with the requests and responses of the API references, with service answers recorded in botocore's test suite and, for EventBridgeV2, with answers written from its model; and where those clients send their calls and what they sign for, through the real `aws.Call.Live`. The thirteenth checked-in client, that of X-Ray, is not among them: the tests of `aws.xray_sampler` call it through its test layer |
| C shim under sanitizers | `scripts/check-shim.sh` | `shim.c` driven from C, concurrently, through its timeout and failure paths, past its limits, through its URL rules and the proxy variables, through responses read as they arrive and held back from a reader that takes nothing, through request bodies written piece by piece to servers that read, refuse, do not read or never answer, through HTTP/2 against a peer it plays (requests with and without a body on one connection, a response read as a stream and one nobody reads, an exchange written and read at once, one closed with its body open, an upload refused with the stream reset, a peer that reads nothing, and HTTP/2 asked of a server that speaks HTTP/1.1), under ASan with UBSan and under TSan, linked against CRT builds instrumented the same way. No reports, and no CRT thread left after a runtime is freed. Every server in it speaks plain HTTP: TLS is in the two end-to-end rows below |
| Every client | `scripts/generate.sh --all`, `scripts/check-clients.sh` | All {{ $n($t.generated_services) }} generated services type-check together with the runtime |
| Endpoint rules | `aws.conformance.main` | The {{ $n($facts.conformance.model_tests) }} endpoint tests the AWS models carry pass on the rule set of each of the {{ $n($facts.conformance.models) }} models, and the {{ $n($facts.conformance.package_tests) }} of the generated services pass again on the rule set each generated package carries. Every generated operation is then asked where it goes: [see below](#endpoints) |
| Fuzzing | `blood test aws`, `blood test aws/crt`, `scripts/fuzz.sh` | 28 targets give the readers of everything a service controls bytes no service was meant to send, a fixed number of cases from a fixed seed. Three more tests hold the CBOR, JSON and event-stream readers against decoders written apart from the library. [See below](#fuzzing) |
| End to end | `scripts/integration.sh` | The {{ $facts.examples.length }} examples, and a program for a client that is generated on the spot, against AWS Emulator. Each protocol is spoken there, and generated pages and waiters are called in each. [See below](#emulator) |
| AWS itself, without an account | `scripts/check-real-aws.sh` | One request to the real Amazon SQS, signed with credentials AWS does not know. AWS answers `UnrecognizedClientException`: the name was resolved, TLS verified against the system's trust store, the request read and the error decoded |
| A Lambda function | `scripts/check-lambda.sh` | New in 1.3.0. A function written with [`aws.lambda_runtime`](/guide/lambda) is packaged by `baws lambda package` and started by `aws-lambda-rie`, the emulator of the Lambda Runtime API that AWS publishes: an event of an HTTP API answered, a failure of the handler and an event it does not read each reported as the error of its invocation, the same process serving on, a SIGTERM that ends it with status 0, a function that cannot start saying why, and, new in 1.4.0, the same function streaming its answer, which the emulator takes and hands over whole. For x86-64, and for arm64 both under QEMU and, from 1.5.0, on an arm64 runner. New in 1.5.0: an [external extension](/guide/lambda#extensions) is packaged as a layer and started by the emulator beside the function, on x86-64 and on the arm64 runner, not under QEMU: it registers, is told of two invocations and of the shutdown, and tells of a failure to start. The tests of the package play the Runtime API over a real socket, and in memory. **Nothing in this check runs on AWS Lambda**: the part `lambda` of [the proof on AWS](/project/aws-proof#parts) does |
| The telemetry workspace | `scripts/check-telemetry.sh` | New in 1.4.0. `telemetry/`, where `aws.otel` and `aws.metrics` live apart from the root workspace because they depend on packages of Blood's that are fetched: fetched, checked, linted and tested with the runtime of the checkout, and its program run against a stand-in for Amazon SQS and one for an OpenTelemetry collector, whose requests and spans are then read. From 1.5.0 the program is also run against the OpenTelemetry Collector itself, a pinned release of `otelcol` that `scripts/fetch-otelcol.sh` fetches and holds against a SHA-256: the spans are sent as protobuf and as JSON and read from what the Collector wrote out, and the Collector scrapes the metrics the program printed. [What that shows and what it does not](/project/limits#telemetry). `scripts/check-consumer-telemetry.sh` adds the two packages to a program outside the repository, from 1.5.0 with one `baws add otel metrics`, as the next row does for the runtime |
| From another project | `scripts/check-consumer.sh` | A program outside the workspace adds the runtime, the binding and a client with `blood pkg add`, is refused until it grants their capabilities, then type-checks, builds against an installed CRT and sends a signed request. CI runs it twice on every push: from a tag of a repository made out of the checkout, and from the pushed commit as GitHub serves it. For a pushed tag it runs a third time, by the tag's name |
| The client of any service | `scripts/check-add-client.sh` | The client of Amazon Kinesis is generated into a program outside the workspace, by `add` from a clone. A second run changes nothing, a run over an older client says what changed, and the refusals come with their exit statuses. With the models of a checkout, a model whose shape name is Blood source is refused. The program is type-checked, built against an installed CRT and run against a port nothing listens on: it gets as far as the connection, and no request is sent. In the clone itself the client of KMS is generated as a package |
| The CRT archives | `scripts/package-crt.sh --build`, `scripts/check-prebuilt.sh --install` | The CRT is built and packed the way a release does it, for Linux x86-64 and arm64, macOS arm64 and Windows x86-64. On another machine, or for macOS on the one that built it, the installer refuses what it must: a changed archive, changed sums, links, names that lead outside, a manifest that does not match, a system that is too old. Its questions to `gh` are checked against a script that plays `gh`, not against GitHub. Then the archive is installed under `/usr/local`, and a program outside the workspace links against it and runs. Last, `--vendor` unpacks it into the clone, and an example built on it sends one request to the real Amazon SQS. On Windows only the refusals and the `--vendor` steps run. Outside CI, on the pre-release `v0.7.0-rc.1`: the release workflow built, attested and attached the four archives and `SHA256SUMS`, the installer installed the one for Linux x86-64 and a program outside the checkout linked against it, and `gh attestation verify` passed for the archives of Linux, macOS and Windows and refused a wrong tag. No install from the archive of a release has been run on macOS or on Windows outside CI |
| `baws`, in a project | `scripts/check-add-client.sh --baws`, `scripts/check-prebuilt.sh --baws` | New in 1.1.0. The steps of the two rows above once more, with a built `baws` where they run the generator of a clone and `scripts/install-crt.sh`: `baws add`, the way without a clone, and `baws crt install` |
| `baws`, where nothing was built | `scripts/check-baws-runs.sh` | New in 1.1.0. A built `baws` runs in an empty directory, with an empty home, a bare environment and no Blood: `version` names the version of the checkout, or of a tag with `--tag`. CI runs it on a machine other than the one that built the program, except on macOS, where a push has one job for both |
| The bootstraps of `baws` | `scripts/check-install-baws.sh`, `scripts/check-install-baws-ps1.sh` | New in 1.1.0. `install-baws.sh` and `install-baws.ps1` against releases made up in a temporary directory: a good install, and every refusal, among them a changed program, changed sums, a version that is none and a system no release carries a `baws` for. Nothing is fetched |
| The Homebrew formula | `scripts/check-brew-formula.sh` | New in 1.1.0. The formula `scripts/brew-formula.sh` writes from the sums of a release names each program with its SHA-256, and, where `ruby` is installed, is run against a stand-in for Homebrew that plays each system. Homebrew itself is not run by this check. From 1.4.0 the release workflow runs `brew style` on the formula of a release and of a dry run, and after a release `brew install` from the tap |
| This site's snippets | `blood test examples` | Every snippet of the guide compiles, and the functions they show do what the pages say |
| The public surface | `scripts/check-surface.sh` | New in 1.0.0. The public declarations [the compatibility promise covers](/project/compatibility#covered) are those written down in `api/surface.txt`. A declaration that is added, changed or removed fails the check until the file is updated in the same change, so no such change goes unseen. Written in Blood from 1.5.0, in `tools/`: its own tests change a small tree one way after another, and each change has to be put in its class |
| Clients of earlier generators | `scripts/check-generator-compat.sh` | New in 1.0.0. For each tag in `api/generator-compat.txt`, the generator of that tag writes the clients of 27 services, and they type-check against the runtime of the checkout. The list holds every earlier minor of the current major, `v2.0.0` today; CI runs it for the commit under test as well |

Two of those checks cover the
[pages and the waiters](/guide/pagination-concurrency#pages). `blood test aws` runs the pages and a
waiter of a service written by hand, on a clock that sleeps for no time, and the JMESPath evaluator
on expressions of the waiters of the models. `blood test codegen` reads the marks of a model, and
calls the pages of seven operations and ten waiters of the generated DynamoDB, S3, IAM and EC2
clients against a fake `aws.Call`. No other generated page or waiter is called by a test. The
examples call pages and waiters of every protocol [against the emulator](#emulator). On AWS, a
waiter of DynamoDB and pages and waiters of Amazon S3 ran in parts of the proof that passed
([What has run on AWS](/project/aws-proof#ran)), and no other.

CI runs all of it on every push, except the longer runs of `scripts/fuzz.sh`, which are [weekly](#fuzzing),
and what a row says ran outside CI or runs at a release: see [Contributing and CI](/project/contributing#ci).

## End to end {#emulator}

The examples run against [AWS Emulator](https://github.com/aws/aws-emulator), AWS's own local
emulator. They reach it the way they reach AWS: over TLS, trusting the certificate it publishes
(`AWS_CA_BUNDLE`), with the keys it makes for the run, which the CRT's default chain reads from a
shared credentials file.

**The emulator stands in for AWS.** That is a decision of the project, and the pages of this site
say so wherever it matters. Nothing that runs on a push has credentials of AWS; what does is
the proof on AWS itself, new in 1.7.0, which runs when it is started: see
[Not verified](#not-verified). What the emulator answers is
an emulator's answer. Where this page says a call was answered, it was answered there, unless it
names a part of the proof.

### What CI proves there {#matrix}

Every push runs `scripts/integration.sh`, and a run fails when any line of this table does not
hold. The programs are [the examples](/guide/examples).

| Protocol | Service | Calls answered | Generated pages | Generated waiters |
|---|---|---|---|---|
| awsJson1.0 | DynamoDB, SQS | `dynamodb`, `sqs`, `list` | `ListTables`, `Scan`, SQS `ListQueues` | `TableExists`, `TableNotExists` |
| awsJson1.1 | Kinesis, a client generated in the run | `kinesis` | `ListStreams` | `StreamExists`, `StreamNotExists` |
| restJson1 | EventBridge Scheduler, Lambda, Bedrock Runtime | `scheduler`, `lambda`, `bedrock` | `ListScheduleGroups`, `ListFunctions` | `FunctionActiveV2` |
| restXml | Amazon S3 | `s3`, `s3checks` | `ListObjectsV2` | `BucketExists`, `BucketNotExists`, `ObjectExists`, `ObjectNotExists` |
| awsQuery | IAM, SNS, STS | `iam`, `sns`, `session` | `ListRoles` | `RoleExists` |
| ec2Query | EC2 | `ec2` | `DescribeSubnets` | `VpcAvailable`, `SubnetAvailable` |
| rpcv2Cbor | EventBridgeV2 | `eventbridgev2` | `ListEventBuses` | `EventBusActive`, `EventBusDeleted` |

EventBridge Scheduler has no waiter in its model. The pages are asked for in sizes so small that
each listing takes more than one request.

And by kind of call:

| What | Proven by | How |
|---|---|---|
| A signature the service checks | `signatures`, and the last step of every run | 21 requests signed by hand, fourteen that have to be refused and seven that have to be answered. One signed with another secret, one whose body or signed header changed, one of a key nobody knows, one signed an hour ago, one not signed and a presigned URL that was changed or is past its time are refused, each beside the same request intact, which is answered. An upload to Amazon S3 whose body was changed after signing is refused, and the object stays the one that was signed. Both signers sign: the one written in Blood and the CRT's. The run ends with a whole example signed with another secret, which has to fail as `SignatureDoesNotMatch` |
| An answer read as it arrives | `s3` | An object of five megabytes read back piece by piece, its SHA-256 compared with what was sent |
| A stream of events | `bedrock`, `lambda` | `ConverseStream`, `InvokeModelWithResponseStream` and Lambda `InvokeWithResponseStream`. The emulator runs no model, and frames a text of its own in the events of Bedrock |
| A body written piece by piece | `s3`, `s3checks` | An object of 3 MiB through `put_object_upload`, read back and compared. One with a CRC64NVME in the trailer, which S3 then states for the object |
| Checksums | `s3checks` | CRC32, CRC32C, CRC64NVME, SHA-1 and SHA-256 on a put, and on the get the client holds the bytes against. The five checksums of the body are written in the program. For each algorithm, a checksum of another body is refused as `BadDigest` and leaves no object, and a body that changes on the way back fails as `ChecksumMismatch` after three tries |
| The transfer manager | `s3`, `s3checks` | 5 MiB and eleven bytes up in two parts and back in three ranges, checked against the CRC32 S3 states. A body of unknown length, in two parts |
| Presigned URLs | `s3`, `s3checks`, `signatures` | A `PUT` and a `GET` sent by the client's transport, and by curl, a program that is not this library. A URL past its time is refused with 403 `AccessDenied` |
| A retry | `lambda`, `s3checks` | Lambda answers 429 `TooManyRequestsException` to a function without concurrency, and `aws.Call.Retry` sends the call three times. The run fails on any other count |
| Errors read by their codes | every example | Among them 409 `ResourceAlreadyExistsException` over rpcv2Cbor, `BadDigest` over restXml, and Kinesis's over awsJson1.1 |
| Temporary credentials | `session` | The key, secret and token of STS `AssumeRole` sign a call, which STS answers as the session of the role. The same without the token is refused |
| Container credentials | the step after `session` | CI serves session credentials on a local port, and an example whose only credentials are that address (`AWS_CONTAINER_CREDENTIALS_FULL_URI`) is answered |
| Many calls at once, for minutes | `load` | New in 1.0.0. 64 tasks through one runtime for two minutes, every answer held against what was sent, then refusals and cut-off calls among them: [Under load](#load) |
| A client that is not checked in | `kinesis` | The generator's `add` writes the Kinesis client in the run, and a program calls it |

One line of this proves less than it seems. A request with no signature at all is refused by the
emulator with 404 `UnknownService`: it finds the service of a request in the credential scope of
the signature, and such a request has none. That is a refusal, and not one by the check of a
signature.

### Under load {#load}

*New in 1.0.0.* Every other program makes its calls one after the other, or a few at once, and is
over in seconds. [`examples.load.main`](/guide/examples#load) is the one run that is neither: CI
runs it against the emulator on every push, with `scripts/integration.sh load`.

One `aws.crt.Live` and one `aws.Call.Retry` serve 64 tasks, over pools of 16 connections, so
most calls wait for a connection before they are sent. For two minutes each task sends, receives
and deletes messages of SQS, puts, reads and deletes items of DynamoDB, puts and reads objects of
S3 of 0 bytes, 1 KiB and 1 MiB with a checksum, writes one of 2 MiB as it comes and reads it as it
arrives, and lists its objects in pages. For twenty seconds more it makes calls that have to be
refused between those. Then, six times, half the tasks are cut off in the middle of a call while the
other half go on, and all of them make a call at once afterwards.

A run passes when all of this holds, and its log has the numbers: the calls of each operation
with their latencies, the calls a second, the requests the retry layer sent again, the memory and
the descriptors every ten seconds.

| What a passing run shows | How |
|---|---|
| No call failed that was not meant to | Every call of every task is counted with how it ended, and the count is held against the calls the client stack saw |
| No answer went to the wrong task, and none was changed | A body follows from the task and the round that sent it, and each answer is compared with it: the text of a message, each attribute of an item, the SHA-256 and the checksum S3 states of an object, the keys and sizes of a listing |
| A refusal leaves its connection fit for the next call | Six kinds of calls that have to be refused, one with no body and one on the pool of the answers read as they arrive, each refused with the code that was meant, between round trips that go on succeeding |
| A call that is cut off costs the pool nothing | The calls cut off end as `Cancelled`, the others beside them succeed, 64 at once succeed afterwards, and the process then holds no more descriptors than a pool at rest |
| Memory does not grow with the calls | The resident memory at rest after the steady part and at the end is within 32 MiB of what it was at rest twenty seconds in. The log says how small a leak that would have caught: with some 200,000 calls in between in a run of CI, less than 200 bytes a call |
| Descriptors do not grow with the calls | The process stays under four descriptors a task, the sockets of two pools and 64, read from inside every ten seconds and by the script from outside |

The checks were tried before they were trusted. Against a scripted peer, a body changed on the way
in each of the three services, a kilobyte kept with every call, a descriptor left open every
twentieth round and an operation left uncounted each failed the run, and the run without them
passed.

What it does not show:

- **Not AWS.** The emulator is on the same machine: no network that loses a packet, no load
  balancer that closes a connection, no throttling, no DNS that changes. The retry layer is in the
  stack and has little to do there.
- **Not for long.** Two and a half minutes of calls. Credentials that expire, a connection the
  service closes after an hour and a leak too slow for that time are not met. Nobody is known to
  have run a program on this library for days.
- **One shape.** 64 tasks, three services, HTTP/1.1, one Linux x86-64 runner. The calls that send or
  read a stream of events, HTTP/2, the transfer manager, and the waiters are not in it. macOS and
  Windows do not run it, and the readings of memory and descriptors are Linux's.
- **No figure to quote.** The calls a second of the log are those of one CI runner against an
  emulator beside it. They say that the run made enough calls for its checks to mean something,
  and nothing about what the library does against AWS.

### What the emulator found {#found}

It enforces what the services enforce, and that found real gaps:

- EventBridge Scheduler there refuses a schedule group without an idempotency token. That was a gap in
  the client, and is why [the client fills tokens in](/guide/idempotency).
- It refuses a schedule whose role does not exist or cannot be assumed by `scheduler.amazonaws.com`.
  That was a gap in the example.
- SNS there delivers to no queue whose policy does not let the topic send.
- STS lets nobody assume a role that does not trust them.

rpcv2Cbor was the last protocol to be spoken there: the
[EventBridgeV2 example](/guide/examples#eventbridgev2) has run there since AWS Emulator 1.0.1386, and
its calls and those of the [waits example](/guide/examples#waits) are the only ones of this protocol
that a service has answered. The emulator made the event
bus in the state `CREATING` and showed it `ACTIVE` half a second later, gave back its description and
the time of its creation, listed it, kept its tag, took an event and answered `PUBLISHED`, refused a
second bus of that name with `ResourceAlreadyExistsException` and the status 409, and deleted the
bus. The client took no change for it. That is an emulator's answer, and not AWS's: see
[Limits](/project/limits#protocols).

### A fault of the emulator {#emulator-bug}

The emulator answers Lambda `DeleteFunction` with status 204, a `content-length` of 2 and the body
`{}`. A 204 has no body, and aws-c-http refuses a 204 that announces one as a protocol error. So
the call fails in the transport although the function was deleted. It is reported as
[aws/aws-emulator#1094](https://github.com/aws/aws-emulator/issues/1094).

Until it is fixed, two things stand in CI:

- [The Lambda example](/guide/examples#lambda) takes a delete that was sent more than once and ends
  in `ResourceNotFoundException` as deleted, and says so in its output. The failed try is in the log,
  written by [`examples.Traced`](/guide/examples#traced).
- `scripts/integration.sh` deletes a second function with curl and prints the head of the answer.
  A 204 that announces a body is the emulator's. An answer with nothing wrong in it would make the
  refusal the client's, and fails the run.

Whether AWS Lambda answers the same way is not known here. Its API reference describes a 204 with an
empty body.

### What the emulator cannot serve {#emulator-cannot}

Read from the source of AWS Emulator 1.0.1397 and from the CI runs. For each, what stands in is
named, and none of it is a service:

| The emulator has no | So this is not proven there | What stands in |
|---|---|---|
| HTTP/2. Its port offers HTTP/1.1 alone, and `curl --http2` is answered in HTTP/1.1 | A call that [goes both ways](/guide/streams#duplex), Kinesis `SubscribeToShard`, HTTP/2 over TLS | The transport against peers the tests play, on the loopback address and without TLS, the shim under sanitizers against a peer it plays, and the clients against scripted transports. HTTP/2 over TLS, which is asked for in the handshake, runs in no check of a push: on AWS, the part `streams` of the proof passed with it, against Amazon Transcribe and Kinesis |
| Bearer tokens | A call signed with a token, as Bedrock's API keys | Tests against scripted transports |
| SigV4A, and multi-region access points | A call signed for several regions | The CRT's signer against AWS's published vectors, and the tests of the clients for what they sign for |
| A certificate for other names than `127.0.0.1` and `localhost` | S3 virtual-host addressing: the examples reach buckets by path | The endpoint tests of the models, which give the virtual-host URL |
| The hosts the CRT's credential providers connect to | Credentials from a web identity, from SSO and from IMDS | Tests of the binding for what is handed to the CRT, and nothing for what the CRT then does |
| A check of the checksum in an `aws-chunked` trailer | That a wrong trailer checksum is refused. The example sees that the upload is taken and which checksum S3 then states | Tests against scripted transports |
| Endpoints of its own for endpoint discovery or account ids | Both are without effect when `endpoint_url` is set, as it is for the emulator | Tests against scripted transports, and the endpoint tests of the models |

Not called there either, though nothing says the emulator could not serve it: a directory bucket, a
bucket in another region, a call of `aws.s3control`, an SSO or login profile that is answered with
credentials, a copy from another region.

Amazon S3 `SelectObjectContent` is refused there with `405 MethodNotAllowed`, as S3 refuses it to
an account that S3 Select is closed to. No operation of the awsJson and rpcv2Cbor protocols, where
the output of a call with events comes in a first message, has been answered there: Kinesis
`SubscribeToShard` is the one that was sent, and it needs HTTP/2. For those, and for a stream that
falls silent or fails half way, the events have met a scripted server on a real connection, and no
service.

No `_upload` function other than Amazon S3 `put_object_upload` is called against a service, and
none against a scripted transport: their tests go through a client declared in the test, in the
runtime and in the binding.

The checksums and the presigned URLs are also tested against scripted transports:
<SourceLink path="aws/checksum_tests.blood" />,
<SourceLink path="aws/checksum_call_tests.blood" />, <SourceLink path="aws/presign_tests.blood" />
and <SourceLink path="codegen/generated_checksum_tests.blood" />.

## Fuzzing {#fuzzing}

Everything that reads what a service, or a file, controls has a fuzz target: a test that gives it
inputs made by mutation and asserts what must hold of any input. There are 28 targets:

| Reads | Targets |
|---|---|
| CBOR | `cbor.decode`, `cbor.answer`, `cbor.roundtrip` |
| JSON | `json.decode`, `json.answer`, `json.roundtrip` |
| XML | `xml.parse`, `xml.answer`, `xml.redirect`, `xml.roundtrip` |
| Event streams | `eventstream.decode`, `eventstream.roundtrip`, `events.stream`, `events.exception`, `events.headers` |
| The head of an answer | `http.values`, `http.dates`, `http.head` |
| Timestamps | `time.public`, `time.forms` |
| Endpoint rules | `rules.text`, `rules.resolve`, `rules.parse` |
| Answers the client acts on | `answers.session`, `answers.discovery`, `answers.checksum` |
| JMESPath | `jmespath.parse` |
| The headers the shim packs | `crt.headers` |

**What they assert.** Each target says what it asserts in its name. `json.answer` reads: "an answer
and an error of the JSON protocols are read, or fail as `MalformedResponse`". What all assert: no
case traps, which is what an index out of bounds, an overflow, a slice in the middle of a character
or a stack that ran out would do, and no case takes longer than two seconds. A reader either reads
its input or fails with the error of its kind, and what it reads, written again, reads the same.

**How.** `blood test` runs each target for a fixed number of cases from a fixed seed, so it does the
same thing every time, in CI as anywhere. [`scripts/fuzz.sh`](/reference/scripts#fuzz) runs a
target for as long as asked, or from another seed, with the address space bounded at 4 GiB. An
input is at most 16 KiB. A case depends on the seed and its number alone, so any failure can be run
again by itself. Tests beside the targets pin single cases down: what nests ten thousand deep is
refused in CBOR, JSON, XML and JMESPath, a document cut short at any byte is refused by every
reader, and a length no input can hold is refused before anything is set aside for it.

**Against other implementations.** [`scripts/fuzz-diff.py`](/reference/scripts#fuzz-diff) reads the
same inputs with a CBOR decoder written from RFC 8949, with the `json` module of Python and with an
event-stream decoder written from the description of the format, and says where the readers of the
library differ. Inputs it made, with what it reads them as, are checked in, and `blood test` holds
the three readers against them.

**How long.** The project reports one campaign beyond what `blood test` runs. On 2026-12-26,
25 targets ran for 350 target-minutes in all from the seed 20261226, about 1.12 billion cases, with
no trap, no hang and no error of the wrong kind. After a later change, 13 targets ran for three
minutes each from the seed 20261227. No log of those runs is in the repository. Neither run was in
CI.

**Fuzzing weekly.** On a push CI runs the fixed cases of `blood test` and no more. A workflow of
its own, <SourceLink path=".github/workflows/fuzz.yml" />, runs every target for longer and from
a seed nobody chose: each Sunday at 03:17 UTC, and by hand from the Actions page, where the length
and a seed can be given. The targets are shared out over four jobs, five minutes for each target.
Each job draws its seed and prints it before anything runs. A run that fails says which rule was
broken, with the seed, the number of the case, the input in hexadecimal and the line that runs
that one case again, and keeps the same lines as the artifact `fuzz-failure-N`.

**What it found**, all of it fixed, each with a test that keeps it so:

- An HTTP date in a zone other than GMT was read as if it were GMT. It is refused now:
  [Limits](/project/limits#dates).
- Headers under one prefix, which become a map, were grouped in quadratic time. It is linear now:
  a test reads a hundred thousand of them within the bound of a case.
- The longest message of an event stream that is read was 1 GiB. It is 25,296,912 bytes now:
  [Limits](/project/limits#streaming).
- A JSON member given twice was refused by one reader and read as the last by the other. Both
  refuse it now: [Limits](/project/limits#json-twice).

**What is not fuzzed:**

- **The C shim and the CRT.** `aws/crt/shim.c` and the C libraries under it need a harness in C,
  which does not exist. The shim is [driven under sanitizers](/reference/shim#checked), with inputs
  written by hand.
- **Answers that carry credentials.** What IMDS, a container address, STS and SSO answer, and the
  profile files, are parsed in C by the CRT, not by code of this library.
- **Trailers of answers.** The shim reads and drops them.
- **The generator on hostile models.** The targets read what a service sends. A model is read by
  the generator, whose refusals have tests of their own.

## Endpoint rules {#endpoints}

Where a call goes is decided by the [endpoint rule set](/guide/endpoints) of its service, and the
models carry tests of their rule sets: parameters, and the endpoint or the error they must give. The
package `aws.conformance`, in <SourceLink path="conformance/main.blood" />, is a program that runs
them with the interpreter the clients use, `aws.rules`:

```sh
scripts/fetch-models.sh /tmp/api-models-aws
scripts/generate.sh --all --no-check /tmp/api-models-aws/models /tmp/clients
blood build aws.conformance.main --release -o /tmp/conformance
/tmp/conformance /tmp/api-models-aws/models /tmp/clients
```

It does three things, and fails when any of them finds a difference:

1. **The models' tests on the models.** {{ $n($facts.conformance.model_tests) }} tests on the rule
   sets of {{ $n($facts.conformance.models) }} models: the URL, the properties and the headers of the
   endpoint, or the error.
2. **The same tests on what was generated.** The generator rewrites a rule set when it writes it next
   to a client: without its documentation, with the parameters the model fixes for single operations.
   So the {{ $n($facts.conformance.package_tests) }} tests of the
   {{ $n($facts.conformance.packages) }} generated services run again on the rule set each package
   carries.
3. **Every operation, asked the way a client asks.** Each generated operation is asked where it goes
   for a client that knows its region and nothing else, as `aws.Call.Live` would ask:
   {{ $n($facts.conformance.operations_asked) }} operations by name.
   {{ $n($facts.conformance.services_reaching_every_operation) }} of the
   {{ $n($facts.conformance.services_asked) }} services reach an endpoint for every operation.

The program does a fourth thing. A test of a model may list
operation inputs (`operationInputs`): calls, each with the input of an operation, the settings of the
client and the built-ins, that must reach the endpoint of the test. The program runs each as a call.
It finds the parameters the way a client does: what the model fixes for the operation, the members of
the input it binds, what its paths find in the input, read by the runtime's own function for
`operationContextParams`, and the built-ins, the account of the credentials among them. The models
have 656 such inputs in their 14,889 tests. The engineer who wrote this reports that 656 of 656 reach
what their test expects, and that 566 did before the account and the paths were handed over. The
14,889 tests pass as before. `docs/data/conformance.json`, which the other numbers of this page come
from, does not hold the count of the inputs.

An operation that reaches no endpoint that way, and hands the rules members of its input, is asked
again with the values the model's own tests use for them. Some operations are reached only so, as
those of S3 Control, which have the account in their address:

<ul>
<li v-for="entry in $facts.conformance.input_needed" :key="entry.service"><code>{{ entry.service }}</code>: {{ $n(entry.operations) }} operations</li>
</ul>

<template v-if="$facts.conformance.not_reached.length > 0">

And these are not reached, each for a reason the program knows:

<ul>
<li v-for="entry in $facts.conformance.not_reached" :key="entry.service + entry.why"><code>{{ entry.service }}</code>, {{ $n(entry.operations) }} operations: {{ entry.why }}</li>
</ul>

</template>

A service with an operation that reaches no endpoint fails the run.

The numbers of this section are from a CI run of the `main` branch before 0.6.0 was tagged.
With 0.5.0, {{ $n($facts.conformance.services_asked - 1) }} of the
{{ $n($facts.conformance.services_asked) }} services reached an endpoint for every operation: the six
operations of CloudFront KeyValueStore are signed with SigV4A alone, which 0.5.0 did not sign.
See [Limits](/project/limits#sigv4).

CI runs the program in the job that generates every
client: [Contributing and CI](/project/contributing#ci).

## Not verified {#not-verified}

Through 1.6.0 one thing was not verified at all: a signed request accepted by AWS itself. Since
1.7.0 it is verified for what the [proof on AWS itself](/project/aws-proof) calls, and for
nothing else: a workflow that makes real things in a real account, asks them through the
library and deletes them. It is started by hand, and once a week for five of its parts where a
repository names a role; no push runs it. Each of its seventeen parts has passed, over three
runs of 29 December 2026 and not in one, with the code of 1.7.0, and all but `refresh` have passed
with the code of 2.0.0, over three runs of 31 December 2026 and not in one, and with the code of 2.1.0,
in one run of the same day: [What has run on AWS](/project/aws-proof#ran).

Nothing that runs on a push has credentials of AWS, and 1.0.0 was cut on what [the emulator proves](#emulator). What CI does on every push, on each platform, is send one request
to the real Amazon SQS with credentials AWS does not know: [`check-real-aws.sh`](/reference/scripts#check-real-aws).
AWS answers `UnrecognizedClientException`, which exercises TLS, the request format and error decoding
against the real service. That the signatures are right rests on the published test vectors, and on
AWS Emulator verifying the requests that are actually sent, and refusing the
[fourteen requests it has to refuse](/guide/examples#signatures), beside seven it has to answer.

What follows from it: wherever a service and the emulator differ, and no part of the proof
calls the service, this library has met the
emulator's side alone. Of [what the emulator cannot serve](#emulator-cannot), HTTP/2, SigV4A,
a bucket in the host name and the web identity provider have met AWS in parts that passed;
bearer tokens and a profile of IAM Identity Center have met nothing.

`examples.list.main` is the smallest thing to run with real credentials, as the part `examples`
of the proof does. It only reads:

```sh
AWS_REGION=eu-west-1 blood run examples.list.main
```

## What "generated" does and does not mean

{{ $n($t.generated_services) }} clients are generated and type-check. {{ $facts.clients.length }} of
them are called by tests, against a scripted `aws.Call`, and
{{ $word($facts.clients.filter((c) => c.in_examples).length) }} of those by the examples against the
emulator: {{ $list($facts.clients.filter((c) => c.in_examples).map((c) => c.sdk_id)) }}.
For the others, what is known is that the declarations compile against the runtime, that the
runtime's handling of each protocol is tested, and that [their endpoint rules](#endpoints) give the
endpoints the models' own tests expect. Whether every member of every operation of every service
travels as that service expects is not something a type checker can show.

The same holds for the {{ $n($t.event_stream_operations) }} operations that answer with a stream of
events, with one thing to add. The clients with such an operation that tests call are those of
Bedrock Runtime, Lambda and Amazon S3, which speak restJson1 and restXml. No client of an awsJson or
an rpcv2Cbor service with one is checked in. For those two protocols the tests cover the runtime,
which reads the output from the first message of the stream, and what the generator writes, as
text. No test calls a generated client of that kind.

And for the {{ $n($t.duplex_operations) }} operations that are sent events while they answer, less
is known still. One client with such an operation is checked in, Bedrock Runtime: a test writes an
event of that operation into a message and sees the call refused by an `aws.Call` that takes a body
whole, and no test carries the call through. The tests cover the runtime through a client declared for them, and what the
generator writes for a model written for the purpose. The same goes for Kinesis `SubscribeToShard`,
the one operation that asks for its events over HTTP/2: the attribute is tested on a client declared
in a test, and no Kinesis client is checked in. CI generates one and
[runs it against the emulator](#matrix), which has no HTTP/2 to answer that operation with.
