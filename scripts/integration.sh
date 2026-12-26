#!/bin/sh
# Runs the examples end to end against AWS Emulator, AWS's own local emulator
# (https://github.com/aws/aws-emulator), on localhost:
#
#     scripts/integration.sh [EXAMPLE...]
#         default: handwritten sqs dynamodb list scheduler s3 iam sns ec2 bedrock eventbridgev2
#                  signatures waits s3checks lambda session kinesis
#
# The examples reach the emulator the way they reach AWS: over TLS, trusting the certificate it
# publishes, with the access key it makes for the run. It verifies the Signature Version 4 of
# every request with the signer of the AWS SDK for Rust; examples.signatures shows that it
# looks, with requests that are signed wrongly, changed after they were signed or past their
# time, and the script ends with one more, a whole example run with another secret, which has
# to be refused. It also enforces what the services enforce: a schedule needs an IAM role that
# exists, and the script makes that role with the AWS CLI.
#
# `load` is one more name, and not among the default: it runs for minutes.
#
#     scripts/integration.sh load
#
# Four of the names stand for more than `blood run`:
#
#   - load runs examples.load, minutes of calls from many tasks at once that are each held
#     against what was sent, and reads the process from outside while it runs: every ten
#     seconds its resident memory (`ps -o rss=`) and its open descriptors (the entries of
#     /proc/PID/fd, where there is a /proc). The example reads both itself, from inside, at
#     moments when no call is under way, and fails on its own bounds, which are the fine
#     ones. The script cannot tell such a moment, so its bounds are coarse, and are there
#     for what the example's own readings would miss if they were wrong: the descriptors
#     stay under what the tasks and the pools account for (four for each task, twice the 16
#     connections of a pool, and 64), and the memory of the last reading is no more than
#     $BLOOD_AWS_LOAD_OUTSIDE_MARGIN_MIB (default 128) above the first reading taken thirty
#     seconds into the run or later: ten seconds after the example stopped for its own first
#     reading at rest, $BLOOD_AWS_LOAD_SETTLE_SECONDS (default 20) in, when it holds less
#     than at work. At work the memory of a run that leaks nothing wanders by some tens of
#     MiB. $BLOOD_AWS_LOAD_SECONDS (default 120) is how long the steady part runs and
#     $BLOOD_AWS_LOAD_TASKS (default 64) how many tasks there are; examples/load.blood names
#     the other variables, which pass through.
#   - kinesis is no checked-in example: its client is not checked in. The script copies the
#     workspace (workspace.blood, aws, codegen, conformance, examples) into its temporary
#     directory, generates the client there the way from a clone, `blood run aws.codegen.main
#     -- add kinesis`, which downloads one model from GitHub, puts scripts/emulator/kinesis.blood
#     among the examples of the copy and runs it. It is a copy, not the clone with a clean-up
#     afterwards, because no clean-up runs when the script is killed outright: the clone
#     would keep aws/kinesis, examples/kinesis.blood and a changed examples/package.blood.
#     The price is one build of the examples away from the clone's cache.
#   - s3checks is followed by curl: the example writes presigned URLs as files of curl
#     options, curl puts an object with one and reads it back with another, and a URL that was
#     good for one second has to be refused.
#   - lambda is followed by a look at the bytes of one answer. The emulator answers
#     DeleteFunction in a way the HTTP client of the examples refuses as a protocol error, so
#     the script makes a second function with the AWS CLI, deletes it with curl, which signs
#     the request itself, and prints the head of the answer and what follows it. A 204 that
#     announces a body is the emulator's doing, and is said. The run fails only when the
#     example met the transport error and curl's answer has nothing wrong in it: the refusal
#     is then the client's. When the example met no error and the answer is clean, the
#     emulator no longer does it, which is said too, and the run passes: the example's
#     allowance for it, and this look, can then go.
#   - session is followed by the container credentials of the default chain: the script asks
#     the emulator's STS for session credentials with the AWS CLI, serves them on
#     $AWS_EMULATOR_CREDENTIALS_PORT (default 9298) the way a container agent does, and runs
#     examples.list with no other credentials than that address.
#
# Needs the `aws-emulator` command (scripts/install-aws-emulator.sh installs it on Debian and
# Ubuntu; $AWS_EMULATOR_BIN names another one), curl, `aws` for the scheduler, lambda and
# session examples, python3 for the lambda and session examples, blood on PATH or in ~/.blood/bin, and the CRT
# built by scripts/build-crt.sh. The emulator runs for the duration of the script, on
# $AWS_EMULATOR_PORT (default 9297), with its telemetry off.
#
# Nothing of the caller's AWS configuration reaches the examples. The script sets AWS_REGION,
# AWS_ENDPOINT_URL, AWS_CA_BUNDLE, AWS_SHARED_CREDENTIALS_FILE and AWS_CONFIG_FILE to the
# emulator's, and unsets: AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN,
# AWS_SECURITY_TOKEN, AWS_CREDENTIAL_EXPIRATION, AWS_ACCOUNT_ID, AWS_PROFILE,
# AWS_DEFAULT_PROFILE, AWS_DEFAULT_REGION, AWS_WEB_IDENTITY_TOKEN_FILE, AWS_ROLE_ARN,
# AWS_ROLE_SESSION_NAME, AWS_EC2_METADATA_DISABLED, AWS_EC2_METADATA_SERVICE_ENDPOINT,
# AWS_LOGIN_CACHE_DIRECTORY, AWS_USE_FIPS_ENDPOINT, AWS_USE_DUALSTACK_ENDPOINT,
# AWS_IGNORE_CONFIGURED_ENDPOINT_URLS, AWS_ENDPOINT_DISCOVERY_ENABLED,
# AWS_ACCOUNT_ID_ENDPOINT_MODE, AWS_STS_REGIONAL_ENDPOINTS,
# AWS_S3_US_EAST_1_REGIONAL_ENDPOINT, AWS_S3_USE_ARN_REGION,
# AWS_S3_DISABLE_MULTIREGION_ACCESS_POINTS, AWS_S3_DISABLE_EXPRESS_SESSION_AUTH,
# AWS_SIGV4A_SIGNING_REGION_SET, AWS_REQUEST_CHECKSUM_CALCULATION,
# AWS_RESPONSE_CHECKSUM_VALIDATION, AWS_RETRY_MODE, AWS_MAX_ATTEMPTS, AWS_PROXY_NO_VERIFY_PEER,
# and every variable whose name starts with AWS_CONTAINER_, AWS_ENDPOINT_URL_ or
# AWS_BEARER_TOKEN_. No secret is put on a command line: curl reads the emulator's key from a
# file only the user can read, and a presigned URL is shown without its query.
set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
PATH="$HOME/.blood/bin:$PATH"
export PATH
LOGS=$(mktemp -d "${TMPDIR:-/tmp}/blood-aws-integration.XXXXXX")
EMULATOR_BIN=${AWS_EMULATOR_BIN:-aws-emulator}
EMULATOR_PORT=${AWS_EMULATOR_PORT:-9297}
CREDENTIALS_PORT=${AWS_EMULATOR_CREDENTIALS_PORT:-9298}
# The emulator publishes its certificate and the keys of the run under
# $HOME/.aws/emulator/<port>: a home of its own keeps them out of the real one.
PUBLISHED=$LOGS/home/.aws/emulator/$EMULATOR_PORT

