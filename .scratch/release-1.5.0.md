<div align="center">

<a href="https://guizmaii-opensource.github.io/blood-aws/">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v1.5.0/docs/assets/banner-dark.svg">
    <img src="https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v1.5.0/docs/assets/banner-light.svg" alt="blood-aws: AWS, native in Blood." width="440">
  </picture>
</a>

<p>
  <b>blood-aws 1.5.0</b>: AWS Lambda extensions, and signed URLs and cookies for Amazon CloudFront.<br>
  100% AWS services coverage: 457 services, 20,849 operations, from AWS's models of 23 December 2026.<br>
  A program on 1.4.0 changes the tag and nothing else.
</p>

<p>
  <a href="https://guizmaii-opensource.github.io/blood-aws/"><b>Documentation</b></a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/guide/lambda#extensions">A Lambda extension</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/guide/cloudfront">Amazon CloudFront</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/guide/telemetry">Telemetry</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/reference/baws"><code>baws</code></a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-5-0">From 1.4.0 to 1.5.0</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/project/compatibility">Compatibility</a> ·
  <a href="https://guizmaii-opensource.github.io/blood-aws/project/limits">Limits</a>
</p>

<table>
  <tr>
    <td align="center"><b>0.0.25</b><br><sub>the Blood it is written for</sub></td>
    <td align="center"><b>445</b><br><sub>public declarations added</sub></td>
    <td align="center"><b>0</b><br><sub>public declarations changed</sub></td>
    <td align="center"><b>457</b><br><sub>AWS services, each one command away</sub></td>
    <td align="center"><b>1,614</b><br><sub>tests, all of them offline</sub></td>
  </tr>
</table>

</div>

> [!WARNING]
> **Nothing of this release has met AWS itself.** No signed URL or cookie of `aws.cloudfront_signer` has been given to a CloudFront distribution, and no token of `aws.tokens` to a cache of Amazon ElastiCache or a cluster of Amazon MemoryDB: what they are made of is held against AWS's documentation, botocore, `openssl` and AWS's own samples. An extension written with `ExtensionsApi` ran under `aws-lambda-rie`, the emulator of the Lambda APIs that AWS publishes, on x86-64, and the Lambda runtime has still never run on AWS Lambda. The project has no AWS account. What 1.0.0's notes said still holds for the rest: no request has been accepted by AWS itself, AWS Emulator stands in for it in CI, and Blood is pre-alpha, at 0.0.25. Read [Limits](https://guizmaii-opensource.github.io/blood-aws/project/limits) before you rely on it.

## Highlights

