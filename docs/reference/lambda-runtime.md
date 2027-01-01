---
title: The Lambda runtime
description: The package aws.lambda_runtime, declaration by declaration - the RuntimeApi service and its layers, run, run_raw and start, response streaming, what a handler is given, the failure Lambda is told, the event structures and how strictly they are read, the error codes and the environment it reads.
---

# The Lambda runtime: `aws.lambda_runtime`

*New in 1.3.0.* The package with which a Blood program is an AWS Lambda function.
[A Lambda function](/guide/lambda) is the guide; this page lists what the package declares, as
its sources declare it (<SourceLink path="aws/lambda_runtime" />). Everything on it is under
[the compatibility promise](/project/compatibility#covered), and is in
<SourceLink path="api/surface.txt" />.

It is run under the emulator of the Lambda Runtime API that AWS publishes on every push. On AWS
Lambda itself a function, response streaming, an external extension and one event of the
Telemetry API ran in the proof of 1.7.0, and the rest of this page did not: see
[the guide](/guide/lambda).

```blood
Dep { name: "aws.lambda_runtime", caps: [.Clock, .Env, .Random, .Net, .Process, .Stdio] }
```

`.Net` is for the socket to the Runtime API. `.Process` is what Blood counts the signals of a
program under, and `RuntimeApi.Graceful` watches for SIGTERM; the package starts no program.
`.Stdio`, *from 2.0.0*, is for [the lines it writes to the log](#refused).

## The loop {#loop}

<<< @/.vitepress/excerpts/lambda-functions.blood

| Function | What it does |
|---|---|
| `run` | Serves invocations until the function is to end. Each event is read as `E`; the handler's answer is sent as JSON; a handler that fails, and an event that is no `E`, are reported as the failure of that invocation, and the loop goes on. It goes on after an answer or a report [Lambda refuses](#refused) too. It fails only when the Runtime API does: a connection that breaks, an answer that is no HTTP, the status 500, or a `next` that gives no invocation |
| `run_raw` | `run` for a handler that takes the bytes of the event and gives the bytes of the answer. An invocation without a byte of an event fails as `InvalidEvent`, and the handler is not asked |
| `start` | Runs `body`, which is the whole function: what it sets up, then its `run`. A failure before the first invocation was asked for is told to Lambda as a failure to start. The failure is passed on either way, and says so after its own message when Lambda could not be told |
| `endpoint` | Where the Runtime API is: `AWS_LAMBDA_RUNTIME_API`. Fails as `NoRuntimeApi` where it is not set. The layers read it as an address and a port (`127.0.0.1:9001`), which is what Lambda and its emulator set: a name (`localhost:9001`) is not resolved, and fails as `NoRuntimeApi` when the layer is provided |
| `Context.remaining` | The time left before the deadline of the invocation; nothing once it has passed |
| `Failure.of` | An `aws.Error` as Lambda is told it: its code as the type, `describe()` as the message |
| `Function.from_env` | What Lambda says of the function in the environment: `.None` for a variable that is not set. A memory size that is no number fails as `InvalidInput` |
| `Invocation.of` | An invocation with that id and that event, for `RuntimeApi.Scripted` |

*New in 1.7.0:*

<<< @/.vitepress/excerpts/lambda-after.blood

| Function | What it does |
|---|---|
| `run_then` | `run`, and after each invocation `after`, with the `Context` of that invocation: once Lambda was given its answer or its failure, whether it took it or not, and before the next invocation is asked for. An `after` that fails ends the loop with its failure |
| `run_raw_then` | The same for `run_raw` |

On Lambda `after` has its time when the function is [an internal extension of
itself](#internal-extension). [The guide](/guide/lambda#after) goes through it.

A handler answers with a `Result`: a closure cannot name the failure it fails with, so
`{ event, ctx => try handle(event, ctx) }` is how a function that `fails { aws.Error }` becomes
one.

An event is read as `E` once, as it stands. One that is not read fails its invocation as
`InvalidEvent`, and the handler is not asked: the message says what was expected, the member, and the
byte of the event the reading stopped at. `run_streaming` reads its events the same way.
[The events](#events) has the rules for the structures of this package. A structure of yours is read
by `std.json.decode`, where a member that may be `null` or missing is an `Option`.

### What Lambda refuses {#refused}

*From 2.0.0.* Lambda may refuse what the function says of an invocation: 413 for an answer that is too
large, 410 for one that comes too late. The four `run` functions of an answer, `run_streaming` and
`run_streaming_raw` then do what AWS's runtime for
[Rust](https://github.com/awslabs/aws-lambda-rust-runtime/blob/main/lambda-runtime/src/layers/api_client.rs)
does: they write to the log and ask for the next invocation.

| What Lambda answers | What becomes of it |
|---|---|
| A status that is no success, but for 500, to an answer, to the end of a stream or in the middle of one, or to the report of a failure | One line on the standard error, and the loop goes on. Nothing more is sent for that invocation |
| 500 | The loop ends as `RuntimeApiRefused`. [AWS documents](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-api.html) it as "Container error. Non-recoverable state. Runtime should exit promptly". The runtime for Rust goes on |
| Any refusal of `next`, or of `init_failed` | The call fails as `RuntimeApiRefused` |

The line is `aws.lambda_runtime: the invocation ID: Lambda did not take WHAT (HTTP STATUS): MESSAGE`,
where `WHAT` is `the answer of N bytes`, `the streamed answer, after N bytes` or `the report of its
failure`. For a 410 it goes on with `; the invocation timed out or the answer was stale`, and where a
failure was not told with `; the failure Lambda was not told:` and that failure. A line end inside is
written as `\n` or `\r`. The live layers write two lines more: for an answer of 204 to `next`, which has
no event and is asked again, and for an invocation id that is no text, which is not sent back.

Up to 1.8.1 a refusal from 400 to 499 was reported to Lambda as the failure of the invocation
(`Function.ResponseSizeTooLarge`, `ResponseRefused`), and any other ended the loop.

## Response streaming {#streaming}

*New in 1.4.0.* An answer the function sends as it makes it.

<<< @/.vitepress/excerpts/lambda-streaming.blood

| Declaration | What it does |
|---|---|
| `run_streaming` | `run` for a handler that is given a `ResponseStream` and writes its answer to it. When the handler returns, the stream ends. An event that is no `E` is reported as `InvalidEvent`. A handler that fails before it wrote a byte has failed its invocation, as one of `run`. One that fails after its first byte ends a stream that is already the answer: the failure goes out in the trailers of the request. A stream [Lambda refuses](#refused), at its end or while it is written, is a line in the log. The loop goes on after each. It fails when the Runtime API does, and when a `write` failed for another reason than such a refusal, whatever the handler made of that failure |
| `run_streaming_raw` | `run_streaming` for a handler that takes the bytes of the event |
| `ResponseStream.write`, `write_text` | Sends the next bytes of the answer. The first call with at least one byte begins the answer; a call with no bytes sends nothing and begins nothing. It fails when the Runtime API does, and every call after that fails the same way: as `RuntimeApiRefused` with the status Lambda gave where Lambda took no more of the stream (413), which ends the stream and not the loop |
| `ResponseStream.set_content_type` | The content type of the stream; `application/octet-stream` when none is set. Not for an HTTP answer, whose content type is the `content-type` among the headers of its head. `InvalidInput` once bytes were written, for a text with a control character, and after `set_http_head` |
| `ResponseStream.set_http_head` | Makes the stream the answer to a function URL: the `StreamedHttpHead` goes out before the first byte, as JSON, with eight bytes of 0 after it, and the content type of the stream becomes `application/vnd.awslambda.http-integration-response`. The content type of the answer goes in `StreamedHttpHead.headers`. *From 2.0.0* `status_code` has no default, and headers and cookies that are `.None` are left out of the head. `InvalidInput` once bytes were written, and after `set_content_type` |
| `ResponseStream.written` | How many bytes the handler wrote so far, without the HTTP head |

A `ResponseStream` is made by `run_streaming` and by nothing else: its fields are private.

On the wire it is what Lambda's Runtime API takes from a runtime of its own, as AWS's runtimes
for [Node.js](https://github.com/aws/aws-lambda-nodejs-runtime-interface-client/blob/main/src/ResponseStream.js)
and for [Rust](https://github.com/awslabs/aws-lambda-rust-runtime/blob/main/lambda-runtime/src/requests.rs)
send it: `POST /2018-06-01/runtime/invocation/{id}/response` with
`Lambda-Runtime-Function-Response-Mode: streaming`, `Transfer-Encoding: chunked` and
`Trailer: Lambda-Runtime-Function-Error-Type, Lambda-Runtime-Function-Error-Body`; each `write`
is one chunk; a stream that failed ends with those two trailers: the word `Runtime.StreamError`, as
the runtime for Rust sends it, and the base64 of [the failure](#failure) as JSON.

Lambda may also answer before the stream is over and stop reading, as a server does for a
request that grew too large (413). The bytes of the next `write` are then not sent, or cannot
be. `Live` and `Graceful` read the answer that is waiting on the connection in their place,
before a `write` where it is there already and after one that could not be sent: a status that is no
success, but for 500, is [the refusal of that answer](#refused), and since the connection is in the
middle of a request Lambda takes no more of, everything after it goes over a
connection opened anew. The status 500, and a connection that broke with no answer to
read, end the loop. The same is done for an answer of `run` that could not be sent whole, and a
connection is also opened anew after an answer that says `Connection: close`, and, *from
1.7.1*, after an answer of HTTP/1.0 that does not say `Connection: keep-alive`.

The read after a `write` that could not be sent takes what the connection holds and waits for
nothing. On Linux, where a function runs, and on macOS that is the answer Lambda gave before it
closed. Windows drops what a connection had received when the other side resets it, so a test
there whose server answers and closes with the request unread sees the loop end with the
connection: such a server has to end its side, read on until the function closes, and close
then.

Nothing bounds how long a request takes to be written or its answer to come under
`RuntimeApi.Live` and `RuntimeApi.Graceful`, for a stream as for an answer sent whole.
*New in 1.4.0*, `RuntimeApi.Live.Bounded` and `RuntimeApi.Graceful.With` are the two with a
bound: [a Runtime API that stalls](#stall).

Lambda passes a stream on as it comes only to a caller that asked for one: a function URL whose
invoke mode is `RESPONSE_STREAM`, or `InvokeWithResponseStream`. That is set on the function, not
here. The emulator AWS publishes takes a streamed answer and hands it to its caller whole, the
HTTP head and the eight bytes of 0 included, and says nothing of the trailers;
[`check-lambda.sh`](/reference/scripts#check-lambda) runs that. On AWS Lambda, in the part
`lambda` of the [proof on AWS](/project/aws-proof#ran), a streamed answer came through
`InvokeWithResponseStream` and through a function URL.

## The Runtime API {#runtime-api}

<<< @/.vitepress/excerpts/lambda-service.blood

<<< @/.vitepress/excerpts/lambda-layers.blood

The three operations `stream_open`, `stream_write` and `stream_close`, new in 1.4.0, are what
[`run_streaming`](#streaming) calls. They are marked `Support.`, so they are
[outside the promise](/project/compatibility#not-covered): a program does not call them. Each
has a body, which fails as `NotProvided`, so a layer of `RuntimeApi` written for 1.3.0 still
compiles and serves `run`; one that wraps `RuntimeApi` passes them on by ending in `..`.

| Layer | What it is |
|---|---|
| `RuntimeApi.Live(endpoint)` | The Runtime API Lambda runs beside the function. *From 2.0.0* this layer and the three below need `std.sys.Stdio`, for [their lines in the log](#refused). One connection, opened when the layer is provided, which fails where nothing listens. `next` waits without a bound, and so does every other request. A SIGTERM ends the program on the spot |
| `RuntimeApi.Live.Bounded(endpoint, options)` | *New in 1.4.0.* `Live` that gives up a Runtime API that [stalls](#stall), after 30 seconds with `LiveOptions {}`. It needs `std.sys.Poll` as well |
| `RuntimeApi.Graceful(endpoint)` | `Live` that watches for SIGTERM: `next` then answers that there is no further invocation, in the middle of its wait too. An invocation that arrives together with the signal is handed over and answered first. Where the system gives no watcher for the signal the layer fails as `NoSignalWatcher`. Like `Live`, it waits without a bound for every request |
| `RuntimeApi.Graceful.With(endpoint, options)` | *New in 1.4.0.* `Graceful` that gives up a Runtime API that [stalls](#stall), after 30 seconds with `LiveOptions {}` |
| `RuntimeApi.Scripted(events)` | A Runtime API in memory, for tests. It hands out `events` in order, then says the function is to end, and keeps what it was told. It also provides `Recorded` |

### An internal extension {#internal-extension}

*New in 1.7.0.* `RuntimeApi.WithExtension(endpoint, name)` is a layer around the `RuntimeApi`
in scope, provided after `Live` or `Graceful` in the same `provide`. It needs `std.sys.Net`.

| When | What it does |
|---|---|
| It is provided | Opens a connection of its own to `endpoint` and sends `POST /2020-01-01/extension/register` with `Lambda-Extension-Name: NAME` and `{"events":["INVOKE"]}`. A refusal fails the layer, as `RuntimeApiRefused` with Lambda's status; a name that is empty, has a `/` or cannot go into a header fails as `InvalidInput` and nothing is sent. Where Lambda answers the registration with `Connection: close`, the connection is opened anew for what follows (*from 1.7.1*: on 1.7.0 the extension went on on the closed one, and the second `next` of the function failed) |
| `next` | Reads the answer to the extension's last `GET /2020-01-01/extension/event/next`, where one is awaited: the `INVOKE` event of the invocation before, which has to be an event of the Extensions API and is not handed over. Writes that request again, without waiting for its answer. Then calls `next` of the `RuntimeApi` around it |
| Every other operation | Passed on as it is |

Lambda takes a registration only before the function asks for its first invocation, so the
layer is provided before `start` and `run_then`, as [the guide](/guide/lambda#after) shows.
[AWS documents](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-extensions-api.html) that
an internal extension may not register for `SHUTDOWN`; the layer never asks for it, and the
function hears of its end as it did, by SIGTERM under `Graceful`. Nothing bounds the read of
the extension's event in time: Lambda sends it with the invocation, which the function has
answered by then. A connection of the extension that breaks fails `next`, and `run_then` ends.

The live layers speak HTTP/1.1 over `std.sys.Net`, on one connection that is kept open, to the
version `2018-06-01` of the API (`aws.lambda_runtime.API_VERSION`). They read an answer with a
`Content-Length` and one that comes in chunks (`Transfer-Encoding: chunked`, as Lambda's emulator
sends an event of more than about 2 KB), and refuse one that has headers of more than 64 KiB or a
body of more than 32 MiB. The id of an invocation goes into the path of its answer: one that is not made
of letters, digits, `-` and `_` is refused as `InvalidInput`, and nothing is sent for it.

What `next` makes of the answer, *from 2.0.0*:

| Lambda's answer to `next` | What becomes of it |
|---|---|
| 204 | No event: a line in the log, and `next` asks again |
| 200 with an empty body | The invocation fails as `InvalidEvent`, and the handler is not asked |
| No `Lambda-Runtime-Aws-Request-Id` or `Lambda-Runtime-Deadline-Ms`, or an empty one, or a deadline that is no number | `next` fails as `MalformedResponse`, by the name of the header, and the loop ends |
| A `Lambda-Runtime-Invocation-Id` that is not UTF-8 | A line in the log, and the answer goes back without it |
| Another header of [`Context`](#context) that is not UTF-8 | `next` fails by the name of the header |
| 400 or more | `next` fails as `RuntimeApiRefused` |

A
request that fails is not sent again. Where a connection that was closed cannot be opened anew, the
next request fails with what the opening failed with.

### A Runtime API that stalls {#stall}

*New in 1.4.0.* Without the option, nothing bounds a Runtime API that stalls: under
`RuntimeApi.Live` and `RuntimeApi.Graceful` the function waits, as in 1.3.0, until Lambda ends
the invocation. What the function says of an invocation is bounded in time under the two
layers that take `LiveOptions`, `RuntimeApi.Live.Bounded` and `RuntimeApi.Graceful.With`:

<<< @/.vitepress/excerpts/lambda-options.blood

| Layer | A Runtime API that stalls |
|---|---|
| `RuntimeApi.Live(endpoint)`, `RuntimeApi.Graceful(endpoint)` | Waited for, without a bound |
| `RuntimeApi.Live.Bounded(endpoint, LiveOptions {})`, `RuntimeApi.Graceful.With(endpoint, LiveOptions {})` | Given up after 30 seconds without a byte |
| The same with `LiveOptions { stall_timeout_ms: n }` | Given up after `n` milliseconds without a byte; 0 is no bound |

Under the two that bound:

| What | Bounded |
|---|---|
| An answer sent whole (`respond`), and the answer of the Runtime API to it | Yes |
| The report of a failure, of an invocation or to start (`report`, `init_failed`), and the answer to it | Yes |
| Each `write` of a streamed answer, its beginning and its end, and the answer to the stream | Yes |
| The wait for an invocation (`next`) | No: Lambda answers when there is one, and freezes the function until then |
| The handler | No: Lambda ends an invocation at its deadline |

The bound is the time without a byte, and not the time of the whole. A write waits only when
the connection takes no more, and each such wait may last `stall_timeout_ms`; so may each wait
for more of the answer. An answer Lambda takes slowly is sent for as long as Lambda takes some
of it. When a wait runs out, the call fails as `RuntimeApiTimeout`, the connection, which has a
request half written or an answer half read, is closed and another is opened, and `run` or
`run_streaming` ends with the failure, as for a connection that broke: the request is not sent
again. A `write` of a stream that fails so fails every `write` after it the same way.

*From 1.5.0*, when the wait of a write runs out, the layer first looks at what the Runtime API
has sent already, without waiting. An answer that refuses the request (a status of 400 or
more, as the 413 for an answer that is too large) is then the answer to the request:
[what Lambda refuses](#refused) says what follows, and the connection is replaced. In
1.4.0 a Runtime API that refused an answer early and then neither read the rest nor closed the
connection ended the function as `RuntimeApiTimeout`. Lambda and its emulator close the
connection in that case, which was read in 1.4.0 already.

`LiveOptions {}` is 30 seconds, which is the value to start from. The Runtime API is a process on the same machine: it takes an answer
of 6 MB in milliseconds, and answers at once. It reads a long stream no faster than it passes it
on, which is why the bound is on a wait and not on a write. The deadline of the invocation
(`Context.deadline`) is not the bound: Lambda ends the invocation then whatever the function
does, so a wait that ends there ends nothing sooner.

The bound is asked for, and `Live` and `Graceful` do not have it, for two reasons. A minor
release does not change what a program on 1.3.0 does. And whether Lambda leaves a stream
without a byte for longer than 30 seconds, for a caller of a function URL that reads slowly,
no run on AWS Lambda has shown.

The wait is one on the system's poller, `std.sys.Poll.wait`, which is why the layers that
bound are layers that need `std.sys.Poll`. `RuntimeApi.Live` does not need it, and
`std.sys.Net` has no wait with an end for a connection that is made; its `needs` are
[covered](/project/compatibility), so `Live.Bounded` became a layer of its own in 1.4.0. Blood's
`with_timeout` ends a blocked `std.sys.Net.send` or `recv` as well, but takes
`std.tasks.Tasks`, which a program has to provide (`std.tasks.PoolTasks`, under the capability
`.Scheduler`): the poller asks nothing more of a function that provides `Graceful` already.

What a failure is, by its code:

| Failure | Kind | Code |
|---|---|---|
| Nothing listens at the endpoint, the connection breaks, Lambda closes it | `Transport` | `aws.error.CONNECTION_ERROR` |
| An answer that is no HTTP this package reads, or an invocation without an id or without a deadline | `Serialization` | `aws.error.MALFORMED_RESPONSE` |
| A status that is no success | `Service` | `RuntimeApiRefused`, with the status in `aws.Error.status` |
| The Runtime API takes no byte of what the function says of an invocation, or sends no byte of its answer to it, for as long as [the layer waits](#stall) | `Transport` | `RuntimeApiTimeout` (new in 1.4.0) |
| The endpoint is no address and port, or `AWS_LAMBDA_RUNTIME_API` is not set | `Config` | `NoRuntimeApi` |
| An id of an invocation that is no part of a path | `Config` | `aws.error.INVALID_INPUT` |
| `init_failed` after the first invocation was asked for: nothing is sent | `Config` | `InitOver` (new in 2.0.0) |
| `RuntimeApi.Graceful` where the system gives no watcher for SIGTERM | `Config` | `NoSignalWatcher` (new in 2.0.0) |

<<< @/.vitepress/excerpts/lambda-codes.blood

The values of these six are covered by the promise. `InvalidEvent` is also what the caller of
the function reads as `errorType`.

## What a handler is given {#context}

`aws.lambda_runtime.Context`, from the headers of the invocation. A header Lambda did not send is
`.None`. The live layers send `invocation_id` back with the answer and with the failure, as Lambda
asks:

<!--@include: @/.vitepress/excerpts/lambda-context.md-->

`aws.lambda_runtime.Function`, from the environment:

<!--@include: @/.vitepress/excerpts/lambda-function.md-->

## What Lambda is told of a failure {#failure}

<<< @/.vitepress/excerpts/lambda-failure.blood

It is posted with the content type `application/vnd.aws.lambda.error+json`. A failure without a type
is sent without the member `errorType`, and one without frames without `stackTrace`. The type and the
message are in this body and nowhere else, so a type may be any text.

The header `Lambda-Runtime-Function-Error-Type` says, *from 2.0.0*, what was failing, in the words
AWS's runtime for Rust sends, and not the type of the failure:

| Where | The value |
|---|---|
| The report of an invocation (`.../error`) | `unhandled` |
| The report of a function that cannot start (`/runtime/init/error`) | `Runtime.InitError` |
| The trailer of a stream that was cut | `Runtime.StreamError` |

Up to 1.8.1 it carried the type of the failure, made to fit a header. The body of a trailer is the base64
of the failure as JSON, where the runtime for Rust sends the message alone: that is this
package's own choice, and keeps the type.

## For tests {#tests}

<<< @/.vitepress/excerpts/lambda-scripted.blood

`Told.what` is `response`, `error` or `init-error`. A failure to start is recorded only before
the first invocation was asked for, and fails as `InitOver` after that, as under the live layers.

*New in 1.4.0.* A streamed answer is told once, when its stream ends, as `stream`: `body` is all
that was written, the HTTP head and its eight bytes of 0 included, `content_type` the content
type of the stream, and `failure` the failure of a stream that was cut, as JSON, or empty.

## Events {#events}

In `aws.lambda_runtime.events`. Every structure is read by the same rules
(<SourceLink path="aws/lambda_runtime/events_read.blood" />):

| A member of the event | An `Option` of the structure | Any other field |
|---|---|---|
| left out, or `null` | `.None` | refused, by its name: `KinesisRecord.data, which is missing` |
| of the type of the field | read | read |
| of another type | refused, by its name | refused, by its name |

- A text is a JSON text, and nothing is cut off it. A number that comes as a text, a text that comes
  as a number and a `"true"` are of another type.
- A whole number is an optional `-` and digits, within what the type holds. `1.0`, `1.5E3` and `1.9`
  are refused. An `f64` takes any number.
- An instant is a text in the form of RFC 3339, and a blob a text in base64. One that is not is
  refused, and *from 2.1.0* so is an instant before 1677-09-21 or after 2262-04-11, which a
  `std.time.Timestamp` does not hold.
- A member the structure does not have is skipped, and a member given twice is refused.

What is refused fails the invocation as `InvalidEvent` under `run` and `run_streaming`.

AWS publishes no model of these events. Which member is an `Option` was held against the
declarations of Powertools for AWS Lambda, in
[TypeScript](https://github.com/aws-powertools/powertools-lambda-typescript/tree/main/packages/parser/src/schemas)
and in [Python](https://github.com/aws-powertools/powertools-lambda-python/tree/develop/aws_lambda_powertools/utilities/parser/models),
and then of [aws-lambda-rust-runtime](https://github.com/awslabs/aws-lambda-rust-runtime/tree/main/lambda-events).
A member is required where both Powertools require it, or where they differ and Rust requires it. One
that only Rust declares is an `Option`, but for the list or the object an event is made of, and so is
one that any of their samples leaves out or has as `null`. The structures a function answers with are
read as strictly, and keep plain fields for what the service requires of the answer. *From 2.0.0* such a
field has no default, and those structures derive no `Default`: an answer that leaves out what is
required does not compile. A member the service may do without is an `Option`, and is not written where it
is `.None`: `is_base64_encoded` of an answer to API Gateway is one, and that of an answer to an Application
Load Balancer is required.

An HTTP API of Amazon API Gateway with payload format 2.0, and a Lambda function URL. *New in 2.1.0*:
`request_context.authentication`, with the certificate of a client that called with mutual TLS:

<<< @/.vitepress/excerpts/lambda-events-http.blood

Amazon SQS:

<<< @/.vitepress/excerpts/lambda-events-sqs.blood

A notification of Amazon S3. *New in 2.1.0*: what S3 adds for a restore that ended, for
S3 Intelligent-Tiering, for a transition by a lifecycle rule, for replication, for the retention of Object Lock, for a
multipart upload and for an annotation, each in an `Option` of the record; `aws_generated_tags` of the
bucket; and `has_object_annotation` of the object. An event S3 adds none of these to has none:

<<< @/.vitepress/excerpts/lambda-events-s3.blood

Amazon EventBridge. *New in 2.1.0*: `replay_name`, for an event that a replay sent again:

<<< @/.vitepress/excerpts/lambda-events-eventbridge.blood

*New in 1.4.0*, each after the declarations and the samples of aws-lambda-go and of
aws-lambda-rust-runtime, held against the parser models of Powertools for AWS Lambda (Python and
TypeScript) and read from the templates of `sam local generate-event` as well. Where a field is not named as its member of the event is, its comment
gives the name.

A REST API of Amazon API Gateway (the Lambda proxy integration, payload format 1.0), and an HTTP
API set to that format. API Gateway says `null` for the headers, parameters, variables and body a
request has none of, which are `Option`s. *New in 2.1.0*: `identity.client_cert`, the same
`ApiGatewayClientCert` as in format 2.0. *New in 2.2.0*: `version`, the payload format. An HTTP API sends
`"1.0"`, and a REST API does not send the member, so it is `.None`. A `version` that is not a string is
refused:

<<< @/.vitepress/excerpts/lambda-events-rest.blood

An Application Load Balancer whose target is the function:

<<< @/.vitepress/excerpts/lambda-events-alb.blood

Amazon SNS:

<<< @/.vitepress/excerpts/lambda-events-sns.blood

Amazon DynamoDB Streams. The attributes of an item are the JSON of DynamoDB (`{"S":"text"}`), as
`std.json.Value`: the package does not depend on the client of DynamoDB.

<<< @/.vitepress/excerpts/lambda-events-dynamodb.blood

Amazon Kinesis Data Streams. `data` is the bytes that were put, read from base64:

<<< @/.vitepress/excerpts/lambda-events-kinesis.blood

*New in 2.1.0.* A batch of either stream whose event source mapping has a tumbling window, and its
answer, which is one structure for both. The window, the state and the two flags are required, so a batch
without a window is refused here, and `KinesisEvent` and `DynamoDbEvent` read one with a window as they
did, without it. [The guide](/guide/lambda#windows) has a function:

<<< @/.vitepress/excerpts/lambda-events-windows.blood

A job of Amazon S3 Batch Operations, in both of its schema versions: `1.0` names the bucket in
`s3BucketArn`, `2.0` in `s3Bucket`, and gives the job its `userArguments`. *From 2.0.0* the code of a
result is an enum, and `treat_missing_keys_as` is left out where it is `.None`:

<<< @/.vitepress/excerpts/lambda-events-s3-batch.blood

`SqsMessage.md5_of_message_attributes` is new in 1.4.0 as well.

### The events of 1.5.0 {#events-1-5-0}

*New in 1.5.0*, read by [the same rules](#events), and held against the same declarations and
samples; a comment by a field says where those differ.
[The guide](/guide/lambda#more-events) says what is particular to each.

The triggers of an Amazon Cognito user pool. A trigger is answered with its own event: the
handler sets `response` and returns the event. The three whose answer has no member are written
with `"response":{}`:

<<< @/.vitepress/excerpts/lambda-events-cognito.blood

The pre token generation trigger: version 1, and versions 2 and 3 in one structure. In an
answer, what is nothing is left out, which keeps what the user has:

<<< @/.vitepress/excerpts/lambda-events-cognito-tokens.blood

The other triggers (define, create and verify auth challenge, migrate user, the custom e-mail
and SMS senders, inbound federation) were read as `std.json.Value` in 1.5.0, and have structures
since 1.6.0: [below](#events-1-6-0).

A subscription filter of Amazon CloudWatch Logs. `decode` fails as `InvalidEvent` for a `data`
that is no base64 of a gzip of the JSON of log events, and for one that unpacks to more than
its bound:

<<< @/.vitepress/excerpts/lambda-events-logs.blood

Apache Kafka, from Amazon MSK (`eventSource` is `aws:kafka`) and from a self-managed cluster
(`SelfManagedKafka`). Lambda sends a key and a value as base64. One that is no base64 fails the
event, with the whole batch, as `InvalidEvent`; a handler that has to take such a record reads the
event as `std.json.Value`:

<<< @/.vitepress/excerpts/lambda-events-kafka.blood

An e-mail Amazon SES received. *From 2.0.0* the disposition of an answer is an enum:

<<< @/.vitepress/excerpts/lambda-events-ses.blood

A custom resource of AWS CloudFormation. The answer is not what the handler returns: the
function sends it, as JSON, in an HTTP PUT to `response_url`, with an HTTP client of its own.
*From 2.0.0* the `Status` and the `Reason` are one value, the `outcome`: a failure has a reason, which
CloudFormation requires, and a success may have one. `answer` fails as `InvalidInput` for an empty
physical id:

<<< @/.vitepress/excerpts/lambda-events-cloudformation.blood

A transformation of Amazon Data Firehose. `data` is the bytes of a record, read from base64
and written as base64. Data that is no base64 fails the event as `InvalidEvent`, as for Kafka.
*From 2.0.0* a result is an enum. `FirehoseMskResponse`, new in 2.0.0, is the answer for a stream whose
source is Amazon MSK, whose records carry `kafkaRecordValue`; the event of such a stream has no structure
here, and is read as `std.json.Value`:

<<< @/.vitepress/excerpts/lambda-events-firehose.blood

A rotation of AWS Secrets Manager:

<<< @/.vitepress/excerpts/lambda-events-secrets.blood

A notification of Amazon SNS that came through a queue of Amazon SQS, for a subscription
without raw message delivery. It fails as `InvalidEvent` for a body that is no JSON object with the
`Type` `Notification`, and for a notification that lacks a member `SnsMessage` requires:

<<< @/.vitepress/excerpts/lambda-events-sqs-sns.blood

Three sources have no structure of their own. A Lambda function URL sends an
`ApiGatewayV2HttpRequest`, with no route key and no stage, and what it says of an IAM caller
under `iam` in `request_context.authorizer`. A rule of EventBridge on a schedule and a schedule
of EventBridge Scheduler with its default input send an `EventBridgeEvent`, whose `detail` is
`{}` from the first and the text `"{}"` from the second. The samples of all three are among the
tests.

### The events of 1.6.0 {#events-1-6-0}

*New in 1.6.0*, read as the structures before them are, and held against the samples named with
each. [The guide](/guide/lambda#events-1-6-0) says what is particular to each.

The three triggers of a custom authentication flow of an Amazon Cognito user pool
([define](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-define-auth-challenge.html),
[create](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-create-auth-challenge.html) and
[verify auth challenge](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-verify-auth-challenge-response.html)),
answered with their own event as the triggers of 1.5.0 are. Samples: aws-lambda-go, and
aws-lambda-rust-runtime for the answers with `null`:

<<< @/.vitepress/excerpts/lambda-events-cognito-challenge.blood

The [migrate user](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-migrate-user.html)
trigger, the custom [e-mail](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-custom-email-sender.html)
and [SMS](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-custom-sms-sender.html) sender
triggers, which send one event and are told apart by `trigger_source`, and the
[inbound federation](https://docs.aws.amazon.com/cognito/latest/developerguide/user-pool-lambda-inbound-federation.html)
trigger. Samples: aws-lambda-go, aws-lambda-rust-runtime, and Powertools for AWS Lambda (Python)
for the custom senders. With these, every trigger of a user pool that AWS's guide lists has a
structure:

<<< @/.vitepress/excerpts/lambda-events-cognito-more.blood

[Amazon MQ](https://docs.aws.amazon.com/lambda/latest/dg/with-mq.html), for a broker of ActiveMQ and for one of
RabbitMQ. `data` is the bytes of a message, read from base64 and written as base64; data that is
no base64 fails the event, as for Kafka. `correlation_id` of an
ActiveMQ message is read from `correlationId`, as AWS's page writes it, and from
`correlationID`, as aws-lambda-go does. A header of RabbitMQ is kept as it came, and
`header_text` reads one as a text, and fails for one that is neither a text nor bytes in UTF-8. Samples: the two of AWS's page, aws-lambda-go,
aws-lambda-rust-runtime and Powertools for AWS Lambda (Python):

<<< @/.vitepress/excerpts/lambda-events-mq.blood

A change stream of [Amazon DocumentDB](https://docs.aws.amazon.com/lambda/latest/dg/with-documentdb.html). A document, a
key and a resume token are `std.json.Value`, in MongoDB's Extended JSON. AWS documents one
sample, an insert; the members beyond it are those aws-lambda-rust-runtime declares, whose
fixtures are the other samples (update, replace, delete, drop, rename, dropDatabase,
invalidate). aws-lambda-go has no structure for this source. *From 2.2.0* a change whose `operation_type`
is `update` has to have its `update_description`: a missing or `null` `updateDescription` is refused, by
its name. For any other operation it stays an `Option`:

<<< @/.vitepress/excerpts/lambda-events-documentdb.blood

AWS IoT Core: the request and the answer of a
[custom authorizer](https://docs.aws.amazon.com/iot/latest/developerguide/custom-auth-lambda.html), with the client
certificate where the authorizer is used [with X.509
certificates](https://docs.aws.amazon.com/iot/latest/developerguide/custom-auth-509cert.html), and of a
[pre-provisioning hook](https://docs.aws.amazon.com/iot/latest/developerguide/pre-provisioning-hook.html). A policy
document of an answer is `std.json.Value`: the policy as a JSON object. Samples: aws-lambda-go,
and the request of AWS's page on X.509 certificates:

<<< @/.vitepress/excerpts/lambda-events-iot.blood

A [rule of AWS IoT with a Lambda action](https://docs.aws.amazon.com/iot/latest/developerguide/lambda-rule-action.html)
has no structure, and can have none: the event is the MQTT message as the SQL statement of the
rule selects it. It is read as a structure of yours, or as `std.json.Value`.

Amazon Lex, AWS Config, CodeCommit, CodePipeline and the rest have no structure here.

## Extensions {#extensions}

*New in 1.5.0.* The Lambda Extensions API, version `2020-01-01`
(`aws.lambda_runtime.EXTENSIONS_API_VERSION`), for an external extension: a program of its own
that Lambda starts beside a function. [The guide](/guide/lambda#extensions) goes through one.

<<< @/.vitepress/excerpts/lambda-extension-service.blood

<<< @/.vitepress/excerpts/lambda-extension-functions.blood

<<< @/.vitepress/excerpts/lambda-extension-types.blood

<<< @/.vitepress/excerpts/lambda-extension-layers.blood

| Operation | What `ExtensionsApi.Live` sends | Lambda's answer |
|---|---|---|
| `register` | `POST /2020-01-01/extension/register`, with `Lambda-Extension-Name` and `Lambda-Extension-Accept-Feature: accountId`, and `{"events":[...]}` | 200, with the id of the extension in `Lambda-Extension-Identifier`, and the name, the version and the handler of the function; the account, where Lambda gives it |
| `next` | `GET /2020-01-01/extension/event/next`, with the id | 200, with the event, when there is one: the wait has no bound |
| `init_failed` | `POST /2020-01-01/extension/init/error`, with the id, `Lambda-Extension-Function-Error-Type` and the failure as JSON | 202 |
| `exit_failed` | `POST /2020-01-01/extension/exit/error`, the same way | 202 |

`ExtensionsApi.Live(endpoint, name)` opens one connection when it is provided, to the address
`aws.lambda_runtime.endpoint()` reads from `AWS_LAMBDA_RUNTIME_API`, and speaks HTTP/1.1 on it
as the live layers of `RuntimeApi` do. `name` is the file name of the program in `extensions/`,
which `extension_name()` gives: an empty one, and one with a `/` or a character a header cannot
hold, is refused as `aws.error.INVALID_INPUT` before anything is sent. So are a second
`register`, a `next` or a failure before `register`, and a failure without a type, which Lambda
requires of an extension. Nothing here is bounded in time: an
extension waits for its next event for as long as the function is not invoked.

| Failure | Kind | Code |
|---|---|---|
| Lambda refuses the registration (403 for a name it does not know, or for events it does not give), or any other request | `Service` | `RuntimeApiRefused`, with the status in `aws.Error.status` |
| A registration that is answered without an id, or without the name, the version or the handler of the function; an event that is no JSON, whose `eventType` is neither `INVOKE` nor `SHUTDOWN`, or that lacks a member its type has | `Serialization` | `aws.error.MALFORMED_RESPONSE` |
| `init_failed` after `next` was asked for: nothing is sent | `Config` | `InitOver` (new in 2.0.0) |
| Nothing listens at the endpoint, or the connection breaks | `Transport` | `aws.error.CONNECTION_ERROR` |

An event is read strictly: `deadlineMs` is a number, an `INVOKE` has its `requestId` and its
`invokedFunctionArn`, and a `SHUTDOWN` its `shutdownReason`. What an event of the other type has is
`.None`, and so are the trace header (`tracing.value`, with its type in `tracing_type`) and the id
of the event where Lambda sent none. A member Lambda adds is skipped. `shutdown_reason` is as Lambda
wrote it: `spindown`, `timeout` or `failure`.

`start_extension` tells Lambda of a failure of its body with `init_failed` before `next` was
called, and with `exit_failed` after. `exit_failed` is sent whenever it is called. `ExtensionsApi.Scripted(registration, events)` answers `register` with
`registration`, hands out `events` in order, then says there is no further event, and records
what it was told: `Told.what` is `register`, with the events asked for as `body`, `init-error`
or `exit-error`.

`ExtensionsApi` is for an external extension. A function that registers from inside its own
process, to have time after its answer, uses
[`RuntimeApi.WithExtension`](#internal-extension), new in 1.7.0, which hands over no event.

### Telemetry {#telemetry}

*New in 1.6.0.* The [Lambda Telemetry API](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html), version
`2022-07-01`, and the [Logs API](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-logs-api.html) it supersedes,
version `2020-08-15`. [The guide](/guide/lambda#telemetry) goes through an extension that uses
it.

<<< @/.vitepress/excerpts/lambda-telemetry-service.blood

<<< @/.vitepress/excerpts/lambda-telemetry-received.blood

<<< @/.vitepress/excerpts/lambda-telemetry-subscription.blood

<<< @/.vitepress/excerpts/lambda-telemetry-layers.blood

`TelemetryApi.Live(endpoint, name, options)` gives `ExtensionsApi` and `TelemetryApi` together,
and is provided in place of `ExtensionsApi.Live`: the one task of an extension waits for its
next event and for what Lambda sends in the same wait, on the system's poller (`std.sys.Poll`).
When it is provided it connects to the Runtime API and listens on `options.port`, on every
address of the machine.

| Operation | What `TelemetryApi.Live` does | Lambda's answer |
|---|---|---|
| `subscribe` | `PUT /2022-07-01/telemetry`, with the id of the extension and `{"schemaVersion":...,"types":[...],"buffering":{...},"destination":{"protocol":"HTTP","URI":"http://sandbox.localdomain:PORT"}}` | 200 and `OK`. 202 from a local testing environment, as [AWS documents](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api-reference.html) it. Any status from 200 to 299 is a subscription that was taken; `status` and `body` have what Lambda said, and `said()` the body as text |
| `subscribe_logs` | `PUT /2020-08-15/logs`, the same way, with the schema `2021-03-18` where none is named | The same |
| `receive(wait_ms)` | Takes the deliveries that wait on the listener; with `wait_ms` above 0, waits that long at most for one that is taken, and after one, for as long as another follows within a tenth of a second. A connection that brings no delivery does not end the wait. Gives what came since the last call, a `TelemetryReceived`, and empties the queue | |
| `ExtensionsApi.next` | `GET /2020-01-01/extension/event/next`, and takes the deliveries that come while Lambda has no event | 200, with the event |

A member of `TelemetryBuffering` that is `.None` is left out, and Lambda uses its default; the ranges
are Lambda's to check ([AWS documents](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api-reference.html)
1,000 to 10,000 items, 262,144 to 1,048,576 bytes, 25 to 30,000 ms). A subscription that names no
type fails as `aws.error.INVALID_INPUT` before anything is sent, as does one before `register`.
Lambda's refusal (400 for a subscription it does not accept) is `RuntimeApiRefused`, with the
status in `aws.Error.status` and what Lambda said in the message. Where the system does not say the
port of the listener the subscription fails, and nothing is sent.

`options.port` is 0 for a port the system chooses, or a port of yours; 9001 is refused, and no other, since
[Lambda reserves it](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html). Beside the network and
the poller the layer reads the monotonic clock (`std.sys.Clock`), for the times below.

A delivery is an HTTP `POST` with a JSON list, with a `Content-Length` or in chunks. Each is
answered on a connection that is then closed (`Connection: close`). One request is read from a
connection: a second one written behind it is not read and not answered.

| A delivery | The answer | What becomes of it |
|---|---|---|
| A JSON list of events | 200 | Its events are kept for `receive`, in order. An item that is no event is in `malformed`: one that is no object, lacks `time`, `type` or `record`, or has a `time` that is no instant |
| A body that is no JSON list | 400 | Not kept: `NotAList` |
| Any, when the queue has no room for it | 503 | Not kept: `QueueFull` |
| One that is not whole 5 seconds after its connection was taken, head and body together | 408 | Not kept: `Late` |
| A method other than `POST` and `PUT`, a head that is no HTTP or whose lines end with a line feed alone, two `Content-Length` that differ, or a body of more than 8 MiB | 400 | Not kept: `NotADelivery` |
| One that alone is more than the queue holds | 400 | Not kept: `TooLargeForQueue` |
| One on a connection that could not be prepared for reading | 500 | Not kept: `ListenerFailed` |

*From 2.0.0* whatever was not answered 200 is counted in `refused`, by the reason the table names, with
how often it happened, the bytes that were read and dropped, and what the last one was. An answer that
could not be written is counted as `AnswerNotSent`, and a listener that hands over no connection as
`ListenerFailed`. AWS documents no status for a listener to answer with: these are this library's own.
Up to 1.8.1 nothing told the extension of any of it.

**What Lambda does after an answer that is not 200 is Lambda's.** [AWS
documents](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html) that "Lambda retries to send telemetry
(with backoff) in the absence of a listener, or if the POST request encounters an error", and
not which answers count as an error. So a batch answered 503 or 408 is expected to come again;
this package has not seen Lambda do it: of Lambda's own deliveries it has read
[`platform.report` in the proof on AWS, and nothing else](/guide/lambda#telemetry). A body that is too long is not read before it is answered: a
sender that is still writing it may see its connection closed and not the 400.

**The queue is bounded by memory, not by a number of events.** It holds 16 MiB, counted as the
bytes of the deliveries kept and 96 bytes more for each value in them (an event, a member of a
record, an element of a list), and the room is asked for before a body is read as JSON. That is
sixteen times the largest `maxBytes` a subscription can ask for, and an eighth of the 128 MB that
are [the least memory of a function](https://docs.aws.amazon.com/lambda/latest/dg/configuration-memory.html). A
megabyte of log lines of a kilobyte each counts as about 1.4 MiB, so the queue holds some ten
such deliveries; a megabyte of nothing but small numbers counts as more than the whole queue,
and is refused with 400.

**`receive` is what empties the queue.** An extension that registers for `SHUTDOWN` alone waits
in `next` for as long as the environment lives: it takes deliveries all that time and hands
none over, its queue fills, and what comes after that is answered 503. An extension that takes
telemetry registers for `INVOKE` as well (`ExtensionEvents {}` does), so that it has an event
after which to call `receive`.

**No connection holds an event back.** While `next` waits, a connection that says nothing has
its 5 seconds, and the deliveries behind it wait with it. Once the event of the Extensions API
is there, the connections that wait have a tenth of a second together, which is ample for what
Lambda sent whole, and what is not whole by then is answered 408; `receive(0)` gives them the
same. Sixteen connections at most are served before the Extensions API is looked at again. A
listener that fails to hand over a connection, as in a process that has no file descriptor
left, is counted (`ListenerFailed`), left alone for a tenth of a second and asked again.

<<< @/.vitepress/excerpts/lambda-telemetry-event.blood

<<< @/.vitepress/excerpts/lambda-telemetry-records.blood

`event_type` is the type as Lambda wrote it and `record` what came
with it, so an event of a type AWS adds is handed over as it is. Each function that reads a
record gives nothing for an event of another type. *From 2.0.0* it fails, by the name of the event and
the member, for a record of its type that lacks a member that is required or has one of another type,
where such a member read as empty or 0; `log_line` cannot fail. A member is required where the schema
reference, the OpenAPI documents it links and the examples of AWS's pages all have it, and an `Option`
otherwise. They cover the types of [AWS's schema
reference](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-schema-reference.html) and those of the Logs API:

| `event_type` | Read by | The record |
|---|---|---|
| `platform.initStart` | `init_start` | `TelemetryInitStart` |
| `platform.initRuntimeDone` | `init_runtime_done` | `TelemetryInitRuntimeDone` |
| `platform.initReport` | `init_report` | `TelemetryInitReport` |
| `platform.restoreStart` | `restore_start` | `TelemetryRestoreStart` |
| `platform.restoreRuntimeDone` | `restore_runtime_done` | `TelemetryRestoreRuntimeDone` |
| `platform.restoreReport` | `restore_report` | `TelemetryRestoreReport` |
| `platform.start` | `start` | `TelemetryStart` |
| `platform.runtimeDone` | `runtime_done` | `TelemetryRuntimeDone` |
| `platform.report` | `report` | `TelemetryReport` |
| `platform.end` of the Logs API | `end` | `TelemetryEnd` |
| `platform.extension` | `extension_state` | `TelemetryExtensionState` |
| `platform.telemetrySubscription`; `platform.logsSubscription` of the Logs API | `subscription_state` | `TelemetrySubscriptionState` |
| `platform.logsDropped` | `logs_dropped` | `TelemetryDropped` |
| `function`, `extension`; `platform.fault` of the Logs API | `log_line` | The text, or the JSON of a line of a function whose log format is JSON |

### Telemetry over TCP {#telemetry-tcp}

*New in 1.7.0.* `TelemetryOptions.protocol` is `.Http` unless it is set; with `.Tcp` the
subscription names a port and no address, and Lambda writes its events on one connection to
it, each as one line of JSON.

<<< @/.vitepress/excerpts/lambda-telemetry-protocol.blood

| | Over HTTP | Over TCP |
|---|---|---|
| The destination in the subscription | `{"protocol":"HTTP","URI":"http://HOST:PORT"}` | `{"protocol":"TCP","port":PORT}`; `options.host` is not sent |
| `TelemetrySubscribed.destination` | `http://HOST:PORT` | `tcp://localhost:PORT`, which is this package's way to write it and nothing Lambda says |
| `options.port` | 0, or any port but 9001 | The same (*from 2.0.0*: a port under 1025 was refused before, and is now Lambda's to refuse) |
| What Lambda sends | A `POST` with a JSON list for each batch, each on a connection of its own | Lines of JSON, one event a line, on a connection that stays open |
| What the extension answers | 200, 503, 408, 400 or 500 | Nothing: there is no answer on a stream |

Where this comes from: [AWS's page on the Telemetry
API](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api.html) names the protocol and
the format, "Lambda delivers telemetry to a TCP port in Newline delimited JSON (NDJSON)
format", and [its reference](https://docs.aws.amazon.com/lambda/latest/dg/telemetry-api-reference.html)
lists `"TCP"` beside `"HTTP"` and shows a destination for `HTTP` only. The destination with a
port is what the [schema AWS publishes for the request of the Logs
API](https://docs.aws.amazon.com/lambda/latest/dg/samples/logs-api-request.zip) declares for
TCP, with `port` from 1025 to 65535, and what [AWS's
emulator](https://github.com/aws/aws-lambda-runtime-interface-emulator) reads for the
Telemetry API in the part of its source that serves it
(`internal/lambda-managed-instances/aws-lambda-rie/internal/telemetry`), which also dials
`127.0.0.1:PORT` once and writes each event followed by a line feed. The released emulator
(1.38) does not serve the Telemetry API, so none of this has run against it.

What bounds a stream:

| | The bound |
|---|---|
| A line | 1,048,576 bytes, the most Lambda buffers (`maxBytes`), exactly: a line of that many bytes is an event, and one of a byte more is not, however the reads cut it. A longer one is dropped up to its line feed and counted (`LineTooLong`), and the line after it is read as an event again. Of a line that never ends, no more than that and one read of 65,536 bytes is kept at a time |
| A line that is empty, or ends in a carriage return and a line feed | Passed over; read without the carriage return |
| A line that is no event | In `malformed`, with its bytes, as an item of a delivery over HTTP is |
| The queue | The same 16 MiB, counted the same way. A line it has no room for stays in its stream, and the stream is not read until `receive` made room, so Lambda finds the connection full: that is the one thing a stream can say. A line that alone is more than the queue ever holds is dropped and counted (`TooLargeForQueue`) |
| Streams | Four are read at a time. *From 2.0.0* a fifth connection is closed and counted (`TooManyStreams`). Before, one of the four was closed for it, which could be Lambda's own |
| A stream that fails | Closed and counted (`StreamFailed`) |
| A stream that says nothing | Kept open, for as long as its other side keeps it: Lambda writes when it has events. It holds nothing back and costs one file descriptor |
| Bytes that are no whole line | Never end a wait, of `next` or of `receive(wait_ms)`. `receive` waits for a whole line as it waits for a delivery, and after one, for as long as another follows within a tenth of a second |
| When the event of the Extensions API is there | The streams are read for a tenth of a second at most before it is handed over, as the connections of deliveries are |
| What stands behind the last line feed when a stream ends | Dropped and counted with its bytes (`PartialLine`): it is no event. Whole lines of that stream that wait for room in the queue are kept, and taken once there is room |

**Nothing is acknowledged.** A line this layer drops is gone, and Lambda is not told, only the extension, in `refused`; an
extension that ends with lines in its queue has lost them. That is the protocol, and why AWS
recommends HTTP.

`TelemetryApi.Scripted(batches)` hands out one `TelemetryReceived` for each `receive`, whatever the wait asked
for, answers a subscription as Lambda answers one it takes, and records it:
`TelemetryRecorded.subscriptions()` gives each as a `Told` whose `what` is `subscribe` or
`subscribe-logs` and whose `body` is the subscription as JSON.

What is not there: a delivery over anything but the one listener of the layer, and both
protocols at once. Lambda's emulator takes a subscription and sends nothing, so the reading of
a delivery, and of a stream, is tested against a server of the tests alone
([limits](/project/limits#not-verified)).

## The environment {#environment}

[Environment variables](/reference/environment#lambda) lists what the package reads. It sets
nothing.