# The IAM role the schedule of examples.scheduler names, which EventBridge Scheduler may assume.
ROLE=blood-aws-example
ROLE_TRUST='{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"scheduler.amazonaws.com"},"Action":"sts:AssumeRole"}]}'

# The emulator, once started; stopped when the script ends, however it ends: a signal that is
# not turned into an exit would end the shell without the first of these two.
emulator=
# The server of container credentials, while it runs: it goes away with the script too.
served=

# The run under load, while it runs: `blood run`, and the program it started.
loader=
loaded=

# stop_loading: stops the run under load, if the script ends before it does.
stop_loading() {
  if [ -n "$loader" ]; then
    kill "$loader" 2>/dev/null || true
    if [ -n "$loaded" ]; then kill "$loaded" 2>/dev/null || true; fi
    wait "$loader" 2>/dev/null || true
    loader=
  fi
}

# stop_serving: stops the server of container credentials.
stop_serving() {
  if [ -n "$served" ]; then
    kill "$served" 2>/dev/null || true
    wait "$served" 2>/dev/null || true
    served=
  fi
}

trap 'stop_serving; stop_loading; if [ -n "$emulator" ]; then kill "$emulator" 2>/dev/null || true; wait "$emulator" 2>/dev/null || true; fi; rm -rf "$LOGS"' EXIT
trap 'exit 1' HUP INT QUIT PIPE TERM

