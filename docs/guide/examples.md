---
title: The example programs
description: The programs that run end to end against AWS Emulator in CI - what each one shows, what it creates, what the emulator has to refuse, and the layer that writes every try to the log.
---

# The example programs

The `examples` package holds {{ $facts.examples.length }} programs, each a whole `main` with its
wiring. CI builds all of them and runs them against AWS Emulator on every push. One more program,
[`kinesis`](#kinesis), is not in the package: CI generates its client and runs it there too. Nor is
[`lambda_function`](#lambda_function), which is no client of AWS but a function for AWS Lambda,
nor [`lambda_extension`](#lambda_extension), an extension that runs beside one.

The first eleven show how the library is used. The six after them are there for what they prove:
each has the emulator refuse or answer something a unit test can only script, and the last of them,
[`load`](#load), does it from many tasks at once, for minutes.
[What is tested](/project/testing#emulator) has the whole list, with what the emulator cannot serve.

| Program | What it shows | Does it write? |
|---|---|---|
| [`examples.list.main`](#list) | Two services behind one runtime, pagination | No |
| [`examples.handwritten.main`](#handwritten) | A service declared by hand: KMS | No |
| [`examples.sqs.main`](#sqs) | A queue's life, parallel sends, an error matched by its code | Creates and deletes the queue `blood-aws-example` |
| [`examples.dynamodb.main`](#dynamodb) | A table's life, a conditional put that is refused | Creates and deletes the table `blood-aws-example` |
| [`examples.scheduler.main`](#scheduler) | A restJson1 service: path, query and body | Creates and deletes the schedule group `blood-aws-example` |
| [`examples.s3.main`](#s3) | A restXml service: objects, tags, multipart, listing | Creates and deletes a bucket, and refuses one that exists |
| [`examples.iam.main`](#iam) | Two awsQuery services: STS and IAM | Creates and deletes the role `/blood-aws/blood-aws-example-role` |
| [`examples.sns.main`](#sns) | An awsQuery service next to an awsJson one | Creates and deletes a topic and a queue named `blood-aws-example-fanout` |
| [`examples.ec2.main`](#ec2) | The ec2Query service | Creates and deletes a VPC, a subnet and a security group. Starts no instance |
| [`examples.bedrock.main`](#bedrock) | Answers read as a stream of events: a model on Amazon Bedrock | No. Against AWS itself its two calls to a model are paid for |
| [`examples.eventbridgev2.main`](#eventbridgev2) | An rpcv2Cbor service: the operation in the path, CBOR in the body | Creates and deletes the event bus `blood-aws-example` |
| [`examples.signatures.main`](#signatures) | What a service makes of a wrong signature: 21 requests, each refused or answered as it has to be | Creates and deletes the bucket `blood-aws-example-signatures` |
| [`examples.waits.main`](#waits) | Generated pages and waiters in six protocols | Creates and deletes two tables, a bucket with three objects, two roles, a VPC with six subnets, two event buses and two schedule groups, named after `blood-aws-example-waits` |
| [`examples.s3checks.main`](#s3checks) | The checksums of S3, an upload of unknown length, presigned URLs for another program | Creates and deletes the bucket `blood-aws-example-s3checks` |
| [`examples.lambda.main`](#lambda) | AWS Lambda: two functions listed over two pages, an answer as a stream of events, a throttled call that is sent again | Creates and deletes a role and two functions, `blood-aws-example-lambda` and `blood-aws-example-lambda-2` |
| [`examples.session.main`](#session) | Temporary credentials from STS `AssumeRole`, used to sign | Creates and deletes the role `blood-aws-example-session` |
| [`examples.load.main`](#load) | A run under load: 64 tasks at once for minutes through one client stack, every answer held against what was sent | Creates and deletes 65 queues, a table and a bucket named after `blood-aws-example-load` |
| [`kinesis`](#kinesis), outside the package | A client that is not checked in: Amazon Kinesis, awsJson1.1 | Creates and deletes two streams named `blood-aws-example-kinesis-1` and `-2` |

In the sources quoted on this page a union is an `enum`: `.S(value)` in the DynamoDB program, and
`match event { .ContentBlockDelta(block) => ... }` in the Bedrock one.

## Running them

Against AWS Emulator, all of them or some:

```sh
scripts/integration.sh
scripts/integration.sh sqs s3
scripts/integration.sh load
```

"All of them" is all but [`load`](#load), which runs for minutes and is run by its name. For
`s3checks`, `lambda`, `session`, `load` and `kinesis` the script does more than run the program:
[Scripts](/reference/scripts#integration) says what, and what it needs for it.

Against a real account, one at a time, with credentials where
[the default chain](/guide/credentials) looks:

```sh
AWS_REGION=eu-west-1 blood run examples.list.main
```

::: warning They create and delete resources
Only `list`, `handwritten` and `bedrock` create nothing, and `bedrock` asks a model,
which is paid for. Run the others against an emulator, or in an account where the names above are
free and creating them is fine.
:::

Every program ends the same way: `main` provides the stack, runs, and prints `e.describe()` and
returns 1 when anything failed. A program that makes something deletes it whether or not its middle
part worked, and a call that had to be refused and went through fails the run: the exit status is the
check that CI makes. Three helpers do that for all of them:

<<< @/.vitepress/excerpts/examples-helpers.blood

### Every try in the log {#traced}

A program that fails in CI leaves a log and nothing else. `examples.Traced` is a layer of
<SourceLink path="examples/examples.blood" /> that writes one line to standard error for every try
of every call: the service, the operation, the method and the path, then the status and the request
id, or the failure with its code, its message and the body of the refusal. A path or a body of more
than 600 bytes is cut.

It wraps `aws.Call`, and stands right after `aws.Call.Live`, beneath the retry layer, so it sees
each try and not the call as a whole. It counts them too: `examples.Tries.count()` is how the
Lambda program knows that a throttled call was sent three times. The programs `waits`, `s3checks`,
`lambda`, `session` and `kinesis` provide it:

```blood
aws.Call.Live(config),
examples.Tries.Counted,
examples.Traced,
aws.Call.Retry(aws.RetryPolicy { max_attempts: 3 }),
```

It is part of the examples, not of the library. [Your own layer](/guide/retries-logging#your-own-layer)
shows how such a layer is written.

### Against AWS itself {#real-aws}

On every push these programs run to their end against AWS Emulator. Nine of them have also run
to their end on AWS, as they are, in the part `examples` of the
[proof on AWS](/project/aws-proof#parts), which passed: `list`, `handwritten`, `sqs`, `dynamodb`,
`sns`, `s3`, `s3checks`, `signatures` and `eventbridgev2`. The others have met the emulator alone.
Against a real account, expect what an emulator does not do:

- **Names stay taken for a while.** SQS refuses a queue's name for 60 seconds after the queue was
  deleted, and a deleted table, schedule group or event bus is still being deleted for a moment.
  Running `sqs`, `sns`, `dynamodb`, `scheduler` or `eventbridgev2` twice in a row can fail at the
  first call.
- **What a run leaves behind stops the next one.** The names are fixed, so a run that is interrupted
  between creating and deleting leaves a table, a role, a group, a bus or a bucket that the next run
  finds in its way: it fails at creation and deletes nothing. Delete the leftover by its name from
  the table above. `s3` refuses a bucket that already exists for the same reason: it would empty it.
- **AWS is eventually consistent.** A VPC, a security group, a role or a queue policy may not be
  visible to the very next call. `iam` waits for its role to be assumable, `dynamodb` for its table
  and `eventbridgev2` for its bus; `ec2` and `sns` do not wait, and may fail on a slow day.

## list

Lists the SQS queues and the DynamoDB tables of a region, a page at a time. It only reads, so it is
the one to try first against a real account. <SourceLink path="examples/list.blood" />

It asks for each page with
[`aws.sqs.pages.list_queues` and `aws.dynamodb.pages.list_tables`](/guide/pagination-concurrency#pages),
where a loop would hand the token on [by hand](/guide/pagination-concurrency#pagination).

::: details Source
<<< @/../examples/list.blood{blood}
:::

## handwritten

KMS `GenerateRandom` and `ListKeys`, from a service declared in the example itself, with no generated
package. [A service by hand](/guide/handwritten-service) walks through it.
<SourceLink path="examples/handwritten.blood" />

::: details Source
<<< @/../examples/handwritten.blood{blood}
:::

## sqs

Creates a queue, sends a message, sends three more in parallel with `std.tasks.for_n_bounded`, receives,
deletes, and matches the error of a queue that does not exist. <SourceLink path="examples/sqs.blood" />

::: details Source
<<< @/../examples/sqs.blood{blood}
:::

## dynamodb

Creates a table, puts and reads an item, and has a conditional put refused. The put asks DynamoDB
to send the item that is there with the refusal, and the example reads it from the error with
`aws.dynamodb.error.of(e)`: see [the members of an error](/guide/errors#members). <SourceLink path="examples/dynamodb.blood" />

::: details Source
<<< @/../examples/dynamodb.blood{blood}
:::

## scheduler

Creates, reads, updates, lists, tags and deletes a schedule with EventBridge Scheduler: a restJson1
service, where the members of a request go to the path, the query string and a JSON body.

It needs an IAM role named `blood-aws-example` that EventBridge Scheduler may assume. AWS refuses a
schedule whose role does not exist, and so does AWS Emulator: `scripts/integration.sh` makes the role
there with the AWS CLI. <SourceLink path="examples/scheduler.blood" />

::: details Source
<<< @/../examples/scheduler.blood{blood}
:::

## s3

Puts, heads and reads an object and a range of it, reads it once more through a
[presigned URL](/guide/s3#presigned), tags it, copies it, uploads another in two parts,
reads that one back [as it arrives](/guide/streams) and compares its SHA-256 with what was sent,
writes a third of 3 MiB [as it comes](/guide/streams#uploads), a piece of 64 KiB at a time, and
reads it back the same way, lists with pagination and deletes in a batch.
It also moves an object of 5 MiB and eleven bytes up and down with the
[transfer manager](/guide/s3#transfer-manager), and so needs `std.tasks.Tasks`.

The bucket is deleted at the end with everything in it, so the program refuses a bucket that already
exists. Bucket names are shared by all of AWS: against the real service, give it a name that no
bucket has with `BLOOD_AWS_EXAMPLE_BUCKET`. Against the emulator the default will do.
[Amazon S3](/guide/s3) explains the calls. <SourceLink path="examples/s3.blood" />

::: details Source
<<< @/../examples/s3.blood{blood}
:::

## iam

Asks STS who is calling. Then creates, reads, tags, lists and assumes a role, gives it an inline
policy, and has a second role of that name refused. STS and IAM are awsQuery services: a request is a
form and an answer is XML. <SourceLink path="examples/iam.blood" />

::: details Source
<<< @/../examples/iam.blood{blood}
:::

## sns

Subscribes a queue to a topic, publishes with message attributes, receives the message from the
queue and lists the subscription: an awsQuery client and an awsJson client behind the same `aws.Call`.
<SourceLink path="examples/sns.blood" />

::: details Source
<<< @/../examples/sns.blood{blood}
:::

## ec2

Lists regions and zones, then creates a VPC, a subnet and a security group with two ingress rules, and
finds them again by tag and filter. EC2 is the one ec2Query service: a form whose lists are numbered,
and XML whose lists are sets of `<item>`. Nothing in it costs money: it starts no instance.
<SourceLink path="examples/ec2.blood" />

::: details Source
<<< @/../examples/ec2.blood{blood}
:::

## bedrock

Asks a model on Amazon Bedrock one question twice and reads both answers
[as they arrive](/guide/streams#events). `ConverseStream` answers with an event for each thing that
happens: the text in pieces, why the answer stopped, what it cost. `InvokeModelWithResponseStream`
answers with chunks of the model's own answer, as bytes. Then it asks a model that does not exist,
which has to be refused before a stream begins.

It creates nothing. Against AWS itself the two calls are paid for, and the account needs access to
the model: `amazon.nova-lite-v1:0`, or the one `BLOOD_AWS_EXAMPLE_MODEL` names. The request of the
second call is the model's own, and the one here is Amazon Nova's: for any other model that call is
left out. AWS Emulator runs no model, and answers with a text of its own in the same events.
<SourceLink path="examples/bedrock.blood" />

::: details Source
<<< @/../examples/bedrock.blood{blood}
:::

## eventbridgev2

Creates an event bus with EventBridgeV2 and waits for it to take events. Then reads it back, lists
it, tags it, puts an event on it, has a second bus of that name refused, and deletes it.
EventBridgeV2 is an [rpcv2Cbor](/services/protocols#rpcv2cbor) service: the path of a request names
the operation, and the request and its answer are one CBOR map each. It is the one program here
that speaks that protocol. <SourceLink path="examples/eventbridgev2.blood" />

::: details Source
<<< @/../examples/eventbridgev2.blood{blood}
:::

## signatures

Sends 21 requests, each written and signed by hand and sent with the transport alone, so
that nothing between the signer and the service can put a changed request right. Fourteen have to
be refused and seven answered: each request that has to be refused stands beside the same request
left as it was signed, which has to be answered. The requests are `ListQueues` of Amazon SQS,
`ListBuckets` of Amazon S3, and one `PutObject` into a bucket made for it and deleted after it,
`blood-aws-example-signatures` (`BLOOD_AWS_EXAMPLE_BUCKET` names another). Nothing stays.

What has to be refused: a request signed with another secret, one whose body or whose signed
header was changed after it was signed, one signed by a key nobody knows, one signed an hour ago,
one not signed at all, and a presigned URL that was changed or is past its time. The signer
written in Blood (`aws.sigv4`) and the signer of the stack (`aws.Signer`, the CRT's) both sign.

The `PutObject` is the case of a body changed in the protocol of S3, whose signature covers a
header that states the hash of the body: the upload as it was signed is answered, the same with
another body is refused, as `XAmzContentSHA256Mismatch` or `SignatureDoesNotMatch`, and a `GET`,
the seventh request that has to be answered, shows that the object is still the body that was
signed.

The codes are those of AWS Emulator: `SignatureDoesNotMatch`, `RequestTimeTooSkewed` and
`AccessDenied`. AWS words some of them by the protocol of the service, `InvalidSignatureException`
and `AccessDeniedException` for a JSON service and `InvalidAccessKeyId` for S3, and the program
takes those too. Each line it prints says which code came. On every push it runs against the
emulator; on AWS it ran in the part `examples` of the [proof on AWS](/project/aws-proof#parts),
which passed.

One case proves less than it seems. The emulator finds the service of a request in the credential
scope of its signature, so a request without a signature finds no service there and is refused
with 404 `UnknownService`. That is a refusal, and not one by the check of a signature.
<SourceLink path="examples/signatures.blood" />

::: details Source
<<< @/../examples/signatures.blood{blood}
:::

## waits

Calls the [generated pages and waiters](/guide/pagination-concurrency#pages) in every protocol that
has both: DynamoDB (awsJson1_0), Amazon S3 (restXml), IAM (awsQuery), EC2 (ec2Query) and
EventBridgeV2 (rpcv2Cbor), and the pages of EventBridge Scheduler (restJson1), which has no waiter.

Each part makes a few things, waits for them with the waiter of the model, lists them a page at a
time with pages so small that there has to be more than one, deletes them and waits until they are
gone. The waiters pause one to two seconds here, through `aws.WaitOptions`: the pauses of the models
are longer, twenty seconds for a table.

It also waits for what does not come, so that the way a wait gives up is run as well: a bucket of
Amazon S3, a role of IAM and a VPC of EC2 that are not there. Each of those waits has to end as
`WaiterTimeout`, and after at least two requests, which shows that it looked again before it gave
up. Where making or deleting takes time, the tables of DynamoDB, the program checks that the waiter
asked at least twice. The [Kinesis](#kinesis) program does the same in awsJson1.1: it waits for a
stream that exists to be gone.

Everything is named `blood-aws-example-waits`. Against the real service, name a bucket no one has
with `BLOOD_AWS_EXAMPLE_BUCKET`. <SourceLink path="examples/waits.blood" />

::: details Source
<<< @/../examples/waits.blood{blood}
:::

## s3checks

The [checksums](/guide/s3#checksums) of Amazon S3, checked and not only sent:

- It puts an object with a checksum of each of CRC32, CRC32C, CRC64NVME, SHA-1 and SHA-256, and
  reads each back with the checksum S3 states of it, which the client holds the bytes against. The
  five checksums of the body are written in the program, so the value S3 states is held against
  one this client did not compute during the run.
- For each of the five algorithms it states a checksum that is the one of another body, which S3
  has to refuse as `BadDigest` with status 400, and the object must not be there afterwards.
- For each of the five it reads an object through a transport that changes one byte of it on the
  way. The client has to fail as `ChecksumMismatch`, after the retry layer asked three times.
- It writes an object [as it comes](/guide/streams#uploads) with a CRC64NVME in the
  [trailer](/guide/s3#trailer-checksums) behind the body.
- It hands the [transfer manager](/guide/s3#transfer-manager) a body of unknown length, which
  turns out to be two parts.
- It puts and gets an object with [presigned URLs](/guide/s3#presigned) alone.

Two more ways to run it are for a program that is not this client. `scripts/integration.sh` uses
them with curl: curl puts an object with one URL, reads it back with another, and a URL that was
good for one second has to be refused.

```sh
blood run examples.s3checks.main -- urls DIR    # the bucket, and curl files in DIR
blood run examples.s3checks.main -- clean       # the object of those URLs and the bucket
```

`urls` writes `put.curl`, `get.curl` and `expired.curl` into `DIR`, each a file of options for
`curl --config`: the URL, the method and the headers the signature covers. Whoever reads those
files can use the bucket for five minutes.

It makes the bucket `blood-aws-example-s3checks`. `BLOOD_AWS_EXAMPLE_BUCKET` names another, and has
to against AWS. <SourceLink path="examples/s3checks.blood" />

::: details Source
<<< @/../examples/s3checks.blood{blood}
:::

## lambda

AWS Lambda, a restJson1 service. It makes a role and two functions, waits for them with the
waiter of the model, invokes the first, reads the same answer as a
[stream of events](/guide/streams#events) with `InvokeWithResponseStream`, and lists the functions
a page at a time: it has to find both, on two pages or more.

Then it leaves the function no concurrency at all, so that Lambda answers every `Invoke` with 429
`TooManyRequestsException`. [`aws.Call.Retry`](/guide/retries-logging) sends the call three times
and gives up, and the program fails unless it counted three tries. With the concurrency back, the
same call is answered.

Against AWS Emulator its last step shows a fault of the emulator. The emulator answers
`DeleteFunction` with status 204 and a body, and aws-c-http refuses a 204 that announces a body as
a protocol error. The retry layer sends the delete again, and that try finds the function gone. The
program takes a delete that was sent more than once and ends in `ResourceNotFoundException` as
deleted, and says how many times the delete was sent. [What is tested](/project/testing#emulator-bug) has the report.
<SourceLink path="examples/lambda.blood" />

::: details Source
<<< @/../examples/lambda.blood{blood}
:::

## session

Temporary credentials at work. It makes a role that trusts its own account, assumes it with STS
`AssumeRole`, and signs with what STS hands back: a key, a secret and a session token. It asks STS
who the session is, and the answer has to be the session of the role, where the credentials of the
default chain answered with the caller. Then it asks once more with the same key and secret and no
session token, which has to be refused.

`scripts/integration.sh session` follows it with the container credentials of the default chain:
[Scripts](/reference/scripts#integration). <SourceLink path="examples/session.blood" />

::: details Source
<<< @/../examples/session.blood{blood}
:::

## load

*New in 1.0.0.* The library [under load](/project/testing#load). Every other program makes its
calls one after the other, or three at once. This one runs 64 tasks at once through one
`aws.crt.Live` and one `aws.Call.Retry`, for minutes, and holds every answer against what was sent.
With the default 16 connections to a pool, most of its calls wait for a connection first.

It has three parts:

1. **Steady**, two minutes. Each task makes one round trip after the other: a message sent to the
   task's own queue, received and deleted; an item put, read back with a consistent read and
   deleted; an object of 0 bytes, of 1 KiB and of 1 MiB put with a checksum and read back; an object
   of 2 MiB [written as it comes](/guide/streams#uploads) with a CRC64NVME behind it and
   [read as it arrives](/guide/streams#bytes); a listing of the task's four objects in two pages.
   The bodies follow from the number of the task and of the round, so the program knows what has to
   come back, and a task only asks for what is its own: an answer that went to the wrong task is a
   mismatch.
2. **Refusals**, twenty seconds. Between every two round trips a task makes a call that has to be
   refused: a queue, a key or a table that is not there, in each of the three protocols, one with
   no body at all (`HeadObject`) and one on the connections of the answers that are read as they
   arrive. Each has to be refused with the code that was meant, and the round trips beside them go
   on succeeding.
3. **Cancellation**, six rounds. Half the tasks make calls that are cut off after 300 milliseconds,
   by a `with_timeout` around them, and one more by `Task.cancel`: a `ReceiveMessage` that waits on
   a queue nobody sends to, an object of 1 MiB on its way up or down, a body that is being read as
   it arrives. Each has to end as `Cancelled`. The other half make round trips meanwhile, and
   afterwards all 64 make one at once, on the pools the cut-off calls were in.

It prints, for each part, a line for every operation with its calls and the median, the 99th
percentile and the longest of their latencies, the calls a second, how many requests the retry
layer sent again, every failure by its code, and how many round trips of each kind agreed with what
was sent. Every ten seconds it prints the resident memory of the process and its open descriptors,
which it reads from `/proc/self`: on Linux, that is. Elsewhere it says that it reads neither, and
concludes nothing from them.

The run fails when

- a call fails that was not meant to, after whatever the retry layer made of it;
- an answer is not what was sent, or a refusal is not the one that was meant;
- the calls the client stack saw are not the calls the tasks accounted for;
- the memory of the process at rest, after the steady part or at the end, is more than 32 MiB
  above its memory at rest twenty seconds into the steady part. "At rest" is a moment when no call
  is under way and the allocator has handed back what is free. The log says how small a leak that
  would have caught: the margin divided by the calls made in between;
- the process holds more descriptors than its tasks and its pools account for, at work or at rest;
- no call was cut off in the third part.

| Variable | Default | |
|---|---|---|
| `BLOOD_AWS_LOAD_SECONDS` | 120 | How long the steady part runs |
| `BLOOD_AWS_LOAD_TASKS` | 64 | How many tasks, 2 to 200 |
| `BLOOD_AWS_LOAD_REFUSAL_SECONDS` | 20 | How long the second part runs |
| `BLOOD_AWS_LOAD_CANCEL_ROUNDS` | 6 | How many rounds the third part has |
| `BLOOD_AWS_LOAD_SETTLE_SECONDS` | 20 | When the memory is first read at rest |
| `BLOOD_AWS_LOAD_MEMORY_MARGIN_MIB` | 32 | How much the memory at rest may grow after that |

It deletes what it made whatever the run came to: every object and the bucket, the table, the
queues. Its bucket holds some 200 MiB while it runs. Everything is named
`blood-aws-example-load`. Against the real service, name a bucket no one has with
`BLOOD_AWS_EXAMPLE_BUCKET`, and expect to pay for many thousands of requests.
<SourceLink path="examples/load.blood" />

::: details Source
<<< @/../examples/load.blood{blood}
:::

## kinesis

Amazon Kinesis Data Streams, an awsJson1_1 service, through a client that is not checked in. The
program is <SourceLink path="scripts/emulator/kinesis.blood" />, outside the `examples` package,
because it does not compile until its client is there. `scripts/integration.sh kinesis` copies the
workspace into a temporary directory, generates the client into that copy with
`blood run aws.codegen.main -- add kinesis`, puts the file among the examples of the copy and runs
it there. The clone is not touched.

It makes two streams, waits for them with the waiter of the model, puts three records and reads
them back, lists the streams a page at a time, reads two failures by their codes, deletes the
streams and waits until they are gone. It also waits for a stream that exists to be gone, which
has to end as `WaiterTimeout` after at least two requests.

It also tries `SubscribeToShard`, which answers with a stream of events over HTTP/2. Whatever comes
of that is said and fails nothing: AWS Emulator speaks HTTP/1.1 on its port, so that call proves
nothing there. See [Limits](/project/limits#streaming).

To run it yourself, in a clone:

```sh
blood run aws.codegen.main -- add kinesis
cp scripts/emulator/kinesis.blood examples/kinesis.blood
# add `Dep { name: "aws.kinesis", ... }` to examples/package.blood, as aws.ec2 is there
AWS_REGION=us-east-1 blood run examples.kinesis.main
```

::: details Source
<<< @/../scripts/emulator/kinesis.blood{blood}
:::

## lambda_function

*New in 1.3.0.* A function for AWS Lambda, written with
[`aws.lambda_runtime`](/guide/lambda): it answers the requests of an HTTP API with a greeting.
It is a package of its own, <SourceLink path="examples/lambda_function" />, outside the
`examples` package: that one depends on `aws.crt`, and this function is built as a program that
needs no C library. It is no command to run by hand, since Lambda starts a function:

```sh
baws lambda package examples.lambda_function.main    # writes function.zip
scripts/check-lambda.sh                              # packages it and runs it under AWS's emulator
```

It creates nothing, and calls no service of AWS. CI runs it under the emulator of the Lambda
Runtime API that AWS publishes. It ran on AWS Lambda, on x86-64 and on arm64, in the part
`lambda` of the [proof on AWS](/project/aws-proof#ran), which passed.
[A Lambda function](/guide/lambda) goes through its source.

::: details Source
<<< @/../examples/lambda_function/function.blood{blood}
:::

## lambda_extension

*New in 1.5.0.* An external extension for AWS Lambda, written with
[`aws.lambda_runtime`](/guide/lambda#extensions): it runs beside a function, counts its
invocations, and says so in the log when the execution environment ends. Like `lambda_function`
it is a package of its own, <SourceLink path="examples/lambda_extension" />, built as a program
that needs no C library, and no command to run by hand:

```sh
baws lambda package examples.lambda_extension.main --extension watcher   # writes extension.zip
scripts/check-lambda.sh                              # runs it beside lambda_function, under AWS's emulator
```

It creates nothing, and calls no service of AWS. It has run under the emulator, on x86-64, and
not on AWS Lambda.

*New in 1.6.0.* With `WATCHER_TELEMETRY=1` in the environment of the function, it also
subscribes to the [Lambda Telemetry API](/guide/lambda#telemetry), and says in the log what
Lambda reports of each invocation and how many lines the function wrote. With
`WATCHER_TELEMETRY=tcp`, new in 1.7.0, it asks for the same [over
TCP](/reference/lambda-runtime#telemetry-tcp). The emulator takes the
subscription and sends nothing, which the extension says; what it does with a delivery is tested
against a scripted Telemetry API.

::: details Source
<<< @/../examples/lambda_extension/extension.blood{blood}
:::

::: details Source, with telemetry
<<< @/../examples/lambda_extension/telemetry.blood{blood}
:::

## The snippets of this guide

The code on the other pages of this guide lives in the same package, in
<SourceLink path="examples/guide.blood" /> and <SourceLink path="examples/guide_tests.blood" />, so
`blood check` compiles it and `blood test` runs it. [This website](/project/website#snippets) says how
the pages include it.
