#!/usr/bin/env bash
# 安装官方 osv-scanner 到目标目录并校验 SHA256（Base 04 SCA）。
# 用法：bash install-osv-scanner.sh [install_dir]
# 默认：${RUNNER_TEMP:-/tmp}/osv-bin
set -euo pipefail

VER="${OSV_SCANNER_VERSION:-v2.0.1}"
ASSET="osv-scanner_linux_amd64"
# Official SHA256 for v2.0.1 linux amd64 (osv-scanner_SHA256SUMS)
EXPECT_SHA="${OSV_SCANNER_SHA256:-1b6866956362cd98449972b9ec6268674f2a83db1515ce08fea1fef8e4e4555b}"

sha256_file() {
  local f="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$f" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$f" | awk '{print $1}'
  else
    echo "ERROR: need sha256sum or shasum" >&2
    exit 1
  fi
}

DEST="${1:-${RUNNER_TEMP:-/tmp}/osv-bin}"
mkdir -p "$DEST"
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT

BASE_URL="https://github.com/google/osv-scanner/releases/download/${VER}"
curl -sSfL "${BASE_URL}/${ASSET}" -o "${TMP}/${ASSET}"
curl -sSfL "${BASE_URL}/osv-scanner_SHA256SUMS" -o "${TMP}/SHA256SUMS"

SUM_LINE="$(grep -E "[[:space:]]${ASSET}\$" "${TMP}/SHA256SUMS" || true)"
if [[ -n "$SUM_LINE" ]]; then
  GOT="$(echo "$SUM_LINE" | awk '{print $1}')"
else
  GOT="$(sha256_file "${TMP}/${ASSET}")"
  echo "WARN: asset not listed in SHA256SUMS; comparing to pinned EXPECT_SHA" >&2
fi
ACTUAL="$(sha256_file "${TMP}/${ASSET}")"
if [[ "$ACTUAL" != "$GOT" ]]; then
  echo "ERROR: downloaded ${ASSET} SHA256 mismatch vs sums file" >&2
  exit 1
fi
if [[ "$ACTUAL" != "$EXPECT_SHA" ]]; then
  echo "ERROR: ${ASSET} SHA256 ${ACTUAL} != pinned ${EXPECT_SHA} (bump OSV_SCANNER_* when upgrading)" >&2
  exit 1
fi

install -m 0755 "${TMP}/${ASSET}" "${DEST}/osv-scanner"
echo "OK: installed ${DEST}/osv-scanner (${VER}, sha256=${ACTUAL:0:12}…)"
echo "${DEST}"
