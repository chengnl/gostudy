#!/usr/bin/env bash
#
# Cloud Agent install for the gostudy repository.
#
# This is a legacy GOPATH-style Go project (no go.mod). It is a collection of
# Go study snippets whose packages resolve via GOPATH import roots
# (gostudy, imagecat.3ng, vrv) and three external dependencies pinned to the
# versions the checked-in code was written against:
#
#   git.apache.org/thrift.git   Apache Thrift Go library, API 0.10.0
#   github.com/go-sql-driver/mysql   MySQL driver (used by vrv)
#   golang.org/x/net             html package (used by imagecat.3ng crawler)
#
# The script is idempotent: it can run repeatedly against a warm GOPATH.
set -euo pipefail

GOPATH="$(go env GOPATH)"
SRC="${GOPATH}/src"

# The code has no go.mod, so it must be built in GOPATH mode. Persist this in
# the go env file so every shell/build in the environment picks it up.
go env -w GO111MODULE=off

mkdir -p "${SRC}/git.apache.org" \
         "${SRC}/github.com/go-sql-driver" \
         "${SRC}/golang.org/x"

# Wire the repository's package roots into GOPATH. The repo is checked out at
# /workspace; these symlinks let `go build <importpath>` resolve the in-tree
# packages (edits in /workspace are picked up directly).
ln -sfn /workspace              "${SRC}/gostudy"
ln -sfn /workspace/imagecat.3ng "${SRC}/imagecat.3ng"
ln -sfn /workspace/vrv          "${SRC}/vrv"

clone_at() {
  # clone_at <dir> <ref> <url>
  local dir="$1" ref="$2" url="$3"
  if [ ! -d "${dir}/.git" ]; then
    git clone --depth 1 --branch "${ref}" "${url}" "${dir}"
  fi
}

# Apache Thrift Go runtime. The generated code in thrifttest/ and vrv/ targets
# the pre-context 0.10.0 Go API (Process() without context.Context), so pin
# 0.10.0. The legacy import path git.apache.org/thrift.git is served from the
# apache/thrift GitHub mirror.
clone_at "${SRC}/git.apache.org/thrift.git" "0.10.0" "https://github.com/apache/thrift.git"

# MySQL driver used by the vrv timestamp DAO.
clone_at "${SRC}/github.com/go-sql-driver/mysql" "v1.5.0" "https://github.com/go-sql-driver/mysql.git"

# golang.org/x/net for the html parser used by the imagecat crawler. Pin
# v0.27.0: newer x/net requires the Go 1.23 `iter` package, but this image
# ships Go 1.22.
clone_at "${SRC}/golang.org/x/net" "v0.27.0" "https://github.com/golang/net.git"

# Warm-build the external Thrift runtime so a missing/incompatible dependency
# fails install rather than the first developer build.
go build git.apache.org/thrift.git/lib/go/thrift

echo "gostudy environment ready (GOPATH=${GOPATH}, GO111MODULE=off)"