# taken PORT: true when something accepts connections on PORT.
taken() {
  code=0
  curl --silent --noproxy '*' --max-time 2 --output /dev/null "http://127.0.0.1:$1/" || code=$?
  # 7 is curl's "could not connect": nothing listens there.
  [ "$code" -ne 7 ]
}

# ready: true when the emulator has published its certificate and answers over TLS.
ready() {
  [ -s "$PUBLISHED/ca.pem" ] && [ -s "$PUBLISHED/emulator_credentials" ] &&
    curl --silent --fail --noproxy '*' --max-time 2 --cacert "$PUBLISHED/ca.pem" --output /dev/null \
      "https://127.0.0.1:$EMULATOR_PORT/__admin/health"
}

# start: starts the emulator and points the examples at it.
start() {
  HOME=$LOGS/home EMULATOR_TELEMETRY=off "$EMULATOR_BIN" --telemetry off --port "$EMULATOR_PORT" \
    >"$LOGS/aws-emulator.log" 2>&1 &
  emulator=$!

  # 600 looks, a tenth of a second apart, and as long as the emulator runs: a minute while
  # nothing listens on the port, which is refused at once.
  tries=0
  until ready; do
    tries=$((tries + 1))
    if [ "$tries" -gt 600 ] || ! kill -0 "$emulator" 2>/dev/null; then
      echo "AWS Emulator did not start:" >&2
      cat "$LOGS/aws-emulator.log" >&2
      exit 1
    fi
    sleep 0.1
  done
  echo "== AWS Emulator, $("$EMULATOR_BIN" --version | head -n 1), on port $EMULATOR_PORT"

  # Nothing of the caller's own configuration is used: the region, the endpoint, the
  # certificate to trust and the credentials are the emulator's. The switches that pick
  # another endpoint are off, and no proxy stands between the examples and this machine.
  export AWS_REGION=us-east-1
  export AWS_ENDPOINT_URL="https://127.0.0.1:$EMULATOR_PORT"
  export AWS_CA_BUNDLE="$PUBLISHED/ca.pem"
  export AWS_SHARED_CREDENTIALS_FILE="$PUBLISHED/emulator_credentials"
  export AWS_CONFIG_FILE="$PUBLISHED/config"
  # Everything else the runtime, the CRT's credential chain or the AWS CLI would read (the
  # head of this file lists it): a role to assume, a container's address, an endpoint for
  # one service or a profile of the caller's would send requests elsewhere than meant.
  unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_SECURITY_TOKEN AWS_CREDENTIAL_EXPIRATION
  unset AWS_ACCOUNT_ID AWS_PROFILE AWS_DEFAULT_PROFILE AWS_DEFAULT_REGION
  unset AWS_WEB_IDENTITY_TOKEN_FILE AWS_ROLE_ARN AWS_ROLE_SESSION_NAME
  unset AWS_EC2_METADATA_DISABLED AWS_EC2_METADATA_SERVICE_ENDPOINT AWS_LOGIN_CACHE_DIRECTORY
  unset AWS_USE_FIPS_ENDPOINT AWS_USE_DUALSTACK_ENDPOINT AWS_IGNORE_CONFIGURED_ENDPOINT_URLS
  unset AWS_ENDPOINT_DISCOVERY_ENABLED AWS_ACCOUNT_ID_ENDPOINT_MODE AWS_STS_REGIONAL_ENDPOINTS
  unset AWS_S3_US_EAST_1_REGIONAL_ENDPOINT AWS_S3_USE_ARN_REGION AWS_S3_DISABLE_MULTIREGION_ACCESS_POINTS
  unset AWS_S3_DISABLE_EXPRESS_SESSION_AUTH AWS_SIGV4A_SIGNING_REGION_SET
  unset AWS_REQUEST_CHECKSUM_CALCULATION AWS_RESPONSE_CHECKSUM_VALIDATION AWS_RETRY_MODE AWS_MAX_ATTEMPTS
  unset AWS_PROXY_NO_VERIFY_PEER
  for name in $(env | sed -n 's/^\(AWS_CONTAINER_[A-Za-z0-9_]*\)=.*/\1/p; s/^\(AWS_ENDPOINT_URL_[A-Za-z0-9_]*\)=.*/\1/p; s/^\(AWS_BEARER_TOKEN_[A-Za-z0-9_]*\)=.*/\1/p'); do
    unset "$name"
  done
  NO_PROXY="127.0.0.1,localhost${NO_PROXY:+,$NO_PROXY}"
  no_proxy=$NO_PROXY
  export NO_PROXY no_proxy
}

