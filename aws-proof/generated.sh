#!/bin/sh
# shellcheck shell=sh disable=SC2154  # ROOT, OUT, BIN and `say` are those of aws-proof/lib.sh
# The programs of the proof that call clients which are not checked in: the parts `streams`
# and `services` read this file with `.`, after aws-proof/lib.sh.
#
# Such a program cannot be a file of aws-proof/programs: that package is a member of the
# workspace, and a file of it that names `aws.kinesis` would not type-check there. So its
# source is under aws-proof/generated/ and aws-proof/services/, which are no members, and it
# is built in a workspace of its own, away from the checkout:
#
#   - the runtime and the clients, as `scripts/generate.sh --all --no-check` writes them
#     from the models of AWS at the pinned commit (the directory `aws` of that workspace);
#   - `aws.crt`, copied from the checkout, with the CRT where scripts/build-crt.sh put it;
#   - a package `proof` made of aws-proof/programs/proof.blood, which the programs of the
#     proof share, of aws-proof/generated/answer.blood (the classes of an answer, and the
#     transports that send nothing), and of the sources of the program.
#
# The models are those of PROOF_MODELS, the `models` directory of a checkout of them, or
# else what scripts/fetch-models.sh fetches into $OUT/models: only the services that are
# asked for, or all of them for the part `services`.

GENERATED=$OUT/generated

# models_of SERVICE...: prints the `models` directory to generate from, fetched first when
# PROOF_MODELS does not name one. Without a service it has every model.
models_of() {
  if [ -n "${PROOF_MODELS:-}" ]; then
    [ -d "$PROOF_MODELS" ] || die "PROOF_MODELS is \`$PROOF_MODELS\`, which is no directory"
    for models_service in "$@"; do
      [ -d "$PROOF_MODELS/$models_service" ] || die "PROOF_MODELS has no model of $models_service"
    done
    printf '%s\n' "$PROOF_MODELS"
    return 0
  fi
  sh "$ROOT/scripts/fetch-models.sh" "$OUT/models" "$@" >&2
  printf '%s\n' "$OUT/models/models"
}

# only_models MODELS DIR SERVICE...: makes DIR a directory of models that holds those
# services alone, which is what `scripts/generate.sh --all` then generates.
only_models() {
  only_from=$1
  only_dir=$2
  shift 2
  rm -rf "$only_dir"
  mkdir -p "$only_dir"
  for only_service in "$@"; do
    ln -s "$only_from/$only_service" "$only_dir/$only_service"
  done
}

# proof_package DIR SOURCE... -- PACKAGE...: writes the package `proof` of a generated
# workspace into DIR: proof.blood and answer.blood of the checkout, the sources, and a
# package.blood that depends on the runtime, on aws.crt and on the clients aws.PACKAGE.
proof_package() {
  package_dir=$1
  shift
  rm -rf "$package_dir"
  mkdir -p "$package_dir"
  cp "$ROOT/aws-proof/programs/proof.blood" "$ROOT/aws-proof/generated/answer.blood" "$package_dir/"
  while [ "$1" != -- ]; do
    cp "$1" "$package_dir/"
    shift
  done
  shift
  {
    echo 'Package {'
    echo '    name: "proof"'
    echo '    version: "2.2.0"'
    echo '    deps: ['
    echo '        Dep { name: "aws", caps: [.Clock, .Env, .Random] }'
    echo '        Dep { name: "aws.crt", allow_ffi: true, caps: [.Clock, .Env, .Random] }'
    for package_client in "$@"; do
      echo "        Dep { name: \"aws.$package_client\", caps: [.Clock, .Env, .Random] }"
    done
    echo '    ]'
    echo '}'
  } >"$package_dir/package.blood"
}

