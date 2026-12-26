---
title: A service by hand
description: Declare the operations you need and let the aws.Client deriver write the client - no generator involved.
---

# A service by hand

A generated client is not special. It is a `service` declaration with two attributes, and a deriver
writes the client from it when your program is compiled. You can write such a declaration yourself: for
a service no client is checked in for, for an operation the generator leaves out, or to keep a program
down to the three operations it calls.

<SourceLink path="examples/handwritten.blood" /> does it for AWS Key Management Service, whole:

<<< @/../examples/handwritten.blood{blood}

```sh
AWS_REGION=us-east-1 blood run examples.handwritten.main
```

## The service

`@aws.api` describes the service. Its values come from the service's Smithy model, or from the
service's API reference:

<!--@include: @/.vitepress/excerpts/keys-api.md-->

`endpoint_rules` is the one key a declaration by hand usually leaves out, as the one above does. The
service is then taken to live at its regional endpoint,
`https://{endpoint_prefix}.{region}.{suffix of the region's partition}`, which is right for KMS and
wrong for a global service such as IAM: see [Where a call goes](/guide/endpoints#by-hand).

`Kms.api()` returns that description as an [`aws.Api`](/reference/api/call#aws-Api), a structure a
layer that logs or measures may read from `req.api`. A test that writes one as a literal, or an
`aws.Request`, names what has no default and leaves the rest out: `sdk_id`, `endpoint_prefix`,
`signing_name` and `protocol` of an `aws.Api`, and `api`, `method`, `path` and `operation` of an
`aws.Request`. Since 1.0.0 `version`, and the `headers` and `body` of a request, have defaults as
well. The attribute itself still wants its `version`.

`@derive(aws.Client)` writes two things from the declaration: `Kms.api()`, which returns that
description, and the layer `Kms.Live`, which needs `aws.Call`. Declare the service
`pub shareable service` so that it can be called from parallel tasks.

## The operations

Each operation takes no parameter or one input structure, returns nothing or one output structure, and
fails with `aws.Error`. Its `@aws.op` names the operation as the model does:

<!--@include: @/.vitepress/excerpts/keys-op.md-->

The deriver refuses anything else when the program is compiled, and says why: an operation with two
parameters, a protocol it does not speak, a REST operation without a method.

## The structures

Which derives a structure needs depends on the protocol, because the protocol decides how it travels.

| Protocol | Input derives | Output derives | Members carry |
|---|---|---|---|
| awsJson1_0, awsJson1_1 | `std.Json` | `std.Json` | `@std.Json(rename: "...", omit_empty: true)` |
| restJson1 | `aws.RestInput` | `aws.RestOutput` | `@aws.Http(...)`, and `std.Json` on what travels in the body |
| restXml | `aws.RestInput` | `aws.RestOutput` | `@aws.Http(...)`, and `aws.Xml` on what travels in the body |
| awsQuery, ec2Query | `aws.Query` | `aws.Xml` | `@aws.Query(...)` and `@aws.Xml(...)` |
| rpcv2Cbor | `aws.Cbor` | `aws.Cbor` | `@aws.Cbor(name: "...")` |

All of them also derive `Default`, and give optional members the default `.None`, so that a request
names only what it sets.

In a JSON service, as above, a member is renamed to its name in the model, and `omit_empty: true`
keeps an unset member out of the request.

### A timestamp {#timestamps}

A timestamp is a `std.time.Timestamp`. In a header, a query parameter, a path, an XML body, a form
and a CBOR body the derivers write and read it, in the form of its place. Where the service wants
another form, the member says which, with the key `time` of its attribute: `"date-time"`,
`"http-date"` or `"epoch-seconds"`.

```blood
@aws.Http(header: "x-expires", time: "date-time")
pub expires: Option<std.time.Timestamp> = .None
```

A JSON body is the exception. `std.Json` has no form for a `std.time.Timestamp`, so
`@derive(std.Json)` is refused for a structure that holds one, and the structure needs its
`impl std.Json` written by hand. That is what the generator does for every such structure, and
the quickest way to write one is to copy one: `ScheduleGroupSummary` in
<SourceLink path="aws/scheduler/types.blood" />, or `TtJson` in
<SourceLink path="aws/time_tests.blood" />, which has a member of each form. The functions such
an `impl` calls are in `aws.internal`, which is
[outside the compatibility promise](/project/compatibility#not-covered): a structure written this
way may need a change with a minor version. A structure that keeps its timestamps out of the
JSON body, or declares them as `i64` or `str` and converts, is not exposed to that.

A structure with a timestamp that is not an `Option` cannot derive `Default` either: give the
field an initializer, `= std.time.Timestamp { ns: 0 }`.

Both go away if Blood takes
[anomalyco/blood#7262](https://github.com/anomalyco/blood/issues/7262).

For the other protocols, the quickest way to see what a declaration looks like is a generated one. This
is a REST input, where each member says where it travels:

<<< @/.vitepress/excerpts/generated-rest.blood

[Attributes and derivers](/reference/attributes) lists every key of `@aws.Http`, `@aws.Xml`,
`@aws.Query` and `@aws.Cbor`, and [Protocols](/services/protocols) what each protocol puts on the
wire.

## Wiring it

`Kms.Live` goes where a generated client goes: after `aws.Call.Live`. Everything else on this site
applies to it unchanged: retries, logging, your own layers, the test doubles.

## By hand or generated?

- **By hand** when you need a few operations and want to read every line your program depends on.
- **Generated** when you want the service as AWS describes it: every operation, every member, the
  documentation, the error codes. See [Generating a service](/guide/generating).

The two can live in one program. They are the same kind of code.