# make_role: makes the IAM role of examples.scheduler in the emulator.
make_role() {
  if ! AWS_PAGER='' aws iam create-role --role-name "$ROLE" \
    --assume-role-policy-document "$ROLE_TRUST" >"$LOGS/create-role.log" 2>&1; then
    echo "could not make the IAM role $ROLE:" >&2
    cat "$LOGS/create-role.log" >&2
    exit 1
  fi
}

# refuses_forgery: sets `status` to 1 unless the emulator refuses a forged signature.
refuses_forgery() {
  key=$(sed -n 's/^aws_access_key_id *= *//p' "$PUBLISHED/emulator_credentials")
  if AWS_ACCESS_KEY_ID=$key AWS_SECRET_ACCESS_KEY=not-the-secret-of-this-run \
    blood run examples.list.main >"$LOGS/forged.log" 2>&1; then
    echo "== AWS Emulator answered a request signed with another secret" >&2
    status=1
  elif ! grep -q SignatureDoesNotMatch "$LOGS/forged.log"; then
    echo "== a request signed with another secret failed, but not for its signature:" >&2
    cat "$LOGS/forged.log" >&2
    status=1
  else
    echo "== a request signed with another secret was refused: SignatureDoesNotMatch"
  fi
}

# run_generated SERVICE: generates the client of SERVICE into a copy of the workspace and runs
# scripts/emulator/SERVICE.blood there as examples.SERVICE. The clone itself is not written
# to, so a run that is killed leaves nothing in it; the copy goes with $LOGS.
run_generated() {
  copy=$LOGS/clone
  rm -rf "$copy"
  mkdir "$copy"
  for part in workspace.blood aws codegen conformance examples; do
    cp -R "$ROOT/$part" "$copy/"
  done
  # A client or an example of that name in the clone is somebody's own: here the script's are used.
  rm -rf "$copy/aws/$1" "$copy/examples/$1.blood"
  code=0
  if ! (cd "$copy" && blood run aws.codegen.main -- add "$1") >"$LOGS/add-$1.log" 2>&1; then
    echo "could not generate the client of $1:" >&2
    cat "$LOGS/add-$1.log" >&2
    code=1
  else
    sed -n '1p;$p' "$LOGS/add-$1.log"
    cp "$ROOT/scripts/emulator/$1.blood" "$copy/examples/$1.blood"
    # The example package depends on the client the way it depends on the checked-in ones.
    sed "s|^\\( *\\)Dep { name: \"aws.ec2\", \\(.*\\)\$|&\\
\\1Dep { name: \"aws.$1\", \\2|" "$ROOT/examples/package.blood" >"$copy/examples/package.blood"
    if ! grep -q "\"aws.$1\"" "$copy/examples/package.blood"; then
      echo "could not add aws.$1 to the dependencies of examples/package.blood" >&2
      code=1
    else
      (cd "$copy" && blood run "examples.$1.main") || code=$?
    fi
  fi
  rm -rf "$copy"
  return "$code"
}

# http_versions: says which HTTP version the emulator answers a client that offers HTTP/2.
# Nothing depends on the answer: the calls that need HTTP/2 are not run here.
http_versions() {
  offered=$(curl --silent --noproxy '*' --max-time 5 --http2 --cacert "$PUBLISHED/ca.pem" --output /dev/null \
    --write-out '%{http_version}' "https://127.0.0.1:$EMULATOR_PORT/__admin/health") || offered="no answer"
  echo "== offered HTTP/2 over TLS, AWS Emulator answers with HTTP/$offered"
}

# by_curl NAME EXPECTED [CURL OPTION...]: sends the presigned request of $LOGS/presigned/NAME.curl
# with curl and sets `status` to 1 unless the answer has the status EXPECTED.
by_curl() {
  name=$1
  expected=$2
  shift 2
  got=$(curl --silent --show-error --noproxy '*' --max-time 30 --cacert "$PUBLISHED/ca.pem" \
    --config "$LOGS/presigned/$name.curl" --output "$LOGS/presigned/$name.out" --write-out '%{http_code}' "$@" \
    2>"$LOGS/presigned/$name.err") || got="none ($(cat "$LOGS/presigned/$name.err"))"
  if [ "$got" = "$expected" ]; then
    echo "== curl with the presigned URL of $name.curl: HTTP $got"
  else
    echo "== curl with the presigned URL of $name.curl: HTTP $got, and $expected was expected:" >&2
    # The query of a presigned URL is the whole of its authority (the key's id, the session
    # token, the signature): none of it is shown.
    sed 's/?[^"[:space:]]*/?<the query is not shown>/' "$LOGS/presigned/$name.curl" >&2
    if [ -f "$LOGS/presigned/$name.out" ]; then cat "$LOGS/presigned/$name.out" >&2; echo >&2; fi
    status=1
  fi
}

# presigned_by_curl: sets `status` to 1 unless curl can put an object with a URL
# examples.s3checks presigned, read it back with another, and is refused with one whose time
# is over.
presigned_by_curl() {
  mkdir "$LOGS/presigned"
  printf 'put by curl with a presigned URL\n' >"$LOGS/presigned/sent"
  if ! blood run examples.s3checks.main -- urls "$LOGS/presigned"; then
    echo "== examples.s3checks could not presign its URLs" >&2
    status=1
  else
    by_curl put 200 --upload-file "$LOGS/presigned/sent"
    by_curl get 200
    if ! cmp -s "$LOGS/presigned/sent" "$LOGS/presigned/get.out"; then
      echo "== what curl read with the presigned URL is not what it put" >&2
      status=1
    fi
    # expired.curl was good for one second.
    sleep 3
    by_curl expired 403
    if ! grep -q AccessDenied "$LOGS/presigned/expired.out" 2>/dev/null; then
      echo "== a presigned URL past its time was refused, but not as AccessDenied:" >&2
      cat "$LOGS/presigned/expired.out" >&2 2>/dev/null || true
      status=1
    else
      echo "== a presigned URL past its time was refused: AccessDenied"
    fi
  fi
  blood run examples.s3checks.main -- clean || status=$?
}

# lambda_delete_by_curl: deletes a function of its own with curl and shows the answer as it
# came. Sets `status` to 1 when examples.lambda met the transport error ($LOGS/run-lambda.log
# says so) and the answer is one an HTTP/1.1 client has to take, since then the client of the
# examples refused it wrongly.
lambda_delete_by_curl() {
  # What the example prints when its DeleteFunction had to be sent again after an answer it
  # could not read.
  met=no
  if grep -q 'DeleteFunction was sent' "$LOGS/run-lambda.log" 2>/dev/null; then met=yes; fi
  dir=$LOGS/lambda
  probe=blood-aws-example-lambda-probe
  mkdir "$dir"
  python3 -c 'import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("index.py", "def handler(event, context):\n    return event\n")' "$dir/probe.zip"
  if ! AWS_PAGER='' aws iam create-role --role-name "$probe" \
    --assume-role-policy-document '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]}' \
    --query Role.Arn --output text >"$dir/role" 2>"$dir/setup.log" ||
    ! AWS_PAGER='' aws lambda create-function --function-name "$probe" --runtime python3.13 --handler index.handler \
      --role "$(cat "$dir/role")" --zip-file "fileb://$dir/probe.zip" >>"$dir/setup.log" 2>&1 ||
    ! AWS_PAGER='' aws lambda wait function-active-v2 --function-name "$probe" >>"$dir/setup.log" 2>&1; then
    echo "== could not make the function $probe to delete with curl:" >&2
    cat "$dir/setup.log" >&2
    status=1
    return 0
  fi
  # The key goes from the emulator's file into a file of curl options that only this user can
  # read, without passing through a command line, where `ps` would show it.
  (
    umask 077
    {
      printf 'user = "'
      sed -n 's/^aws_access_key_id *= *//p' "$PUBLISHED/emulator_credentials" | tr -d '\r\n' | sed 's/[\\"]/\\&/g'
      printf ':'
      sed -n 's/^aws_secret_access_key *= *//p' "$PUBLISHED/emulator_credentials" | tr -d '\r\n' | sed 's/[\\"]/\\&/g'
      printf '"\n'
    } >"$dir/sign.curl"
  )
  # The trace has every byte curl received, the ones after the head too, which curl itself
  # does not take for a body when the status is 204.
  got=$(curl --silent --show-error --noproxy '*' --max-time 30 --http1.1 --cacert "$PUBLISHED/ca.pem" \
    --request DELETE --aws-sigv4 "aws:amz:$AWS_REGION:lambda" --config "$dir/sign.curl" \
    --dump-header "$dir/head" --output "$dir/body" --trace-ascii "$dir/trace" \
    --write-out '%{http_code} %{size_download}' \
    "https://127.0.0.1:$EMULATOR_PORT/2015-03-31/functions/$probe" 2>"$dir/curl.err") || got="none 0 ($(cat "$dir/curl.err"))"
  rm -f "$dir/sign.curl"
  AWS_PAGER='' aws iam delete-role --role-name "$probe" >/dev/null 2>&1 || true
  echo "== DeleteFunction by curl --http1.1: HTTP ${got% *}, and a body of ${got#* } bytes after this head:"
  sed 's/\r$//; s/^/     /' "$dir/head" 2>/dev/null || true
  echo "== what curl received, and what it made of it:"
  # Not what it sent: the signature of the request is nobody's business.
  awk '/^(<=|==) /{show=1} /^=> /{show=0} show' "$dir/trace" 2>/dev/null | sed 's/^/     /' || true
  case $got in
    2*) ;;
    *)
      echo "== curl could not delete the function $probe, so nothing is learnt about the answer" >&2
      status=1
      return 0
      ;;
  esac
  announced=$(tr -d '\r' <"$dir/head" | sed -n 's/^[Cc]ontent-[Ll]ength: *//p' | head -n 1)
  chunked=$(tr -d '\r' <"$dir/head" | grep -ci '^transfer-encoding:' || true)
  if [ "${got% *}" = 204 ] && { [ "${announced:-0}" != 0 ] || [ "$chunked" -ne 0 ]; }; then
    echo "== AWS Emulator answers DeleteFunction with 204 and announces a body (Content-Length: ${announced:-none}, Transfer-Encoding lines: $chunked)."
    echo "   RFC 9110 section 8.6 forbids that, and the CRT's HTTP/1.1 decoder refuses it as AWS_ERROR_HTTP_PROTOCOL_ERROR:"
    if [ "$met" = yes ]; then
      echo "   the transport error of examples.lambda is the emulator's doing, not the client's."
    else
      echo "   examples.lambda met no transport error this time, though the answer is still the one that is refused."
    fi
  elif grep -q 'Excess found' "$dir/trace" 2>/dev/null; then
    echo "== AWS Emulator sends bytes after an answer that has no body: a transport error of examples.lambda (met this time: $met) is the emulator's doing."
  elif [ "$met" = yes ]; then
    echo "== nothing in this answer is against HTTP/1.1, and the client of examples.lambda refused the same answer as a protocol error: that is the client's to explain" >&2
    status=1
  else
    echo "== AWS Emulator no longer announces a body with the 204 of DeleteFunction, and examples.lambda met no transport error:"
    echo "   the allowance for it in examples/lambda.blood (\`gone\`) and this look by curl (scripts/integration.sh, lambda_delete_by_curl) can go."
  fi
}

