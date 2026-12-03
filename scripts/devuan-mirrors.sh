#!/bin/sh
#
# Copyright (C) 2026  Henrique Almeida <me@h3nc4.com>
#
# This file is part of Dreamweaver.
#
# This program is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

# Keeps the active HTTPS mirrors that serve a Debian-origin .deb themselves and the whole
# stable index in time. Some answer those debs with a 302 to deb.debian.org, which apt
# follows silently, and some pass a HEAD but stall a real transfer.

set -e

cd "$(dirname "$0")/../"

SOURCE='https://pkgmaster.devuan.org/mirror_list.txt'
INDEX='https://pkgmaster.devuan.org/merged/dists/stable/main/binary-amd64/Packages.gz'
PROBE=''
OUT='mirrors/devuan.list'
TIME_LIMIT='30'

# Hosts that pass the probes below but stall a real install, one per line with its reason.
EXCLUDE='
devuan.envisagecloud.net.za	held an unattended install for 35 minutes on a silent connection
'

usage() {
	cat >&2 <<-EOF
		Usage: $0 [-p <pool path>] [-o <file>] [-t <seconds>]

		  -p  Debian-origin file each mirror must serve (default: hello in stable)
		  -o  where to write the list (default: ${OUT})
		  -t  time each mirror gets to serve the stable index (default: ${TIME_LIMIT})
	EOF
	exit 1
}

OPTIND=1
while getopts 'p:o:t:' opt; do
	case "${opt}" in
	p) PROBE="${OPTARG}" ;;
	o) OUT="${OPTARG}" ;;
	t) TIME_LIMIT="${OPTARG}" ;;
	*) usage ;;
	esac
done
shift $((OPTIND - 1))

for tool in curl gzip; do
	command -v "${tool}" >/dev/null 2>&1 || {
		echo "$0: ${tool} not found" >&2
		exit 1
	}
done

case "${TIME_LIMIT}" in
'' | *[!0-9]* | 0) usage ;;
*) ;;
esac

LIST="$(mktemp)"
FOUND="$(mktemp)"
FETCHED="$(mktemp)"
trap 'rm -f "${LIST}" "${FOUND}" "${FETCHED}"' EXIT

curl -fsS --max-time 60 -o "${LIST}" "${SOURCE}"

# Read from the index rather than pinned, since a pinned version 404s once Debian drops it.
if [ -z "${PROBE}" ]; then
	PROBE="$(curl -fsS --max-time 300 "${INDEX}" | gzip -dc |
		awk '/^Package: hello$/ { f = 1 } f && !d && /^Filename:/ { print $2; d = 1 }')"
	case "${PROBE}" in
	pool/DEBIAN/*) ;;
	*)
		echo "$0: no Debian-origin hello in ${INDEX}" >&2
		exit 1
		;;
	esac
fi
echo "probe:  ${PROBE}"

# One BaseURL per active HTTPS mirror. Records are blank-line separated, fields "Key:  value".
candidates="$(awk '
	function flush() {
		if (base != "" && active == "yes" && https) print base
		base = ""; active = ""; https = 0
	}
	/^[[:space:]]*$/ { flush(); next }
	{
		key = $1; sub(/:$/, "", key)
		val = $0; sub(/^[^:]*:[[:space:]]*/, "", val); sub(/[[:space:]]*$/, "", val)
		if (key == "BaseURL") { base = val; sub(/\/+$/, "", base) }
		else if (key == "Active") active = val
		else if (key == "Protocols" && toupper(val) ~ /(^|[^A-Z])HTTPS([^A-Z]|$)/) https = 1
	}
	END { flush() }
' "${LIST}")"

[ -n "${candidates}" ] || {
	echo "$0: no active HTTPS mirror in ${SOURCE}" >&2
	exit 1
}

# HEAD without following redirects, so a mirror that hands the file to another host fails.
status() {
	curl -sS -o /dev/null -I --max-time 20 -w '%{http_code}' "$1" 2>/dev/null || echo 000
}

# The whole index under the limit, which is about 13 MB and so a floor near 450 kB/s at 30 s.
# A timeout or a truncated body reads as 000.
index() {
	if curl -sS -o "${FETCHED}" --max-time "${TIME_LIMIT}" "$1" 2>/dev/null &&
		gzip -t "${FETCHED}" 2>/dev/null; then
		echo 200
	else
		echo 000
	fi
}

for base in ${candidates}; do
	url="https://${base}/merged"
	reason="$(printf '%s\n' "${EXCLUDE}" | awk -F '\t' -v h="${base%%/*}" '$1 == h { print $2 }')"
	if [ -n "${reason}" ]; then
		echo "exclude ${url} (${reason})"
		continue
	fi
	release="$(status "${url}/dists/stable/InRelease")"
	deb="$(status "${url}/${PROBE}")"
	packages=-
	if [ "${release}" = 200 ] && [ "${deb}" = 200 ]; then
		packages="$(index "${url}/dists/stable/main/binary-amd64/Packages.gz")"
	fi
	if [ "${packages}" = 200 ]; then
		echo "ok      ${url}"
		printf '%s\n' "${url}" >>"${FOUND}"
	else
		echo "reject  ${url} (InRelease ${release}, ${PROBE##*/} ${deb}, Packages.gz ${packages})"
	fi
done

[ -s "${FOUND}" ] || {
	echo "$0: no mirror passed, ${OUT} left as it was" >&2
	exit 1
}

mkdir -p "$(dirname "${OUT}")"
sort -u "${FOUND}" >"${OUT}"
echo "wrote $(wc -l <"${OUT}") mirrors to ${OUT}"
