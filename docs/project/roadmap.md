---
title: Roadmap
description: What 1.0.0 is and what it is not, what each release before it held, and what remains after it - a request accepted by AWS itself, HTTP/2 against a service, and what waits on Blood and on aws-c-http.
---

# Roadmap

1.0.0 is the version these pages describe. It is the first that
[promises to keep programs compiling](/project/compatibility), and it is not the end of the list:
[What remains](#what-remains) says what separates blood-aws from an SDK you would run in production
without a second thought. Nothing to come has a date.

| Version | What it is about | Issue |
|---|---|---|
| 0.3.0 | Read a response as it arrives | <a :href="$facts.repository + '/issues/2'" target="_blank" rel="noreferrer">#2</a>, released |
| 0.4.0 | Send a stream, and speak HTTP/2 | <a :href="$facts.repository + '/issues/3'" target="_blank" rel="noreferrer">#3</a>, released, but for what is said [below](#streaming) |
| 0.5.0 | Typed errors, unions and defaults; the retry strategies of the SDKs, pagination and waiters; checksums and presigned URLs for Amazon S3; the endpoints of an account and endpoint discovery | <a :href="$facts.repository + '/issues/4'" target="_blank" rel="noreferrer">#4</a> and <a :href="$facts.repository + '/issues/5'" target="_blank" rel="noreferrer">#5</a>, and the parts of #6 and #7 named [below](#released-0-5-0). Released |
| 0.6.0 | Every feature that is left: the rest of Amazon S3 and of signing, the rest of credentials and of endpoints | <a :href="$facts.repository + '/issues/6'" target="_blank" rel="noreferrer">#6</a> and <a :href="$facts.repository + '/issues/7'" target="_blank" rel="noreferrer">#7</a>, but for the two items named [below](#released-0-6-0). Released |
| 0.7.0 | Distribution: every client one command away, the rule for versions, the CRT without building it by hand | <a :href="$facts.repository + '/issues/8'" target="_blank" rel="noreferrer">#8</a>, but for the two items named [below](#not-in-0-7-0). Released |
| 1.0.0 | The promise: a public API that was reviewed and is written down, a policy on what a version may change, fuzzing, and every protocol against AWS's emulator | <a :href="$facts.repository + '/issues/9'" target="_blank" rel="noreferrer">#9</a>, but for what is said [below](#not-in-1-0-0). Released |

The plan has fewer releases than it had. The issues were written when this work was planned as more
versions, and what was left moved up twice: 0.5.0 was released as one version where four were
planned, and 0.6.0 holds what issues #6 and #7 list, where each had a version of its own. An issue
may still carry an older number in its title. This page is the plan.

## Released in 1.0.0 {#before-1-0-0}

*Issue #9.* 1.0.0 adds no feature. It is what a promise takes, and the breaking changes that had
to come before one.

### What it is {#in-1-0-0}

- **A written promise.** [Compatibility](/project/compatibility) says which declarations are
  covered, what a patch, a minor and a major version may change, what an update of AWS's models
  may change, what happens when Blood moves, which platforms are supported, and that only the
  latest release is maintained. <SourceLink path="SECURITY.md" /> says where to report a
  vulnerability.
- **Three checks that hold the library to it.** The covered declarations are written down in
  `api/surface.txt`, and CI fails when the sources and the file differ. CI type-checks clients
  written by the generators of earlier releases of the major against the runtime: the list of
  those releases is empty until the tag of 1.0.0 is added to it. And a script says whether an
  update of the models only adds. [What is tested](/project/testing) has each.
- **A reviewed public API.** What is covered and what is support is marked in the source. The
  names that were wrong are put right: `new` and `from_` for `of`, one retry layer under the short
  name, and 599 generated names, `etag` for `e_tag` among them. The error codes the library makes are
  constants of one namespace, `aws.error`, fifteen of them stable. Every generated operation has
  a body, so a fake writes the operations it uses and a patch release can add one.
- **What an instant is**, which was open since 0.6.0: a timestamp is Blood's own
  `std.time.Timestamp`. It is still a number of nanoseconds and still reaches
  [from 1677 to 2262](/project/limits#dates). What that costs is in
  [Limits](/project/limits#timestamps).
- **Fuzzing of everything that reads bytes from a service**: 28 targets, in `blood test` from a
  fixed seed and for as long as asked with `scripts/fuzz.sh`, three of them against decoders
  written apart from the library. [What is tested](/project/testing#fuzzing) says what they found.
  Left: the C side is not fuzzed.
- **Every protocol against AWS Emulator.** The emulator stands in for AWS as the proof for 1.0.0.
  CI calls generated pages and waiters there in each of the seven protocols, a client generated on
  the spot, the checksums and the presigned URLs of Amazon S3, Lambda with an answer in events
  and a throttled call that is retried, credentials of STS, and 21 requests that have to be
  refused or accepted by their signature. [What is tested](/project/testing#matrix) has the list,
  and [what the emulator cannot serve](/project/testing#emulator-cannot).

Code written for 0.7.0 needs changes: [Upgrading from 0.7 to 1.0](/guide/upgrading).

### What it is not {#not-in-1-0-0}

Three things the plan for 1.0.0 named are not in it. Each is said plainly on
[Limits](/project/limits).

- **A signed request accepted by AWS itself.** It has never happened: the project has no
  credentials. The decision for 1.0.0 is that the emulator stands in. An emulator is not AWS:
  see [below](#real-aws).
- **A program that has run on it for a while.** None is known to. What the repository has is
  [a run under load](/project/testing#load), in CI: 64 tasks at once for some minutes against the
  emulator, every answer checked, with memory and descriptors watched. That is minutes on one
  machine beside an emulator, not weeks against AWS.
- **A call that goes both ways, answered by a service.** The emulator has no HTTP/2: see
  [the other half of streaming](#streaming).

And two that were planned for 0.7.0 still wait on others: [Windows](#windows) and
[aws-c-http](#aws-c-http).

## Done so far

Every protocol of AWS's models: the awsJson protocols, restJson1, restXml with Amazon S3, awsQuery,
ec2Query and rpcv2Cbor; idempotency tokens; endpoint rules; bearer tokens and operations without a
signature; answers [read as they arrive](/guide/streams), a body of any size and a stream of events;
request bodies [written piece by piece](/guide/streams#uploads), and
[calls that go both ways](/guide/streams#duplex) over HTTP/2; everything 0.5.0, 0.6.0 and 0.7.0 hold,
[below](#released-0-5-0); CI; the runs against AWS's own emulator, where the examples speak each
protocol; a client generated for {{ $n($t.generated_services) }} of {{ $n($t.services) }} services,
with every operation: {{ $n($t.generated_operations) }} of {{ $n($t.operations) }}. The last one, a
call that goes both ways of SageMaker Runtime HTTP/2, came after 0.7.0, with
[members of events that travel as headers](/guide/streams#event-headers).

## Released in 0.5.0 {#released-0-5-0}

0.5.0 holds what was planned for four versions. Each part is done, and each leaves something, which
[Limits](/project/limits) has in full. None of it has met AWS. The names are those of today: 1.0.0
[renamed some](/guide/upgrading).

### Typed errors, unions and defaults {#typed-errors-unions-and-defaults}

- **[The defaults of the models](/project/limits#defaults).** A required member whose model
  gives it a default other than the zero value starts at that default:
  {{ $n($t.required_members_with_default) }} members in {{ $t.services_with_such_defaults }}
  services. Left: 6 of them are members of the output of a REST operation or of an error of a REST
  service, and are still read as the zero value when an answer leaves them out.
- **[NaN and the infinities in a JSON body](/project/limits#floats)**, written and read as
  the strings Smithy names them by.
- **[Unions](/project/limits#unions).** A union is an `enum` with one variant for each member,
  in the seven protocols and in the streams of events, read and sent:
  {{ $n($t.unions) }} unions in {{ $t.services_with_unions }} services. A member this client does not
  know is read as `Unknown`, with its name, in an `aws.UnknownMember` since 1.0.0. Left: its content is not kept, so it cannot be written
  back, and an event this client does not know is still passed over. Code that builds or reads a
  union changes: see [Upgrading from 0.4.0](/project/limits#unions-upgrading).
- **[The errors of a model](/project/limits#errors), with their members**, in another form than
  planned. Each generated package has an enum of the errors its model names, each variant
  with the structure of its error, and `error.of(e)`, which reads the members from the response
  the error came with: {{ $n($t.modeled_errors) }} errors in
  {{ $t.services_with_modeled_errors }} services. Every operation still fails with one
  `aws.Error`, and no calling code changes. Left: a `fails` row for each operation, which
  [Blood 0.0.23 does not take](/project/limits#errors-rows), and the error members that travel in
  a header of an awsJson or rpcv2Cbor answer.

### Retries, pagination and waiters {#retries-pagination-and-waiters}

- **[The retry strategies of the SDKs](/guide/retries-logging).** The standard one has a pause
  with full jitter, honours `Retry-After`, and draws on a retry quota of 500 tokens for each
  service. It was `aws.Call.Retry.Standard` and is `aws.Call.Retry` since 1.0.0.
  `aws.Call.Retry.Adaptive` adds a limit on the rate of sending to a service that throttles. Left:
  the constants of the adaptive limiter were written from memory, not checked against the source
  of an SDK.
- **[What a model marks retryable](/guide/retries-logging#model-marks).** The generator
  reads the trait `smithy.api#retryable`: 276 errors in 125 services, 81 of them as throttling.
  An error with such a code is retried whatever its status, and one marked as throttling slows
  `aws.Call.Retry.Adaptive` down. 27 errors in 21 services were not retried before. Left: no
  test has seen a service send one.
- **[An error S3 sends after answering 200](/guide/retries-logging#late-errors)** is sent
  again by every retry layer when its code is a retryable one. Left:
  no test has seen S3 itself answer so.
- **[The pages of a paginated operation](/guide/pagination-concurrency#pages).** Each
  generated package has a function for each paginated operation of its model, which gives the
  next page or nothing after the last: {{ $n($t.generated_pages) }} of
  {{ $n($t.paginated_operations) }} operations, in {{ $t.services_with_pages }} packages. Left:
  no function gives the items of all pages one at a time. The functions of seven operations are
  called by a test, against a fake, and since 1.0.0 those of ten by the examples against AWS
  Emulator. The others are type-checked.
- **[Waiters](/guide/pagination-concurrency#waiters).** Each generated package has a
  function for each waiter of its model, which calls the operation until an acceptor of the model
  says success or failure, pausing as Smithy has it: {{ $n($t.generated_waiters) }} of
  {{ $n($t.waiters) }} waiters, on {{ $n($t.generated_waited_operations) }} operations, in
  {{ $t.services_with_waiters }} packages. Their paths are JMESPath, read by an evaluator in
  Blood of the forms the models use. Left: ten waiters are called by a test, against a fake,
  and since 1.0.0 fourteen by the examples against AWS Emulator. The others are type-checked.
  [Limits](/project/limits#pagination) has the rest.

### Checksums and presigned URLs {#s3-and-signing}

- **[Flexible checksums](/guide/s3#checksums).** A request whose body is at hand carries a
  CRC32, or the checksum of the algorithm it names: CRC32, CRC32C, CRC64NVME, SHA-1, SHA-256 or
  SHA-512, computed in Blood. An operation that requires a checksum is sent a CRC32 where 0.4.0
  sent `Content-MD5`. An answer that states a checksum is checked against its body: a whole one
  inside `aws.Call.Live`, where a retry layer sends the call again after a mismatch, and a streamed
  one at its end. `aws.Config.request_checksums` and `response_checksums` turn the defaults off.
  Left in 0.5.0: a checksum in a trailer, which [came with 0.6.0](#released-0-6-0), and the default
  puts new headers on `PutObject`, `UploadPart` and `GetObject`, which a store that speaks S3's
  protocol may refuse.
- **[Presigned URLs](/guide/s3#presigned), for Amazon S3.** `aws.s3.presign` has a function
  for each operation of S3 but the one that answers with events, and `aws.Call.presign` takes a
  request written by hand. The signatures are those of the example in the Amazon S3 API reference,
  of eleven `query-*` vectors of aws-c-auth and of URLs signed by botocore. The examples send a
  presigned `PUT` and `GET` to AWS Emulator in CI. Left in 0.5.0: the operations that take a
  presigned URL of themselves, which [came with 0.6.0](#released-0-6-0).

### Endpoints {#endpoints-and-credentials}

- **[A cache of rule sets](/guide/endpoints#cost).** `aws.Call.Live` parses the rule set of a
  service once and keeps it. Left: no resolved endpoint is kept, and `aws.Config.target` and
  `aws.rules.resolve`, which do not use the cache, parse for every call more slowly than before.
- **[The account of the credentials](/guide/endpoints#account)** as a parameter of the rules,
  with `aws.Config.account_id_endpoint_mode`, for the endpoints per account of DynamoDB, DynamoDB
  Streams, EventBridgeV2 and Kinesis. Left: with `aws.crt.Live` it costs a second resolution of the
  credentials for each call to one of them, the account has come out of the CRT's chain from
  `AWS_ACCOUNT_ID` only, and no call has been sent to such an endpoint.
- **[`smithy.rules#operationContextParams`](/guide/endpoints#request)**, for the five
  operations of DynamoDB that have them.
- **[Endpoint discovery](/guide/endpoints#discovery) where a model requires it**, for the
  {{ $n($t.discovered_operations) }} operations of {{ $list($t.services_with_discovered) }}: the
  layer `aws.Call.Discovery` asks `DescribeEndpoints`, keeps the answer for as long as it says, and
  sends the call there. Without the layer such an operation is refused before it is sent. Left:
  what Timestream really answers has not been seen.

### What the reviews found

Each of the four parts was reviewed independently before the release, and what the reviews found
was fixed. Among it:

- the pages of an operation whose answer has `IsTruncated` went on past a page that said false.
  S3 `ListParts` names a marker on its last page too, and its pages never ended. They now end
  there, for 53 operations of IAM, CloudFront, Route 53 and S3;
- the adaptive limiter took a token that was not there, and slept in one piece for a time worked
  out once. It now takes a token only when one is there, and sleeps in slices of at most
  `max_delay_ms`. Each sleep is bounded, the wait in all is not;
- a waiter trapped on a wait too long to count in milliseconds. A wait is now taken as at most
  1,000,000,000 seconds, some thirty years, and the pause is worked out safely for any input;
- a JMESPath expression nested deep enough overflowed the stack. One deeper than 64 is refused;
- the retry layers of the SDKs' strategies copied the request for every try and added their two `amz-sdk-*` headers
  to those it had. They copy it once, and set the two headers by name;
- an error document after a 200 was missed behind a byte-order mark or a comment. Both are
  passed over now, like the XML declaration;
- a presigned upload carried the checksum of a body nobody would send. A presigned request now
  carries what its input states in headers and nothing computed from a body;
- an operation that requires a checksum was sent `Content-MD5`, where the AWS SDKs send a CRC32.
  It is sent a CRC32;
- a whole answer with the wrong checksum was marked retryable and never retried. It is now checked
  beneath the retry layers, which send the call again;
- a range of an object was held against the checksum of the whole object. A range is not checked,
  and a read of a range asks for no checksum;
- an address a discovery gave was used as it came, with whatever scheme, port or path it named. It
  is taken as a host name and called over HTTPS, and it is kept for the caller it was found for;
- a full cache of rule sets was emptied, so a program with more than 64 services parsed every rule
  set again and again. A new rule set now takes one place;
- asking for the account of the credentials copied the secret key into Blood memory. The account
  and the access key id are read without it.

## Released in 0.6.0 {#released-0-6-0}

0.6.0 holds what issues #6 and #7 list: the rest of Amazon S3 and of signing, and the rest of
credentials and of endpoints. Every item of the two lists is in it but two, which are named at the
end of this section. None of it has met AWS, and
[Limits](/project/limits#met) says what has met AWS Emulator and what has met nothing.

### Amazon S3 and signing {#s3-and-signing-0-6-0}

- **[A checksum in a trailer](/guide/s3#trailer-checksums)** behind a body that is
  [written piece by piece](/guide/streams#uploads): the body goes out `aws-chunked` over TLS and
  ends with a CRC32, or with the checksum of the algorithm the caller names. Left: over plain
  HTTP, and behind a signed payload, no checksum follows the body.
- **[The presigned URL of a copy from another region](/guide/calling-services#presigned-copies)**,
  filled in for the ten operations of EC2, RDS, Neptune and DocumentDB that take a presigned URL
  of themselves.
- **[SigV4A](/guide/endpoints#sigv4a)**, signed by the CRT, for an endpoint that offers nothing
  else: a Multi-Region Access Point of Amazon S3, a global endpoint of EventBridge and
  CloudFront KeyValueStore. Left: `aws.Signer.SigV4`, the signer in Blood, refuses such a call as
  `NoSigV4A`.
- **[S3 Express session authentication](/guide/s3#directory-buckets)** for directory buckets: the
  layer `aws.Call.S3Express` asks `CreateSession`, keeps the session and signs with it, and
  presigns with it.
- **[A transfer manager for Amazon S3](/guide/s3#transfer-manager)**, the package
  `aws.s3transfer`: an upload in parts and a download in ranges, several at once. Left: it
  resumes nothing, copies no directory and reports no progress.
- **[A redirect to the region of a bucket](/guide/s3#region-redirect)**: the layer
  `aws.Call.S3Redirect` sends a call that Amazon S3 refuses for the wrong region once more, to
  the region the answer names when it is one of the partition of the settings, and remembers the
  region once Amazon S3 has answered there. Left: it is a layer a program adds, where the AWS
  SDKs follow by themselves, and a streamed upload is not sent again.

### Credentials and endpoints {#credentials-and-endpoints-0-6-0}

- **[The endpoint settings of Amazon S3 and of STS](/guide/endpoints#s3-settings)**: Transfer
  Acceleration, the addressing style, the region of an ARN, a switch for Multi-Region Access
  Points, and regional or legacy endpoints. Access points on Outposts are reached by their ARN.
- **[SSO and `aws login` profiles](/guide/credentials#sso)** in the default chain of
  `aws.crt.Live`, with the token of an IAM Identity Center session renewed where it can be. Left:
  `role_arn` over a `source_profile` that signs in through IAM Identity Center
  [is not followed](/guide/credentials#sso-not-supported).
- **[A source of bearer tokens that renews them](/guide/credentials#token-provider)**:
  `aws.TokenProvider`, and the layer `aws.Call.Bearer.WithProvider`.
- **[The Outposts ARNs of Amazon S3 Control](/guide/endpoints#s3-control)**, with `aws.s3control`
  as the twelfth checked-in client. Left: it does not fill the account of a call from the ARN.
- **[Endpoint discovery where a model allows it](/guide/endpoints#discovery-settings)** and does
  not require it, which is 46 operations of DynamoDB: `aws.Config.endpoint_discovery`, read from
  `AWS_ENDPOINT_DISCOVERY_ENABLED`. It is off unless asked for, as in the AWS SDKs.

### What the reviews found {#reviews-0-6-0}

Each part was reviewed independently before the release, and what the reviews found was fixed.
Among it:

- an answer of Amazon S3 could name a region of another partition, and the redirect layer sent
  the call there with its session token and its body. A bucket is followed to a region of the
  partition of the settings alone;
- a region was remembered for a bucket before anything was sent there, and kept whatever came of
  it. It is remembered once Amazon S3 has answered there, and dropped when a call to it fails to
  connect, is refused before it is sent, or is answered that the bucket is elsewhere or does not
  exist;
- `Request.address` was a text any program could set once discovery was turned on. It is an
  `aws.DiscoveredAddress`, which only the discovery layer builds and which is good for its
  service alone;
- a discovery that was cancelled counted as a service that gave no answer, and was remembered
  for a minute. Only a connection that failed and a timeout count;
- the session of a directory bucket was held against a clock that may be minutes off. It is held
  for the time its bucket gave it, counted on the local clock, for ten minutes at most, and the
  session of a request is a sealed value of its bucket;
- a checksum the caller named for a streamed upload was dropped without a word where no trailer
  can carry it. Such an upload is refused before anything is sent;
- only the caller that renewed the token of an SSO session got credentials, and the others
  failed. Every caller asks the chain again once the token is renewed;
- an upload of the transfer manager read a whole round more of its source after a part had
  failed, and reported an upload as failed when only the answer to its completion was lost. It
  stops reading at once, and looks at the object;
- the shim lost a connection in two cases: an upload of no bytes whose peer answered at once,
  and a caller that came late for its outcome;
- the account id was sent twice with an Outposts ARN. A header the endpoint rules give replaces
  the one of the same name the input gave.

### Not in 0.6.0 {#not-in-0-6-0}

Two items of the two issues are not in it:

- **A decision on what an instant is** moved to the review of the public API, and
  [was made for 1.0.0](#in-1-0-0).
- **Signing and resolving credentials without holding a worker** waits for Blood: see
  [The rest of the waiting](#the-rest-of-the-waiting).

## Released in 0.7.0 {#distribution}

0.7.0 is distribution, issue #8. It was planned as 0.8.0. Blood has no registry: a package is
published by pushing a Git repository and tagging it, and it is fetched as source. Blood
{{ $facts.blood_version }} fetches this repository from GitHub, and its releases are tags. Of the
four items of the issue two are done and one is decided. The fourth and Windows are named at the
end of this section. No change of 0.7.0 breaks source code: the runtime, the binding and the
checked-in clients are those of 0.6.0 but for the version they carry.

- **All the clients.** <span class="capitalize">{{ $word($facts.clients.length) }}</span> are
  checked in, and [one command](/guide/your-project#any-service) generates the client of any of the
  {{ $n($t.services) }} services into a project: `blood run aws.codegen.main -- add kms` in a clone,
  `scripts/add-client.sh` without one. The model is fetched at the pinned commit and checked by its
  size and its SHA-256 against a [catalog](/guide/generating#catalog). Publishing every generated
  package, in a repository or a branch for each release, was the other way, and it is decided
  against: {{ $n($t.generated_lines) }} lines to host and to generate again at each release, for a
  convenience the command gives.
- **A rule for versions.** Decided. One version number covers the runtime, the generator and the
  checked-in clients. An update of the models alone is a patch release. A change to the public API of
  the runtime is a minor release until 1.0.0. From 1.0.0 on
  [Compatibility](/project/compatibility) is the rule, and it refines this one: an update of the
  models is a patch when it only adds.
- **The CRT without building it by hand.** Each release carries the CRT as archives for Linux
  x86-64 and arm64, macOS arm64 and Windows x86-64, with `SHA256SUMS`, built and attested by the
  workflow `release-crt.yml`. `scripts/install-crt.sh --prebuilt --version <tag>`
  [checks one and installs it](/guide/your-project#crt-archive): by its SHA-256, by its build
  provenance through `gh` when that is there, and file by file against its manifest. With `--vendor`
  it unpacks the archive into a clone, which is what Windows gets. Building from source stays the
  default. It is still a second step beside `blood pkg add`: that goes when Blood has a way to ship
  native libraries with a package, or for a package to build what it links.

### What the rehearsal showed {#rehearsal-0-7-0}

The way from a tag to an installed CRT was rehearsed on the pre-release `v0.7.0-rc.1`:

- the release workflow built the four archives, attested them and attached them to the release
  with `SHA256SUMS`;
- `scripts/install-crt.sh --prebuilt --version v0.7.0-rc.1` installed the archive on Linux x86-64,
  and a program outside the checkout linked against it;
- `gh attestation verify`, with [the arguments the guide gives](/guide/your-project#crt-archive),
  passed for the archives of Linux, macOS and Windows, and refused a wrong tag;
- the manifest of the Linux x86-64 archive says it was built on glibc 2.35 and names 2.33 as the
  oldest glibc it takes.

Left: no install from an archive has been run on macOS or on Windows outside CI.

### Not in 0.7.0 {#not-in-0-7-0}

Two things that were planned for it are not in it, and neither is in this project's hands:

- **Windows for a program of your own** waits for Blood: see [Windows](#windows).
- **aws-c-http as it is released** waits for a release of that library: see
  [aws-c-http](#aws-c-http).

## What remains

In the order it would be taken up. None has a version.

### A request accepted by AWS itself {#real-aws}

*When the project has credentials.* No signed request of this library has been accepted by AWS.
That holds for every protocol, and rpcv2Cbor has the least behind it: no answer of the real
service in this protocol has been read, not even a recorded one in a test. One read-only call to
each of a handful of services with real credentials would say whether AWS and the client agree as
the emulator and the client do. See [Limits](/project/limits#not-verified).

What the emulator cannot serve has met scripted peers alone, and waits on the same thing: bearer
tokens, SigV4A, the addressing of a bucket by its host name, a checksum in a trailer that is
really checked, endpoint discovery, the endpoints of an account, and the providers of credentials
that reach AWS's own hosts. [What is tested](/project/testing#emulator-cannot) has the list.

### The other half of streaming {#streaming}

*Left of 0.4.0.* A request body is
[written piece by piece](/guide/streams#uploads), the transport speaks
[HTTP/2](/guide/streams#http2) for the calls that ask for it, and a program sends a stream of
events while it is answered with one: [calls that go both ways](/guide/streams#duplex), for the
{{ $n($t.duplex_operations) }} operations whose input and output are both streams of events, and
Kinesis `SubscribeToShard`, which only receives, over HTTP/2.

What is left of it before it can be said to work is one such call against a service or an
emulator: none has been answered, and over TLS, where HTTP/2 is asked for in the handshake, the
transport has not been run at all. AWS Emulator cannot be that peer, since its port offers
HTTP/1.1 alone. All of the operations are generated.

[Limits](/project/limits#streaming) has the whole list. What the reviews of 0.3.0 found and left
is still open too: a limit on
[a line that a server never ends](/project/limits#streaming) behind the head of an answer that is read as
it arrives, which takes a second patch to aws-c-http, and tests that call a generated client for the
two forms of event streams that no checked-in client has.

### Fuzzing the C side {#fuzzing-c}

*No version.* The readers written in Blood are [fuzzed](/project/testing#fuzzing). The shim is
driven under sanitizers with inputs written by hand, and neither it nor the CRT under it is given
inputs made by mutation. That takes a harness in C.

### Windows {#windows}

*When Blood allows it.* It was planned for 0.7.0, and is
[experimental](/project/compatibility#platforms) in 1.0.0. Linux and macOS are covered, and on
Windows the workspace builds and its tests pass in CI: see [Limits](/project/limits#platform).
Since 0.7.0 a clone needs no C build there: `scripts/install-crt.sh --prebuilt --vendor` with the
tag of a release unpacks its archive into the clone.
Two things are missing. A program outside a clone that depends on `aws.crt` from Git does not link:
Blood 0.0.23 refuses a directory outside the package on Windows, wherever the CRT is put. CI tried
it. And a request waits for its response inside a C call, because Blood's poller takes sockets only
on Windows. Both wait on Blood: the first on a tree of Windows among those a package may name, or on
a way for a package to build what it links.

### aws-c-http as it is released {#aws-c-http}

*When a release of aws-c-http has the fix.* It was planned for 0.7.0.
`scripts/build-crt.sh` builds aws-c-http with [one patch](/reference/shim#answered-early), one line,
and the archives of a release are built the same way. The patch goes when a release of aws-c-http
has that check.

### A form of JSON for a timestamp {#timestamp-json}

*When Blood has one.* `std.Json` has no form for a `std.time.Timestamp`, so the generator writes
out the JSON of {{ $n($t.time_json_structures) }} structures that it would otherwise derive, and a
date beyond what the type holds is read as the end of its range.
[anomalyco/blood#7262](https://github.com/anomalyco/blood/issues/7262) asks Blood for an
implementation of `std.Json`, a form that is said for each field, and a parse that stops at the
end of the range. [Limits](/project/limits#timestamps) has what it costs until then.

### The rest of the waiting {#the-rest-of-the-waiting}

*When Blood allows it.* It was planned for 0.6.0 and moved out of it, and is a
[limit](/project/limits#blocking) until then. A request waits for its response on a descriptor,
which is a wait Blood's scheduler knows about. Signing and resolving credentials still wait inside a C call, and so
does a request on Windows. And a task that waits is still a parked thread. Blood has no public way yet
to say that a C call blocks
([anomalyco/blood#1558](https://github.com/anomalyco/blood/issues/1558)), nor one for a C thread to
complete a task without a descriptor
([anomalyco/blood#3776](https://github.com/anomalyco/blood/issues/3776)).

Signing was measured at a median of some 6 microseconds, which is not worth a wait. A lookup of
credentials holds its worker on the first call and when the credentials expire, and at no other
time.

### What each release left {#left}

The "Left" of each item [above](#released-0-5-0) is still left unless it says otherwise: a `fails`
row for each operation, the content of a union member the client does not know, a function that
gives the items of all pages, the constants of the adaptive limiter checked against an SDK, what
the transfer manager does not do.

## The main risk

Blood itself: pre-alpha, with an FFI and a capability model that may change. 1.0.0 is written for
Blood {{ $facts.blood_version }}, and [a minor version follows Blood](/project/compatibility#blood)
when it refuses code it took, with what a program has to change. The split used here
limits the exposure. The FFI surface is {{ $facts.native_functions }} C functions, the generated
packages contain no logic, and the generator's output format is the only contract between them.