# container_credentials: sets `status` to 1 unless an example runs on credentials the default
# chain fetched from a container credentials address, which here serves session credentials
# of the emulator's STS.
container_credentials() {
  dir=$LOGS/container
  mkdir "$dir" "$dir/served"
  if ! AWS_PAGER='' aws sts get-session-token --output json >"$dir/session.json" 2>"$dir/sts.log"; then
    echo "== could not get session credentials from the emulator's STS:" >&2
    cat "$dir/sts.log" >&2
    status=1
    return 0
  fi
  # What a container agent answers: the names differ from those of STS.
  python3 -c 'import json, sys
c = json.load(open(sys.argv[1]))["Credentials"]
json.dump({"AccessKeyId": c["AccessKeyId"], "SecretAccessKey": c["SecretAccessKey"], "Token": c["SessionToken"],
           "Expiration": c["Expiration"].replace("+00:00", "Z")}, open(sys.argv[2], "w"))' "$dir/session.json" "$dir/served/creds"
  session_key=$(sed -n 's/.*"AccessKeyId": *"\([^"]*\)".*/\1/p' "$dir/session.json")
  python3 -m http.server "$CREDENTIALS_PORT" --bind 127.0.0.1 --directory "$dir/served" >"$dir/server.log" 2>&1 &
  served=$!
  tries=0
  until curl --silent --fail --noproxy '*' --max-time 2 --output /dev/null "http://127.0.0.1:$CREDENTIALS_PORT/creds"; do
    tries=$((tries + 1))
    if [ "$tries" -gt 100 ] || ! kill -0 "$served" 2>/dev/null; then
      echo "== the server of container credentials did not start on port $CREDENTIALS_PORT:" >&2
      cat "$dir/server.log" >&2
      stop_serving
      status=1
      return 0
    fi
    sleep 0.1
  done
  # No key in the environment and none in a file: the address is all the chain has.
  : >"$dir/no_credentials"
  printf '[default]\nregion = us-east-1\n' >"$dir/config"
  code=0
  AWS_SHARED_CREDENTIALS_FILE="$dir/no_credentials" AWS_CONFIG_FILE="$dir/config" AWS_EC2_METADATA_DISABLED=true \
    AWS_CONTAINER_CREDENTIALS_FULL_URI="http://127.0.0.1:$CREDENTIALS_PORT/creds" \
    blood run examples.list.main >"$dir/run.log" 2>&1 || code=$?
  stop_serving
  # The first request for the address was the script's own, to see that it answers.
  fetched=$(grep -c '"GET /creds' "$dir/server.log" || true)
  if [ "$code" -ne 0 ]; then
    echo "== examples.list failed on the container credentials of the session key $session_key:" >&2
    cat "$dir/run.log" >&2
    status=1
  elif [ "$fetched" -lt 2 ]; then
    echo "== examples.list ran, but the chain never asked the container credentials address:" >&2
    cat "$dir/server.log" >&2
    status=1
  else
    echo "== examples.list ran on container credentials: the session key $session_key, fetched by the default chain"
  fi
}

