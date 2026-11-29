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

# Reads preseed/list-packages output from a serial log into <prefix>.raw and <prefix>.txt. The
# count comes three times because console noise can split a line. A readable wrong count fails.

set -e

die() {
	echo "$0: $*" >&2
	exit 1
}

[ "$#" -eq 2 ] || die "usage: $0 <serial log> <output prefix>"
LOG="$1"
OUT="$2"

BEGIN='DREAMWEAVER-PACKAGES-BEGIN'
END='DREAMWEAVER-PACKAGES-END'

[ -r "${LOG}" ] || die "${LOG} is missing"
grep -q "${END}" "${LOG}" ||
	die "the installer printed no package list. See ${LOG}"

tr -d '\r' <"${LOG}" | sed -n "/${BEGIN}/,\$p" >"${OUT}.raw"
sed -n "/${END}/q;p" "${OUT}.raw" |
	grep -E '^ii +[^ ]+ [^ ]+ [^ ]+ [^ ]+( [^ ]*)?$' >"${OUT}.txt" || :

got="$(wc -l <"${OUT}.txt")"
[ "${got}" -gt 0 ] || die "read no packages. See ${OUT}.raw"

wants="$(grep -o "${END} \[[0-9][0-9]*\]" "${OUT}.raw" | tr -dc '0-9\n' | sort -u)"
if [ -z "${wants}" ]; then
	echo "$0: warning: no readable package count, accepting ${got}. See ${OUT}.raw" >&2
elif ! printf '%s\n' "${wants}" | grep -qx "${got}"; then
	die "read ${got} packages, the installer listed $(printf '%s' "${wants}" | tr '\n' ' '). See ${OUT}.raw"
fi

echo "${got}"
