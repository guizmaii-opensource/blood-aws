---
title: Upgrading from 0.7 to 1.0
description: Every change a program written for blood-aws 0.7.0 has to make for 1.0.0 - timestamps, renamed functions and fields, the retry layers, error codes, tests - and what behaves differently without a line changing.
---

# Upgrading from 0.7 to 1.0

1.0.0 is the first version that [promises to keep programs compiling](/project/compatibility).
Before it could, the names and types that 0.7.0 got wrong had to be put right, so this is the
release with the most to change. This page lists all of it, grouped by what you do:

1. [Move to the new version](#move), and generate your own clients again.
2. [Rename](#rename): the compiler finds every one of these.
3. [Change your tests](#tests).
4. [Read what behaves differently](#behaviour): the compiler finds none of these.

What travels on the wire did not change, but for the retry layer's two headers and what is
listed under [behaviour](#behaviour).

## Move to the new version {#move}

- **Blood.** 1.0.0 is written for Blood {{ $facts.blood_version }}, as 0.7.0 was.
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
if aws.is_far_future(at) { /* the service said "never": 9999-12-31 */ }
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
| `e.is("NotFound")`, and the 16 other names of [an error response without a code](/guide/errors#status-codes) | Still works. `e.is(aws.error.NOT_FOUND)` is the form to write: the 17 names have constants, all stable |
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
New is a way to ask: `aws.is_far_future(t)` and `aws.is_far_past(t)`.

### The generated code is larger {#size}

{{ $n($t.generated_lines) }} lines over the 459 clients, where 0.7.0 had 1,883,709. The
difference is the JSON of the structures with a timestamp, which the generator writes out. Only
clients of the JSON protocols grew.

## After the move

- `blood check`, until nothing is left.
- `blood test`.
- Read [Compatibility](/project/compatibility#your-side) once: the rules there keep a program
  compiling from 1.0.0 on.
