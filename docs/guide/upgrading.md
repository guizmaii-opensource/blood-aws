---
title: Upgrading
description: What a program has to change to move to each release of blood-aws, the most recent first - 2.2.0, 2.1.0, 2.0.0, every release of 1.x, and the move from 0.7.0 to 1.0.0 - and what behaves differently without a line changing.
---

# Upgrading

The most recent version comes first. Find the section of the version you are on, and read from
there up to the top.

| Move | What you have to change |
|---|---|
| [From 2.1.0 to 2.2.0](#to-2-2-0) | The version of Blood, to 0.0.30. [Two things behave differently](#behaviour-2-2-0) |
| [From 2.0.0 to 2.1.0](#to-2-1-0) | The version of Blood, to 0.0.29. Your code, only if it uses [what Blood 0.0.29 changes](#blood-2-1-0) or if you generate the client of Amazon Connect. [Seven things behave differently](#behaviour-2-1-0) |
| [From 1.x to 2.0.0](#to-2-0-0) | Your code. This is a major version, and clients you generated must be generated again |
| [From 1.8.0 to 1.8.1](#to-1-8-1) | The version of Blood, to 0.0.28 |
| [From 1.7.1 to 1.8.0](#to-1-8-0) | The version of Blood, to 0.0.27, and [three things](#telemetry-1-8-0) in a project with telemetry |
| [From 1.7.0 to 1.7.1](#to-1-7-1) | Nothing. [Six things behave differently](#behaviour-1-7-1) |
| [From 1.6.0 to 1.7.0](#to-1-7-0) | The version of Blood, to 0.0.26, and [some lines](#otlp-1-7-0) in a program that sends metrics with `aws.otlp`. [One script was removed](#behaviour-1-7-0) |
| [From 1.5.0 to 1.6.0](#to-1-6-0) | Nothing |
| [From 1.4.0 to 1.5.0](#to-1-5-0) | Nothing. [Two things behave differently](#behaviour-1-5-0) |
| [From 1.3.0 to 1.4.0](#to-1-4-0) | Nothing. [Three things behave differently](#behaviour-1-4-0) |
| [From 1.2.0 to 1.3.0](#to-1-3-0) | Nothing |
| [From 1.1.0 to 1.2.0](#to-1-2-0) | The version of Blood, to 0.0.25 |
| [From 1.0.0 to 1.1.0](#to-1-1-0) | Nothing |
| [From 0.7.0 to 1.0.0](#to-1-0-0) | Your code and your tests |
| [From a release before 0.7.0](#before-0-7) | Your code, before the move to 1.0.0 |

## From 2.1.0 to 2.2.0 {#to-2-2-0}

2.2.0 adds one field to the API Gateway events, and makes one decoding rule of the Amazon DocumentDB
events stricter. It also updates the AWS models, and moves the library from Blood 0.0.29 to Blood 0.0.30.
A correct program on 2.1.0 compiles without changes to its code: <SourceLink path="api/surface.txt" />
gained one line, and no existing line changed.

1. Install Blood 0.0.30.
2. In `package.blood`, change `v2.1.0` to `v2.2.0` for every blood-aws package.
3. Run:

```sh
blood toolchain use 0.0.30
blood pkg update
blood check
```

4. Read [What behaves differently](#behaviour-2-2-0). The compiler does not report these changes.

You do not need to generate your own clients again. You do not need to reinstall the CRT if you have the
one from 1.7.0 or later: `aws/crt/shim.c` and the pinned versions did not change.

**The code of 2.2.0 has been run on AWS, with Blood 0.0.30.** Sixteen of the seventeen parts of
[the proof](/project/aws-proof#ran-2-2-0) passed, all but `refresh`, which was not run. The `app` part passed
only after one of its checks was changed to send more messages. No part tests the two event changes of 2.2.0:
they are tested offline only.

### What Blood 0.0.30 changes {#blood-2-2-0}

Blood 0.0.30 does not change the public declarations of its standard library or of its packages. No
source of blood-aws changed for it, except the Blood version that `baws` prints. Two changes can affect
your project:

| If | What to do |
|---|---|
| You build for Linux or macOS on arm64 | Install Clang 18 or newer, or Apple Clang 17 or newer. Blood 0.0.29 accepted Clang 16. Nothing changes on x86-64 |
| Your code assigns a new value to a borrowed variable while a borrow taken from it is still in use, or returns a `view` of one | Blood 0.0.30 refuses it. Bind the new value to another variable, or `.clone()` the value |

Blood 0.0.30 also refuses a project that is still pinned to an older Blood, until you run
`blood toolchain use 0.0.30`: [Moving your project to Blood 0.0.30](/guide/your-project#blood-0-0-30).

### What behaves differently {#behaviour-2-2-0}

| What | 2.1.0 | 2.2.0 |
|---|---|---|
| A DocumentDB change whose `operationType` is `update`, with `updateDescription` missing or `null` | The event was decoded, and `update_description` was `.None` | The event fails with `InvalidEvent`. Every other operation still decodes without it |
| An API Gateway proxy event (REST API, or payload format 1.0) with a top-level `version` that is not a string, or that appears twice | The member was ignored | The event fails with `InvalidEvent`. A missing or `null` `version` is `.None` |

**Why `updateDescription` is required.** The AWS API reference says that both values of `FullDocument`
send the changes of an update. All five update examples in the Amazon DocumentDB guide contain the field,
and the AWS Lambda runtime for Rust requires it. No AWS page says that the field is always present. If a
function of yours receives an update without it, please open an issue with the event.

An event you wrote by hand for a test can fail now, if it is an update without `updateDescription`.

### The AWS models {#models-2-2-0}

2.2.0 uses the AWS models of 30 December 2026, commit `88ab1a994561feb7bb5b19a15c159646b392e552`. 2.1.0
used those of 29 December. There are still 458 services, and 20,867 operations instead of 20,866. Four
models changed: Bedrock AgentCore Control, Amazon Connect, EMR Containers and SageMaker. None of them
belongs to a checked-in client. The update adds 22 declarations, and changes or removes none.

### What is new {#new-2-2-0}

- **`ApiGatewayProxyRequest.version`** contains the payload format of an HTTP API, `"1.0"`. It is `.None`
  for a REST API: [What 2.2.0 adds to an event](/guide/lambda#events-2-2-0).

## From 2.0.0 to 2.1.0 {#to-2-1-0}

2.1.0 adds fields and structures to the AWS Lambda events, and new functions for retries and dates. It
also updates the AWS models, and moves the library from Blood 0.0.28 to Blood 0.0.29. Most programs on
2.0.0 compile without changes to their code: <SourceLink path="api/surface.txt" /> gained lines, and no
existing line changed. There are two exceptions: a program that uses
[what Blood 0.0.29 changes](#blood-2-1-0), and a program that generates its Amazon Connect client again
([The AWS models](#models-2-1-0)).

1. Install Blood 0.0.29.
2. In `package.blood`, change `v2.0.0` to `v2.1.0` for every blood-aws package.
3. Run:

```sh
blood toolchain use 0.0.29
blood pkg update
blood check
```

4. Read [What behaves differently](#behaviour-2-1-0). The compiler does not report these changes.

You do not need to generate your own clients again: clients generated by 2.0.0 compile against 2.1.0. You
do not need to reinstall the CRT if you have the one from 1.7.0 or later: `aws/crt/shim.c` and the pinned
versions did not change.

**The code of 2.1.0 has been run on AWS, with Blood 0.0.28 and with Blood 0.0.29.** Sixteen of the
seventeen parts of [the proof](/project/aws-proof#ran-2-1-0) passed, all but `refresh`, which was not run.
With Blood 0.0.29, the `telemetry` part failed once, for a cause that is not known, and then passed in five
runs in a row. No part tests what 2.1.0 adds: that is tested offline only.

### What Blood 0.0.29 changes {#blood-2-1-0}

blood-aws needed few changes for Blood 0.0.29. Your own code needs one only if it uses one of these parts
of Blood:

| If your code uses | What to do |
|---|---|
| `metrics.Registry.with_prefix(p)` | It was removed. Write `metrics.Registry.with_config(metrics.Registry.Config { prefix: .Some(p) })`. An empty prefix now fails: for no prefix, leave `prefix` out |
| `metrics.Registry.with_const_labels(labels)`, or `with_config(prefix, labels)` | Both are now `metrics.Registry.with_config(metrics.Registry.Config { prefix: ..., const_labels: ... })` |
| A `match` that lists every variant of `otel.AttrValue` | Add an arm for the new variant, `.AnyArray(items)`. Its items are `otel.AttrValue` too |
| `export_timeout_ms` of `otel.BatchConfig` | It was removed, and had no effect. Set the timeout in `otel.http.Config` or `otel.grpc.Config` |
| `otel.http.LogSink.Config` | `service_name` was replaced by `resource`, and `from_env()` takes no argument. The default service name is now `unknown_service`; it was `blood` |
| `std.sys.Poller` | It can no longer be cloned. Move it instead |

Upgrade Blood and blood-aws together. `aws.otlp` 2.0.0 has no arm for `.AnyArray`, so it does not compile
with Blood 0.0.29. Blood 0.0.29 also refuses a project that is still pinned to an older Blood, until you run
`blood toolchain use 0.0.29`: [Moving your project to Blood 0.0.29](/guide/your-project#blood-0-0-29).

### What behaves differently {#behaviour-2-1-0}

| What | 2.0.0 | 2.1.0 |
|---|---|---|
| A Lambda event with a date before 1677-09-21 or after 2262-04-11 | The date was replaced by the nearest one a timestamp can hold | The event fails with `InvalidEvent` |
| An API Gateway event with an incomplete client certificate, for example without its serial number | The certificate was ignored | The event fails with `InvalidEvent` |
| `AWS_SIGV4A_SIGNING_REGION_SET` with spaces or an empty name, such as `us-east-1, eu-west-1` | `InvalidRegion` | The spaces and the empty names are ignored, as in the AWS SDK for Java |
| A `tracestate` header that `TraceParent.from_headers` refuses | It was dropped, and nothing recorded it | It is still dropped. `TraceParent.refused_tracestate` contains it, and the span has the attribute `blood_aws.tracestate.discarded` |
| A call made while the clock is before 1970, with `aws.otel.Tracing` | The span started in 1970 | [There is no span](/guide/telemetry#otel-span). The call itself does not change |
| A collector response with a negative `rejectedDataPoints`, in the metrics exporter | `Exported.rejected` contained the negative number | The export fails, in protobuf and in JSON |
| An `Interval` of 0 or less from X-Ray, in the sampler | The sampler waited one second | The sampler ignores it and waits ten seconds, unless another rule has a valid interval. `Refreshed.refused_interval` names the rule |

The client certificate is one case of a general rule: 2.0.0 ignored the event fields that 2.1.0 adds, and
2.1.0 decodes them with [the same strict rules as every other field](/reference/lambda-runtime#events). An
event you wrote by hand for a test can therefore fail now, if one of these fields has the wrong type or
lacks a required value.

### The AWS models {#models-2-1-0}

2.1.0 uses the AWS models of 29 December 2026, commit `001b8a0b7536dd0d3d64bc9c0eb0197d04968dec`. 2.0.0
used those of 28 December. There are still 458 services and 20,866 operations. Seven models changed, and
none of them belongs to a checked-in client.

The update adds 32 declarations and changes two, both in Amazon Connect:

```text
required member became optional: aws.connect.GetMetricDataV2Request.end_time: std.time.Timestamp
required member became optional: aws.connect.GetMetricDataV2Request.start_time: std.time.Timestamp
```

This affects you only if you generate the `aws.connect` client again. In that case, change
`start_time: t` to `start_time: .Some(t)`, and do the same for `end_time`. A client that is already in your
project does not change.

### What is new {#new-2-1-0}

- **API Gateway client certificates** are available in both payload formats, for an API with mutual TLS:
  [What 2.1.0 adds to an event](/guide/lambda#events-2-1-0).
- **`EventBridgeEvent.replay_name`** contains the name of the replay that sent the event.
- **Amazon S3 notifications** now include the data S3 sends for restores, S3 Intelligent-Tiering,
  lifecycle transitions, replication, object retention, multipart uploads and annotations.
- **Tumbling windows** are supported for Kinesis and DynamoDB Streams:
  [Tumbling windows](/guide/lambda#windows).
- **`aws.RetryPolicy.dynamodb()`** returns the retry policy that the AWS SDK for Java uses for DynamoDB:
  [The policy of DynamoDB](/guide/retries-logging#dynamodb-policy). The default, `aws.RetryPolicy {}`, did
  not change.
- **`aws.RetryMode.from_env()`** reads `AWS_RETRY_MODE`, and **`aws.RetryPolicy.from_env_or(policy)`** reads
  `AWS_MAX_ATTEMPTS`: [From the environment](/guide/retries-logging#retry-environment).
- **`aws.Call.Retry.InMode(mode, policy)`** is a retry layer whose mode, standard or adaptive, is chosen at
  run time.
- **`aws.from_epoch_seconds_checked(seconds)`** returns `.None` for a date that a timestamp cannot hold.

## From 1.x to 2.0.0 {#to-2-0-0}

The library makes nothing up any more: a value that is missing or wrong is told to the program or
fails by name, and no default, no guess and no silence stands in for it. What it does follows a
source, the AWS SDK for Java v2 for the calls to AWS, and Powertools for AWS Lambda, then the Lambda
runtime for Rust, for a function; where it differs from them on purpose, the page of the feature says so.

This is a major version, so it breaks programs. The compiler finds the lines of the first list. The
second list compiles unchanged and behaves differently: read it.

1. Write `v2.0.0` in `package.blood`, in the line of every package of blood-aws. The Blood is that of
   1.8.1, 0.0.28; from an earlier release, [move to it first](/guide/your-project#blood-0-0-28).
2. Generate the clients in your project again, with the `baws` of 2.0.0: what a generator of 1.x
   wrote does not compile against this runtime.
3. Fetch, and change what the compiler names.

```sh
blood pkg lock
baws add kinesis          # each client of your own
blood check
```

`aws/crt/shim.c` and the pins of the CRT did not change: an installed CRT of 1.7.0 or later serves a
program on 2.0.0.

### What no longer compiles {#compile-2-0-0}

**Generated clients.** [Defaults of the models](/project/limits#defaults) has the rules.

| 1.x | 2.0.0 | What to do |
|---|---|---|
| A required member of an answer is a plain value, `""`, 0 or 1970 when the service left it out | Every member of an answer is an `Option`, lists and maps included | Say what happens without it: `let .Some(id) = answer.message_id else { ... }`, or `answer.messages ?? []` |
| A required member of a request may be left out of a literal, and is then sent as `""` or 0 | It has no initial value | Name it. `""`, 0 and `false` are sent as they are |
| `X.default()` of a request with a required member | The structure derives no `Default` | Write the literal |
| `aws.s3.Tag { key: "a", value: "b" }`, a structure that is both sent and answered | `aws.s3.Tag { key: .Some("a"), value: .Some("b") }` | Wrap each member. One that is left out is not sent, and the service refuses it |
| A union inside an answer, `if block.delta is .Text(t)` | `if block.delta is .Some(.Text(t))` | One pattern more |

Reading an answer:

```blood
let answer = aws.sqs.Sqs.receive_message(aws.sqs.ReceiveMessageRequest { queue_url: queue.clone() })?
for message in answer.messages ?? [] {
    let .Some(body) = message.body else { continue }
    std.sys.Stdio.eprintln(body)
}
```

**Errors.** The 17 constants of `aws.error` that named a status are gone: `NOT_FOUND`, `FORBIDDEN`,
`CONFLICT`, `PRECONDITION_FAILED`, `NOT_MODIFIED`, `TOO_MANY_REQUESTS`, `SERVICE_UNAVAILABLE` and the
others, and `UNKNOWN_ERROR`. The members of `error.Modeled` are all `Option`.

| 1.x | 2.0.0 |
|---|---|
| `e.is(aws.error.NOT_FOUND)` | `e.kind == .Service && e.status == 404` |
| The same, after `head_object` | `e.is(aws.s3.error.NO_SUCH_KEY)` |

**Retries.** `aws.RETRY_COST_TRANSPORT` is gone: a retry after a failed connection costs what any other
does.

**Event streams.** `aws.EventHeader.from_header` and `aws.Payload.from_payload` fail with `aws.Error`.
Only a program with an `impl` of its own meets that.

**Lambda.**

| 1.x | 2.0.0 |
|---|---|
| Members of an event that may be missing are `""`, 0, `false` or empty | They are `Option`: [the events](/reference/lambda-runtime#events) say which |
| `Context.invoked_function_arn`, `trace_id`, `client_context`, `cognito_identity` and `tenant_id` are texts, empty when not sent | `Option<str>` |
| `Function.from_env()` and its fields, empty or 0 when not set | It fails for a memory that is no number, so it is `Function.from_env()?`, and every field is an `Option` |
| `extension_name()` | `extension_name()?` |
| `ExtensionEvent.request_id`, `invoked_function_arn`, `trace_id` and `shutdown_reason` are texts | `Option<str>`; `event_type` has no default |
| `Registration {}` in a test | It needs `extension_id`, `function_name`, `function_version` and `handler` |
| `user_attributes` of the custom message, custom sender and post confirmation requests of Cognito is a `Map<str, str>` | A `Map<str, std.json.Value>` |
| `DocumentDbChange.changed_at` and `RabbitMqBasicProperties.header_text` | They fail: add `?` |

**The manifest of a function.** `aws.lambda_runtime` asks for `.Stdio` too, for
[the lines it writes to the log](/guide/lambda#logs). Add it to the package's `caps` in
`package.blood`, where 1.x has `[.Clock, .Env, .Random, .Net, .Process]`:

```blood
caps: [.Clock, .Env, .Random, .Net, .Process, .Stdio]
```

`run`, `run_raw`, `run_then`, `run_raw_then`, `run_streaming` and `run_streaming_raw`, and the layers
`RuntimeApi.Live`, `Live.Bounded`, `Graceful` and `Graceful.With`, need `std.sys.Stdio`. A function of
yours that states its `needs` and calls one of them adds it, and a test that runs one provides
`std.sys.Stdio.Capture`.

**What a function answers.** No answer has a default for a member its service requires, and a word the
service reads is an enum. None of them derives `Default`.

| 1.x | 2.0.0 |
|---|---|
| `StreamedHttpHead {}` was a 200 | `StreamedHttpHead { status_code: 200 }` |
| `StreamedHttpHead { headers, cookies: ["a=1"], .. }` | `headers: .Some(headers), cookies: .Some(["a=1"])` |
| `ApiGatewayProxyResponse { is_base64_encoded: true, .. }`, and that of `ApiGatewayV2HttpResponse` | `is_base64_encoded: .Some(true)`. On the requests it is an `Option` to read |
| `AlbTargetGroupResponse` without `is_base64_encoded` | `is_base64_encoded: false`, which the load balancer requires |
| `request.answer("SUCCESS", id)` for CloudFormation | `request.answer(.Success {}, id)?` |
| `request.answer("FAILED", id)`, then `reason: .Some("why")` | `request.answer(.Failed("why"), id)?` |
| `CloudFormationCustomResourceResponse.status` and `reason`; `no_echo: true` | `outcome`; `no_echo: .Some(true)` |
| `FirehoseResponseRecord { result: "Ok", .. }` | `result: .Ok`, or `.Dropped`, `.ProcessingFailed` |
| `FirehoseOtfMetadata { operation: "insert", .. }` | `operation: .Some(.Insert)`; the names of the database and the table are required |
| `S3BatchJobResult { result_code: "Succeeded", result_string: "", .. }` | `result_code: .Succeeded`, and `result_string` left out or `.Some(text)` |
| `S3BatchJobResponse { treat_missing_keys_as: "PermanentFailure", .. }` | `treat_missing_keys_as: .Some(.PermanentFailure)` |
| `SesDisposition { disposition: "STOP_RULE" }` | `disposition: .StopRule`, or `.Continue`, `.StopRuleSet` |
| `IotCustomAuthorizerResponse {}`, `IotPreProvisioningHookResponse {}` | `is_authenticated`, `principal_id` and `policy_documents`, and `allow_provisioning`, are named |
| `SqsBatchResponse.default()` and those of Kinesis and DynamoDB Streams | `SqsBatchResponse { batch_item_failures: [] }` |

**The Telemetry API of Lambda.** [Telemetry](/guide/lambda#telemetry) has it in full.

| 1.x | 2.0.0 |
|---|---|
| The handler of `run_telemetry_extension` takes a `Vec<TelemetryEvent>`, and `TelemetryApi.receive` gives one | A `TelemetryReceived`: read `telemetry.events`, and look at `telemetry.malformed` and `telemetry.refused`, or at `telemetry.is_whole()` |
| `TelemetryApi.Scripted([[event]])` | `TelemetryApi.Scripted([TelemetryReceived { events: [event] }])` |
| `subscribed.delivers`, false for a 202 | `subscribed.status == 200` |
| `subscribed.said`, a text | `subscribed.said()`, an `Option<str>`; the bytes are `subscribed.body` |
| `e.report()` and the other readers of a record give an `Option` | They fail as well: `e.report()?`. `e.log_line()` is as it was |
| `TelemetryInvocation`, `TelemetryPhase`, `TelemetryMetrics` | One structure for each type of event, with the members AWS's schema gives it: `TelemetryStart`, `TelemetryRuntimeDone`, `TelemetryReport`, `TelemetryEnd`, `TelemetryInitRuntimeDone`, `TelemetryInitReport`, `TelemetryRestoreStart`, `TelemetryRestoreRuntimeDone`, `TelemetryRestoreReport`, and `TelemetryRuntimeDoneMetrics` and `TelemetryReportMetrics` |
| `trace_id` and `span_id` of a record | `tracing`, an `Option<TelemetryTracing>`, whose `trace_parent()` reads it |
| `metrics.max_memory_used_mb`, 0 when not sent | An `Option`, as is every member the schema may leave out |
| The numbers of `TelemetryDropped` are `i64` | `u64` |
| `TelemetryBuffering { max_items: 1000 }`, 0 for Lambda's default | `max_items: .Some(1000)`, `.None` for Lambda's default |
| `TelemetrySubscription { schema_version: "2022-12-13" }` | `schema_version: .Some("2022-12-13")` |
| `TelemetryEvent.of(...)`, `TelemetryEvent.batch(...)` | They fail: add `?` |

Reading a report:

```blood
fn told(event: ExtensionEvent, telemetry: TelemetryReceived) needs { std.sys.Stdio } fails { aws.Error } {
    for e in telemetry.events {
        if e.report()? is .Some(report) {
            std.sys.Stdio.eprintln("${report.request_id}: ${report.metrics.duration_ms} ms")
        }
    }
    for lost in telemetry.refused {
        std.sys.Stdio.eprintln("not taken, ${lost.times} times: ${lost.last}")
    }
}
```

**Metrics over OTLP.**

| 1.x | 2.0.0 |
|---|---|
| `aws.otlp.unit_of(name)`, and a unit read from `_seconds` and `_bytes` | Gone. Name the units: `units: aws.metrics.units()` in the `Exporter`, or a `Map` of your own by the name of the metric |
| `Exporter.new(...)`, `encode_json(...)`, `encode_json_points(...)` | They fail with `otel.Error`: add `?` |
| `Exported.rejected` is a `u64` | An `i64`, the number the collector sent (from 2.1.0, never negative) |

**The sampler of X-Ray**, which is [outside the promise](/project/compatibility#xray-sampler).
`Sampler.decide(request)` fails with `aws.Error`: `Sampler.decide(request)?`.

### What behaves differently {#behaviour-2-0-0}

None of these is a compile error.

**Generated clients**

- A default the model gives a member is neither sent nor read into an answer. Name a value you relied on.
- `find_header`, on a response, passes over a header that is not UTF-8, where it gave a changed text. `aws.header_text` fails
  for it.

**Errors.** [Errors](/guide/errors) has each.

| | 1.x | 2.0.0 |
|---|---|---|
| An error response without a code | `e.code` was a name made from the status, `NotFound`, or `UnknownError` | `e.code` is empty. Ask `e.status`, or `e.has_code()`. A `match` on the texts `"NotFound"` and the others no longer matches: this compiles, and is the one to search for |
| 404 to `HeadObject` and to `HeadBucket` | `NotFound` | `NoSuchKey` and `NoSuchBucket` |
| An error document behind a status of 200 | A failure for every restXml service | A failure for Amazon S3 alone |
| Which errors are `retryable` | A list of this library's | The lists of the AWS SDK for Java: [What is retried](/guide/errors#retryable-errors) |

**Retries and pages.** [Retries and logging](/guide/retries-logging) and
[Pagination](/guide/pagination-concurrency) have each.

| | 1.x | 2.0.0 |
|---|---|---|
| The first pause of `aws.Call.Retry` | Under 500 ms | Under 50 ms, or under a second after a throttling error. `aws.RetryPolicy { base_delay_ms: 500, throttled_base_delay_ms: 500 }` has the old ones |
| The first pause of `aws.Call.Retry.Simple` | 250 to 500 ms | 25 to 50 ms. `base_delay_ms: 500` has the old ones |
| What a retry takes of the quota of 500 | 5, or 10 after a failed connection; what is left when that is less | 14, or 5 after a throttling error; no retry when less is left |
| The pause a service asks for | `Retry-After`, up to `max_delay_ms` | `x-amz-retry-after`, up to five seconds more than the pause that was due |
| A policy with a zero in it | Read as something else | Fails as `InvalidRetryPolicy`; `quota: 0` still means no quota |
| No random bytes | The clock stood in | Fails as `NoRandomBytes` |
| Kinesis `SubscribeToShard` | Sent again | Not sent again |
| A page token that comes back as it was sent | The pages ended | Fails as `PageTokenRepeated` |
| A flag that says there is no more | `IsTruncated`, wherever it stands | The flags of [the operations Java pages by one](/guide/pagination-concurrency#pages) |

**Amazon S3 and signing.** [Amazon S3](/guide/s3) and [Where a call goes](/guide/endpoints).

| | 1.x | 2.0.0 |
|---|---|---|
| A bucket with an `endpoint_url` | In the path | In the host name, unless the host is an IP address. For an emulator or a proxy that is reached by a name: `s3_addressing_style: .Path` |
| `put_object_upload` over plain HTTP | Sent unsigned | Refused as `InvalidRequest`: use HTTPS, or give `aws.BodyOptions.sha256` |
| An answer that states only a checksum this client cannot compute | Handed over unchecked | Fails as `ChecksumNotVerified`. `response_checksums: .WhenRequired` reads it unchecked |
| S3 on Outposts, through `aws.crt` | Signed with SigV4 | Signed with SigV4A, which its endpoint names first |
| A SigV4A call with no region from the settings or the endpoint | Signed for `*` | Fails as `InvalidRegion` |

**Configuration switches.** `AWS_USE_FIPS_ENDPOINT`, `AWS_USE_DUALSTACK_ENDPOINT` and
[the three of Amazon S3](/reference/environment) take `true` or `false`, in any case. Anything else, the
empty text included, fails `aws.Config.from_env()` as `InvalidFlag`, where it was read as `false`. Unset
the variable or write `false`. `aws.bearer_token_from_env` reads
`AWS_BEARER_TOKEN_BEDROCK` and no other: a token of another service is read with `std.sys.Env`.

**Event streams.** An event this client does not know comes out of `next()` as `.Unknown(member)`, with
its name, where it was passed over. A `match` that ends in `_` takes it. A message that does not say
what it is fails as `MalformedEvent`.

**Dates and text**

- A date a service sends beyond 1677 or 2262, `9999-12-31` for one, fails the call as
  `MalformedResponse`, where it was read as the end of the range. A test of `aws.is_far_future` on an
  answer is never true any more.
- Bytes that are not UTF-8 in a text payload, the text of an event or credentials fail, where they were
  replaced.

**Lambda events**

- An event without a member its structure requires, or with one of another type, fails its invocation
  as `InvalidEvent`, where it was read as empty. An event a test wrote by hand with three members needs
  the others: the message names the first that is missing.
- Nothing is converted: no number from a text, no `1.0` for an integer, no text in place of base64.
- An event type of your own is read once by `std.json.decode`. A member that may be missing or `null`
  has to be an `Option` in it.
- `SqsMessage.sns_message()` gives a message only for a body whose `Type` is `Notification`.

**Lambda runtime and extensions**

- `init_failed` after the first invocation was asked for fails as `InitOver`.
- `Graceful` fails as `NoSignalWatcher` where it cannot watch for the signal, in place of serving
  without.
- An answer, a stream or a report of a failure that Lambda refuses is
  [a line in the log](/reference/lambda-runtime#refused), and the function goes on. Nothing more is sent
  for that invocation: the errors `Function.ResponseSizeTooLarge` and `ResponseRefused`, which a 413 and
  the other refusals were reported as, are gone, so an alarm on one of them looks for the line now. Only
  the status 500 ends the function, where any status outside 400 to 499 did.
- The header `Lambda-Runtime-Function-Error-Type` says `unhandled`, `Runtime.InitError` or, in a trailer,
  `Runtime.StreamError`. The type of your failure is in the body, `errorType`, as before.
- A failure that has no type sends none, and `stackTrace` is left out when there is none. An extension
  that reports a failure without a type, or with one that is no value of a header, fails as
  `InvalidInput`.
- An invocation that comes without its id or its deadline fails `next`, and with it the function. One
  with an empty body fails as `InvalidEvent`, for `run_raw` too, and the function goes on. An answer of
  204 to `next` is asked again.
- An event of an extension of a kind this runtime does not know is refused.

**The Telemetry API of Lambda**

- What the listener does not take is counted and handed over in `TelemetryReceived.refused`: a delivery
  the queue had no room for, one that came too late, a line that was too long, a connection that broke.
- A body that is no JSON list is answered 400, where it was kept as one event of no type. An item of a list
  that is no event is in `malformed`.
- Over TCP a fifth connection is closed and counted, where one of the four was closed for it. A port under
  1025 is no longer refused here, but left to Lambda.
- A record that lacks a member the schema requires fails when it is read, where the member was empty or 0.

**Telemetry**

- The event of a try is `blood_aws.attempt`, with `blood_aws.attempt.number`, from 1, and
  `blood_aws.attempt.paused_ms`. They were `aws.attempt`, `http.request.resend_count`, from 0, and
  `aws.attempt.paused_ms`: change the queries and the dashboards that name them.
- The span of a call whose `tracestate` was dropped has `blood_aws.tracestate.discarded`.
- A metric whose unit is not named in `Exporter.units` is sent without one, `aws_call_duration_seconds`
  included.
- A `Retry-After` of a collector that is longer than `max_backoff`, or is no number of seconds, fails the
  export, where it was cut or passed over.
- The sampler of AWS X-Ray gives a quota by the second of the clock, borrows one request a second again
  when a quota has ended, leaves out a rule X-Ray sent in part and names it in `Refreshed.left_out`, and
  [fails where it made up a name](/guide/telemetry#xray-sampling-differs).

## From 1.8.0 to 1.8.1 {#to-1-8-1}

1.8.1 is 1.8.0 on Blood 0.0.28, and nothing else. It is a patch release because Blood 0.0.28
asks nothing of a program's source or of its manifest:
[When Blood moves](/project/compatibility#blood). No line of code changed for it, comments
aside, and <SourceLink path="api/surface.txt" /> is the file of 1.7.1: no public declaration
was added, changed or removed. 1.7.0 remains the last feature release that is planned.

1. Install Blood 0.0.28, and give the project its pin.
2. Write `v1.8.1` where `package.blood` says `v1.8.0`, in the line of every package of blood-aws.
3. Fetch, and check.

```sh
blood toolchain use 0.0.28
blood pkg update
blood check
```

`blood pkg update` and not `blood pkg lock`: Blood's own packages, where a project has some,
move to the tag of the new compiler, and `blood check` refuses the lock file until they
have. That is all, for a project with telemetry too: its manifest, its grants and its
program stay as 1.8.0 has them.

There is no hurry. 1.8.0 was tried on Blood 0.0.28 as it is published: a new project there
fetches the tag `v1.8.0`, builds and runs, with the telemetry packages that `baws add` adds
and without them, and a project on `v1.8.0` that was given the pin of 0.0.28 kept its lock
file byte for byte, type-checked and was built. That is no promise for `v1.8.0` on 0.0.28,
which [is for the Blood a release names](/project/compatibility#blood).

**A project that uses Blood's `crypto.openssl` or `tls.openssl` itself has something to
change, and not for this library.** Blood 0.0.28 removed the two packages and has
`crypto.awslc` and `tls.awslc` in their place: the dependencies, the grants on the way to
them and the `provide` that names their layers change, as Blood's notes on 0.0.28 say.
blood-aws depends on none of the four, and the telemetry packages are used with a layer of
Blood's `tls`, `tls.Unaudited` or `tls.Disabled`, as in 1.8.0.

What stays as it was: AWS's models, the commit of 28 December 2026, with 458 services and
20,866 operations; the checked-in clients, but for the line that records the generator;
clients you generated into your project, which compile as they are; the nine libraries of
the CRT, their pins and the patch, and `aws/crt/shim.c`, byte for byte, so an installed CRT
of 1.7.0, 1.7.1 or 1.8.0 serves a program on 1.8.1; and every command and option of `baws`.

**Nothing of 1.8.1 was run against AWS.** It is tested offline, and
[the proof on AWS](/project/aws-proof#ran) was not run again: what has run on AWS is the code
of 1.7.0, on Blood 0.0.26.

### What behaves differently {#behaviour-1-8-1}

Nothing in this library. One thing in Blood's own packages, by Blood's notes on 0.0.28:
its exporters, `otel.http` and `otel.grpc`, send a `User-Agent`,
`OTel-OTLP-Exporter-blood/0.0.28`, where the program gives none. `aws.otlp.Exporter`, which
sends the metrics, builds its own request and did not change.

## From 1.7.1 to 1.8.0 {#to-1-8-0}

1.8.0 is 1.7.1 on Blood 0.0.27, and nothing else. It is a minor release because a new Blood
can ask something of a program's source or of its manifest, which a patch release may not:
[After 1.7.0](/project/roadmap#after-1-7-0). No feature was added, and
<SourceLink path="api/surface.txt" /> is the file of 1.7.1: no public declaration was added,
changed or removed. 1.7.0 remains the last feature release that is planned.

1. Install Blood 0.0.27, and give the project its pin.
2. Write `v1.8.0` where `package.blood` says `v1.7.1`, in the line of every package of blood-aws.
3. Fetch, and check.

```sh
blood toolchain use 0.0.27
blood pkg update
blood check
```

`blood pkg update` and not `blood pkg lock`: Blood's own packages, where a project has some,
move to the tag of the new compiler. A project that calls AWS and has no telemetry has
nothing else to do, unless one of the two rules below meets its own code. One
[with telemetry](#telemetry-1-8-0) changes its manifest before the three commands, since
Blood 0.0.27 refuses the manifest as it is.

What stays as it was: AWS's models, the commit of 28 December 2026, with 458 services and
20,866 operations; the checked-in clients, but for the line that records the generator;
clients you generated into your project, which compile as they are; the nine libraries of
the CRT, their pins and the patch, and `aws/crt/shim.c`, byte for byte, so an installed CRT
of 1.7.0 or 1.7.1 serves a program on 1.8.0; and every command and option of `baws`.

**Nothing of 1.8.0 was run against AWS.** It is tested offline, and
[the proof on AWS](/project/aws-proof#ran) was not run again: what has run on AWS is the code
of 1.7.0, on Blood 0.0.26.

### Two rules of Blood 0.0.27 that may meet your code {#blood-1-8-0}

Neither is of this library, and `blood check` finds both.
[Moving your project to Blood 0.0.27](/guide/your-project#blood-0-0-27) has each with the
code and with what Blood says.

- **A `fork` may not use a layer with state that is provided inside its `scope`.** Of this
  library those are the layers that are given something: `aws.crt.Live(options)`,
  `aws.Call.Live(config)`, `aws.Call.Retry(policy)` and the like. Blood refuses it as
  `service_wiring`. Move the `provide` outside the `scope`, which is how the examples and
  the pages of this guide are written. The `Live` of a generated client holds nothing and
  may stay where it is.
- **A text that starts as a literal and is assigned later is owned.** Where another text is
  assigned to it and used again, Blood asks for `.clone()` in that place.

### A project with telemetry {#telemetry-1-8-0}

For a project that depends on Blood's `http` and `otel.http`, for `aws.otel` or `aws.otlp`.
`aws.otel`, `aws.metrics` and `aws.otlp` themselves did not change, nor what they ask for.
In the manifest the grants are in, `package.blood` or the `workspace.blood` of a workspace:

1. **Every grant says where its package comes from**: `source: .Blood` after its `via`.
   Blood 0.0.27 refuses a `Grant` without it, and Blood 0.0.26 refuses one with it, so no
   manifest with grants serves both.
2. **The grant with `via: ["http", "tls"]` is removed**, and Blood's `tls` becomes a
   dependency of the project itself: `Dep { name: "tls", source: .Blood, caps: [.Fs] }`.
   Blood's HTTP client now asks for its TLS as a service, `tls.Tls`, and the program that
   names a layer of it has to depend on `tls`.
3. **The program provides a layer of `tls.Tls`** in the `provide` that has
   `http.ClientFetch`: `tls.Unaudited`, which is the TLS the client used before, or
   `tls.Disabled` for a collector that is reached without TLS.

```blood
grants: [
    Grant { via: ["http", "schedule"], source: .Blood, caps: [.Clock] }
    Grant { via: ["http", "tls.io"], source: .Blood, caps: [.Fs, .Net] }
    Grant { via: ["otel.http", "log"], source: .Blood, caps: [.Clock, .Env, .Fs, .Stdio] }
]
```

```blood
provide { tls.Unaudited, http.DnsLookup, http.ClientFetch(to_collector) } {
    ...
}
```

Then the three commands above. `baws add otel` and `baws add otlp` of 1.8.0 add `tls` first
and write these three grants. On a project that still has the lines of Blood 0.0.26 they
stop, say which line to change and how, and change nothing: `add` rewrites no grant that is
there. Once the grants are changed and the pin is 0.0.27, the same command adds `tls`.
[A project with telemetry](/guide/your-project#blood-0-0-27-telemetry) has what Blood says
where a step is missing.

### What behaves differently {#behaviour-1-8-0}

Nothing in this library. Two things in Blood's own packages, at run time, which no type
check shows:

- **The `timeout` of an `otel.http.Config` bounds a whole export of Blood's exporter**, every
  try and every pause between two together, where it bounded each try; and its pauses have
  jitter unless `jitter: false` says otherwise. `aws.otlp.Exporter` sends the metrics with
  tries of its own, as it did: there `timeout` is still for one try.
- **`otel.resource_from_env` puts what the environment says over the standard resource**,
  which has `service.name=unknown_service` and three `telemetry.sdk.*` attributes. A program
  that used it without naming its service now sends that name.

## From 1.7.0 to 1.7.1 {#to-1-7-1}

1.7.1 is a patch release: it fixes what a review of the code found after 1.7.0, and adds
nothing. A program on 1.7.0 compiles against 1.7.1 as it is, and 1.7.1 is written for Blood
0.0.26, as 1.7.0 is. <SourceLink path="api/surface.txt" /> is the file of 1.7.0: no public
declaration was added, changed or removed.

1. Write `v1.7.1` where `package.blood` says `v1.7.0`, in the line of every package of blood-aws.
2. Fetch, and check.

```sh
blood pkg lock
blood check
```

What stays as it was: Blood, 0.0.26, and the pin of your project; AWS's models, the commit of
28 December 2026, with 458 services and 20,866 operations; the checked-in clients, but for the
line that records the generator; clients you generated into your project, which compile as
they are; the nine libraries of the CRT, their pins and the patch, and `aws/crt/shim.c`, byte
for byte, so an installed CRT of 1.7.0 serves a program on 1.7.1; and every command and option
of `baws`.

**Nothing of 1.7.1 was run against AWS.** Its fixes are tested offline, and
[the proof on AWS](/project/aws-proof#ran) was not run again: what has run on AWS is the code
of 1.7.0.

### What behaves differently {#behaviour-1-7-1}

Six things, each of them a fix, for a program that changes no line:

- **A `write` of an upload that the transport failed ends the upload.** On 1.7.0, after a
  `write` of an `_upload` call that failed as `Timeout`, as `Cancelled` or for a connection
  that broke, a program could write on and call `finish`, and the service could then store the
  object with a piece missing or repeated and answer with a success. Where the body said its
  length, or ended with a checksum, the service noticed; a body with neither was stored as it
  came. On 1.7.1 such a `write` gives the request up unfinished, nothing is stored, and every
  later `write` and `finish` fails as `InvalidRequest` and sends nothing. A program that wrote
  the piece again starts a new upload instead:
  [When the service answers early](/guide/streams#refused-upload).
- **`aws.crt` closes a request after a write that failed on its way**, cancelled or on a
  connection that broke, as it already did after one that timed out. A piece the binding
  refused as `InvalidRequest`, for going past the stated `content-length`, leaves the request
  open as before. For [a call that goes both ways](/guide/streams#duplex), a `send` the
  transport failed ends the answer too, and reading on fails as `ResponseClosed`. A write, an
  end or a wait for the answer on a request that another task closed meanwhile fails as
  `UploadClosed`, where it said `RuntimeClosed`.
- **Only an HTTP date of a time a service can have corrects the clock.** On 1.7.0
  `aws.Call.Live` took any `Date` it could read as the time of the service, so an endpoint
  that answered one of the six codes with a `Date` that was no time of this world could leave
  the layer unable to sign. On 1.7.1 the `Date` is believed where it is an HTTP date as a
  server writes it (`Tue, 29 Dec 2026 10:00:00 GMT`) of a time from 2020 to 2199, and a
  difference that would give a time outside those years is dropped, so the layer signs by the
  clock again. A clock that is hours or decades off is corrected as before:
  [A clock that is wrong](/guide/retries-logging#clock-skew).
- **The message of an error whose body is not XML is cut.** In restXml, awsQuery and ec2Query
  such a body, the page of a proxy for one, was the message as a whole. It is now its first
  4096 bytes, cut at the boundary of a character, followed by
  `... (cut: the first 4096 of N bytes)`. A shorter body is the message as before, and
  `e.body` is not touched.
- **`IDPCommunicationError` of AWS STS is retried.** AWS STS answers it with status 400 to
  `AssumeRoleWithWebIdentity` and `AssumeRoleWithSAML` when it could not reach the identity
  provider, and the AWS SDKs retry it. On 1.7.0 it was `retryable: false`; on 1.7.1 it is
  `retryable: true`, behind a retry layer or without one. The same code from another service
  is not retried: [What a model marks retryable](/guide/retries-logging#model-marks).
- **Under `aws.lambda_runtime`, a whole number written as `1.0` or `1.58E12` is read where an
  event has an integer.** `requestContext.timeEpoch` of an HTTP API, the `size` of an S3
  object and the integers of your own event types failed as `InvalidEvent` when they came
  written that way. Under `run`, `run_then` and `run_streaming` the event is now read again
  with the number written plainly, so a function is invoked with an event that was refused. A
  number that is not whole (`1.5`) is refused as before, and `std.json.decode` of such a type
  outside the runtime is as strict as it was: [`null` in an event](/guide/lambda#null).

Fixes that change no behaviour a program on 1.7.0 could rely on:

- **An internal extension goes on after `Connection: close`.** Under
  [`RuntimeApi.WithExtension`](/reference/lambda-runtime#internal-extension), a registration
  that Lambda answered with `Connection: close` served one invocation and failed at the next
  with `the connection was closed before the answer was whole`. It now goes on on a new
  connection. An answer of HTTP/1.0 that does not say `Connection: keep-alive` is taken as
  closing the connection as well; Lambda and its emulator answer in HTTP/1.1.
- **`InvalidEvent` names what stopped the reading.** An event with a `null` member the runtime
  leaves out and something else wrong failed naming the `null`. It now says what stopped the
  last reading, with the name of the member.
- **`Duplex.end` after an end that failed** is refused as `InvalidRequest`, where it sent the
  closing message of a signed stream of events once more.
- **A URL that is presigned already is refused in any letter case** of `X-Amz-Signature` and
  `X-Amz-Algorithm`.
- **`baws`**: with a relative `TMPDIR` and `--project`, `baws lambda package`, `baws add` and
  `baws crt install` no longer build into the project and say that `blood build` left no
  program; `baws crt verify` and `baws crt install` say "GitHub has no proof" only when `gh`
  found no attestation, and otherwise that the file could not be verified, under `gh`'s own
  words; the glibc check of `baws lambda package --dynamic` reads up to a bound. The exit
  statuses are those of 1.7.0.

To move `baws` itself, install the one of `v1.7.1`: [Getting it](/reference/baws#install).

Whoever deployed the stack of [the proof on AWS](/project/aws-proof#run) in an account of
their own from the template of 1.7.0 deploys the template of 1.7.1: it no longer makes the
role `blood-aws-proof-deployer`, and CloudFormation deletes it.

## From 1.6.0 to 1.7.0 {#to-1-7-0}

1.7.0 follows Blood to 0.0.26, and a program moves to both at once. For a program that uses
the runtime, the binding, the clients, `aws.lambda_runtime`, `aws.otel`, `aws.metrics` or
`aws.xray_sampler`, that is the pin of Blood and the tag: no line of its source changes.
A program that uses `aws.otlp` has [lines to change](#otlp-1-7-0), which Blood 0.0.26 forces:
it moved the OTLP exporters out of its package `otel` into a new one, `otel.http`, and
renamed and reshaped their types.

<SourceLink path="api/surface.txt" /> has 41 lines more than in 1.6.0. Six lines of 1.6.0
changed, all of `aws.otlp`, and four more of 1.7.0's own with them: they are
[listed below](#otlp-1-7-0). No other line of 1.6.0 is gone or changed.

1. Install Blood 0.0.26: [Getting started](/guide/getting-started) has the lines.
2. Write `v1.7.0` where `package.blood` says `v1.6.0`, in the line of every package of blood-aws.
3. If the project depends on Blood's `otel`, change its manifest as
   [the next section](#telemetry-manifest-1-7-0) says, before anything else is run.
4. Fetch, and check.
5. Install the CRT of 1.7.0: two of its libraries moved. `baws crt install` does it, and
   [Getting started](/guide/getting-started) has the other ways.
6. If a script or a CI job of yours runs `scripts/add-client.sh`, make it run
   [`baws add`](#behaviour-1-7-0).

```sh
blood toolchain use 0.0.26
blood pkg update
blood check
```

`blood pkg update` and not `blood pkg lock`: Blood's own packages, where a project has some,
move to the tag of the new compiler. `blood rewrite --to 0.0.26 --from 0.0.25` shows what
Blood's migration rules would change in your own code, and writes nothing without `--apply`.
[What Blood 0.0.26 changed](/research#what-blood-0-0-26-changed) says what it meant for this
repository.

### A project with telemetry: the manifest {#telemetry-manifest-1-7-0}

What `baws add otel` of 1.6.0 wrote into a project, Blood 0.0.26 refuses: the grants named a
chain, `otel` to `http`, that no longer exists, and `otel` may no longer be given the
capabilities of an exporter. `baws add` of 1.7.0 adds and does not rewrite, so it stops on
such a project, changes nothing, and names the lines below. Change them in one pass, in
`package.blood`, or in `workspace.blood` for the grants of a workspace: once the manifest is
half changed, every `blood pkg` command stops on it.

- **Remove the four grants** whose `via` begins `["otel", "http"`.
- **The dependency `otel`** gets `caps: [.Clock, .Env, .Random]`.

That is all for a project with `aws.otel` and no exporter of its own. One that depends on
`aws.otlp`, or that sends spans with Blood's exporter, goes on:

- **Add the two packages the exporters are in now**, and the four grants they need:

```blood
Dep { name: "http", source: .Blood, caps: [.Clock, .Fs, .Net, .Process, .Random, .Scheduler] }
Dep { name: "otel.http", source: .Blood, caps: [.Clock, .Env, .Fs, .Net, .Process, .Random, .Scheduler, .Stdio] }
```

```blood
Grant { via: ["http", "schedule"], caps: [.Clock] }
Grant { via: ["http", "tls"], caps: [.Fs] }
Grant { via: ["http", "tls.io"], caps: [.Fs, .Net] }
Grant { via: ["otel.http", "log"], caps: [.Clock, .Env, .Fs, .Stdio] }
```

- **The dependency `aws.otlp`** gets `.Stdio` among its capabilities. Those of `aws.otel` and
  `aws.metrics` stay.

Those are the lines of 1.7.0, for Blood 0.0.26. Blood 0.0.27 wants the grants otherwise, each
with a `source` and without the one on the way to `tls`:
[Moving your project to Blood 0.0.27](/guide/your-project#blood-0-0-27-telemetry).

Then `blood pkg update`. Two of Blood's messages on the way say something else than what is
missing: `a grant for 'schedule' already exists in another dependency scope` means the
dependency `http` is not there, and the same about `log` means `otel.http` is not.
[The guide's page](/guide/telemetry) has the whole of what a new project writes.

### A program with `aws.otlp`: the source {#otlp-1-7-0}

Blood 0.0.26 has no `otel.OtlpHttpConfig`, no `otel.OtlpProtocol` and no `otel.Error.Http`.
What `aws.otlp` declared with them is declared with what replaced them:

| | 1.6.0 | 1.7.0 |
|---|---|---|
| `Exporter.config`, `Settings.config`, the parameter of `Exporter.new`, the result of `config_from_env()` | `otel.OtlpHttpConfig` | `otel.http.Config` |
| The parameter `protocol` of `decode_response` | `otel.OtlpProtocol` | `otel.http.Protocol` |
| What `Exporter.export`, `export_as`, `export_families`, `export_delta` and `export_delta_families` fail with | `otel.Error` | `otel.Error` and `otel.http.Error` |
| An export the collector refused or that did not reach it | `otel.Error.Http { status, retryable, message }` | `otel.http.Error.Transport { status, retryable, message }`, where `status` is an `Option<u16>`: `.None` where it was `0` |

`otel.http.Config` is Blood's: its `endpoint` is `.Base(url)`, to which the path of the
signal is added, or `.Exact(url)`; its headers are `otel.Header`s, whose values no longer
print; its timeout and its two backoffs are `std.time.Duration`s. `config.url(.Metrics)` is
the address an export goes to, which `config.endpoint` was. `config_from_env()` still reads
the same variables and still gives `http://localhost:4318/v1/metrics` where none is set.

`try` takes a call with one failure, so `try exporter.export(registry)` no longer compiles.
A block takes two:

```blood
let said: Option<str> = try { .Some("${exporter.export(registry)?.metrics} metrics were taken") } catch {
    otel.http.Error.Transport { retryable, .. } => .Some("not sent; to be tried again: ${retryable}"),
    _ => .None,
}
```

Three things behave differently, and the compiler finds none of them:

- **A header pair without `=` or without a name** in `OTEL_EXPORTER_OTLP_HEADERS` or
  `OTEL_EXPORTER_OTLP_METRICS_HEADERS` is refused, with `otel.Error.InvalidConfig`. 1.6.0
  skipped it. That is Blood's reading of the variable now.
- **A timeout above 9,223,372,036,854 ms** in the environment is refused the same way: a
  `Duration` does not hold it.
- **A timeout or a backoff with a part of a millisecond** counts as the next whole one.

What an export sends did not change: the paths, the headers, the bodies, the statuses that
are tried again, `Retry-After` and the pauses.

### What stays {#stays-1-7-0}

- **The checked-in clients**, though AWS's models moved. The pin is the commit of
  28 December 2026, `8dd97016602c01c886e2753ed5f295812168ec99`, where 1.4.0 to 1.6.0 had that of
  23 December: 458 services and 20,866 operations, where there were 457 and 20,849. One
  service is new, `kiro-admin`, and six models changed, none of them that of a checked-in
  client. [`check-models-update.sh`](/reference/scripts#check-models-update) says the update
  only adds: 47 declarations over every client the generator writes, and nothing a program
  may name changed or went. Each of the thirteen checked-in clients is what it was but for
  the line that [records the generator and the models](/reference/generated-packages), which
  says 1.7.0 and that commit.
- **A client you generate again** for Amazon Connect, AWS Elemental MediaConvert, AWS
  Elemental MediaLive, Amazon SageMaker or Amazon WorkSpaces gains types, members with a
  default and enum values, and that of WorkSpaces one operation,
  `modify_workspace_iam_properties`. Nothing it had is renamed or gone.
- **Clients you generated into your project.** Those the generators of 1.0.0 to 1.6.0 wrote
  compile against the runtime of 1.7.0 as they are:
  [a check in CI](/project/compatibility#generated-yours) builds them with the seven generators.
- **The C file.** `aws/crt/shim.c` is the file of 1.6.0, byte for byte, and so is the patch.
- **`baws`** has every command and option of 1.6.0, with the same meaning, but for what
  [`lambda package --dynamic` now refuses](#behaviour-1-7-0).
- **What goes over the wire.** No request of a client is made differently.

What does not stay is the CRT: s2n-tls is v1.7.17 where it was v1.7.16, and aws-c-http is
v1.3.3 where it was v1.3.2. The other seven libraries are those of 1.6.0.
[The table](/project/compatibility#crt-releases) has the pins of every release.

### What behaves differently {#behaviour-1-7-0}

In the hand-written packages, what [`aws.otlp` reads differently](#otlp-1-7-0) and one thing
more:

- **A call that is refused because the clock of the machine is wrong is sent again, by the
  time of the service.** On 1.6.0 such a call failed as `RequestTimeTooSkewed` (or
  `RequestExpired`, `RequestInTheFuture`, `InvalidSignatureException`, `SignatureDoesNotMatch`,
  `AuthFailure`) with `retryable: false`, and so did every call after it. On 1.7.0
  `aws.Call.Live` reads the `Date` of that answer, and where it is four minutes or more from
  the time the request was signed by, the error is `retryable: true` once, the retry layer
  sends the call again, and that try and every later request are signed as of the clock's
  reading plus the difference. A program that told its user to set the clock when it saw one
  of these codes sees them less often: after one try without a retry layer, and behind one
  only when the second try is refused too. A test that answers a signed call with one of
  the six codes and a `Date` header far from its clock sees a second request behind a retry
  layer. `x-amz-date` is then no longer the reading of the clock.
  [A clock that is wrong](/guide/retries-logging#clock-skew) has all of it. A signer of your
  own keeps signing by its clock until it reads `HttpRequest.signing_time`.
- **The chunks of an upload that ends with a checksum are no longer the pieces that are
  written.** On 1.6.0 each `write` to such an upload, a `put_object_upload` to Amazon S3 over
  HTTPS for one, went out as one chunk of `aws-chunked`, and a piece larger than 262,128 bytes
  as that many and a rest. S3 refuses a body any chunk of which but the last holds fewer than
  8,192 bytes (`InvalidChunkSizeError`, a 403), so an upload written in small pieces, or in
  pieces of a mebibyte, which left a chunk of 64 bytes, was refused by S3. On 1.7.0
  `aws.Call.Live` keeps what is written until it has 64 KiB and sends chunks of that or more,
  and the last chunk at `finish`. The body, its length and its checksum are the same. What a
  program can see: a `write` of a small piece returns before the transport was handed it,
  fewer than 64 KiB wait in the client, and a service that refuses the upload early is noticed
  by the `write` that sends a chunk, or by `finish`. A fake of `aws.Transport` in a test that
  counts the calls of `write`, or compares the chunks byte for byte, sees other calls and
  other chunks. [Uploads](/guide/streams#upload-chunks) has the rule. A body with no checksum
  behind it, and a stream of events, go out as they are written, as before.
- **A host name without an address is called that.** A call to a name that exists and has no
  address failed on 1.6.0 as `ConnectionError` with the message `connect:
  AWS_ERROR_SYS_CALL_FAILURE: System call failure.`, which is what the CRT makes of it. On
  1.7.0 the message is `connect: AWS_IO_DNS_NO_ADDRESS_FOR_HOST: No address was found for the
  supplied host name.`, and every failure to look a name up ends with the name that was looked
  up. The kind, the code and `retryable` are the same. `ListBuckets` under `use_fips` is the
  call that meets it: [a FIPS endpoint of S3](/guide/endpoints#s3) has no address under its
  own name.
- **`RuntimeApi.Graceful` answers an invocation that came with `Connection: close` on a new
  connection.** A Runtime API that hands an invocation over and says that it closes the
  connection was not heard by `RuntimeApi.Graceful` and `RuntimeApi.Graceful.With` on 1.6.0:
  the answer of that invocation, or the report of its failure, went to the connection that was
  closed, `run` ended with `the connection was closed before the answer was whole`, and Lambda
  was told nothing of the invocation. On 1.7.0 the connection is opened anew, as
  `RuntimeApi.Live` has done since 1.4.0 and as these layers did after every other answer, the
  invocation is answered there once, and the next one is asked for.

Two things changed beside the library. The first is in `baws`:

- **`baws lambda package --dynamic` writes an archive only of a program that can start on
  AWS Lambda.** On 1.6.0 it packaged whatever Blood linked. Linked on a machine whose glibc
  is 2.36 or later, Ubuntu 24.04 for one, that program had packed relocations and asked for
  `GLIBC_ABI_DT_RELR`, which the glibc 2.34 of `provided.al2023` does not have: the function
  ended every invocation with `Runtime.ExitError`, whatever it was linked against. On 1.7.0
  `baws` starts `blood build` with `BLOOD_NO_RELR=1`, reads what the program asks of glibc,
  and ends with status 1 and no archive when that is a version later than 2.34, as with a CRT
  built on Ubuntu 24.04, or packed relocations. The line it printed on the C library says
  what was read. A function packaged with 1.6.0 on such a machine is packaged again.
  [`baws lambda package`](/reference/baws#lambda-glibc) has what is checked, and
  [Calling AWS from the function](/guide/lambda#calling-aws) what to link against.

The second is a promise this project made and did not keep:

- **`scripts/add-client.sh` is gone.** It was [covered](/project/compatibility#deprecation)
  from 1.0.0, and was to stay through 1.x. [`baws add`](/reference/baws#add) does what it did,
  and the project keeps one way and not two. `sh add-client.sh SERVICE [OPTIONS]` becomes
  `baws add SERVICE [OPTIONS]`: the options and the exit statuses are the generator's in both.
  Where the script built the generator of the project's commit on every run,
  `baws add --build-generator` does, and
  [`baws add` alone does it when it has to](/reference/baws#version-rule). `baws list` prints
  the catalog of its own release, and says so when the project has another.

### What is new {#new-1-7-0}

- **Metrics over OTLP as deltas.** [`Exporter.export_delta`](/guide/telemetry#otlp-deltas)
  sends what was counted since the export before, for a backend that wants deltas, and
  `aws.otlp.Settings.from_env()` reads the temporality the environment asks for:
  `cumulative`, `delta` or `lowmemory`. `aws.otlp.config_from_env()` and `Exporter.export` are
  those of 1.6.0, and send totals.
- **Something to do after each invocation.** [`run_then` and `run_raw_then`](/guide/lambda#after)
  are `run` and `run_raw` with a second closure, called once Lambda has the answer and before
  the next invocation is asked for, and `RuntimeApi.WithExtension` registers the function as
  an extension of itself, so that Lambda waits for it.
- **The Telemetry API over TCP.** `TelemetryOptions.protocol` may be `.Tcp`: one connection
  and a line of JSON for each event. `.Http`, which AWS recommends, stays the default.
- **The region of a profile.** [`aws.crt.Options.config()`](/guide/configuration#profile-region)
  is `aws.Config.from_env()` with the third place the AWS SDKs read the region from: the
  `region` of the profile in the shared config file, after `AWS_REGION` and
  `AWS_DEFAULT_REGION`. `aws.Config.from_env()` is as it was, and still fails as `NoRegion`
  with neither variable set. `aws.crt.profile_region` and `aws.Config.from_env_or` are its
  two halves.
- **A profile named by the program.** [`aws.crt.Options.profile`](/guide/credentials#profile)
  names the profile to take credentials from, before the keys of the environment and whatever
  `AWS_PROFILE` says, as a profile named in code does in the AWS SDKs. Empty, which is the
  default, the chain is the one of 1.6.0. It is the way to a profile with
  `credential_source = Environment`.

## From 1.5.0 to 1.6.0 {#to-1-6-0}

Nothing breaks in the hand-written packages. A program on 1.5.0 compiles against 1.6.0 as it
is, and 1.6.0 is written for Blood 0.0.25, as 1.5.0 is. <SourceLink path="api/surface.txt" />
has 460 lines more than in 1.5.0, and no line of 1.5.0 is gone or changed.

1. Write `v1.6.0` where `package.blood` says `v1.5.0`, in the line of every package of blood-aws:
   the runtime, the binding, and each client you fetch, `aws.otel` and `aws.metrics` among them.
2. Fetch, and check.

```sh
blood pkg lock
blood check
```

What stays as it was:

- **Blood.** 0.0.25, and the pin of your project.
- **AWS's models.** The pin is that of 1.5.0 and of 1.4.0, the commit of 23 December 2026: 457
  services and 20,849 operations. No client has a declaration more or less.
- **The checked-in clients.** Each of the twelve of 1.5.0 is what it was but for one line: the
  comment in `service.blood` that [records the generator](/reference/generated-packages) says
  1.6.0. There is a thirteenth, `aws.xray`, the client of AWS X-Ray as the generator writes it
  for any project, checked in for [the sampler](/guide/telemetry#xray-sampling).
- **Clients you generated into your project.** Those the generators of 1.0.0, 1.1.0, 1.2.0,
  1.3.0, 1.4.0 and 1.5.0 wrote compile against the runtime of 1.6.0 as they are:
  [a check in CI](/project/compatibility#generated-yours) builds them with the six generators.
  Generating one again gives the client of 1.5.0, with the new line.
- **The CRT, and the C file.** The nine libraries, their pins, the patch and the script that
  builds them are those of 1.5.0, and of every release since 0.7.0: the archives of `v1.6.0`
  hold the libraries those of `v1.5.0` hold. `aws/crt/shim.c` is the file of 1.5.0, byte for
  byte, and so is the rest of the package `aws.crt` but for its version. An installed CRT of
  1.5.0 serves a program on 1.6.0, and nothing has to be installed again;
  `baws crt install --version v1.6.0` puts the same libraries there under the new number.
- **`baws`** has every command and option of 1.5.0, with the same meaning, and
  [two names more](#new-1-6-0) for `baws add`. One service is answered differently:
  [below](#behaviour-1-6-0).
- **What goes over the wire.** No request of a client is made differently.

### What behaves differently {#behaviour-1-6-0}

In the hand-written packages, nothing a program on 1.5.0 can observe but one message. An
upload over a request that names no service, which only a request written by hand does, said
its misuse (bytes written after `finish`, a body longer than the length that was said) with a
message that began with a space and the name of the operation; it begins with the name of the
operation between backticks now. The kind and the code of the error, `InvalidRequest`, are
those of 1.5.0, and an upload of a generated client says what it said.

Four things changed beside the library, for who uses them:

- **The test layers of 1.6.0 script an upload.** The script of a generated test layer has a
  field more for each operation whose request body is streamed, an
  [`aws.UploadScript`](/guide/testing#scripted-uploads) under the name of the `_upload` form:
  `put_object_upload` and three more in `aws.s3test`, and one in `aws.lambdatest`. A test that
  gave such an operation no answer sees what it saw under 1.5.0, in other words: the call
  fails as `NotProvided`, with the message of a scripted operation that has no answer left. A script written field by field compiles as it is, since each field has a
  default. A test layer you generated into your project before 1.6.0 is not touched, and fails
  these operations as `NotProvided` until it is generated again. A layer of the test's own
  with [`aws.Upload.discarding`](/guide/testing#upload-layer) works as before.
- **`baws add xray` adds nothing to a project any more, and says what does.** The client of
  AWS X-Ray is a package of this library from 1.6.0, so the command answers as it does for
  the other checked-in clients: it names the `blood pkg add` that adds `aws.xray`, writes
  nothing, and ends with status 5. The `baws` of 1.5.0 generated the client into the project.
  A client of X-Ray that is in your project already stays and compiles as it is.
- **`baws add otlp` and `baws add xray_sampler` are commands now.** In 1.5.0 either ended with
  status 2, as the name of no service. No service of AWS's models has either name.
- **`scripts/check-tools-port.sh` is gone**, with its step in CI, as 1.5.0 said it would be:
  it held the [tools written in Blood](/reference/scripts#tools) against the Python and the
  shell of 1.4.0 for that one release. And
  [`scripts/check-telemetry.sh`](/reference/scripts#check-telemetry) and
  [`scripts/check-consumer-telemetry.sh`](/reference/scripts#check-consumer-telemetry) run
  more: the metrics over OTLP and the sampler, with a stand-in that answers as AWS X-Ray too.
  They are [scripts for contributors](/project/compatibility#not-covered), outside the promise.

### What is new {#new-1-6-0}

- **The Lambda Telemetry API and the Logs API.** [`TelemetryApi`](/guide/lambda#telemetry)
  lets an extension subscribe to either: `TelemetryApi.Live` is the Extensions API as well,
  listens for what Lambda sends and reads it into typed events, `run_telemetry_extension` is
  the loop, and `TelemetryApi.Scripted` plays it in a test. AWS's emulator takes the
  subscription and sends nothing, so a delivery was read from a server of the tests alone, and
  never from AWS Lambda: [Limits](/project/limits#not-verified).
- **Typed events for four more sources**: the seven triggers of an Amazon Cognito user pool
  that 1.5.0 left, so that every trigger AWS's guide lists has a structure, Amazon MQ (ActiveMQ
  and RabbitMQ), a change stream of Amazon DocumentDB, and the custom authorizer and the
  pre-provisioning hook of AWS IoT Core. [The events of 1.6.0](/guide/lambda#events-1-6-0).
- **Generated test layers script an upload.** [`aws.UploadScript`](/guide/testing#scripted-uploads)
  gives the output or the failure of each call of an `_upload` operation, and says afterwards
  what each upload was written: the first 16 MiB of a body and the count of all of it.
- **Metrics over OTLP.** A new package, [`aws.otlp`](/guide/telemetry#otlp-metrics), sends what
  a registry of Blood's `metrics` holds, the metrics of `aws.metrics` among them, to a
  collector over OTLP/HTTP, as protobuf or as JSON. The OpenTelemetry Collector takes them in
  CI, and no backend has drawn them: [Limits](/project/limits#telemetry).
- **Sampling by the rules of AWS X-Ray, experimental.** A new package,
  [`aws.xray_sampler`](/guide/telemetry#xray-sampling), fetches the sampling rules and the
  targets of X-Ray through the client `aws.xray` and decides by them, and
  `aws.otel.start_decided` starts a span by its decision. **It had never met X-Ray** in 1.6.0, and
  it is [outside the compatibility promise](/project/compatibility#xray-sampler):
  its declarations and what it decides may change in a minor release.
- **`baws add otlp` and `baws add xray_sampler`** add the two packages to a project, with the
  packages and the grants they need, in order: [the command](/reference/baws#add-telemetry).

To move `baws` itself, install the one of `v1.6.0`: [Getting it](/reference/baws#install).

## From 1.4.0 to 1.5.0 {#to-1-5-0}

Nothing breaks in the hand-written packages. A program on 1.4.0 compiles against 1.5.0 as it
is, and 1.5.0 is written for Blood 0.0.25, as 1.4.0 is. <SourceLink path="api/surface.txt" />
has 445 lines more than in 1.4.0, and no line of 1.4.0 is gone or changed.

1. Write `v1.5.0` where `package.blood` says `v1.4.0`, in the line of every package of blood-aws:
   the runtime, the binding, and each client you fetch, `aws.otel` and `aws.metrics` among them.
2. Fetch, and check.

```sh
blood pkg lock
blood check
```

What stays as it was:

- **Blood.** 0.0.25, and the pin of your project.
- **AWS's models.** The pin is that of 1.4.0, the commit of 23 December 2026: 457 services and
  20,849 operations. No client has a declaration more or less.
- **The checked-in clients.** Each of the twelve is what it was in 1.4.0 but for one line: the
  comment in `service.blood` that [records the generator](/reference/generated-packages) says
  1.5.0.
- **Clients you generated into your project.** Those the generators of 1.0.0, 1.1.0, 1.2.0,
  1.3.0 and 1.4.0 wrote compile against the runtime of 1.5.0 as they are:
  [a check in CI](/project/compatibility#generated-yours) builds them with the five generators.
  Generating one again gives the client of 1.4.0, with the new line.
- **The CRT.** The nine libraries, their pins, the patch and the script that builds them are
  those of 1.4.0, and of every release since 0.7.0: the archives of `v1.5.0` hold the libraries
  those of `v1.4.0` hold. [The C file changed](#crt-1-5-0), and that asks nothing of you.
- **`baws`** has every command, option and exit status of 1.4.0, with the same meaning, and
  [more](#new-1-5-0).
- **What goes over the wire.** No request of a client is made differently.

### The C file changed, and the CRT did not {#crt-1-5-0}

`aws/crt/shim.c`, the one C file of the binding, has two functions more in 1.5.0: the one that
signs for [Amazon CloudFront](/guide/cloudfront), and one the tests verify a signature of ECDSA
with. From 1.0.0 to 1.4.0 it was the same file, which is why every section from 1.0.0 to 1.4.0 could say "the
C file is that of the release before".

That file is not in an archive of the CRT. It is a source of the package `aws.crt`: Blood
fetches it with the package, at the tag your project names, and compiles it in the build of
your program, against the headers of the installed CRT, and links the libraries of the CRT to
it. So moving the tag moves the C file, and there is nothing to install for it.

- **An installed CRT of 1.4.0 serves a program on 1.5.0.** The two new functions call aws-c-cal,
  one of the nine libraries, at the tag and the commit 1.4.0 has it at: its headers and its
  library are in the archive of `v1.4.0`, and in that of every release since 0.7.0. Nothing has
  to be installed again. This was run with a CRT that was packed before the C file changed: a
  program outside the repository, at the runtime of 1.5.0, built and linked against it
  (`scripts/check-consumer-telemetry.sh`, on Linux x86-64).
- **`baws doctor` says so in a note**, and not as a finding, when the `baws` is that of 1.5.0:
  "the CRT under /usr/local was installed from the archive of v1.4.0, and the project has the
  binding of 1.5.0, which is built on the same CRT". To have the two numbers agree, install the
  archive of `v1.5.0`: `baws crt install --version v1.5.0`. It is the same libraries under
  another name.
- **A clone at the tag takes the archive of `v1.5.0`**, as before:
  `scripts/install-crt.sh --prebuilt --version v1.5.0 --vendor`. One that takes the archive of
  `v1.4.0` instead is told in one line that `aws/crt/shim.c` is not the one of that release,
  and builds: the line is what a clone between two releases always gets.
- **The other way round does not hold as a promise**: a program on 1.4.0 with the CRT of 1.5.0
  is the same libraries too, and [a release is promised with the CRT it
  pins](/project/compatibility#crt-promise).

### What behaves differently {#behaviour-1-5-0}

The compiler finds none of these. Both are in the Lambda runtime, in what it does when the
Runtime API answers before it has taken all of an answer.

- **An answer Lambda refuses on a connection it then holds is the failure of its invocation,
  and no longer the end of the function.** This is for a function that asked for
  [the bound on a Runtime API that stalls](/reference/lambda-runtime#stall), with
  `RuntimeApi.Graceful.With` or `RuntimeApi.Live.Bounded`; without the bound nothing changed
  here. When the Runtime API answers an answer or a `write`
  of a stream early with a refusal (the 413 for one that grew too large) and then neither reads
  the rest nor closes the connection, the write takes no byte until the bound runs out. In
  1.4.0 that ended the function as `RuntimeApiTimeout`. From 1.5.0 the layer looks, when the
  bound has run out, at what the Runtime API sent meanwhile, without waiting: a status of 400
  or more is the answer to the request, so the invocation fails with it, as
  `Function.ResponseSizeTooLarge` for a 413, the connection is replaced, and the loop serves
  the next invocation. Lambda and its emulator close the connection in that case, which 1.4.0
  read already: this is the case of a Runtime API that does not. No answer there, or one under
  400, is `RuntimeApiTimeout` as before.
- **After any early answer to a stream, the connection is opened anew**, under each of the four
  layers. In 1.4.0 it was replaced after a status up to 499 and kept after one from 500 on,
  though it was in the middle of a request Lambda takes no more of. From 1.5.0 what is asked
  next, the report of that failure for one, goes out on a new connection whatever the status
  was. The error a `write` fails with is the one it failed with in 1.4.0.

Three things changed that are no part of the library, for who runs them:

- **`baws add otel` and `baws add metrics` are commands now.** In 1.4.0 either ended with
  status 2, as the name of no service. No service of AWS's models has either name.
- **Four scripts of the repository need Blood where they needed `python3`**:
  `scripts/check-surface.sh`, `scripts/check-models-update.sh`,
  `scripts/check-generator-compat.sh --coverage` and `scripts/crt-pins.sh` start
  [`aws.tools`](/reference/scripts#tools), written in Blood, and print, write and end as they
  did. `scripts/blood_decls.py`, which the first three read Blood with, is gone. They are
  [scripts for contributors](/project/compatibility#not-covered), outside the promise.
- **Two checks ask for more of the machine.**
  [`scripts/check-telemetry.sh`](/reference/scripts#check-telemetry) ends by running the
  program against the OpenTelemetry Collector, which it fetches from github.com for Linux on
  x86-64, about 50 MB: on another system name one with `OTELCOL`, or say `--no-collector`,
  which is the run of 1.4.0. [`scripts/check-lambda.sh`](/reference/scripts#check-lambda) also
  runs an extension, in a mount namespace of its own (`unshare -m`); where none can be made it
  leaves that part out and says so, and it tries `sudo` only with `LAMBDA_CHECK_EXTENSION=require`
  or `LAMBDA_CHECK_SUDO=1`.

### What is new {#new-1-5-0}

- **Signed URLs and signed cookies for Amazon CloudFront.**
  [`aws.cloudfront_signer`](/guide/cloudfront) makes them, with a canned or a custom policy, and
  `aws.crt.CloudFrontKey` signs them with a private key in PEM: RSA of 2048 to 4096 bits, or
  ECDSA on P-256, over SHA-1, which is the default and what every CloudFront takes, or over
  SHA-256 when asked. No distribution had been given one until 1.7.0.
- **Tokens for Amazon ElastiCache and Amazon MemoryDB.**
  [`aws.tokens.elasticache`, `aws.tokens.elasticache_serverless`](/guide/credentials#elasticache-tokens)
  and [`aws.tokens.memorydb`](/guide/credentials#memorydb-tokens), made as the tokens for a
  database are. No cache and no cluster had been given one until 1.7.0.
- **The Lambda Extensions API.** [`ExtensionsApi`](/guide/lambda#extensions), with
  `start_extension` and `run_extension`, makes a Blood program an external extension, and
  `baws lambda package --extension NAME` writes the layer. Run under AWS's emulator on x86-64,
  and never on AWS Lambda until 1.7.0.
- **Typed events for seven more sources**: the triggers of an Amazon Cognito user pool, Amazon
  CloudWatch Logs, Apache Kafka, Amazon SES, a custom resource of AWS CloudFormation, Amazon
  Data Firehose and a rotation of AWS Secrets Manager.
  [The events of 1.5.0](/guide/lambda#more-events).
- **`aws.Upload.discarding`**: an upload on no wire, which a layer that stands in for a client
  [answers an `_upload` operation with](/guide/testing#upload-layer).
- **`baws add otel` and `baws add metrics`** write the grants Blood asks for and add
  `aws.otel` and `aws.metrics` to a project, in order:
  [the command](/reference/baws#add-telemetry). What 1.4.0's guide had a project do by hand
  still works.
- **A real OpenTelemetry Collector takes the spans, in CI.** The check of the telemetry
  workspace sends them to `otelcol` 0.167.0 and reads what it wrote out. No tracing backend
  and no AWS service had taken one until 1.7.0: [Limits](/project/limits#telemetry).

To move `baws` itself, install the one of `v1.5.0`: [Getting it](/reference/baws#install).

## From 1.3.0 to 1.4.0 {#to-1-4-0}

Nothing breaks in the hand-written packages. A program on 1.3.0 compiles against 1.4.0 as it
is, and 1.4.0 is written for Blood 0.0.25, as 1.3.0 is. <SourceLink path="api/surface.txt" />
has 311 lines more than in 1.3.0, and no line of 1.3.0 is gone or changed.

1. Write `v1.4.0` where `package.blood` says `v1.3.0`, in the line of every package of blood-aws:
   the packages are released together and [do not mix](/guide/your-project).
2. Fetch, and check.

```sh
blood pkg lock
blood check
```

What stays as it was:

- **Blood.** 0.0.25, and the pin of your project.
- **The checked-in clients.** No declaration of the twelve changed or went. Each is generated
  from the models of 23 December 2026, and the comment in `service.blood` that
  [records the generator](/reference/generated-packages) says 1.4.0 and that commit.
  `aws.ec2.InstanceType` has 46 constants more.
- **Clients you generated into your project.** Those the generators of 1.0.0, 1.1.0, 1.2.0 and
  1.3.0 wrote compile against the runtime of 1.4.0 as they are:
  [a check in CI](/project/compatibility#generated-yours) builds them with the four generators.
  A client is changed only when you generate it again:
  [the models moved](#models-1-4-0), below.
- **The CRT.** The libraries, their pins, the patch and the C file are those of 1.3.0. An installed
  CRT of 1.3.0 serves a program on 1.4.0; a clone at the tag takes the archive of `v1.4.0`.
- **`baws`** has every command, option and exit status of 1.3.0, with the same meaning.
- **A program that provides no layer of telemetry** makes the requests it made: no header more,
  and nothing is measured.

### What behaves differently {#behaviour-1-4-0}

The compiler finds none of these.

- **An event with a `null` member that was refused is now read.** In 1.3.0 `run` reported an
  event as `InvalidEvent` when it held `null` for a member its structure has as a plain text,
  number, list or map: the handler was not called. From 1.4.0 `run` reads such an event again
  without the `null` member the reading stopped at, and the handler is called, with what the
  structure reads a missing member as: the default of the field. A REST API of API Gateway and
  Amazon SNS send such `null`s. So a handler now sees events it did not see, with an empty text
  or an empty map where AWS said `null`. A member that has no default and has to be there is
  `InvalidEvent` still, and `std.json.decode` on a structure refuses the `null` as before:
  [`null` in an event](/guide/lambda#null) says exactly what is left out. It holds for a
  structure of your own that `run` reads, too.
- **A layer of your own for `RuntimeApi` that does not end in `..`** compiles as before. The
  service has three operations more, `stream_open`, `stream_write` and `stream_close`, each
  with a body that fails as `NotProvided`: under such a layer `run_streaming` fails with that,
  and `run` is as it was. End the layer in `..`, as
  [Compatibility](/project/compatibility#your-side) asks.
- **An answer Lambda refuses is the failure of its invocation, for a stream as for `run`.**
  This is new behaviour of new code, and said here because it is not what a handler decides:
  when Lambda stops taking a streamed answer part-way (413 for one that grew too large), the
  `write` fails, the invocation is reported as `Function.ResponseSizeTooLarge`, and the function
  goes on to the next invocation. [Streaming the answer](/guide/lambda#streaming) has the cases.

### The models moved {#models-1-4-0}

1.4.0 pins AWS's models of 23 December 2026: 457 services and
20,849 operations, where 1.3.0 had 459 services and 20,978 operations.

Both numbers went down because AWS took two services out of its models, and for no other reason.
Amazon Lookout for Equipment had 49 operations and AWS Proton 87: 136 operations left with them.
Amazon Cognito user pools gained 7. No other service has an operation more or less, so the count
is 129 lower. Nothing was dropped by this library: every service of the models has a client and
every operation of each is generated, as before.

By
[the rule for generated code](/project/compatibility#generated), an update that changes or
removes is a minor release that lists each change. This one has seven:

```text
package removed: aws.lookoutequipment
package removed: aws.lookoutequipmenttest
package removed: aws.proton
package removed: aws.protontest
required member became optional: aws.cognitoidentityprovider.CreateManagedLoginBrandingRequest.client_id: str
required member became optional: aws.cognitoidentityprovider.CreateTermsRequest.client_id: str
required member became optional: aws.cognitoidentityprovider.TermsType.client_id: str
```

- **Amazon Lookout for Equipment and AWS Proton are gone from AWS's models**, and so
  `baws add lookoutequipment` and `baws add proton` find no model. A client of either that is in
  your project stays there and compiles; it cannot be generated again from these models.
- **Amazon Cognito user pools**: `client_id` is an `Option<str>` in the three structures, where
  it was a `str`. A client of `aws.cognitoidentityprovider` in your project is as it was until
  you generate it again; then `client_id: "..."` becomes `client_id: .Some("...")`, and a read
  of it a match on the `Option`.
- **None of the twelve checked-in clients has a line among the seven.**

Everything else in the update adds, 112 declarations over all the clients: among them seven
operations of Amazon Cognito user pools and the 46 instance types of Amazon EC2.
[`scripts/check-models-update.sh`](/reference/scripts#check-models-update) wrote the list.

### What is new {#new-1-4-0}

- **Telemetry.** A service in the runtime, `aws.Telemetry`, that is told of the start and the
  end of each call and of each try, through the layers `aws.Call.Observed` and
  `aws.Call.Observed.Attempts`. `aws.Call.Traced` sends the trace a call belongs to:
  `traceparent` and `tracestate`, signed, and X-Ray's `X-Amzn-Trace-Id` when asked.
  [Telemetry](/guide/telemetry) is the guide.
- **`aws.otel` and `aws.metrics`**, two packages in a workspace of their own, `telemetry/`,
  because they depend on packages of Blood's that are fetched: the calls as OpenTelemetry spans,
  and as a histogram and two counters. A project adds them as it adds a client. When 1.4.0
  was released no span had reached a real collector; [from 1.5.0](#new-1-5-0) the OpenTelemetry
  Collector takes them in CI, and no tracing backend or AWS X-Ray has:
  [Limits](/project/limits#telemetry).
- **More of Lambda.** Typed events for a REST API of API Gateway (payload format 1.0), an
  Application Load Balancer, Amazon SNS, DynamoDB Streams, Kinesis Data Streams and S3 Batch
  Operations, with the answers that report the failed items of a batch;
  `Context.trace_parent`; and [`run_streaming`](/guide/lambda#streaming), for an answer the
  function sends as it makes it. Run under AWS's emulator, and never on AWS Lambda itself until 1.7.0.
- **A bound for a Runtime API that stalls**, for a function that asks for it.
  `RuntimeApi.Graceful.With(endpoint, LiveOptions {})` is `Graceful` that gives the Runtime
  API up when it takes no byte of an answer, of a `write` of a stream or of the report of a
  failure for 30 seconds, or sends no byte of its answer for as long: the call fails as
  `RuntimeApiTimeout`. `RuntimeApi.Live.Bounded` is `Live` with the same, and needs
  `std.sys.Poll` as well. `RuntimeApi.Graceful` and `RuntimeApi.Live` are as they were, with
  no bound. [A Runtime API that stalls](/reference/lambda-runtime#stall).
- **The Homebrew formula is written by the release workflow**, into the tap, once the files of
  a release are attached. `brew install guizmaii-opensource/tap/baws` is as it was.

To move `baws` itself, install the one of `v1.4.0`: [Getting it](/reference/baws#install).

## From 1.2.0 to 1.3.0 {#to-1-3-0}

Nothing breaks. A program on 1.2.0 compiles against 1.3.0 as it is, and 1.3.0 is written for
Blood 0.0.25, as 1.2.0 is. <SourceLink path="api/surface.txt" /> has 213 lines more than in
1.2.0, and no line of 1.2.0 is gone or changed.

1. Write `v1.3.0` where `package.blood` says `v1.2.0`, in the line of every package of blood-aws:
   the packages are released together and [do not mix](/guide/your-project).
2. Fetch, and check.

```sh
blood pkg lock
blood check
```

What stays as it was:

- **Blood.** 0.0.25, and the pin of your project.
- **The checked-in clients.** One line of each changed, the comment in `service.blood` that
  [records the generator](/reference/generated-packages), which now says 1.3.0. `aws.s3` has one
  function more, `aws.s3.presign.post_object`. No declaration changed.
- **Clients you generated into your project.** Those the generators of 1.0.0, 1.1.0 and 1.2.0
  wrote compile against the runtime of 1.3.0 as they are:
  [a check in CI](/project/compatibility#generated-yours) builds them with the three generators.
  Generating one again is optional.
- **The CRT.** The libraries, their pins, the patch and the C file are those of 1.2.0. An installed
  CRT of 1.2.0 serves a program on 1.3.0; a clone at the tag takes the archive of `v1.3.0`.
- **`baws`** has every command, option and exit status of 1.2.0, with the same meaning.

One thing to read, for a layer of your own that wraps `aws.Call` or `aws.Signer` and does not end
in `..`: each of the two services has one operation more, `presign_post`, with a body that fails
as `NoPresigning`. Such a layer compiles as before, and answers a presigned POST with that
failure and not with the layer underneath. [End the layer in `..`](/project/compatibility#your-side)
and it passes the call on.

What is new:

- **A runtime for AWS Lambda.** The package [`aws.lambda_runtime`](/guide/lambda): a Blood
  program as a Lambda function, with typed events for an HTTP API of API Gateway, SQS, S3 and
  EventBridge. [`baws lambda package`](/reference/baws#lambda) writes the zip that Lambda takes.
  It was run under the emulator of the Lambda Runtime API that AWS publishes, on x86-64 and
  arm64, and never on AWS Lambda itself until 1.7.0.
- **A test layer for each client.** `aws.sqs.Sqs.Test` answers what a test scripted and records
  the requests it was given: [The test layer of a client](/guide/testing#test-layer). The layers
  of the checked-in clients are packages of their own, `aws.sqstest` for `aws.sqs`, which a
  project adds among its `test_deps`. Amazon EC2 has none checked in. For a client in your
  project, `baws add <service> --test` writes the layer as one more file of the client.
- **Tokens for a database.** `aws.tokens.rds`, `aws.tokens.dsql` and `aws.tokens.dsql_admin`:
  [A token for a database](/guide/credentials#database-tokens).
- **S3 presigned POST.** `aws.s3.presign.post_object`:
  [An upload from a browser](/guide/s3#presigned-post).
- **`baws` is under the compatibility promise.** It was experimental in 1.1.0 and 1.2.0. From
  1.3.0 its commands, their options and their exit statuses are
  [covered](/project/compatibility#baws), and `baws.exe` is a required file of a release. What
  it prints is not covered. To move `baws` itself, install the one of `v1.3.0`:
  [Getting it](/reference/baws#install).

## From 1.1.0 to 1.2.0 {#to-1-2-0}

What changes is the Blood the library is written for: 1.2.0 is written for Blood 0.0.25, where
1.1.0 and 1.0.0 were written for 0.0.23. Nothing else does. 1.2.0 is a minor release because
[a release that follows a Blood it needs a change for is one](/project/compatibility#blood), and
the Blood that came after 0.0.23 needed one: two lines of the runtime, for a rule that arrived in
Blood 0.0.24 and that 0.0.25 keeps.

**The two move together.** Blood 0.0.25 does not take `v1.1.0`, nor any release since `v0.4.0`:
`blood check` stops in a program that depends on one, at a function of the runtime,
`aws.duplex_write`. And
`v1.2.0` pins Blood 0.0.25. So a program stays on Blood 0.0.23 with `v1.1.0`, or moves both:

1. Install Blood 0.0.25: [Getting started](/guide/getting-started) has the lines.
2. Give your project that pin.
3. Write `v1.2.0` where `package.blood` says `v1.1.0`, in the line of every package of blood-aws:
   the packages are released together and [do not mix](/guide/your-project).
4. Fetch, and check.

```sh
blood toolchain use 0.0.25
blood pkg lock
blood check
```

What stays as it was:

- **The public API is the one of 1.0.0.** <SourceLink path="api/surface.txt" /> did not change, and
  nothing listed under [behaviour](#behaviour) changed again.
- **The checked-in clients.** One line of each changed, the comment in `service.blood` that
  [records the generator](/reference/generated-packages), which now says 1.2.0. No declaration did.
- **Clients you generated into your project.** Those the generators of 1.0.0 and 1.1.0 wrote
  compile against the runtime of 1.2.0 as they are:
  [a check in CI](/project/compatibility#generated-yours) builds them with both generators.
- **The CRT.** The libraries, their pins, the patch and the C file are those of 1.1.0. An installed
  CRT of 1.1.0 serves a program on 1.2.0; a clone at the tag takes the archive of `v1.2.0`.
- **`baws`** has the commands, options and exit statuses of 1.1.0, and is still experimental.

What can ask for a change is in your own code, and it comes from Blood, not from this library.
Since 0.0.24 Blood no longer lets an owning part be taken out of a borrowed value: it wants a `.clone()`
there. What a `match` arm or a `for` binds is borrowed, and so is an element taken with `[i]`. With
`chunk` such a value, Blood 0.0.25 refuses the first line and takes the second, which Blood 0.0.23
takes too:

```blood
let bytes = (chunk.bytes ?? aws.Blob { bytes: [] }).bytes
let bytes = (chunk.bytes.clone() ?? aws.Blob { bytes: [] }).bytes
```

The refusal is `rejected view_escapes: borrowed view`, with the line it is about.
Blood 0.0.25 is a patch release of 0.0.24 with no migration rules of its own: a project on 0.0.23
goes through those of 0.0.24. `blood rewrite --to 0.0.25 --from 0.0.23` runs them, shows what they
would change in a project, and writes nothing without `--apply`: [Moving your project to Blood
0.0.25](/guide/your-project#blood-0-0-25) has more.

## From 1.0.0 to 1.1.0 {#to-1-1-0}

Nothing to change in a program. 1.1.0 is a minor release under
[the compatibility promise](/project/compatibility#releases): the public declarations of the
runtime are those of 1.0.0, line for line (<SourceLink path="api/surface.txt" /> did not change),
and nothing listed under [behaviour](#behaviour) changed again.

- **Move.** Write `v1.1.0` where `package.blood` says `v1.0.0`, in the line of every package of
  blood-aws, and fetch: the packages are released together and
  [do not mix](/guide/your-project). Blood is 0.0.23, as for 1.0.0.
- **The CRT.** The libraries, their pins, the patch and the C file are those of 1.0.0. An
  installed CRT of 1.0.0 serves a program on 1.1.0; a clone at the tag takes the archive of
  `v1.1.0`.
- **Clients you generated into your project.** They compile against the runtime of 1.1.0 as they
  are: [a check in CI](/project/compatibility#generated-yours) builds clients with the generator
  of 1.0.0 against this runtime. Generating one again is optional. What it brings is one line in
  `service.blood`, which says which generator wrote the client and which commit of AWS's models
  its model was held against: [the files of a client](/reference/generated-packages). The
  declarations are the same.

What is new:

- **[`baws`](/reference/baws)**, the project's command-line tool, experimental in 1.1.0 and
  outside the compatibility promise: `add`, `list`, `doctor`, `crt install`, `crt verify`,
  `crt remove` and `version`. A release carries it for Linux x86-64 and arm64, macOS arm64 and
  Windows x86-64: [Getting it](/reference/baws#install). The scripts it stands beside,
  `add-client.sh` and `install-crt.sh`, are unchanged and work as before. (`add-client.sh` was
  removed later, in 1.7.0.)
- **A generated client records its generator**, in the line named above.
- **`add --project DIR` takes a link to a directory.** The generator of 1.0.0 answered that such
  a `DIR` is not a directory.

## From 0.7.0 to 1.0.0 {#to-1-0-0}

1.0.0 is the first version that [promises to keep programs compiling](/project/compatibility).
Before it could, the names and types that 0.7.0 got wrong had to be put right, so this is the
release with the most to change. This section and the ones up to [After the move](#after-the-move) list all of it, grouped by what you do:

1. [Move to the new version](#move), and generate your own clients again.
2. [Rename](#rename): the compiler finds every one of these.
3. [Change your tests](#tests).
4. [Read what behaves differently](#behaviour): the compiler finds none of these.

What travels on the wire did not change, but for the retry layer's two headers and what is
listed under [behaviour](#behaviour).

## Move to the new version {#move}

- **Blood.** 1.0.0 is written for Blood 0.0.23, as 0.7.0 was.
- **The packages.** Fetch every package of blood-aws at the new tag. They are released together
  and do not mix: [In a project of your own](/guide/your-project).
- **The CRT.** Install the CRT of the new release, built from source or from its archive. The
  pins of a release are its own.
- **Clients you generated into your project.** Generate each again with the generator of 1.0.0:
  [one command](/guide/your-project#any-service). Code written by the generator of 0.7.0 does not
  compile against the runtime of 1.0.0, since the traits it implements were renamed. From 1.0.0
  on that no longer happens within a major version:
  [Compatibility](/project/compatibility#generated-yours).

## Rename {#rename}

Each of these is a compile error until it is changed, so `blood check` is the list of what is left.

### Timestamps {#timestamps}

Every timestamp is `std.time.Timestamp`, the type of Blood's standard library. The four types of
the library are gone: `aws.Timestamp`, `aws.DateTime`, `aws.HttpDate` and `aws.EpochSeconds`.

Why: a program got a different type for a timestamp depending on how its service writes dates,
and had to convert each to do anything with it. The form a timestamp travels in is now said
beside the member, in an attribute, where a caller does not meet it.

```blood
// 0.7.0
let at: aws.Timestamp = out.creation_date ?? aws.Timestamp { ns: 0 }
let text = std.time.format_rfc3339(at.to_time())
let input = Input {
    start_date: .Some(aws.Timestamp.from_epoch_seconds(1_700_000_000)),
    start: aws.DateTime.from_time(std.time.now()),
}
let seconds = at.epoch_seconds()

// 1.0.0
let at: std.time.Timestamp = out.creation_date ?? std.time.Timestamp { ns: 0 }
let text = std.time.format_rfc3339(at)
let input = Input {
    start_date: .Some(aws.from_epoch_seconds(1_700_000_000)),
    start: std.time.now(),
}
let seconds = aws.epoch_seconds(at)
if aws.is_far_future(at) { /* 1.x: the service said "never", 9999-12-31 */ }
```

| 0.7.0 | 1.0.0 |
|---|---|
| `aws.Timestamp`, `aws.DateTime`, `aws.HttpDate`, `aws.EpochSeconds` as a type | `std.time.Timestamp` |
| `t.ns` | `t.ns`, unchanged |
| `t.to_time()`, `aws.DateTime.from_time(t)` | `t`: drop the call |
| `aws.Timestamp.from_epoch_seconds(s)` | `aws.from_epoch_seconds(s)`. Seconds beyond what the type holds give the nearest end |
| `t.epoch_seconds()` | `aws.epoch_seconds(t)` |
| Nothing | `aws.is_far_future(t)`, `aws.is_far_past(t)`: whether a date was beyond what the type holds |

Two more things, for a service you [declare by hand](/guide/handwritten-service#timestamps):

- A member whose form is not the one its place gives says so in its attribute:
  `@aws.Http(header: "x-expires", time: "date-time")`, with `"date-time"`, `"http-date"` or
  `"epoch-seconds"`. The key is the same on `@aws.Xml` and `@aws.Query`.
- A structure of a JSON body with a timestamp cannot `@derive(std.Json)`, since `std.Json` has no
  form for the type, and a structure with a required timestamp cannot `@derive(Default)`.
  [A timestamp](/guide/handwritten-service#timestamps) says what to write.

[Limits](/project/limits#dates) has what is left of timestamps, and the issue that asks Blood for
what would make the second point go away.

### `of` became `new` and `from_` {#constructors}

Why: Blood's standard library calls a constructor `new` and a conversion `from_`. `of` was this
library's own word.

| 0.7.0 | 1.0.0 |
|---|---|
| `aws.Pages.of(input)` | `aws.Pages.new(input)` |
| `aws.Streamed.of(output, body)` | `aws.Streamed.new(output, body)` |
| `aws.Body.of_bytes(bytes)` | `aws.Body.from_bytes(bytes)` |
| `aws.Body.of(response)` | `aws.Body.new(response)` |
| `aws.Events.of_events(output, events)` | `aws.Events.from_events(output, events)` |
| `aws.Events.of_messages(...)` | `aws.Events.from_messages(...)` |
| `aws.Duplex.of_events(output, events)` | `aws.Duplex.from_events(output, events)` |
| `aws.eventstream.Reader.of(body)` | `aws.eventstream.Reader.new(body)` |
| `aws.jmespath.Value.of_json(json)` | `aws.jmespath.Value.from_json(json)` |
| An `impl aws.EventUnion` with `of_event`, `of_message`; an `impl aws.EventHeader` with `of_header` | `from_event`, `from_message`, `from_header`. Generated code has these: [generate again](#move) |

Two kept their name on purpose: `aws.<service>.error.of(e)` and `aws.checksum.of(algorithm, bytes)`.

### `Unknown` holds a structure {#unknown}

Why: a `str` could never hold more than the name. A structure can gain fields with defaults, so a
later release can keep the content of a member the client does not know without breaking a
`match`.

| 0.7.0 | 1.0.0 |
|---|---|
| `.Unknown(name) => use(name)` | `.Unknown(member) => use(member.name)` |
| `.Unknown(_) => ...`, `_ => ...` | Unchanged |
| `AttributeValue.Unknown("NEW")`, in a test | `AttributeValue.Unknown(aws.UnknownMember { name: "NEW" })` |
| `Unknown("")`, the union of which no member is set | `Unknown(aws.UnknownMember {})`. `member.is_unset()` tells it |

And end a `match` on a union with `_`, not with `.Unknown(_)`: from 1.0.0 on a patch release may
add a variant, and a `match` that names every variant then stops compiling.
[Compatibility](/project/compatibility#your-side) has the rule.

### `aws.UploadOptions` is `aws.BodyOptions` {#body-options}

Why: the transfer manager has an `UploadOptions` of its own, and the two said different things.

| 0.7.0 | 1.0.0 |
|---|---|
| `aws.UploadOptions { length: .Some(size) }`, next to the input of a function that ends in `_upload` | `aws.BodyOptions { length: .Some(size) }`. The fields are the same |
| `aws.s3transfer.UploadOptions` | Unchanged |

### Literals of `aws.Api` and `aws.Request` {#api-literals}

Nothing to change. `aws.Api` is promised for reading now: a layer that logs or measures reads
`req.api.sdk_id` and its like.

| 0.7.0 | 1.0.0 |
|---|---|
| `aws.Api { ..., version: "" }` | `version` may be left out. So may `headers` and `body` of an `aws.Request` |

### Retries {#retries}

Why: there were two stories, a simple layer under the short name and the SDKs' strategy under a
longer one, each with a settings type of its own. A program that wrote the short name got the
weaker retry. Now the short name is the retry of the AWS SDKs.

| 0.7.0 | 1.0.0 |
|---|---|
| `aws.Call.Retry.Standard(aws.RetryStrategy { ... })` | `aws.Call.Retry(aws.RetryPolicy { ... })` |
| `aws.Call.Retry.Adaptive(aws.RetryStrategy { ... })` | `aws.Call.Retry.Adaptive(aws.RetryPolicy { ... })` |
| `aws.Call.Retry(aws.RetryPolicy { ... })`, to keep the layer it was | `aws.Call.Retry.Simple(aws.RetryPolicy { base_delay_ms: 100, ... })` |
| `aws.Call.Retry(aws.RetryPolicy { ... })`, left as it is | Compiles, and is another layer: [see below](#retry-default) |
| `aws.RetryStrategy` | `aws.RetryPolicy`. The fields have the same names |
| `policy.delay_ms(...)` | `policy.simple_delay_ms(...)`, a support function |
| `strategy.backoff_ms(...)`, `strategy.pause_ms(...)` | `policy.backoff_ms(...)`, `policy.pause_ms(...)`, support functions |

`aws.Call.Retry` and `aws.Call.Retry.Adaptive` need `std.sys.Random`. A `main` that needs
`std.sys.Host` has it.

### Error codes {#errors}

Why: the codes were texts written where they were made, with a handful of constants in two
namespaces. A program could not tell which it may rely on. They are now the constants of one
namespace, `aws.error`, and each says whether it is
[stable or diagnostic](/guide/errors#codes-made-on-this-side).

| 0.7.0 | 1.0.0 |
|---|---|
| `e.code == "Timeout"` | Still works. `e.code == aws.error.TIMEOUT` is the form to write |
| `e.kind == .Transport && e.code == aws.error.TIMEOUT` | Still works. `e.failed_as(aws.error.TIMEOUT)` is the form to write: true for a failure the client made, never for an error response. `e.is(code)` is for the codes of a service only |
| `e.is("NotFound")`, and the 16 other names of [an error response without a code](/guide/errors#status-codes) | Still works up to 1.8.1, with a constant for each of the 17 names. [Gone in 2.0.0](#to-2-0-0) |
| `aws.NO_DISCOVERY` | `aws.error.NO_ENDPOINT_DISCOVERY` |
| `aws.DISCOVERY_REQUIRED` | `aws.error.ENDPOINT_DISCOVERY_REQUIRED` |
| `aws.DISCOVERY_FAILED` | `aws.error.ENDPOINT_DISCOVERY_FAILED` |
| `aws.NO_S3EXPRESS_SESSION` | `aws.error.NO_S3_EXPRESS_SESSION` |
| `aws.S3EXPRESS_SESSION_FAILED` | `aws.error.S3_EXPRESS_SESSION_FAILED` |
| `aws.BUCKET_REGION_REFUSED` | `aws.error.INVALID_BUCKET_REGION` |
| `aws.rules.NO_ENDPOINT` | `aws.error.NO_ENDPOINT` |
| `aws.rules.INVALID_RULES` | `aws.error.INVALID_ENDPOINT_RULES` |
| `aws.WAITER_FAILED`, `aws.WAITER_TIMEOUT` | `aws.error.WAITER_FAILED`, `aws.error.WAITER_TIMEOUT` |

Three codes have another text, or stand for less than they did. A program that compares with the old text compiles and no longer
matches:

| 0.7.0 | 1.0.0 |
|---|---|
| `"CrtFailure"` | `"TransportFailed"`, `aws.error.TRANSPORT_FAILED` |
| `"CrtStartFailed"` | `"RuntimeStartFailed"`, `aws.error.RUNTIME_START_FAILED` |
| `"NoUploads"`, for seven refusals | `"NoUploads"` for `begin` alone. `"UploadClosed"` for `write`, `finish`, `end` and `answer`. `"NoEventStreams"` for a call that goes both ways |

The codes in this second table are diagnostic: a minor version may rename them again.

### Names of generated fields {#names}

Why: the rule that turns a name of a model into a name in Blood split some words in the middle.
`ETag` became `e_tag`, `CRC32C` became `crc32_c`, `OAuth` became `o_auth`, `GiB` became `gi_b`.
1.0.0 [freezes the rule](/project/compatibility#names) for the whole major version, so this was
the last time to put it right.

| 0.7.0 | 1.0.0 | Where |
|---|---|---|
| `e_tag` | `etag` | Amazon S3, S3 Control, CloudFront and others. `aws.s3transfer.Uploaded.etag` and `Downloaded.etag` too |
| `checksum_crc32_c`, `ChecksumAlgorithm.CRC32_C` | `checksum_crc32c`, `ChecksumAlgorithm.CRC32C` | Amazon S3, S3 Control, S3 Tables |
| `InventoryOptionalField.E_TAG` | `InventoryOptionalField.ETAG` | Amazon S3 |
| `v_cpu_count`, `default_v_cpus`, `total_v_cpus`, ... | `vcpu_count`, `default_vcpus`, `total_vcpus`, ... | EC2, Lambda and others |
| `memory_mi_b`, `size_in_mi_b`, `memory_gi_b_per_v_cpu`, `size_in_gi_b`, ... | `memory_mib`, `size_in_mib`, `memory_gib_per_vcpu`, `size_in_gib`, ... | EC2, Lambda and others |
| `o_auth_...`, `get_o_auth_token`, `O_AUTH_...` | `oauth_...`, `get_oauth_token`, `OAUTH_...` | Fields, operations and constants of several services |
| `..._na_n`, `qn_a_...`, `qn_a_intent_configuration` | `..._nan`, `qna_...`, `qna_intent_configuration` | A few services; the last is Lex Models V2 |
| `desiredv_cpus`, `maxv_cpus`, `minv_cpus`, `unmanagedv_cpus` | `desired_vcpus`, `max_vcpus`, `min_vcpus`, `unmanaged_vcpus` | Batch |
| `..._m_bps` | `..._mbps` | EC2: `baseline_throughput_in_mbps`, `maximum_throughput_in_mbps` |
| `..._b_box` | `..._bbox` | Location |
| `lo_ra_wan...`, `LO_RA_WAN` | `lorawan...`, `LORAWAN` | IoT Wireless |
| `wi_fi_...` | `wifi_...` | IoT Wireless, IoT Managed Integrations, Location |
| `f_sx_...`, `F_SX` | `fsx_...`, `FSX` | SageMaker, Config, MGN |
| `d_do_s` | `ddos` | WAFv2 |
| `r_studio_...`, `R_STUDIO_...` | `rstudio_...`, `RSTUDIO_...` | SageMaker |
| `x_ray_...`, `enable_x_ray`, `X_RAY` | `xray_...`, `enable_xray`, `XRAY` | Application Insights, RUM, X-Ray |
| `get_o_tel_enrichment`, `start_o_tel_enrichment`, `stop_o_tel_enrichment`, `update_o_tel_enrichment` | `get_otel_enrichment`, `start_otel_enrichment`, `stop_otel_enrichment`, `update_otel_enrichment` | CloudWatch: the four operations |
| `a_ws_...` | `aws_...` | DataZone, OpenSearch Serverless |
| `v_motion`, `v_san`, `v_tep`, `v_center`, `edge_v_tep` | `vmotion`, `vsan`, `vtep`, `vcenter`, `edge_vtep` | EVS |
| `..._ser_de`, `..._SER_DE` | `..._serde`, `..._SERDE` | Firehose, Glue |
| `io_t`, `IO_T_...`, `AWS_IO_T`, `IO_TCA_CERTIFICATE` | `iot`, `IOT_...`, `AWS_IOT`, `IOT_CA_CERTIFICATE` | Config, IoT, Signer |
| `saa_s_...` | `saas_...` | Kendra, Marketplace Catalog |
| `m_lflow_config` | `mlflow_config` | SageMaker |
| `auth_tt_l`, `iat_tt_l` | `auth_ttl`, `iat_ttl` | Security Hub |
| `ia_c` | `iac` | Security Hub |
| The services `Sesv2`, `Wafv2`, `SimpleDbv2`, `Resiliencehubv2` | `SesV2`, `WafV2`, `SimpleDbV2`, `ResiliencehubV2` | `aws.sesv2.SesV2.Live`, and so on. The package names did not change |

Over the 459 services that is 437 names in 57 packages: 407 fields, 18 operations, 7 constants,
4 service types and 1 function. The rows from `desiredv_cpus` on came after that count, when the
words that are names of their own (`vCPU`, `FSx`, `DDoS`, `IoT`, `SaaS`, `TTL`, `OTel`, `X-Ray`
and others) were made whole: 162 more declarations in 24 packages, 107 fields, 51 constants and
4 operations. In the twelve checked-in clients it is the fields and constants of `aws.s3`,
`aws.s3control`, `aws.ec2` and `aws.lambda` in the first five rows, and the two `..._mbps` fields
of `aws.ec2`.

Some names keep a word of one letter on purpose, where the letter is the word: the names of
Amazon Q, the axes `x`, `y` and `z`, `top_k` and `top_p`, `dns_a_record`. And brand names stay
ordinary words: `my_sql`, `postgre_sql`, `graph_ql`, `git_hub`, `dev_ops`, `java_script`,
`open_id`, `mac_os`.

The second function of a pair keeps its name from now on. Where a model has an operation whose
own name comes out as that of a variant, `GetObjectStream` beside `GetObject`, the variant is
`get_object_stream` and the operation of the model takes a number, `get_object_stream_2`. In
0.7.0 it was the other way round.

## Change your tests {#tests}

### A fake of a generated service {#fakes}

Why: every operation of a generated service now has a body, which fails with the code
`NotProvided`. So a layer that stands in for a service writes the operations the test uses and
nothing else. That is also what lets a patch release add an operation without breaking the layer.

```blood
// 0.7.0: wrap the real client over a call that reaches nothing, and pass the rest on
priv layer OneObject: aws.s3.S3 needs { aws.s3.S3 } {
    fn get_object(input: aws.s3.GetObjectRequest) -> aws.s3.GetObjectOutput fails { aws.Error } { ... }
    ..
}
provide { aws.Call.Offline, aws.s3.S3.Live, OneObject } { ... }

// 1.0.0: give the one operation
priv layer OneObject: aws.s3.S3 {
    fn get_object(input: aws.s3.GetObjectRequest) -> aws.s3.GetObjectOutput fails { aws.Error } { ... }
}
provide { OneObject } { ... }
```

- The 0.7.0 form still compiles and still works.
- An operation the 1.0.0 form does not give fails with `aws.error.NOT_PROVIDED`, a `Config` error
  whose message names the operation, where the 0.7.0 form failed as `Offline`.
- A layer that wraps a generated service to pass calls on still ends in `..`. Without it, a call
  it does not write now gets `NotProvided` and compiles, where in 0.7.0 the layer did not compile.
- A fake that answers with a stream still needs an `aws.Call` in scope to read it, and
  `aws.Call.Offline` is still that: [Testing](/guide/testing#streams).

### A test that provides `aws.Call.Live` {#clock}

`aws.Call.Live` needs `std.sys.Clock`. Add `std.sys.Clock.Test` to the `provide`:

```blood
provide { std.sys.Random.Fixed, Loopback(body), std.sys.Clock.Test, aws.Call.Live(config), aws.sqs.Sqs.Live } { ... }
```

A `main` that needs `std.sys.Host` changes nothing. A function of your own that provides
`aws.Call.Live` and declares its needs adds `std.sys.Clock` to them.

### A test of retries {#retry-tests}

- A test that provides `aws.Call.Retry` adds `std.sys.Random.Fixed`.
- A test that asserts how long the layer slept asserted a time between half the bound and the
  bound. With `aws.Call.Retry` the pause is anywhere below the bound, 0 included: assert the
  bound, or provide `aws.Call.Retry.Simple` to keep the old pauses.
- A test that counts the headers of a request finds two more behind `aws.Call.Retry`.

## What behaves differently {#behaviour}

Nothing here fails to compile. Read each line once.

### `aws.Call.Retry` is the standard strategy {#retry-default}

A program that keeps the text `aws.Call.Retry(aws.RetryPolicy {})` gets another layer than it
had.

| | 0.7.0 | 1.0.0 |
|---|---|---|
| Pause before the second try | 50 to 100 ms | 0 to 499 ms |
| Pause before the third try | 100 to 200 ms | 0 to 999 ms |
| `base_delay_ms`, by default | 100 | 500 |
| A retry quota | None | 500 tokens for each service, under one `provide` of the layer. With none left, a failed call is not sent again |
| `Retry-After`, `x-amz-retry-after` | Not read | Honoured, up to `max_delay_ms` |
| Headers on every try | None | `amz-sdk-invocation-id` and `amz-sdk-request`, both signed |
| Needs | `std.sys.Clock` | `std.sys.Clock`, `std.sys.Random` |

Why: this is what the AWS SDKs do, and what a service that is failing expects of its clients.
To keep what you had, write `aws.Call.Retry.Simple(aws.RetryPolicy { base_delay_ms: 100 })`.
[Retries](/guide/retries-logging) has both.

### An HTTP date in another zone than GMT is refused {#http-dates}

A timestamp in a header whose zone is not `GMT`, `UTC`, `UT`, `Z`, `+0000` or `-0000` fails the
answer as `MalformedResponse`. 0.7.0 read it as if it were GMT.

Why: the date it gave was wrong by the offset of the zone, and nothing said so. The services of
AWS send GMT. A gateway of your own in front of one may not.

### A message of an event stream is at most 25,296,912 bytes {#event-bound}

A longer message fails the stream as `MalformedEvent`. In 0.7.0 the bound was
{{ $size(1073741824) }}.

Why: a message is whole in memory, and its length is the first thing a peer says. The new bound
is 24 MiB of payload, the most the CRT's own decoder takes, with room for headers.

### A JSON member given twice {#json-twice}

A JSON object in an answer that names one member of a structure twice is refused, as
`MalformedResponse`, whatever the structure. In 0.7.0 a structure whose reader the generator
writes out read the last of the two, and only a structure whose reader is derived refused it.

No service of AWS is known to send one. [Limits](/project/limits#json-twice) has the rule.

### A union answered with more than one member is refused {#union-members}

A union has one member set. An answer that sets two is refused, as `MalformedResponse`, in every
protocol: two known members, a known one beside one this client does not know, or two it does not
know. In 0.7.0 such an answer was read as one of them, the first in some protocols and the last
in others. A member that is `null` does not count, and neither does `__type`.

### `aws.epoch_seconds` rounds down {#epoch-seconds}

`aws.epoch_seconds(t)` gives the whole seconds of `t` rounded down, as the wire formats do. In
0.7.0 it cut towards zero, which differs before 1970 only: one nanosecond before the epoch is
`-1` now, and was `0`.

### A date beyond 2262 {#far-dates}

Unchanged in what is read: a date beyond what the type holds is read as the end of its range.
New is a way to ask: `aws.is_far_future(t)` and `aws.is_far_past(t)`. (Since 2.0.0 such a date
[fails the call](#behaviour-2-0-0).)

### The generated code is larger {#size}

{{ $n($t.generated_lines) }} lines over the {{ $n($t.generated_services) }} clients, where 0.7.0 had 1,883,709. The
difference is the JSON of the structures with a timestamp, which the generator writes out. Only
clients of the JSON protocols grew.

## After the move

- `blood check`, until nothing is left.
- `blood test`.
- Read [Compatibility](/project/compatibility#your-side) once: the rules there keep a program
  compiling from 1.0.0 on.

## From a release before 0.7.0 {#before-0-7}

Only the latest release is maintained, so a program on an earlier release moves all the way. What
0.5.0 and 0.6.0 changed comes first on that way, then the sections above, from the lowest up.

### Unions, from 0.4.0 {#unions-0-5}

This is the breaking change of 0.5.0: code that builds or reads a union no longer compiles until it
is rewritten.

| | 0.4.0 | 0.5.0 |
|---|---|---|
| Build | `AttributeValue { s: .Some(v) }` | `AttributeValue.S(v)`, or `.S(v)` where the type is known |
| Read one member | `if value.s is .Some(s) { ... }` | `if value is .S(s) { ... }` |
| Read several | a chain of `if value.member is .Some(x)` | a `match`, with an arm for `.Unknown(name)` or `_` |
| Read an event | `if event.content_block_delta is .Some(b) { ... }` | `match event { .ContentBlockDelta(b) => ..., _ => () }` |
| Send an event | `AudioStream { audio_event: .Some(e) }` | `AudioStream.AudioEvent(e)` |
| A member without data | a member of the type `Unit`, set to `.Some(Unit {})` | `.Member(Unit {})` |
| No member set | `AttributeValue {}` | `AttributeValue.Unknown("")`, which cannot be sent |

A variant is called as the member is in the model, with a capital first letter: `s` is `S`,
`contentBlockDelta` is `ContentBlockDelta`, and `NULL` stays `NULL`.

The table is the one of 0.5.0. In 1.0.0 `Unknown` carries an `aws.UnknownMember` in place of a
`str`, so its last line reads `AttributeValue.Unknown(aws.UnknownMember {})`:
[`Unknown` holds a structure](#unknown).

### Defaults of the models, from 0.4.0 {#defaults-0-5}

A required member with a model default is sent with that default where 0.4.0 sent the zero value.
Code that built a structure without naming such a member sends something else than it did:
`assignment_required` of the `PutApplicationAssignmentConfigurationRequest` of AWS Single Sign-On
Admin (`aws.ssoadmin`) is `true` when the literal does not name it, and was `false`. Name the
member to send the zero value.

### Errors, from 0.4.0 {#errors-0-5}

Nothing has to change: every operation fails with `aws.Error` as before, and `e.is(code)` matches
as before. Three things are worth knowing:

- `aws.ErrorKind` has one variant more, `Wait`, for a [waiter](/guide/pagination-concurrency#waiters)
  that ends without what was waited for. A `match` on the kind that names every variant and has no
  arm for `_` needs one.

- A layer of your own that builds an `aws.Error` again field by field, to add a request id or to
  change a message, drops `headers` and `body`, and `error.of` then finds no member. Start from
  `e.clone()` and set the field that changes.
- An `aws.Error` of a service is larger: it holds the headers and the body of the error response,
  at most 1 MiB of body, and `clone()` copies them.

### Amazon S3, from 0.4.0 {#s3-0-5}

This changes in 0.5.0 for a program that changes no line:

- **`put_object`, `upload_part` and the other operations that [take a checksum by
  default](/guide/s3#checksums) send two more headers**, `x-amz-sdk-checksum-algorithm: CRC32` and `x-amz-checksum-crc32`, and the signature
  covers them.
- **An operation S3 refuses without a checksum sends a CRC32 where 0.4.0 sent `Content-MD5`**:
  `delete_objects`, `put_bucket_tagging` and the like. A `content_md5` you give yourself is still
  sent as it is. A request that names `MD5` as its `checksum_algorithm` is refused.
- **`get_object`, `get_object_annotation` and `get_part` send `x-amz-checksum-mode: ENABLED`**,
  unless the request has a `range`, and an answer that states a checksum is checked. A call that
  returned damaged bytes fails as `ChecksumMismatch`, and behind a retry layer it is sent again
  first. A streamed answer can now fail at its end: see [above](/guide/s3#checksums).
- **A store that speaks the protocol of S3 may refuse those headers.** Set both fields of
  `aws.Config` to `.WhenRequired`, or `AWS_REQUEST_CHECKSUM_CALCULATION=when_required` and
  `AWS_RESPONSE_CHECKSUM_VALIDATION=when_required` with `aws.Config.from_env()`. What is left then
  is the CRC32 of the operations that require a checksum, where 0.4.0 sent `Content-MD5`.
- **A word in one of those two variables that is neither `when_supported` nor `when_required`**
  fails `aws.Config.from_env()`, as `InvalidChecksumSetting`.
- **An error S3 sends after a 200 is sent again** by a retry layer when its code is a retryable
  one: see [above](/guide/s3#multipart-upload).
- **A test that compares the headers of a request** sees the new ones.

And for code that implements or calls the runtime's own interfaces: `aws.Call` and `aws.Signer` each
have one more operation, `presign`, with a body that fails as `NoPresigning`, so a layer without it
compiles. `aws.Config` has two more fields, and `aws.Request` and `aws.RestOp` have more too, all
with defaults. `aws.Body` is built with `aws.Body.checked` where an answer states a checksum, and
`aws.checksum.check` takes the path of the request between the algorithms and the answer:
`aws.checksum.check(answers, path, resp)`.

### Endpoints, from 0.4.0 {#endpoints-0-5}

Three things change in 0.5.0 for a program that changes no line:

- **DynamoDB, DynamoDB Streams, EventBridgeV2 and Kinesis go to another host** when the account is
  known: from the credentials, or for DynamoDB from the ARN of a table. A DynamoDB call that went to
  `dynamodb.eu-west-1.amazonaws.com` goes to `{account}.ddb.eu-west-1.amazonaws.com`. Whatever names
  the regional host, a firewall or the allow-list of a proxy, has to allow the new one. Or the program
  sets `account_id_endpoint_mode: .Disabled`, or `AWS_ACCOUNT_ID_ENDPOINT_MODE=disabled` with
  `aws.Config.from_env()`, and its calls go where 0.4.0 sent them. A program with `endpoint_url` is
  not affected. Credentials name an account only where their source does: see
  [Credentials](/guide/credentials#account).
- **The same four services cost one more credentials lookup for each call** with `aws.crt.Live`.
  `.Disabled` removes it. And a call to one of them whose credentials cannot be had fails with the
  error of the credentials before its endpoint is resolved.
- **The Timestream operations with a discovered endpoint are refused** as `NoEndpointDiscovery`
  where they were sent to the regional endpoint. Add `aws.Call.Discovery(config)` after
  `aws.Call.Live(config)`. A program that asked `DescribeEndpoints` itself and built its client with
  `endpoint_url`, as [Limits](/project/limits#discovery) shows it, goes on working unchanged.

And for code that implements or calls the runtime's own interfaces: `aws.Credentials` has a
fourth field, `account_id`, empty by default. `aws.Signer` has two more operations about the
caller, `account_id()` and `key_id()`, which answer nothing unless a signer says otherwise.
`aws.Request` has the field `address`, a `str` in 0.5.0, and `aws.Api` the fields `discovery` and `discovered`, all
with defaults. `aws.crt.Native.credentials_get` takes two more arguments and there is a new entry,
`blood_aws_credentials_identity`, so `shim.c` and `crt.blood` go together: build and install the CRT
again from the new tag.

### Endpoints, from 0.5.0 {#endpoints-0-6}

One change of 0.6.0 breaks source code:

- **`aws.Request.address` is an `aws.DiscoveredAddress`, where it was a `str`.** A program that
  set `address` to a URL no longer compiles. Only `aws.Call.Discovery` builds the value, and it is
  good for the service it was discovered for alone. A program that sent a call to an address of
  its own that way sets `endpoint_url` in the `aws.Config` of a client for that address instead,
  as [Limits](/project/limits#discovery) shows it. A request that names no address needs no
  change.

And this changes for a program that changes no line:

- **`aws.Config.from_env()` reads `AWS_ENDPOINT_DISCOVERY_ENABLED`**, and the other variables of
  [the table above](/guide/endpoints#settings). A word in it that is not `true`, `false` or `auto` fails
  `from_env()` as `InvalidEndpointDiscovery`. With `true` and `aws.Call.Discovery` in the stack,
  the 46 operations of DynamoDB that can be discovered ask `DescribeEndpoints` first. With `false`,
  the Timestream operations that must be discovered are refused as `EndpointDiscoveryRequired`.
- **A discovered call that the service answers with the status 421** is sent once more to an
  address asked for anew, as one answered `InvalidEndpointException` is.
- **A Multi-Region Access Point and a directory bucket no longer fail as `UnsupportedAuth`**:
  the first fails as `NoSigV4A` with a signer that does not sign SigV4A, and the second as
  `NoS3ExpressSession` without `aws.Call.S3Express`.
- **An S3 Control call that names an ARN of another region is refused**, as `NoEndpoint`, unless
  `s3_use_arn_region` is set: see [S3 Control](/guide/endpoints#s3-control). A client of S3 Control generated
  with 0.5.0 sent such a call to the region of the ARN.

`aws.Api`, `aws.Config` and `aws.Request` have more fields, all with defaults.
