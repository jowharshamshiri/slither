#!/bin/bash
# Copyright 2026 The slither contributors
# SPDX-License-Identifier: Apache-2.0

# Shows that slither's tests find defects: breaks one thing in each of many copies of the can, and checks that the test named for it
# fails. The copies are packages of one build, which runs JOBS actions at a time (default 4).
#
#   tools/mutants.sh WORK [NAME...]
#
# WORK, which must not exist, gets the copies and the logs. NAMEs run only those mutants. The tests run with proofs off, since the
# contracts say nothing of results and the proofs would accept these defects.

set -euo pipefail
# Bytes and not characters: bash finds text in a large file many times faster so.
export LC_ALL=C
root=$(dirname "$(dirname "$(realpath "$0")")")
[ $# -ge 1 ] || { echo "usage: $0 WORK [NAME...]" >&2; exit 2; }
[ ! -e "$1" ] || { echo "error: $1 exists" >&2; exit 1; }
mkdir -p "$1"
work=$(realpath "$1")
shift
only=" $* "
names=()
tests=()

# copy NAME: a package with the can's code, whose proofs are off.
copy() {
  mkdir "$work/$1"
  cp -r "$root/src" "$root/specs" "$root/proofs" "$work/$1/"
  sed -E 's/^(rattle_library|rattle_test)\($/&\n    proved = False,/' "$root/BUILD.bazel" > "$work/$1/BUILD.bazel"
}

# mutant NAME TEST FILE OLD NEW: OLD must be in FILE exactly once.
mutant() {
  local name=$1 test=$2 file=$3 old=$4 new=$5 source none
  source=$(cat "$root/src/$file"; echo .)
  source=${source%.}
  none=${source//"$old"/}
  [ "$none" != "$source" ] || { echo "error: $name: $file has no such text" >&2; exit 1; }
  [ ${#none} = $((${#source} - ${#old})) ] || { echo "error: $name: $file has that text more than once" >&2; exit 1; }
  grep -F "fn $test()" "$root/src/tests.rt" > /dev/null || { echo "error: $name: there is no test $test" >&2; exit 1; }
  [ "$only" = "  " ] || [[ $only == *" $name "* ]] || return 0
  names+=("$name")
  tests+=("$test")
  copy "$name"
  printf '%s' "${source/"$old"/"$new"}" > "$work/$name/src/$file"
}

sed -E '/^local_path_override\($/,/^\)$/d' "$root/MODULE.bazel" > "$work/MODULE.bazel"
copy unbroken

# Reading.
mutant tabs hosts_that_are_not_where_they_seem parser.rt "if b != b'\\t' && b != b'\\n' && b != b'\\r' {" "if b != b'\\t' && b != b'\\n' {"
mutant trim-start hosts_that_are_not_where_they_seem parser.rt "while start < input.len() && input[start] <= b' ' {" "while start < input.len() && input[start] == b' ' {"
mutant trim-end hosts_that_are_not_where_they_seem parser.rt "while end > start && input[end - 1] <= b' ' {" "while end > start && input[end - 1] == b' ' {"
mutant backslash hosts_that_are_not_where_they_seem parser.rt "b == b'/' || (special && b == b'\\\\')" "b == b'/'"
mutant backslash-anywhere references_are_joined parser.rt "b == b'/' || (special && b == b'\\\\')" "b == b'/' || b == b'\\\\'"
mutant last-at parts_are_taken_apart parser.rt "        if text[i] == b'@' {" "        if text[i] == b'@' && at_sign == end {"
mutant first-colon parts_are_taken_apart parser.rt "            if b == b':' && !in_password {" "            if b == b':' {"
mutant credentials-host errors_say_what_is_wrong parser.rt "        if start == end {
            return Err(UrlError::CredentialsWithoutHost);
        }" ""
mutant missing-host errors_say_what_is_wrong parser.rt "if colon == start && (colon < end || special) {" "if colon == start && special {"
mutant port-colon-inside ipv6_addresses_are_changed_with_ports parser.rt "} else if b == b':' && !inside {" "} else if b == b':' {"
mutant port-limit ports_are_numbers parser.rt "            if value > 65535 {" "            if value > 65536 {"
mutant port-cap ports_are_numbers parser.rt "        if value > 65536 {
            value = 65536;" "        if value > 65536 {
            value = 1;"
mutant default-port ports_are_numbers url.rt "if default_port(&self.scheme) == Some(port) { None } else { Some(port) }" "Some(port)"
mutant scheme-case parts_are_taken_apart parser.rt "        scheme.push(lower(b));" "        scheme.push(b);"
mutant scheme-first errors_say_what_is_wrong parser.rt "if text.len() == 0 || !is_alpha(text[0]) {" "if text.len() == 0 {"
mutant many-slashes hosts_that_are_not_where_they_seem parser.rt "authority(text, skip_slashes(text, at), &mut url)?;" "authority(text, if at + 2 <= text.len() { at + 2 } else { at }, &mut url)?;"
mutant same-scheme hosts_that_are_not_where_they_seem parser.rt "if b.scheme == url.scheme && !(" "if b.is_special() && !("
mutant special-query parts_are_taken_apart parser.rt "fn query(text: &[u8], at: usize, url: &mut Url) {
    let set = if url.is_special() { Set::SpecialQuery } else { Set::Query };" "fn query(text: &[u8], at: usize, url: &mut Url) {
    let set = Set::Query;"
mutant query-hash parts_are_taken_apart parser.rt "        if text[p] == b'#' {
            url.query" "        if false {
            url.query"
mutant opaque-space opaque_paths_and_paths_without_a_host parser.rt "text[p + 1] == b'?' || text[p + 1] == b'#') {
            out" "text[p + 1] == b'#') {
            out"
mutant opaque-space-hash an_opaque_path_keeps_its_last_space parser.rt "text[p + 1] == b'?' || text[p + 1] == b'#') {
            out" "text[p + 1] == b'?') {
            out"
mutant opaque-join errors_say_what_is_wrong parser.rt "            if text.len() == 0 || text[0] != b'#' {" "            if text.len() != 0 && text[0] != b'#' {"

# Paths.
mutant dot-encoded spellings_that_stay_apart parser.rt "segment.len() == 3 && segment[0] == b'%' && segment[1] == b'2' && lower(segment[2]) == b'e'" "false"
mutant dots-encoded spellings_that_stay_apart parser.rt "        return Some(at + 3);" "        return None;"
mutant dots-case spellings_that_stay_apart parser.rt "segment[at + 1] == b'2' && lower(segment[at + 2]) == b'e'" "segment[at + 1] == b'2' && segment[at + 2] == b'e'"
mutant dots-end references_are_joined parser.rt "                shorten(&mut out, is_file);
                if !slash {" "                shorten(&mut out, is_file);
                if false {"
mutant dot-end spellings_that_stay_apart parser.rt "            } else if is_single_dot(&buffer) {
                if !slash {" "            } else if is_single_dot(&buffer) {
                if false {"
mutant drive-kept file_urls_have_drives_and_no_localhost parser.rt "if is_file && path.len() == 3 && begins_with_drive(path) {" "if false {"
mutant drive-kept-everywhere file_urls_have_drives_and_no_localhost parser.rt "if is_file && path.len() == 3 && begins_with_drive(path) {" "if path.len() == 3 && begins_with_drive(path) {"
mutant drive-kept-deep file_urls_have_drives_and_no_localhost parser.rt "if is_file && path.len() == 3 && begins_with_drive(path) {" "if is_file && begins_with_drive(path) {"
mutant drive-bar file_urls_have_drives_and_no_localhost parser.rt "                    buffer[1] = b':';" ""
mutant drive-bar-first file_urls_have_drives_and_no_localhost parser.rt "if is_file && out.len() == 0 && is_drive_letter(&buffer) {" "if is_file && is_drive_letter(&buffer) {"
mutant drive-of-base file_urls_have_drives_and_no_localhost parser.rt "if !starts_with_drive_letter(text, next) && begins_with_drive(theirs) {" "if false {"
mutant drive-of-base-long file_urls_have_drives_and_no_localhost parser.rt "(path.len() == 3 || path[3] == b'/')" "true"
mutant drive-own file_urls_have_drives_and_no_localhost parser.rt "if !starts_with_drive_letter(text, next) && begins_with_drive(theirs) {" "if begins_with_drive(theirs) {"
mutant drive-relative file_urls_have_drives_and_no_localhost parser.rt "if !(url.is_file() && starts_with_drive_letter(text, at)) {" "if true {"
mutant drive-host file_urls_have_drives_and_no_localhost parser.rt "    if is_drive_letter(buffer) {" "    if false {"
mutant drive-alone file_urls_have_drives_and_no_localhost parser.rt "    next == b'/' || next == b'\\\\' || next == b'?' || next == b'#'
}" "    true
}"
mutant localhost file_urls_have_drives_and_no_localhost parser.rt '        if name == "localhost" {' '        if false {'
mutant file-host-of-base file_urls_have_drives_and_no_localhost parser.rt "    if let Some(b) = file_base {
        url.host = b.host.clone();
        from_base" "    if let Some(b) = file_base {
        from_base"
mutant query-of-base references_are_joined parser.rt "        url.query = base.query.clone();" ""
mutant port-of-base references_are_joined parser.rt "    url.port = base.port;" ""
mutant password-of-base references_are_joined parser.rt "    url.password = base.password.clone();" ""
mutant special-slashes references_are_joined parser.rt "if special { skip_slashes(text, at + 1) } else { at + 2 }" "skip_slashes(text, at + 1)"
mutant path-query parts_are_changed parser.rt 'text.extend_from_slice(b"%3F");' 'text.push(b);'
mutant path-hash parts_are_changed parser.rt 'text.extend_from_slice(b"%23");' 'text.push(b);'
mutant path-empty paths_are_changed parser.rt 'if url.host.is_none() { String::from("/") } else { String::new() }' 'String::new()'

# Hosts.
mutant octal numbers_are_addresses host.rt "        radix = 8;" "        radix = 10;"
mutant hexadecimal numbers_are_addresses host.rt "        radix = 16;" "        radix = 10;"
mutant radix-digits numbers_are_addresses host.rt "        if digit as u64 >= radix {" "        if false {"
mutant number-cap numbers_are_addresses host.rt "            value = NUMBER_CAP;" "            value = 1;"
mutant final-dot numbers_are_addresses host.rt "    if end > 1 && text[end - 1] == b'.' {" "    if false {"
mutant final-dot-number numbers_are_addresses host.rt "    if end > 0 && text[end - 1] == b'.' {" "    if false {"
mutant five-numbers numbers_are_addresses host.rt "            if count >= 4 {
                return None;
            }" "            if count >= 4 {
                break;
            }"
mutant part-limit numbers_are_addresses host.rt "        if numbers[i] > 255 {" "        if numbers[i] > 256 {"
mutant last-limit numbers_are_addresses host.rt "    if last >= room(count) {" "    if last > room(count) {"
mutant hexadecimal-ends numbers_are_addresses host.rt "    last.len() >= 2 && last[0] == b'0' && (last[1] == b'x' || last[1] == b'X') && ipv4_number(last).is_some()" "    false"
mutant ipv4-text numbers_are_addresses host.rt "(octet / 10 % 10) as u8" "(octet / 100) as u8"
mutant compressed-twice ipv6_addresses_are_read_and_written host.rt "            if compressed {
                return None;
            }" ""
mutant leading-colon ipv6_addresses_are_read_and_written host.rt "        if n < 2 || text[1] != b':' {" "        if n < 2 {"
mutant final-colon ipv6_addresses_are_read_and_written host.rt "            if p >= n {
                return None;
            }" ""
mutant ipv4-inside-zero ipv6_addresses_are_read_and_written host.rt "                    if octet == 0 {" "                    if false {"
mutant ipv4-inside-limit ipv6_addresses_are_read_and_written host.rt "                    if octet > 255 {" "                    if octet > 256 {"
mutant ipv4-inside-short ipv6_addresses_are_read_and_written host.rt "            if seen != 4 {" "            if false {"
mutant ipv4-inside-late ipv6_addresses_are_read_and_written host.rt "            if piece > 6 {" "            if piece > 5 {"
mutant ipv6-short ipv6_addresses_are_read_and_written host.rt "    } else if piece != 8 {
        return None;" "    } else if false {
        return None;"
mutant compress-one ipv6_addresses_are_read_and_written host.rt "j - i > best_length && j - i >= 2" "j - i > best_length"
mutant compress-last ipv6_addresses_are_read_and_written host.rt "j - i > best_length && j - i >= 2" "j - i >= best_length && j - i >= 2"
mutant compress-start ipv6_addresses_are_read_and_written host.rt "            if i == 0 {
                out.push(b':');
            }" ""
mutant bracket errors_say_what_is_wrong host.rt "if text.len() < 2 || text[text.len() - 1] != b']' {" "if text.len() < 2 {"
mutant forbidden-percent a_host_is_read_alone host.rt "is_forbidden_host(b) || b < 0x20 || b == b'%' || b == 0x7f" "is_forbidden_host(b) || b < 0x20 || b == 0x7f"
mutant forbidden-bar a_host_is_read_alone host.rt "        || b == b'|'" ""
mutant host-decoded names_that_are_other_names host.rt "let name = domain_to_ascii(&decode(text))?;" "let name = domain_to_ascii(text)?;"
mutant host-lower names_that_are_other_names host.rt "text.to_ascii_lowercase()" "String::from(text)"
mutant host-ascii names_that_are_other_names host.rt "    let name = if text.is_ascii() {" "    let name = if false {"
mutant opaque-number hosts_of_other_schemes_are_opaque host.rt "        return opaque(text);" "        return parse(text, true);"
mutant shown-ascii hosts_are_shown_in_unicode host.rt "                return shown;" "                return name.clone();"

# Changing.
mutant scheme-special changes_are_refused_whole url.rt "is_special(&scheme) != self.is_special() || " ""
mutant scheme-file changes_are_refused_whole url.rt ' || (scheme == "file") != self.is_file()' ''
mutant scheme-port a_scheme_takes_its_default_port_along url.rt "            self.replace_port(port);
        }
    }

    /// Changes the scheme" "        }
    }

    /// Changes the scheme"
mutant username-anywhere changes_are_refused_whole url.rt "if username.len() > 0 && self.cannot_have_credentials_or_port() {" "if false {"
mutant username-taken changes_are_refused_whole url.rt "if username.len() > 0 && self.cannot_have_credentials_or_port() {" "if self.cannot_have_credentials_or_port() {"
mutant password-anywhere changes_are_refused_whole url.rt "if password.len() > 0 && self.cannot_have_credentials_or_port() {" "if false {"
mutant credentials-in-file changes_are_refused_whole url.rt "            Some(_) => self.is_file()," "            Some(_) => false,"
mutant host-opaque changes_are_refused_whole url.rt "    pub fn set_host(&mut self, host: &str) -> Result<(), UrlError> {
        if self.opaque_path {" "    pub fn set_host(&mut self, host: &str) -> Result<(), UrlError> {
        if false {"
mutant host-empty changes_are_refused_whole url.rt "if host.len() == 0 && (self.has_credentials() || self.port.is_some()) {" "if false {"
mutant host-early changes_are_refused_whole url.rt "        let parsed = if self.is_file() {" "        self.port = None;
        let parsed = if self.is_file() {"
mutant host-file hosts_are_changed_by_scheme url.rt "if self.is_file() { file_host_of(host.as_bytes())? } else { host::parse(host.as_bytes(), self.is_special())? }" "host::parse(host.as_bytes(), !host.is_empty())?"
mutant path-opaque changes_are_refused_whole url.rt "    pub fn set_path(&mut self, path: &str) -> Result<(), UrlError> {
        if self.opaque_path {" "    pub fn set_path(&mut self, path: &str) -> Result<(), UrlError> {
        if false {"
mutant segment-opaque changes_are_refused_whole url.rt "    pub fn push_segment(&mut self, text: &str) -> Result<(), UrlError> {
        if self.opaque_path {" "    pub fn push_segment(&mut self, text: &str) -> Result<(), UrlError> {
        if false {"
mutant segment-dots example_user_page url.rt 'if text == "." || text == ".." {' 'if text == "." {'
mutant segment-dot example_user_page url.rt 'if text == "." || text == ".." {' 'if text == ".." {'
mutant segment-set example_user_page url.rt "encode(text.as_bytes(), Set::Component)" "encode(text.as_bytes(), Set::Userinfo)"
mutant segment-slash segments_are_put_after_the_path url.rt 'if !self.path.as_bytes().ends_with(b"/") {' 'if true {'
mutant fragment-set parts_are_changed url.rt "encode(text.as_bytes(), Set::Fragment)" "encode(text.as_bytes(), Set::Query)"

# Writing, files and origins.
mutant slash-dot opaque_paths_and_paths_without_a_host url.rt 'self.path.as_bytes().starts_with(b"//")' 'false'
mutant slash-dot-random what_is_written_reads_back url.rt 'self.path.as_bytes().starts_with(b"//")' 'false'
mutant password-alone parts_are_taken_apart url.rt "self.username.len() > 0 || self.password.len() > 0" "self.username.len() > 0"
mutant unix-slash unix_paths url.rt "if b == b'/' || b == 0 {" "if b == 0 {"
mutant unix-nul unix_paths url.rt "if b == b'/' || b == 0 {" "if b == b'/' {"
mutant unix-host unix_paths url.rt "if !self.is_file() || !is_here {" "if !self.is_file() {"
mutant unix-scheme unix_paths url.rt "if !self.is_file() || !is_here {" "if !is_here {"
mutant origin-none origins_are_compared url.rt "            _ => false,
        }
    }

    pub(crate) fn cannot" "            (None, None) => true,
            _ => false,
        }
    }

    pub(crate) fn cannot"
mutant origin-file origins_are_compared origin.rt "if url.is_special() && !url.is_file() {" "if url.is_special() {"
mutant origin-blob a_blob_has_an_origin_and_no_host origin.rt 'if inner.scheme == "http" || inner.scheme == "https" {' 'if true {'
mutant origin-port origins_are_compared origin.rt "host: host.clone(), port: url.port" "host: host.clone(), port: None"

# Percent-encoding and forms.
mutant hex-upper decoding_undoes_component percent.rt "        Some(b - b'A' + 10)" "        Some(b - b'A')"
mutant tilde sets_hold_what_the_standard_says percent.rt "if b < 0x20 || b > 0x7e {" "if b < 0x20 || b > 0x7f {"
mutant component-percent decoding_undoes_component percent.rt "(b >= b'\$' && b <= b'&')" "b == b'\$' || b == b'&'"
mutant userinfo-bracket sets_hold_what_the_standard_says percent.rt "(b >= b'[' && b <= b']')" "b == b'[' || b == b']'"
mutant form-plus forms_are_read_and_written form.rt "let c = if b == b'+' { b' ' } else { b };" "let c = b;"
mutant form-equals forms_are_read_and_written form.rt "} else if b == b'=' && !in_value {" "} else if b == b'=' {"
mutant form-empty forms_are_read_and_written form.rt "    if in_value || name.len() > 0 {
        pairs.push((decoded(&name), decoded(&value)));
    }
    pairs" "    if name.len() > 0 {
        pairs.push((decoded(&name), decoded(&value)));
    }
    pairs"
mutant form-value-kept forms_are_read_and_written form.rt "            value = Vec::new();
            in_value" "            in_value"
mutant form-space forms_are_read_and_written form.rt "            out.push(b'+');" "            push_escape(out, b);"
mutant form-star forms_are_read_and_written form.rt " || b == b'*'" ""

# The web's setters.
mutant web-tabs web_setters_ignore_what_is_wrong web.rt "if b != b'\\t' && b != b'\\n' && b != b'\\r' {" "if true {"
mutant web-port-limit web_setters_ignore_what_is_wrong web.rt "    if number <= 65535 {" "    if true {"
mutant web-hostname-port web_setters_ignore_what_is_wrong web.rt "if colon && (end == 0 || only_host) {" "if colon && end == 0 {"
mutant web-port-after web_setters_ignore_what_is_wrong web.rt "        take_port(url, &text[end + 1..]);" ""
mutant web-file-port web_protocol_can_make_a_url_that_is_read_as_another web.rt '((url.has_credentials() || url.port.is_some()) && scheme == "file")' 'false'
mutant web-file-empty web_protocol_can_make_a_url_that_is_read_as_another web.rt "        if let Some(Host::Empty) = url.host {
            return true;
        }" ""
mutant web-host-empty what_is_written_reads_back web.rt "if end == 0 && (special || url.has_credentials() || url.port.is_some()) {" "if end == 0 && special {"
mutant web-search web_setters_ignore_what_is_wrong web.rt "strip(value.strip_prefix('?').unwrap_or(value))" "strip(value)"

status=0
(cd "$work" && "$root/tools/bazel.sh" test --keep_going --jobs="${JOBS:-4}" --test_output=errors //...) > "$work/build.log" 2>&1 || status=$?
(cd "$work" && "$root/tools/bazel.sh" shutdown)

# fails NAME TEST: whether the test failed on that copy.
fails() {
  grep -E "^FAILED +slither::tests::$2(:|$)" "$work/bazel-testlogs/$1/slither_test/test.log" > /dev/null
}

# Without a defect every test has to pass, or a failure would say nothing. Bazel's status is 3 when only tests fail.
[ "$status" = 0 ] || [ "$status" = 3 ] || { echo "error: the build ended with $status and not with failed tests: see $work/build.log" >&2; exit 1; }
grep -E '^//unbroken:slither_test .*PASSED' "$work/build.log" > /dev/null ||
  { echo "error: the tests do not pass on the code as it is: see $work/build.log" >&2; exit 1; }

missed=0
for i in "${!names[@]}"; do
  if fails "${names[i]}" "${tests[i]}"; then
    echo "found   ${names[i]}: ${tests[i]} fails"
  else
    echo "MISSED  ${names[i]}: ${tests[i]} does not fail"
    missed=1
  fi
done
[ $missed = 0 ] || exit 1
echo "every defect was found: ${#names[@]}"
