#!/usr/bin/env bash
#
# mayhem/build.sh — build the ts-new-parser (TypeScript scanner/parser, no LLVM/MLIR dependency)
#  1. sanitized fuzz harness  /mayhem/fuzz_parser (+ -standalone reproducer)
#  2. the project's own parser CLI with NORMAL flags -> /mayhem/build/tests/ts-new-parser (for test.sh)
# Air-gapped: only the checkout and the base image's clang are used. Idempotent: objects are rebuilt in place.
set -euo pipefail

[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

: "${SRC:=/mayhem}"
cd "$SRC"
P="$SRC/tslang/ts-new-parser"
LIBSRC="parser.cpp node_factory.cpp parenthesizer_rules.cpp scanner.cpp diagnostics.cpp"
# the flags upstream's CMake gives these sources (cmake/config_macros.cmake): exceptions + RTTI, warnings off
CXXF="-std=c++17 -Wno-everything -fexceptions -frtti -O1"
# UBSan's vptr check is relaxed (the rest of UBSan and ASan stay on, halting): the parser's node classes are
# built by makeNode/static_pointer_cast, which downcasts a base ts::data::Node to the concrete node type
# (e.g. PunctuationToken<QuestionToken>) throughout the AST code, so vptr fires on every seed.
# Empty SANITIZER_FLAGS keeps this a no-op.
[ -z "$SANITIZER_FLAGS" ] || SANITIZER_FLAGS="$SANITIZER_FLAGS -fno-sanitize=vptr"
# SanCov on the parser objects themselves: $LIB_FUZZING_ENGINE only instruments the harness TU, so without this
# the fuzzed code reports 0 edges in Mayhem. Applied unconditionally (also when SANITIZER_FLAGS is empty).
COV_INSTR="-fsanitize=fuzzer-no-link"

run_jobs() { # run_jobs <cmd...> : one background job per line on stdin, at most MAYHEM_JOBS at a time
  while read -r line; do
    while [ "$(jobs -rp | wc -l)" -ge "$MAYHEM_JOBS" ]; do wait -n; done
    eval "$line" &
  done
  wait
}

# ---- 1) sanitized fuzz build ----
F="$SRC/build/fuzz"; mkdir -p "$F"
for f in $LIBSRC; do echo "$CXX $SANITIZER_FLAGS $COV_INSTR $DEBUG_FLAGS $CXXF -I$P -c $P/$f -o $F/${f%.cpp}.o"; done > "$F/jobs.txt"
echo "$CXX $SANITIZER_FLAGS $COV_INSTR $DEBUG_FLAGS $CXXF -I$P -c $SRC/mayhem/fuzz_parser.cpp -o $F/harness.o" >> "$F/jobs.txt"
echo "$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c $SRC/mayhem/lsan_off.cc -o $F/lsan_off.o" >> "$F/jobs.txt"
run_jobs < "$F/jobs.txt"
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$F/standalone_main.o"
OBJS="$F/parser.o $F/node_factory.o $F/parenthesizer_rules.o $F/scanner.o $F/diagnostics.o $F/harness.o $F/lsan_off.o"
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE $OBJS -o "$SRC/fuzz_parser"
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS $OBJS "$F/standalone_main.o" -o "$SRC/fuzz_parser-standalone"

# ---- 2) the project's parser CLI, normal flags, for test.sh ----
T="$SRC/build/tests"; mkdir -p "$T"
for f in $LIBSRC parser_run.cpp; do echo "$CXX $CXXF $COVERAGE_FLAGS -I$P -c $P/$f -o $T/${f%.cpp}.o"; done > "$T/jobs.txt"
run_jobs < "$T/jobs.txt"
$CXX $COVERAGE_FLAGS $T/parser.o $T/node_factory.o $T/parenthesizer_rules.o $T/scanner.o $T/diagnostics.o $T/parser_run.o -o "$T/ts-new-parser"
