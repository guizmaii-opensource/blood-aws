---
title: Calling services
description: How requests are built and answers read - optional members, enums, unions, maps, timestamps, blobs and recursive structures.
---

# Calling services

An operation is a function of its service. It takes one request structure, or nothing, returns one
response structure, or nothing, and fails with `aws.Error`:

<<< @/../examples/guide.blood#call-request{blood}

The function that calls it needs the service, here `aws.sqs.Sqs`. Nothing else is passed in.

## Names

The generator keeps AWS's names and gives them Blood's spelling.

| In the model | In Blood | |
|---|---|---|
| The service `SQS`, `DynamoDB` | `aws.sqs.Sqs`, `aws.dynamodb.DynamoDb` | The package is the service's id in lower case, the service the id in UpperCamel |
| The operation `SendMessage` | `send_message` | |
| The member `QueueUrl`, `MD5OfMessageBody` | `queue_url`, `md5_of_message_body` | |
| The structure `SendMessageRequest` | `aws.sqs.SendMessageRequest` | As it is |
| The error `QueueDoesNotExist` | `aws.sqs.error.QUEUE_DOES_NOT_EXIST` | A constant: see [Errors](/guide/errors) |

The page of each [checked-in client](/services/) lists its operations with both names, and
[Generating a service](/guide/generating#names) has the rules.

## Required and optional members

A member the model requires is a plain field. Every other member is an `Option` that defaults to
`.None`, so a request names only what it sets, as the request above does. A response is read the same
way: what the service did not send is `.None`.

<<< @/../examples/guide.blood#call-optional{blood}

::: warning A required member that is missing from an answer
It decodes as its zero value: an empty text, `0`, `false`. It is not an error. A few required
members start at the default their model gives and decode as it: see
[Limits](/project/limits#defaults).
:::

## Types

| In the model | In Blood |
|---|---|
| string | `str` |
| boolean | `bool` |
| byte, short, integer, long | `i8`, `i16`, `i32`, `i64` |
| float, double | `f32`, `f64` |
| bigInteger, bigDecimal | `i64`, `f64` |
| timestamp | `std.time.Timestamp`, Blood's own: see [Timestamps](#timestamps) |
| blob | `aws.Blob` |
| document | `std.json.Value` |
| list | `Vec<T>` |
| map | `Map<str, V>` |
| structure | a structure of the same name |
| union | an `enum` with one variant for each member, and `Unknown`: see [Unions](#unions) |
| enum, or a string with the older `enum` trait | a structure with one `value`, and a constant for each value |
| intEnum | `i32` |

### Enums

<<< @/../examples/guide.blood#call-enum{blood}

An enum is not a closed set here. AWS adds values to its enums over time, and a client generated
before that must still read the answer. This is what the generator writes:

<<< @/.vitepress/excerpts/generated-enum.blood

The `impl` under the constants says that the enum travels as its `value`.
[Generated packages](/reference/generated-packages#enums-blood) says why it is written out.

### Unions

::: warning Changed in 0.5.0
In 0.4.0 and the releases before it a union was a
structure in which every member is optional: `aws.dynamodb.AttributeValue { s: .Some(text) }` to
build one, `if value.s is .Some(s)` to read one, and nothing checked that exactly one member is set.
[Upgrading from 0.4.0](/project/limits#unions-upgrading) has the two forms side by side.
:::

A union is an `enum` with one variant for each member, which carries the member's value. A variant is
called as the member is in the model, with a capital first letter. Write the one you mean, and read
the one it is with a `match`:

<<< @/../examples/guide.blood#call-union{blood}

Every union has one more variant, `Unknown(aws.UnknownMember)`. AWS adds members to its unions over
time, and a client generated before that must still read the answer: a member it does not know is
read as `Unknown`, and `member.name` is the name of the member. Its content is not kept.
`Unknown(aws.UnknownMember {})` is a union of which no member is set, and what `Default` gives:
`member.is_unset()` tells it.

A union has one member set. An answer that sets more than one is refused, as `MalformedResponse`,
in every protocol: two known members, a known one with one this client does not know, or two it
does not know. A member that is `null` is not set, and neither is the `__type` of a JSON body.

End a `match` on a union with `_`, as the snippet does, and not with `.Unknown(_)`. A newer model
adds variants, and [an update that only adds](/project/compatibility#generated) comes in a patch
release: a `match` that names every variant stops compiling then.

Up to 0.7.0 the variant was `Unknown(str)`. [Upgrading](/guide/upgrading#unknown) has the change.

An `Unknown` cannot be sent. A call whose input holds one fails before anything goes out, with
`aws.Error { kind: .Config, code: "InvalidRequest" }`. So a value that was read as `Unknown` cannot
be written back.

A member that carries no data is a variant that holds the empty structure `Unit` of the package:
`.Idle(Unit {})`. [Generated packages](/reference/generated-packages#unions) shows what the generator
writes.

### Lists and maps

<<< @/../examples/guide.blood#call-map{blood}

### Timestamps

A timestamp is a `std.time.Timestamp`, the type of Blood's standard library: nanoseconds since
the epoch, with `std.time` for arithmetic and formatting.

<<< @/../examples/guide.blood#call-timestamp{blood}

How it is written is the library's affair, and the type does not say it. A timestamp travels in
the default form of where it is, unless its model fixes another:

| Where | Default form |
|---|---|
| A JSON body | A number of seconds since the epoch, with milliseconds |
| An XML body, a form, a query parameter, a path | RFC 3339 text |
| A header | An HTTP date |
| A CBOR body | Seconds since the epoch under tag 1 |

Where the model fixes a form, the generator writes it beside the member, as
`time: "epoch-seconds"`, `time: "date-time"` or `time: "http-date"` in the member's
[attribute](/reference/attributes#time). The type stays the same.

The library adds four functions to the type:

| Function | What it gives |
|---|---|
| `aws.from_epoch_seconds(seconds)` | The instant of whole seconds since the epoch. Seconds beyond what the type holds give the nearest end |
| `aws.epoch_seconds(t)` | The whole seconds of `t`, rounded down as the wire formats round, before 1970 too: one nanosecond before the epoch is `-1` |
| `aws.is_far_future(t)` | Whether `t` is the last instant the type holds, which is what a date beyond it is read as |
| `aws.is_far_past(t)` | The same for the first |

A `std.time.Timestamp` reaches from 1677 to 2262. A service that sends `9999-12-31T23:59:59Z` for
"never" is read as the end of that range, and `aws.is_far_future` tells that from a real date:
[Limits](/project/limits#dates).

`std.time.Timestamp` has no `Default`. For a structure with a required timestamp the generator
writes `impl std.Default` out, and `default()` gives such a member the epoch, 1970-01-01.

Up to 0.7.0 a timestamp was one of four types of the library, `aws.Timestamp`, `aws.DateTime`,
`aws.HttpDate` and `aws.EpochSeconds`. [Upgrading](/guide/upgrading#timestamps) has the lines to
change.

### Blobs

<<< @/../examples/guide.blood#call-blob{blood}

A blob is whole in memory. Where the model marks the body of an answer as a stream of bytes, as it
does for the object in S3's `GetObject`, the operation has a second function that hands it over piece
by piece: see [Streams](/guide/streams). Any other blob comes whole, the payload of Lambda's `Invoke`
for one.

The same holds for a blob that is sent. Where the model marks the body of a request as a stream of
bytes, as it does for the object in S3's `PutObject`, the operation has a second function,
`put_object_upload`, that takes the body [piece by piece](/guide/streams#uploads). Any other blob
goes whole.

### Structures that hold themselves

A structure cannot hold itself directly, so where the model has a cycle the generator puts one member
behind `aws.Boxed<T>`: one `T` on the heap, written and read as the `T` it is. The value of a union's
variant can be behind one too.

<<< @/../examples/guide.blood#call-boxed{blood}

`aws.Boxed.new(value)` makes one, `.view()` reads it, `.get()` gives a copy.

### Members named like a keyword

A member whose name is a keyword of Blood is written as a raw identifier. `type` is the common one:

<<< @/../examples/guide.blood#call-keyword{blood}

## Operations without input or output

An operation whose model has no input takes nothing, and one without output returns nothing. The
client's page shows each signature.

## What a call does

A call returns when AWS has answered or the call has failed. It does not return a future: the task
that makes it waits. To make several calls at once, see
[Pagination and parallel calls](/guide/pagination-concurrency).

Two kinds of operations return before their answer is whole, and hand over the rest as it arrives: a
body of any size, and a stream of events. Two more take what they send as it comes: a request body
of any size, and events that are sent while the service answers. [Streams](/guide/streams) has all
four.

A call fails with an [`aws.Error`](/guide/errors) and, unless a [retry layer](/guide/retries-logging)
is provided, is sent once.

## Copies from another region {#presigned-copies}

*New in 0.6.0.* In 0.5.0 such a call was sent as the input says it, and the caller made the URL.

Ten operations copy something from another region and take, in a member of their input, a
presigned URL of the same operation in the region of the source. The service of the region the
copy is for shows that URL to the source region, which is how the source region learns that the
caller may read the source. No model says so. The AWS SDKs fill the member by hand, and so does
`aws.Call.Live`, as botocore does:

| Service | Operations |
|---|---|
| Amazon EC2 | `CopySnapshot` |
| Amazon RDS | `CopyDBClusterSnapshot`, `CopyDBSnapshot`, `CreateDBCluster`, `CreateDBInstanceReadReplica`, `StartDBInstanceAutomatedBackupsReplication` |
| Amazon Neptune | `CopyDBClusterSnapshot`, `CreateDBCluster` |
| Amazon DocumentDB | `CopyDBClusterSnapshot`, `CreateDBCluster` |

- **Name the source region.** EC2's input has `source_region` in its model. Where the model of
  an operation has no such member, the generator adds `source_region` to its input, and it is the
  client's alone: it is not sent.
- **The URL is made when the source region is another than `aws.Config.region_name`** and the
  input states no URL. It is a `GET` of the same operation with the same input and
  `DestinationRegion` set to the region of the call, for the endpoint of the source region, good
  for one hour, with no signed header but `host`.
- **A copy inside one region is sent as the input says it.** The service needs no URL for it.
  botocore presigns that one too.
- **A URL the input states is left alone**, and so is a call under settings that name no region.
- **A signer that presigns nothing** answers `NoPresigning`, as a signer of your own does that
  only signs requests. The call then goes out without the URL, as it did in 0.5.0. Any other
  failure of the presigning fails the call, and nothing is sent: a source region that is not a
  region name fails as `InvalidRegion`.
- **With `endpoint_url`** the URL is for that address and its signature for the source region.
  Where the host name of the address holds the region of the call, as that of an interface
  endpoint of a VPC does, the URL has the source region in its place.
- **A fake `aws.Call` in a test** is handed the call as the input says it. Only `aws.Call.Live`
  makes the URL.

The request says so in `aws.Request.copy`, which the generated client sets from
[`presigned_url` and `sends_regions`](/reference/attributes#op) of the operation:

<<< @/.vitepress/excerpts/presigned-copy.blood

The test below sends RDS's `CopyDBSnapshot` through the signer written in Blood and compares the
form with the one botocore sends:

<<< @/.vitepress/excerpts/test-presigned-copy.blood

None of the ten has met AWS or the emulator. What the services make of the URL is not tested.

## What the generator leaves out

An operation the generator cannot get right is left out, with its reason, and the rest of its
service is generated. A client's page lists the ones it lacks.
<template v-if="$t.skipped_operations === 0">On today's models no operation is left out.</template>
<template v-else>Operations left out today: {{ $n($t.skipped_operations) }}. [Coverage](/services/) names them.</template>
[Limits](/project/limits#streaming) has the forms the generator does not take.
