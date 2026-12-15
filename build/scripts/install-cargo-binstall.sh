#!/usr/bin/env bash

# Managed by componentized/build and synced into each repository by `make update-build`. Change it
# in https://github.com/componentized/build, `make check-build` fails when a copy is changed.

# Install the binary of a cargo-binstall release, which can't install itself the way it installs the
# other tools, see build/tools.mk.
#
#   build/scripts/install-cargo-binstall.sh <version> <root> <host>
#
# Downloads the release's archive for the host, a rust host tuple, e.g. aarch64-unknown-linux-gnu,
# and has the binary install itself in the root, `cargo-binstall --self-install`, with its record of
# the installed version alongside those of the tools it installs. Fails for a host the release has no
# archive for, the Makefile builds it with cargo install instead.

set -euo pipefail

version=$1
root=$2
host=$3

case "${host}" in
  *-apple-darwin | *-pc-windows-msvc) format=zip ;;
  *) format=tgz ;;
esac
archive="cargo-binstall-${host}.${format}"

# in the root, the binary moves itself into it, which fails across file systems, e.g. from /tmp
mkdir -p "${root}"
download=$(mktemp -d "${root}/.cargo-binstall.XXXXXX")
trap 'rm -rf "${download}"' EXIT

# a zip is extracted with unzip, else with a bsdtar, which reads zips too: tar on macOS, and on
# windows, whose git bash has neither unzip nor a tar that reads zips, the tar windows ships
unzip_archive() {
  local windows_tar=""
  if [[ -n "${SYSTEMROOT:-}" ]] && command -v cygpath > /dev/null; then
    windows_tar="$(cygpath -u "${SYSTEMROOT}")/System32/tar.exe"
  fi
  if command -v unzip > /dev/null; then
    unzip -q "$1" -d "$2"
  elif [[ "$(tar --version 2> /dev/null)" == *bsdtar* ]]; then
    tar -xf "$1" -C "$2"
  elif [[ -n "${windows_tar}" && -f "${windows_tar}" ]]; then
    "${windows_tar}" -xf "$1" -C "$2"
  else
    echo "no unzip, nor a bsdtar, to extract ${archive}" >&2
    return 1
  fi
}

curl -fsSL --proto '=https' --tlsv1.2 --retry 3 -o "${download}/${archive}" \
  "https://github.com/cargo-bins/cargo-binstall/releases/download/v${version}/${archive}"
case "${format}" in
  zip) unzip_archive "${download}/${archive}" "${download}" ;;
  tgz) tar xzf "${download}/${archive}" -C "${download}" ;;
esac

CARGO_INSTALL_ROOT=${root} "${download}/cargo-binstall" --self-install