# under_load: runs examples.load and reads its process from outside every ten seconds. Returns
# the exit status of the example, or 1 when the example passed and what was read from outside
# is out of the bounds the head of this file names.
under_load() {
  tasks=${BLOOD_AWS_LOAD_TASKS:-64}
  margin_kb=$((${BLOOD_AWS_LOAD_OUTSIDE_MARGIN_MIB:-128} * 1024))
  most_fds=$((4 * tasks + 2 * 16 + 64))
  # The first reading the last one is held against: at work again, after the example's rest.
  settle=$((${BLOOD_AWS_LOAD_SETTLE_SECONDS:-20} + 10))
  rm -f "$LOGS/load.pid"
  BLOOD_AWS_LOAD_TASKS=$tasks BLOOD_AWS_LOAD_SECONDS=${BLOOD_AWS_LOAD_SECONDS:-120} \
    BLOOD_AWS_LOAD_PID_FILE=$LOGS/load.pid blood run examples.load.main &
  loader=$!
  loaded=
  # The seconds since the example said which process it is; the readings, and what they came to.
  elapsed=0
  readings=0
  settled_kb=
  last_kb=
  first_fds=
  top_fds=0
  last_fds=
  while kill -0 "$loader" 2>/dev/null; do
    sleep 1
    if [ -z "$loaded" ]; then
      # Until the example is built and has started there is no process to read.
      if [ -s "$LOGS/load.pid" ]; then loaded=$(tr -cd '0-9' <"$LOGS/load.pid"); fi
      continue
    fi
    elapsed=$((elapsed + 1))
    if [ $((elapsed % 10)) -ne 0 ]; then continue; fi
    kb=$(ps -o rss= -p "$loaded" 2>/dev/null | tr -cd '0-9')
    if [ -z "$kb" ]; then continue; fi
    fds=
    if [ -d "/proc/$loaded/fd" ]; then fds=$(find "/proc/$loaded/fd" -mindepth 1 -maxdepth 1 2>/dev/null | wc -l | tr -cd '0-9'); fi
    echo "== from outside, $elapsed s after process $loaded started: $kb KiB resident, ${fds:-an unknown number of} descriptors"
    readings=$((readings + 1))
    last_kb=$kb
    if [ -z "$settled_kb" ] && [ "$elapsed" -ge "$settle" ]; then settled_kb=$kb; fi
    if [ -n "$fds" ]; then
      if [ -z "$first_fds" ]; then first_fds=$fds; fi
      if [ "$fds" -gt "$top_fds" ]; then top_fds=$fds; fi
      last_fds=$fds
    fi
  done
  code=0
  wait "$loader" || code=$?
  loader=
  loaded=
  if [ "$code" -ne 0 ]; then return "$code"; fi
  # The example passed by its own readings. Those of the script have to agree.
  if [ -z "$settled_kb" ]; then
    echo "== examples.load ended before the script could read its process $settle seconds into the run: nothing from outside holds its memory against anything" >&2
    return 1
  fi
  echo "== from outside, in $readings readings: $settled_kb KiB resident at the first reading after $settle seconds and $last_kb KiB at the last, $margin_kb KiB more are allowed; descriptors ${first_fds:-unknown} at first, ${top_fds} at most, ${last_fds:-unknown} at last, $most_fds are allowed"
  if [ "$last_kb" -gt $((settled_kb + margin_kb)) ]; then
    echo "== from outside, the memory of examples.load grew by $((last_kb - settled_kb)) KiB after its first $settle seconds, and $margin_kb KiB are allowed" >&2
    return 1
  fi
  if [ "$top_fds" -gt "$most_fds" ]; then
    echo "== from outside, examples.load held $top_fds descriptors, and its tasks and pools account for $most_fds at most" >&2
    return 1
  fi
}

