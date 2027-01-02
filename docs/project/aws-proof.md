---
title: Proof on AWS itself
description: A workflow, started by hand, that runs blood-aws against a real AWS account - a function and an extension on AWS Lambda, real events of ten sources, signatures and credentials, signed URLs of Amazon CloudFront, tokens for two caches and a database, a trace in AWS X-Ray - what each part shows, in which run each part passed on AWS, what the runs found, and what a run costs.
---

# Proof on AWS itself

Through 1.6.0 everything on this site was held against AWS's published test vectors, AWS's
emulators and AWS's documentation, and nothing against AWS. This page is
about what changed that in 1.7.0: a workflow of GitHub Actions that makes real things in a real
account, asks them through the library, and deletes them. [Limits](/project/limits#not-verified)
says, thing by thing, what that leaves.

## What has run on AWS {#ran}

The workflow has run in an account of the maintainer, in `us-east-1`, from GitHub Actions,
with a role assumed through OpenID Connect and no stored key. It ran for 1.7.0, on
29 December 2026, for [2.0.0](#ran-2-0-0) and [2.1.0](#ran-2-1-0), on 31 December 2026, and for
[2.2.0](#ran-2-2-0), on 2 January 2027.

### The code of 1.7.0 {#ran-1-7-0}

Each of the seventeen parts has passed there, over three runs of 29 December 2026, and a fourth run of that day had five
of them pass again, on the commit that carries the version 1.7.0. No run had every part pass:

| Part | Passed on AWS |
|---|---|
| `lambda`, `events`, `signing`, `examples`, `telemetry`, `streams`, `cloudfront`, `elasticache`, `rds`, `mrap` | In <a :href="$facts.repository + '/actions/runs/52484656115'" target="_blank" rel="noreferrer">run 52484656115</a>, of every part but `refresh`, at commit `66cef68`. The other six parts failed in it |
| `app`, `transfer`, `memorydb` | In <a :href="$facts.repository + '/actions/runs/52497813578'" target="_blank" rel="noreferrer">run 52497813578</a>, of the six that had failed, at commit `5de30f0`. `credentials`, `load` and `services` failed in it |
| `credentials`, `load`, `services`, `refresh` | In <a :href="$facts.repository + '/actions/runs/52510162253'" target="_blank" rel="noreferrer">run 52510162253</a>, of those four, at commit `1fc0161` |
| `lambda`, `events`, `signing`, `examples`, `telemetry`, once more | In <a :href="$facts.repository + '/actions/runs/52520762159'" target="_blank" rel="noreferrer">run 52520762159</a>, of those five, at commit `e30436c`, which carries the version 1.7.0 |

Between the runs, what had failed was changed, in the library or in the proof:
[What the parts found](#found). So the ten parts of the first row passed before those
changes. Five of them ran once more after all of them, in the last row, and passed; `streams`,
`cloudfront`, `elasticache`, `rds` and `mrap` did not run again for 1.7.0. The changes to the library after `66cef68` are the chunks of
a streamed upload, the name of a host without an address,
`baws lambda package --dynamic`, and one of the Lambda runtime (an invocation handed with
`Connection: close`). The parts `transfer`, `services` and `app` ran with them, and so did
`lambda`, `events` and `examples` in the last row. After `1fc0161`, 1.7.0 changes pages of this site,
the version number, and the pin of AWS's models with what is written from it: the catalog of
`baws add`, the line of each checked-in client that records the commit, and the table of
the part `services`, which has [one call more](#services). No part ran
on AWS between that move of the models and the runs of 2.0.0. The last job of each of the four runs found nothing left in the
account.

**Nothing of 1.7.1 was run against AWS.** 1.7.1 is a patch release, of what a review of the
code found after 1.7.0, and its fixes are tested offline: the proof was not run again, so
every run of the table is of the code of 1.7.0 or of a commit before it. What 1.7.1 changes of
the proof itself is [who may update the stack](#run), which role a run may assume, and that
the jobs which hold credentials of AWS read no cache.

**Nothing of 1.8.0 was run against AWS either.** 1.8.0 is 1.7.1 on Blood 0.0.27: the runs
of the table were built by Blood 0.0.26, and the proof was not run again with the newer
compiler. No code of the runtime, of the binding or of a generated client changed for it,
comments aside, and it is tested offline.

**Nor was anything of 1.8.1**, which is 1.8.0 on Blood 0.0.28: no line of code changed for
it, comments aside, and the proof was not run again with that compiler either.

What those passes showed, with figures of the run of 29 December 2026 in which each part
passed, so of the code of 1.7.0:

- **`app`**: four functions that link the CRT started on AWS Lambda, on x86-64, and called
  AWS as their execution role, packaged as the part packages them:
  `baws lambda package --dynamic` on a runner of Ubuntu 24.04, with a CRT built in a
  container of Ubuntu 22.04. Events of Amazon S3, Amazon SQS and DynamoDB Streams reached
  them. The same on arm64 was `skipped`: such a function is built on the processor it runs
  on, and the runner is x86-64.
- **`transfer`**: 314,577,121 bytes went up in 38 parts, four at once, and came back in 38
  ranges, the same file. The same bytes were written as they came, 1 MiB at a time, with a
  CRC64NVME behind them, and S3 kept that checksum: the chunks of 64 KiB and more are taken.
  A streamed body that changed on the way was refused (`BadDigest`). A directory bucket took
  five calls under one session, and a bucket in `us-west-2` was reached from `us-east-1`
  through `aws.Call.S3Redirect`.
- **`memorydb`**: a cluster of one node took the token (`AUTH`, then `PING`), and answered
  one that was changed with `WRONGPASS`.
- **`credentials`**: 28 checks passed and three were `skipped`, which name what stands in
  for them (a person who signs in, the part `app`, the part `refresh`). Among the 28: the
  container endpoint inside a build of AWS CodeBuild, the metadata service of an EC2
  instance with a token (IMDSv2), a role three profiles deep, `credential_process`, and a
  clock half an hour off, ahead and behind, where a call was refused as
  `RequestTimeTooSkewed` and then taken, signed by the time of the service.
- **`refresh`**: a program whose credentials are those of a role, by a profile, called STS
  every twenty seconds or so. After 601 seconds the chain handed out new credentials, before
  the first ended, and 30 calls had been answered meanwhile. A session of 900 seconds held
  aside was refused as `ExpiredToken` once it had ended, and the chain still signed 909
  seconds after its first credentials.
- **`load`**: 74,799 items were put and 74,799 read back by 200 tasks in 150 s, none failed
  and none was sent again. On the table DynamoDB throttles, `Simple` made three tries and
  the standard strategy four in each of six calls, and the quota of 10 tokens ran out: of
  eight calls, six that were throttled were not sent again. 5,000 messages went through
  Amazon SQS with none lost and none twice. Kinesis took all 5,000 records, with no partial
  failure.
- **`services`**: of the 377 calls, 336 were `denied`, 15 `ok`, 13 `unreachable`, 6
  `refused`, 6 `bare`, and one `unreadable`: `ListFragments` of Kinesis Video Archived
  Media, which is [a line of `known.tsv`](#services). Every refusal named its request, in
  each of the six protocols that had one.
- **`telemetry`**: the sampler fetched the two sampling rules of the account and decided by
  the one of the run. After its first report the rule still borrowed; after the second,
  X-Ray had assigned it a quota, and the sampler took it.
- **`streams`**: the five checks of Bedrock ran, and passed; none was skipped.
- **`lambda`**: asked for telemetry over TCP, AWS Lambda took the subscription, and the
  extension read two reports off the stream.

### The code of 2.0.0 {#ran-2-0-0}

2.0.0 changes how the library reads errors, answers and events, its retries and its Lambda
runtime, and the programs of the proof were changed with it. Sixteen of the seventeen parts have
passed with its code, over three runs of 31 December 2026. `refresh` was not run, and no run had
every part pass:

| Part | Passed on AWS |
|---|---|
| `lambda`, `events`, `signing`, `examples`, `telemetry` | In <a :href="$facts.repository + '/actions/runs/52897726744'" target="_blank" rel="noreferrer">run 52897726744</a>, of those five, at commit `d289785` |
| The same five once more, and `credentials`, `streams`, `mrap`, `cloudfront`, `services`, `elasticache`, `transfer`, `memorydb` | In <a :href="$facts.repository + '/actions/runs/52900459850'" target="_blank" rel="noreferrer">run 52900459850</a>, of every part but `refresh`, at commit `d289785`. `load`, `app` and `rds` failed in it |
| `load`, `app`, `rds` | In <a :href="$facts.repository + '/actions/runs/52907746602'" target="_blank" rel="noreferrer">run 52907746602</a>, of those three, at commit `5323a07` |

`load` and `app` failed for one cause, which was in the programs of the proof and not in the
library: [what Amazon SQS leaves out of an answer](#found-2-0-0). `rds` failed before it reached the
library: `AuthorizeSecurityGroupIngress`, which the part asks of Amazon EC2 with the AWS CLI, was
answered `Unavailable`, "The service is unavailable. Please try again shortly." Between the two
commits four files changed, all of them programs under `aws-proof/`, so the library is the same in
the three runs. The last job of each of them found nothing left in the account.

What these runs do not show of 2.0.0: the renewal of credentials, which is the part `refresh`; and
[an answer that AWS Lambda refuses](/reference/lambda-runtime#refused), one that is too large or
too late, which no part provokes.

### The code of 2.1.0 {#ran-2-1-0}

Sixteen of the seventeen parts passed with the code of 2.1.0, in one run of 31 December 2026. `refresh`
was not run. Unlike for 2.0.0, every part passed at a single commit.

**This run was built with Blood 0.0.28.** 2.1.0 then moved to Blood 0.0.29, and the proof ran again on
1 January 2027, at `d88b648`
([run 53078953735](https://github.com/guizmaii-opensource/blood-aws/actions/runs/53078953735)). Fifteen
parts passed. `telemetry` failed: the collector accepted the two spans, and X-Ray showed no trace after
five minutes. It then passed in five runs in a row
([53081637253](https://github.com/guizmaii-opensource/blood-aws/actions/runs/53081637253), at the same commit, is the first).
The cause of the failure is not known: the spans the program exports are the same with both
versions of Blood, apart from their ids and times. Since then, when X-Ray shows no trace, the part prints
the log of the collector, which says what it sent to X-Ray.


| Part | Passed on AWS |
|---|---|
| `examples`, `streams`, `events`, `telemetry`, `app`, `services`, `load`, `elasticache`, `rds`, `lambda`, `credentials`, `mrap`, `transfer`, `memorydb`, `signing`, `cloudfront` | In <a :href="$facts.repository + '/actions/runs/52944698553'" target="_blank" rel="noreferrer">run 52944698553</a>, of every part but `refresh`, at commit `4c3f860` |

The last job of the run found nothing left in the account.

This run does not test:

- the library built with Blood 0.0.29;
- the renewal of credentials, which is the part `refresh`;
- [a response that AWS Lambda refuses](/reference/lambda-runtime#refused), which no part tests;
- [what 2.1.0 adds](/guide/upgrading#new-2-1-0). No program of the proof uses the new event fields, a
  tumbling window, or the new functions for retries and dates. They are tested offline only.

### The code of 2.2.0 {#ran-2-2-0}

Sixteen of the seventeen parts passed with the code of 2.2.0, built with Blood 0.0.30, on 2 January 2027.
`refresh` was not run. The parts did not all pass at one commit: `app` passed only after one of its checks
was changed.

| Part | Passed on AWS |
|---|---|
| `signing`, `rds`, `examples`, `credentials`, `elasticache`, `events`, `services`, `cloudfront`, `memorydb`, `transfer`, `mrap`, `load`, `streams`, `lambda`, `telemetry` | In <a :href="$facts.repository + '/actions/runs/53223823997'" target="_blank" rel="noreferrer">run 53223823997</a>, of every part but `refresh`, at commit `4ca9058`. `app` failed in it |
| `app` | In <a :href="$facts.repository + '/actions/runs/53235279429'" target="_blank" rel="noreferrer">run 53235279429</a>, of that part alone, at commit `2b55e6e` |

`app` failed on one check, the partial batch response. The check sends several messages, one of which
always fails, and looks at the messages that Lambda delivers in the same batch as that one. Lambda delivered
the failing message alone, so the check had nothing to look at. Every other check of `app` passed. Two more
runs of `app` missed in the same way: <a :href="$facts.repository + '/actions/runs/53228504382'" target="_blank" rel="noreferrer">run 53228504382</a>
and <a :href="$facts.repository + '/actions/runs/53231946347'" target="_blank" rel="noreferrer">run 53231946347</a>.

The check sent five messages. In the last run where it had passed, with the code of 2.1.0, only one of the
other four came with the failing one. Commit `2b55e6e` makes it send ten: nine that succeed and one that
fails. In the run that passed, one of the nine came in a batch with the failing message, and Lambda did not
deliver it again. The check still depends on how Lambda groups messages, so it can miss again.

Between the two commits one file changed, `aws-proof/app/driver.blood`, so the library is the same at
both. The function and the library code that this check tests did not change in 2.2.0. The last job of
each of the four runs found nothing left in the account.

These runs do not test:

- the renewal of credentials, which is the part `refresh`;
- the fifteen other parts at commit `2b55e6e`;
- [a response that AWS Lambda refuses](/reference/lambda-runtime#refused), which no part tests;
- [what 2.2.0 changes in two events](/guide/upgrading#behaviour-2-2-0). The part `events` uses a real HTTP
  API, but with the payload format 2.0, and `ApiGatewayProxyRequest.version` belongs to the format 1.0. No
  part receives an event from Amazon DocumentDB. Both changes are tested offline only.

### What "passed" says {#passed}

A part passes when none of its checks failed. A check that is `skipped` fails nothing, and
says why: the part `streams` passes too where Amazon Bedrock refuses the account, with its
five checks of Bedrock skipped. Questions are recorded as `answered` and fail nothing. So
"passed" says that every check that ran passed; the summary of a run has each line. And it
says so of one account, one region and one day: what a part shows is in
[the table below](#parts), and it shows nothing of the operations it did not call.

On a machine without an account, the template, the workflow, the scripts and the programs
type-check and pass the tools that read them (`blood check`, `cfn-lint`, `actionlint`,
`shellcheck`). The runs on AWS found what those could not:
[What the parts found](#found), and [What the first run may trip over](#assumptions), which
lists what was taken from documentation alone before a part first ran.

## How it is run {#run}

Once, whoever owns the account deploys one CloudFormation stack and makes one environment
on GitHub: <a :href="$facts.repository + '/blob/main/aws-proof/README.md'" target="_blank" rel="noreferrer">`aws-proof/README.md`</a>
has the one command, what the stack makes, what a run costs and how to delete everything.
The stack makes IAM roles and nothing that costs.

The stack is updated by a person signed in to the account, and by nothing else. The template
of 1.7.0 also made a role, `blood-aws-proof-deployer`, with which a workflow updated the
stack. A review found that the role could give itself any policy, and that every job of the
proof could assume it, which made it administrator of the account in effect: the role and the
workflow were removed in 1.7.1. Nothing suggests that it was misused. **Whoever deployed the
template of 1.7.0 in an account of their own deploys the template again**, with the command of
`aws-proof/README.md`: CloudFormation then deletes the role.

Then the workflow "AWS proof" is started by hand, with the ARN of the role, a region and
the parts to run:

```sh
gh workflow run aws-proof.yml -f role-arn=arn:aws:iam::123456789012:role/blood-aws-proof -f region=us-east-1 -f parts=quick
```

From 1.7.1 the role has to be the one the stack makes, by its name, `blood-aws-proof`: the
workflow refuses the ARN of any other role, in the input and in the variable of the schedule,
so that a token of this repository is offered to no role someone named. And the jobs that
assume the role read no cache of the repository, neither Blood's toolchain nor the CRT, and
download no AWS CLI: they use the one of the runner's image.

It is never started by a push or a pull request. [Once a week](#schedule) it starts by
itself, when the repository says which role to use. No key of AWS is stored anywhere: each
job asks GitHub for a token (OpenID Connect) and exchanges it for credentials of the role
that last an hour, and the role trusts the tokens of the environment `aws-proof` of this
repository alone. The repository is trusted by what the token says of it. This organization
has GitHub write immutable subjects, the names with their ids
(`guizmaii-opensource@143508362/blood-aws@1509719105`), so a renamed organization or a
transferred repository no longer matches, and whoever later takes the old name does not
either. The first run on AWS was refused for this: the template expected `owner/name`.

The region is one of four: `us-east-1`, `us-west-2`, `eu-west-1`, `ap-southeast-2`. The
scripts refuse any other, because the last job looks through exactly those.

Each part is a job of its own, so one that fails says nothing about the others. A job
makes what it needs under the name `blood-aws-proof-` and the number of the run, runs its
checks, and then deletes what it made, whether or not the checks passed or the run was
cancelled. A last job looks for anything with the prefix in each of the four regions a
run may work in, and once for what has no region (buckets, Amazon CloudFront, Multi-Region
Access Points); it deletes what it finds, waits for what AWS deletes in its own time (a
queue takes up to a minute, a table and a stream longer), and looks again. It does not look
in any other region: nothing of the proof can have been made there by these scripts, and
something made there by hand under the prefix is not found.

That job is green only when every service answered every list and every list was empty. It
fails when something is still there, and it fails as well when a list could not be asked:
a call that was refused or that failed is not read as "nothing there". Its summary then
names each kind and region that was not checked, with where to look by hand. It asks AWS
first whose credentials it has, and stops at once when that has no answer.

Function URLs are public: the one of the proof takes requests from anyone who has its
address. So teardown closes the function URLs first, before anything else is deleted.

A run leaves nothing behind but log lines in GitHub: the result of every check in the
summary of the run, and as an artifact the output of each check and the events AWS sent,
with the id of the account replaced. The id is replaced in the output of a check when the
check ends, and once more in everything in a step that runs whatever became of the part,
a part that was stopped at its time limit included; the artifact is uploaded only when
that step succeeded.

### Once a week {#schedule}

New in 1.7.0. The workflow also has a schedule: every Monday at 03:17 UTC it runs the parts
of `quick` in `us-east-1`, with the role whose ARN the repository variable
`AWS_PROOF_ROLE_ARN` holds (Settings, Secrets and variables, Actions, Variables). An ARN is
no secret: it names the role, and the role trusts this repository's environment alone.
While the variable is not set, the scheduled run ends green and says that it did nothing,
so a repository without an account loses nothing by the schedule. GitHub runs a schedule
from the default branch only, and switches the schedules of a repository off after sixty
days without a commit.

A scheduled run that fails is not read by anyone, so its last job writes one issue, **AWS
proof failed**, with the label `aws-proof`: the parts that failed and the run. The issue is
rewritten by the next failure and closed by the next run that is green. When the job that
looks for what is left did not succeed, the issue says first that the account is not known
to be clean, since that is the outcome that can cost. That job holds no credentials of AWS:
it reads how the jobs of its own run ended
([`proof-issue.sh`](/reference/scripts#proof-issue)). A run started by hand writes no issue.

Fifty-two runs of `quick` a year are under 0.45 USD a month by the estimates of
`aws-proof/README.md`.

## The parts {#parts}

`quick` is the first five: minutes, and cents, and what [runs each week](#schedule). `all`
is every part but `refresh`, which waits a quarter of an hour for credentials to end and
runs only when it is named: sixteen jobs side by side, up to an hour and a half, under one
US dollar by the estimates of `aws-proof/README.md`. Any part runs by its name.

The parts `app`, `credentials`, `streams`, `transfer`, `load`, `services` and `refresh`
were written after the first runs on AWS. Each has run and passed there since:
[What has run on AWS](#ran). What each took
from documentation alone is under [What the first run may trip over](#assumptions).

| Part | What it makes | What it shows |
|---|---|---|
| `lambda` | Five functions from `baws lambda package`, a layer, a function URL | That AWS Lambda takes the archive and starts the program, on x86-64 and on arm64; a buffered answer; what a caller sees when the handler fails, when it cannot read the event, and when the function cannot start; a streamed answer through `InvokeWithResponseStream` and through a function URL, as it arrives; a stream that is cut, whose failure a caller of `InvokeWithResponseStream` reads in the event `InvokeComplete`, and which a function URL ends as a whole answer of the bytes before the failure; a failure before the first byte, which a function URL that streams answers with 200 and the failure as the body; a throttled `Invoke` sent three times, once the limit holds. [The extension](/guide/lambda#extensions) from a layer: Lambda starts it, sends it `platform.report` with its metrics through the Telemetry API, and tells it of the shutdown |
| `events` | A function for each source, and the source | A real event of Amazon SQS, Amazon SNS, an Amazon S3 notification, DynamoDB Streams, Kinesis Data Streams, an EventBridge rule, EventBridge Scheduler, a CloudWatch Logs subscription, an HTTP API of API Gateway and a function URL, each read by [the structure the runtime has for it](/guide/lambda#events). The events are kept as they came, to become fixtures of the tests |
| `signing` | A bucket | The web identity provider of the CRT's default chain, with a token of GitHub; the credentials of a session (`AssumeRole`); Amazon S3 with the bucket in the host, which no emulator serves, and in the path; waiters and paginators; a presigned POST that `curl` sends, and one S3 refuses; restJson1 (AWS Lambda) and rpcv2Cbor (Amazon CloudWatch) |
| `examples` | What nine [examples](/guide/examples) make | `list`, `handwritten`, `sqs`, `dynamodb`, `sns`, `s3`, `s3checks` with its presigned URLs sent by `curl`, `signatures` and `eventbridgev2`, as they are: streams up and down, multipart, the checksums of S3, what AWS makes of a signature that is wrong |
| `telemetry` | A sampling rule of AWS X-Ray | [`aws.xray_sampler`](/guide/telemetry#xray-sampling) fetches the rules of the account, decides by the one of the run, reports its statistics, and takes the quota X-Ray answers with when it answers with one. The program of the guide sends a trace through the AWS Distro for OpenTelemetry Collector, and it is read back from X-Ray with `BatchGetTraces` |
| `app` | A bucket, a table with a stream, three queues, a topic, a rule, four functions | A small application of which everything is written with the library. The functions are Blood programs that call AWS with the credentials of their execution role, linked to the CRT with `baws lambda package --dynamic`: a notification of Amazon S3 is read, the object is fetched, an item is written once (`PutItem` with a condition) and counted (`UpdateItem`), and a message, a notification and an event are sent on. A second function answers Amazon SQS with a [partial batch response](/guide/lambda#events): the message that fails reaches the dead-letter queue, the others of its batch are not handed over again. A third reads the stream of the table. The driver makes all of it through the clients (`CreateFunction`, `CreateEventSourceMapping`, `PutBucketNotificationConfiguration`), then reads it back: `Query` and `Scan` in pages, `BatchGetItem`, `TransactWriteItems` and its cancellation reasons, `FilterLogEvents` for each request id, a cold start and warm invocations, a function stopped at its time limit |
| `credentials` | A bucket, a build project of AWS CodeBuild, an EC2 `t3.nano` | Every source of the [default chain](/guide/credentials) with AWS at the other end: a token of GitHub by the variables of the environment and by a profile with `web_identity_token_file`; keys in the environment; profiles of the shared credentials file and of the config file, `AWS_PROFILE` and `default`; `role_arn` with `source_profile`, an external id and a session name, three profiles deep; `credential_process`; the container endpoint inside a build of AWS CodeBuild and `credential_source = EcsContainer`; the metadata service with a token (IMDSv2) on an instance and `credential_source = Ec2InstanceMetadata`. The order of the chain. STS: `AssumeRole` refused for a wrong external id, session tags, a duration and one that is refused, `GetSessionToken`, the endpoint of the region and `sts.amazonaws.com`, `DecodeAuthorizationMessage` on a refusal of Amazon EC2. A clock half an hour off, both ways: `RequestTimeTooSkewed` |
| `streams` | A stream of one shard with two consumers, a log group, a bucket with one object | [Streams of events, and HTTP/2](#streams): Bedrock's `Converse`, `ConverseStream` and `InvokeModelWithResponseStream` with Amazon Nova Micro; Amazon Transcribe, a call that goes both ways, with speech of Amazon Polly; Kinesis `SubscribeToShard`; a live tail of CloudWatch Logs; `SelectObjectContent` of Amazon S3 |
| `cloudfront` | Two key pairs, a key group, a bucket, a distribution | [Signed URLs and cookies](/guide/cloudfront), canned and custom, SHA-1 and SHA-256, RSA and ECDSA: `curl` gets the file with each of the 16, and 403 with what is past its time, signed for another file or another site, or not signed. The private keys never leave the machine of the run |
| `elasticache` | A user, a user group, a serverless cache of Valkey with a public endpoint | [The token](/guide/credentials#elasticache-tokens) signs the user in (`AUTH`, then `PING`), and one that was changed is refused |
| `rds` | A `db.t4g.micro` of PostgreSQL, a security group for the address of the run | [The token](/guide/credentials#database-tokens) signs a database user in, with `psql` over TLS that is verified, and one that was changed is refused |
| `transfer` | Three buckets, one of them in a second region and one that keeps versions; a directory bucket; an access point | [`aws.s3transfer`](/guide/s3) with a file of 300 MiB: up in 38 parts, four at once, with a CRC64NVME of the whole object, back in ranges, and the same file by `cmp` and `sha256sum`; every checksum a multipart upload can state, of the whole object and of its parts, as S3 keeps it; the same 300 MiB written as they come with a checksum behind them and read as they arrive, in a process that never holds a third of them; a body of unknown length; an upload whose source breaks and one that is cut off, which leave no part; a stated checksum, a part and a streamed body that are wrong, each refused; `CopyObject` and `UploadPartCopy`; a key of spaces, `+`, `%`, `?`, `#` and three scripts; tags that are not ASCII; SSE-S3 and SSE-KMS; versions listed in pages and deleted with `DeleteObjects`; presigned PUT and GET of 8 MiB sent by `curl`; a directory bucket with one session for five calls; an access point; a bucket in another region through `aws.Call.S3Redirect`; the dual-stack and FIPS endpoints; a download through a proxy that cuts connections, sent again range by range, and a stream that fails where it is cut |
| `load` | Two tables, three queues, a stream of two shards | Many calls at once, for minutes: 200 tasks that each put an item and read it back at the same moment, every 400 ms for 150 s (some 75,000 round trips, each held against what was put), with the calls a second, the latency of each operation at p50, p90 and p99, the requests the retry layer sent again, the memory of the process thirty seconds in and at the end (32 MiB more fail the check) and its descriptors before and after; `BatchWriteItem` until nothing comes back unprocessed; a table of 1 WCU that DynamoDB throttles, on which the [retry layers](/guide/retries-logging) are counted try by try: three tries and pauses of 25 to 50 ms and 50 to 100 ms for `Simple` (250 to 500 ms and 500 to 1,000 ms up to 1.8.1), four tries that each say which they are in `amz-sdk-request` for the standard strategy, and a quota of 10 tokens that every call is held against, retry by retry, whatever DynamoDB chose to throttle; 5,000 messages through Amazon SQS in batches from 50 tasks, received and deleted by 40, none lost and the duplicates counted; a long poll; a FIFO queue whose eight groups each arrive in order and whose repeated batch is taken once; `PutRecords` at three times what a shard takes, the records that failed put again, and both shards read back; a scope cut off with 150 calls under way, each of which ends as `Cancelled`, after which the same pools serve 200 calls |
| `services` | Nothing | [One call to every service](#services) that has a call which asks for nothing: 377 of the 457 services AWS's models had on the day of the run, each through its generated client, in seven protocols; and where a call goes: 17 regions, the FIPS and dual-stack endpoints, the services with one endpoint for the world |
| `memorydb` | A cluster of one node, a function inside its VPC | The same for [Amazon MemoryDB](/guide/credentials#memorydb-tokens), whose clusters have no public endpoint: the token is made by the library and tried by a function of Python inside the VPC. The slowest part |
| `mrap` | A bucket and a Multi-Region Access Point | An object through the access point, which takes Signature Version 4A and nothing else |
| `refresh` | Nothing | The chain hands out new credentials of a role before the old ones end, in a program that runs for sixteen minutes; credentials that ended are refused as `ExpiredToken` |

The parts `rds` and `memorydb` and the check of `credentials` on an EC2 instance work in
the default VPC of the region, and no part makes a network. In a region without one the
first check of `rds` and of `memorydb` fails, and the check on an instance is `skipped`,
each with the same line: the region has no default VPC, and
`aws ec2 create-default-vpc --region REGION` makes one.

### `streams`: streams of events, and HTTP/2 {#streams}

The library frames, checks and signs the messages of AWS's event streams itself. Until
this part, the calls that send events while they are answered, and HTTP/2 at all, had only
met a server of the test suite.

- **Bedrock**, with Amazon Nova Micro through the inference profile of the region:
  `Converse` answered whole, with a usage that adds up; `ConverseStream`, whose events
  have to come in order (the start of the message, deltas of text, the end of the block,
  the end of the message, then the metadata with the usage, once);
  `InvokeModelWithResponseStream`, each chunk a JSON document of the model; a conversation
  without a message, refused as `ValidationException` (HTTP 400) before any stream; and a
  stream closed at its first piece of text, three times over, with a call after it.
- **Amazon Transcribe**, `StartStreamTranscription`: HTTP/2 over TLS, the request a stream
  of signed events. A sentence Amazon Polly speaks (16-bit PCM at 16 kHz) is sent a tenth
  of a second at a time, the end is said, and the transcript is read to the end of the
  answer: a whole result has to come, and hold one of the words that were spoken. A second
  call asks for a sample rate of 1 Hz and has to be refused with an error of the service,
  from the head of the answer or as its first event.
- **Kinesis**, `SubscribeToShard`, which Kinesis serves over HTTP/2 only: a consumer is
  registered on a stream of one shard; three records put before are read; eight records of
  256 KiB are put while the subscription is open and nobody reads, then read half a second
  an event (2 MiB wait behind a window of 256 KiB); three more are put and read. Every
  record is held, byte for byte and in order, against what was put. A second subscription
  of the same consumer has to be answered with an error of the service that names its
  request, or taken.
- **CloudWatch Logs**, `StartLiveTail`: the session start is the first event, and a line
  written while the tail is open comes down it.
- **Amazon S3**, `SelectObjectContent`: AWS no longer offers S3 Select to accounts that
  never used it. Either the query runs, and its record, statistics and end have to come as
  events; or S3 refuses it with an error of the service, which the check says.

Three questions are recorded and fail nothing: what Transcribe says to a call that stops
sending, what a subscription says when its consumer is deregistered, and (in the line of
the check of S3) which of the two answers this account gets.

What it assumes. The account can call Amazon Nova Micro in the region. If Bedrock refuses
the account (not the role), the five checks of Bedrock are `skipped`, with what Bedrock
said. The region has Bedrock with Nova Micro, Transcribe streaming and Polly: `us-east-1`
does. `PROOF_BEDROCK_MODEL` names another model or inference profile, which the role then
has to be allowed: `aws-proof/role.yaml` names Nova Micro and nothing else.

What it does not show. `InvokeModelWithBidirectionalStream` (Nova Sonic) is not called: it
is not cheap to hold a session, and the model needs its own access. Several exchanges on
one HTTP/2 connection are not shown, because the library does not offer them: each stream
has a connection of its own. An exception sent in the middle of a stream is not provoked by
a check, since none of the four services gives a sure way to; the three questions are where
one would show.

Its program calls four clients that are not checked in (Kinesis, Transcribe Streaming,
CloudWatch Logs, Polly): `aws-proof/generated.sh` fetches their models at the pinned
commit, generates them and builds the program in a workspace of its own, before the job
has credentials.

### `services`: one call to every service {#services}

For 377 of the 457 services AWS's models had on the day of the run (the models of 23
December 2026), a call of the generated client reaches the service at the
address its endpoint rules give, with a signature the service accepts, and the answer is
read in the protocol of the service: restJson1 217, awsJson1_1 88, awsJson1_0 47, awsQuery
15, rpcv2Cbor 6, restXml 3, ec2Query 1. Since then the pin has moved to the models of 28
December 2026, which have 458 services, and the table has a 378th call, `ListProfiles` of
`kiro-admin`, over awsJson1_0: that call was first made on AWS in the run of 2.0.0. The table of what is called is
`aws-proof/services/table.tsv`, written by rule from AWS's models
(`aws-proof/services/pick.py`): for each service the first operation, by a fixed order,
that begins with List, Describe or Get and asks for nothing. Of the 80 services without a call, 78 have no
such operation and 2 are not signed with Signature Version 4, and the table says so. Five
operations that ask for nothing are passed over by name, because they answer with
credentials, a token or a password; the next by the rule is taken instead. The part holds
the table against the models and the generator before it makes a call.

Each answer is put in a class (`aws-proof/generated/answer.blood`):

| Class | What came | Fails the part |
|---|---|---|
| `ok` | A success, read into the type of the model | No |
| `denied` | An error of the service that says the caller may not: the signature was taken | No |
| `refused` | Another error of the service with a code (a validation, a throttle) | No |
| `fault` | A 5xx | No |
| `bare` | An error with no code, and nothing in its headers or its body that names one: an answer of a gateway | No |
| `unreachable` | No answer: no such address in the region, or no connection | No |
| `signature` | AWS did not accept the signature or the credential scope | Yes |
| `no-operation` | The service does not know the operation | Yes |
| `unreadable` | An answer the client could not read, or an error whose answer holds a code that is not the one the client gave it | Yes |
| `client` | The library could not make the call | Yes |

The role of the proof is not given read access for this: of the calls of the table it may make
twelve, one or more of each of the seven protocols, and those twelve have to be `ok`. The
rest are expected to be `denied`, and that is the point: the refusal comes from the
service, after the signature.

A call that ends in a failing class for a reason that is the service's doing is listed in
`aws-proof/services/known.tsv` with the reason; a line there that no longer holds fails the
part. The file has one line: `ListFragments` of Kinesis Video Archived Media, which the
host of the endpoint rules does not know ([below](#found)). The table of a run is kept with its logs, as `services-table.tsv`.
For a call in a failing class the log also has what the answer held: the header that names
an error, the type of the body and its first 300 bytes.

The same part asks where a call goes:

- STS `GetCallerIdentity` in each of the 17 regions an account has from its first day:
  each has to answer at `sts.REGION.amazonaws.com`, with the account.
- The FIPS, dual-stack and FIPS dual-stack endpoints of STS, S3 and DynamoDB in
  `us-east-1`: nine calls, each to the address expected, each served or refused by the
  service. Two of them have nowhere to go: `ListBuckets` names no bucket, and
  [the FIPS endpoints of S3](/guide/endpoints#s3) have an address only under the name of
  a bucket. This part makes no bucket, so for those two the check takes one other end: not
  sent, because the transport says `AWS_IO_DNS_NO_ADDRESS_FOR_HOST` of that very name. The
  part `transfer` reaches the same endpoints through its bucket.
- IAM, Route 53, CloudFront and Organizations from a client set up for `eu-west-1`: each
  has to go to the one endpoint of the service, and be served or refused by it, which
  shows the signature was made for `us-east-1`.

Questions, recorded and never failing: how the calls fall by class; how many refusals name
their request, by protocol; what STS of a region the account has to ask for (`af-south-1`)
answers.

`aws-proof/services/try.sh` runs all of it on a machine without an account: once sending
nothing (every call is made ready and signed, and has to have an address under
`amazonaws.com` or `api.aws`, or, for Kiro Admin, under `kiro.dev`, where the endpoint rules
of its model put it), and seven
times against a server of the machine that answers every request one way, in the protocol
of the request. One client is not held by `AWS_ENDPOINT_URL`: the endpoint rules of AWS
Sign-In send its `ListSessions` to `signin.REGION.api.aws` whatever endpoint is set. The
programs therefore take `PROOF_SEND_TO`, and send nowhere else.

What it does not show. One call says nothing of the other operations of a service. A
`denied` shows the error was read, not that a success would be. Services of other
partitions are not called.

One program with the clients of every service is more than Blood builds in the memory of a
runner, so the calls are four programs, each with a quarter of them and the clients of
those alone: about ten minutes to generate and build, before the job has credentials.

### What the parts found the library does not do {#found}

Written down while the parts were, each shown by a check that would fail if it changed, or
worked around in the program of the part:

- Three of them were put right in 1.7.0, and the part `credentials` now checks what they
  became: a program can name its profile (`aws.crt.Options.profile`), which is asked
  before the keys of the environment, so that a profile with
  `credential_source = Environment` is reached ([Credentials](/guide/credentials#profile));
  the region of a profile is read (`aws.crt.Options.config`,
  [Configuration](/guide/configuration#profile-region)); and a clock that is off is
  corrected from the `Date` of the refusal
  ([Retries and logging](/guide/retries-logging#clock-skew)).
- A function that calls AWS, packaged with `baws lambda package --dynamic` on Ubuntu 24.04,
  did not start on AWS Lambda: every invocation of the first run of the part `app` ended
  with `Runtime.ExitError`, `exit status 1`, and none of the checks behind the functions
  passed. Two causes, each enough. The CRT of that run was built on the runner, against
  glibc 2.39, and the program asked for glibc 2.38, by `__isoc23_strtol` and
  `__isoc23_sscanf` from `bcm.c` of AWS-LC, where `provided.al2023` has 2.34: the part's
  own check said so before anything was made. And Blood has its linker pack the relocations
  on such a machine, so the program asks for `GLIBC_ABI_DT_RELR`, which Amazon Linux 2023
  does not have. That one was not read from the run: it was seen afterwards on the same
  Ubuntu in this repository's sandbox, where in AWS's image of the runtime the loader says
  ``version `GLIBC_ABI_DT_RELR' not found``, also for a program linked against the CRT
  archive of a release, of which the guide said that it fits Lambda. Put right in 1.7.0:
  `baws lambda package --dynamic` asks Blood for relocations that are not packed and
  refuses a program that asks for more than Lambda has, with the names
  ([`baws lambda package`](/reference/baws#lambda-glibc)), and the part links a CRT built
  in a container of Ubuntu 22.04. The part `app` has passed since, with functions packaged
  so: that is what was shown on AWS Lambda, and not a function linked against a CRT built
  elsewhere. Nothing can be done in `scripts/build-crt.sh` about the first cause:
  the headers of glibc 2.38 and later have no way to keep `strtol` for a file compiled
  with `_GNU_SOURCE`.
- A streamed upload that ends with a checksum was refused by Amazon S3, in the first run of the
  part `transfer`: each piece that was written went out as a chunk of its own, and S3 refuses
  a body any chunk of which but the last holds fewer than 8,192 bytes (`InvalidChunkSizeError`).
  Put right in 1.7.0: the chunks hold 64 KiB or more
  ([Uploads](/guide/streams#upload-chunks)). The tests hold the chunks against what botocore
  sends. The part `transfer` has passed with them since.
- A host name that has no address was reported as a connection that failed. The part
  `services` met it with `ListBuckets` under FIPS: the FIPS endpoints of S3 have an address
  only under the name of a bucket. Put right in 1.7.0: the error names the lookup and the host
  ([Endpoints](/guide/endpoints#s3)).
- A profile cannot ask for a duration or session tags; credentials of a role last 900
  seconds and are renewed. The window of renewal is not settable, so its proof takes a
  quarter of an hour (the part `refresh`).
- The generated client of Amazon S3 has pages for `ListObjectsV2`, `ListParts`,
  `ListBuckets` and `ListDirectoryBuckets` only: the part `transfer` pages
  `ListObjectVersions` and `ListMultipartUploads` by hand, with their markers.
- A stream that breaks is not asked for again: that is the caller's to do
  ([Streams](/guide/streams)), and the part `transfer` checks exactly that the read fails.
- The client does not say how many connections it has open: the part `load` reports the
  descriptors of the process instead, at work and at rest.
- Blood 0.0.26 parks some 254 threads, and `std.tasks.for_n_bounded` runs 64 at once at
  most ([Pagination and parallel calls](/guide/pagination-concurrency)): "many calls at once"
  is 200 tasks forked in a scope, and the check fails under 100.

What the fourth run on AWS, the first of every part, showed AWS does otherwise than a check
had taken from documentation. Each check now asserts what AWS did:

- **DynamoDB does not throttle steadily.** A table of 1 WCU that had refused items of
  40 KB for half a minute, with four more a second sent at it, took eight in a row. A table
  may spend what it saved up, up to 300 seconds of its capacity, and when it does is
  DynamoDB's business. The check of the retry layers `Simple` and standard therefore makes
  calls until one was throttled (6 at the least, 30 at the most) and holds each call to its
  policy; the check of the retry quota holds every call against what a quota of 10 tokens
  allowed at that moment, by a model of the quota that follows the calls one by one; and
  whether the quota was seen to run out is a question, recorded as `answered`.
- **A stream of Kinesis is not there for every call at once.** `CreateStream` answered, and
  a call that reads the stream in its first seconds, `DescribeStreamSummary` or
  `ListShards` (the log of that run does not say which), was answered
  `ResourceNotFoundException`. The check takes that answer from those two calls as "not
  yet" for one minute, says how often each gave it, and names the operation of any call
  that fails.
- **MemoryDB authorizes `CreateCluster` on every parameter group** when the call names
  none: it was refused "on resource: `parametergroup/*`" to a role that allowed
  `parametergroup/default.*`. The role allows that one action on parameter groups; the
  cluster, its ACL and its subnet group stay held by name.
- **A program linked on Ubuntu 24.04 does not start on Ubuntu 22.04.** The build of AWS
  CodeBuild ran on `aws/codebuild/standard:7.0`, whose glibc is 2.35, and the program
  asked for 2.38. It now runs on `aws/codebuild/standard:8.0`, which
  [AWS lists](https://docs.aws.amazon.com/codebuild/latest/userguide/ec2-compute-images.html)
  as Ubuntu 24.04, as the runner is, and the build says the glibc of its image.
- **A service may name its error as a status is named.** Kinesis Video Streams answered
  `ListFragments` with HTTP 400 and the code `BadRequest`, which is also the name the
  library gives an answer of that status in which it finds no code, and the part
  `services` took the one for the other and called the answer `unreadable`. It now looks
  where the code is: one the answer names itself is the service's code. The call is one
  AWS does not serve at that address in any case: the operations of
  `kinesis-video-archived-media` are
  [to be sent to an endpoint that `GetDataEndpoint` names for a stream](https://docs.aws.amazon.com/kinesisvideostreams/latest/APIReference/API_reader_ListFragments.html),
  and the part has no stream.
- **What STS decodes of a refusal of Amazon EC2** was not found to say what the check looked
  for, in a document of 1,315 bytes the run did not print. The library reads the element as
  it is, entities and all, which a test now holds; the check reads the document with blanks
  or without, with `false` as a value or as a text (AWS's reference shows the text), and
  prints the first 400 bytes, without account ids, when it still does not say so.

The run after it printed what that one had not, and three checks were changed once more to
what AWS answered:

- **STS names the action without its service.** The document a refusal of
  `ec2:CreateVolume` decodes to holds `"action":"CreateVolume"`; the service is in the ARN
  of the resource. The check looks for the action as the document has it.
- **Kinesis took every record of a shard sent three times what it takes in a second.** The
  check had asked for records that fail in a call that succeeds. It now puts again what
  failed, holds every record against what both shards give back, and says whether a partial
  failure was seen: none was, in the run in which the part passed.
- **The host of Kinesis Video Archived Media does not know `ListFragments`.** It answers
  HTTP 400 with `{"Output":{"__type":"…#UnknownOperationException",…}}`: a code inside
  `Output`, where no protocol puts one, so the client reads no code and the answer stays in
  the class `unreadable`. The operation is served at a data endpoint that `GetDataEndpoint`
  names for a stream. That is the service's doing, and the one line of
  `aws-proof/services/known.tsv`.

The runs of 2.0.0, on 31 December 2026, showed one thing more: {#found-2-0-0}

- **Amazon SQS leaves out a member its model requires.** When no entry failed, the answers of
  `SendMessageBatch` and `DeleteMessageBatch` do not have the member `Failed`, which the model
  of SQS marks as required. The client of 2.0.0 hands over `.None`, as
  [every member of an answer is an `Option`](/reference/generated-packages#types-blood);
  the programs of the parts `load` and `app` required the member, and failed. They now read its
  absence as no entry (`entries` of `aws-proof/programs/proof.blood` and of
  `aws-proof/app/clients.blood`), and both parts have passed since. Nothing of the library
  changed for it.

Left out, and why: an Application Load Balancer as a source of events, which bills from
its first minute and takes minutes to come up; a REST API of API Gateway; the examples that
make IAM roles or a VPC (`iam`, `session`, `lambda`, `scheduler`, `ec2`), since the role of
the proof may not write IAM, and the parts `signing`, `lambda`, `events` and `credentials`
stand in for them; the examples `bedrock` and `load`, which the parts `streams` and `load`
stand in for, on AWS's own model and with AWS's own throttling; a profile of IAM Identity
Center or of `aws login`, which a person has to sign in to; Amazon ECS on Fargate, whose
container endpoint is the one a build of AWS CodeBuild has, and which would need a
cluster, a task definition, an image and a network for the same answer. The part `load` is
the one part that runs for minutes on purpose and reports latencies; it measures one run
from one runner, and is no benchmark.

## Where it is {#files}

| File | What it is |
|---|---|
| `aws-proof/role.yaml` | The CloudFormation template: the role of the workflow and what it may do |
| `aws-proof/README.md` | For the owner of the account |
| `.github/workflows/aws-proof.yml` | The workflow |
| `aws-proof/compact.py` | The template as compact JSON, which is what is deployed: CloudFormation takes 51,200 bytes from a command |
| `aws-proof/requirements.txt` | What `compact.py` needs, `cfn-flip` and what it depends on, each at one version and by its SHA-256: CI installs it with `pip install --require-hashes` |
| `aws-proof/run.sh`, `aws-proof/parts/` | A part: what it makes, and its checks |
| `aws-proof/teardown.sh` | Deletes by the prefix, and lists what is left and what it could not ask |
| `aws-proof/programs/` | The package `proof`: the programs that ask AWS through the library (`proof.signing.main`, `proof.invoke.main`, `proof.cloudfront.main`, `proof.tokens.main`, `proof.xray.main`, `proof.creds.main`, `proof.transfer.main`, `proof.load.main`), and `proof.buses.main`, with which teardown lists and deletes the event bus the example of EventBridgeV2 makes |
| `aws-proof/events_function/` | The function that reads an event with its structure and logs it as it came |
| `aws-proof/crt-for-lambda.sh` | Builds the CRT on Ubuntu 22.04, in a container, for the functions of the part `app`: what they link has to fit the glibc 2.34 of Lambda |
| `aws-proof/app/` | The package `proof.app` of the part `app`: its functions (`proof.app.function.main`) and the driver that makes and reads everything (`proof.app.driver.main`) |
| `aws-proof/generated.sh`, `aws-proof/generated/` | The programs that call clients which are not checked in (`proof.streams.main`, `proof.regions.main`), and what generates those clients and builds each program in a workspace of its own |
| `aws-proof/services/` | The part `services`: the table of its calls, the rule that writes it, the program, and `try.sh`, which runs it without an account |
| `aws-proof/cut_proxy.py` | The proxy of the part `transfer` that cuts connections in the middle of an answer |

The AWS CLI makes and deletes things, and reads the logs; in the part `app` the library
makes them too. Whatever is being proven goes through the library: a program of `aws-proof/programs`, an example, or a function built
with `aws.lambda_runtime`. Where another program has to take what the library made (a
presigned URL or form, a signed URL or cookie, a token), `curl`, `psql` or a few lines of
Python take it.

A part runs outside the workflow too, with credentials of the role in the environment:

```sh
AWS_REGION=us-east-1 PROOF_RUN=try1 aws-proof/run.sh signing
AWS_REGION=us-east-1 PROOF_RUN=try1 aws-proof/teardown.sh
```

## What the first run may trip over {#assumptions}

Written before the parts ran, and kept as it was written. Each of these was read in AWS's
documentation, or remembered, and not seen. Every part has passed since ([above](#ran)), in
one account and one region: where an assumption did not hold, [what the parts found](#found)
says so, and what no check touches is still unseen.

- **The conditions of the role.** `aws-proof/role.yaml` holds the role to what the proof
  made wherever a service has a condition key for it, and each key was read in the Service
  Authorization Reference and never tried. The ones a first run is most likely to be refused
  by: an HTTP API made by quick create under `apigateway:Request/ApiName`, and deleted under
  `apigateway:Resource/ApiName`; a distribution made by `CreateDistributionWithTags` under
  `aws:RequestTag`, which also needs `cloudfront:TagResource`; a database under
  `rds:DatabaseClass` and `rds:DatabaseEngine`; a serverless cache under
  `elasticache:MaximumDataStorage` and `elasticache:MaximumECPUPerSecond`; a security group
  that is tagged in the call that makes it (`ec2:CreateAction`); an event on the default bus
  under `events:source`. A refusal names the action, and the comment beside the statement
  names the page it was read on.
- **The trust of the execution role.** It names the service `lambda.amazonaws.com` and no
  condition, as AWS's page on execution roles writes it. The role of EventBridge Scheduler
  keeps `aws:SourceAccount`, which AWS documents for that service.
- **Telemetry over TCP.** AWS's reference of the Telemetry API marks `destination.URI` as
  required and shows no destination for TCP, so the subscription the library sends rests on
  the schema of the Logs API and on the source of AWS's emulator
  ([Limits](/project/limits)). The part `lambda` asks AWS Lambda for it last, and records
  what it said as `answered`: it is a question, and no check, so a refusal fails nothing.
  On the run of 29 December 2026 Lambda took the subscription.
- **The collector.** It runs as a role of its own, `blood-aws-proof-collector`, which may
  send segments to X-Ray and nothing else: that the exporter of the AWS Distro for
  OpenTelemetry Collector needs only `xray:PutTraceSegments` is taken from its
  documentation. Its image is named by a digest, computed from what the registry of AWS
  answered for the tag `v0.52.0`; Docker refuses an image that does not match it. That
  registry, `public.ecr.aws`,
  [bounds what is pulled from one address without signing in](https://docs.aws.amazon.com/AmazonECR/latest/public/public-service-quotas.html),
  and a runner of GitHub shares its address: it answered `toomanyrequests: Data limit
  exceeded`. The pull is tried three times there and then three times from Docker Hub,
  where AWS publishes the same image, by the same digest. Without a collector the two
  checks that need one are recorded as `skipped`, "not run: the collector is not there",
  and the part has failed.
- **The last job.** It asks for the buckets of every region from one, deletes them through
  the AWS CLI, and lists the event buses of EventBridgeV2 through the client of this
  repository, in four regions, all of which are enabled in a new account.
- **Bucket names.** The name of a bucket of the proof can be foreseen: the prefix, the
  number of the run and the part. Someone who makes a bucket of that name first, in
  another account, makes the checks of that part fail. At the most, if that bucket lets
  everyone write, it receives the test objects of the part, none of which is secret: the
  private keys of the part `cloudfront` never go into a bucket.

- **A new account.** Amazon CloudFront may refuse a distribution until the account is
  verified, and AWS Lambda gives a new account a small quota of concurrency: the check
  that throttles a function sets its reserved concurrency to zero, which needs none.
- **Function URLs.** One with the auth type `NONE` needs two statements in the policy of
  the function since October 2025, `lambda:InvokeFunctionUrl` and `lambda:InvokeFunction`:
  the scripts add both.
- **A failure behind a function URL.** The proof first expected 502 for a function that
  fails before its first byte, and a stream `curl` sees break for one that fails after
  it. AWS did neither. Of a failure in the trailers of a stream,
  [AWS's page on a runtime of one's own](https://docs.aws.amazon.com/lambda/latest/dg/runtimes-custom.html#runtimes-custom-response-streaming)
  says that Lambda "treats this as a successful response and forwards the error metadata
  that the runtime provides to the client": through `InvokeWithResponseStream` that is the
  event `InvokeComplete`, and through the URL `curl` got 200, the six bytes written before
  the failure, and the end of a body. A failure before the first byte, which the runtime
  reports as that page says, came through the URL as 200 with the failure as JSON for a
  body. The two checks hold the URL to exactly that, and print the headers, so that a
  trailer that names the failure would show. How `InvokeWithResponseStream` ends for a
  function that fails before its first byte is asked, and recorded as `answered`.
- **A limit of concurrency takes a moment.** `PutFunctionConcurrency` answered, and the
  `Invoke` right behind it was still run. How long Lambda takes to apply a limit is not
  written anywhere this project found: the check asks every three seconds, for two
  minutes at most, until an `Invoke` is throttled, and holds that one to three tries. It
  waits the same way for the limit to go.
- **The shutdown of an extension.** Lambda ends an execution environment when it likes.
  The check changes the configuration of the function and waits twelve minutes for the
  line the extension writes.
- **Sources of events.** That Amazon S3 sends no test event to a function when a
  notification is set; that a rule of EventBridge matches within 80 seconds; that a
  one-time schedule fires within five minutes.
- **Permissions.** The template grants what each call is documented to need. What a call
  needs beside its own action is where a least-privilege policy is usually wrong first:
  the VPC endpoints behind an ElastiCache serverless cache, the first database of an
  account, the action names of EventBridgeV2. A refusal names the action, and the template
  takes one more line.
- **EventBridgeV2.** Its example is the one checked-in client that speaks rpcv2Cbor;
  whether an account may call that service is not known. Amazon CloudWatch speaks the same
  protocol and is asked in the part `signing`: it answered a request without valid
  credentials with an error the client read from CBOR.
- **ElastiCache with a public endpoint** needs Valkey 9 and a recent AWS CLI. The workflow
  uses the one of the runner's image and installs no other: the part ends before it makes
  anything when that CLI does not know the option. Where the cache says its endpoint is, is
  read as `Endpoint.Address`.
- **X-Ray.** That a segment of the trace names `blood-aws-example`: the trace is the one
  of those minutes whose segments do. Under which name X-Ray files it is the Collector's
  business, and the check says it without holding it against anything: in the second run
  the trace was in X-Ray and `service("blood-aws-example")` did not find it. That a new
  sampling rule is among the answers of `GetSamplingRules` within a minute. When X-Ray assigns a quota is its own
  business: [its page](https://docs.aws.amazon.com/xray/latest/devguide/xray-api-sampling.html)
  says the answer "might not include a quota the first time". The check reports twice and
  says after each whether the rule still borrows from its reservoir; a run in which X-Ray
  assigned none, as the first did, passes without having shown what the sampler makes of
  a quota, and its last line says so.
- **The part `app`.** It holds AWS to these, each from AWS's documentation and none tried
  before its first run: the keys of an S3 notification are encoded as a form is (`+` for a
  space); Lambda checks that the time limit of a function is no longer than the visibility
  timeout of its queue; the reasons of a cancelled transaction come in the order of its
  items, with the code `None` for the item that did not fail; the answer to an invocation
  stopped at its time limit says `Task timed out after`; a line `REPORT RequestId: <id>` is
  in the log of each invocation. One thing is asked and not held to anything: what Lambda
  names the session of the execution role. Its functions are linked on the runner, Ubuntu
  24.04, to the glibc of the runner and to a CRT built on Ubuntu 22.04 in a container
  (`aws-proof/crt-for-lambda.sh`), which is how the CRT archives of a release are built: a
  CRT built on the runner itself asks for glibc 2.38
  ([what the first run found](#found)). A check reads with `objdump` which versions of
  glibc's symbols the program asks for and whether its relocations are packed, and when one
  is later than the 2.34 of `provided.al2023`, or they are, the part fails there and makes
  nothing on AWS. Built that way in this repository's sandbox, the program asked for 2.34
  at most, and started in AWS's image of `provided.al2023`. A message that fails
  is handed to the function twice (`maxReceiveCount` 2) before Amazon SQS moves it, each
  time after a visibility timeout of 20 seconds, and the check waits three minutes for the
  dead-letter queue. It fails if no batch held the failing message together with another:
  ten messages sent in one `SendMessageBatch` to an idle queue with a batch window of
  three seconds are expected to share batches, and AWS does not promise it. With five
  messages, the check [missed in three runs](#ran-2-2-0).
- **The part `credentials`.** Read and not seen: that a session of a role under a
  permissions boundary needs the boundary to allow `sts:AssumeRole` on a role that trusts
  it; the condition keys of `ec2:RunInstances` (`ec2:InstanceType`, `aws:RequestTag`,
  `ec2:MetadataHttpTokens`, `ec2:InstanceProfile`) and the list of resources that call is
  authorized on; that `sts:TagSession` is asked of the trust policy with `aws:RequestTag`;
  that a build of AWS CodeBuild has `AWS_CONTAINER_CREDENTIALS_RELATIVE_URI` and no keys in
  its environment; that the image `aws/codebuild/standard:8.0` has the glibc of the
  runner or a later one, which the program needs; that an instance of the default VPC gets a public
  address, without which it reaches neither Amazon S3 nor STS. Recorded and not asserted,
  since AWS documents no code for them: the code of `GetSessionToken` refused to the
  credentials of a role, the code STS gives a request signed half an hour off, and whether
  the dry run of Amazon EC2 carries an encoded message. The token of GitHub the part
  exchanges is good for five minutes, so its two checks of web identity come first.
- **The part `streams`.** Nothing of it ran on AWS before its first run, and no emulator
  speaks these streams: the duplex call to Transcribe is the first time the library's
  HTTP/2 request stream meets a service. The order of Bedrock's events is asserted as AWS
  documents it for a text answer; a `contentBlockStart` is allowed anywhere and not
  required. That the transcript of Polly's sentence holds "test", "three", "five", "3" or
  "5": if Transcribe hears none, the check fails and the log has the transcript. The body
  of `InvokeModelWithResponseStream` is Nova's own schema (`messages`, `inferenceConfig`
  with `maxTokens`), from AWS's documentation of Nova. That an Amazon model needs nothing
  switched on in the console of Bedrock in a commercial region.
- **The part `transfer`.** Nothing of it ran on AWS before its first run. Read in AWS's
  documentation and not seen: that a part or a streamed body one bit of which changes on
  the way is refused as `BadDigest` or `XAmzContentSHA256Mismatch` with status 400; that a
  bucket told to keep versions does so within the minutes the part gives it (S3 says up to
  fifteen; the part asks first and looks last, and waits for five puts in a row that are
  answered with a version); the zone of S3 Express One Zone it names for each region; that
  `aws s3api` of the runner knows directory buckets; that the role needs no KMS statement
  for the key `aws/s3`, whose key policy AWS writes (if the check of SSE-KMS is refused for
  `kms:GenerateDataKey`, the role takes a statement held to `kms:ViaService` and the alias
  `alias/aws/s3`); that the AWS CLI follows S3's redirect when teardown empties and deletes
  the bucket of the second region. Four things are questions and fail nothing: SHA-512 in
  a multipart upload, `ObjectChecksum.None` under the default settings, a streamed
  `PutObject` without a length, metadata that is not ASCII. The proxy that cuts
  connections was tried with `curl` on a local server, never between the library and S3.
- **The part `load`.** Nothing of it ran on AWS before its first run; its program ran
  against a stand-in written for the purpose, which shows that the harness counts right and
  nothing about AWS. Three checks need AWS to refuse something, and fail with "nothing was
  shown" when it does not: that a table of 1 WCU throttles items of 40 KB within 200 puts,
  and at least one of 30 more while four such items a second are sent at it; that a shard
  refuses part of 3,000 records of 1 KiB sent in one second; that DynamoDB names the first
  as `ProvisionedThroughputExceededException`. That the table stays throttled is no longer
  assumed: [it did not](#found). What the adaptive strategy does on that table, and whether
  the retry quota runs out on it, are questions and fail nothing. The numbers of the retry layers that are checked are the
  ones [the guide](/guide/retries-logging#sdk-strategies) states. Whether a runner of
  GitHub lets the limit of descriptors rise to 4,096 is not known: 200 calls at once held
  some 710 here.
- **The part `services`.** No answer of AWS was seen: which class each service falls in is
  what the first run shows. The codes that count as `signature`, `no-operation` and
  `denied` are AWS's documented common error codes; a service that words a refusal
  otherwise lands in `refused`, which fails nothing. The other way is the risk worth
  naming: a gateway that answers an unknown operation with an uncoded 403 or 404 is `bare`,
  which does not fail. That each of the twelve calls that have to be served is allowed by
  the role as it is deployed. The two services of Timestream are called at an address they
  are asked for first, and for the role of the proof that first question is expected to be
  refused: the refusal is the line of the call. After the first run its table is to be
  read: a call in a failing class is a bug of the library, or the service's doing and a
  line of `known.tsv`.
- **Sixteen jobs at once.** `all` runs every part side by side in one account. A new
  account has small quotas (the concurrency of AWS Lambda among them, which the parts
  `lambda`, `events` and `app` share): a check that fails only when everything runs at
  once is to be run again by its name.
- **Times.** Every wait has a limit. One that is too short fails a check that would have
  passed a minute later: the log of the check says what it waited for.

A check that fails for one of these is a finding about the proof. A check that fails
because AWS does not agree with the library is what the proof is for.
