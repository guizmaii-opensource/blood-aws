# Security

## Reporting a vulnerability

Report it in private, through GitHub's security advisories for this repository:

<https://github.com/guizmaii-opensource/blood-aws/security/advisories/new>

Do not open a public issue, a discussion or a pull request for it. An advisory is seen by the
maintainer alone until a fix is released.

Say what you can of:

- the release or the commit, the version of Blood and the platform;
- what an attacker has to control: an answer of a service, a model, an environment variable, a
  file, a URL;
- what happens, and a way to see it happen. An input for a fuzz target is welcome:
  `AWS_FUZZ_INPUT=<hex> scripts/fuzz.sh <target>`.

The project has one maintainer and promises no time to answer by.

## Which releases get fixes

Only the latest release. A fix is a new release on top of it. No earlier release gets one, and
releases before 1.0.0 get none.

## In scope

- **The Blood code of this repository**: the runtime (`aws/`), the binding (`aws/crt/`), the
  transfer manager (`aws/s3transfer/`), the generator (`codegen/`) and the generated clients.
  For example: a request that is signed for another host or region than the one it is sent to,
  credentials or a token in a log line, an error message or a URL where they do not belong, an
  answer of a service that makes the client trap, hang or keep memory without bound, a model
  that makes the generator write code its author did not mean.
- **The C shim**, `aws/crt/shim.c`: memory safety, and what it hands to the AWS Common Runtime.
- **The release archives** of the AWS Common Runtime that a release carries, their `SHA256SUMS`
  and their attestations, and the scripts that build, check and install them
  (`scripts/package-crt.sh`, `scripts/install-crt.sh`, `scripts/add-client.sh`).

## Not in scope here

- **A fault in a library of the AWS Common Runtime itself**, s2n-tls and AWS-LC included. Report
  it to AWS Security, by email to <aws-security@amazon.com>. AWS's own page on reporting a
  vulnerability, under <https://aws.amazon.com/security/>, says what to send. Once AWS has
  released a fix, blood-aws moves its pin in a patch release with new archives. Tell this project
  too if a release of blood-aws pins a version with a known fault.
- **A fault in Blood**, its compiler or its standard library. Report it to the Blood project.
- **A fault in an AWS service, or in AWS Emulator.**
- **The examples, the tests and the website.** A fault there is a bug: open an issue.

## What to know before relying on this library

- No request of this library has been accepted by AWS itself. The project has no AWS credentials,
  and AWS Emulator stands in for AWS in its tests.
- The readers written in Blood are fuzzed. The C shim and the libraries under it are not.
- Blood is pre-alpha.

The website says more under "Limits", "What is tested" and "Compatibility":
<https://guizmaii-opensource.github.io/blood-aws/project/limits>.