[ "$#" -gt 0 ] || set -- handwritten sqs dynamodb list scheduler s3 iam sns ec2 bedrock eventbridgev2 \
  signatures waits s3checks lambda session kinesis
with_role=no
with_container=no
with_lambda=no
for example in "$@"; do
  if [ "$example" = scheduler ]; then with_role=yes; fi
  if [ "$example" = session ]; then with_container=yes; fi
  if [ "$example" = lambda ]; then with_lambda=yes; fi
done

# What is missing is said before anything starts.
if ! command -v "$EMULATOR_BIN" >/dev/null 2>&1; then
  echo "no \`$EMULATOR_BIN\` command: install AWS Emulator (scripts/install-aws-emulator.sh on Debian and Ubuntu), or name its command in AWS_EMULATOR_BIN" >&2
  exit 1
fi
if ! command -v curl >/dev/null 2>&1; then
  echo "no \`curl\` command: the script asks the emulator with it whether it is ready" >&2
  exit 1
fi
if [ "$with_role" = yes ] && ! command -v aws >/dev/null 2>&1; then
  echo "examples.scheduler needs an IAM role, which this script makes with the AWS CLI: install \`aws\`, or name the examples to run" >&2
  exit 1
fi
if [ "$with_lambda" = yes ] && { ! command -v aws >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; }; then
  echo "examples.lambda is followed by a function that curl deletes, which this script makes with the AWS CLI and python3: install \`aws\` and \`python3\`, or name the examples to run" >&2
  exit 1
