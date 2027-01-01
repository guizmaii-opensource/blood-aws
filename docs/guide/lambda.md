---
title: A Lambda function
description: Writing an AWS Lambda function in Blood with aws.lambda_runtime - the handler, the events of API Gateway, SQS, S3 and EventBridge, failures as Lambda reads them, calling AWS from the function, packaging it with baws, testing it without Lambda, an external extension, and what has only been run under AWS's emulator.
---

# A Lambda function

*New in 1.3.0.* `aws.lambda_runtime` is a package, written by hand, with which a Blood program is
an AWS Lambda function: it asks Lambda for one invocation after the other, hands each event to a
handler of yours, and tells Lambda the answer or the failure. [`baws lambda
package`](/reference/baws#lambda) builds the program and writes the archive Lambda takes.
[The reference](/reference/lambda-runtime) lists every declaration.

::: warning Run under AWS's emulator on every push, and on AWS Lambda in part
On AWS Lambda itself, the part `lambda` of the [proof on AWS](/project/aws-proof#ran), which
passed, ran these: a function on x86-64 and on arm64, with a handler that fails, an event that is not
read and a function that cannot start; response streaming, through `InvokeWithResponseStream`
and through a function URL; and an external extension, with one event of the Telemetry API. In
the part `events`, which passed, real events of ten sources were read. A function that calls
AWS started there too, in the part `app`, with events of Amazon S3, Amazon SQS and DynamoDB
Streams, on x86-64 ([Calling AWS from the function](#calling-aws)). Asked once for telemetry
over TCP, as a question of the part `lambda`, AWS Lambda took the subscription and the
extension read two reports. The rest of this page has not run on AWS Lambda: an internal
extension, the Logs API, the bound on a Runtime API that stalls, and the events of every
other source ([Not verified](/project/limits#not-verified)).

The function of this page is started in CI by
`aws-lambda-rie`, the emulator of the Lambda Runtime API that AWS publishes, on x86-64 and, under
QEMU, on arm64 ([`scripts/check-lambda.sh`](/reference/scripts#check-lambda)). The emulator has
no sandbox, freezes nothing between invocations, sends no SIGTERM and has none of the limits of
the service. What this page says Lambda does beyond that is what AWS documents, and is marked as
such. The `aws lambda` commands [below](#deploying) were not run.
:::

## What a function is {#what}

Lambda has no runtime for Blood, and needs none: on its "OS-only" runtime, `provided.al2023`, a
function is a zip archive with one program in it, named `bootstrap`. Lambda starts the program
and sets `AWS_LAMBDA_RUNTIME_API` to an address on the same machine. The program asks that address
for the next invocation, answers it, and asks again: that loop is the function. This is what AWS
documents as a custom runtime, and `aws.lambda_runtime` is that loop.

The package talks to the Runtime API itself, over plain HTTP/1.1, and does not use the AWS Common
Runtime. So a function that calls no service of AWS is a program without a C library, a few
hundred kilobytes, for either processor of Lambda. One that [calls AWS](#calling-aws) links the
CRT as any program of this library does.

## The package {#package}

<div class="language-sh"><pre><code>blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws                --caps Clock,Env,Random
blood pkg add {{ $facts.package_source }}@v{{ $facts.library_version }} --path aws/lambda_runtime --name aws.lambda_runtime --caps Clock,Env,Random,Net,Process,Stdio</code></pre></div>

`.Net` is for the socket to the Runtime API. `.Process` is what Blood counts the signals of a
program under: the package watches for the SIGTERM a function is ended with, and starts no
program. `.Stdio`, *from 2.0.0*, is for the lines the package writes to
[the log](#logs). The manifest of the function this page builds:

<<< @/.vitepress/excerpts/lambda-function-package.blood

## The handler {#handler}

A handler takes the event and what Lambda says of the invocation, and answers. Both the event and
the answer are any type that is read from and written as JSON; here they are the request and the
response of an HTTP API of API Gateway, which [the package has as structures](#events):

<<< @/../examples/lambda_function/function.blood#handler{blood}

The function around it:

<<< @/../examples/lambda_function/function.blood#serve{blood}

`run` serves until the function is to end. For each invocation:

- the event is read as the handler's first type, once and [as it stands](#null). An event that is
  not that is reported to Lambda as the failure of the invocation, with the type `InvalidEvent`,
  and the handler is not asked;
- a handler that fails is reported the same way, with the code of its `aws.Error` as the type and
  `describe()` as the message, and the function goes on to the next invocation;
- a handler that answers has its answer sent as JSON.

An answer Lambda refuses, or a report of a failure it refuses, does not end the function either.
Lambda gives 413 for an answer that is too large. `run` writes one line to the standard error,
which is the log of the function, and asks for the next invocation. The line has the invocation,
the status and what Lambda said:

```text
aws.lambda_runtime: the invocation 8476a536-e9f4-11e8-9739-2dfe598c3fcd: Lambda did not take the answer of 7340032 bytes (HTTP 413): MESSAGE
```

Nothing more is sent for that invocation: no failure is reported in place of the answer. The line for
a report has the failure Lambda was not told, and the line for a 410 says that the invocation timed
out or the answer was stale. AWS's runtime for Rust does the same. Up to 1.8.1 a refused answer was reported as a
failure, `Function.ResponseSizeTooLarge` or `ResponseRefused`, and a refused report ended the function.

`run` itself fails only when the Runtime API does: the connection breaks, the answer is no HTTP,
`next` gives no invocation, or Lambda answers with the status 500, for which
[AWS documents](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-api.html) "Non-recoverable
state. Runtime should exit promptly". The program then ends with a status that is not 0, and
Lambda starts another. The runtime for Rust goes on after a 500; the documentation decides here.

What is provided around `run` is made once, when the function starts, and lives for as long as
Lambda keeps the function: a client stack, a connection pool, what was read from the environment.
What the handler does is done for each invocation.

### What Lambda says of an invocation {#context}

`aws.lambda_runtime.Context`:

<!--@include: @/.vitepress/excerpts/lambda-context.md-->

What Lambda did not send is `.None`. The id and the deadline are the two it always sends: an
invocation without one of them, or with a deadline that is no number, fails `next` by the name of the
header, and with it the loop. An invocation with an empty body has no event: it fails as `InvalidEvent`,
the handler is not asked, and the function goes on.

`ctx.remaining()` is the time left before `deadline`, read from the clock.
`aws.lambda_runtime.Function.from_env()` reads what Lambda says of the function itself, which is
the same for every invocation. A variable that is not set is `.None`, and a memory size that is no
number fails as `InvalidInput`:

<!--@include: @/.vitepress/excerpts/lambda-function.md-->

### A function that cannot start {#init}

`start` runs what a function sets up and then its `run`. When that fails before the first
invocation was asked for, Lambda is told that the function could not start, with the type and
the message of the failure, and the program ends. The function above reads a variable:

<<< @/../examples/lambda_function/function.blood#settings{blood}

Under the emulator, the caller of a function that is started without `GREETING` reads
`{"errorMessage":"config error NoGreeting: the variable GREETING is not set","errorType":"NoGreeting"}`.
Without `start` the program would end the same way, and Lambda would know only that it ended. When
Lambda could not be told, the failure `start` passes on says so after its own message.

Lambda takes such a report only before the function asked for its first invocation.
`RuntimeApi.init_failed` after that sends nothing and fails as `InitOver`.

### Ending {#ending}

`RuntimeApi.Graceful` is `RuntimeApi.Live` that also watches for SIGTERM. That Lambda sends it to a
function that has an extension, before it takes the function down, is what
[a sample of AWS's](https://github.com/aws-samples/graceful-shutdown-with-aws-lambda) describes; AWS's
documentation of the execution environment does not say it. `next`
then answers that there is no further invocation, in the middle of its wait too, `run` returns,
and what was provided around it is closed in order. A SIGTERM during an invocation is seen when
the next one is asked for: the invocation at hand is answered first, and so is one that Lambda hands
over together with the signal. With `Live` a SIGTERM ends the program on the spot, as it ends any
program. Where the system gives no watcher for the signal, `Graceful` fails as `NoSignalWatcher`
when it is provided, and does not turn into `Live`.

Like `Live`, it keeps one connection to the Runtime API and opens another after an answer
that says `Connection: close` (*from 1.7.1* also after one of HTTP/1.0 that does not say
`Connection: keep-alive`). Since 1.7.0 that holds for the answer that hands an invocation
over as well: on 1.6.0 the answer of such an invocation went to the connection that was closed,
and the function ended.

The function of this page provides `RuntimeApi.Graceful.With`, new in 1.4.0: `Graceful` that
also gives up a Runtime API that takes or says nothing for 30 seconds, which `Graceful` waits
for without a bound. [Streaming the answer](#streaming) says what that bounds.

A test plays the signal. The emulator sends none, so [the check under the
emulator](#emulator) sends one to the function while it waits for an event, and the function has
to end with the status 0.

### Work after the answer {#after}

*New in 1.7.0.* Some work is not for the caller to wait for: sending what the invocation
counted or traced, closing what it opened. AWS documents that ["after receiving the function
response from the runtime, Lambda returns the response to the client, even if extensions are
still running"](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-extensions-api.html), and
that the invocation is over, and the environment may be frozen, only when "the runtime and all
extensions signal that they are done by sending a Next API request". So a function that wants
time after its answer registers as an extension of itself, an *internal extension*, and Lambda
waits for it.

`run_then` is `run` with a second closure, which is called once Lambda has the answer of an
invocation, or its failure, and before the next is asked for. `RuntimeApi.WithExtension` is the
layer that makes the function an internal extension, around the `RuntimeApi` of the function:

<<< @/../examples/lambda_function/function.blood#after{blood}

```blood
let at = aws.lambda_runtime.endpoint()?
provide { aws.lambda_runtime.RuntimeApi.Graceful.With(at, aws.lambda_runtime.LiveOptions {}), aws.lambda_runtime.RuntimeApi.WithExtension(at, "greeter-after") } {
    serve_then()?
}
```

- **The function has one task, and needs no second.** AWS describes an internal extension as
  a thread of its own in the process of the runtime. This one has nothing to do between two
  events but to say it is done, so the layer writes the extension's request for its next event
  without waiting for the answer, and then asks for the next invocation: that is when the
  function says, for both, that it is done. The answer to the first, the `INVOKE` event, is
  read after the invocation it came with.
- **It registers for `INVOKE` alone.** AWS documents that internal extensions "are not
  permitted to register for the Shutdown event". The name is any that is not the file name of a
  program in `/opt/extensions`.
- **The time after the answer is the invocation's.** AWS documents that "the function's timeout
  setting limits the duration of the entire Invoke phase", and it is billed. `Context.remaining`
  says how much is left.
- **What comes after may fail, and then the loop ends**, with that failure: the invocation was
  answered, so there is nothing to report it as.
- **A loop of your own ends at the first `next` that fails.** With the layer, `next` writes the
  extension's request for its next event and then asks for the next invocation. Where that
  second step fails, the first is still out, and Lambda answers it only with an invocation. A
  `next` called again first waits for that answer, with no bound in time, before it asks for
  anything: the function waits for the event of an invocation it is not asking for, which can
  be for ever.
  `run_then` and `run_raw_then` return the failure and ask no more. A loop written by hand over
  `RuntimeApi.next` must do the same, and let the process end.
- **Without the layer, `run_then` still runs what comes after**, when Lambda lets the program
  run: at once under the emulator, and on Lambda perhaps only when the next invocation thaws
  the environment.

::: warning Run under AWS's emulator, never on AWS Lambda
No part of the [proof on AWS](/project/aws-proof#ran) runs an internal extension.
[`scripts/check-lambda.sh`](/reference/scripts#check-lambda) starts the function of this page
with `GREETING_MODE=after`. The emulator says it registered `greeter-after` as an internal
extension for `INVOKE`, answers two events, and ends each invocation only after the line the
function writes after its answer. The emulator freezes nothing, so that Lambda holds the freeze
for an internal extension is what AWS documents, and no run has shown it.
:::

### Logs {#logs}

A function writes its log to standard output and standard error: AWS documents that Lambda sends
both to Amazon CloudWatch Logs. Under the emulator they are in the emulator's own output.

*From 2.0.0* the package writes there too, to the standard error, one line each that begins with
`aws.lambda_runtime:`. It says what it went on after, and nothing in the ordinary course of a function:

- an answer, a stream or the report of a failure that [Lambda refused](#handler);
- an answer of 204 to `next`, which brings no event: it asks again;
- an invocation id (`Lambda-Runtime-Invocation-Id`) that is no text: the answer goes back without it.

A line end inside such a line is written as `\n` or `\r`, so that each is one event of the log. A
test that serves a function therefore provides `std.sys.Stdio`, as `std.sys.Stdio.Capture` does.

## Events {#events}

AWS publishes no model of the events its services hand a function, so these are written by hand,
in `aws.lambda_runtime.events`, after the events AWS documents:

| Source | The event | The answer |
|---|---|---|
| An HTTP API of Amazon API Gateway (payload format 2.0), a Lambda function URL | `ApiGatewayV2HttpRequest` | `ApiGatewayV2HttpResponse` |
| Amazon SQS | `SqsEvent` | `SqsBatchResponse`, where the event source mapping reports failures by item; otherwise anything |
| A notification of Amazon S3 | `S3Event` | Not read |
| Amazon EventBridge, a rule or a schedule | `EventBridgeEvent` | Not read |
| A REST API of Amazon API Gateway, or an HTTP API with payload format 1.0. *New in 1.4.0* | `ApiGatewayProxyRequest` | `ApiGatewayProxyResponse` |
| An Application Load Balancer. *New in 1.4.0* | `AlbTargetGroupRequest` | `AlbTargetGroupResponse` |
| Amazon SNS. *New in 1.4.0* | `SnsEvent` | Not read |
| Amazon DynamoDB Streams. *New in 1.4.0* | `DynamoDbEvent` | `DynamoDbBatchResponse`, where the event source mapping reports failures by item; otherwise anything |
| Amazon Kinesis Data Streams. *New in 1.4.0* | `KinesisEvent` | `KinesisBatchResponse`, the same way |
| Either stream with a tumbling window. *New in 2.1.0* | `KinesisTimeWindowEvent`, `DynamoDbTimeWindowEvent` | `TimeWindowEventResponse`: [Tumbling windows](#windows) |
| A job of Amazon S3 Batch Operations, schema versions 1.0 and 2.0. *New in 1.4.0* | `S3BatchJobEvent` | `S3BatchJobResponse` |
| A trigger of an Amazon Cognito user pool. *New in 1.5.0* | `CognitoPreSignupEvent`, `CognitoPostConfirmationEvent`, `CognitoPreAuthenticationEvent`, `CognitoPostAuthenticationEvent`, `CognitoPreTokenGenerationEvent`, `CognitoPreTokenGenerationV2Event`, `CognitoCustomMessageEvent` | The event itself, with its `response` set |
| A subscription filter of Amazon CloudWatch Logs. *New in 1.5.0* | `CloudWatchLogsEvent`; `awslogs.decode()` unpacks its log events | Not read |
| Apache Kafka: Amazon MSK and a self-managed cluster. *New in 1.5.0* | `KafkaEvent` | Anything |
| An e-mail Amazon SES received. *New in 1.5.0* | `SesEvent` | `SesDisposition` for a rule that invokes with `RequestResponse`; otherwise not read |
| A custom resource of AWS CloudFormation. *New in 1.5.0* | `CloudFormationCustomResourceRequest` | Not read: the function sends a `CloudFormationCustomResourceResponse` [itself](#more-events) |
| A transformation of Amazon Data Firehose. *New in 1.5.0* | `FirehoseEvent` | `FirehoseResponse`; for a stream whose source is Amazon MSK `FirehoseMskResponse`, *new in 2.0.0*, whose event has no structure here (`std.json.Value`) |
| A rotation of AWS Secrets Manager. *New in 1.5.0* | `SecretsManagerRotationEvent` | Not read |
| The other triggers of an Amazon Cognito user pool. *New in 1.6.0* | `CognitoDefineAuthChallengeEvent`, `CognitoCreateAuthChallengeEvent`, `CognitoVerifyAuthChallengeEvent`, `CognitoMigrateUserEvent`, `CognitoCustomSenderEvent`, `CognitoInboundFederationEvent` | The event itself, with its `response` set; not read for a custom sender |
| Amazon MQ. *New in 1.6.0* | `ActiveMqEvent`, `RabbitMqEvent` | Not read |
| A change stream of Amazon DocumentDB. *New in 1.6.0* | `DocumentDbEvent` | Not read |
| AWS IoT Core: a custom authorizer, a pre-provisioning hook. *New in 1.6.0* | `IotCustomAuthorizerRequest`, `IotPreProvisioningHookRequest` | `IotCustomAuthorizerResponse`, `IotPreProvisioningHookResponse` |

A member AWS sends that a structure does not have is skipped, so an event that gained a member is
still read. A member AWS may leave out is an `Option`, and any other has to be there:
[What an event leaves out](#null). The time of an S3 record and of an
EventBridge event is a `std.time.Timestamp`. The `detail` of an EventBridge event and the
`authorizer` of an HTTP request are `std.json.Value`: their shape is the sender's.
[The reference](/reference/lambda-runtime#events) has every field.

The attributes of an item in a DynamoDB record are `std.json.Value` too, in the JSON of DynamoDB
(`{"S":"text"}`): the package does not depend on the client of DynamoDB.

**An answer names what its service requires.** *From 2.0.0* no answer has a default for a member the
service requires, and a word the service reads is an enum: `FirehoseResult`, `S3BatchResultCode`,
`SesDispositionValue`, `FirehoseOtfOperation` and `CloudFormationCustomResourceOutcome`. So an answer
without a `status_code`, or with a result Firehose does not know, does not compile:

```blood
let kept = aws.lambda_runtime.events.FirehoseResponseRecord {
    record_id: record.record_id.clone(),
    result: .Ok,
    data: record.data.clone(),
}
```

For any other source, and for an event of your own, the event type is a structure of yours with
`@derive(std.Json)`, or `std.json.Value`.

### The events of 1.5.0 {#more-events}

*New in 1.5.0.* What is worth knowing of each before its fields:

- **A trigger of a Cognito user pool is answered with its own event.** The handler takes the
  event, sets what it decides in `response`, and returns the event: `run<CognitoPreSignupEvent,
  CognitoPreSignupEvent>`. A trigger whose answer has no member (post confirmation, pre and post
  authentication) is written with `"response":{}`. In an answer of the pre token generation
  trigger, what is nothing is left out, and Cognito keeps what the user has. Versions 2 and 3 of
  that trigger are one structure, `CognitoPreTokenGenerationV2Event`. The other triggers (the
  three of a custom challenge, migrate user, the custom senders, inbound federation) have
  structures since 1.6.0: [below](#events-1-6-0).
- **CloudWatch Logs packs its log events**: `awslogs.data` is base64 of the gzip of their JSON.
  `e.awslogs.decode()` unpacks them into a `CloudWatchLogsData`, and fails with the code
  `InvalidEvent` for a `data` that is none of that or unpacks to more than 64 MiB
  (`decode_within` sets another bound).
- **A record of Kafka holds bytes.** `key` and `value` are read from the base64 Lambda sends,
  and are nothing for a record without one. The headers keep their order, and
  `record.header("name")` gives the first of a name. The same `KafkaEvent` serves Amazon MSK and
  a self-managed cluster, which sends no `eventSourceArn`.
- **A custom resource of CloudFormation is not answered through Lambda.** CloudFormation waits
  for a `CloudFormationCustomResourceResponse`, as JSON, in an HTTP PUT to the presigned URL of
  Amazon S3 in `response_url`. `request.answer(.Success {}, physical_id)?` makes that answer, and
  `request.answer(.Failed("why"), physical_id)?` the one of a failure, which CloudFormation requires a
  reason for. Both carry the three ids of the request, and fail as `InvalidInput` for an empty
  physical id. Sending it is for an HTTP client of the function: this
  package talks to the Runtime API and to nothing else. A resource that is never answered holds
  its stack for an hour.
- **A notification of SNS that came through a queue of SQS** is the body of the SQS message:
  `message.sns_message()` reads it, for a subscription without raw message delivery. A body that is
  not an object with the `Type` `Notification` fails as `InvalidEvent`: a `SubscriptionConfirmation`
  is no notification, and neither is a message a program sent to the queue itself.
- **A Lambda function URL** sends the event of an HTTP API: `ApiGatewayV2HttpRequest`, without a
  route key or a stage. What it says of a caller who signed with IAM is in
  `request_context.authorizer`, under `iam`.
- **A schedule** sends an `EventBridgeEvent`, from a rule of EventBridge (`source` is
  `aws.events`) and from EventBridge Scheduler with its default input (`aws.scheduler`). The
  `detail` of the first is `{}`; Scheduler sends the text `"{}"`.

These were held against the samples of aws-lambda-go, of aws-lambda-rust-runtime and of `sam
local generate-event`, which are the tests of the package. In the part `events` of the
[proof on AWS](/project/aws-proof#ran), which passed, three of these sources sent a real event
that a function written with it read: a subscription of CloudWatch Logs, a function URL and
EventBridge Scheduler. No service of AWS has sent one of the others.

### The events of 1.6.0 {#events-1-6-0}

*New in 1.6.0.* What is worth knowing of each before its fields:

- **Every trigger of a Cognito user pool has a structure now.** The three of a custom
  authentication flow (`CognitoDefineAuthChallengeEvent`, `CognitoCreateAuthChallengeEvent`,
  `CognitoVerifyAuthChallengeEvent`), migrate user and inbound federation are answered with
  their own event, as the triggers of 1.5.0 are. In an answer, what is nothing is left out. The
  custom e-mail sender and the custom SMS sender send the same event, `CognitoCustomSenderEvent`:
  `trigger_source` says which, and `request.code` is the code for the user, encrypted with the
  KMS key of the user pool. Decrypting it takes the AWS Encryption SDK, which this library does
  not have.
- **A message of Amazon MQ holds bytes.** `data` is read from the base64 Lambda sends, for
  ActiveMQ (`ActiveMqEvent`) and for RabbitMQ (`RabbitMqEvent`). The messages of RabbitMQ come
  by queue and virtual host: `messages_by_queue` has them under `pizzaQueue::/`. A header of
  RabbitMQ that is a text comes as the list of its bytes, and `properties.header_text("name")`
  reads it, or fails for a header that is neither a text nor bytes in UTF-8. A function that fails has the whole batch handed over again: [AWS
  documents](https://docs.aws.amazon.com/lambda/latest/dg/with-mq.html) no answer that names single messages.
- **A change of Amazon DocumentDB keeps its documents as they came.** `full_document`,
  `document_key` and the resume token `id` are `std.json.Value`, in MongoDB's Extended JSON
  (`{"$oid":"63eeb6e7d418cd98afb1c1d7"}`). `change.changed_at()` reads the seconds of
  `cluster_time`, and fails where that is not a time. *From 2.2.0* an `update` without its
  `update_description` fails as `InvalidEvent`. [AWS's page](https://docs.aws.amazon.com/lambda/latest/dg/with-documentdb.html) shows an insert; the
  other kinds of change are read after the declarations and the samples of
  aws-lambda-rust-runtime.
- **AWS IoT has two events with a shape**: the request of a
  [custom authorizer](https://docs.aws.amazon.com/iot/latest/developerguide/custom-auth-lambda.html)
  (`IotCustomAuthorizerRequest`, answered with an `IotCustomAuthorizerResponse`) and of a
  [pre-provisioning hook](https://docs.aws.amazon.com/iot/latest/developerguide/pre-provisioning-hook.html)
  (`IotPreProvisioningHookRequest`, `IotPreProvisioningHookResponse`). The password of an MQTT
  connection is bytes, read from base64. **A rule with a Lambda action has none**: its event is
  the message as the SQL statement of the rule selects it, so it is a structure of yours, or
  `std.json.Value`.

These were held against the samples of AWS's pages, of aws-lambda-go, of
aws-lambda-rust-runtime and of Powertools for AWS Lambda, which are the tests of the package. No
service of AWS has sent one to a function written with it.

### What 2.1.0 adds to an event {#events-2-1-0}

*New in 2.1.0.* Each of these is an `Option`, `.None` for an event without it:

- **The certificate of a client.** For an API of Amazon API Gateway with mutual TLS, an HTTP API with
  payload format 2.0 has it in `request_context.authentication`, under `client_cert`, and a REST API, or
  an HTTP API with payload format 1.0, in `request_context.identity.client_cert`. It is an
  `ApiGatewayClientCert` in both. The serial number and the two dates are the texts API Gateway writes.
- **The name of a replay.** `EventBridgeEvent.replay_name` is there for an event that
  [a replay](https://docs.aws.amazon.com/eventbridge/latest/userguide/eb-archive.html) sent again out of
  an archive, so that a function can tell it from the first delivery.
- **What S3 adds for some operations.** `S3Record` has `glacier_event_data` for
  `ObjectRestore:Completed`, with the time the restored copy goes, `intelligent_tiering_event_data` for
  `IntelligentTiering`, `lifecycle_event_data` for `LifecycleTransition`, and `replication_event_data`
  for `Replication:*`, with the reason of a replication that failed. `object_retention_event_data` is
  for `ObjectRetention:Put`, with the date the object is retained until, and `multipart_upload_event_data`
  for `MultipartUpload:*` and `ObjectCreated:CompleteMultipartUpload`. `object_annotation`, for
  `ObjectAnnotation:*`, is the JSON S3 wrote: AWS describes it as an array and shows no example.
- **Two members of S3's bucket and object.** `S3Bucket.aws_generated_tags` has the tags AWS services put
  on the bucket, and `S3Object.has_object_annotation` says of a copy whether it has annotations.

These were held against the examples of AWS's pages and the samples of Powertools for AWS Lambda, which
are the tests of the package. No service of AWS has sent one to a function written with it.

### What 2.2.0 adds to an event {#events-2-2-0}

*New in 2.2.0.* **The payload format of an HTTP API.** `ApiGatewayProxyRequest.version` is an `Option`. It is
`.Some("1.0")` for an HTTP API with payload format 1.0, and `.None` for a REST API, which does not send
the member.

### Tumbling windows {#windows}

*New in 2.1.0.* An event source mapping of
[Kinesis](https://docs.aws.amazon.com/lambda/latest/dg/services-kinesis-windows.html) or of
[DynamoDB Streams](https://docs.aws.amazon.com/lambda/latest/dg/services-ddb-windows.html) with a
tumbling window hands the function a state beside the records: what the function answered for the batch
before, in the same window. Such a function takes a `KinesisTimeWindowEvent` or a
`DynamoDbTimeWindowEvent`, and answers with a `TimeWindowEventResponse`:

<<< @/../examples/guide.blood#lambda-window{blood}

- **An answer without a state is a failed invocation** for Lambda, so `state` is required, and an answer
  that forgets it does not compile. It is a JSON object with values of any type, at most 1 MB for a
  shard.
- **The last invocation of a window** has `is_final_invoke_for_window`. Lambda drops the state after it.
  `is_window_terminated_early` says that Lambda ended the window before its time.
- **`batch_item_failures`** names the records to hand over again, where the mapping reports failures by
  item, and is left out of the answer where it is `.None`.
- **`KinesisEvent` and `DynamoDbEvent` are for a mapping without a window.** They read a batch of a
  window too, and say nothing of it.

No event source mapping with a window has invoked a function written with this package: the events are
read from the examples of AWS's pages.

### What an event leaves out {#null}

An event is read as it was sent, and nothing is put where it says nothing. For the structures of
this package:

- **a member that AWS may leave out is an `Option`**, and is `.None` when the event leaves it out or
  says `null`: a REST API sends `"queryStringParameters": null`, and Amazon SNS `"Subject": null`;
- **any other member has to be there.** An event that leaves it out, says `null` or has another type
  there fails its invocation as `InvalidEvent`, and the message names the structure and the member:
  `KinesisRecord.data, which is missing`. That holds for an `Option` of another type too.
  *From 2.2.0* one `Option` is required in one case: the `updateDescription` of a DocumentDB change whose
  `operationType` is `update`;
- **a value is read as the type it has.** No number is made of a text and no text of a number, and
  no blanks are cut off. A whole number is written in digits: `1.0` and `1.58E12` are refused where
  the structure has an integer, and an `f64` takes any number;
- **a member the structure does not have is skipped**, and one that stands twice is refused.

AWS publishes no declaration of its events, so which member is an `Option` was held against
Powertools for AWS Lambda, in TypeScript and in Python, and then against aws-lambda-rust-runtime.
A member is required where both Powertools require it, or where they differ and Rust requires it;
one that any of their samples leaves out or has as `null` is an `Option`.
[The reference](/reference/lambda-runtime#events) has each structure.

A structure of yours is read by `std.json.decode`, once: a member your event may leave out, or say
`null` for, is an `Option` in it. Up to 1.8.1 a missing member read as empty, and `run` read an
event again without the `null` members it had stopped at, and with `1.0` as `1`. Neither is so any
more.

A function behind a Kinesis stream, which names the record Lambda is to hand the batch over
again from:

<<< @/../examples/guide.blood#lambda-kinesis{blood}

A function behind a queue, with a client of this library:

<<< @/../examples/guide.blood#lambda-sqs{blood}

A handler that reads the bytes of the event and answers with bytes, for what is no JSON:

<<< @/../examples/guide.blood#lambda-raw{blood}

## Streaming the answer {#streaming}

*New in 1.4.0.* `run_streaming` is `run` for a handler that writes its answer to a
`ResponseStream` as it makes it, in place of returning it whole. Lambda passes the bytes on as
they come to a caller that asked for a stream: a function URL whose invoke mode is
`RESPONSE_STREAM`, or the operation `InvokeWithResponseStream`. That is set on the function. Any
other caller gets the same bytes when the stream is over.

The function of this page, streaming (`GREETING_MODE=stream`):

<<< @/../examples/lambda_function/function.blood#streaming{blood}

- **For a function URL the handler sets the HTTP head first**, `set_http_head`: the status, which
  *from 2.0.0* has to be named, and the headers and the cookies of the answer, each an `Option` that
  is left out of the head where it is `.None`. It goes out before the first byte, as Lambda reads it.
  Without one, the stream is bytes with a content type (`set_content_type`), which is what a
  caller of `InvokeWithResponseStream` gets.
- **A stream has the one or the other.** The content type of an HTTP answer is the
  `content-type` among the headers of its head, and not what `set_content_type` sets: Lambda
  reads a head only off a stream of its own content type. So whichever of `set_http_head` and
  `set_content_type` is called second fails as `InvalidInput`, and the stream stays as the first
  made it.
- **Nothing is sent before the first byte.** A handler that fails until then has failed its
  invocation, and Lambda is told so as for `run`. A `write` of no bytes sends nothing and does
  not begin the stream.
- **After the first byte the stream is the answer.** A handler that fails then ends a stream
  that was cut: the failure goes out at the end of it, and Lambda, which
  [takes such an answer as one that succeeded](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-custom.html#runtimes-custom-response-streaming),
  hands the failure on with it. A caller of `InvokeWithResponseStream` finds it in the event
  `InvokeComplete`, as `ErrorCode` and `ErrorDetails`. The status of an HTTP answer has gone out
  by then and cannot change.
- **A function URL does not tell its caller of a failure.** On AWS a stream that was cut ended
  there as a whole answer: the status 200, the bytes written before the failure, and the end of
  a body. A handler that failed before its first byte was answered with 200 too, and with the
  failure as JSON for a body (`{"errorMessage":...,"errorType":...}`), where a URL that buffers
  answers 502. So a handler behind a function URL says what went wrong in the answer itself:
  `set_http_head` with a status of its own while nothing is written, and a last line of the body
  after that.
- **A stream Lambda takes no more of ends with its invocation.** Lambda may answer a
  stream before it is over, and stop reading: 413 for one that grew too large. The `write` that
  meets it fails with that answer (`RuntimeApiRefused`, the status 413), and so does every
  `write` after it. As for [an answer of `run`](#handler), a line in the log says so, with how many
  bytes were written, nothing is reported to Lambda, the connection is opened anew, and the function
  goes on to the next invocation.
- **A `write` that fails for another reason ends the loop**: a connection that broke with no
  answer to read, or the status 500. `run_streaming` then ends with that failure, whatever
  the handler made of it: nothing more can be said on that connection.
- **Nothing bounds a `write` in time unless the function asks for it**, as nothing bounds the
  sending of an answer of `run`: under `RuntimeApi.Graceful` and `RuntimeApi.Live` a Runtime API
  that stalls is waited for, as in 1.3.0, and Lambda ends the invocation at its deadline.
- **`RuntimeApi.Graceful.With(endpoint, LiveOptions {})` is `Graceful` with a bound**, *new in
  1.4.0*, and `RuntimeApi.Live.Bounded(endpoint, LiveOptions {})` is `Live` with one, which
  needs `std.sys.Poll` as well. The Runtime API may then take no byte of a `write`, of the end
  of the stream, of an answer of `run` or of the report of a failure for 30 seconds, and may
  send no byte of its answer for 30 seconds. After that the call fails as `RuntimeApiTimeout`,
  the connection is closed and opened anew, and the loop ends as it does for a connection that
  broke. It is the time without a byte, and not the time of the whole: a long stream Lambda
  takes slowly is sent for as long as Lambda takes some of it.
  `LiveOptions { stall_timeout_ms: ... }` sets another time. The function of this page asks
  for the bound. Whether Lambda leaves a stream without a byte for longer than that, for a
  caller of a function URL that reads slowly, no run on AWS Lambda has shown: that is why the
  bound is asked for and not given.
- **So with the bound, a stream Lambda takes no byte of for 30 seconds ends the function**,
  and not only its invocation: `run_streaming` returns `RuntimeApiTimeout`, the program ends
  without Lambda being told more of that invocation, and Lambda starts another. A function
  whose callers may read a stream that slowly sets a longer `stall_timeout_ms`, or provides
  `RuntimeApi.Graceful`, which waits and leaves it to Lambda to end the invocation at its
  deadline.
- **The wait for an invocation is never bounded**, under any of the layers: Lambda answers
  `next` when there is an invocation, and freezes the function until then. Nor is the handler:
  Lambda ends an invocation at its deadline.

[The reference](/reference/lambda-runtime#streaming) has the declarations and what goes over the
wire. It runs under the emulator, which takes a streamed answer and hands it over whole, on
every push, and it ran on AWS Lambda in the part `lambda` of the [proof on AWS](/project/aws-proof#ran), which passed:
through `InvokeWithResponseStream` and through a function URL, as it arrived, and with a
stream that is cut.

## Calling AWS from the function {#calling-aws}

The function above the last needs the SQS client, and with it the CRT:

<<< @/../examples/guide.blood#lambda-aws{blood}

Lambda gives a function its region and the credentials of its role in the environment
(`AWS_REGION`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`), which is where
`aws.Config.from_env()` and [the default credential chain](/guide/credentials) read them. That is
what AWS documents; no function of this library has signed a request with the credentials of a
role.

A program that links the CRT cannot be one without a C library: the CRT calls functions only
glibc has. It is built for the machine `baws` runs on, with [`--dynamic`](#packaging), and that
machine has to be Linux with the processor of the function. The program then asks for the glibc
it was linked against, and the loader of Lambda refuses a program that asks for more than
Lambda has: AWS documents `provided.al2023` as having glibc 2.34. Two things decide whether it
starts there, and `baws` reads both from the program before it writes the archive
(*new in 1.7.0*):

- **The glibc the CRT was built against.** [The CRT archive of a release](/reference/scripts#install-crt-prebuilt)
  is built on Ubuntu 22.04, and a function linked against it asks for nothing later than
  glibc 2.34, also when it is linked on Ubuntu 24.04: that was read from the program with the
  archive of v0.7.0. A CRT built on the machine with `scripts/build-crt.sh` is built against
  that machine's glibc. On Ubuntu 24.04, which has glibc 2.39, the function then asks for
  glibc 2.38, by two names, `__isoc23_strtol` and `__isoc23_sscanf`, which the headers of
  glibc 2.38 and later put in place of `strtol` and `sscanf` in what is compiled with
  `_GNU_SOURCE`, as one file of AWS-LC is. Such a function does not start on Lambda. `baws`
  refuses to package it, with the names: install the archive (`baws crt install`), or build
  the CRT on a system with an older glibc, as the release does.
- **Packed relocations.** The linker of a recent system packs the relocations of a program
  (`DT_RELR`), which a glibc reads from 2.36 on, and the program asks for `GLIBC_ABI_DT_RELR`.
  Amazon Linux 2023 does not have it: started in AWS's image of `provided.al2023`, a function
  linked on Ubuntu 24.04 without more ends with ``version `GLIBC_ABI_DT_RELR' not found``,
  which Lambda reports as `Runtime.ExitError`, `exit status 1`. `baws lambda package --dynamic`
  asks Blood for relocations that are not packed, by the variable `BLOOD_NO_RELR=1`, which
  Blood {{ $facts.blood_version }} reads and does not document, and refuses a program that has
  them all the same. A program built on such a machine with `blood build` alone has them.

`objdump -p bootstrap` lists what a program asks for, under `Version References` and
`Dynamic Section`. Packaged this way on Ubuntu 24.04 against the archive of v0.7.0, the function
above was started in AWS's image `provided:al2023` by the emulator in it, invoked with an SQS
endpoint nothing listens on, and answered that its one message is to be handed over again.
[The proof on AWS](/project/aws-proof) runs functions packaged this way on AWS Lambda itself.

## Packaging {#packaging}

```sh
baws lambda package examples.lambda_function.main                 # function.zip, for x86_64
baws lambda package examples.lambda_function.main --arch arm64    # for arm64 (Graviton)
baws lambda package examples.guide.lambda.main --dynamic          # linked to this machine's glibc, for the CRT
```

`baws` runs `blood build` on the entry point, for Linux and the processor named, and writes the
archive itself: one file, `bootstrap`, with the mode 0755 (with `--extension NAME`, *new in
1.5.0*, [`extensions/NAME`](#extensions) for a layer). The same program gives the same
archive, byte for byte. Nothing is sent anywhere. [`baws lambda package`](/reference/baws#lambda)
has the options and what each build needs on the machine: a musl, and for arm64 on another
processor a musl for aarch64.

### Deploying {#deploying}

The archive is the code of a function with the runtime `provided.al2023` and the architecture it
was built for. With the AWS CLI, as AWS documents it, and not run by this project:

```sh
aws lambda create-function --function-name greeter \
  --runtime provided.al2023 --handler bootstrap --architectures x86_64 \
  --role arn:aws:iam::123456789012:role/greeter-role \
  --environment 'Variables={GREETING=hello}' \
  --zip-file fileb://function.zip
```

The handler is required and not used: there is one program, and it is the function.

## Testing a function {#testing}

`RuntimeApi.Scripted` is a Runtime API in memory. It hands out the events a test gives it, then
says the function is to end, so `run` returns; `Recorded.told()` gives what the function told
Lambda. The function of this page, whole, with an environment and a clock of the test:

<<< @/../examples/lambda_function/function_tests.blood#test{blood}

And the function behind a queue, with [a scripted `aws.Call`](/guide/testing#a-fake-aws-call) in
place of AWS under the real SQS client:

<<< @/../examples/guide_tests.blood#lambda-test{blood}

A streamed answer is told once, as `stream`, with all that was written to it (*new in 1.4.0*):

<<< @/../examples/lambda_function/function_tests.blood#test-streaming{blood}

### Under the emulator {#emulator}

AWS publishes the emulator of the Runtime API as one program, `aws-lambda-rie`. It starts a
`bootstrap` directly, without Docker:

```sh
unzip function.zip -d task
GREETING=hello aws-lambda-rie --runtime-api-address 127.0.0.1:9001 \
  --runtime-interface-emulator-address 127.0.0.1:8080 "$PWD/task/bootstrap" &
curl -d @event.json http://127.0.0.1:8080/2015-03-31/functions/function/invocations
```

`event.json` is an event of an HTTP API, whole: one that leaves out a member its structure requires
is not read.

```json
{
  "version": "2.0",
  "rawPath": "/hello",
  "rawQueryString": "name=Ada",
  "queryStringParameters": { "name": "Ada" },
  "headers": {},
  "requestContext": {
    "accountId": "123456789012",
    "apiId": "api-id",
    "domainName": "id.execute-api.eu-west-1.amazonaws.com",
    "domainPrefix": "id",
    "http": {
      "method": "GET",
      "path": "/hello",
      "protocol": "HTTP/1.1",
      "sourceIp": "192.0.2.1",
      "userAgent": "agent"
    },
    "requestId": "id",
    "time": "12/Mar/2020:19:03:58 +0000",
    "timeEpoch": 1583348638390
  }
}
```

[`scripts/check-lambda.sh`](/reference/scripts#check-lambda) does this for the function of this
page, with an emulator it fetches and holds against a SHA-256, and holds each answer against what
the function has to say.

## An extension {#extensions}

*New in 1.5.0.* An external extension is a program Lambda starts beside a function, from the
directory `/opt/extensions` of a layer. It registers with Lambda by its file name, is told of
every invocation of the function and of the end of the execution environment, and has until the
deadline of each to do its work. `aws.lambda_runtime.ExtensionsApi` is the Lambda Extensions API
(`2020-01-01`) as a service, in the shape of `RuntimeApi`: a layer that talks to Lambda,
`ExtensionsApi.Live`, and one in memory for tests, `ExtensionsApi.Scripted`.

<<< @/../examples/lambda_extension/extension.blood#extension{blood}

`start_extension` registers, for the events named: `ExtensionEvents {}` is both, and an
extension that only cleans up asks for `shutdown` alone. Its body is given what Lambda said of
the function: its name, version and handler, without which the registration fails, and the account
where Lambda gave one. A body that fails before the first event was asked for is told to Lambda as a
failure to start (`/extension/init/error`), and one that fails later as a failure of the
extension (`/extension/exit/error`); either way the failure is passed on, and the program ends
with it. When Lambda could not be told, the failure says so after its own message.

`run_extension` asks for one event after the other and hands each to the handler. What an event
does not have, the id of an invocation in a `SHUTDOWN` for one, is `.None`, and an event that is
neither an `INVOKE` nor a `SHUTDOWN`, or lacks what AWS documents of it, fails the extension. Asking for
the next event is how an extension says that it is done with the one before: Lambda does not
freeze the environment, nor answer the caller of a function that does not stream, before every
extension has asked. The loop returns after the handler returned from the `SHUTDOWN` event, and
a failure of the handler ends it.

`extension_name()` is the file name the program was started as, which is the name Lambda knows
the extension by: an extension registered under another name is refused. It fails as `InvalidInput`
where the system does not say the name, or says it in bytes that are not UTF-8.

```sh
baws lambda package examples.lambda_extension.main --extension watcher   # extension.zip
```

That archive is the content of a layer: one program, `extensions/watcher`, with the mode 0755.
As AWS documents it, and not run by this project, `aws lambda publish-layer-version` takes it,
and the layer is added to a function with `--layers`.

A test gives `ExtensionsApi.Scripted` the events, and reads what the extension told Lambda:

<<< @/../examples/lambda_extension/extension_tests.blood#test{blood}

::: warning Run under AWS's emulator on every push, and once on AWS Lambda
[`scripts/check-lambda.sh`](/reference/scripts#check-lambda) packages this extension and has
`aws-lambda-rie` start it beside the function of this page: it registers, is told of two
invocations and of the shutdown, and, set not to start, tells the emulator so. The emulator
reads `/opt/extensions` and nothing else, so the script runs it in a mount namespace of its own;
where none can be made, that part is left out and said. That is x86-64, or arm64 on a machine of
arm64: the extension is not run under QEMU. On AWS Lambda itself, in the part `lambda` of the
[proof on AWS](/project/aws-proof#ran), which passed, this extension was started from a layer beside a function, registered,
and was told of the shutdown.
:::

### Telemetry {#telemetry}

*New in 1.6.0.* An extension can ask Lambda for telemetry: what the platform knows of each
invocation (when it started, how long it took, how much memory it used: the `REPORT` line of
the log, as numbers), and every line the function writes. It subscribes to the [Lambda Telemetry
API](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html) once, after it registered and before its first
event, and Lambda then sends batches of events over HTTP to a port the extension listens on.

`aws.lambda_runtime.TelemetryApi` is that API as a service. `TelemetryApi.Live` is provided in
place of `ExtensionsApi.Live`: it is the Extensions API as well, opens the listener, and names
it in the subscription (`http://sandbox.localdomain:PORT`). The example extension does this when
`WATCHER_TELEMETRY=1` is set (and asks for TCP in place of HTTP when it is `tcp`):

<<< @/../examples/lambda_extension/telemetry.blood#telemetry{blood}

`subscribe` takes a `TelemetrySubscription`: the types to send (`TelemetryTypes {}` is the
events of the platform and the lines of the function), how Lambda may buffer them, and the
schema of the events, which is the latest AWS documents (`2025-01-29`) where none is named. It
fails where Lambda refuses. Its answer has the `status` and the body of a subscription that was
taken: AWS documents 200, and 202 for "Subscription request response in local testing environment".

`run_telemetry_extension` is `run_extension` with telemetry: the handler is given each event of
the Extensions API with the telemetry Lambda sent up to it. An extension has one task, so the
deliveries are taken while it waits for its next event. Two things follow:

- **The telemetry of an invocation comes after it.** The `platform.runtimeDone` and the
  `platform.report` of an invocation are handed over with the next event, which is the next
  invocation or the shutdown: Lambda freezes the environment in between.
- **The last batch comes after the `SHUTDOWN` event.** `run_telemetry_extension` waits for it
  as long as its first argument says, in milliseconds. [AWS documents](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html)
  2 seconds at most for an extension to take what Lambda still holds.
- **The telemetry is kept until the next event, in a queue of 16 MiB.** A delivery that finds
  no room is answered 503 and not kept. So an extension that takes telemetry registers for
  `INVOKE` as well as `SHUTDOWN`, as `ExtensionEvents {}` does: one that hears of the shutdown
  only has no event before it at which the queue is emptied.
  [The reference](/reference/lambda-runtime#telemetry) has how the queue is counted and what
  each answer of the listener means.

What the handler is given is a `TelemetryReceived` (*from 2.0.0*; a list of events before): the
`events`, and beside them what came and is no event (`malformed`, each with the reason and the bytes),
and what the listener did not take (`refused`: for each reason how many times, how many bytes, and what
the last one was). A delivery that found the queue full, one that came too late, a line that was too
long and a connection that broke are each counted there. `telemetry.is_whole()` is true where neither
has anything in it. An extension whose telemetry has to be complete looks at both, as the one above does.

A `TelemetryEvent` has the time, the type as Lambda wrote it, and the record as
`std.json.Value`. A function for each type AWS documents reads the record: `e.report()?` gives a
`TelemetryReport` with its `metrics` for a `platform.report` and nothing for any other
event, `e.log_line()` the text of a line of the function. A record of its type that lacks a member
AWS's schema requires, or has one of another type, fails. A member the schema may leave out is an
`Option`: `metrics.max_memory_used_mb` for one, which Lambda Managed Instances do not send.
An event of a type this package does
not know is handed over all the same. [The reference](/reference/lambda-runtime#telemetry) has
them all, and what the listener answers.

`TelemetryApi.subscribe_logs` subscribes to the older [Logs
API](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-logs-api.html) instead, whose events are read by the same
functions. An extension uses one of the two.

*New in 1.7.0.* `TelemetryOptions { protocol: .Tcp }` asks Lambda for the other protocol AWS
documents: ["Lambda delivers telemetry to a TCP port in Newline delimited JSON (NDJSON)
format"](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html), one connection on
which each event is a line. The rest of the extension is the same. AWS says on the same page:
"We strongly recommend using HTTP rather than TCP. With TCP, the Lambda platform cannot
acknowledge when it delivers telemetry to the application layer. Therefore, if your extension
crashes, you might lose telemetry." So `.Http` stays what `TelemetryOptions {}` asks for, and
`.Tcp` is for an extension that has a reason. [The reference](/reference/lambda-runtime#telemetry-tcp)
has what bounds a stream.

A test gives `TelemetryApi.Scripted` the batches, one for each event, beside
`ExtensionsApi.Scripted`:

<<< @/../examples/lambda_extension/telemetry_tests.blood#telemetry-test{blood}

::: warning Not delivered by AWS's emulator, and one type of event read on AWS Lambda
`aws-lambda-rie` answers a subscription with 202 and `Telemetry.NotSupported`, and sends no
telemetry. [`scripts/check-lambda.sh`](/reference/scripts#check-lambda) checks what it can:
that the extension listens, that its subscription is one the emulator takes, and that it serves
its events all the same. What the listener reads of a delivery is tested against a server of the
package's tests that plays Lambda, with the examples of AWS's pages; so is what it reads of a
stream over TCP. On AWS Lambda itself, in the part `lambda` of the
[proof on AWS](/project/aws-proof#ran), which passed, the extension of the example subscribed
and was sent `platform.report`, which it read with its metrics. Asked once for the same over
TCP, as a question that fails nothing, AWS Lambda took the subscription, and the extension read
two reports off the stream. No other type of event, no line of a log and nothing of the Logs
API has been read from Lambda.
:::

## What is not there {#limits}

- **A run on AWS Lambda.** See the top of this page.
- **Telemetry from the emulator.** The emulator sends no telemetry at all, over HTTP or, from
  1.7.0, [over TCP](#telemetry), so on every push no delivery of Lambda is read outside the
  tests.
- **An internal extension that does more than wait.** [`RuntimeApi.WithExtension`](#after), new
  in 1.7.0, registers the function as an internal extension so that Lambda waits for what the
  function does after its answer. It hands over no event of the extension, takes no telemetry,
  and runs nothing beside the handler: `ExtensionsApi` and `TelemetryApi` are for an external
  extension, a program of its own.
- **More than one invocation at a time.** One task asks for an invocation and answers it, which
  is how Lambda runs a function of `provided.al2023`.
- **A second try.** A request to the Runtime API that fails is not sent again. An answer or a report
  Lambda refuses is written to the log and the function goes on; any other failure ends `run`, the
  program ends, and Lambda starts another.
- **AWS X-Ray.** The tracing header of an invocation is in `Context.trace_id`, and since 1.4.0
  `Context.trace_parent()` reads it into a trace context that the calls of the handler can
  carry: [Telemetry, in a Lambda function](/guide/telemetry#lambda). The runtime itself does
  nothing with it: it writes no segment, and `_X_AMZN_TRACE_ID` is not set.
- **A stack trace** in a failure: none is made, and `stackTrace` is left out of what Lambda is told.
- **A name in `AWS_LAMBDA_RUNTIME_API`.** The layers read it as a literal address and port,
  `127.0.0.1:9001`, which is what Lambda and its emulator set. A host name (`localhost:9001`)
  is not resolved: the layer fails as `NoRuntimeApi` when it is provided. It matters only to a
  Runtime API of your own, in a test or a container.
- **An event of more than 32 MiB**, which is refused as a malformed answer. AWS documents 6 MB as
  the most an invocation carries.
- **macOS and Windows as where a function runs.** The package compiles there, and its tests run
  there with the rest of `blood test`; a function is a program for Linux.
