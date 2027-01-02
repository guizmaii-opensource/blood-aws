---
title: Limits
description: What blood-aws does not do - what has run on AWS itself and what has not, what only an emulator has answered, signing other than SigV4, calls that go both ways and HTTP/2, S3 features, the gaps in endpoint resolution, what is left of pagination, waiters, checksums and presigned URLs, dates and what a reader refuses, an error type for each operation, platforms.
---

# Limits

blood-aws is complete enough to call most of AWS's APIs, and it is not finished. This page lists what
is missing, most important first. [Roadmap](/project/roadmap) says what each would take, and
[Compatibility](/project/compatibility) says what a release may change.

## What has run on AWS itself, and what has not {#not-verified}

Through 1.6.0 no signed request of this library had been accepted by AWS itself with real
credentials: the project was built without any. 1.7.0 is the release in which it was run against
AWS: [Proof on AWS itself](/project/aws-proof) is a workflow that makes real things in a real
account, asks them through the library and deletes them. Each of its seventeen parts has passed
on AWS, over three runs of 29 December 2026 and not in one, and a fourth run had five of them
pass again on the code of the release:
[What has run on AWS](/project/aws-proof#ran) has each of them, with the run it passed in and
what had failed before. Those runs were of the code of 1.7.0. 1.7.1 is a patch release whose
fixes are tested offline: the proof was not run again, and nothing of 1.7.1 was run against
AWS. Nor was anything of 1.8.0, which is 1.7.1 on Blood 0.0.27, or of 1.8.1, which is 1.8.0
on Blood 0.0.28. The code of 2.0.0, which changes how errors, retries, events and answers are read,
has [passed sixteen of the parts](/project/aws-proof#ran-2-0-0), over three runs of 31 December 2026
and not in one: every part but `refresh`, so the renewal of credentials was seen with the code of
1.7.0 alone. The same sixteen parts [passed with the code of 2.1.0](/project/aws-proof#ran-2-1-0), in one
run of 31 December 2026, built with Blood 0.0.28. They ran again with Blood 0.0.29 on 1 January 2027:
fifteen passed at once, and `telemetry` failed once, for a cause that is not known, and then passed in five runs in a row.
No part uses what 2.1.0 adds, so that is tested offline only.
The same sixteen parts [passed with the code of 2.2.0](/project/aws-proof#ran-2-2-0), built with Blood 0.0.30,
on 2 January 2027. Fifteen passed in one run. `app` failed in three runs, because Lambda delivered the
failing message of one check alone, and passed once that check sent ten messages instead of five. The check
can miss again. No part tests the two event changes of 2.2.0: `ApiGatewayProxyRequest.version` was not
tested with an event from a real HTTP API, and no event sent by Amazon DocumentDB was tested.

So this page says of each thing one of two: that a part of the proof passed with it on AWS,
which is named; or that it has met an emulator or a scripted peer alone, and nothing of AWS.
Whatever no part covers is of the second kind, as it was in 1.6.0. One account, one region (`us-east-1`) and a handful of runs are what "on AWS" means
here: a part that passed shows that AWS took what the part sent on that day, and nothing of the
operations it did not call.

On every push it is still AWS Emulator, AWS's own local emulator, that stands in for AWS: that is
a decision of the project, and not a proof that AWS answers the same. The proof on AWS runs when
someone starts it, and its first five parts once a week where a repository names a role.

The signer is checked against AWS's published test vectors and against the emulator, which
verifies every signature with the signer of the AWS SDK for Rust and
[refuses the requests it has to refuse](/guide/examples#signatures). On AWS, the requests it
signed were accepted in every part that passed, those of the read-only program
`examples.list.main` among them, and AWS refused the wrong signatures of
[`examples.signatures.main`](/guide/examples#signatures) (the part `examples`). See
[What is tested](/project/testing#not-verified).

[A Lambda function](/guide/lambda), new in 1.3.0, has run on AWS Lambda, in the part `lambda`:
Lambda took the archive `baws lambda package` writes, started the program in it, on x86-64 and
on arm64, and read its answers; a handler that fails, an event the handler does not read and a
function that cannot start were each seen by the caller for what they are. On every push it is
the emulator of the Lambda Runtime API that AWS publishes that starts a function written with
`aws.lambda_runtime`. AWS Emulator, which stands in for AWS for the clients, cannot stand in here: it runs
functions of the Python and Node.js runtimes inside its own process, and answers the `Invoke` of
a `provided.al2023` function with `InvalidRuntimeException` (read in its source at v1.0.1413,
not run).

A function that calls AWS links the CRT, and with it the glibc of the machine it is built on
([Calling AWS from the function](/guide/lambda#calling-aws)). It starts on Lambda, which has
glibc 2.34, when it is linked against the CRT archive of a release, or against a CRT built on
a system with a glibc older than 2.38, and not against a CRT built on Ubuntu 24.04:
`baws lambda package --dynamic` refuses that one from 1.7.0 on, and before 1.7.0 packaged a
function that could not start, whatever CRT it was linked against, because its relocations
were packed. That it does not pack them rests on a variable Blood does not document,
`BLOOD_NO_RELR`. For arm64 none of this was tried: the check reads a program for arm64 the
same way, and no function for arm64 that links the CRT was built or started anywhere. On AWS
Lambda the functions of the part `app` of the proof, packaged by 1.6.0's rule, could not
start, which is how this was found. Packaged by 1.7.0's on Ubuntu 24.04 for x86-64, and
linked against a CRT built in a container of Ubuntu 22.04, they start and call AWS: the part
has passed. A function linked against the CRT archive of a release was not started on the
service by any part.

[Response streaming](/guide/lambda#streaming), new in 1.4.0, has met the same emulator, which
takes the streamed answer of a function and hands it to its caller whole, and says nothing of
the trailers a stream that failed ends with. It has met AWS Lambda too, in the part `lambda`: a
streamed answer came through `InvokeWithResponseStream` and through a function URL as it
arrived, and the failure a stream ended with reached a caller of `InvokeWithResponseStream` in
the event `InvokeComplete`. A function URL does not report it: it answers 200, with the bytes
written before the failure, and a failure before the first byte comes as 200 with the failure
as the body ([what the proof found](/project/aws-proof#assumptions)).

Without the option, nothing bounds a Runtime API that stalls in time: under `RuntimeApi.Live`
and `RuntimeApi.Graceful` the function waits for it to take an answer, a `write` of a stream or
the report of a failure, and for its answer to that, until Lambda ends the invocation, as in
1.3.0. With the option, new in 1.4.0, it is given up after 30 seconds without a byte:
`RuntimeApi.Graceful.With(endpoint, LiveOptions {})` and
`RuntimeApi.Live.Bounded(endpoint, LiveOptions {})` fail the call as `RuntimeApiTimeout`.
[The reference](/reference/lambda-runtime#stall) says what is bounded. Even then the wait for
an invocation has no bound, and neither has the handler: Lambda ends an invocation at its
deadline. And the bound is the time without a byte, so a Runtime API that takes a byte now and
then is waited for. The bound is not the default because no run on AWS Lambda has shown how
long Lambda leaves a stream without a byte for a caller that reads slowly. It has met a server
of the tests that stops reading or does not answer, on Linux, and the emulator, which does
neither; Lambda's own Runtime API has never stalled in front of it.

[What the runtime does with an answer Lambda refuses](/reference/lambda-runtime#refused), and with an
invocation that comes without an event, is new in 2.0.0. It follows AWS's runtime for Rust and AWS's
documentation, and has met a server of the tests: no run has shown a refusal of AWS Lambda, and no part
of the proof provokes one.

[An external extension](/guide/lambda#extensions), new in 1.5.0, has met the same emulator:
started from `/opt/extensions` beside a function, it registered, was told of two
invocations and of the shutdown, and told the emulator of a failure to start, on x86-64 and on an arm64 runner. It has
not run under QEMU. On AWS Lambda, in the part `lambda`, the program of a layer
`baws lambda package --extension` writes was started beside the function, registered, and was
told of the shutdown. That Lambda holds an invocation until the extension asks for its next
event, and how much time it gives at a shutdown, no check of that part measures. The
registration asks for the account id (`Lambda-Extension-Accept-Feature: accountId`), which the
emulator does not give: `Registration.account_id` has only been read from a server of the
tests.

[An internal extension](/guide/lambda#after), new in 1.7.0, has met the emulator, and not AWS
Lambda: no part of the proof runs one.
`RuntimeApi.WithExtension` registers the function from inside its own process, the emulator
says it took the registration as that of an internal extension for `INVOKE`, and it ends each
of two invocations only after what the function did after its answer, on x86-64 and under QEMU
for arm64. The emulator freezes no environment, so the one thing the layer is for, that Lambda
does not freeze the function between its answer and its next request, rests on [what AWS
documents](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-extensions-api.html) and on no
run. The layer is small on purpose: it hands over no event of the extension, takes no telemetry,
and the package still has one task. What Lambda does with an internal extension at a shutdown,
which AWS documents as 500 ms for the runtime to end, was not looked at: the function is told
by SIGTERM, as before.

[The Telemetry API and the Logs API](/guide/lambda#telemetry), new in 1.6.0, have met AWS
Lambda for one thing: in the part `lambda` the extension of the example subscribed to the
Telemetry API, Lambda delivered to its listener, and the event `platform.report` was read with
its metrics. No other type of event, and nothing of the Logs API, was looked at there.
**The emulator does not serve them**: `aws-lambda-rie` 1.38 answers `PUT
/2022-07-01/telemetry` with 202 and `{"errorMessage":"Telemetry API is not supported","errorType":"Telemetry.NotSupported"}`,
answers `PUT /2020-08-15/logs` the same way with `Logs.NotSupported`, and sends nothing. So the
emulator has shown that an extension written with this package listens, that the emulator takes
its subscription, and that it serves its events beside it, and no more. Everything else is
tested against a server of the package's tests that plays Lambda: it answers the subscription
and sends `POST` requests to the listener, with a `Content-Length` and in chunks, in pieces, and
some that are no delivery. The events it sends are the examples of [AWS's schema
reference](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-schema-reference.html) and of [its page on the Logs
API](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-logs-api.html), which are also what the reading of each type
of event is held against. What no run has shown: that Lambda takes an answer with
`Connection: close` for batch after batch without complaint;
that it sends a batch again after a 503 or a 408; what it sends after a `SHUTDOWN` event, and when; and
the schema `2025-01-29`, which the subscription asks for by default and of which AWS's page
shows fewer examples than of the two before it. The subscription asks for the protocol `HTTP`
unless it is told otherwise.

[Telemetry over TCP](/reference/lambda-runtime#telemetry-tcp), new in 1.7.0, has read events
of AWS Lambda in one run, as said below. AWS's pages name the protocol and its format (lines of JSON) and show no
subscription for it: the [reference of the Telemetry
API](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api-reference.html) gives `"HTTP"` and `"TCP"` as the values
of `protocol`, marks `destination.URI` as required, and has an example for HTTP alone. The
destination this package sends, `{"protocol":"TCP","port":N}`, has no `URI`. It is the one of
the schema AWS publishes for the Logs API and of the source of AWS's emulator, in a part of it
that no release serves yet: that the Telemetry API of AWS Lambda takes it rests on those two,
and on no page of the Telemetry API. The [proof on AWS](/project/aws-proof) asks AWS Lambda for
such a subscription once, in the part `lambda`, as a question that fails nothing. On the run
of 29 December 2026 AWS Lambda took the subscription over TCP, and the extension read two
reports off the stream: one function, one region, one day. The reading of a stream is tested against a server of the
tests that writes what that source writes, and against senders that are not Lambda: a line
that never ends, one that is too long, bytes that come one by one while an event waits, a
fifth connection, which is closed and counted. Not shown: that Lambda takes the subscription, that it reaches a listener
bound to every address on the port named, what it does when the extension stops reading
because its queue is full (AWS documents that telemetry may be dropped, and not when), whether
it opens a connection anew after one broke, and whether an event of Lambda ever has a line
feed inside it, which would split it; JSON as Lambda writes it has none. With TCP an
extension that ends with events in its queue has lost them, and Lambda does not know: that is
the protocol, and [AWS recommends HTTP](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html).

The record of `platform.report` on [AWS's page of the Telemetry
API](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-schema-reference.html) is documented as a schema and not as
an example, so its test reads the example of the Logs API and one written after that schema.

[The events](/reference/lambda-runtime#events) are written by hand after the declarations and the
samples of two of AWS's runtimes, of Powertools for AWS Lambda and of the AWS SAM CLI, which do
not agree with each other on every member. Which members an event always has follows
Powertools for AWS Lambda first and the Lambda runtime for Rust second, and a member they do not
settle is an `Option`. So an event of AWS that lacks a member those libraries require fails as
`InvalidEvent`, with the name of the member
([what an event leaves out](/guide/lambda#null)). Each test reads a sample that AWS
publishes with a runtime or with the SAM CLI. On AWS, in the part `events`, a real event of ten
sources was read by its structure: Amazon SQS, Amazon SNS, an Amazon S3 notification, DynamoDB
Streams, Kinesis Data Streams, an EventBridge rule, EventBridge Scheduler, a CloudWatch Logs
subscription, an HTTP API of API Gateway and a function URL. No event of another source was
produced by AWS for this project.

Nothing in an event is converted: a member that should be base64 and is not, a number written as a
text, or an integer written as `1.0` refuses the event with it, as `InvalidEvent`.

[The events of 1.5.0](/guide/lambda#more-events) are read as those of 1.4.0 are, from samples of
the same places. Three things in them rest on what AWS documents and on no sample of AWS's
runtimes: `linkParameter` of the custom message trigger of Cognito and the event of version 3 of
its pre token generation trigger; the schema metadata of a record of Kafka; and the `detail` of
EventBridge Scheduler, the text `"{}"`. An answer of a Cognito trigger leaves out what is
nothing, where aws-lambda-go writes `null` or an empty list: that Cognito reads a member that is
not there as one that changes nothing is what AWS documents, and no user pool has been given
such an answer. A custom resource of CloudFormation is read and its answer made, and nothing
here sends that answer.

[The events of 1.6.0](/guide/lambda#events-1-6-0) are read the same way, from samples of AWS's
pages, of aws-lambda-go, of aws-lambda-rust-runtime and of Powertools for AWS Lambda. Where they
rest on less: a change of Amazon DocumentDB other than an insert is read after
aws-lambda-rust-runtime alone, since [AWS's page](https://docs.aws.amazon.com/lambda/latest/dg/with-documentdb.html)
shows an insert and aws-lambda-go has no structure for the source. That an update always has its
`updateDescription`, which 2.2.0 requires, rests on AWS's API reference, on the examples of the Amazon
DocumentDB guide and on aws-lambda-rust-runtime: no page of AWS says "always". Also: the event of the custom
e-mail and SMS senders of Cognito is read after AWS's pages and the two samples of Powertools,
whose attributes are flags and not texts, and its code is not decrypted, which takes the AWS
Encryption SDK; `enableSMSMFA` of the answer of the migrate user trigger is what [AWS
documents](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-migrate-user.html), and
aws-lambda-go does not declare it; `correlationId` of a message of ActiveMQ is written as
[AWS's page](https://docs.aws.amazon.com/lambda/latest/dg/with-mq.html) has it, where aws-lambda-go writes
`correlationID`, and both are read. A rule of AWS IoT with a Lambda action has no structure:
its event is what the rule selects. No broker, no cluster, no user pool and no device has sent
one of these to a function written with this package.

[What is tested](/project/testing#emulator) lists what the emulator has answered, protocol by
protocol, and [what it cannot serve](/project/testing#emulator-cannot): HTTP/2, bearer tokens,
SigV4A, virtual-host addressing, three credential providers, a check of trailer checksums. For
those, tests against scripted peers were all there was through 1.6.0;
[the next section](#met) says which of them a part of the proof on AWS has passed with.

A stream of events has met the emulator for two services: Amazon Bedrock Runtime, whose
`ConverseStream` and `InvokeModelWithResponseStream` the Bedrock example reads there, and AWS
Lambda, whose `InvokeWithResponseStream` the Lambda example reads. For every
other service the codec reads the test vectors the AWS SDKs share, and the clients read events from
a scripted server over a real connection. A body read as it arrives has met the emulator as well.
On AWS, the part `streams` passed: Amazon Transcribe took a call that goes both ways, over
HTTP/2 and TLS, with its request a stream of signed events; Kinesis served `SubscribeToShard`
over HTTP/2; and a line came down a live tail of CloudWatch Logs. The same part calls Amazon
Bedrock, and records its five checks of Bedrock as `skipped` where Bedrock refuses the account:
[the summary of a run](/project/aws-proof#streams) says which it was. The part `lambda` read
the events of `InvokeWithResponseStream`.

## What has met almost no service {#met}

Of the parts below, two have met AWS
Emulator in CI. The rest has met only peers the tests script, on every push: most of it
[the emulator cannot serve](/project/testing#emulator-cannot). The last column says what the
[proof on AWS](/project/aws-proof#ran) added:

| What | Has met, on every push | On AWS |
|---|---|---|
| The checksum behind a streamed upload | AWS Emulator, in CI: the S3 example writes 3 MiB in 49 pieces through `put_object_upload` over TLS, and the emulator takes it. The S3 checksums example writes one with a CRC64NVME behind it, and the emulator then states that checksum for the object. From its source, the emulator does not hold the body against the checksum of the trailer | The two examples passed there, in the part `examples`. In the part `transfer`, S3 first refused the streamed uploads, whose chunks were under 8,192 bytes: [put right in 1.7.0](/guide/upgrading#behaviour-1-7-0). The part `transfer` then passed: 300 MiB written as they come with a checksum behind them, and a streamed body that is wrong refused |
| The transfer manager | AWS Emulator, in CI: the S3 example uploads 5 MiB in two parts and reads them back in three ranges, checked against the CRC32 of the object, and the S3 checksums example uploads a body of unknown length in two parts. The rest is tested against a fake of the S3 client | The part `transfer` passed: among its checks, 300 MiB up in parts and back in ranges, the checksums of a multipart upload, SSE, and a download through a proxy that cuts connections |
| The redirect to the region of a bucket | Nothing. The tests answer from a script what botocore 1.45.8 is answered, and compare the requests with its | A bucket in another region was reached through `aws.Call.S3Redirect`, in the part `transfer`: one bucket in `us-west-2`, from `us-east-1` |
| Optional endpoint discovery | Nothing. The tests play `DescribeEndpoints` from a script | Nothing: no part asks for it |
| `aws.s3control` and its Outposts ARNs | Nothing. The addresses are those of the endpoint tests of the model and of botocore 1.45.8. No example calls the client | The part `transfer` made an access point and deleted it through the client. No other operation of it was called, and no Outposts ARN |
| Signature Version 4A | Nothing. The signature of the CRT is verified in a test with the public key the test suite of aws-c-auth publishes for its credentials, and the addresses are those of the endpoint tests of the models | The part `mrap` passed: an object was put and read through a Multi-Region Access Point of S3, which takes Signature Version 4A and nothing else. No other service that asks for SigV4A was called |
| Directory buckets and their sessions | Nothing. The tests play `CreateSession` from a script | A directory bucket took five calls under one session, in the part `transfer`. No session was seen to end and be renewed |
| IAM Identity Center and `aws login` profiles | Nothing that answers with credentials. The tests renew a token at an SSO OIDC service they play, and see through a proxy which hosts the chain asks. No test has the portal or the sign-in service answer | Nothing: a person has to sign in |
| The presigned URL of a copy | Nothing. The forms are compared with those botocore sends | Nothing |
| The settings of S3 and STS | Nothing. The addresses are those of the endpoint tests of the models, and of botocore where a test says so | The part `signing` addressed a bucket by its host and by its path, `services` and `transfer` reached the dual-stack and FIPS endpoints of S3, STS and DynamoDB, and `credentials` the two endpoints of STS. Transfer acceleration: nothing |

The limits of these parts:

- **SigV4A needs the CRT.** Only `aws.crt.Live` and `aws.crt.Live.WithProvider` sign it.
  `aws.Signer.SigV4` signs with the next way the endpoint offers, and fails as `NoSigV4A` a call to
  one that offers no other. A stream of events and a presigned URL are
  not signed with it.
- **Directory buckets need a layer**, `aws.Call.S3Express`, and without it are refused as
  `NoS3ExpressSession`. A presigned URL for one is good for one to five minutes, the life of its
  session, whatever was asked.
- **The trailer is for an unsigned payload over HTTPS.** Over plain HTTP, with a SHA-256 in the
  options of the upload, and for a service that signs its payload, no checksum follows the body,
  and an upload that has to carry one is refused as `InvalidRequest`.
- **A profile cannot ask for a longer session.** `duration_seconds` is not read: the CRT's profile
  provider asks STS for 900 seconds, whatever the profile says, and nothing in a profile sets
  session tags, in any SDK. `mfa_serial` is not read either. Reading `duration_seconds` would take
  a patch to aws-c-auth, and nothing short of a call to STS could show that it works. A program
  that needs more calls `AssumeRole` with `aws.sts` and provides the answer itself:
  [A role a profile assumes](/guide/credentials#assume-role).
- **When credentials are renewed is not a setting.** Five minutes before they end, and after a
  quarter of an hour at the latest: the CRT's numbers. The AWS SDKs have no setting for it either.
- **Keys in the environment come before `AWS_PROFILE`**, as in the AWS SDKs, so a profile with
  `credential_source = Environment` is reached only when the program names it
  (`aws.crt.Options.profile`, new in 1.7.0). The settings of that way that rest on a call to STS
  have been checked up to the request for a tunnel to it, and not against AWS.
- **The region of a profile is read by the binding, not by `aws.Config.from_env`**, which reads no
  file: `aws.crt.Options.config()`, new in 1.7.0. The other settings a profile can hold
  (`endpoint_url`, `use_fips_endpoint`, `retry_mode`, `max_attempts` and the rest) are not read
  from it anywhere: they come from the environment or from the program.
- **A wrong clock is corrected for requests that are sent, not for what is presigned.** *New in
  1.7.0.* `aws.Call.Live` learns the difference from a refusal and signs the next tries by the
  service's time. A presigned URL, the policy of a presigned POST and a stream of events are
  signed by the clock as it is, and the difference is learnt from the answer to a call that is
  sent whole and from no other. On AWS, in the part `credentials`, a call signed half an hour
  off, ahead and behind, was refused, signed again by the service's time and taken:
  [A clock that is wrong](/guide/retries-logging#clock-skew).
- **An SSO or login profile is the whole chain.** The environment comes first and nothing comes
  after the session. `role_arn` over a `source_profile` that signs in through IAM Identity Center
  is not followed. A session that has ended is not renewed past its refresh token: the message
  says which command to run. Nothing here signs in.
- **Asking for an expired bearer token holds a worker**, as a lookup of credentials and signing
  do: see [What still blocks](#blocking).
- **The transfer manager keeps parts in memory**, up to as many as it has requests under way, and
  resumes nothing: a failed upload is aborted, and a failed download starts again. It copies no
  directory, syncs nothing and reports no progress:
  [What it does not do](/guide/s3#transfer-limits).
- **A redirect to the region of a bucket is followed with a layer, and not without it.**
  `aws.Call.S3Redirect` is not in a stack unless a program puts it there. It follows a bucket to
  a region of the partition of the settings alone, sends no streamed upload again, follows
  nothing under `endpoint_url`, and where the answer names no region it sends one `HeadBucket`
  more. A `HeadBucket` that fails with a retryable error fails the call with that error, and only
  a retry layer in the stack sends it again. It remembers 1024 buckets, and a call to a
  remembered bucket holds its body once more.
- **Optional endpoint discovery is off unless asked for**, and with it on, a caller that may not
  call `DescribeEndpoints` fails every call of the 46 operations.
- **`aws.s3control` does not fill `account_id` from an ARN**, and ignores `s3_accelerate`:
  [S3 Control](/guide/endpoints#s3-control).

## Telemetry has met a Collector, and one backend once {#telemetry}

*New in 1.4.0.* [Telemetry](/guide/telemetry) is tested offline, against stand-ins on the same
machine and, from 1.5.0, against the OpenTelemetry Collector on the same machine: that is all
that runs on every push. From 1.6.0 that holds for the metrics over OTLP too. On AWS, the part
`telemetry` of [the proof](/project/aws-proof#ran) passed: the sampler by the rules of AWS X-Ray
asked X-Ray itself, and one trace of the program of the guide went through the AWS Distro for
OpenTelemetry Collector to X-Ray and was read back from it:

- **A real Collector accepts the spans; one backend, AWS X-Ray, has stored one trace.** The tests hold what
  `aws.otel` records against the JSON and the protobuf of OTLP, by value, with a tracer whose ids
  are seeded. [The program of the guide](/guide/telemetry#example) is run by CI against local
  stand-ins written for it ([`scripts/check-telemetry.sh`](/reference/scripts#check-telemetry)):
  one that answers as SQS, and one that takes what is posted to `/v1/traces` and answers 200,
  whose JSON is then read. From 1.5.0 the same run sends the spans to `otelcol`, the core
  distribution of the OpenTelemetry Collector, of one pinned release (0.167.0 when this was
  written), as protobuf and as JSON, and reads what its `file` exporter wrote out: the Collector
  took each export, and what it decoded has the service name, the CLIENT span under the span of
  the program, the attributes and the events, with the ids the requests carried. That is one
  release of one program that takes OTLP, with one small trace, on Linux x86-64. In the part
  `telemetry` of the proof on AWS the same program sent its trace to the AWS Distro for
  OpenTelemetry Collector (v0.52.0), which handed it to AWS X-Ray, and the trace was read back
  with `BatchGetTraces`. X-Ray files it under the names of the service that was called, not
  under the service name of the program: `service("blood-aws-example")` did not find it. What
  none of it shows: that a backend (Jaeger, Tempo, a vendor's) shows the spans as it shows those of an
  AWS SDK, which depends on the names of the attributes and not on their encoding; anything of
  load, of batches past one, or of a Collector that answers with a partial success or an error;
  and OTLP over gRPC, which Blood's `otel` does not send.
- **A real scraper reads the metrics; no Prometheus has stored them.** In the same run the
  Collector scrapes what the program printed, with its `prometheus` receiver, and the counter of
  the tries and the histogram of the call are in what it read. No Prometheus server has scraped
  a program of this library, and the program serves nothing itself: the check does.
- **No AWS service has been seen to read a header.** That `traceparent` and `tracestate` are signed and
  `X-Amzn-Trace-Id` is not is tested against the signer of this library. On AWS, Amazon SQS
  took the call of the guide's program with a signed `traceparent` (the part `telemetry`); what
  a service does with the header was not looked at. That AWS X-Ray takes the
  `X-Amzn-Trace-Id` that `aws.TraceParent` writes was not tried; X-Ray refuses a trace id whose
  first eight digits are no time, which an id made at random is not.
- **The trace header of Lambda is read from its documented form.** `Context.trace_parent` is tested
  with the header AWS's documentation of the Runtime API shows. No invocation of AWS Lambda gave
  one, and the emulator of the Runtime API sends none worth the name.
- **The semantic conventions were read, not checked by a tool.** The names of the attributes are
  those of the page for AWS SDK client spans in version 1.46.0 of the conventions
  (`aws.otel.SEMCONV_VERSION`), the newest released in December 2026, where the page is marked as
  in development: it may change, and `aws.otel` with it, in a minor version. One change is
  already announced: the registry of the conventions marks `rpc.system` and `rpc.service` as
  deprecated, in favour of `rpc.system.name` and of an `rpc.method` that names the service too,
  while the page for AWS SDK spans still requires `rpc.system` with the value `aws-api`, in
  1.46.0 and on the main branch alike, and no value of `rpc.system.name` is defined for AWS.
  `aws.otel` writes what that page asks for. The event `blood_aws.attempt`, its
  `blood_aws.attempt.number` and `blood_aws.attempt.paused_ms`, and `blood_aws.tracestate.discarded` are
  this library's own, under its own name.
- **`cloud.region` is the region of the settings.** A call to a bucket of Amazon S3 in another
  region, which `aws.Call.S3Redirect` sends there, is told with the region it was made in: the
  call is told before it is sent, and the redirect happens beneath
  [`aws.Call.Observed`](/guide/telemetry#hook-limits).
- **The header `X-Amzn-Trace-Id` is written anew, and what it held besides goes on as it
  came.** `Root`, `Parent` and `Sampled` are written from the context. What the header of a
  Lambda invocation holds besides them (`Lineage`) is kept as it stands
  (`TraceParent.xray_fields`) and sent after them, when it is printable ASCII of at most 256
  bytes; `Self`, which a load balancer writes of itself, is not passed on. This is what the AWS
  X-Ray SDK for Java does with a header it reads and writes again
  ([`TraceHeader`](https://github.com/aws/aws-xray-sdk-java/blob/master/aws-xray-recorder-sdk-core/src/main/java/com/amazonaws/xray/entities/TraceHeader.java):
  `additionalParams`, without `Self`), and what OpenTelemetry's X-Ray propagator does with
  `Lineage`
  ([`AwsXrayPropagator`](https://github.com/open-telemetry/opentelemetry-java-contrib/blob/main/aws-xray-propagator/src/main/java/io/opentelemetry/contrib/awsxray/propagator/AwsXrayPropagator.java)).
  Nothing here checks that a `Lineage` is one, as that propagator does: it is passed on as it
  came. `aws.otel` hands the parts on from the parent of a call to the span of the call.
- **`Sampled=?` and a header without `Sampled` stay what they were.** Such a context is not
  sampled, and the header written from it says `Sampled=?` or nothing again, not `Sampled=0`:
  no decision is made up. Once a span is started for the call (`aws.otel`), its sampler has
  decided, and the header says `Sampled=1` or `Sampled=0`.
- **The hook sees a call as `aws.Call` does**: not its input, not the decoding of its answer, not
  the body of an answer that is read as it arrives. [What the hook does not
  see](/guide/telemetry#hook-limits). So `aws.otel` records no attribute of one service
  (`aws.dynamodb.table_names`, `aws.s3.bucket`), and a call whose answer cannot be decoded is a
  span without an error.
- **`aws.otel` brings Blood's `otel`, `http` and `tls` packages into a build**, with the
  capabilities they ask for (`.Fs`, `.Net`, `.Process`, `.Scheduler`), and a project has to write
  the grants for them, or has [`baws add otel`](/reference/baws#add-telemetry) write them, from
  1.5.0. They are Blood's, pre-alpha as Blood is, and no part of this library's
  promise. The runtime depends on none of them, and neither does anything else in the workspace
  at the root of the repository: `aws.otel` and `aws.metrics` are members of [a workspace of
  their own](/project/contributing#telemetry-workspace), so that a clone is checked and built
  without fetching a package.
- **The metrics have names of their own.** `aws.metrics` writes Prometheus text through Blood's
  `metrics` package, and from 1.6.0 [`aws.otlp`](/guide/telemetry#otlp-metrics) sends the same
  series over OTLP, under the same names: OpenTelemetry has no conventions for the metrics of
  an AWS SDK client, and these are none.
- **A real Collector accepts the metrics over OTLP; nothing has drawn them.** *New in 1.6.0.*
  The tests hold the request `aws.otlp` writes against the protobuf and the JSON of OTLP, by
  value, read back field by field. In the run of [the program of the
  guide](/guide/telemetry#example) the stand-in takes what is posted to `/v1/metrics`, and
  `otelcol` 0.167.0 takes the metrics as protobuf and as JSON and writes out what it decoded:
  a sum that is cumulative and monotonic with the two tries, and a histogram in seconds with
  the one call, one more bucket than bounds. That is one release of one Collector, two metrics
  and one export a run. Not shown: a backend that stores and draws them, and what it makes of
  cumulative points from a program that restarts; a Collector that answers with a partial
  success, which is tested against a stubbed `http.Client` only; gzip against a Collector,
  which is tested the same way; and anything of load. There are no exemplars, no
  exponential histograms, and no gRPC. The values are doubles, as Blood's `metrics` gives them.
- **Deltas over OTLP are made by the exporter, and no backend has taken them.** *New in 1.7.0.*
  [`Exporter.export_delta`](/guide/telemetry#otlp-deltas) sends what was counted since the
  export before, by keeping the totals of that export and taking the difference: the registry
  counts totals. So `lowmemory` is accepted and saves no memory, and is the same as `delta`
  here, since Blood's `metrics` has no asynchronous instrument and no up-down counter. The
  tests hold the request against OTLP by value; `opentelemetry-proto` 1.46.2 of Python decoded
  one, by hand; and `otelcol` 0.167.0 takes the metrics of the program of the guide as deltas,
  as protobuf and as JSON, one export each, and writes out `Delta` for the sum and the
  histogram. Not shown: a backend that adds deltas up, what it makes of an export that was
  lost after the collector took it (the exporter then counts it as sent), and of two
  exporters that send deltas of one series. A program that restarts starts a new series of
  deltas, as it starts new totals.
- **An exponential histogram is refused, not made up.** *New in 1.7.0.*
  `OTEL_EXPORTER_OTLP_METRICS_DEFAULT_HISTOGRAM_AGGREGATION=base2_exponential_bucket_histogram`
  fails `Settings.from_env` as `otel.Error.InvalidConfig`. A histogram of Blood's `metrics`
  keeps a count for each bound it was made with, and no value; the buckets of an exponential
  histogram would have to be guessed from them. [The specification](https://github.com/open-telemetry/opentelemetry-specification/blob/v1.56.0/specification/metrics/sdk_exporters/otlp.md)
  asks for the variable to be honoured "if it is implemented". `config_from_env` of 1.6.0 does
  not read the variable, and still refuses `delta`: it is as it was.
- **The sampler has met AWS X-Ray, in the proof, and is experimental.** *New in 1.6.0.*
  `aws.xray_sampler` is [outside the compatibility promise](/project/compatibility#xray-sampler):
  its declarations and what it decides may change in a minor release. In the part `telemetry`
  of [the proof on AWS](/project/aws-proof#ran), which passed, it fetched the sampling rules of
  the account with `GetSamplingRules`, decided by a rule the run had made, and X-Ray took its
  statistics twice (`GetSamplingTargets`). X-Ray assigns a quota when it chooses to, and a run
  passes without one: the last line of the check says whether the sampler was seen to take a
  quota of X-Ray. In the first run it was not. On the run of 29 December 2026 in which the
  part passed, the rule of the run still borrowed after the first report and no longer did
  after the second: X-Ray had assigned it a quota, and the sampler took it. On every push it is tested as before:
  [It](/guide/telemetry#xray-sampling) is tested with the test layer of the
  generated client, which scripts the answers of `GetSamplingRules` and `GetSamplingTargets`,
  and its matching and its reservoirs with the cases and the numbers of the tests of the
  OpenTelemetry sampler for X-Ray
  ([`opentelemetry-sdk-extension-aws`](https://github.com/open-telemetry/opentelemetry-python-contrib/tree/90085e176fc807c390a349a196b214325259dd58/sdk-extension/opentelemetry-sdk-extension-aws),
  at that commit), each test under the name of its source. The program of the guide fetches
  rules from a stand-in over HTTP, signed for `xray`, on every push; no stand-in is asked for
  targets. Shown on AWS: that X-Ray takes the statistics as they are written, for a rule that
  matched. Seen once: a rule that stops borrowing when X-Ray assigns it a quota. Not
  shown: that the quotas X-Ray assigns are read as it means them, since the log holds neither
  the size of that quota nor its time, and the fixed rate of the rule records every request
  either way. Not shown at all: a report for
  a rule that matched nothing, or
  what a real account's rules look like beyond the documented fields. Where it knowingly
  differs from the OpenTelemetry sampler is [on the page of the
  guide](/guide/telemetry#xray-sampling-differs): the first request is recorded, the fixed rate
  is a random draw and not a function of the trace id, a pattern matches without regard to
  case as in the AWS X-Ray SDKs, a report that failed goes with the next one, once, and a quota
  that has ended turns back into borrowing, as in the AWS X-Ray SDK for Java. The runs on AWS
  were of 1.7.0, where it did not.
- **No sampling boost.** A rule's `SamplingRateBoost`, with which X-Ray raises a rate while
  it sees anomalies
  ([Configuring sampling rules](https://docs.aws.amazon.com/xray/latest/devguide/xray-console-sampling.html)),
  is not acted on: the sampler sends no `SamplingBoostStatisticsDocuments` and reads no
  `SamplingBoost` of a target.
- **The sampler decides for the spans the program starts by it, and for no other.** It is no
  `otel.Sampler`: Blood's is a value that sees a trace id and a parent and nothing of the
  request. A call made under no span of the program is a root span of `aws.otel.Tracing`,
  sampled as its tracer is set to. And the sampler's own calls to X-Ray are spans and counts
  like any other call unless its client is [provided beneath the layers that
  observe](/guide/telemetry#xray-sampling).
- **`aws.xray` is a generated client like the others, and its other 36 operations are as
  untried as it.** It is checked in because the sampler needs it; nothing but
  `GetSamplingRules` and `GetSamplingTargets` is called by anything here.

## Blood is pre-alpha {#blood}

Blood itself is early pre-alpha and makes no compatibility promise. This was written against Blood
{{ $facts.blood_version }}; a later Blood may not compile it.
[Compatibility](/project/compatibility#blood) says what blood-aws does when Blood moves.

## Protocols {#protocols}

Every protocol of AWS's models is spoken, and no service is left without a client. Each protocol is
spoken to AWS Emulator by at least one of the [examples](/guide/examples), on every push. One protocol
is less proven than the others:

- **rpcv2Cbor has met AWS Emulator, and two services of AWS.**
  [`examples.eventbridgev2.main`](/guide/examples#eventbridgev2) speaks it to the emulator's
  EventBridgeV2: it creates an event bus, reads it back, lists it, tags it, puts an event on it, has
  a second bus of that name refused, and deletes it. [`examples.waits.main`](/guide/examples#waits)
  adds its pages and two waiters. That is one of the
  {{ $word($facts.coverage.protocols.find((x) => x.name === 'rpcv2Cbor').services) }} services that
  speak nothing else, first answered by AWS Emulator 1.0.1386. The emulator is not AWS. On AWS, in
  parts of [the proof](/project/aws-proof#ran) that passed, the same example ran against
  EventBridgeV2 (the part `examples`), and Amazon CloudWatch answered a call in this protocol
  (the part `signing`). No answer of the real service is in the tests: the
  answers the EventBridgeV2 client reads there are written from its model, and the protocol's other
  tests are the examples of RFC 8949 and the cases of Smithy's protocol tests.
- **No big numbers in CBOR.** The generator refuses a model with a `bigInteger` or a `bigDecimal` in a
  CBOR body. No model has one today. A document cannot travel in this protocol at all, by its
  specification.

## Signing: SigV4A needs the CRT, and tokens you bring {#sigv4}

A request is signed with Signature Version 4, carries a bearer token, or is sent as it is: the model of
its service says which, and [Credentials](/guide/credentials#unsigned) shows each. A few endpoints
are signed with Signature Version 4A or with a session instead: their rule set says so. What is
missing:

- **SigV4A without the CRT.** The layers of `aws.crt` sign
  [Signature Version 4A](/guide/endpoints#sigv4a), the signature for more than one region:
  every operation of CloudFront KeyValueStore, the global endpoints of EventBridge (`PutEvents`
  with an `EndpointId`), the multi-region endpoints of SES and the Multi-Region Access Points of
  S3. `aws.Signer.SigV4`, the signer written in Blood, fails such a call as `NoSigV4A` before
  anything is sent. S3 on Outposts offers SigV4A first and `sigv4` after it: `aws.crt` signs it with
  the first, and `aws.Signer.SigV4` with the second. Of these, a Multi-Region Access Point of S3 has taken such calls, in the
  part `mrap` of [the proof on AWS](/project/aws-proof#ran); the others have met no service.
- **A session without its layer.** The directory buckets of S3 Express are signed
  with a session that the layer [`aws.Call.S3Express`](/guide/s3#directory-buckets) asks for.
  Without the layer such a call is refused as `NoS3ExpressSession`.
- **A signature of another name** than `sigv4`, `sigv4a` and `sigv4-s3express` is refused before
  anything is sent, with a `Config` error whose code is `UnsupportedAuth`. So are a stream of
  events and a presigned URL for an endpoint that is not signed with `sigv4`.
- **Finding a bearer token.** `aws.Call.Bearer` sends the token the program gives it and never
  refreshes it. `aws.Call.Bearer.WithProvider` asks an
  [`aws.TokenProvider`](/guide/credentials#token-provider) at each call, and `aws.crt.Live` is
  one, for the IAM Identity Center session of a profile with `sso_session`. Nothing finds a token
  for a profile without one, and nothing renews the token of an API key.

## Streams: what is missing {#streaming}

An answer can be read as it arrives: a body of any size, and a stream of events. A request body
that is a stream of bytes can be [written piece by piece](/guide/streams#uploads): request
streaming, for the {{ $n($t.upload_variants) }} operations in
{{ $t.services_with_upload_variants }} services whose model has one, Amazon S3 `PutObject` and
`UploadPart` among them. And a program can send a stream of events while the service answers with
one, over HTTP/2: [a call that goes both ways](/guide/streams#duplex), for the
{{ $n($t.duplex_operations) }} operations in {{ $t.services_with_duplex }} services whose model has
both. [Streams](/guide/streams) shows each.

What the calls that go both ways, and HTTP/2, do not do or have not done:

- **They have met two services, once.** In the part `streams` of [the proof on
  AWS](/project/aws-proof#streams), which passed, Amazon Transcribe answered
  `StartStreamTranscription`, a call that goes both ways, and Kinesis served `SubscribeToShard`,
  both over HTTP/2 and TLS. No other call that goes both ways has been sent to AWS, and none to
  AWS Emulator. The emulator
  [has no HTTP/2](/project/testing#emulator-cannot): the Kinesis program of CI asks it for
  `SubscribeToShard`, says what came of it, and proves nothing by it. What has run is the transport
  against peers the tests play, and the clients against scripted transports:
  [Streams](/guide/streams#duplex-tested) lists it. The four operations of Amazon Transcribe
  Streaming, Lex Runtime V2 `StartConversation`, Polly `StartSpeechSynthesisStream`, Amazon Q
  Business `Chat`, Connect Health `StartMedicalScribeListeningSession` and Kinesis `SubscribeToShard`
  are generated and type-checked, and nothing more: no package of theirs is checked in. Bedrock
  Runtime `InvokeModelWithBidirectionalStream` is checked in: a test writes one of its events into
  a message and sees the call refused where it cannot be made, and none carries it through.
- **HTTP/2 has been spoken without TLS only.** The peers of the tests are on the loopback address
  and speak HTTP/2 from the first byte. Over TLS the transport asks for HTTP/2 in the handshake
  (ALPN `h2`), which is how every AWS endpoint would be reached, and no test has made that
  handshake.
- **One exchange on a connection.** A connection of HTTP/2 carries one call at a time, as one of
  HTTP/1.1 does: nothing is multiplexed, and a call that goes both ways holds its connection for as
  long as it is open. HTTP/2 is asked for by the calls that need it, and by no other.
- **Over HTTP/2, an early answer is seen by its length.** A service that refuses an upload before
  its end is noticed when its answer says its length, or when it resets the stream. One that
  does neither is noticed at the end of the body, or as a `Timeout` when it stops reading.
- **`:scheme` is `https`**, also on a cleartext connection to an emulator or a peer of your own:
  aws-c-http writes it so.
- **The time of a call that goes both ways runs while the service is to move**, not while the
  program is: a pause between two events is as long as the program likes, and a reader that waits
  for the answer meanwhile waits with it. What bounds such a wait is the program's own
  `with_timeout`.
- **Events are signed in Blood, not by the CRT.** The request of such a call is signed by the CRT,
  as every request is. The signature of each event is computed by `aws.sigv4.sign_event`, in Blood,
  and checked against the test vector of the CRT's own signer; Amazon Transcribe took those of the
  part `streams` of the proof on AWS, and no other service has verified one. For
  that, the secret key is in Blood's memory while an event is signed, where a request leaves it in C.
  And a call that goes both ways does not outlive its credentials: once they are replaced, the next
  event fails as `CredentialsChanged`.
- **A member of an event can travel as a header of its message, with limits.** One operation of
  AWS's models has such members, SageMaker Runtime HTTP/2
  `InvokeEndpointWithBidirectionalStream`, and it has been run against neither SageMaker nor an
  emulator. [Events with header members](/guide/streams#event-headers) shows what is written.
  - A header holds at most 32,767 bytes. A longer value fails the send, and nothing goes out.
  - A timestamp in a header is in milliseconds. What is finer is dropped when one is sent.
  - A header of another type than its member, an integer of another width included, fails that
    event as `MalformedEvent`.
  - An error in a stream is not read from headers. No model has an error with such a member.
  - The generator skips an operation, with its reason, where a header member is a float, a double,
    a big integer, a document, a structure or a streaming blob, where a member is both a header
    and the payload, or where members that are no headers stand beside the payload. No model has
    any of these.
- **Other forms the generator does not take**, each skipped with its reason should a model bring
  one: an event stream in the input of a protocol other than restJson1, outside the payload, or
  without one in the output to answer with; and an operation of a REST or rpcv2Cbor service that
  only answers with events, over HTTP/2 alone. No model at the pinned commit has any of them.
- **A call that goes both ways is sent once.** [A retry layer](/guide/retries-logging) passes
  it on, and a call that breaks is the caller's to start again from its first event.
- **It needs every layer to pass it on.** Through a layer of your own that wraps `aws.Call` or
  `aws.Transport` and does not end in `..`, such a call fails before anything is sent, as
  `NoEventStreams`: there is no way to send it whole. With a signer of your own that only signs
  requests, a signed call fails at its first event, as `NoEventSigning`.
  [Streams](/guide/streams#duplex-layers) says what a layer has to pass on.
- **One sender.** The events of a call are signed in a chain, so they go out in one order from
  one place. Reading the answer from one task while another sends is tested on the transport, and
  not with an `aws.Duplex`.

What writing a body piece by piece does not do:

- **A checksum is computed for it in one case.** One follows the body in a trailer
  (`aws-chunked`), for Amazon S3 over HTTPS, where the payload is not signed:
  [A checksum behind a streamed upload](/guide/s3#trailer-checksums). Anywhere else the client
  sends no trailer behind such a body, and no `x-amz-checksum-*` or `Content-MD5` of its own
  making. A checksum the caller knows goes in a header of the input.
  A body that is at hand whole [is given a checksum](/guide/s3#checksums).
- **A service that signs the body wants its hash first.** Amazon S3, and an operation whose model
  says `aws.auth#unsignedPayload`, are signed without the body. For any other service the caller
  gives the SHA-256 of the whole body in `aws.BodyOptions.sha256` before the first byte, which
  means reading the body twice or knowing its hash from elsewhere. Without it the call fails before
  anything is sent. Over plain HTTP the same holds for Amazon S3 and those operations: a body that
  is neither signed nor under TLS is refused as `InvalidRequest`, and `sha256` or HTTPS is the way
  out. The AWS SDK for Java sends it there, signed in chunks or not at all.
- **Amazon S3 wants the length first.** Without `aws.BodyOptions.length` a body goes out in
  chunks, and S3 wants to know the size of a body before it starts.
- **An upload is sent once.** [A retry layer](/guide/retries-logging) passes it on and never
  sends it again: the bytes that went out are not kept. The plain operation, whose body is in
  memory, is retried.
- **Only a payload is written that way.** An operation has an `_upload` variant when it belongs to
  a REST service and its input holds a stream of bytes. Every other request body is whole in
  memory, an `aws.Blob` in a JSON document included.
- **Over HTTP/1.1.** An upload does not ask for HTTP/2.
- **A layer has to pass the writing on.** Through a layer of your own that wraps `aws.Call` or
  `aws.Transport` and does not end in `..`, an upload keeps its pieces and sends them whole, up to
  {{ $size(1073741824) }}: [Streams](/guide/streams#upload-layers) says why.
- **No test calls an `_upload` function of a generated client against a scripted transport.** The
  runtime's tests go through a client declared for them, and the binding's through a local server.
  The one such function that is called is `put_object_upload`, by the
  [S3 example](/guide/examples#s3) and the [S3 checksums example](/guide/examples#s3checks), which
  `scripts/integration.sh` runs against AWS Emulator.

What reading as it arrives does not do:

- **The first byte of a body has to come within `request_timeout_ms`.** A streamed call returns with
  the first bytes of its body, so a service that is silent for longer before its first event fails
  the call as `Timeout`. After that, each wait for more has the same bound, and a read that ran out
  of it [can be asked again](/guide/streams#waiting).
- **Nothing puts a broken stream back together.** [A retry layer](/guide/retries-logging) sends a
  call again until its response has begun, and never after: a download that breaks in the middle
  fails the read, and starting again is the caller's.
- **An event is whole in memory**, and so is the answer of a streamed call that did not succeed.
- **A message of an event stream is at most 25,296,912 bytes.** That is 24 MiB of payload, the most
  the CRT's own decoder takes (`AWS_EVENT_STREAM_MAX_MESSAGE_SIZE`), 128 KiB of headers and the 16
  bytes around them. A message that says it is longer is refused from its first twelve bytes, as
  `MalformedEvent`, before anything is kept for it. The same bound holds for a message that is
  sent. An event that is signed, on a call that goes both ways, travels inside a second message
  that adds 83 bytes (`aws.sigv4.SIGNED_EVENT_OVERHEAD`), so such an event may be 83 bytes
  shorter: 25,296,829 bytes. A longer one is refused before it is signed, with the same words. Up to 0.7.0 the bound was {{ $size(1073741824) }}. The format has room for 4 GiB. No model
  says how long an event of its service can be, so a service whose events are longer than 24 MiB
  cannot be read: none is known.
- **A layer has to pass the reading on.** Through a layer of your own that wraps `aws.Call` or
  `aws.Transport` and does not end in `..`, every answer comes whole, as in 0.2.0:
  [Streams](/guide/streams#whole-through-a-layer) says why, and what to change.

An answer that is held whole has a limit. One larger than {{ $size($facts.shim.max_body_bytes) }}, or
one whose headers come to more than {{ $size($facts.shim.max_headers_bytes) }}, fails with a
`Transport` error, code `ResponseTooLarge`, which is not sent again. The body of an answer that is
read as it arrives has no limit; its headers have the same one.

The limit on headers counts whole lines. A line that a server never ends, be it the status line, a
header or the size of a chunk, is held as it arrives, with no limit but `request_timeout_ms`: such a
call fails as `Timeout`, after holding what the server sent until then.

In an answer that is read as it arrives, such a line behind the head, the size of a chunk or a
trailer, has not even that limit. The read fails as `Timeout` and the answer stays open, as it is
meant to, so what the server keeps sending is held until the answer is closed. It takes a server
that means harm, or one that is broken in an unusual way. A reader that
[reads on after a `Timeout`](/guide/streams#waiting) bounds how often it does, as the example there
does.

Whether a body is whole is known where it has a length or comes in chunks: one that stops short
fails the read. A body with neither ends where its connection does, cut off or not. The services
of AWS frame their answers; a gateway or a proxy of your own may not.

## Amazon S3 is the plain path {#s3}

Requests to a bucket or an access point, addressed the way S3's endpoint rules say (virtual-hosted,
path-style, FIPS, dual stack), signed the way S3 wants. [Where a call goes](/guide/endpoints#s3)
shows the addresses. A request whose body is at hand carries a
[flexible checksum](/guide/s3#checksums), an answer that states one is checked, and
[presigned URLs](/guide/s3#presigned) are made: what is left of both is said below.

Not there:

- a body that is [written piece by piece](#streaming) without its length;
- following a redirect to the bucket's region without the layer
  [`aws.Call.S3Redirect`](/guide/s3#region-redirect), to a region of another partition, for a body
  that is written piece by piece, and with `endpoint_url`;
- a directory bucket without the layer [`aws.Call.S3Express`](/guide/s3#directory-buckets), and a
  Multi-Region Access Point without the signer of `aws.crt`;
- a transfer that is resumed, a sync of a directory or a prefix, and a progress callback in the
  [transfer manager](/guide/s3#transfer-limits).

Of directory buckets, Multi-Region Access Points, transfer acceleration, the redirect and the
transfer manager, [the table above](#met) says what has met AWS: a Multi-Region Access Point
has, and transfer acceleration has not.

### Checksums {#checksums}

[Checksums](/guide/s3#checksums) says what a request carries and what is checked of an answer. What
is left of it:

- **A body written piece by piece carries one over HTTPS alone.** An `_upload`
  function ends the body with its checksum in a trailer. Over plain HTTP, and with a SHA-256 in
  the options of the upload, it carries none, and an upload that names an algorithm or whose
  operation requires a checksum is refused as `InvalidRequest`.
- **Six algorithms.** CRC32, CRC32C, CRC64NVME, SHA-1, SHA-256 and SHA-512 are computed, in Blood.
  The model of S3 also names MD5, XXHASH64, XXHASH3 and XXHASH128. A request that names one of those
  fails before it is sent, as `InvalidInput`, and an answer that states only one of those fails as
  `ChecksumNotVerified`, where the AWS SDK for Java hands the body over unchecked;
  `response_checksums: .WhenRequired` reads it without a check. The client computes no `Content-MD5` any more: an operation that requires a checksum is
  sent a CRC32, as the AWS SDKs send it, and an MD5 you compute yourself goes in `content_md5`.
- **The checksum of a multipart object is not checked.** An answer whose checksum ends in `-` and
  the number of its parts states a checksum of the checksums of the parts, not of the body.
- **A range is not checked.** An answer with status 206 or a `Content-Range` is not held against a
  checksum it states, which may be that of the whole object, and a `GET` with a `Range` does not
  ask for one. The one exception is a request that names a part number, whose answer does not say
  that its checksum is of the whole object.
- **A streamed answer fails at its end.** The bytes of `get_object_stream` are handed over before
  their checksum is known, and a body that is closed early is not checked. Such a mismatch is not
  retryable, and no retry layer sees it.
- **A mismatch of a whole answer is retried only behind a retry layer**, and only through
  `aws.Call.Live`, which makes the check. An `aws.Call` of your own that answers in its place
  checks nothing.
- **New headers by default.** `x-amz-sdk-checksum-algorithm` and `x-amz-checksum-crc32` on
  `PutObject`, `UploadPart` and four more operations of S3, and `x-amz-checksum-mode` on `GetObject`,
  `GetObjectAnnotation` and `GetPart`. A store that speaks S3's protocol and refuses them needs
  [`.WhenRequired`](/guide/s3#checksum-settings). An operation that requires a checksum carries
  the CRC32 headers under `.WhenRequired` too, where 0.4.0 sent `Content-MD5`: a store that takes
  only an MD5 there is given one in `content_md5`, by the caller.
- **It has met AWS Emulator, and Amazon S3.** [The S3 checksums example](/guide/examples#s3checks)
  puts and gets an object with each of CRC32, CRC32C, CRC64NVME, SHA-1 and SHA-256, has a checksum
  of another body refused as `BadDigest`, and sees a body that changed on the way back fail as
  `ChecksumMismatch` after three tries: against the emulator on every push, and against Amazon S3
  in the part `examples` of [the proof on AWS](/project/aws-proof#ran), which passed. A body
  cannot be changed on its way back from AWS, so that check is the emulator's and the tests'.
  SHA-512 is a question the part `transfer` asks, which fails nothing. From its source, the emulator
  does not check the checksum in a trailer.
- **Only the S3 client has been tested with it.** AWS's models mark 36 operations this way, 35 of
  them in S3. No checked-in client has the other one.

### Presigned URLs {#presigned}

[Presigned URLs](/guide/s3#presigned) shows them. What is left:

- **Generated functions for S3 alone.** `aws.Call.presign` takes a request written by hand for any
  service signed with Signature Version 4.
- **A `PresignedUrl` is filled in for ten operations.** The client presigns
  [a copy from another region](/guide/calling-services#presigned-copies) of EC2, RDS, Neptune and
  DocumentDB. No such copy has met a service, on AWS or elsewhere.
- **No SigV4A.** A URL for a Multi-Region Access Point is refused as `UnsupportedAuth`: a URL is
  presigned with Signature Version 4 alone.
- **No `select_object_content`**, and no `_stream` or `_upload` form: an operation is presigned in
  its whole form only. `aws.Call.presign` refuses a request marked as one whose body comes
  afterwards, or as one of HTTP/2.
- **Nothing is computed from a body.** A presigned upload carries no checksum unless the input
  states one, and whoever sends the request then has to send a body that has it.
- **A `PUT` and a `GET` of S3 have met AWS Emulator**, in CI. The S3 example fetches a presigned
  `GET`. The S3 checksums example puts and gets with URLs alone, and curl does the same with
  URLs the example wrote, which shows that a program that is not this library can use them. A URL
  past its time, and one whose signature was changed, are refused there. On AWS the same two
  examples ran in the part `examples` of [the proof](/project/aws-proof#ran), which passed, with
  curl sending the URLs to Amazon S3. No
  URL of another service has met anything. The signatures rest on the example of the Amazon S3 API reference, eleven
  `query-*` vectors of aws-c-auth, and URLs whose signatures are botocore's.
- **The form of an upload from a browser has met Amazon S3, and no emulator.**
  [`aws.s3.presign.post_object`](/guide/s3#presigned-post) signs the policy of a presigned POST,
  and its policies and signatures are byte for byte those of botocore. In the part `signing` of
  [the proof on AWS](/project/aws-proof#ran), which passed, curl posted a form to S3, and S3
  refused a file the policy does not allow. No form has been posted to AWS Emulator. It is for general purpose buckets: a directory bucket and a
  Multi-Region Access Point are refused.
- **The database tokens have met one database.** [`aws.tokens`](/guide/credentials#database-tokens)
  makes the tokens of Amazon RDS, Aurora and Aurora DSQL, which are the ones of botocore's own
  tests. In the part `rds` of [the proof on AWS](/project/aws-proof#ran), which passed, the
  token of Amazon RDS signed a user in to a PostgreSQL instance, with `psql` over TLS, and a
  token that was changed was refused. MySQL, Aurora and Aurora DSQL have been given none.
- **The tokens of Amazon ElastiCache have met one cache.**
  [`aws.tokens.elasticache` and `elasticache_serverless`](/guide/credentials#elasticache-tokens),
  new in 1.5.0, presign the request that the ElastiCache User Guide describes in
  [Authenticating with IAM](https://docs.aws.amazon.com/AmazonElastiCache/latest/dg/auth-iam.html)
  (read on 2026-12-28), and the tests hold the tokens byte for byte to what the Python sample
  of that page gives with botocore. The page asks for `ResourceType=ServerlessCache` with a
  serverless cache and says ElastiCache rejects a token that has it for a replication group,
  which is why there are two functions. What it says of the user, of TLS, of the 15 minutes
  of a token and of the 12 hours of a connection is on
  [the guide page](/guide/credentials#elasticache-tokens). In the part `elasticache` of
  [the proof on AWS](/project/aws-proof#ran), which passed, a serverless cache of Valkey took
  the token of `elasticache_serverless` (`AUTH`, then `PING`) and refused one that was changed.
  No replication group has been given the token of `aws.tokens.elasticache`. boto3 has no function for this token to hold it to;
  Valkey GLIDE and AWS's Developer Toolkit for ElastiCache make it, and neither was run
  beside this library.
- **The token of Amazon MemoryDB has met one cluster.**
  [`aws.tokens.memorydb`](/guide/credentials#memorydb-tokens), new in 1.5.0, presigns the
  request that the two samples of the MemoryDB Developer Guide build in
  [Authenticating with IAM](https://docs.aws.amazon.com/memorydb/latest/devguide/auth-iam.html) (read on 2026-12-28): the one of ElastiCache for the
  service `memorydb`. The tests hold the token byte for byte to what the Python sample of
  that page returns (`MemoryDBIAMProvider`, which signs with botocore's
  `SigV4QueryAuth(credentials, "memorydb", region, expires=900)`), and to the signature the
  Java sample gave when it was run once. The Java sample writes `X-Amz-Expires=899` and its
  parameters in another order; this library writes 900 and the order of botocore. In the part
  `memorydb` of [the proof on AWS](/project/aws-proof#ran), which passed, a cluster of one node
  took the token, tried by a function inside its VPC, and refused one that was changed.
- **The signed URLs and cookies of Amazon CloudFront have met one distribution.**
  [`aws.cloudfront_signer`](/guide/cloudfront), new in 1.5.0, signs with a key of RSA or of
  ECDSA on P-256, over SHA-1 or over SHA-256. In the part `cloudfront` of
  [the proof on AWS](/project/aws-proof#ran), which passed, `curl` got a file from a
  distribution with each of sixteen: a URL and cookies, canned and custom, over SHA-1 and over
  SHA-256, with a key of RSA and one of ECDSA; and was answered 403 with what was past its
  time, signed for another file or another site, or not signed. With a key of RSA its
  URLs are byte for byte those of botocore's `CloudFrontSigner` for the same key, and over
  SHA-256 they hold the signatures botocore gives with a signer that hashes so. The cookies
  have no reference in another SDK that was run: their values are the parts of those URLs. What
  CloudFront does with a policy (how it compares a resource, which addresses and which times
  it takes, which keys) is on [the guide page](/guide/cloudfront), from the
  [CloudFront Developer Guide](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-signed-urls.html)
  as it read on 2026-12-28. **What rested on reading, and the distribution of the proof then
  took**: where
  `Hash-Algorithm=SHA256` stands in a URL (last, as in the guide's example and in the source
  of `@aws-sdk/cloudfront-signer`; botocore has no such parameter), and the fourth cookie,
  `CloudFront-Hash-Algorithm`. What CloudFront does with an address or a start time in a
  custom policy, and with a key pair of the account, no check asked. **A signature of ECDSA is another each time**, so the tests
  verify each one under the public key of the test key instead of comparing it; the
  `cryptography` package of Python verified 240 of them and 18 URLs and sets of cookies,
  on Linux, and later 640 signatures of 21 keys in every form that is read. **The document of
  a key of ECDSA is read by this library, not by aws-c-cal**, whose own reader does
  something else on each system for a key without its public key, and on Linux signs with a
  key of chance: so the same documents are read and refused everywhere, a document whose
  public key is not the one of its private key is refused, and nothing may follow the key in
  its block. A key in SEC 1 that names no curve is refused, as OpenSSL refuses it, and so is
  a public key written as a compressed point.
  **The bounds of this library are its own**: it signs with an RSA
  key of 2048 to 4096 bits, where CloudFront documents
  [RSA 2048 for a key group](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/private-content-trusted-signers.html)
  and 1024, 2048 or 4096 bits for a key pair of the account; and it refuses a time after
  2038-01-19T03:14:07Z, where CloudFront documents a 64-bit number of seconds. **Two rules of
  the guide are held to before anything is signed**: a URL with a query parameter of its own
  named `Expires`, `Policy`, `Signature`, `Key-Pair-Id` or `Hash-Algorithm` is refused, and
  so is, with a canned policy, a URL with an unencoded `*`, with a second `?` or with a `?`
  and nothing behind it, since CloudFront reads `*` and `?` as wildcards in a canned policy
  too. A name is refused in any capitals, with percent-encoded letters and behind a `;` as
  well: the guide does not say whether CloudFront reads `expires` as `Expires`, so refusing
  it is this library's caution and may refuse a parameter CloudFront would let through. A
  URL that does not begin with `http://` or `https://` is refused, and so is a resource of a
  custom policy that begins with none of `http://`, `https://` and `*`, which is what the
  guide lets them begin with. A key
  behind a passphrase is not read. The signature is made by aws-c-cal, which uses another
  library on each system: the tests have run with AWS-LC on Linux x86-64, and with the
  libraries of macOS and Windows only where CI runs them.

The tests send S3 calls to [access points on Outposts](/guide/s3#outposts)
through a scripted transport, and [`aws.s3control`](/guide/endpoints#s3-control) sends the ARN of
an access point or a bucket on an outpost where the SDKs do. It does not fill the account of a
call from the ARN. No such call has met an outpost.

`WriteGetObjectResponse`, the answer of an S3 Object Lambda function, is generated and goes to the host
S3's rules name for it. Its model lets the body travel unsigned. `write_get_object_response`, which
has the body in memory, signs a hash of it all the same, as every request with its body at hand is
signed; `write_get_object_response_upload`, which is [written the body](/guide/streams#uploads)
piece by piece, signs without it. No test has sent either to AWS, and AWS Emulator has no Object
Lambda.

With `aws.Config.endpoint_url` a bucket goes into the host name, as it does without, unless its name
cannot be in one or the address is a number, `http://127.0.0.1:4566`. An emulator or a proxy that is
reached by a name and does not answer under `bucket.its-host` needs `s3_addressing_style: .Path`.

An error S3 sends after answering 200 fails the call. A retry layer counts such an answer as a
failed try and sends the call again when the code of the error is a retryable one:
[An error after a 200](/guide/retries-logging#late-errors). No test has
seen S3 itself answer so.

## Endpoints follow the rule sets {#endpoints}

Where a call goes is decided by the endpoint rule set of its service:
[Where a call goes](/guide/endpoints). The rules learn the account of the credentials, DynamoDB's
batch and transaction operations hand the rules their tables, and the rule set is parsed once.
Each leaves something:

- **Endpoints per account.** The rules get the account of the credentials and
  `aws.Config.account_id_endpoint_mode`, for the four services whose rule sets ask for them: DynamoDB,
  DynamoDB Streams, EventBridgeV2 and Kinesis. [The endpoint of an account](/guide/endpoints#account)
  says where a call goes then. Left: no call has been sent to such an endpoint, at AWS or at the
  emulator. With `aws.crt.Live` each call to one of the four resolves the credentials twice, once for
  the account and once to sign. And the account has been seen to come out of the CRT's chain from
  `AWS_ACCOUNT_ID` only: no test has a profile, a role or a metadata service name one. An account
  longer than the binding has room for reads as none. `aws.Config.target` and `aws.Config.url` do
  not know the account: they answer the regional endpoint for these four services.
- **`operationContextParams`.** The five operations that have them, all of DynamoDB, hand the rules
  the tables they name: `BatchGetItem`, `BatchWriteItem`, `ImportTable`, `TransactGetItems` and
  `TransactWriteItems`. Left: their paths are read by `aws.jmespath`, which knows the forms the
  models use today and refuses the rest of the language. A path the generator cannot read or follow
  is left out, and its operation hands the rules nothing for it.
- **A cache.** `aws.Call.Live` parses a rule set once and keeps it:
  [What it costs](/guide/endpoints#cost). Left: no resolved endpoint is kept, so the rules are still
  evaluated for every call. The cache holds 64 rule sets, and one more takes the place of one of
  them, so a program that calls more than 64 services parses one now and then.
  `aws.Config.target` and `aws.rules.resolve` do not use it, and parse for every call.

A service [declared by hand](/guide/endpoints#by-hand) without rules gets the regional pattern, which
knows no global service, no FIPS and no dual stack: a call that asks for a FIPS or a dual-stack
endpoint there is refused with `NoEndpoint` before anything is sent.

## Endpoint discovery is a layer you add {#discovery}

{{ $n($t.discovered_operations) }} operations of {{ $list($t.services_with_discovered) }} are not
handled at the regional endpoint: their model says they must go to an address that the service's
`DescribeEndpoints` returns (`aws.api#clientDiscoveredEndpoint`, required). The SDKs look that address
up and keep it for as long as the answer allows. The layer `aws.Call.Discovery(config)`
does it: it asks `DescribeEndpoints`, keeps the address for as long as the answer says, a week at
most, and sends the call there. [Endpoint discovery](/guide/endpoints#discovery) has the layer and
its test. What is left of it:

- **It is a layer you add.** Without it `aws.Call.Live` refuses such an operation before anything is
  sent, as `NoEndpointDiscovery`. The snippet below
  works without the layer: with `endpoint_url` nothing is refused and nothing is discovered.
- **It has never been served by Timestream.** The tests play `DescribeEndpoints` from a script. What the real
  one answers, and that the service takes the call at the address it names, is not verified.
  The part `services` of [the proof on AWS](/project/aws-proof#services) calls the two
  services of Timestream through the layer, with a role that is expected to be refused at
  `DescribeEndpoints` already: a refusal there shows a signature that was taken, and nothing
  of discovery.
- **A discovery that fails fails the call.** The layer keeps no older address to fall back on.
  For an operation the regional endpoint handles too, it does: see the last item.
- **An address is a host name, reached over HTTPS.** An answer that names a scheme, a port or a
  path is refused, as `EndpointDiscoveryFailed`.
- **One address for each service and caller.** The layer takes the first endpoint of the answer and
  keeps it under the name of the service and the access key id of the signer, or else the account
  of its credentials. A signer of your own that tells neither shares one address among its callers.
  The layer is written for the awsJson protocols, which is what the two Timestream services speak.
- **Optional discovery is off unless asked for.** DynamoDB marks 46 operations as ones that may
  use a discovered endpoint and need not. They go to the endpoint the rules give.
  The layer discovers for them where `aws.Config.endpoint_discovery` is
  `.Enabled`, and not otherwise. A discovery that gets no answer, a connection that failed or a
  timeout, then sends the call to the last
  address, else to the endpoint of the rules, and the service is not asked again for 60 seconds.
  A discovery that was cancelled fails the call.
  The caller needs the permission `dynamodb:DescribeEndpoints`. `.Disabled` refuses the
  operations of Timestream as `EndpointDiscoveryRequired`. None of it has met DynamoDB:
  [Where a model allows it](/guide/endpoints#discovery-settings).

Without the layer, ask for the address and build the client with it:

```blood
let found = aws.timestreamwrite.TimestreamWrite.describe_endpoints(aws.timestreamwrite.DescribeEndpointsRequest {})?
let .Some(endpoints) = found.endpoints else { return }
let .Some(address) = endpoints[0].address else { return }
let cell = aws.Config { region_name: "eu-west-1", endpoint_url: "https://${address}" }
// `aws.Call.Live(cell)` sends every call of the client to that address.
```

## What the SDKs add by hand {#by-hand}

A few services want something their model does not say, and each official SDK adds it by hand. The
generator adds two of these, a header on every call of the service
([`aws.Api.headers`](/reference/api/call)):

| Service | Header | Why |
|---|---|---|
| Amazon S3 Glacier | `x-amz-glacier-version`, with the version of its API | the service wants to be told which version a request speaks |
| Amazon API Gateway | `accept: application/json` | it answers in HAL otherwise, which the generated readers do not expect |

Neither has been sent to AWS. The rest of what the SDK for Python adds by hand is left to the caller:

- **Route 53.** An id comes back with its kind in front, `/hostedzone/Z1D633PJN98FT9`, and a request
  takes it bare: pass what follows the last slash.
- **Glacier.** `account_id` is `-` for the account of the credentials. An upload carries the SHA-256
  tree hash of its body in `checksum`, which the caller computes. The SDKs also send the plain
  SHA-256 of the body in `x-amz-content-sha256`, a header this client sends to Amazon S3, and with a
  body its signature does not cover, and not to Glacier. `upload_archive_upload` and
  `upload_multipart_part_upload`, which take the body piece by piece, want that SHA-256 from the
  caller as well, in `aws.BodyOptions.sha256`, for the signature.
- **EC2 `RunInstances`.** `user_data` is the Base64 of the script, which the caller encodes.
- **EC2 `CopySnapshot`, and the copies of RDS across regions.** They take a presigned URL of the
  copy itself. The client [fills the URL in](/guide/calling-services#presigned-copies)
  for ten operations of EC2, RDS, Neptune and DocumentDB, when the input names the source region
  and no URL.
- **Amazon S3 with a key of your own (SSE-C).** The key travels as Base64 next to the Base64 of its
  MD5, both of which the caller computes. The source of `CopyObject` is `bucket/key` with the key
  percent-encoded by the caller.
- **Machine Learning `Predict`.** The call goes to the address the model's `PredictEndpoint` names:
  give it as `aws.Config.endpoint_url`.

## Pagination and waiters {#pagination}

The models mark {{ $n($t.paginated_operations) }} operations as paginated and
{{ $n($t.waitable_operations) }} as something to wait for, with {{ $n($t.waiters) }} waiters.
Both are generated from those marks:
[a function that gives the next page](/guide/pagination-concurrency#pages) for each of the
{{ $n($t.generated_pages) }} paginated operations, in {{ $t.services_with_pages }} packages, and
[a function for each waiter](/guide/pagination-concurrency#waiters),
{{ $n($t.generated_waiters) }} in {{ $t.services_with_waiters }} packages. What is left:

- **Little of it has met AWS.** In parts of [the proof on AWS](/project/aws-proof#ran) that
  passed, the waiter of a table of DynamoDB ran in its example, and pages and waiters of Amazon
  S3 in the part `signing`. Against AWS Emulator, in CI, the examples call pages and waiters
  in each of the seven protocols: [What is tested](/project/testing#matrix) names them, ten
  paginated operations and fourteen waiters. The tests call the pages of seven operations and ten waiters, of DynamoDB, S3,
  IAM and EC2, against a fake `aws.Call`. Every other function is type-checked and nothing more.
- **A page is a whole answer.** No function gives the items of all pages one at a time.
- **The token ends the pages, and a flag beside it for the operations of a table.** The table is the
  AWS SDK for Java's: [Pagination](/guide/pagination-concurrency#pages) has it. Any other operation
  is asked again as long as it hands a token over, whatever else its answer says, as Amazon
  CloudFront and `ListObjectsV2` of S3 are.
- **A token that comes back fails the pages**, as `PageTokenRepeated`. The AWS SDK for Java asks for
  that page for ever.
- **Some listings have no function**: `ListObjects`, `ListObjectVersions` and `ListMultipartUploads`
  of S3, `ListResourceRecordSets` of Route 53 and `DescribeStream` of Kinesis go on from more than one
  member of the answer, or from an item of it, and the model marks no token for them.
- **The waiters pause as the model says**, 20 seconds at least for DynamoDB `TableExists`.
  `aws.WaitOptions` takes other delays: the examples that call waiters against the emulator
  set them to one to two seconds. Two older examples keep a loop by hand.
- **The pause of a waiter is not random.** Where it falls between the shortest delay and the
  doubled one is taken from the reading of the clock.
- **JMESPath in part.** The evaluator reads the forms the waiters of the models use: members,
  `[]`, `[*]`, `.*`, filters, a list of expressions, literals, comparisons, `&&`, `||`, `!`,
  `length` and `contains`. It refuses an index, a slice, a hash, an expression reference and
  every other function. The generator writes no waiter for a model that uses one of those, and
  says so in its summary; no model does today. It is not a JMESPath library for other uses.
- **A JMESPath expression is at most 64 deep**, in what is open at once (parentheses, brackets,
  arguments, `!`) and in operators one after the other. A deeper one is refused. The deepest
  waiter of the models is 4 deep and has 10 operators.
- **A wait is at most 1,000,000,000 seconds**, some thirty years. A longer `max_wait_s` or delay
  is taken as that.
- **A waiter the generator cannot write is left out**, with the reason in the generator's
  summary line: an acceptor that matches on the input as well as the output, a comparator
  other than the four of Smithy's strings and booleans, a path that leads to a timestamp. So is
  a paginated operation whose token it cannot follow. Neither happens with today's models.

## Dates from 1677 to 2262 {#dates}

A timestamp of a generated client is Blood's own `std.time.Timestamp`: a number of nanoseconds
since 1970 in an `i64`, which reaches from 1677-09-21T00:12:43Z to 2262-04-11T23:47:16Z. An answer
with a date beyond it, such as the `9999-12-31T23:59:59Z` a service sends for "never", fails as
`MalformedResponse`, and the message names the member. Up to 1.8.1 it was read as the nearest end of
the range, a date no service had sent.

- **The whole answer fails, and not the member alone.** Nothing reads the rest of it.
- **`aws.from_epoch_seconds` gives the nearest end** for seconds beyond the range, and does not
  fail. `aws.is_far_future(t)` and `aws.is_far_past(t)` say whether `t` is that end, and
  `aws.from_epoch_seconds_checked`, *new in 2.1.0*, gives nothing for such seconds.
- **An event of AWS Lambda with a date beyond it is refused** as `InvalidEvent`, *from 2.1.0*. 2.0.0
  read the nearest end of the range.
- **A date in an answer is read in any of the three forms**, whichever its member has in the model.

### What a timestamp costs {#timestamps}

Up to 0.7.0 a timestamp was one of four types of the library, `aws.Timestamp`, `aws.DateTime`,
`aws.HttpDate` and `aws.EpochSeconds`, one for each form it travels in. In 1.0.0 it is
`std.time.Timestamp` everywhere, and the form is said beside the member, in an attribute.
[Upgrading](/guide/upgrading#timestamps) has the lines to change. What that leaves:

- **`std.Json` has no form for a `std.time.Timestamp`.** So `@derive(std.Json)` is refused for a
  structure with one, and the generator [writes the JSON out](/reference/generated-packages#wide-json)
  for each such structure of a JSON body: {{ $n($t.time_json_structures) }} structures in
  {{ $t.services_with_time_json }} services. That is most of what made the generated code grow to
  {{ $n($t.generated_lines) }} lines. A structure you write by hand for a JSON body needs the same:
  [A service by hand](/guide/handwritten-service) shows it.
  [anomalyco/blood#7262](https://github.com/anomalyco/blood/issues/7262) asks Blood for what would
  let the deriver do it again.
- **A required timestamp has no `Default`.** `std.time.Timestamp` has none, so a structure with a
  timestamp that is not an `Option` cannot `@derive(Default)`. In a generated client that is a
  required member of a request, which has no default whatever its type:
  [Defaults of the models](#defaults).
- **What is sent has milliseconds, or seconds in an HTTP date.** What is finer is dropped.

### An HTTP date is in GMT {#http-dates}

A timestamp in a header travels as an HTTP date, `Tue, 14 Nov 2023 22:13:20 GMT`. The zone of one
that is read has to be `GMT`, `UTC`, `UT`, `Z`, `+0000` or `-0000`. A date in another zone, `EST`
or `+0200`, is refused: the answer fails as `MalformedResponse`. Up to 0.7.0 such a date was read
as if it were GMT, hours off and without a word. Fuzzing found it. The services of AWS send GMT.

## JSON: a member given twice {#json-twice}

A JSON object in an answer that names one member of a structure twice is refused: the answer
fails as `MalformedResponse`. That holds for both readers a structure can have, the one Blood's
deriver writes and the one the generator
[writes out](/reference/generated-packages#wide-json) for a float, a timestamp or its size, and a
test pins each down. No service of AWS is known to send a member twice.

Up to 0.7.0 the two differed: the reader that is written out read the last of the two. Fuzzing
found the difference.

Two things are not refused, in either reader: a key given twice in a map keeps the last value, and
a member this client does not know is skipped however often it comes.

## What a reader refuses {#readers}

The readers bound what one answer can cost. Past a bound the answer fails as `MalformedResponse`,
or the event as `MalformedEvent`:

| Bound | Value |
|---|---|
| Nesting in a CBOR body | 128 |
| Nesting in an XML body | 128 |
| Nesting in a JSON body | `std.json.MAX_DEPTH`, Blood's own |
| Nesting in a JMESPath expression | 64 |
| A message of an event stream | 25,296,912 bytes |
| The headers of an answer | {{ $size($facts.shim.max_headers_bytes) }} |
| An answer that is held whole | {{ $size($facts.shim.max_body_bytes) }} |
| The pause a service asks for with `x-amz-retry-after` | Five seconds more than the pause the retry layer would have made |

An XML body with a `DOCTYPE` or an entity of its own is refused. A length in a CBOR body or an
event that no input can hold is refused before memory is set aside for it.
[What is tested](/project/testing#fuzzing) says how these were tried.

## Floats that are not numbers {#floats}

A float that is NaN or infinite travels in a JSON body as Smithy has it: as the string `"NaN"`, `"Infinity"` or `"-Infinity"`, written and read, in the awsJson
protocols and in restJson1. Blood's `std.json` writes such a float as `null` and reads no string as a
float, and its `impl std.Json` for the floats cannot be replaced from a package. So the generator
does not hand a float to it. A structure of a JSON body with a float among its members, or a list or
a map of floats, has its `impl std.Json` [written out](/reference/generated-packages#wide-json):
{{ $n($t.float_json_structures) }} structures in {{ $t.services_with_float_json }} services.
[A timestamp](#timestamps) does the same to many more. A float
that is a member of the JSON body of a REST input or output is marked
[`@aws.Http(float: true)`](/reference/attributes#rest):
{{ $n($t.float_body_members) }} members in {{ $t.services_with_float_body_members }} services. A
string in the place of a float that names none of the three fails with `MalformedResponse`.

In a header, a query parameter, a form, an XML body and a CBOR body they travel as Smithy says.

## Unions {#unions}

A union is an `enum`: one variant for each member, which
carries the member's value, and `Unknown(aws.UnknownMember)`. That holds in the seven protocols and in the streams
of events, read and sent: {{ $n($t.unions) }} unions in {{ $t.services_with_unions }} services. A
value is one member and no more, and the compiler checks it.
[Calling services](/guide/calling-services#unions) is the guide, and
[Generated packages](/reference/generated-packages#unions) shows what is written.

What is left:

- **A member this client does not know loses its content.** AWS adds members to its unions over
  time. A member that the model this client was generated from does not have is read as
  `Unknown(member)`, where `member.name` is the name it has on the wire. Nothing of its value is
  kept. `aws.UnknownMember` is a structure so that a later release can keep more without breaking
  a `match`: read it by field, and do not build one outside a test.
- **An `Unknown` cannot be sent.** A call whose input holds one fails before anything goes out, with
  `aws.Error { kind: .Config, code: "InvalidRequest" }`, and the message names the union and the
  member. So a program that reads a value and writes it back fails, clearly, where the value holds a
  member this client does not know: a client generated from a newer model is the way out.
  `Unknown(aws.UnknownMember {})`, a union of which no member is set, is what `Default` gives and
  fails the same way. `member.is_unset()` tells it.
- **An event this client does not know loses its content too.** A stream hands it over as `Unknown`
  with its name: [`next`](/guide/streams#what-can-come-down-a-stream) keeps nothing of its payload.
- **An answer that sets several members is refused.** A union has one member set, and an answer
  with more than one fails as `MalformedResponse`, in every protocol. Up to 0.7.0 it was read as
  one of them.
- **`std.json.encode` on a value that holds an `Unknown` gives no JSON.** A generated type has the
  public `impl` of `std.Json`, and it is there for the SDK's own way of sending, which checks. The
  text `std.json.encode(value)` returns for such a value holds a mark between two NUL bytes where
  the union would be, with the reason it cannot be sent. Check a value you encode yourself for
  `Unknown` first.
- **In awsQuery and ec2Query a variant whose structure sets no member is not sent.** A form has a
  pair for each member that is set and none for the structure, so the request goes out as it would
  without the union. That is the protocol's own limit. No awsQuery or ec2Query model has such a
  variant today.

## Defaults of the models {#defaults}

A model may give a member a default value (`smithy.api#default`). The client neither sends it nor
reads it into an answer, as the AWS SDK for Java does not: such a member is an `Option`, and it is
`.None` when nobody set it. The service applies its own default to a request.

What is not there is not made up either:

- **In a request**, a required member without a default in the model has no initial value. A literal
  that leaves it out does not compile. One set to `""`, `0` or `false` is sent as that.
- **In an answer**, every member is an `Option`, lists and maps included, whatever the model
  requires. A required member the service left out is `.None`, and the call does not fail for it. An
  absent list is told from an empty one.
- **A structure that is both sent and answered**, as `Tag` of S3 is, has the members of an answer. So
  the compiler does not say which of them a request needs: a member left unset is not sent, and the
  service refuses the request.

Up to 1.8.1 a required member started at `""`, `0`, `false`, 1970 or the default of the model, and an
answer without it was read as that.

## One error type {#errors}

Every operation fails with one `aws.Error`. A function's `fails` says `aws.Error` whatever it calls,
and no signature says which errors one operation has. [Errors](/guide/errors) is the guide.

The errors of a model have their members: the item behind DynamoDB's
`ConditionalCheckFailedException`, the storage class behind S3's `InvalidObjectState`. The `error`
namespace of each generated package has an enum, `Modeled`, with one variant for each error the
model names and `Unknown`, and a function, `of(e: aws.Error) -> Modeled`. A variant holds the
structure of its error, which is generated as a type of the package:
{{ $n($t.modeled_errors) }} errors in {{ $t.services_with_modeled_errors }} of
{{ $n($t.services) }} services. The models of the two others name no error: Amazon EC2 and Amazon
SageMaker Metrics. `aws.Error` has two fields, `headers` and
`body`, which hold the error response, and `of` reads the members from them. It never fails: a body
that cannot be read gives the variant of the code with no member set.
[The members of an error](/guide/errors#members) shows it, and
[Generated packages](/reference/generated-packages#errors-blood) shows what is written.

### Why not a row of errors for each operation {#errors-rows}

The model lists the errors of each operation, and a `fails` row of Blood can name several types. A
row for each operation, `fails { aws.Error, aws.dynamodb.ConditionalCheckFailedException }`, was
not written, because of three things Blood 0.0.28 does:

- **`try` wraps one failure.** `let r = try call(...)` gives a `Result<T, E>` for a call that names
  one failure, and is refused for a call whose row names two. Such a call is caught with
  `try { } catch { }`, or its failures are dropped into an `Option`. Calling code that says
  `try Service.operation(...)`, as the examples of this site do, would no longer compile.
- **A function cannot fail with a type it is given as a parameter.** `fn call<E>(...) fails { aws.Error, E }`
  is refused, `E is a type parameter, not an error type`, unless `E` is the failure of a function
  passed to `call`. The calls of the runtime are generic in the input and the output of an
  operation, and could not be generic in its errors.
- **`?` converts nothing.** A function that `fails { aws.Error }` cannot pass on a failure of
  another type with `?`: every row between the call and the `catch` has to name every type.

So the errors are told after the fact, from the one `aws.Error`, and no calling code breaks.

### What is left {#errors-left}

- **Nothing says which errors one operation has**, but the doc comment of the operation.
  `Modeled` has the errors of the whole service, and a `match` on it has an arm for `_`.
- **A member that travels in a header is read in restJson1 only.** There an error is read as an
  output is: `Retry-After` behind Lambda's `TooManyRequestsException`. In the awsJson protocols and
  rpcv2Cbor the members are read from the body alone, and the 28 error members that today's models
  bind to a header in 19 services of those protocols stay unset: 27 of them are the
  `Retry-After` header, and one is a `Location`. `e.headers` still has the header.
- **A body is read whole or not at all.** One member that is not what the model says leaves every
  member of the body unset. In restJson1 the members that travel in headers are still read.
- **An error keeps at most 1 MiB of its body.** A longer body is not kept at
  all, since the start of one would not decode: `e.body` is empty, the code and the message are
  those of the answer, and `error.of` gives the members of the headers and no other.
- **A message that was parsed is kept whole.** From 1.7.1 the message of an error whose body
  is not XML, in the XML protocols, is its first 4096 bytes. The message a service wrote in a
  body that was parsed, in any protocol, has no bound of its own: it is as long as the service
  made it. Known, and not fixed in 1.7.1.
- **`Unknown` holds nothing.** An error the model does not name is `Unknown`, and so is every
  failure that is no answer of the service. The `aws.Error` has the code, the message and the
  response.
- **An error whose structure the protocol cannot carry has no variant**, and keeps its constant.
  So has the second of two errors that a service calls by the same code. Today's models have
  neither: each of the {{ $n($t.errors) }} constants has its variant.

## What still blocks {#blocking}

A call returns when AWS has answered: there is no future to hold. Calls made at once are spelled out
with `std.tasks.for_n_bounded`, as <SourceLink path="examples/sqs.blood" /> does, or with `fork`.

The wait for a response keeps no worker of Blood's task pool, and a `with_timeout` around a call ends
it. Three things are still done inside a C call, which keeps its worker until it returns: signing,
resolving credentials, and on Windows the wait for a response itself, which a `with_timeout` ends
there too. A task that waits for a response is a parked thread, of which Blood 0.0.28 allows 254 on a
machine of up to 16 processors, and it holds three descriptors of the process besides its socket. See
[what blocks, and for how long](/guide/pagination-concurrency#what-blocks-and-for-how-long).

The tasks that call through a layer end inside its `provide` block. One that is still running after
it gets a `Config` error, code `RuntimeClosed`, for what it asks then: see
[tasks and their layer](/guide/pagination-concurrency#tasks-and-layers).

## Credentials {#credentials}

Credentials come from the CRT's default chain or from static keys. A profile that
signs in through [IAM Identity Center or `aws login`](/guide/credentials#sso) is read. A role
assumed over such a profile, `role_arn` with a `source_profile` that signs in through IAM Identity
Center, [is not](/guide/credentials#sso-not-supported): the call fails as `NoCredentials`. Whether
credentials come back from IAM Identity Center or from the sign-in service has not been seen.

A question of the chain that its endpoint never answers stays the CRT's to wait for. Until that
endpoint closes the connection, every lookup runs into `credentials_timeout_ms` and fails as
`NoCredentials`, and stopping the layer takes the {{ $n($facts.shim.stop_wait_seconds) }} seconds it
waits for the CRT's threads.

## Retries {#retries}

Three retry layers, which take one `aws.RetryPolicy`. `aws.Call.Retry` is the standard retry
strategy of the official SDKs, with its retry quota, and `aws.Call.Retry.Adaptive` their adaptive
one. `aws.Call.Retry.Simple` is exponential backoff with jitter and nothing shared between calls:
up to 0.7.0 it was the layer called `aws.Call.Retry`.
[Retries](/guide/retries-logging#sdk-strategies) has the numbers. What is
left:

- Little of it has met AWS. The layers run against scripted answers. Against AWS Emulator, in CI,
  `aws.Call.Retry` sends one throttled call of Lambda three times, and one read of S3 whose
  checksum does not match. On AWS, in the part `lambda` of [the proof](/project/aws-proof#ran),
  which passed, a throttled `Invoke` was sent three times. The part `load` passed: on a table
  DynamoDB throttles, `Simple` made three tries with its pauses, the standard strategy four,
  and every call was held to a retry quota of 10 tokens, which ran out on the run of
  29 December 2026.
  Those figures are of 1.7.0, with its pauses and costs. The two parts have passed with the code of
  2.0.0 too, and `load` held the layers to the pauses and costs of 2.0.0. No run has seen a service ask for a pause,
  and what the adaptive layer does against a
  service is a question of that part, which fails nothing.
- A default that follows the AWS SDKs, such as the number of tries or the size of the quota, may
  change in a minor version when the SDKs change it:
  [Compatibility](/project/compatibility#behaviour).
- `Retry-After` is not read. `x-amz-retry-after` is, in milliseconds, and lengthens a pause by five
  seconds at most.
- The numbers of the retry quota, of the backoff and of the adaptive rate limiter are those of the
  AWS SDK for Java v2, read in its source. They have changed there before, and may again.
- Whether an error is retried comes from tables of statuses and codes in the runtime, and from
  the trait `smithy.api#retryable` of the models, which the generator reads: 276 errors in 125
  services, 81 of them as throttling.
  [What a model marks retryable](/guide/retries-logging#model-marks) has the rules. An
  [error after a 200](/guide/retries-logging#late-errors) is retried by the tables alone.
- `max_delay_ms` does not bound how long a try waits for the adaptive rate limiter. That wait has no
  bound of its own while a service throttles.
- The quota and the rate limit are kept for each service under one `provide` of the layer. Nothing
  shares them between two `provide`s, and nothing keeps them apart for two regions or two accounts
  of one service.
- A call that is read as it arrives is retried until its response has begun, an upload and a call
  that goes both ways never, as before.

Code written for 0.7.0 that says `aws.Call.Retry(...)` gets the standard strategy in 1.0.0, and
code that says `aws.Call.Retry.Standard` or `aws.RetryStrategy` no longer compiles:
[Upgrading](/guide/retries-logging#upgrading) has what changes.

## Platform {#platform}

Linux on x86-64 and arm64, and macOS on arm64. On each of them CI runs the tests, and builds a
program outside the workspace that depends on the packages from Git. macOS came with `v0.2.0`:
`v0.1.0` links on Linux only.

Windows on x86-64, inside a clone of this repository only, and experimental: it is
[not among the supported platforms](/project/compatibility#platforms). Blood has published a
toolchain for it since 0.0.21 and calls it experimental. CI builds the CRT there in Git Bash, type-checks the
workspace, runs the tests, builds the examples and sends [one request to the real Amazon
SQS](/project/testing#not-verified). Three things are different there:

- **A program of your own does not link.** A package that is fetched from Git holds no CRT, and finds
  one under `/usr/local` on Linux and macOS. On Windows Blood, as of 0.0.25, resolves
  `/usr/local/include/blood-aws-crt` to the drive, does not count it among the directories a package
  may name, and stops with `include directory C:/usr/local/include/blood-aws-crt resolves outside
  package root`. CI tried it with the CRT installed under the drive's root, and the link was turned
  down; it was not tried again on 0.0.26. So no place the CRT is put makes a program outside a clone link there. A package inside a
  clone of this repository links: the clone has `aws/crt/vendor`.
  `scripts/install-crt.sh --prebuilt --version v2.2.0 --vendor` fills
  that directory from the release's archive, in Git Bash, without CMake or a C build. That is the
  one use of the archive on Windows.
- **The CRT rests on Windows's own TLS and cryptography**, Schannel and BCrypt, in place of s2n-tls
  and AWS-LC. What this site says about s2n, such as [a failed handshake that is reported
  late](/reference/shim#tls-failure), was not looked at there.
- **A request waits for its response inside a C call**, because Blood's poller takes sockets only on
  Windows, and keeps its worker meanwhile: see [what still happens inside C](/guide/pagination-concurrency#in-c).

Three checks do not run on Windows: the shim's own, under sanitizers, the examples against AWS
Emulator, and the program outside the workspace.

The CRT is built from source by a script, into the repository's own directory. That is the
default.

Each release also carries the CRT built, as
[archives](/guide/your-project#crt-archive) for four systems. Where there is none, the CRT is
built from source:

| System | Archive |
|---|---|
| Linux x86-64 and arm64, glibc | Yes. The archive's manifest names the oldest glibc it takes, and the installer refuses an older one. The archives are built on Ubuntu 22.04, which has glibc 2.35. The x86-64 archive of the rehearsal, `v0.7.0-rc.1`, names 2.33 |
| Linux with musl or another libc | No |
| macOS arm64 | Yes, for macOS 15 or newer |
| macOS x86-64 | No. Blood has no toolchain for it |
| Windows x86-64 | Yes, for `--vendor` in a clone only |
| Any other processor or system | No |

## Proxies {#proxies}

A proxy for `http` endpoints is asked for the whole URL of a request, and the CRT writes that URL by
reading the path and the query once more, as if they were a URL themselves. Two shapes do not survive
that. The shim refuses both with a `Config` error, code `InvalidRequest`, and sends nothing:

- A path or query whose first colon is followed by a slash, such as
  `/redirect?next=http://other.example/page`. Left to itself the CRT would ask the proxy for `/page`
  on the same host, and hand back the answer to that. Written as `%3A`, the colon passes. Every
  generated client encodes a colon in a path and in a query, so this is about a request that a
  program builds itself and gives to `aws.Transport`.
- A host that is an address of IP version 6, as in `http://[fd00::1]:8080/`.

Through a proxy for `https` endpoints, such an address does not work either, and nothing refuses it:
the CRT asks the proxy for a tunnel to the address without its brackets, `CONNECT fd00::1:8443`.

A host that `NO_PROXY` lists is reached directly, and none of this applies to it.

## One response for each request {#http}

Every connection but those of the calls that [ask for HTTP/2](/guide/streams#http2) speaks
HTTP/1.1, where nothing but its place in the stream says which request a response answers. A peer that answers one request twice, as a proxy that is broken can, is found out
in most cases and not in all:

- The second response comes while the first exchange is not over, which is likely behind a request
  with a large body. The call fails as `ConnectionError` and the connection is closed: see
  [The C shim](/reference/shim#two-responses) for what is seen and what is not.
- It comes while the connection waits in the pool. The CRT closes the connection.
- It comes after the next request has gone out on that connection. It is then read as the answer to
  that request, and nothing tells the two apart.

A connection is used again only if its response ended after the CRT had noted the request as written.
Otherwise nobody knows what the CRT has read behind the response: the next request on that connection
may never get its answer, and aws-c-http as it is released can end the process when such a connection
goes down. [The C shim](/reference/shim#answered-early) has why. Over a network that costs next to
nothing. Against a server on the same machine that answers at once, with several callers at once,
about half of the requests open a connection of their own.

A peer has one more way to that end, which the shim cannot close: a status line behind its response
while the request is still being written, and the end of the connection in the very moment the CRT
notes the request as written. The check that is missing is in aws-c-http, and `scripts/build-crt.sh`
builds it with that check: one line, kept as a patch. A CRT that is built another way does not have
it.

## TLS {#tls}

TLS 1.2 is the oldest version spoken with an endpoint. The connection to an `https://` proxy takes the
CRT's defaults instead, which go down to TLS 1.0. A handshake that fails is reported 10 to 30 seconds
late, which is s2n's doing and deliberate: see [The C shim](/reference/shim#tls-failure). An
`https://` proxy is verified against the system's trust store, whatever `ca_file` says, and the layer
does not start while `AWS_PROXY_NO_VERIFY_PEER` is set: see [Proxies](/guide/configuration#proxies).

## Distribution {#distribution}

Blood has no registry: a library is a Git repository, fetched as source, and a release is a tag of
it. Blood {{ $facts.blood_version }} fetches this one from GitHub, and on every push a program
outside the workspace does so, and is checked, built and run. Two things were missing for long: of the
generated clients only the checked-in ones could be named, and the CRT had to be built and installed on
the machine first. [In a project of your own](/guide/your-project#missing) has the details.

The first of the two is answered:
[one command](/guide/your-project#any-service) generates the client of any service into a project of
your own, as a namespace of its package. The clients are not published generated, and that is
decided: see the [roadmap](/project/roadmap#distribution). What the command leaves open is
[listed with it](/guide/your-project#any-service-limits): the script builds the generator on each
run (from 1.1.0 [`baws add`](/reference/baws#add) carries one), fetching the generator from GitHub is not proven, and the command has not
been run on Windows.

The second is answered in part. Each release carries the CRT
as archives for Linux x86-64 and arm64, macOS arm64 and Windows x86-64, with their `SHA256SUMS` and a
GitHub attestation of where each was built. `scripts/install-crt.sh --prebuilt`
[checks one and installs it](/guide/your-project#crt-archive), and so does
[`baws crt install`](/reference/baws#crt). What stays open:

- **No archive** for a Linux with musl, for a glibc older than the archive's manifest names,
  or for another processor. There the CRT is built from source. macOS on x86-64 has no archive
  and no use for one: Blood has no toolchain for that system.
- **Windows outside a clone.** The archive of Windows goes into a clone with `--vendor` and nowhere
  else. A program that depends on `aws.crt` from Git does not link there: see [Platform](#platform).
- **The archive is not part of the package.** `blood pkg add` does not fetch it. It is a second step,
  and it has to be run again with the new tag when the project moves to another release.
- **Without `gh`, only the SHA-256 is checked.** The sum says the file is the release's, not who
  built it. The installer then says `BUILD PROVENANCE: NOT CHECKED` in its last line.
- **Proven on a pre-release, on Linux x86-64.** CI builds, packs, installs and links the archives
  on every push, under the version `v0.0.0`. The whole way was rehearsed on the pre-release
  `v0.7.0-rc.1`: the release workflow built and attested the four archives and attached them with
  `SHA256SUMS`, `scripts/install-crt.sh --prebuilt --version v0.7.0-rc.1` installed one on Linux
  x86-64 and a program outside the checkout linked against it, and `gh attestation verify` passed
  for the archives of Linux, macOS and Windows and refused a wrong tag. No install from the archive
  of a release has been run on macOS or on Windows outside CI.
- **Only the Linux archives were checked to be reproducible.** Two builds gave the same bytes. For
  macOS the same is meant and was not checked. The archive of Windows is not reproducible.

## `baws` {#baws}

[`baws`](/reference/baws), the command-line tool, is new in 1.1.0:

- **What it prints is outside the promise.** Its commands, its options and its exit statuses are
  [covered from 1.3.0](/project/compatibility#baws); its text is for people and can change in a
  minor release, and so can the bootstraps and the Homebrew formula. Of the two scripts it stands in
  for, `install-crt.sh` stays through 2.x, and `add-client.sh` was
  [removed in 1.7.0](/project/compatibility#deprecation).
- **The program for Windows is built with a toolchain Blood calls experimental.** From 1.3.0 a
  release is not published without `baws.exe`; what it does there is tested in CI and
  [has not been run on Windows by hand](/reference/baws#windows). `baws.exe` needs the Visual C++
  runtime (`VCRUNTIME140.dll`).
- **There is no `baws` for a Mac with an Intel processor**: Blood has no toolchain for that
  system.
- **A project on another release builds that generator from source.** `baws` carries the
  generator of its own release. For a project that depends on an earlier release, or on another
  major version, it builds the generator of that one, which needs Blood:
  [Which generator writes the client](/reference/baws#version-rule).
- **`baws add otel` reads what Blood prints.** It learns which grants a project needs from the
  lines of `blood pkg add http --dry-run` and `blood pkg add otel.http --dry-run`, which are text for people. A Blood that words them
  another way is not misread: `baws` then finds no grant it knows, stops, shows Blood's words,
  and changes nothing, and the grants are written by hand as in 1.4.0. It was run with Blood
  0.0.25, on Linux; on macOS and Windows its tests ran, and the command against a real Blood
  did not.
- **What `baws lambda package --dynamic` reads of a program is bounded in part.** From 1.7.1
  the versions a program needs of its libraries are read up to a bound (65,536 entries, 256
  versions of glibc), and a program beyond it is packaged with a line that says it was not
  checked. The pass over the dynamic symbols (`.dynsym`) has no bound on the names it reads.
  Known, and not fixed in 1.7.1.
- **The toolchain that builds it is pinned, not attested.** A release attests where each `baws`
  was built. The Blood that built it is held against the SHA-256 of its archives, which the
  commit of the tag names, and Blood's releases carry no attestation to ask:
  [Getting it](/reference/baws#install).

## Very large services {#large}

Not a limit for a caller, but worth knowing: Blood bounds the work of one derive, so for the largest
services ({{ $list($facts.coverage.written_out.clients.map((c) => c.title)) }}) the generator writes
the client's implementation out instead of leaving it to the deriver. See
[Generated packages](/reference/generated-packages#written-out).