fi
if [ "$with_container" = yes ] && { ! command -v aws >/dev/null 2>&1 || ! command -v python3 >/dev/null 2>&1; }; then
  echo "examples.session is followed by a run on container credentials, which this script gets with the AWS CLI and serves with python3: install \`aws\` and \`python3\`, or name the examples to run" >&2
  exit 1
fi
if ! command -v blood >/dev/null 2>&1; then
  echo "no \`blood\` command on PATH or in ~/.blood/bin: install the Blood toolchain" >&2
  exit 1
fi
if [ ! -f "$ROOT/aws/crt/vendor/lib/libaws-c-auth.a" ] && [ ! -f /usr/local/lib/blood-aws-crt/libaws-c-auth.a ]; then
  echo "the AWS Common Runtime is not built: run scripts/build-crt.sh" >&2
  exit 1
fi
if taken "$EMULATOR_PORT"; then
  echo "port $EMULATOR_PORT is in use: set AWS_EMULATOR_PORT to a port that is free" >&2
  exit 1
fi

mkdir "$LOGS/home"
start
if [ "$with_role" = yes ]; then make_role; fi
http_versions

cd "$ROOT"
status=0
for example in "$@"; do
  echo "== examples.$example"
  ran=0
  case $example in
    kinesis) run_generated kinesis || ran=$? ;;
    load) under_load || ran=$? ;;
    lambda)
      # Kept, for lambda_delete_by_curl, which has to know what the example met. Its errors
      # come with the rest, in the order they were written.
      blood run examples.lambda.main >"$LOGS/run-lambda.log" 2>&1 || ran=$?
      cat "$LOGS/run-lambda.log"
      ;;
    *) blood run "examples.$example.main" || ran=$? ;;
  esac
  # A failure is said where it happened: the log has many examples in it.
  if [ "$ran" -ne 0 ]; then
    echo "== examples.$example FAILED, with the exit status $ran" >&2
    status=1
  fi
  if [ "$example" = s3checks ]; then presigned_by_curl; fi
  if [ "$example" = lambda ]; then lambda_delete_by_curl; fi
  if [ "$example" = session ]; then container_credentials; fi
done
refuses_forgery

if [ "$status" -ne 0 ]; then
  echo "== the emulator's log:" >&2
  cat "$LOGS/aws-emulator.log" >&2
  echo "== FAILED" >&2
  exit 1
fi
echo "== ok: $# examples ran against AWS Emulator"