- **100% AWS services coverage: 457 services, 20,849 operations.** The models are those 1.4.0 pins, of 23 December 2026: every service of them has a client, one `baws add` away, and every operation of each is generated. Nothing of them moved in this release.
- **A Lambda extension, written in Blood.** [`ExtensionsApi`](https://guizmaii-opensource.github.io/blood-aws/guide/lambda#extensions) is the Lambda Extensions API as a service: a program registers, is told of every invocation of the function it runs beside and of the shutdown, and reports a failure. `run_extension` is the loop, `ExtensionsApi.Scripted` runs the same code in a test with no Lambda, and `baws lambda package --extension NAME` writes the layer, one static program.
- **Typed events for seven more sources.** The triggers of an Amazon Cognito user pool, Amazon CloudWatch Logs, Apache Kafka (Amazon MSK and a self-managed cluster), Amazon SES, a custom resource of AWS CloudFormation, Amazon Data Firehose and a rotation of AWS Secrets Manager: [the events of 1.5.0](https://guizmaii-opensource.github.io/blood-aws/guide/lambda#more-events). With those of 1.3.0 and 1.4.0, seventeen sources have typed events.
- **Signed URLs and signed cookies for Amazon CloudFront.** [`aws.cloudfront_signer`](https://guizmaii-opensource.github.io/blood-aws/guide/cloudfront) makes both, with a canned or a custom policy, and `aws.crt.CloudFrontKey` signs them with a private key in PEM: RSA of 2048 to 4096 bits or ECDSA on P-256, over SHA-1, the default, or over SHA-256.
- **Tokens for Amazon ElastiCache and Amazon MemoryDB.** [`aws.tokens.elasticache`, `aws.tokens.elasticache_serverless`](https://guizmaii-opensource.github.io/blood-aws/guide/credentials#elasticache-tokens) and [`aws.tokens.memorydb`](https://guizmaii-opensource.github.io/blood-aws/guide/credentials#memorydb-tokens) make the token a user of IAM gives for a password, as `aws.tokens.rds` does for a database.
- **`baws add otel`, and a real OpenTelemetry Collector.** [`baws add otel` and `baws add metrics`](https://guizmaii-opensource.github.io/blood-aws/reference/baws#add-telemetry) write the grants Blood asks for and add the telemetry packages to a project, in order. CI now sends the spans of the guide's program to the OpenTelemetry Collector itself, `otelcol` 0.167.0, and reads what it wrote out.
- **Four of the repository's checks are written in Blood**, in `tools/`: no check behind the compatibility promise needs `python3` any more.

## Upgrading from 1.4.0

Nothing to change in a program. Write `v1.5.0` where `package.blood` says `v1.4.0`, in the line of every package of this library, and fetch:

```sh
blood pkg lock
blood check
```

- **Blood stays at 0.0.25.**
- **The hand-written API only grew.** `api/surface.txt`, the list of public declarations the promise covers, has 445 lines more than in 1.4.0: `aws.lambda_runtime` has 423 of them (388 for the events, 35 for the Extensions API), `aws.cloudfront_signer` 17, `aws.tokens` 3, and `aws.crt.CloudFrontKey` and `aws.Upload.discarding` one each. No line of 1.4.0 is gone or changed.
- **AWS's models did not move.** The pinned commit of [aws/api-models-aws](https://github.com/aws/api-models-aws) is that of 1.4.0, `2db75858fb106a3570a7f936172e785c7b2f12c1`, of 23 December 2026, so this release has nothing to list of what an update of the models changed or removed.
- **The twelve checked-in clients are those of 1.4.0** but for one line each: the comment that records the generator says 1.5.0.
- **Clients you generated into your project compile as they are**, those of the generators of 1.0.0, 1.1.0, 1.2.0, 1.3.0 and 1.4.0.
- **The AWS Common Runtime is that of 1.4.0, and the C file of the binding is not.** The nine libraries, their pins, the patch and the script that builds them did not move: no library has an old and a new tag to name, and the archives of this release hold the libraries the archives of 1.4.0 hold. `aws/crt/shim.c` has two functions more, the one that signs for CloudFront among them; it is the first change of that file since 1.0.0. That file is in no archive: it is a source of the package `aws.crt`, which Blood fetches at the tag and compiles in the build of your program, against the headers of the installed CRT. So **an installed CRT of 1.4.0 serves a program on 1.5.0**, and nothing has to be installed again: the new functions call aws-c-cal, whose headers and library that CRT has. `baws doctor` of 1.5.0 says of such a machine, in a note and not as a finding, that the two releases are built on the same CRT. `baws crt install --version v1.5.0` puts the same libraries there under the new number.
- **`baws`** has every command, option and exit status of 1.4.0, with the same meaning.

Two things behave differently, and the compiler finds neither. Both are in the Lambda runtime, in what it does when the Runtime API answers before it has taken all of an answer:

- **An answer Lambda refuses on a connection it then holds is the failure of its invocation, and no longer the end of the function.** This is for a function that asked for the bound on a Runtime API that stalls, with `RuntimeApi.Graceful.With` or `RuntimeApi.Live.Bounded`. When the Runtime API answered an answer or a `write` of a stream early with a refusal (the 413 for one that grew too large) and then neither read the rest nor closed the connection, 1.4.0 ended the function as `RuntimeApiTimeout` once the bound ran out. From 1.5.0 the layer then looks at what the Runtime API sent meanwhile: a status of 400 or more is the answer to the request, the invocation fails with it, and the loop serves the next one. Lambda and its emulator close the connection in that case, which 1.4.0 read already. [A Runtime API that stalls](https://guizmaii-opensource.github.io/blood-aws/reference/lambda-runtime#stall).
- **After any early answer to a stream, the connection is opened anew**, under each of the four layers. 1.4.0 kept it after a status from 500 on, in the middle of a request Lambda takes no more of. The error a `write` fails with is the one it failed with.

And for who ran them: `baws add otel` and `baws add metrics` ended with status 2 in 1.4.0, as the name of no service, and are commands now.

[From 1.4.0 to 1.5.0](https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#to-1-5-0) has the same in full.

## Added

- **`aws.lambda_runtime.ExtensionsApi`**, a service with the operations `register`, `next`, `init_failed` and `exit_failed`, and its layers `ExtensionsApi.Live(endpoint, name)` and `ExtensionsApi.Scripted(registration, events)`, with `ExtensionRecorded.told()` for a test that reads what the extension told Lambda; `start_extension`, `run_extension` and `extension_name`; `ExtensionEvents`, `ExtensionEvent` with `is_invoke`, `is_shutdown`, `remaining` and `trace_parent`, `Registration`, and the constant `EXTENSIONS_API_VERSION` (`2020-01-01`). [An extension](https://guizmaii-opensource.github.io/blood-aws/guide/lambda#extensions).
- **`baws lambda package --extension NAME`** writes the content of a layer: the program as `extensions/NAME`, where Lambda looks for the extensions of a function, in `extension.zip` unless `--out` names another file. `examples/lambda_extension` is the extension of the guide.
- **`aws.lambda_runtime.events`**: 52 structures for seven more sources. `CognitoPreSignupEvent`, `CognitoPostConfirmationEvent`, `CognitoPreAuthenticationEvent`, `CognitoPostAuthenticationEvent`, `CognitoPreTokenGenerationEvent`, `CognitoPreTokenGenerationV2Event` (versions 2 and 3 of the trigger) and `CognitoCustomMessageEvent`, each answered with itself; `CloudWatchLogsEvent`, whose `awslogs.decode()` unpacks the log events; `KafkaEvent`; `SesEvent` and `SesDisposition`; `CloudFormationCustomResourceRequest` with `answer`, which makes the `CloudFormationCustomResourceResponse` the function sends; `FirehoseEvent` and `FirehoseResponse`; `SecretsManagerRotationEvent`; and `SqsMessage.sns_message`, for a queue subscribed to a topic. They are read as the events of 1.4.0 are: no member that is `null`, missing or of another type makes an event unread, and a record of Kafka or Firehose that is not the base64 Lambda documents is handed over as it came. [The reference](https://guizmaii-opensource.github.io/blood-aws/reference/lambda-runtime#events-1-5-0) lists every declaration.
- **`aws.cloudfront_signer`**: `url` and `cookies` for a canned policy, `url_with_policy` and `cookies_with_policy` for a custom one, `Policy` (the resource, when it ends, when it starts, an address range) with `statement`, `canned_policy`, the enum `Hash` (`Sha1`, `Sha256`), and the service `KeyPair` that signs. **`aws.crt.CloudFrontKey(key_pair_id, private_key_pem)`** provides it through aws-c-cal, from a key of RSA in PKCS#1 or PKCS#8, or of ECDSA on P-256 in SEC 1 or PKCS#8, with its public key or without. The document of a key of ECDSA is read by the binding itself, the same way on every system, and one whose public key is not the one of its private key is refused. Before anything is signed, a URL that does not begin with `http://` or `https://` is refused, and so are a URL with a query parameter of its own named as one of CloudFront's, in any capitals or percent-encoded, and a URL CloudFront would read as a pattern under a canned policy. No failure repeats text of the key. [Amazon CloudFront](https://guizmaii-opensource.github.io/blood-aws/guide/cloudfront).
- **`aws.tokens.elasticache(cache, user, signing_region)`, `aws.tokens.elasticache_serverless`** and **`aws.tokens.memorydb(cluster, user, signing_region)`**: tokens good for 15 minutes, made without a request, as those for a database are.
- **`aws.Upload.discarding(output, options)`**: an upload on no wire, which counts and drops what is written and answers with the output it was given. It is what a layer that stands in for a generated client [answers an `_upload` operation with](https://guizmaii-opensource.github.io/blood-aws/guide/testing#upload-layer).
- **`baws add otel` and `baws add metrics`**, with `--project`, `--dry-run`, `--no-check`, `--repository`, `--tag` and `--rev`, and the statuses 0, 1, 2 and 6 of `baws add`. A run that fails puts the project's manifests and lock file back as they were, and writes over no file that something else changed in the meantime: it names that file instead. A manifest or a lock file that is a symbolic link is refused, as Blood refuses it.
- **`tools/`**, the package `aws.tools`: the check of the public surface, the comparison of the clients of two model updates, the coverage of the generator check and the table of the CRT's pins that `baws` carries, written in Blood. `scripts/check-surface.sh`, `scripts/check-models-update.sh`, `scripts/check-generator-compat.sh --coverage` and `scripts/crt-pins.sh` start them, and print, write and end as they did. `scripts/check-tools-port.sh` holds each against the Python and the shell of v1.4.0, byte for byte, for this one release.
- **`scripts/fetch-otelcol.sh`** fetches the pinned release of the OpenTelemetry Collector, held against a SHA-256, and **`scripts/check-lambda-ways.sh`** checks that the Lambda check asks for root only when told to.
- **Two tables in the docs**: [which AWS Common Runtime each release is built on](https://guizmaii-opensource.github.io/blood-aws/project/compatibility#crt-releases), with the nine libraries and their tags, from one checked-in file the build of the site holds to the checkout; and [why 1.4.0 counts fewer services and operations than 1.3.0](https://guizmaii-opensource.github.io/blood-aws/guide/upgrading#models-1-4-0).

## Changed

- **The Lambda runtime sees a refused answer under the bound, and opens the connection anew after an early answer to a stream**, as said under Upgrading.
- **`scripts/check-telemetry.sh`** ends by running the guide's program against the OpenTelemetry Collector: `otelcol` 0.167.0, fetched from github.com for Linux on x86-64, or the one `OTELCOL` names. `--no-collector` is the run of 1.4.0. `scripts/check-consumer-telemetry.sh` adds the packages with `baws add otel metrics`.
- **`scripts/check-lambda.sh`** also packages the extension and has the emulator start it beside the function, in a mount namespace of its own; it tries `sudo` only with `LAMBDA_CHECK_EXTENSION=require` or `LAMBDA_CHECK_SUDO=1`, and leaves that part out, and says so, where no namespace can be made.
- **CI runs the Lambda check on arm64 as the machine does**, on `ubuntu-24.04-arm`, beside the leg on x86-64 that runs the function for arm64 under QEMU.
- **`scripts/blood_decls.py` is gone**: the reader of Blood declarations the three Python checks shared is `tools/decls.blood`.
- **`api/generator-compat.txt` lists `v1.4.0`** beside `v1.0.0`, `v1.1.0`, `v1.2.0` and `v1.3.0`: CI builds clients with the generator of each and type-checks them against the runtime of each push.
- **The twelve checked-in clients** name the generator of 1.5.0 in the line that records them. Nothing else of them changed.
- **Docs**: what the pages say of Amazon ElastiCache, Amazon RDS and Amazon CloudFront that was written from memory was held against AWS's guides on docs.aws.amazon.com, and each statement names the page it rests on. `ResourceType=ServerlessCache` is the guide's own.

## What was verified, and what was not

Run for this release, on one Linux x86-64 machine, with Blood 0.0.25:

- `blood check` and `blood lint` pass. `blood test` runs 1,614 tests, all of them offline, and all pass; 1.4.0 had 1,490. The 147 tests of `baws` and the 35 of `aws.tools` are among them.
- `scripts/check-telemetry.sh` passes: the telemetry workspace is checked, linted and tested (10 tests of `aws.otel` and `aws.metrics`, which `blood test` at the root does not run), its program ran against the two stand-ins, and then twice against `otelcol` 0.167.0, which took each export, as protobuf and as JSON, and scraped the metrics the program printed. `scripts/check-consumer-telemetry.sh` passes: `baws add otel metrics` adds the packages to a program outside the repository, which builds and runs.
- `scripts/check-lambda.sh --arm64` passes with the extension required: the function answers under `aws-lambda-rie` on x86-64 and, for arm64, under QEMU, and the extension of `examples/lambda_extension`, packaged by `baws lambda package --extension`, is started by the emulator beside the function, registers, is told of two invocations and of the shutdown, and reports a failure to start.
- `scripts/check-surface.sh` holds the public declarations to `api/surface.txt`, 1,369 lines. `scripts/check-generator-compat.sh` passes for the generators of 1.0.0 to 1.4.0 and for that of this release. `scripts/check-tools-port.sh` passes: in nine comparisons the tools written in Blood print what the Python and the shell of v1.4.0 print, byte for byte.
- The twelve checked-in clients were generated again by the generator of 1.5.0 and type-checked: one line of each changed. The 457 clients were not generated again for this release: the models and the generator are those of 1.4.0, the generator but for its version, and what 1.4.0's notes say of the 457 and of the 14,869 endpoint tests was run then.
- **What the signer for CloudFront and the tokens were held against.** With a key of RSA, five URLs are byte for byte those of botocore's `CloudFrontSigner`, over SHA-1 and over SHA-256, and each signature was made a second time with the `openssl` command. A signature of ECDSA is another each time, so each is verified: by aws-c-cal in the tests, and outside it by the `cryptography` package of Python: 640 signatures of 21 keys in every form that is read (SEC 1 and PKCS#8, with the public key and without, the private number in 32 bytes, in fewer and in 33), and, before the reader of those keys was rewritten, 18 URLs and sets of cookies. The reader was given 120,000 changed documents under AddressSanitizer and LeakSanitizer: it overran and lost nothing, 4,085 of them were still read, and each of those signed with the private number it held. The tokens of ElastiCache are byte for byte what the Python sample of the ElastiCache User Guide gives with botocore, and the token of MemoryDB what the Python sample of the MemoryDB Developer Guide gives with botocore, and the signature the Java sample of that page gave when it was run once.
- **What the pages say of AWS was read on docs.aws.amazon.com**, on 28 December 2026, and each statement names its page: what CloudFront does with a policy, which keys it takes, what ElastiCache and MemoryDB ask of a token, of the user and of TLS.
- **A CRT packed before the C file changed serves this release**: the program of `scripts/check-consumer-telemetry.sh`, outside the repository, was built and linked against an installed CRT whose manifest records the `shim.c` of 1.0.0 to 1.4.0.
- CI ran the tests of the released commit on Linux x86-64 and arm64, macOS arm64 and Windows x86-64, and the Lambda check on x86-64 and on arm64.

Not verified:

- **Nothing ran on AWS itself.** The project has no AWS account. No request has been accepted by AWS with real credentials, no function and no extension has run on AWS Lambda, and nothing this release adds has been given to the service it is for.
- **No signed URL or cookie has met CloudFront, with either kind of key or either hash.** Two things in them rest on reading and on no run: where `Hash-Algorithm=SHA256` stands in a URL, which is where the Developer Guide's example and the source of `@aws-sdk/cloudfront-signer` have it, and the fourth cookie, `CloudFront-Hash-Algorithm`. botocore knows neither, and signs no cookies at all: their values are the parts of the URLs that were compared.
- **No token has met a cache of ElastiCache or a cluster of MemoryDB.** The formats are AWS's documented ones and botocore's signatures; that the services take them, nothing here has shown.
- **The extension ran under `aws-lambda-rie` only, on x86-64.** Not under QEMU for arm64, and never on AWS Lambda. The emulator does not give the account id a registration asks for, so `Registration.account_id` was read from a server of the tests alone. That Lambda starts the program of a layer `baws lambda package --extension` writes, and holds an invocation until the extension asks for its next event, is what AWS documents. An internal extension was not tried.
- **The events are read from samples, not from AWS.** Each of the 52 structures was held against the declarations and samples of AWS's event libraries, of Powertools for AWS Lambda and of the AWS SAM CLI; none was produced by AWS for this project. Three things rest on AWS's documentation and on no sample of its runtimes: `linkParameter` of Cognito's custom message trigger and version 3 of its pre token generation trigger, the schema metadata of a record of Kafka, and the `detail` of EventBridge Scheduler.
- **The refusal under the bound has met a server of the tests.** Lambda and its emulator close the connection after a refusal; a Runtime API that holds it is what the tests play.
- **macOS and Windows are covered by what CI runs there, and by nothing else.** The signatures are made by aws-c-cal, which uses AWS-LC on Linux, the Security framework on macOS and BCrypt on Windows. Everything above was run on Linux x86-64. Which documents of a key of ECDSA are read does not depend on the system: the binding reads them itself. That the two other libraries sign with the private number it hands them, over a SHA-1 as over a SHA-256, and verify under a public point, was read in the source of aws-c-cal 1.0.0; the tests that would show it run in CI on those systems and on no machine of the project's.
- **aws-c-cal's reader of a key of ECDSA is gone around, not fixed.** For a key whose document carries no public key, which RFC 5915 allows, `aws_ecc_key_pair_new_from_asn1` of aws-c-cal 1.0.0 does not do the same on every system: on Linux it refuses such a key in SEC 1, and for one in PKCS#8 it makes a new key pair, so that what it returns would sign with a key of chance; on macOS and Windows it takes both. On Linux it also loses 176 bytes when the private number or the public point is none of the curve, and on no system does it compare the two or mind what follows the document. The binding does not call it: `shim.c` reads the document itself and hands aws-c-cal the 32 bytes of the private number, as aws-c-auth does for Signature Version 4A, and verifies each signature under the public key of the document when there is one. A key without its public key signs correctly so, in SEC 1 and in PKCS#8, and was verified outside the CRT.
- **A real Collector, and no backend.** One release of `otelcol`, one small trace, on Linux x86-64. No tracing backend has shown the spans, no Prometheus has stored the metrics, OTLP over gRPC is not sent, and AWS X-Ray has taken nothing.
- **The last signing commit was reviewed independently**, the one that added SHA-256, the keys of ECDSA and the token of MemoryDB. The review found no defect of high or medium severity and seven of low severity, all fixed in this release: a stricter reading of a key of ECDSA (three of the seven: private numbers that are not 32 bytes long, a public key that is not the one of its private key and bytes after the key, and a leak in aws-c-cal that a damaged key reached), a check of the scheme of a URL, a wider check of the names CloudFront reserves, what `baws add otel` puts back after a failure, and a sentence on the samples of the MemoryDB guide that was wrong. Those fixes passed the tests, the sanitizers and CI on every system, and no second reader went over them.
- **The release workflow ran as a dry run on the released commit**, on the four systems: it built and checked the archives and the four programs of `baws` and wrote the Homebrew formula, and attached, attested and pushed nothing. The push of the formula to the tap is what ran for 1.4.0.

## Installing `baws`

`baws` has every command, option and exit status of 1.4.0, with the same meaning, and two things more: `baws add otel` and `baws add metrics`, and `--extension` of `baws lambda package`. Three ways to get it. The first two install the program the release carries.

**The bootstrap of the release.** No Blood, no clone. The version is required: there is no "latest".

```sh
curl --proto '=https' --tlsv1.2 -fsSL https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v1.5.0/scripts/install-baws.sh | sh -s -- --version v1.5.0
```

On Windows, in PowerShell:

```powershell
$f = Join-Path $env:TEMP 'install-baws-v1.5.0.ps1'; try { irm https://raw.githubusercontent.com/guizmaii-opensource/blood-aws/v1.5.0/scripts/install-baws.ps1 -OutFile $f; powershell -NoProfile -ExecutionPolicy Bypass -File $f -Version v1.5.0 } catch { throw }
```

That is one line. It saves the bootstrap into your temporary directory and runs that file in a PowerShell of its own with `-ExecutionPolicy Bypass`, for that one run: a Windows as it is installed runs no script file at all. When the download fails, nothing is run. A policy set by your organisation (Group Policy) still wins.

Either bootstrap refuses a program whose SHA-256 is not the one `SHA256SUMS` lists, and only then installs it, into `$HOME/.local/bin` (`BAWS_INSTALL_DIR` names another directory), or `%LOCALAPPDATA%\blood-aws\bin` on Windows.

**Homebrew**, on macOS (arm64) and Linux (x86-64 and arm64):

```sh
brew install guizmaii-opensource/tap/baws
```

**From source**, in a clone at the tag, with Blood 0.0.25 and nothing else. It needs Blood, so it is a way only where Blood has a toolchain: not on a Mac with an Intel processor.

```sh
git clone --depth 1 --branch v1.5.0 https://github.com/guizmaii-opensource/blood-aws.git
cd blood-aws && blood build baws.main --release -o baws
```

**The files of the release**

| System | Program |
|---|---|
| Linux x86-64 | `baws-v1.5.0-linux-x86_64` (static) |
| Linux arm64 | `baws-v1.5.0-linux-arm64` (static) |
| macOS arm64 | `baws-v1.5.0-macos-arm64` |
| Windows x86-64 | `baws-v1.5.0-windows-x86_64.exe` |

Each is listed in `SHA256SUMS` with the four archives of the CRT. The SHA-256 says which file it is, not who made it. To ask GitHub who built a program you downloaded:

```sh
gh attestation verify baws-v1.5.0-linux-x86_64 --repo guizmaii-opensource/blood-aws \
  --signer-workflow guizmaii-opensource/blood-aws/.github/workflows/release-crt.yml \
  --source-ref refs/tags/v1.5.0 --deny-self-hosted-runners
```

**What that answer covers, and what it does not.** The attestation says which workflow built the file, from which commit, on GitHub's own runners. The bytes of `baws` also depend on the Blood toolchain that compiled it, and Blood publishes its toolchain with SHA-256 sums and no attestation of its own. The release build does not take those sums from Blood's release at build time: the commit of the tag holds the SHA-256 of Blood 0.0.25's archive for each system and of its two installers (`.github/actions/setup/blood-toolchain.sha256`), and the build stops when what it fetched is another file. So each `baws` was built by a Blood you can name by its SHA-256. Who built that Blood is not proven: trusting `baws` includes trusting Blood's release 0.0.25, as building `baws` from source does.

## Limits

- **AWS itself.** As for 1.0.0: no request has been accepted by AWS. AWS Emulator stands in for it, and it is lenient where AWS is not. The project has no AWS account, and [proof on AWS itself](https://guizmaii-opensource.github.io/blood-aws/project/roadmap#planned-1-6-0) is the first item of the plan for 1.6.0.
- **The signer for CloudFront has met no distribution**, as said above. It signs with an RSA key of 2048 to 4096 bits, where CloudFront also documents 1024 bits for a key pair of the account, and refuses a time after 2038-01-19T03:14:07Z. Not in it: a key behind a passphrase, a key that stays in AWS KMS (a `KeyPair` layer of your own can ask one), and a policy without a resource. A key of ECDSA in SEC 1 that names no curve is refused, as OpenSSL refuses it, and so is a public key written as a compressed point. The names CloudFront reserves in a query string are refused in any capitals and percent-encoded too, which is more than its guide forbids.
- **The tokens of ElastiCache and MemoryDB have met no cache and no cluster**, as said above. boto3 has no function for either token to hold them to.
- **A function and an extension have not run on AWS Lambda**, as said above. Not in the Lambda runtime: the Telemetry API and the Logs API, which an extension receives on a port it listens on, an internal extension, the triggers of Cognito other than the seven, and sources other than the seventeen that have typed events, which a structure of your own or raw JSON reads.
- **Nothing bounds a Runtime API that stalls unless the function asks for it.** `RuntimeApi.Graceful` and `RuntimeApi.Live` wait as in 1.3.0; `RuntimeApi.Graceful.With` and `RuntimeApi.Live.Bounded` give up after 30 seconds without a byte, or what `LiveOptions.stall_timeout_ms` says. The bound is not the default because no run on AWS Lambda has shown how long Lambda leaves a stream without a byte for a caller that reads slowly. Lambda's own Runtime API has never stalled in front of it.
- **Telemetry has met a Collector, and no backend and no AWS service**, as said above. Not in it: OpenTelemetry metrics and logs over OTLP (`aws.metrics` is Prometheus text), a span for a try, sampling by X-Ray's rules, X-Ray segments, and baggage.
- **`aws.otel` and `aws.metrics` are not in the root workspace.** They depend on Blood's `otel` and `metrics`, which are fetched; `scripts/check-telemetry.sh` checks them. `baws add otel` writes only the four grants the guide gives, and stops at any other.
- **The generated test layers do not script an upload.** The `_upload` form of an operation fails as `NotProvided` under one; a layer of the test's own answers it with `aws.Upload.discarding`.
- **`scripts/check-telemetry.sh` fetches a Collector for Linux on x86-64 only.** On another system it needs `OTELCOL` or `--no-collector`. The extension part of `scripts/check-lambda.sh` needs a mount namespace, and is left out, and said, where none can be made.
- **`baws lambda package` was run on Linux.** From macOS or Windows it has not been tried. The static build needs a musl on the machine, and for arm64 on another processor a musl for aarch64. `--dynamic` is for a Linux machine with the processor of the function.
- **Amazon EC2 has no checked-in test layer.** `baws add ec2 --test` generates it on demand.
- **What `baws` prints is outside the promise**, and so are the bootstraps, the Homebrew formula, the scripts for contributors and `aws.tools`.
- **`baws` on Windows** is tested in CI and has not been run there by hand. `baws.exe` needs the Visual C++ runtime.
- **No `baws` for a Mac with an Intel processor**, and none can be built there: Blood has no toolchain for that system.
- **`baws add` for a project on another release than its own** builds that release's generator from source, which needs Blood and a network.
- **Not in this release, and planned for 1.6.0**: proof on AWS itself, which needs an AWS account; the Lambda Telemetry and Logs APIs; the triggers of Cognito that are left; typed events for Amazon MQ, Amazon DocumentDB and AWS IoT; generated test layers that script the operations whose request body is streamed; OpenTelemetry metrics over OTLP; sampling by the rules of AWS X-Ray; and the removal of `scripts/check-tools-port.sh`. The run on AWS Lambda was planned for 1.5.0. [Roadmap](https://guizmaii-opensource.github.io/blood-aws/project/roadmap#planned-1-6-0) has the plan.
- **HTTP/2 and event streams sent by the program** rest on unit tests and on signature vectors of the AWS Common Runtime: the emulator serves HTTP/1.1 only.
- **Not exercised against a server**: SigV4A and multi-region access points, virtual-hosted S3 addresses, endpoint discovery, account endpoints, and the web-identity, SSO and instance-metadata credential providers. The tokens for a database and the presigned POST are held against botocore's signatures, and were given to no database and no bucket.
- **Windows is experimental** for the library too, and a program outside a clone still cannot link there. This waits on Blood.
- **Only the latest release is maintained.** 1.4.0 gets nothing more.
- **Blood is pre-alpha.** A Blood release that breaks source brings a minor release of this library, as 1.2.0 was.

The [Limits](https://guizmaii-opensource.github.io/blood-aws/project/limits) page has every limit in detail.