# workspace_of DIR PACKAGE...: makes DIR, which `scripts/generate.sh --all` wrote, a
# workspace of the runtime, aws.crt, those clients and the package `proof` in DIR/proof.
workspace_of() {
  workspace_dir=$1
  shift
  workspace_blood=$(sed -n 's/.*toolchain: *"\([0-9][0-9.]*\)".*/\1/p' "$ROOT/workspace.blood")
  [ -n "$workspace_blood" ] || die "workspace.blood pins no toolchain"
  # aws.crt with its vendor/, when the CRT was built into the checkout: the package looks
  # there first, and in /usr/local/lib/blood-aws-crt otherwise.
  rm -rf "$workspace_dir/aws/crt"
  cp -R "$ROOT/aws/crt" "$workspace_dir/aws/crt"
  rm -f "$workspace_dir"/aws/crt/*_tests.blood
  workspace_members='"aws", "aws/crt", "proof"'
  for workspace_client in "$@"; do
    [ -f "$workspace_dir/aws/$workspace_client/service.blood" ] || die "no generated client aws.$workspace_client in $workspace_dir"
    workspace_members="$workspace_members, \"aws/$workspace_client\""
  done
  printf 'Workspace { members: [%s], toolchain: "%s" }\n' "$workspace_members" "$workspace_blood" >"$workspace_dir/workspace.blood"
}

# build_streams: builds proof.streams.main into $BIN/proof-streams, once. Its clients:
# the three that are checked in, and four that are generated here.
STREAMS_MODELS='bedrock-runtime s3 sts kinesis transcribe-streaming cloudwatch-logs polly'
build_streams() {
  if [ -x "$BIN/proof-streams" ]; then
    return 0
  fi
  say "generate the clients of proof.streams.main"
  # $STREAMS_MODELS is a list of names, split on purpose.
  # shellcheck disable=SC2086
  streams_models=$(models_of $STREAMS_MODELS)
  # shellcheck disable=SC2086
  only_models "$streams_models" "$GENERATED/streams-models" $STREAMS_MODELS
  sh "$ROOT/scripts/generate.sh" --all --no-check "$GENERATED/streams-models" "$GENERATED/streams"
  proof_package "$GENERATED/streams/proof" "$ROOT/aws-proof/generated/streams.blood" -- \
    bedrockruntime s3 sts kinesis transcribestreaming cloudwatchlogs polly
  workspace_of "$GENERATED/streams" bedrockruntime s3 sts kinesis transcribestreaming cloudwatchlogs polly
  say "build proof.streams.main"
  (cd "$GENERATED/streams" && blood build proof.streams.main --release -o "$BIN/proof-streams")
}

# build_regions: builds proof.regions.main into $BIN/proof-regions, once.
REGIONS_MODELS='sts s3 dynamodb iam route-53 cloudfront organizations'
build_regions() {
  if [ -x "$BIN/proof-regions" ]; then
    return 0
  fi
  say "generate the clients of proof.regions.main"
  # shellcheck disable=SC2086
  regions_models=$(models_of $REGIONS_MODELS)
  # shellcheck disable=SC2086
  only_models "$regions_models" "$GENERATED/regions-models" $REGIONS_MODELS
  sh "$ROOT/scripts/generate.sh" --all --no-check "$GENERATED/regions-models" "$GENERATED/regions"
  proof_package "$GENERATED/regions/proof" "$ROOT/aws-proof/generated/regions.blood" -- \
    sts s3 dynamodb iam route53 cloudfront organizations
  workspace_of "$GENERATED/regions" sts s3 dynamodb iam route53 cloudfront organizations
  # The classes of an answer, which the part `services` judges by, have their tests here: the file
  # is no member of the workspace of the checkout, whose tests do not reach it.
  say "test proof.answer"
  cp "$ROOT/aws-proof/generated/answer_tests.blood" "$GENERATED/regions/proof/"
  (cd "$GENERATED/regions" && blood test proof/answer_tests.blood)
  say "build proof.regions.main"
  (cd "$GENERATED/regions" && blood build proof.regions.main --release -o "$BIN/proof-regions")
}

# build_services: builds the programs of the part `services`, $BIN/proof-services-1 to -$SERVICES_SHARDS, once.
# Each holds every SERVICES_SHARDSth call of aws-proof/services/table.tsv and is built against
# the clients of its calls alone: one program with the clients of every service is more
# than Blood builds in the memory of a runner. The clients are generated once, all of
# them, and the table is held against what the models and the generator give today.
SERVICES_SHARDS=4
SERVICES_TABLE=$ROOT/aws-proof/services/table.tsv
build_services() {
  services_built=yes
  services_k=1
  while [ "$services_k" -le "$SERVICES_SHARDS" ]; do
    [ -x "$BIN/proof-services-$services_k" ] || services_built=no
    services_k=$((services_k + 1))
  done
  if [ "$services_built" = yes ]; then
    return 0
  fi
  say "generate every client"
  services_models=$(models_of)
  sh "$ROOT/scripts/generate.sh" --all --no-check "$services_models" "$GENERATED/services" >"$OUT/logs/services-generate.log"
  tail -n 2 "$OUT/logs/services-generate.log"
  # The table against what these models and this generator give: a table that is behind
  # them stops the part here, before a call is made.
  python3 "$ROOT/aws-proof/services/pick.py" --check "$services_models" "$GENERATED/services"
  services_k=1
  while [ "$services_k" -le "$SERVICES_SHARDS" ]; do
    services_packages=$(python3 "$ROOT/aws-proof/services/calls.py" --packages "$SERVICES_TABLE" "$services_k" "$SERVICES_SHARDS")
    mkdir -p "$GENERATED/services-calls"
    python3 "$ROOT/aws-proof/services/calls.py" "$SERVICES_TABLE" "$services_k" "$SERVICES_SHARDS" >"$GENERATED/services-calls/calls.blood"
    # $services_packages is a list of names, split on purpose.
    # shellcheck disable=SC2086
    proof_package "$GENERATED/services/proof" "$ROOT/aws-proof/services/services.blood" "$GENERATED/services-calls/calls.blood" -- $services_packages
    # shellcheck disable=SC2086
    workspace_of "$GENERATED/services" $services_packages
    say "build proof.services.main, shard $services_k of $SERVICES_SHARDS: $(printf '%s\n' "$services_packages" | wc -l | tr -d ' ') clients"
    (cd "$GENERATED/services" && blood build proof.services.main --release -o "$BIN/proof-services-$services_k")
    services_k=$((services_k + 1))
  done
}
