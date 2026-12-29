#!/usr/bin/env bash
# shellcheck disable=SC2016  # code passed to run_with_helpers is single-quoted on purpose (expanded in the child bash)
# Step 5: dependency-free tests for the scripts.
#
# Run from anywhere:  bash tests/run_tests.sh
#
# The tests never load the full .config (it contacts the network and expects
# Linux video tools). Instead they:
#   - run the scripts only for paths that exit before .config is loaded (-h, bad options);
#   - load helper functions from .config_video with stubbed logging (error/warn/inf/debug);
#   - replace external tools such as ffmpeg with tiny fake scripts put first on PATH.

# standard header (identical in every script; tests/run_tests.sh compares it): $0, not BASH_SOURCE,
# so a script sourced by another one keeps the caller's SCRIPTS_HOME (where .config is)
SCRIPT=$(readlink -f "$0")
SCRIPTS_HOME=$(dirname "${SCRIPT}")
export SCRIPT
export SCRIPTS_HOME
PARAMETERS=$(echo "$@" | sed 's/\-l .//g')
export EXECUTE_COMMAND="$0 ${PARAMETERS}"
# end of the standard header
REPO_ROOT=$(dirname "${SCRIPTS_HOME}")
# work files stay inside the repository (tmp/ is gitignored), named like the scripts' log directories
mkdir -p "${REPO_ROOT}/tmp"
WORK_DIR="$(mktemp -d "${REPO_ROOT}/tmp/tmp-run_tests_$(date "+%Y.%m.%d-%H.%M.%S")_XXXX")"
# tests running the real ffmpeg/ffprobe on generated videos are skipped where they are missing
if command -v ffmpeg > /dev/null && command -v ffprobe > /dev/null; then HAVE_FFMPEG=yes; else HAVE_FFMPEG=no; fi
trap 'rm -rf "${WORK_DIR}"' EXIT

PASSED=0
FAILED=0

pass() { PASSED=$((PASSED + 1)); printf '  ok    %s\n' "$1"; }
fail() { FAILED=$((FAILED + 1)); printf '  FAIL  %s\n' "$1"; [ -n "${2:-}" ] && printf '        %s\n' "$2"; }

# assert_status NAME EXPECTED ACTUAL
assert_status()
{
  if [ "$2" -eq "$3" ]
  then
    pass "$1"
  else
    fail "$1" "expected exit status $2, got $3"
  fi
}

# assert_contains NAME TEXT EXPECTED_SUBSTRING
assert_contains()
{
  if [[ $2 == *"$3"* ]]
  then
    pass "$1"
  else
    fail "$1" "expected output to contain: $3"
  fi
}

assert_not_contains()
{
  if [[ $2 == *"$3"* ]]
  then
    fail "$1" "expected output not to contain: $3"
  else
    pass "$1"
  fi
}

# Plain logging stubs used instead of the coloured versions from .config
STUBS='
error() { printf "ERROR:%s\n" "$*"; }
warn()  { printf "WARN:%s\n" "$*"; }
inf()   { printf "INFO:%s\n" "$*"; }
debug() { :; }
start_time_collecting() { :; }
end_time_collecting()   { RUNTIME="0s"; }
'
FAILED_FUNCTION="$(sed -n '/^function failed {/,/^}/p' "${REPO_ROOT}/.config")"

# run_with_helpers 'BASH CODE' - runs code in a fresh bash (inside WORK_DIR)
# with the stubs, the real failed() and .config_video loaded
run_with_helpers()
{
  bash -c "${STUBS}
${FAILED_FUNCTION}
source '${REPO_ROOT}/.config_video'
cd '${WORK_DIR}' || exit 99
$1"
}

echo "GNU tools check (.config)"
mkdir -p "${WORK_DIR}/bsdbin" "${WORK_DIR}/uubin"
printf '#!/usr/bin/env bash\necho "sed: illegal option -- -" >&2\nexit 1\n' > "${WORK_DIR}/bsdbin/sed"
printf '#!/usr/bin/env bash\nif [ "$1" = --version ]; then echo "date (uutils coreutils) 0.2.2"; exit 0; fi\nexec /usr/bin/date "$@"\n' > "${WORK_DIR}/uubin/date"
chmod +x "${WORK_DIR}/bsdbin/sed" "${WORK_DIR}/uubin/date"
OUTPUT="$(PATH="${WORK_DIR}/bsdbin:${PATH}" SCRIPTS_HOME="${REPO_ROOT}" bash -c 'source "${SCRIPTS_HOME}/.config"; echo REACHED' 2>&1)"; STATUS=$?
assert_status "a script with a non-GNU sed first in PATH stops" 1 "${STATUS}"
assert_contains "the non-GNU tool is named with its path" "${OUTPUT}" "not GNU: sed (${WORK_DIR}/bsdbin/sed)"
if [[ ${OUTPUT} == *REACHED* ]]; then fail "nothing after the check runs"; else pass "nothing after the check runs"; fi
OUTPUT="$(PATH="${WORK_DIR}/bsdbin:${PATH}" SCRIPTS_HOME="${REPO_ROOT}" bash -ic 'source "${SCRIPTS_HOME}/.config" 2>/dev/null; echo "SHELL_LEFT_OPEN"' 2>/dev/null)"
assert_contains "an interactive shell sourcing .config is only warned, not closed" "${OUTPUT}" "SHELL_LEFT_OPEN"
OUTPUT="$(PATH="${WORK_DIR}/uubin:${PATH}" SCRIPTS_HOME="${REPO_ROOT}" bash -c 'source "${SCRIPTS_HOME}/.config"; echo REACHED' 2>&1)"
assert_contains "uutils coreutils (Ubuntu 25.10+) are accepted" "${OUTPUT}" "REACHED"

echo "mediainfo crash logged (.config_video)"
mkdir -p "${WORK_DIR}/segvbin" "${WORK_DIR}/mediainfo_log"
printf '#!/usr/bin/env bash\nkill -SEGV $$\n' > "${WORK_DIR}/segvbin/mediainfo"
chmod +x "${WORK_DIR}/segvbin/mediainfo"
MEDIAINFO_LINES="$(sed -n '/^  mediainfo --Output=JSON "\${MOVIE_NAME_ARRAY/,/^  fi$/p' "${REPO_ROOT}/.config_video")"
PATH="${WORK_DIR}/segvbin:${PATH}" bash -c "f() { LOG=\"\$1\"; TMP=\"\$1\"; MOVIE_NAME_ARRAY=(x); MOVIE_METADATA_FILENAME_LOCAL=m
${MEDIAINFO_LINES}
}; f \"\$1\"" _ "${WORK_DIR}/mediainfo_log" 2>/dev/null
assert_contains "a mediainfo segfault is named in its log" "$(cat "${WORK_DIR}/mediainfo_log/m_mediainfo.log" 2>/dev/null)" "killed by signal 11 (SIGSEGV)"

echo "command-line options"
for SCRIPT_NAME in interpolation_nncn movies_encoding
do
  OUTPUT="$(TERM=dumb bash "${REPO_ROOT}/${SCRIPT_NAME}" -h 2>&1)"; STATUS=$?
  assert_status   "${SCRIPT_NAME} -h exits 0" 0 "${STATUS}"
  assert_contains "${SCRIPT_NAME} -h shows its own name" "${OUTPUT}" "${SCRIPT_NAME} -i FILE"
  TERM=dumb bash "${REPO_ROOT}/${SCRIPT_NAME}" -z > /dev/null 2>&1
  assert_status   "${SCRIPT_NAME} rejects an unknown option with 2" 2 $?
  TERM=dumb bash "${REPO_ROOT}/${SCRIPT_NAME}" -a > /dev/null 2>&1
  assert_status   "${SCRIPT_NAME} rejects the removed -a with 2" 2 $?
  TERM=dumb bash "${REPO_ROOT}/${SCRIPT_NAME}" -i > /dev/null 2>&1
  assert_status   "${SCRIPT_NAME} rejects -i without a value with 2" 2 $?
done
# edit-safe: a syntax error just before the final exit must stop even -h, so bash read the whole file first
sed 's/^exit 0$/fi fi\nexit 0/' "${REPO_ROOT}/interpolation_nncn" > "${WORK_DIR}/edit_safe_nncn"
OUTPUT="$(TERM=dumb bash "${WORK_DIR}/edit_safe_nncn" -h 2>&1)"
assert_contains "interpolation_nncn is read whole before it runs (safe to edit during a run)" "${OUTPUT}" "syntax error near unexpected token"
OUTPUT="$(TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -h 2>&1)"
assert_contains "interpolation_nncn -h documents -F (fresh start, resume by default)" "${OUTPUT}" "-F  fresh start: by default a run resumes"
assert_contains "interpolation_nncn -h keeps -r (the default)" "${OUTPUT}" "-r  resume (the default"
assert_not_contains "interpolation_nncn -h lists only the methods it supports" "${OUTPUT}" "realsr"
assert_contains "interpolation_nncn -h documents -t (tone mapping)" "${OUTPUT}" "-t  tone mapping"
mkdir -p "${WORK_DIR}/cli" && echo x > "${WORK_DIR}/cli/x.mkv"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -F -r 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -F with -r stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -F with -r says why" "${OUTPUT}" "exclude each other"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -M 20G 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -M without -S stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -M without -S says why" "${OUTPUT}" "so it needs -S"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -S -M 20GB 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -M with a wrong size stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -M with a wrong size says why" "${OUTPUT}" "-M expects a size like 20G"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -N none 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -N none without -E stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -N none without -E says why" "${OUTPUT}" "-N none only encodes the chunks, so it needs -E"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -N realsr 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn rejects the removed -N realsr with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -N realsr says what is supported" "${OUTPUT}" "supported: rife, none"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -N none -E -t 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -N none with -t stops with 2" 2 "${STATUS}"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -E -T 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -T (old option) stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -T points to -t" "${OUTPUT}" "use -t to tone-map"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -c x265 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -c without -E stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -c without -E says why" "${OUTPUT}" "-c chooses the encoder of the final encode, so it needs -E"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -o "${WORK_DIR}/cli/v" -E -c vp9 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -c with an unknown encoder stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -c with an unknown encoder says why" "${OUTPUT}" "-c expects av1 or x265"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -R -E -i x.mkv -o "${WORK_DIR}/cli/r" 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -R with an option of a run stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -R with an option of a run says why" "${OUTPUT}" "-R (report only) takes only -i, -o and -v"
if [ -z "$(ls -A "${WORK_DIR}/cli/r")" ]; then pass "interpolation_nncn -R leaves no empty work directories"; else fail "interpolation_nncn -R leaves no empty work directories"; fi
mkdir -p "${WORK_DIR}/cli/NoDisc" "${WORK_DIR}/cli/Disc/BDMV/PLAYLIST" && echo x > "${WORK_DIR}/cli/NoDisc/x" && echo x > "${WORK_DIR}/cli/Disc/BDMV/PLAYLIST/00800.mpls"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i NoDisc/ -o "${WORK_DIR}/cli/v" 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -i with a directory which is no Blu-ray folder stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -i with such a directory says why" "${OUTPUT}" "not a Blu-ray folder"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i x.mkv -P 00800 -o "${WORK_DIR}/cli/v" 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -P without a Blu-ray folder stops with 2" 2 "${STATUS}"
OUTPUT="$(cd "${WORK_DIR}/cli" && TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -i Disc/ -P 00801 -o "${WORK_DIR}/cli/v" 2>&1)"; STATUS=$?
assert_status   "interpolation_nncn -P with a missing playlist stops with 2" 2 "${STATUS}"
assert_contains "interpolation_nncn -P with a missing playlist says why" "${OUTPUT}" "-P expects a playlist of"

echo "failed: never exits 0"
run_with_helpers 'ERROR_CODE=2; failed' > /dev/null
assert_status "uses ERROR_CODE when set" 2 $?
run_with_helpers 'error "boom"; failed' > /dev/null
assert_status "exits 1 when the last status was 0" 1 $?
run_with_helpers '(exit 7); failed' > /dev/null
assert_status "falls back to the last command status" 7 $?

echo "require_output"
run_with_helpers 'echo data > present.mkv; require_output present.mkv "test step"' > /dev/null
assert_status "accepts a non-empty file" 0 $?
OUTPUT="$(run_with_helpers ': > empty.mkv; require_output empty.mkv "test step" some.log; echo continued')"; STATUS=$?
assert_status   "stops on an empty file" 1 "${STATUS}"
assert_contains "names the log to read" "${OUTPUT}" "see log: some.log"

echo "mkvtoolnix_status (0 ok, 1 warnings, 2 error)"
OUTPUT="$(run_with_helpers 'mkvtoolnix_status 1 "split"; echo continued')"; STATUS=$?
assert_status   "status 1 continues" 0 "${STATUS}"
assert_contains "status 1 warns" "${OUTPUT}" "WARN:"
run_with_helpers 'mkvtoolnix_status 2 "split"; echo continued' > /dev/null
assert_status "status 2 stops with 1 (processing error)" 1 $?

echo "safe_remove_dir"
run_with_helpers 'TMP="$PWD/tmp"; TMP_OUT="$PWD/out"; mkdir -p "$TMP/in_001/My Movie.v2"; safe_remove_dir "$TMP/in_001/My Movie.v2"; [ ! -e "$TMP/in_001/My Movie.v2" ]' > /dev/null
assert_status "removes a directory (spaces and dots) inside TMP" 0 $?
for BAD_PATH in '/etc/x' '' '$TMP' '$TMP/' '$TMP/../x'
do
  run_with_helpers "TMP=\"\$PWD/tmp\"; TMP_OUT=\"\$PWD/out\"; safe_remove_dir \"${BAD_PATH}\"" > /dev/null
  assert_status "refuses '${BAD_PATH}'" 1 $?
done
run_with_helpers 'TMP=""; TMP_OUT=""; safe_remove_dir "/in_001/x"' > /dev/null
assert_status "refuses everything when TMP and TMP_OUT are empty" 1 $?

echo "highest_unneeded_input_frame (NCNN log, outputs finished out of order)"
OUTPUT="$(run_with_helpers 'mkdir hl; cd hl || exit 99
for pair in 1:1 3:2 2:1 5:3; do printf "/in/%08d.png /in/%08d.png 0.5 -> /out/%08d.png done\n" "${pair#*:}" "$((${pair#*:} + 1))" "${pair%:*}" >> rife.log; done
printf "decode image /in/00000004.png failed\n/in/00000003.png /in/00000004.png 0.0 -> /out/00000004.png" >> rife.log
for n in 1 2 3 4; do printf "/in/%08d.png -> /out/%08d.png done\n" "$n" "$n" >> up.log; done
echo "RIFE=$(highest_unneeded_input_frame rife.log) UP=$(highest_unneeded_input_frame up.log) NONE=$(highest_unneeded_input_frame none.log)"')"
assert_contains "frees only the inputs below the first input of the last output done in order (gap at 4, failed and partial lines ignored); one input per output (upscalers); no log: none" "${OUTPUT}" "RIFE=1 UP=3 NONE=0"

echo "remove_numbered_frames"
OUTPUT="$(run_with_helpers 'mkdir f; for n in 1 2 3 4 5 6; do printf -v x "f/%08d.png" $n; touch "$x"; done
touch "f/\$(touch PWNED).png"
remove_numbered_frames f 1 4; ls f | tr "\n" " "; [ -e PWNED ] && echo EXECUTED')"
assert_contains "keeps frames after the range" "${OUTPUT}" '00000005.png 00000006.png'
if [[ ${OUTPUT} == *00000001.png* || ${OUTPUT} == *00000004.png* ]]; then fail "removes frames 1-4" "left: ${OUTPUT}"; else pass "removes frames 1-4"; fi
assert_contains "keeps unrelated files" "${OUTPUT}" '$(touch PWNED).png'
if [[ ${OUTPUT} == *EXECUTED* ]]; then fail "file names are never executed"; else pass "file names are never executed"; fi
run_with_helpers 'mkdir g; touch g/00000001.png; remove_numbered_frames g 1 abc; [ -e g/00000001.png ]' > /dev/null
assert_status "does nothing for a non-numeric range" 0 $?

echo "mp4_to_mkv (ffmpeg replaced by a fake)"
mkdir -p "${WORK_DIR}/bin"
cat > "${WORK_DIR}/bin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
# fake ffmpeg: writes something to its last argument (the output file)
echo "fake mkv" > "${@: -1}"
EOF
chmod +x "${WORK_DIR}/bin/ffmpeg"
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers 'LOG="$PWD/log"; mkdir -p "$LOG"; echo x > "My.Movie 2024.mp4"; FILE_NAME="My.Movie 2024.mp4"; mp4_to_mkv; echo "RESULT=$FILE_NAME"')"; STATUS=$?
assert_status   "converts a dotted, spaced name" 0 "${STATUS}"
assert_contains "keeps every dot in the name" "${OUTPUT}" "RESULT=My.Movie 2024.mkv"

echo "bluray_to_mkv (mkvmerge replaced by a fake; each playlist holds its duration and size)"
mkdir -p "${WORK_DIR}/bdbin"
cat > "${WORK_DIR}/bdbin/mkvmerge" <<'EOF'
#!/usr/bin/env bash
# fake mkvmerge: -J PLAYLIST prints the duration (s), size (bytes) and the pieces (m2ts names, if
# any) written in the playlist; -o OUTPUT PLAYLIST writes the output and records the playlist converted
if [ "$1" = "-J" ]
then
  read -r SECONDS_IN SIZE_IN PIECES_IN < "$2"
  PIECES_JSON="$(for P in ${PIECES_IN}; do printf '"%s",' "${P}"; done)"
  printf '{"container":{"properties":{"playlist_duration":%s,"playlist_size":%s,"playlist_file":[%s]}}}\n' "${SECONDS_IN}000000000" "${SIZE_IN}" "${PIECES_JSON%,}"
elif [ "$1" = "-o" ]
then
  echo "fake mkv" > "$2"
  basename "$3" >> converted.txt
fi
EOF
chmod +x "${WORK_DIR}/bdbin/mkvmerge"
BD_SETUP='LOG="$PWD/log"; mkdir -p "$LOG"; rm -rf "My.Disc 2024" "My.Disc 2024.mkv"* converted.txt; mkdir -p "My.Disc 2024/BDMV/PLAYLIST"; echo "120 1000" > "My.Disc 2024/BDMV/PLAYLIST/00000.mpls"; echo "9000 5000" > "My.Disc 2024/BDMV/PLAYLIST/00800.mpls"; echo "300 2000" > "My.Disc 2024/BDMV/PLAYLIST/00001.mpls"; FILE_NAME="My.Disc 2024"'
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; bluray_to_mkv; echo "RESULT=$FILE_NAME"; echo "CONVERTED=$(cat converted.txt)"; echo "MARKER=$(cat "My.Disc 2024.mkv.done")"; FILE_NAME="My.Disc 2024"; bluray_to_mkv; echo "AGAIN=$(wc -l < converted.txt)"; BLURAY_PLAYLIST=00001.mpls; FILE_NAME="My.Disc 2024"; bluray_to_mkv; echo "OTHER=$(tail -n 1 converted.txt)/$(cat "My.Disc 2024.mkv.done")"' 2>&1)"; STATUS=$?
assert_status   "converts a Blu-ray folder" 0 "${STATUS}"
assert_contains "the result keeps the folder name with its dots" "${OUTPUT}" "RESULT=My.Disc 2024.mkv"
assert_contains "converts the longest playlist" "${OUTPUT}" "CONVERTED=00800.mpls"
assert_contains "lists the playlists with length and size" "${OUTPUT}" "00800.mpls  2:30:00  0.0 GB  <- used"
assert_contains "marks the conversion with its playlist" "${OUTPUT}" "MARKER=00800.mpls"
assert_contains "a resumed run reuses the conversion" "${OUTPUT}" "AGAIN=1"
assert_contains "-P converts another playlist again" "${OUTPUT}" "OTHER=00001.mpls/00001.mpls"
if [[ ${OUTPUT} == *"of the same length"* ]]; then fail "no warning when one playlist is the longest"; else pass "no warning when one playlist is the longest"; fi
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; echo "9000 5000" > "My.Disc 2024/BDMV/PLAYLIST/00801.mpls"; bluray_to_mkv' 2>&1)"
assert_contains "warns about playlists of the same length (obfuscation)" "${OUTPUT}" "playlists of the same length: 00800.mpls 00801.mpls"
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; echo "x" > "My.Disc 2024/BDMV/PLAYLIST/00800.mpls"; BLURAY_PLAYLIST=00800.mpls; bluray_to_mkv' 2>&1)"; STATUS=$?
assert_status   "an unreadable -P playlist stops with 1" 1 "${STATUS}"
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; df() { printf "Avail\n1000\n"; }; bluray_to_mkv' 2>&1)"; STATUS=$?
assert_status   "too little free space stops with 1" 1 "${STATUS}"
assert_contains "and says why" "${OUTPUT}" "not enough space"
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; echo "9000 5000 00002.m2ts" > "My.Disc 2024/BDMV/PLAYLIST/00800.mpls"; echo "16380 7000 00005.m2ts 00005.m2ts 00005.m2ts" > "My.Disc 2024/BDMV/PLAYLIST/00020.mpls"; bluray_to_mkv; echo "CONVERTED=$(cat converted.txt)"' 2>&1)"
assert_contains "skips a longer playlist repeating its pieces (decoy)" "${OUTPUT}" "CONVERTED=00800.mpls"
assert_contains "lists the decoy as such" "${OUTPUT}" "00020.mpls  4:33:00  0.0 GB  (repeats pieces)"
assert_contains "and warns that it was skipped" "${OUTPUT}" "skipped as decoys (longer, but repeating the same pieces): 00020.mpls"
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; echo "16380 7000 00005.m2ts 00005.m2ts" > "My.Disc 2024/BDMV/PLAYLIST/00020.mpls"; BLURAY_PLAYLIST=00020.mpls; bluray_to_mkv; echo "CONVERTED=$(cat converted.txt)"' 2>&1)"
assert_contains "-P still converts a playlist repeating its pieces" "${OUTPUT}" "CONVERTED=00020.mpls"
assert_contains "with a warning" "${OUTPUT}" "00020.mpls repeats the same pieces (a decoy?)"
if [[ ${OUTPUT} == *"skipped as decoys"* ]]; then fail "-P: no skipped-decoys warning"; else pass "-P: no skipped-decoys warning"; fi
OUTPUT="$(PATH="${WORK_DIR}/bdbin:${PATH}" run_with_helpers "${BD_SETUP}"'; for P in 00000 00800 00001; do echo "100 1000 00009.m2ts 00009.m2ts" > "My.Disc 2024/BDMV/PLAYLIST/$P.mpls"; done; echo "200 1000 00007.m2ts 00007.m2ts" > "My.Disc 2024/BDMV/PLAYLIST/00001.mpls"; bluray_to_mkv; echo "CONVERTED=$(cat converted.txt)"' 2>&1)"
assert_contains "when every playlist repeats pieces, the longest is taken" "${OUTPUT}" "CONVERTED=00001.mpls"
assert_contains "with a warning" "${OUTPUT}" "00001.mpls repeats the same pieces (a decoy?)"

echo "converting_hdr2sdr (only decides; tone mapping is done by the frames extraction)"
HDR_SETUP='TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; MOVIE_NAME_ARRAY=(hdr); echo x > hdr.mkv
echo "{\"frames\":[{\"color_space\":\"bt2020nc\",\"color_primaries\":\"bt2020\",\"color_transfer\":\"smpte2084\"}]}" > "$TMP/hdr_mastering_display.json"'
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers "${HDR_SETUP}"'; unset TONE_MAPPING; converting_hdr2sdr hdr; echo "FILTER=[${TONE_MAPPING_FILTER}]"' 2>&1)"; STATUS=$?
assert_status   "default: HDR is left as it is" 0 "${STATUS}"
assert_contains "default: says HDR is kept" "${OUTPUT}" "frames are processed as HDR"
assert_contains "default: no tone-mapping filter" "${OUTPUT}" "FILTER=[]"
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers "${HDR_SETUP}"'; TONE_MAPPING=yes; converting_hdr2sdr hdr; echo "FILTER=[${TONE_MAPPING_FILTER}]"; ls *.mkv | tr "\n" " "; if [ -L hdr.mkv ]; then echo "LINKED"; fi' 2>&1)"; STATUS=$?
assert_status   "-t: HDR is detected" 0 "${STATUS}"
assert_contains "-t: libplacebo filter is set" "${OUTPUT}" "FILTER=[libplacebo=tonemapping=bt.2390:"
assert_contains "-t: no _sdr/_hdr copies are made" "${OUTPUT}" "hdr.mkv "
if [[ ${OUTPUT} == *_sdr.mkv* || ${OUTPUT} == *_hdr.mkv* || ${OUTPUT} == *LINKED* ]]; then fail "-t: chunk is left untouched" "${OUTPUT}"; else pass "-t: chunk is left untouched"; fi
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; MOVIE_NAME_ARRAY=(sdr); echo "{\"frames\":[{\"color_primaries\":\"bt709\"}]}" > "$TMP/sdr_mastering_display.json"; TONE_MAPPING_FILTER=stale; converting_hdr2sdr sdr; echo "FILTER=[${TONE_MAPPING_FILTER}]"' 2>&1)"
assert_contains "SDR: no filter (a previous chunk's filter is cleared)" "${OUTPUT}" "FILTER=[]"
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; MOVIE_NAME_ARRAY=(sdr); echo "{\"frames\":[{\"color_space\":\"bt470bg\",\"color_primaries\":null,\"color_transfer\":null}]}" > "$TMP/sdr_mastering_display.json"; converting_hdr2sdr sdr; echo "FILTER=[${TONE_MAPPING_FILTER}]"' 2>&1)"
assert_contains "untagged SDR (no primaries, no transfer): no filter" "${OUTPUT}" "FILTER=[]"
if [[ ${OUTPUT} == *"tone mapping"* ]]; then fail "untagged SDR: no tone-mapping message" "${OUTPUT}"; else pass "untagged SDR: no tone-mapping message"; fi
SHOW_COLOUR='; echo "COLOUR=[${MERGING_COLOUR_OPTIONS[*]}]"; echo "MASTERING=[${MASTERING_DISPLAY_OPTIONS[*]}]"'
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; MOVIE_NAME_ARRAY=(sdr); echo "{\"frames\":[{\"color_space\":\"bt470bg\",\"color_primaries\":null,\"color_transfer\":null}]}" > "$TMP/sdr_mastering_display.json"; MERGING_COLOUR_OPTIONS=(stale); converting_hdr2sdr sdr'"${SHOW_COLOUR}" 2>&1)"
assert_contains "untagged SDR: merged without colour options (as before)" "${OUTPUT}" "COLOUR=[]"
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; MOVIE_NAME_ARRAY=(sdr); echo "{\"frames\":[{\"color_space\":\"bt709\",\"color_primaries\":\"bt709\",\"color_transfer\":\"bt709\"}]}" > "$TMP/sdr_mastering_display.json"; converting_hdr2sdr sdr'"${SHOW_COLOUR}" 2>&1)"
assert_contains "tagged SDR: merged with the source's colour tags (BT.709 matrix, not BT.601)" "${OUTPUT}" "COLOUR=[-vf setparams=color_primaries=bt709:color_trc=bt709 -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv]"
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers "${HDR_SETUP}"'; TONE_MAPPING=yes; converting_hdr2sdr hdr'"${SHOW_COLOUR}" 2>&1)"
assert_contains "tone-mapped HDR: merged as BT.709" "${OUTPUT}" "COLOUR=[-vf setparams=color_primaries=bt709:color_trc=bt709 -color_primaries bt709 -color_trc bt709 -colorspace bt709 -color_range tv]"
assert_contains "tone-mapped HDR: no mastering data" "${OUTPUT}" "MASTERING=[]"
MASTERING_JSON='{"frames":[{"color_space":"bt2020nc","color_primaries":"bt2020","color_transfer":"smpte2084","side_data_list":[{"side_data_type":"Mastering display metadata","red_x":"35400/50000","red_y":"14600/50000","green_x":"8500/50000","green_y":"39850/50000","blue_x":"6550/50000","blue_y":"2300/50000","white_point_x":"15635/50000","white_point_y":"16450/50000","min_luminance":"50/10000","max_luminance":"10000000/10000"},{"side_data_type":"Content light level metadata","max_content":1000,"max_average":400}]}]}'
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; MOVIE_NAME_ARRAY=(hdr); echo '"$(printf '%q' "${MASTERING_JSON}")"' > "$TMP/hdr_mastering_display.json"; TONE_MAPPING=no; converting_hdr2sdr hdr'"${SHOW_COLOUR}" 2>&1)"
assert_contains "HDR kept: merged with the HDR tags" "${OUTPUT}" "COLOUR=[-vf setparams=color_primaries=bt2020:color_trc=smpte2084 -color_primaries bt2020 -color_trc smpte2084 -colorspace bt2020nc -color_range tv]"
assert_contains "HDR kept: mastering display as decimals" "${OUTPUT}" "--set chromaticity-coordinates-red-x=0.708 --set chromaticity-coordinates-red-y=0.292"
assert_contains "HDR kept: white point and luminance" "${OUTPUT}" "--set white-coordinates-x=0.3127 --set white-coordinates-y=0.329 --set max-luminance=1000 --set min-luminance=0.005"
assert_contains "HDR kept: content light levels" "${OUTPUT}" "--set max-content-light=1000 --set max-frame-light=400]"
OUTPUT="$(PATH="${WORK_DIR}/bin:${PATH}" run_with_helpers "${HDR_SETUP}"'; TONE_MAPPING=no; converting_hdr2sdr hdr'"${SHOW_COLOUR}" 2>&1)"
assert_contains "HDR kept without mastering data: nothing to add" "${OUTPUT}" "MASTERING=[]"

echo "extracting_mkv_frames (ffmpeg replaced by a fake that records its arguments)"
mkdir -p "${WORK_DIR}/argsbin"
cat > "${WORK_DIR}/argsbin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
# fake ffmpeg: saves its arguments, one per line
printf '%s\n' "$@" > ffmpeg_args.txt
EOF
chmod +x "${WORK_DIR}/argsbin/ffmpeg"
EXTRACT_SETUP='TMP="$PWD/t"; LOG="$PWD/log"; IN_DIR=in; TARGET_FRAME_COUNT=2; INPUT_FRAMES_COUNT=10; mkdir -p "$TMP" "$LOG" o/in/c; rm -f ffmpeg_args.txt'
OUTPUT="$(PATH="${WORK_DIR}/argsbin:${PATH}" run_with_helpers "${EXTRACT_SETUP}"'; TONE_MAPPING_FILTER="libplacebo=tm"; extracting_mkv_frames c o t; wait; tr "\n" " " < ffmpeg_args.txt' 2>&1)"
assert_contains "HDR: frames are extracted through the tone-mapping filter, PNG level 1" "${OUTPUT}" "-i c.mkv -vf libplacebo=tm -fps_mode passthrough -compression_level 1 o/in/c/%08d.png"
OUTPUT="$(PATH="${WORK_DIR}/argsbin:${PATH}" run_with_helpers "${EXTRACT_SETUP}"'; TONE_MAPPING_FILTER=""; extracting_mkv_frames c o t; wait; tr "\n" " " < ffmpeg_args.txt' 2>&1)"
assert_contains "SDR: frames are extracted without a filter, PNG level 1" "${OUTPUT}" "-i c.mkv -fps_mode passthrough -compression_level 1 o/in/c/%08d.png"
OUTPUT="$(PATH="${WORK_DIR}/argsbin:${PATH}" run_with_helpers "${EXTRACT_SETUP}"'; OUT_DIR=out; NCNN_METHOD=rife; OUTPUT_FPS_ROUND=48; OUTPUT_FRAME_RATE=48000/1001; INTERMEDIATE_CODEC_OPTIONS=(-c:v ffv1); merging_frames_mkv c t o; wait; tr "\n" " " < ffmpeg_args.txt' 2>&1)"
assert_contains "frames are merged at the exact rational rate (not a rounded 47.96)" "${OUTPUT}" "-framerate 48000/1001 -i t/out/c_rife_48/%08d.png"
OUTPUT="$(PATH="${WORK_DIR}/argsbin:${PATH}" run_with_helpers "${EXTRACT_SETUP}"'; OUT_DIR=out; NCNN_METHOD=rife; OUTPUT_FPS_ROUND=48; OUTPUT_FRAME_RATE=48000/1001; INTERMEDIATE_CODEC_OPTIONS=(-c:v ffv1); MERGING_COLOUR_OPTIONS=(-colorspace bt709); merging_frames_mkv c t o; wait; tr "\n" " " < ffmpeg_args.txt' 2>&1)"
assert_contains "frames are merged with the colour options" "${OUTPUT}" "-pix_fmt yuv420p10le -colorspace bt709 o/c_rife_48.mkv"

echo "encoding_quality_metric (ffmpeg replaced by a fake that records the filter graph)"
mkdir -p "${WORK_DIR}/vmafbin"
cat > "${WORK_DIR}/vmafbin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
# fake ffmpeg: saves the -lavfi graph and writes a VMAF result to the graph's log_path
while [ $# -gt 0 ]
do
  if [ "$1" = "-lavfi" ]
  then
    printf '%s\n' "$2" > graph.txt
    LOG_PATH="${2#*log_path=}"
    printf '{"pooled_metrics":{"vmaf":{"min":90,"max":99,"mean":95.5}}}\n' > "${LOG_PATH%%:*}"
  fi
  shift
done
EOF
chmod +x "${WORK_DIR}/vmafbin/ffmpeg"
OUTPUT="$(PATH="${WORK_DIR}/vmafbin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; TARGET_FRAME_COUNT=2; INTER_FRAMES_COUNT=2880; INPUT_FPS=23.976; encoding_quality_metric merged.mkv original.mkv; echo "MEAN=${VMAF_MEAN}"; cat graph.txt' 2>&1)"; STATUS=$?
assert_status   "VMAF run succeeds" 0 "${STATUS}"
assert_contains "reads the VMAF mean" "${OUTPUT}" "MEAN=95.5"
assert_contains "compares only original-position frames" "${OUTPUT}" "[0:v]select='not(mod(n\\,2))',setpts=N/(23.976*TB)[distorted]"
assert_contains "renumbers the reference the same way" "${OUTPUT}" "[1:v]setpts=N/(23.976*TB)[reference]"
assert_contains "distorted first, reference second" "${OUTPUT}" "[distorted][reference]libvmaf"
assert_contains "uses all CPU cores" "${OUTPUT}" "libvmaf=n_threads="
assert_contains "frames recovered at an open split (not in the reference) are left out" "${OUTPUT}" "log_fmt=json:shortest=1"
if [ -s /usr/share/model/vmaf_v0.6.1.json ]; then EXPECTED_MODEL="model=path=/usr/share/model/vmaf_v0.6.1.json:"; else EXPECTED_MODEL="model=version=vmaf_v0.6.1:"; fi
assert_contains "VMAF model: package file, otherwise built into libvmaf" "${OUTPUT}" "${EXPECTED_MODEL}"
OUTPUT="$(PATH="${WORK_DIR}/vmafbin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; TARGET_FRAME_COUNT=2; INTER_FRAMES_COUNT=2880; INPUT_FPS=23.976; TONE_MAPPING_FILTER="libplacebo=tm"; encoding_quality_metric merged.mkv original.mkv; cat graph.txt' 2>&1)"
assert_contains "HDR: the reference is tone-mapped like the extracted frames" "${OUTPUT}" "[1:v]libplacebo=tm,setpts=N/(23.976*TB)[reference]"

echo "VMAF model by resolution (choosing_vmaf_model)"
mkdir -p "${WORK_DIR}/modelbin"
cat > "${WORK_DIR}/modelbin/ffprobe" <<'EOF'
#!/usr/bin/env bash
# fake ffprobe: the video's "width,height,transfer" is the file's name (no file: probe fails)
for LAST; do :; done
[ -e "${LAST}" ] || exit 1
printf '%s\n' "$(basename "${LAST}" .mkv)"
EOF
chmod +x "${WORK_DIR}/modelbin/ffprobe"
MODEL_SHOW='; echo "${VMAF_MODEL_NAME} ${VMAF_MODEL} HDR=${VMAF_VIDEO_HDR}"'
OUTPUT="$(PATH="${WORK_DIR}/modelbin:${PATH}" run_with_helpers 'touch 3840,2160,smpte2084.mkv; choosing_vmaf_model 3840,2160,smpte2084.mkv'"${MODEL_SHOW}" 2>&1)"
assert_contains "4K HDR: the 4K model, HDR noted" "${OUTPUT}" "vmaf_4k_v0.6.1 "
assert_contains "4K HDR: HDR noted" "${OUTPUT}" "HDR=yes"
OUTPUT="$(PATH="${WORK_DIR}/modelbin:${PATH}" run_with_helpers 'touch 3840,1600,bt709.mkv; choosing_vmaf_model 3840,1600,bt709.mkv'"${MODEL_SHOW}" 2>&1)"
assert_contains "a cropped 4K film (3840x1600) still gets the 4K model" "${OUTPUT}" "vmaf_4k_v0.6.1 "
OUTPUT="$(PATH="${WORK_DIR}/modelbin:${PATH}" run_with_helpers 'touch 1920,1080,bt709.mkv; choosing_vmaf_model 1920,1080,bt709.mkv'"${MODEL_SHOW}" 2>&1)"
assert_contains "1080p SDR: the standard model, no HDR" "${OUTPUT}" "vmaf_v0.6.1 "
assert_contains "1080p SDR: no HDR" "${OUTPUT}" "HDR=no"
OUTPUT="$(PATH="${WORK_DIR}/modelbin:${PATH}" run_with_helpers 'choosing_vmaf_model missing.mkv'"${MODEL_SHOW}" 2>&1)"
assert_contains "an unreadable size falls back to the standard model" "${OUTPUT}" "vmaf_v0.6.1 "
if [ -s /usr/share/model/vmaf_4k_v0.6.1.json ]; then EXPECTED_MODEL="model=path=/usr/share/model/vmaf_4k_v0.6.1.json:"; else EXPECTED_MODEL="model=version=vmaf_4k_v0.6.1:"; fi
OUTPUT="$(PATH="${WORK_DIR}/vmafbin:${WORK_DIR}/modelbin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; touch 3840,2160,bt709.mkv; INTER_FRAMES_COUNT=1440; INPUT_FPS=23.976; encoding_quality_metric merged.mkv 3840,2160,bt709.mkv; cat graph.txt' 2>&1)"
assert_contains "without a run-wide model VMAF chooses it from the reference" "${OUTPUT}" "${EXPECTED_MODEL}"

echo "VMAF in the background (starting_quality_metric / finishing_quality_metric)"
mkdir -p "${WORK_DIR}/slowvmafbin"
cat > "${WORK_DIR}/slowvmafbin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
# fake slow ffmpeg: records its niceness, takes 2 s, then writes a VMAF result (or fails)
ps -o ni= -p $$ | tr -d ' ' > nice.txt
sleep 2
if [ -e fail_vmaf ]
then
  exit 3
fi
while [ $# -gt 0 ]
do
  if [ "$1" = "-lavfi" ]
  then
    LOG_PATH="${2#*log_path=}"
    printf '{"pooled_metrics":{"vmaf":{"min":90,"max":99,"mean":96.5}}}\n' > "${LOG_PATH%%:*}"
  fi
  shift
done
EOF
chmod +x "${WORK_DIR}/slowvmafbin/ffmpeg"
VMAF_BG_SETUP='TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; rm -f "$LOG"/*; TARGET_FRAME_COUNT=2; INTER_FRAMES_COUNT=2880; INPUT_FPS=25; VERBOSE=yes'
OUTPUT="$(PATH="${WORK_DIR}/slowvmafbin:${PATH}" run_with_helpers "${VMAF_BG_SETUP}"'; S=$(date +%s%3N); starting_quality_metric m.mkv o.mkv; echo "RETURNED_MS=$(( $(date +%s%3N) - S ))"; if [ $(( $(date +%s%3N) - S )) -lt 1000 ]; then echo RETURNED_FAST; fi; finishing_quality_metric; echo "MEAN=${VMAF_MEAN} PID=[${QUALITY_METRIC_CHECK_PID}] NICE=$(cat nice.txt)"' 2>&1)"
assert_contains "starting returns at once (VMAF keeps running)" "${OUTPUT}" "RETURNED_FAST"
assert_contains "finishing waits and reads the VMAF mean" "${OUTPUT}" "MEAN=96.5 PID=[]"
assert_contains "VMAF runs with lower priority (nice 10)" "${OUTPUT}" "NICE=10"
OUTPUT="$(PATH="${WORK_DIR}/slowvmafbin:${PATH}" run_with_helpers "${VMAF_BG_SETUP}"'; touch fail_vmaf; starting_quality_metric m.mkv o.mkv; finishing_quality_metric; rm -f fail_vmaf; echo "MEAN=${VMAF_MEAN}"' 2>&1)"; STATUS=$?
assert_status   "failed VMAF does not stop the run" 0 "${STATUS}"
assert_contains "failed VMAF is reported with ffmpeg's exit code" "${OUTPUT}" "VMAF check failed with exit code 3"
assert_contains "failed VMAF is recorded as error" "${OUTPUT}" "MEAN=error"
OUTPUT="$(run_with_helpers 'QUALITY_METRIC_CHECK_PID=""; finishing_quality_metric; echo "NOTHING_PENDING=ok"' 2>&1)"
assert_contains "finishing without a started VMAF does nothing" "${OUTPUT}" "NOTHING_PENDING=ok"
# the last chunk's VMAF must end before an unsplit result is renamed
LINE_FINISH="$(grep -n '^finishing_previous_chunk$' "${REPO_ROOT}/interpolation_nncn" | tail -1 | cut -d: -f1)"
LINE_RENAME="$(grep -n 'an unsplit video was processed as chunk 001' "${REPO_ROOT}/interpolation_nncn" | cut -d: -f1)"
if [ -n "${LINE_FINISH}" ] && [ -n "${LINE_RENAME}" ] && [ "${LINE_FINISH}" -lt "${LINE_RENAME}" ]; then pass "last VMAF is waited for before results are renamed"; else fail "last VMAF is waited for before results are renamed"; fi

echo "split points at closed-GOP keyframes (ffprobe replaced by a fake packet list)"
mkdir -p "${WORK_DIR}/splitbin"
cat > "${WORK_DIR}/splitbin/ffprobe" <<'EOF'
#!/usr/bin/env bash
# fake ffprobe: keyframes the decoder decodes (-skip_frame nokey) from keyframes.csv,
# otherwise video packets in decode order (pts_time,flags) from packets.csv
if [[ " $* " == *" -skip_frame "* ]]
then
  if [ -f keyframes.csv ]
  then
    cat keyframes.csv
  else
    grep ",K" packets.csv | cut -d, -f1
  fi
else
  cat packets.csv
fi
EOF
chmod +x "${WORK_DIR}/splitbin/ffprobe"
# keyframes: 56 closed, 60 open (59.9 shown before it), 62 closed; around 122 only open ones
SPLIT_SETUP='TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; SPLIT_TIME_SEC=60
printf "%s\n" 0.000,K__ 0.100,___ N/A,___ 56.000,K__ 56.100,___ 60.000,K__ 59.900,___ 62.000,K__ 62.100,___ 118.000,K__ 117.900,___ 122.000,K__ 121.900,___ 126.000,K__ 125.900,___ 140.000,K__ 139.900,___ 150.000,___ > packets.csv'
OUTPUT="$(PATH="${WORK_DIR}/splitbin:${PATH}" run_with_helpers "${SPLIT_SETUP}"'; choosing_split_points film.mkv; echo "POINTS=${SPLIT_TIMESTAMPS}"' 2>&1)"
assert_contains "the closed-GOP keyframe nearest to 60 s is chosen, not the open one" "${OUTPUT}" "POINTS=62.000s,122.000s"
assert_contains "without a closed-GOP keyframe nearby, the split warns" "${OUTPUT}" "of the split at 122.000s"
OUTPUT="$(PATH="${WORK_DIR}/splitbin:${PATH}" run_with_helpers "${SPLIT_SETUP}"'; printf "%s\n" 0.000,K__ 30.000,___ 95.000,___ > packets.csv; choosing_split_points film.mkv; echo "POINTS=[${SPLIT_TIMESTAMPS}]"' 2>&1)"
assert_contains "no keyframe after 60 s: nothing to split at" "${OUTPUT}" "POINTS=[]"
OUTPUT="$(PATH="${WORK_DIR}/splitbin:${PATH}" run_with_helpers "${SPLIT_SETUP}"'; printf "%s\n" 0.000 56.000 60.000 118.000 122.000 126.000 140.000 > keyframes.csv; choosing_split_points film.mkv; echo "POINTS=${SPLIT_TIMESTAMPS}"; rm keyframes.csv' 2>&1)"
assert_contains "a keyframe flag on a frame the decoder cannot start from is ignored" "${OUTPUT}" "POINTS=56.000s,118.000s"
GUARD_SETUP='WHOLE_MOVIE_NAME_ARRAY=(Film); SPLIT_TIMESTAMPS="62.000s"; SPLIT_PART_START=001; rm -f Film_split_points.txt video_part_minute_*.done'
run_with_helpers "${GUARD_SETUP}"'; RESUME=yes; echo "60.000s" > Film_split_points.txt; checking_split_points_file' > /dev/null 2>&1
assert_status "-r with chunks split at other points stops with 2" 2 $?
run_with_helpers "${GUARD_SETUP}"'; RESUME=no; SPLIT_PART_START=005; echo Film > video_part_minute_001_rife_48_merged.mkv.done; checking_split_points_file' > /dev/null 2>&1
assert_status "-s with chunks of an older version (no points file) stops with 2" 2 $?
OUTPUT="$(run_with_helpers "${GUARD_SETUP}"'; RESUME=yes; echo "62.000s" > Film_split_points.txt; checking_split_points_file; echo "SAME=ok"; RESUME=no; echo Film > video_part_minute_001_rife_48_merged.mkv.done; SPLIT_TIMESTAMPS="70.000s"; checking_split_points_file; echo "SAVED=$(cat Film_split_points.txt)"' 2>&1)"
assert_contains "-r with the same split points continues" "${OUTPUT}" "SAME=ok"
assert_contains "a new run saves its split points" "${OUTPUT}" "SAVED=70.000s"
OUTPUT="$(run_with_helpers "${GUARD_SETUP}"'; RESUME=yes; echo "60.000s" > Film_split_points.txt; checking_split_points_file' 2>&1)"
assert_contains "other split points: the run says to start with -F" "${OUTPUT}" "start the movie again with -F"
run_with_helpers "${GUARD_SETUP}"'; RESUME=yes; printf "Film\nfilm\n" > video_part_minute_001_rife_48_encoded.mkv.done; checking_split_points_file' > /dev/null 2>&1
assert_status "an older version's encoded marker (two lines) is recognized" 2 $?
OUTPUT="$(run_with_helpers "${GUARD_SETUP}"'; RESUME=no; checking_split_points_file; touch -d "2026-01-01 00:00" Film_split_points.txt; checking_split_points_file; echo "MTIME=$(stat -c %Y Film_split_points.txt)"; chmod a-w .; SPLIT_TIMESTAMPS="70.000s"; checking_split_points_file; chmod u+w .; echo "KEPT=$(head -n1 Film_split_points.txt)"; ls Film_split_points.txt.tmp 2>/dev/null || echo "NO_TMP"' 2>&1)"
assert_contains "unchanged split points are not written again" "${OUTPUT}" "MTIME=$(date -d '2026-01-01 00:00' +%s)"
assert_contains "a failed write keeps the previous points file" "${OUTPUT}" "KEPT=62.000s"
assert_contains "a failed write warns" "${OUTPUT}" "the previous one is kept"
assert_contains "a failed write leaves no temporary file" "${OUTPUT}" "NO_TMP"
REUSE_SETUP='WHOLE_MOVIE_NAME_ARRAY=(Film); SPLIT_TIME_SEC=60; FRESH_START=no; RESUME=yes; SPLIT_PART_START=001; rm -f Film_split_points.txt video_part_minute_*.done; echo movie > Film.mkv; touch -d "2026-01-01 00:00" Film.mkv'
OUTPUT="$(run_with_helpers "${REUSE_SETUP}"'; SPLIT_TIMESTAMPS="62.000s,121.500s"; checking_split_points_file; SPLIT_TIMESTAMPS=""; if reusing_split_points Film.mkv; then echo "SAME=${SPLIT_TIMESTAMPS}"; fi; FRESH_START=yes; reusing_split_points Film.mkv || echo "F=scan"; FRESH_START=no; SPLIT_TIME_SEC=30; reusing_split_points Film.mkv || echo "SETTINGS=scan"; SPLIT_TIME_SEC=60; touch Film.mkv; reusing_split_points Film.mkv || echo "TOUCHED=scan"; echo 62.000s > Film_split_points.txt; reusing_split_points Film.mkv || echo "OLD=scan"; RESUME=no; SPLIT_TIMESTAMPS=""; checking_split_points_file; SPLIT_TIMESTAMPS=x; reusing_split_points Film.mkv && echo "NONE=[${SPLIT_TIMESTAMPS}]"; rm -f Film.mkv Film_split_points.txt' 2>&1)"
assert_contains "a resumed run reuses the saved split points of an unchanged input" "${OUTPUT}" "SAME=62.000s,121.500s"
assert_contains "-F chooses the split points again" "${OUTPUT}" "F=scan"
assert_contains "changed split settings choose the split points again" "${OUTPUT}" "SETTINGS=scan"
assert_contains "a changed input (mtime) chooses the split points again" "${OUTPUT}" "TOUCHED=scan"
assert_contains "an older points file without fingerprint chooses the split points again" "${OUTPUT}" "OLD=scan"
assert_contains "a saved 'none' is reused as no split points" "${OUTPUT}" "NONE=[]"
mkdir -p "${WORK_DIR}/bgsplitbin"
cat > "${WORK_DIR}/bgsplitbin/mkvmerge" <<'EOF'
#!/bin/bash
for N in $(seq 1 "${FAKE_CHUNKS:-4}")
do
  F="$(printf 'video_part_minute_%03d.mkv' "${N}")"
  echo "The file '${F}' has been opened for writing."
  echo chunk > "${F}"
  if [ "${N}" -eq "${FAKE_PAUSE_AT:-3}" ]
  then
    sleep "${FAKE_PAUSE:-0}"
  fi
done
exit "${FAKE_STATUS:-0}"
EOF
chmod +x "${WORK_DIR}/bgsplitbin/mkvmerge"
BGSPLIT_SETUP='rm -rf bgsplit; mkdir bgsplit; cd bgsplit || exit 99; SPLIT_TIME_SEC=60; SPLIT_PART_START=001; SPLIT_TIMESTAMPS="60s,120s,180s"; LAST_VIDEO_FRAGMENT_ID=004'
OUTPUT="$(FAKE_PAUSE=3 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT_SETUP}"'; starting_split m.mkv split.log; waiting_for_split_chunk 001; echo "FIRST: DONE=${SPLITTING_DONE} RUNNING=$(ps -p "${SPLITTING_PID}" > /dev/null && echo yes)"; waiting_for_split_chunk 004; echo "LAST: DONE=${SPLITTING_DONE} FILES=$(ls video_part_minute_* | tr "\n" " ")"' 2>&1)"
assert_contains "chunk 001 starts while the split is still running" "${OUTPUT}" "FIRST: DONE=no RUNNING=yes"
assert_contains "the last chunk waits for the end of the split, which is checked" "${OUTPUT}" "LAST: DONE=yes FILES=video_part_minute_001.mkv video_part_minute_002.mkv video_part_minute_003.mkv video_part_minute_004.mkv "
OUTPUT="$(PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT_SETUP}"'; SPLIT_PART_START=003; starting_split m.mkv split.log; waiting_for_split_chunk 003; waiting_for_split_chunk 004; echo "FILES=$(ls video_part_minute_* | tr "\n" " ")"' 2>&1)"
assert_contains "-s: the chunks before it are removed when the split ends" "${OUTPUT}" "FILES=video_part_minute_003.mkv video_part_minute_004.mkv "
OUTPUT="$(FAKE_PAUSE=3 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT_SETUP}"'; for N in 1 2 3 4; do echo stale > video_part_minute_00${N}.mkv; done; starting_split m.mkv split.log; waiting_for_split_chunk 001; echo "WRITTEN=$(grep -c "opened for writing" split.log)"; waiting_for_split_chunk 004' 2>&1)"
assert_contains "chunks of an earlier run do not count as split" "${OUTPUT}" "WRITTEN=3"
BGSPLIT6_SETUP="${BGSPLIT_SETUP}"'; SPLIT_TIMESTAMPS="60s,120s,180s,240s,300s"; LAST_VIDEO_FRAGMENT_ID=006; SPLIT_PART_START=002'
OUTPUT="$(FAKE_CHUNKS=6 FAKE_PAUSE_AT=4 FAKE_PAUSE=3 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT6_SETUP}"'; starting_split m.mkv split.log; waiting_for_split_chunk 002; echo "DURING: DONE=${SPLITTING_DONE} FILES=$(ls video_part_minute_* | tr "\n" " ")"; waiting_for_split_chunk 006' 2>&1)"
assert_contains "-s: a complete chunk before it is removed while the split runs" "${OUTPUT}" "DURING: DONE=no FILES=video_part_minute_002.mkv video_part_minute_003.mkv video_part_minute_004.mkv "
OUTPUT="$(FAKE_CHUNKS=6 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT6_SETUP}"'; starting_split m.mkv split.log; sleep 1; waiting_for_split_chunk 002; echo "AFTER: DONE=${SPLITTING_DONE}"' 2>&1)"
assert_contains "an ended split is checked even when the next chunks exist" "${OUTPUT}" "AFTER: DONE=yes"
OUTPUT="$(FAKE_STATUS=2 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT_SETUP}"'; starting_split m.mkv split.log; waiting_for_split_chunk 004; echo "NOT STOPPED"' 2>&1)"; STATUS=$?
assert_status   "a failed background split stops the run with 1" 1 "${STATUS}"
assert_contains "a failed background split is reported with mkvmerge's exit code" "${OUTPUT}" "failed with exit code"
OUTPUT="$(FAKE_CHUNKS=3 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT_SETUP}"'; starting_split m.mkv split.log; waiting_for_split_chunk 004; echo "NOT STOPPED"' 2>&1)"; STATUS=$?
assert_status   "a split with another number of chunks stops the run with 1" 1 "${STATUS}"
assert_contains "a split with another number of chunks says which" "${OUTPUT}" "the split ended with chunk '003', expected 004"
OUTPUT="$(FAKE_PAUSE=3 PATH="${WORK_DIR}/bgsplitbin:${PATH}" run_with_helpers "${BGSPLIT_SETUP}"'; PART_ENCODING_PID=""; QUALITY_METRIC_CHECK_PID=""; METRICS_SAMPLING_PID=""; starting_split m.mkv split.log; sleep 0.5; waiting_for_chunk_steps; echo "STEPS: RUNNING=$(ps -p "${SPLITTING_PID}" > /dev/null && echo yes)"; waiting_for_split_chunk 004' 2>&1)"
assert_contains "waiting for a chunk's steps does not wait for the background split" "${OUTPUT}" "STEPS: RUNNING=yes"

echo "removing_earlier_results (-F)"
FRESH_SETUP='eval "$(sed -n "/^removing_earlier_results()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; WHOLE_MOVIE_NAME_ARRAY=(My Film); NCNN_METHOD=rife; rm -rf fresh; mkdir fresh; cd fresh || exit 99; for N in 001 002 003; do echo part > video_part_minute_${N}_rife_48_merged.mkv; echo "My Film" > video_part_minute_${N}_rife_48_merged.mkv.done; echo part > video_part_minute_${N}_rife_48_encoded.mkv; printf "My Film\nfilm\n" > video_part_minute_${N}_rife_48_encoded.mkv.done; done; echo Other > video_part_minute_003_rife_48_merged.mkv.done; echo "My Film" > video_part_minute_002_dain_48_merged.mkv.done; echo pts > "My Film_split_points.txt"; echo part > "My Film_rife_48_merged.mkv"; echo "My Film" > "My Film_rife_48_merged.mkv.done"'
OUTPUT="$(run_with_helpers "${FRESH_SETUP}"'; SPLIT_PART_START=001; removing_earlier_results; echo "LEFT: $(ls | tr "\n" " ")"' 2>&1)"
assert_contains "-F removes this movie's parts and markers" "${OUTPUT}" "6 earlier result(s) of My Film removed"
assert_contains "-F keeps markers of other movies and methods, and their parts" "${OUTPUT}" "LEFT: video_part_minute_002_dain_48_merged.mkv.done video_part_minute_003_rife_48_merged.mkv video_part_minute_003_rife_48_merged.mkv.done "
if [[ ${OUTPUT} == *"split_points.txt "* ]]; then fail "-F from chunk 001 removes the split points"; else pass "-F from chunk 001 removes the split points"; fi
OUTPUT="$(run_with_helpers "${FRESH_SETUP}"'; SPLIT_PART_START=002; removing_earlier_results; echo "LEFT: $(ls | tr "\n" " ")"' 2>&1)"
assert_contains "-F -s 002 keeps the chunks before 002 and the split points" "${OUTPUT}" "LEFT: My Film_rife_48_merged.mkv My Film_rife_48_merged.mkv.done My Film_split_points.txt video_part_minute_001_rife_48_encoded.mkv video_part_minute_001_rife_48_encoded.mkv.done video_part_minute_001_rife_48_merged.mkv video_part_minute_001_rife_48_merged.mkv.done video_part_minute_002_dain"
OUTPUT="$(run_with_helpers "${FRESH_SETUP}"'; eval "$(sed -n "/^statistics_row_file()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; echo "My Film" > video_part_minute_002_rife.statistics; SPLIT_PART_START=002; removing_earlier_results; if [ -e video_part_minute_002_rife.statistics ]; then echo "ROW KEPT"; fi' 2>&1)"
if [[ ${OUTPUT} == *"ROW KEPT"* ]]; then fail "-F removes the saved statistics row of a removed chunk"; else pass "-F removes the saved statistics row of a removed chunk"; fi

echo "checking_free_space (before the split)"
# a 10 GiB sparse 4K video of 120 s: rife needs 10 + 16.7 (merged part, 25 % of raw) + 2 GiB
SPACE_SETUP='eval "$(sed -n "/^checking_free_space()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; rm -rf space; mkdir space; cd space || exit 99; truncate -s 10G film.mkv; VIDEO_LENGTH=120; SPLIT_TIME_SEC=60; FREE_SPACE_MERGED_PERCENT=25; FREE_SPACE_MARGIN_GB=2; NCNN_METHOD=rife; FINAL_ENCODING=yes; INTERMEDIATE_CODEC=x264_lossless; ffprobe() { echo "3840,2160,24000/1001,"; }; df() { printf "Avail\n%s\n" "$((20 * 1024 * 1024 * 1024))"; }'
OUTPUT="$(run_with_helpers "${SPACE_SETUP}"'; checking_free_space film.mkv; echo REACHED' 2>&1)"; STATUS=$?
assert_status   "too little free space stops the run before the split" 2 "${STATUS}"
assert_contains "the message says how much is needed and free" "${OUTPUT}" "about 29 GB"
assert_contains "the message names the free space" "${OUTPUT}" "20 GB"
OUTPUT="$(run_with_helpers "${SPACE_SETUP}"'; truncate -s 5G video_part_minute_001.mkv; truncate -s 5G video_part_minute_002.mkv; checking_free_space film.mkv; echo REACHED' 2>&1)"
assert_contains "the chunks of an earlier run count as free (they are overwritten)" "${OUTPUT}" "REACHED"
OUTPUT="$(run_with_helpers "${SPACE_SETUP}"'; NCNN_METHOD=none; checking_free_space film.mkv; echo REACHED' 2>&1)"
assert_contains "-N none needs no lossless merged part" "${OUTPUT}" "REACHED"
OUTPUT="$(run_with_helpers "${SPACE_SETUP}"'; INTERMEDIATE_CODEC=x264_crf10; checking_free_space film.mkv; echo REACHED' 2>&1)"
assert_contains "a crf10 intermediate codec needs about 12x less for its merged part" "${OUTPUT}" "REACHED"
OUTPUT="$(run_with_helpers "${SPACE_SETUP}"'; FINAL_ENCODING=no; truncate -s 10G video_part_minute_001.mkv; checking_free_space film.mkv' 2>&1)"
assert_contains "without -E every merged part is kept, so all are allowed for" "${OUTPUT}" "3 merged parts (all kept without -E)"

echo "estimated finish of the run after each chunk (Planned 11)"
ESTIMATE_SETUP='eval "$(sed -n "/^estimating_finish()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; LAST_VIDEO_FRAGMENT_ID=010; ESTIMATE_CHUNKS_DONE=1'
OUTPUT="$(run_with_helpers "${ESTIMATE_SETUP}"'; ESTIMATE_START_EPOCH=$(($(date +%s) - 600)); estimating_finish 002' 2>&1)"
assert_contains "the average of this run's chunks times the chunks left" "${OUTPUT}" "chunk 002 of 010 done, about 5 min 0 s per chunk (2 in this run): estimated finish "
assert_contains "and how long until then" "${OUTPUT}" "(in 40 min)"
OUTPUT="$(run_with_helpers "${ESTIMATE_SETUP}"'; ESTIMATE_START_EPOCH=$(($(date +%s) - 1800)); estimating_finish 002' 2>&1)"
assert_contains "hours above an hour" "${OUTPUT}" "(in 2 h 0 min)"
OUTPUT="$(run_with_helpers "${ESTIMATE_SETUP}"'; ESTIMATE_START_EPOCH=$(($(date +%s) - 600)); estimating_finish 010; echo "END ${ESTIMATE_CHUNKS_DONE}"' 2>&1)"
assert_not_contains "nothing after the last chunk" "${OUTPUT}" "estimated finish"
echo "free space at the destination before the join (README Planned 10)"
DEST_SETUP='eval "$(sed -n "/^checking_destination_space()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; rm -rf dest; mkdir -p dest/ready; cd dest || exit 99; FINAL_VIDEO_FILE="$PWD/ready/Film.mkv"; VIDEO_LENGTH=1000; FREE_SPACE_MARGIN_GB=2; truncate -s 6G p1.mkv; truncate -s 4G p2.mkv; printf "%s" "{\"tracks\":[{\"id\":0,\"type\":\"video\",\"properties\":{\"tag_number_of_bytes\":\"99999999999\"}},{\"id\":1,\"type\":\"audio\",\"properties\":{\"tag_number_of_bytes\":\"4294967296\"}},{\"id\":3,\"type\":\"subtitles\",\"properties\":{}}]}" > tracks.json; df() { printf "Avail\n%s\n" "${DEST_FREE}"; }'
OUTPUT="$(run_with_helpers "${DEST_SETUP}"'; DEST_FREE=$((20 * 1024 * 1024 * 1024)); checking_destination_space tracks.json source.mkv "1,3" p1.mkv p2.mkv; echo REACHED' 2>&1)"
assert_contains "enough space: the join goes on" "${OUTPUT}" "REACHED"
assert_contains "the parts, the source tracks (tagged, untagged at 1 MB/s; video not counted) and the margin are counted" "${OUTPUT}" "about 16 GB needed, 20 GB free (10 GB encoded parts, 4 GB audio and subtitles of the source, 1 of them of unknown size, counted at 1 MB/s, 2 GB margin)"
OUTPUT="$(run_with_helpers "${DEST_SETUP}"'; DEST_FREE=$((15 * 1024 * 1024 * 1024)); checking_destination_space tracks.json source.mkv "1,3" p1.mkv p2.mkv; echo REACHED' 2>&1)"; STATUS=$?
assert_status   "too little space stops before the join" 1 "${STATUS}"
assert_contains "and says the parts are kept and the same command joins them" "${OUTPUT}" "The encoded parts are kept: free some space there (or set DESTINATION_DIR) and run the same command again: with every part encoded it only joins them, without a split"
OUTPUT="$(run_with_helpers "${DEST_SETUP}"'; DEST_FREE=$((13 * 1024 * 1024 * 1024)); checking_destination_space tracks.json source.mkv ",1" p1.mkv p2.mkv; echo REACHED' 2>&1)"
assert_contains "no subtitles or no audio (an empty ID) is fine" "${OUTPUT}" "about 16 GB needed, 13 GB free (10 GB encoded parts, 4 GB audio"
ESTIMATE_SETUP='printf "%s" "{\"tracks\":[{\"id\":1,\"type\":\"audio\",\"properties\":{\"codec_id\":\"A_AC3\"}},{\"id\":2,\"type\":\"subtitles\",\"properties\":{\"codec_id\":\"S_TEXT/UTF8\"}},{\"id\":4,\"type\":\"audio\",\"properties\":{\"codec_id\":\"A_AAC\"}},{\"id\":5,\"type\":\"subtitles\",\"properties\":{\"codec_id\":\"S_HDMV/PGS\"}},{\"id\":6,\"type\":\"audio\",\"properties\":{\"codec_id\":\"A_TRUEHD\"}}]}" > estimate.json; ffprobe() { if [[ "$*" == *"-select_streams 1 "*source.mkv ]]; then echo 384000; fi; }'
OUTPUT="$(run_with_helpers "${DEST_SETUP}; ${ESTIMATE_SETUP}"'; DEST_FREE=$((13 * 1024 * 1024 * 1024)); checking_destination_space estimate.json source.mkv "1,2" p1.mkv p2.mkv; echo REACHED' 2>&1)"
assert_contains "untagged AC3 audio and text subtitles are estimated, not counted at 1 MB/s (BACKLOG S55)" "${OUTPUT}" "REACHED"
assert_contains "and the message says so" "${OUTPUT}" "about 12 GB needed, 13 GB free (10 GB encoded parts, 0 GB audio and subtitles of the source, 2 of them without a size tag, estimated from bit rate or codec, 2 GB margin)"
OUTPUT="$(run_with_helpers "${DEST_SETUP}; ${ESTIMATE_SETUP}"'; DEST_FREE=$((20 * 1024 * 1024 * 1024)); checking_destination_space estimate.json source.mkv "1,2,4,5,6" p1.mkv p2.mkv' 2>&1)"
assert_contains "lossy audio and image subtitles by codec, lossless audio still at 1 MB/s" "${OUTPUT}" "about 13 GB needed, 20 GB free (10 GB encoded parts, 1 GB audio and subtitles of the source, 4 of them without a size tag, estimated from bit rate or codec, 1 of them of unknown size, counted at 1 MB/s, 2 GB margin)"
if grep -B1 '^  local JOIN_ARGUMENTS=' "${REPO_ROOT}/interpolation_nncn" | grep -q '^  checking_destination_space '; then pass "the join checks the destination right before mkvmerge"; else fail "the join checks the destination right before mkvmerge"; fi

echo "a rerun with every chunk encoded only joins (BACKLOG S51)"
ALLENC_SETUP='for FUNC in all_chunks_encoded encoded_part_codec; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; done; rm -rf allenc; mkdir allenc; cd allenc || exit 99; WHOLE_MOVIE_NAME_ARRAY=("My Film"); NCNN_METHOD=rife; VIDEO_CODEC=av1; for C in 001 002 003; do printf "My Film\nfilm\n" > video_part_minute_${C}_rife_48_encoded.mkv.done; echo data > video_part_minute_${C}_rife_48_encoded.mkv; done'
OUTPUT="$(run_with_helpers "${ALLENC_SETUP}"'; all_chunks_encoded 003 && echo ALL' 2>&1)"
assert_contains "every chunk encoded for this movie: only the join" "${OUTPUT}" "ALL"
OUTPUT="$(run_with_helpers "${ALLENC_SETUP}"'; all_chunks_encoded 004 || echo NOT' 2>&1)"
assert_contains "a missing last chunk: split as before" "${OUTPUT}" "NOT"
OUTPUT="$(run_with_helpers "${ALLENC_SETUP}"'; : > video_part_minute_002_rife_48_encoded.mkv; all_chunks_encoded 003 || echo NOT' 2>&1)"
assert_contains "an empty part in the middle: split as before" "${OUTPUT}" "NOT"
OUTPUT="$(run_with_helpers "${ALLENC_SETUP}"'; echo Other > video_part_minute_002_rife_48_encoded.mkv.done; all_chunks_encoded 003 || echo NOT' 2>&1)"
assert_contains "a part of another movie: split as before" "${OUTPUT}" "NOT"
OUTPUT="$(run_with_helpers "${ALLENC_SETUP}"'; printf "My Film\nfilm\nx265\n" > video_part_minute_003_rife_48_encoded.mkv.done; all_chunks_encoded 003 || echo NOT' 2>&1)"
assert_contains "a part of another encoder: split as before (it is encoded again)" "${OUTPUT}" "NOT"
MAIN_FLOW="$(sed -n '/^checking_split_points_file$/,/^  starting_split /p' "${REPO_ROOT}/interpolation_nncn")"
if grep -q 'all_chunks_encoded "${LAST_VIDEO_FRAGMENT_ID}"' <<< "${MAIN_FLOW}" && [ "$(grep -n 'all_chunks_encoded "' <<< "${MAIN_FLOW}" | cut -d: -f1)" -lt "$(grep -n '^  checking_free_space ' <<< "${MAIN_FLOW}" | cut -d: -f1)" ]; then pass "the check comes before the free space check and the split"; else fail "the check comes before the free space check and the split"; fi
if grep -q 'JOIN_ONLY} == no ]]$' <<< "$(grep -B0 'WHOLE_VIDEO_IN_ONE_CHUNK} == no ]] && \[\[ ${JOIN_ONLY}' <<< "${MAIN_FLOW}")"; then pass "a join-only run starts no split"; else fail "a join-only run starts no split"; fi

echo "checking_working_directory and the run lock (one run per directory, S37/S48)"
WORKDIR_SETUP='for FUNC in checking_working_directory taking_run_lock releasing_run_lock; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; done; RUN_LOCK_FILE=.interpolation_nncn.lock; rm -rf wdir; mkdir wdir; cd wdir || exit 99; printf "My Film\nfilm\n" > video_part_minute_001_rife_48_encoded.mkv.done; echo "My Film" > video_part_minute_002_rife_48_merged.mkv.done'
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; checking_working_directory "My Film"; echo REACHED' 2>&1)"
assert_contains "the movie's own parts do not stop it (resume)" "${OUTPUT}" "REACHED"
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; echo Other > video_part_minute_003_rife_48_encoded.mkv.done; echo Third > video_part_minute_004_rife_48_encoded.mkv.done; echo Other > video_part_minute_005_rife_48_merged.mkv.done; checking_working_directory "My Film"; echo REACHED' 2>&1)"; STATUS=$?
assert_status   "finished parts of another movie stop the run" 2 "${STATUS}"
assert_contains "the other movies and their part count are named" "${OUTPUT}" "3 finished part(s) of another movie in ${WORK_DIR}/wdir: Other; Third"
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; printf "%s\n" 4242 "Other Film" > .interpolation_nncn.lock; flock .interpolation_nncn.lock sleep 30 & sleep 0.2; checking_working_directory "My Film"; echo REACHED' 2>&1)"; STATUS=$?
assert_status   "a second run in a directory where a run holds the lock stops" 2 "${STATUS}"
assert_contains "the working run is named with its PID" "${OUTPUT}" "another run is working in ${WORK_DIR}/wdir: Other Film (PID 4242)"
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; : > .interpolation_nncn.lock; flock .interpolation_nncn.lock sleep 30 & sleep 0.2; checking_working_directory "My Film"; echo REACHED' 2>&1)"; STATUS=$?
assert_status   "an emptied lock still held by leftover programs of an ended run stops (BACKLOG S53)" 2 "${STATUS}"
assert_contains "and says so, not \"(PID )\"" "${OUTPUT}" "a run that ended in ${WORK_DIR}/wdir left programs that still hold its lock; wait a moment, or find and stop them: fuser -v .interpolation_nncn.lock"
if grep -B6 '^  metrics_sampling "' "${REPO_ROOT}/interpolation_nncn" | grep -q 'exec {RUN_LOCK_FD}>&-'; then pass "the metrics sampler does not keep the run lock (BACKLOG S53)"; else fail "the metrics sampler does not keep the run lock (BACKLOG S53)"; fi
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; printf "%s\n" "$$" "Other Film" > .interpolation_nncn.lock; checking_working_directory "My Film"; echo REACHED' 2>&1)"
assert_contains "the lock file of a stopped run (not locked any more) is ignored" "${OUTPUT}" "REACHED"
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; taking_run_lock "My Film"; echo "LOCK: $(tr "\n" "|" < .interpolation_nncn.lock)"; bash -c "flock -n .interpolation_nncn.lock true" || echo HELD; releasing_run_lock; bash -c "flock -n .interpolation_nncn.lock true" && echo FREED; if [ ! -s .interpolation_nncn.lock ]; then echo EMPTIED; fi' 2>&1)"
assert_contains "the lock holds the run's PID and movie" "${OUTPUT}" "|My Film|"
assert_contains "the lock is held for other processes during the run" "${OUTPUT}" "HELD"
assert_contains "the run frees and empties its lock at the exit" "${OUTPUT}" "FREED"
assert_contains "the emptied lock file stays" "${OUTPUT}" "EMPTIED"
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; printf "%s\n" 4242 "Other Film" > .interpolation_nncn.lock; flock .interpolation_nncn.lock sleep 30 & sleep 0.2; taking_run_lock "My Film"; echo REACHED' 2>&1)"; STATUS=$?
assert_status   "a run cannot take a lock another run holds (two starts at the same moment)" 2 "${STATUS}"
assert_contains "and the other run is named" "${OUTPUT}" "Other Film (PID 4242)"
OUTPUT="$(run_with_helpers "${WORKDIR_SETUP}"'; ( taking_run_lock "My Film"; exec sleep 0.1 ); bash -c "flock -n .interpolation_nncn.lock true" && echo FREED_BY_KERNEL' 2>&1)"
assert_contains "the kernel frees the lock of a run that ended without releasing it" "${OUTPUT}" "FREED_BY_KERNEL"

echo "statistics row of a chunk finished by a stopped run (saved, written by the next run)"
ROW_SETUP='for FUNC in statistics_row_file saving_statistics_row loading_statistics_row writing_saved_statistics_row finishing_previous_chunk stopping_after_failed_encode; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn" "'"${REPO_ROOT}"'/.config")"; done; compressing_logs() { :; }; WHOLE_MOVIE_NAME_ARRAY=(S2E1); NCNN_METHOD=rife; FINAL_ENCODING=no; QUALITY_CHECK=no; rm -rf rows; mkdir rows; cd rows || exit 99; TMP=.; LOG=.; : > statistics.txt; PENDING_CHUNK_ID=020; PENDING_STATISTICS_BEFORE_VMAF="020~1~2~3~4~5"; PENDING_STATISTICS_SPACE="9~10"; PENDING_PART_RUNTIME=400; PENDING_STATISTICS_GPUS="2 (redone 1x)"; saving_statistics_row; PENDING_CHUNK_ID=""; PENDING_STATISTICS_ROW=no'
OUTPUT="$(run_with_helpers "${ROW_SETUP}"'; PENDING_CHUNK_ID=019; PENDING_STATISTICS_BEFORE_VMAF="019~1~1~1~1~1"; PENDING_STATISTICS_SPACE="8~8"; PENDING_PART_RUNTIME=300; PENDING_STATISTICS_GPUS="1,2"; PENDING_STATISTICS_ROW=yes; writing_saved_statistics_row 020; echo "ROWS: $(tr "\n" " " < statistics.txt)"; echo "LEFT: $(ls | tr "\n" " ")"' 2>&1)"
assert_contains "a skipped chunk's saved row is written after the pending row before it, both intact (with the GPUs)" "${OUTPUT}" "ROWS: 019~1~1~1~1~1~0~0~8~8~~300~1,2 020~1~2~3~4~5~0~0~9~10~~400~2 (redone 1x) "
assert_contains "the saved row is removed once written" "${OUTPUT}" "LEFT: statistics.txt "
OUTPUT="$(run_with_helpers "${ROW_SETUP}"'; FINAL_ENCODING=yes; finishing_part_encoding() { ENCODING_RUNTIME=77; }; PENDING_CHUNK_ID=020; PENDING_STATISTICS_ROW=no; loading_statistics_row 020; finishing_previous_chunk; echo "ROWS: $(tr "\n" " " < statistics.txt)"' 2>&1)"
assert_contains "-E: a resumed chunk's saved row gets the new encode time" "${OUTPUT}" "ROWS: 020~1~2~3~4~5~77~0~9~10~~400~2 (redone 1x) "
OUTPUT="$(run_with_helpers "${ROW_SETUP}"'; printf "S2E1\n021~1~2~3~4~5\n9~10\n500\n" > video_part_minute_021_rife.statistics; PENDING_STATISTICS_GPUS="1,2"; PENDING_CHUNK_ID=021; loading_statistics_row 021; finishing_previous_chunk; echo "ROWS: $(tr "\n" " " < statistics.txt)"' 2>&1)"
assert_contains "a row saved before the gpus column gets an empty gpus cell" "${OUTPUT}" "ROWS: 021~1~2~3~4~5~0~0~9~10~~500~ "
OUTPUT="$(run_with_helpers "${ROW_SETUP}"'; WHOLE_MOVIE_NAME_ARRAY=(Other); writing_saved_statistics_row 020; echo "ROWS: [$(cat statistics.txt)]"; echo "LEFT: $(ls | tr "\n" " ")"' 2>&1)"
assert_contains "a saved row of another movie is not written" "${OUTPUT}" "ROWS: []"
assert_contains "a saved row of another movie is kept" "${OUTPUT}" "LEFT: statistics.txt video_part_minute_020_rife.statistics "

echo "lost GPU: detection, card identification, probing, continuing on the cards which work"
OUTPUT="$(run_with_helpers 'printf "0.png 1.png -> 2.png done\nvkQueueSubmit failed -4\n" > lost.log; printf "decode image x.png failed\n" > other.log; ncnn_gpu_lost lost.log && echo "LOST: yes"; ncnn_gpu_lost other.log || echo "OTHER: no"; ncnn_gpu_lost missing.log || echo "MISSING: no"' 2>&1)"
assert_contains "vk... failed -4 in the NCNN log is a lost GPU" "${OUTPUT}" "LOST: yes"
assert_contains "another NCNN failure is not a lost GPU" "${OUTPUT}" "OTHER: no"
assert_contains "no NCNN log is not a lost GPU" "${OUTPUT}" "MISSING: no"
OUTPUT="$(run_with_helpers 'NCNN_STALL_SEC=60; echo "a" > n.log; ncnn_stalled n.log || echo "FIRST: no"; NCNN_PROGRESS_EPOCH=$(( $(date +%s) - 61 )); ncnn_stalled n.log && echo "STILL: yes ${NCNN_STALLED}"; NCNN_STALLED=no; NCNN_PROGRESS_EPOCH=$(( $(date +%s) - 61 )); echo "b" >> n.log; ncnn_stalled n.log || echo "GROWN: no"; NCNN_PROGRESS_EPOCH=$(( $(date +%s) - 61 )); NCNN_PAUSED=yes; ncnn_stalled n.log || echo "PAUSED: no"; NCNN_PAUSED=no; ncnn_stalled n.log || echo "RESUMED: no ${NCNN_STALLED}"' 2>&1)"
assert_contains "the first check only starts the clock" "${OUTPUT}" "FIRST: no"
assert_contains "an NCNN log not grown for NCNN_STALL_SEC is a stall" "${OUTPUT}" "STILL: yes yes"
assert_contains "a grown NCNN log is progress, not a stall" "${OUTPUT}" "GROWN: no"
assert_contains "NCNN paused by the throttling is not a stall" "${OUTPUT}" "PAUSED: no"
assert_contains "after a pause the clock starts again" "${OUTPUT}" "RESUMED: no no"
OUTPUT="$(run_with_helpers 'sleep() { :; }; kill() { [ "$1" = "-0" ] || [ "$1" = "-CONT" ]; }; NCNN_BACKGROUND_PROCESS_PID=99999; stopping_ncnn_after_gpu_loss; echo "NOT REACHED"' 2>&1)"; STATUS=$?
assert_status "NCNN which outlives SIGKILL (stuck in the driver) stops the run" 1 "${STATUS}"
assert_contains "NCNN stuck in the driver says a reboot is needed" "${OUTPUT}" "a reboot is needed"
OUTPUT="$(run_with_helpers 'NCNN_GPUS_CONFIGURED=1,2; NCNN_THREADS_CONFIGURED=6:2,3:8; echo "A=$(ncnn_threads_for 1,2) B=$(ncnn_threads_for 2) C=$(ncnn_threads_for 1)"; NCNN_THREADS_CONFIGURED=4:2:4; echo "D=$(ncnn_threads_for 2)"' 2>&1)"
assert_contains "-j keeps the proc value of each GPU left (one value per GPU)" "${OUTPUT}" "A=6:2,3:8 B=6:3:8 C=6:2:8"
assert_contains "-j with a single proc value is kept as it is" "${OUTPUT}" "D=4:2:4"

echo "encode and VMAF kept off NCNN's cores"
mkdir -p "${WORK_DIR}/cpubin"
# 6 cores with SMT and core numbers with gaps (core 2 is numbered 8): CPU n and n+6 share a core
printf '#!/usr/bin/env bash\nprintf "# CPU,Core\\n0,0\\n1,1\\n2,8\\n3,9\\n4,10\\n5,11\\n6,0\\n7,1\\n8,8\\n9,9\\n10,10\\n11,11\\n"\n' > "${WORK_DIR}/cpubin/lscpu"
printf '#!/usr/bin/env bash\n:\n' > "${WORK_DIR}/cpubin/taskset"
chmod +x "${WORK_DIR}/cpubin/lscpu" "${WORK_DIR}/cpubin/taskset"
OUTPUT="$(PATH="${WORK_DIR}/cpubin:${PATH}" run_with_helpers 'echo "DEFAULT=[${ENCODE_PINNING[*]}]"; NCNN_FREE_CORES=2; echo "TWO=[$(encode_cpus_listing)]"; NCNN_FREE_CORES=3; echo "THREE=[$(encode_cpus_listing)]"; NCNN_FREE_CORES=0; echo "OFF=[$(encode_cpus_listing)]"' 2>&1)"
assert_contains "too few cores for the default 4 (6 < 2 x 4): no pinning" "${OUTPUT}" "DEFAULT=[]"
assert_contains "both threads of the first cores are left to NCNN, core numbers with gaps" "${OUTPUT}" "TWO=[2,3,4,5,8,9,10,11]"
assert_contains "exactly twice as many cores still pins" "${OUTPUT}" "THREE=[3,4,5,9,10,11]"
assert_contains "NCNN_FREE_CORES=0 turns pinning off" "${OUTPUT}" "OFF=[]"
OUTPUT="$(PATH="${WORK_DIR}/cpubin:${PATH}" NCNN_FREE_CORES=2 run_with_helpers 'echo "PIN=[${ENCODE_PINNING[*]}]"' 2>&1)"
assert_contains "NCNN_FREE_CORES from the environment sets taskset for the encode" "${OUTPUT}" "PIN=[taskset -c 2,3,4,5,8,9,10,11]"
mkdir -p "${WORK_DIR}/gpubin"
cat > "${WORK_DIR}/gpubin/vulkaninfo" <<'EOF'
#!/usr/bin/env bash
printf 'GPU0:\n\tdeviceUUID         = 00000000-0400-0000-0000-000000000000\nGPU1:\n\tdeviceUUID         = 00000000-0400-0000-0000-000000000000\nGPU2:\n\tdeviceUUID         = 00000000-0600-0000-0000-000000000000\n'
EOF
cat > "${WORK_DIR}/gpubin/journalctl" <<'EOF'
#!/usr/bin/env bash
printf 'Nov 15 10:13:50 rig2 kernel: amdgpu 0000:04:00.0: ring comp_1.0.1 timeout, signaled seq=503253, emitted seq=503254\nNov 15 10:13:51 rig2 kernel: amdgpu 0000:04:00.0: GPU reset begin!\n'
EOF
# fake NCNN: FAKE_NCNN=ok makes a frame, fail logs a lost device, hang sleeps past the probe timeout
cat > "${WORK_DIR}/gpubin/rife-ncnn-vulkan" <<'EOF'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do if [ "$1" = -o ]; then OUT="$2"; fi; shift; done
case "${FAKE_NCNN}" in
  ok) touch "${OUT}/00000001.png" ;;
  fail) echo "vkQueueSubmit failed -4"; touch "${OUT}/00000001.png" ;;
  hang) sleep 10 ;;
esac
EOF
chmod +x "${WORK_DIR}/gpubin/"*
OUTPUT="$(PATH="${WORK_DIR}/gpubin:${PATH}" run_with_helpers 'NCNN_GPUS=1,2; echo "PCI: $(gpu_pci_addresses | tr "\n" " ")"; echo "HUNG: [$(hung_gpus_from_kernel "2026-11-15 10:00" | tr "\n" " ")]"; NCNN_GPUS=2; echo "HUNG2: [$(hung_gpus_from_kernel "2026-11-15 10:00" | tr "\n" " ")]"' 2>&1)"
assert_contains "the PCI bus of each Vulkan device comes from its UUID" "${OUTPUT}" "PCI: 0 04 1 04 2 06 "
assert_contains "a ring timeout in the kernel log names the GPU NCNN used on that card" "${OUTPUT}" "HUNG: [1 ]"
assert_contains "a hung card NCNN does not use is not named" "${OUTPUT}" "HUNG2: []"
if [[ ${HAVE_FFMPEG} == yes ]]
then
  PROBE_SETUP='NCNN_METHOD=rife; rm -rf probe; mkdir -p probe/gpu_probe/in; cd probe || exit 99; TMP=$PWD; LOG=$PWD; touch gpu_probe/in/00000001.png gpu_probe/in/00000002.png'
  OUTPUT="$(PATH="${WORK_DIR}/gpubin:${PATH}" run_with_helpers "${PROBE_SETUP}"'; FAKE_NCNN=ok probing_gpu 2 && echo "OK: pass"; FAKE_NCNN=fail probing_gpu 2 || echo "FAIL: fail"; START=$SECONDS; GPU_PROBE_TIMEOUT_SEC=1 FAKE_NCNN=hang probing_gpu 2 || echo "HANG: fail after $((SECONDS - START))s"' 2>&1)"
  assert_contains "a GPU making the test frames passes its probe" "${OUTPUT}" "OK: pass"
  assert_contains "a GPU reporting a failure fails its probe" "${OUTPUT}" "FAIL: fail"
  assert_contains "a hanging GPU fails its probe after the timeout" "${OUTPUT}" "HANG: fail after 1s"
else
  echo "  skipped: probing_gpu (needs the real ffmpeg and ffprobe, not installed)"
fi
LOSS_SETUP='for FUNC in using_working_gpus losing_gpu handling_lost_gpu gpu_retry_wait retrying_lost_gpus; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn" "'"${REPO_ROOT}"'/.config")"; done; LOST_GPUS=(); declare -A GPU_LOST_AT_CHUNK; declare -A GPU_LOSS_COUNT; NCNN_GPUS_CONFIGURED=1,2; NCNN_THREADS_CONFIGURED=6:2,3:8; NCNN_GPUS=1,2; NCNN_THREADS=6:2,3:8; GPU_RETRY_AFTER_CHUNKS=2; GPU_RETRY_MAX_CHUNKS=8; GPU_MAX_LOSSES=2; LOG=.; hung_gpus_from_kernel() { echo 1; }; probing_gpu() { [[ " ${PROBE_FAILS} " != *" $1 "* ]]; }'
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; handling_lost_gpu 003 "2026-11-15 10:00"; echo "NOW: ${NCNN_GPUS} -j ${NCNN_THREADS} LOST: ${LOST_GPUS[*]}"' 2>&1)"
assert_contains "the GPU the kernel named is left out, the chunk goes on on the other" "${OUTPUT}" "NOW: 2 -j 6:3:8 LOST: 1"
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; hung_gpus_from_kernel() { :; }; PROBE_FAILS=2; handling_lost_gpu 003 x; echo "NOW: ${NCNN_GPUS} LOST: ${LOST_GPUS[*]}"' 2>&1)"
assert_contains "without a kernel report, the GPU failing its probe is left out" "${OUTPUT}" "NOW: 1 LOST: 2"
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; hung_gpus_from_kernel() { :; }; handling_lost_gpu 003 x; echo "NOW: ${NCNN_GPUS} LOST: [${LOST_GPUS[*]}]"' 2>&1)"
assert_contains "when no GPU can be named, the chunk is done again on all of them" "${OUTPUT}" "NOW: 1,2 LOST: []"
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; PROBE_FAILS=2; handling_lost_gpu 003 x; echo "NOT REACHED"' 2>&1)"; STATUS=$?
assert_status "no GPU left which works stops the run" 1 "${STATUS}"
assert_contains "no GPU left which works says so" "${OUTPUT}" "no GPU left which works"
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; handling_lost_gpu 003 x > /dev/null; PROBE_FAILS=""; retrying_lost_gpus 004; echo "004: ${NCNN_GPUS}"; retrying_lost_gpus 005; echo "005: ${NCNN_GPUS} -j ${NCNN_THREADS} LOST: [${LOST_GPUS[*]}]"' 2>&1)"
assert_contains "a lost GPU is not probed before GPU_RETRY_AFTER_CHUNKS chunks" "${OUTPUT}" "004: 2"
assert_contains "a lost GPU passing its probe later is used again, with its -j" "${OUTPUT}" "005: 1,2 -j 6:2,3:8 LOST: []"
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; PROBE_FAILS=1; handling_lost_gpu 003 x > /dev/null; retrying_lost_gpus 005; echo "005: ${NCNN_GPUS} AT: ${GPU_LOST_AT_CHUNK[1]}"; PROBE_FAILS=""; retrying_lost_gpus 008; echo "008: ${NCNN_GPUS}"; retrying_lost_gpus 009; echo "009: ${NCNN_GPUS}"' 2>&1)"
assert_contains "a lost GPU still failing its probe waits twice as long" "${OUTPUT}" "005: 2 AT: 005"
assert_contains "after a failed probe, the GPU is not probed before the doubled wait" "${OUTPUT}" "008: 2"
assert_contains "a GPU lost again is used again after the doubled wait, not left out for good" "${OUTPUT}" "009: 1,2"
OUTPUT="$(run_with_helpers "${LOSS_SETUP}"'; for N in 1 2 3 4 9; do GPU_LOSS_COUNT[1]=${N}; echo -n "${N}:$(gpu_retry_wait 1) "; done' 2>&1)"
assert_contains "the wait doubles with each loss, up to GPU_RETRY_MAX_CHUNKS" "${OUTPUT}" "1:2 2:4 3:8 4:8 9:8"

echo "-S starts a systemd service (sudo, systemd-run and id replaced by fakes)"
mkdir -p "${WORK_DIR}/servicebin"
cat > "${WORK_DIR}/servicebin/sudo" <<'EOF'
#!/usr/bin/env bash
# fake sudo: -n true works only with sudo_nopasswd; -v fails with sudo_denied (and is recorded);
# other commands run as given (and are recorded)
if [ "$1" = "-n" ] && [ "$2" = "true" ]
then
  [ -e sudo_nopasswd ]
  exit
fi
if [ "$1" = "-v" ]
then
  echo "sudo -v" >> sudo_v_calls.txt
  if [ -e sudo_denied ]
  then
    exit 1
  fi
  exit 0
fi
echo sudo >> service_args.txt
exec "$@"
EOF
cat > "${WORK_DIR}/servicebin/systemd-run" <<'EOF'
#!/usr/bin/env bash
# fake systemd-run: records its arguments, one per line
printf '%s\n' "$@" >> service_args.txt
EOF
cat > "${WORK_DIR}/servicebin/id" <<'EOF'
#!/usr/bin/env bash
echo "${FAKE_UID:-1000}"
EOF
chmod +x "${WORK_DIR}/servicebin/"*
SERVICE_SETUP='for FUNC in starting_as_service checking_working_directory; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; done; RUN_LOCK_FILE=.interpolation_nncn.lock; rm -rf svc; mkdir svc; cd svc || exit 99; FILE_NAME="Smokin'"'"' Aces (2006).mkv"; CURRENT_TIMESTAMP=2026.11.02-16.50.33; LOG=/var/log-x; SCRIPT=/repo/interpolation_nncn; ORIGINAL_ARGUMENTS=(-i "${FILE_NAME}" -E -g -S); MEMORY_HIGH=""; SCRIPTS_HOME=/repo; mkdir "a\"b"; ln -s "a\"b" varlink; VAR="${PWD}/varlink"; VAR_OUT=/vo; python_venv_preparing() { echo "VENV: $*"; }'
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; MEMORY_HIGH=20G; FINAL_ENCODING=yes; INTERMEDIATE_CODEC=x264_crf10; DESTINATION_DIR="/media/my ready"; trap '"'"'echo "STATUS=$?"; echo "ARGS: $(tr "\n" "|" < service_args.txt)"'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S exits 0 once the service is started" "${OUTPUT}" "STATUS=0"
assert_contains "-S starts it through sudo, as the calling user, in the current directory" "${OUTPUT}" "ARGS: sudo|--quiet|--collect|--unit=interpolation-Smokin_Aces_2006_-2026.11.02-16.50.33|--description=interpolation_nncn: Smokin' Aces (2006).mkv|--uid=1000|--gid=1000|--working-directory=${WORK_DIR}/svc|"
assert_contains "-S: systemctl stop sends SIGINT, as Ctrl+C (the cleanup runs)" "${OUTPUT}" "|-p|KillSignal=SIGINT|-p|TimeoutStopSec=120|-p|IgnoreSIGPIPE=no|-p|MemoryMax=75%|-p|MemoryHigh=20G|"
assert_contains "-S hardens the service (no privileges, no network)" "${OUTPUT}" "|-p|NoNewPrivileges=yes|"
assert_contains "-S drops all capabilities and maps only the user" "${OUTPUT}" "|-p|CapabilityBoundingSet=|-p|PrivateUsers=yes|"
assert_contains "-S: the service has no network" "${OUTPUT}" "|-p|PrivateNetwork=yes|"
assert_contains "-S: the working directory, -o (symlink resolved), -O and the destination of -E are writable, quoted" "${OUTPUT}" "|-p|ReadWritePaths=\"-${WORK_DIR}/svc\"|-p|ReadWritePaths=\"-${WORK_DIR}/svc/a\\\"b\"|-p|ReadWritePaths=\"-/vo\"|-p|ReadWritePaths=\"-${HOME}/.cache\"|-p|ReadWritePaths=\"-/media/my ready\"|"
assert_contains "-S prepares the report's Python environment before (the service has no network)" "${OUTPUT}" "VENV: /repo/.venv xlsxwriter"
assert_contains "-S: the service gets the launcher's timestamp and the same arguments" "${OUTPUT}" "|--setenv=INTERPOLATION_NNCN_SERVICE=yes|--setenv=SERVICE_RUN_TIMESTAMP=2026.11.02-16.50.33|/usr/bin/env|bash|/repo/interpolation_nncn|-i|Smokin' Aces (2006).mkv|-E|-g|-S|"
assert_contains "-S passes the settings read from the environment to the service" "${OUTPUT}" "|--setenv=INTERMEDIATE_CODEC=x264_crf10|"
assert_contains "-S passes DESTINATION_DIR when it is set (spaces kept)" "${OUTPUT}" "|--setenv=DESTINATION_DIR=/media/my ready|"
assert_contains "-S prints the log of the service" "${OUTPUT}" "/var/log-x/interpolation_nncn_silent_2026.11.02-16.50.33.log"
assert_contains "-S prints how to stop it" "${OUTPUT}" "sudo systemctl stop 'interpolation-Smokin_Aces_2006_-2026.11.02-16.50.33'"
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; trap '"'"'echo "ARGS: $(tr "\n" "|" < service_args.txt)"'"'"' EXIT; starting_as_service' 2>&1)"
if [[ ${OUTPUT} == *MemoryHigh* ]]; then fail "-S without -M sets no MemoryHigh"; else pass "-S without -M sets no MemoryHigh"; fi
if [[ ${OUTPUT} == *media/ready* ]]; then fail "-S without -E makes no destination writable"; else pass "-S without -E makes no destination writable"; fi
if [[ ${OUTPUT} == *DESTINATION_DIR* ]]; then fail "-S without DESTINATION_DIR passes none (the service keeps its default)"; else pass "-S without DESTINATION_DIR passes none (the service keeps its default)"; fi
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; touch sudo_denied; trap '"'"'echo "STATUS=$?"; if [ -e service_args.txt ]; then echo STARTED; fi'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S without sudo stops with 1" "${OUTPUT}" "STATUS=1"
assert_contains "-S without sudo suggests an interactive run" "${OUTPUT}" "run it interactively (without -S)"
if [[ ${OUTPUT} == *STARTED* ]]; then fail "-S without sudo starts nothing"; else pass "-S without sudo starts nothing"; fi
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; touch sudo_nopasswd; trap '"'"'if [ -e service_args.txt ]; then echo STARTED; fi; if [ -e sudo_v_calls.txt ]; then echo ASKED; fi'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S with passwordless sudo starts the service" "${OUTPUT}" "STARTED"
assert_contains "-S with passwordless sudo says so" "${OUTPUT}" "with passwordless sudo"
if [[ ${OUTPUT} == *ASKED* ]] || [[ ${OUTPUT} == *"may ask for your password"* ]]; then fail "-S with passwordless sudo never asks for the password (no sudo -v)"; else pass "-S with passwordless sudo never asks for the password (no sudo -v)"; fi
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" FAKE_UID=0 run_with_helpers "${SERVICE_SETUP}"'; trap '"'"'echo "ARGS: $(tr "\n" "|" < service_args.txt)"'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S as root starts the service without sudo" "${OUTPUT}" "ARGS: --quiet|"
if [[ ${OUTPUT} == *PrivateUsers* ]] || [[ ${OUTPUT} == *CapabilityBoundingSet* ]]; then fail "-S as root keeps root's access to the users' directories"; else pass "-S as root keeps root's access to the users' directories"; fi
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; SERVICE_MEMORY_MAX=lots; trap '"'"'echo "STATUS=$?"; if [ -e service_args.txt ]; then echo STARTED; fi'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S with a wrong SERVICE_MEMORY_MAX stops with 2" "${OUTPUT}" "STATUS=2"
if [[ ${OUTPUT} == *STARTED* ]]; then fail "-S with a wrong SERVICE_MEMORY_MAX starts nothing"; else pass "-S with a wrong SERVICE_MEMORY_MAX starts nothing"; fi
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; FINAL_ENCODING=yes; mkdir ready; touch "ready/Smokin'"'"' Aces (2006).mkv"; DESTINATION_DIR="${PWD}/ready"; trap '"'"'echo "STATUS=$?"; if [ -e service_args.txt ]; then echo STARTED; fi'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S -E with the final video already there stops with 2 on the terminal" "${OUTPUT}" "STATUS=2"
assert_contains "-S -E names the existing final video" "${OUTPUT}" "the final video already exists: ${WORK_DIR}/svc/ready/Smokin' Aces (2006).mkv"
if [[ ${OUTPUT} == *STARTED* ]]; then fail "-S -E with the final video already there starts nothing"; else pass "-S -E with the final video already there starts nothing"; fi
OUTPUT="$(PATH="${WORK_DIR}/servicebin:${PATH}" run_with_helpers "${SERVICE_SETUP}"'; echo Other > video_part_minute_001_rife_48_encoded.mkv.done; trap '"'"'echo "STATUS=$?"; if [ -e service_args.txt ]; then echo STARTED; fi'"'"' EXIT; starting_as_service' 2>&1)"
assert_contains "-S with parts of another movie here stops with 2 on the terminal" "${OUTPUT}" "STATUS=2"
if [[ ${OUTPUT} == *STARTED* ]]; then fail "-S with parts of another movie here starts nothing"; else pass "-S with parts of another movie here starts nothing"; fi

echo "report of all runs of a video (exporting_video_report; python3 replaced by a fake)"
VIDEO_REPORT_SETUP='eval "$(sed -n "/^exporting_video_report()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; rm -rf vrep; mkdir -p vrep/home/.venv/bin vrep/var vrep/log; cd vrep || exit 99; printf "#!/usr/bin/env bash\nprintf \"%%s|\" \"\$@\" > args.txt\n" > home/.venv/bin/python3; chmod +x home/.venv/bin/python3; SCRIPTS_HOME=$PWD/home; VAR=$PWD/var; LOG=$PWD/log; SCRIPT_NAME=interpolation_nncn; R=var/tmp-interpolation_nncn_2026.11.16; mkdir $R-08.00.00 $R-09.00.00 $R-10.00.00 $R-11.00.00; touch "$R-08.00.00/My Movie_report.xlsx"; echo "My Movie" > $R-09.00.00/movie_name; echo "Other" > $R-10.00.00/movie_name; touch "$R-10.00.00/My Movie_report.xlsx" "$R-11.00.00/Other_video_packets.csv"'
OUTPUT="$(run_with_helpers "${VIDEO_REPORT_SETUP}"'; exporting_video_report "My Movie" 2; echo "STATUS=$?"; echo "ARGS: $(cat args.txt)"' 2>&1)"
assert_contains "the report of all runs takes the movie's runs (movie_name, older ones by file names) in order" "${OUTPUT}" "ARGS: ${WORK_DIR}/vrep/home/metrics_to_excel.py|${WORK_DIR}/vrep/var/tmp-interpolation_nncn_2026.11.16-08.00.00|${WORK_DIR}/vrep/var/tmp-interpolation_nncn_2026.11.16-09.00.00|${WORK_DIR}/vrep/var/My Movie_report.xlsx|"
assert_contains "the report of all runs is announced" "${OUTPUT}" "report of all 2 runs of the video"
OUTPUT="$(run_with_helpers "${VIDEO_REPORT_SETUP}"'; rm "$R-08.00.00/My Movie_report.xlsx"; exporting_video_report "My Movie" 2; echo "STATUS=$?"; if [ -e args.txt ]; then echo CALLED; fi' 2>&1)"
assert_contains "after a run, the report of all runs needs an earlier run" "${OUTPUT}" "STATUS=1"
if [[ ${OUTPUT} == *CALLED* ]]; then fail "a single run gets no report of all runs after it"; else pass "a single run gets no report of all runs after it"; fi

echo "sampling_frames (real ffmpeg on a generated video)"
if [[ ${HAVE_FFMPEG} == yes ]]
then
  OUTPUT="$(run_with_helpers 'rm -rf smp; mkdir smp; cd smp || exit 99; ffmpeg -hide_banner -loglevel error -f lavfi -i testsrc2=size=320x240:rate=24 -t 6 -c:v libx264 -g 48 v.mkv; sampling_frames v.mkv 6.000 fa; echo "STATUS=$?"; echo "FILES: $(ls fa | tr "\n" " ")"; sampling_frames v.mkv N/A fb; echo "BAD=$?"' 2>&1)"
  assert_contains "sampling_frames writes 7 evenly spread frames" "${OUTPUT}" "STATUS=0"
  assert_contains "sampling_frames names them like the old analysis (output0001.png first)" "${OUTPUT}" "FILES: output0001.png output0002.png output0003.png output0004.png output0005.png output0006.png output0007.png "
  assert_contains "sampling_frames fails on an unknown duration" "${OUTPUT}" "BAD=1"

else
  echo "  skipped: sampling_frames (needs the real ffmpeg and ffprobe, not installed)"
fi
echo "compressing_logs (.config)"
OUTPUT="$(run_with_helpers 'eval "$(sed -n "/^compressing_logs()/,/^  }/p" "'"${REPO_ROOT}"'/.config")"; rm -rf cmp; mkdir -p cmp/sub; cd cmp || exit 99; echo log > "a b.log"; echo "{}" > v.json; echo old | gzip > c.log.gz; ln -s v.json link.json; compressing_logs * missing.log; echo "STATUS=$?"; echo "LEFT: $(ls | tr "\n" " ")"; echo "READ: $(zcat "a b.log.gz")"' 2>&1)"
assert_contains "compressing_logs compresses files, skips .gz, symlinks, directories and missing files" "${OUTPUT}" "LEFT: a b.log.gz c.log.gz link.json sub v.json.gz "
assert_contains "compressing_logs keeps the content" "${OUTPUT}" "READ: log"
assert_contains "compressing_logs returns 0" "${OUTPUT}" "STATUS=0"

echo "metrics (metrics_sampling, waiting_for_chunk_steps, checking_memory_headroom, metrics_to_excel.py)"
OUTPUT="$(run_with_helpers 'eval "$(sed -n "/^metrics_sampling()/,/^  }/p" "'"${REPO_ROOT}"'/.config")"; rm -rf met; mkdir met; cd met || exit 99; METRICS_INTERVAL_SEC=1; metrics_sampling m.csv sleep bash & P=$!; sleep 2.6; kill $P; echo "ROWS=$(($(wc -l < m.csv) - 1))"; echo "COLUMNS=$(awk -F"~" "{print NF}" m.csv | sort -u | tr "\n" " ")"; head -1 m.csv' 2>&1)"
assert_contains "metrics_sampling writes a row per interval after the first sample" "${OUTPUT}" "ROWS=2"
assert_contains "metrics_sampling rows have as many columns as the header" "${OUTPUT}" "COLUMNS=$(awk -F'~' '{print NF}' <<< "$(grep '^time~' <<< "${OUTPUT}")") "
assert_contains "metrics_sampling has system and per-tool columns" "${OUTPUT}" "time~epoch~cpu_busy [%]~cpu_iowait [%]~mem_used [GB]"
assert_contains "metrics_sampling ends with the tools and their sum" "${OUTPUT}" "~sleep_rss [GB]~bash_rss [GB]~tools_rss [GB]"
OUTPUT="$(run_with_helpers 'sleep 30 & METRICS_SAMPLING_PID=$!; sleep 0.2 & START=$SECONDS; waiting_for_chunk_steps; if [ $((SECONDS - START)) -lt 5 ]; then echo "NOT WAITED"; fi; kill $METRICS_SAMPLING_PID' 2>&1)"
assert_contains "waiting_for_chunk_steps does not wait for the metrics sampling (30 s)" "${OUTPUT}" "NOT WAITED"
MEMORY_SETUP='rm -rf mem; mkdir mem; cd mem || exit 99; TMP=$PWD; MEMINFO_FILE=$PWD/meminfo; printf "time~epoch~tools_rss [GB]\na~1~9.00\nb~2~20.00\nc~3~6.00\n" > metrics.csv'
OUTPUT="$(run_with_helpers "${MEMORY_SETUP}"'; printf "MemTotal: 65000000 kB\nMemAvailable: 12582912 kB\n" > meminfo; checking_memory_headroom' 2>&1)"
assert_contains "memory check warns when available + held is below the run's peak + 10 %" "${OUTPUT}" "12.0 GB available + 6.0 GB held by the run, its peak is 20.0 GB (measured) + 10 %"
OUTPUT="$(run_with_helpers "${MEMORY_SETUP}"'; printf "MemAvailable: 20971520 kB\n" > meminfo; checking_memory_headroom; echo END' 2>&1)"
if [[ ${OUTPUT} == *"may run short"* ]]; then fail "memory check is silent when the peak fits"; else pass "memory check is silent when the peak fits"; fi
OUTPUT="$(run_with_helpers "${MEMORY_SETUP}"'; printf "time~epoch~tools_rss [GB]\n" > metrics.csv; printf "MemAvailable: 10485760 kB\n" > meminfo; checking_memory_headroom' 2>&1)"
assert_contains "memory check uses the default peak before anything was measured" "${OUTPUT}" "its peak is 20.0 GB (assumed, RUN_MEMORY_PEAK_DEFAULT_GB)"
# row a is before the check (its 20 GB is the peak), rows b and c during the encode (the reality)
OUTPUT="$(run_with_helpers "${MEMORY_SETUP}"'; printf "time~epoch~mem_available [GB]~swap_used [GB]~HandBrakeCLI_rss [GB]~tools_rss [GB]\na~1~30.00~0.00~0.00~20.00\nb~9999999998~2.50~3.00~15.00~18.00\nc~9999999999~0.80~8.00~16.00~19.00\n" > metrics.csv; printf "MemAvailable: 12582912 kB\n" > meminfo; checking_memory_headroom; memory_entry 137; memory_entry 0; cat memory.csv' 2>&1)"
assert_contains "memory.csv has its header" "${OUTPUT}" "video_id~checked~epoch~available [GB]~held [GB]~can get [GB]~peak [GB]~peak source~needed [GB]~warned~encode status~min available [GB]~max swap [GB]~max tools_rss [GB]~max HandBrakeCLI [GB]"
assert_contains "memory.csv: estimate, encode status and what was used after the check" "${OUTPUT}" "~12.0~19.0~31.0~20.0~measured~22.0~no~137~0.80~8.00~19.00~16.00"
if [ "$(grep -c '~137~' <<< "${OUTPUT}")" -eq 1 ] && [[ ${OUTPUT} != *"~0~"* ]]; then pass "memory.csv: one row per check"; else fail "memory.csv: one row per check"; fi
if [ -x "${REPO_ROOT}/.venv/bin/python3" ] && "${REPO_ROOT}/.venv/bin/python3" -c "import xlsxwriter" 2>/dev/null
then
  mkdir -p "${WORK_DIR}/report"
  printf 'time~epoch~cpu_busy [%%]~mem_used [GB]~card0_busy [%%]~card0_power [W]~ffmpeg_rss [GB]~tools_rss [GB]\n2026-11-05 10:00:00~1.0~50.0~10.00~~~1.00~1.00\n2026-11-05 10:00:05~6.0~60.0~11.00~90~97.8~2.00~2.00\n' > "${WORK_DIR}/report/metrics.csv"
  printf 'video_id~step~start~end~start_epoch~end_epoch~duration [s]~chunk [%%]\n021~interpolating~a~b~1~2~300.0~60\n021~encoding~a~b~1~2~290.0~\nall~whole_run~a~b~1~2~900.0~\n' > "${WORK_DIR}/report/timeline.csv"
  printf 'video_id~runtime\n021~500.1[s]\n' > "${WORK_DIR}/report/statistics.txt"
  printf 'video_id~checked~epoch~available [GB]~held [GB]~can get [GB]~peak [GB]~peak source~needed [GB]~warned~encode status~min available [GB]~max swap [GB]~max tools_rss [GB]~max HandBrakeCLI [GB]\n021~a~1~12.0~0.1~12.1~19.5~measured~21.5~yes~0~0.90~8.00~19.53~16.15\n' > "${WORK_DIR}/report/memory.csv"
  OUTPUT="$("${REPO_ROOT}/.venv/bin/python3" "${REPO_ROOT}/metrics_to_excel.py" "${WORK_DIR}/report" "${WORK_DIR}/report/r.xlsx" 2>&1; echo "STATUS=$?"; "${REPO_ROOT}/.venv/bin/python3" -c "import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); n=z.namelist(); print('SHEETS=%d CHARTS=%d' % (sum(x.startswith('xl/worksheets/sheet') for x in n), sum(x.startswith('xl/charts/chart') for x in n))); print('CHUNK=' + str('<t>021</t>' in z.read('xl/sharedStrings.xml').decode()))" "${WORK_DIR}/report/r.xlsx")"
  assert_contains "metrics_to_excel.py writes the workbook" "${OUTPUT}" "STATUS=0"
  assert_contains "metrics_to_excel.py: charts, metrics, timeline, steps per chunk, memory, statistics; 7 charts (with GPU power)" "${OUTPUT}" "SHEETS=6 CHARTS=7"
  assert_contains "metrics_to_excel.py keeps chunk numbers as text" "${OUTPUT}" "CHUNK=True"
  OUTPUT="$("${REPO_ROOT}/.venv/bin/python3" - "${WORK_DIR}/report/r.xlsx" <<'EOF'
import re, sys, zipfile
z = zipfile.ZipFile(sys.argv[1])
titles = [re.search(r"<a:t>([^<]*)</a:t>", z.read("xl/charts/chart%d.xml" % i).decode()).group(1) for i in range(1, 8)]
print("ORDER=" + "|".join(titles))
sheet = z.read("xl/worksheets/sheet1.xml").decode()
print("ROWS=%s LASTROW=%s" % ("zeroHeight=\"1\"" in sheet, re.findall(r'<row r="(\d+)"', sheet)[-1]))
print("COLS=" + str('<col min="65" max="16384" width="0" hidden="1"' in sheet))
steps = [c for c in (z.read("xl/charts/chart%d.xml" % i).decode() for i in range(1, 8)) if "Steps per chunk" in c][0]
print("SERIES=%d STRIPED=%d" % (steps.count("<c:ser>"), steps.count('prst="wdUpDiag"')))
print("ENDS=" + ",".join(sorted(set(re.findall(r"<xdr:to><xdr:col>(\d+)<", z.read("xl/drawings/drawing1.xml").decode())))))
EOF
)"
  assert_contains "metrics_to_excel.py: charts in the agreed order" "${OUTPUT}" "ORDER=CPU|Memory|GPU busy|GPU power|Memory per tool|Steps per chunk [s] (striped: final encode and VMAF, run beside the next chunk)|Memory: estimate"
  assert_contains "metrics_to_excel.py: rows below the last chart are hidden (7 charts: rows 1-132 shown)" "${OUTPUT}" "ROWS=True LASTROW=132"
  assert_contains "metrics_to_excel.py: one steps chart with all 8 steps, the encode and VMAF striped" "${OUTPUT}" "SERIES=8 STRIPED=2"
  assert_contains "metrics_to_excel.py: columns BM and after are hidden" "${OUTPUT}" "COLS=True"
  assert_contains "metrics_to_excel.py: every chart ends in column BL" "${OUTPUT}" "ENDS=63"
  # runs a, b, c of one video: 021 complete in a, only started in c; 022 complete in a and b;
  # 023 only started in b; the 10:00:05 sample is in a and b; b repeats its statistics header
  for RUN in a b c
  do
    mkdir -p "${WORK_DIR}/runs/${RUN}"
    printf 'video_id~step~duration [s]\n' > "${WORK_DIR}/runs/${RUN}/timeline.csv"
  done
  printf 'video_id~runtime\n021~500.1[s]\n022~400.0[s]\n' > "${WORK_DIR}/runs/a/statistics.txt"
  printf '021~interpolating~300.0\n022~interpolating~200.0\n' >> "${WORK_DIR}/runs/a/timeline.csv"
  printf 'time~cpu_busy [%%]\n2026-11-05 10:00:00~50.0\n2026-11-05 10:00:05~60.0\n' > "${WORK_DIR}/runs/a/metrics.csv"
  printf 'video_id~runtime\nvideo_id~runtime\n022~410.0[s]\n' > "${WORK_DIR}/runs/b/statistics.txt"
  printf '022~interpolating~210.0\n023~interpolating~220.0\n' >> "${WORK_DIR}/runs/b/timeline.csv"
  printf 'time~cpu_busy [%%]~card0_busy [%%]\n2026-11-05 10:00:05~60.0~90\n2026-11-05 11:00:00~70.0~95\n' > "${WORK_DIR}/runs/b/metrics.csv"
  printf '021~interpolating~5.0\n' >> "${WORK_DIR}/runs/c/timeline.csv"
  printf 'time~cpu_busy [%%]\n2026-11-05 12:00:00~10.0\n' > "${WORK_DIR}/runs/c/metrics.csv"
  OUTPUT="$(cd "${REPO_ROOT}" && "${REPO_ROOT}/.venv/bin/python3" -c "
import sys, metrics_to_excel as m
c = m.combining(sys.argv[1:])
print('STATISTICS=' + ' '.join('%s:%s:%s' % (r[0], r[1], r[-1]) for r in c['statistics'][1]))
print('TIMELINE=' + ' '.join('%s:%s:%s' % (r[0], r[2], r[-1]) for r in c['timeline'][1]))
print('METRICS=%s %s' % (c['metrics'][0], len(c['metrics'][1])))
print('USED=' + ' '.join('%s:%s:%s' % (r[0], r[1], r[6]) for r in c['runs'][1]))
" "${WORK_DIR}/runs/c" "${WORK_DIR}/runs/a" "${WORK_DIR}/runs/b" 2>&1
  "${REPO_ROOT}/.venv/bin/python3" "${REPO_ROOT}/metrics_to_excel.py" "${WORK_DIR}/runs/a" "${WORK_DIR}/runs/b" "${WORK_DIR}/runs/all.xlsx" 2>&1; echo "STATUS=$?")"
  assert_contains "several runs: a chunk comes from the latest run where it is complete" "${OUTPUT}" "STATISTICS=021:500.1:a 022:410.0:b"
  assert_contains "several runs: a chunk complete nowhere comes from the latest run which has it" "${OUTPUT}" "TIMELINE=021:300.0:a 022:210.0:b 023:220.0:b"
  assert_contains "several runs: metrics of the used runs, all columns, a sample of the same time once" "${OUTPUT}" "METRICS=['time', 'cpu_busy [%]', 'card0_busy [%]', 'run'] 3"
  assert_contains "several runs: the runs sheet lists the runs in order of their names, used or not" "${OUTPUT}" "USED=a:yes:021 b:yes:022 023 c:no:"
  assert_contains "metrics_to_excel.py writes the report of several runs" "${OUTPUT}" "STATUS=0"
else
  echo "  skipped: metrics_to_excel.py (no .venv with xlsxwriter; a run prepares it)"
fi

echo "Ctrl+C cleanup (exit_function, cleaning_after_interrupt)"
INTERRUPT_SETUP='for FUNC in exit_function exiting_function descendant_pids running_pids stop_background_jobs removing_work_files cleaning_after_interrupt cleaning_earlier_runs compressing_run_logs; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn" "'"${REPO_ROOT}"'/.config")"; done; eval "$(sed -n "/^compressing_logs()/,/^  }/p" "'"${REPO_ROOT}"'/.config")"; tput() { :; }; NCNN_METHOD=rife; KEEP_INTERMEDIATES=no; WORKING_DIRECTORY_CHECKED=yes; MOVIE_NAME_ARRAY=(video_part_minute_003); rm -rf intr; mkdir intr; cd intr || exit 99; LOG="$PWD/log"; TMP="$PWD/tmp"; TMP_OUT="$PWD/tmp_out"; mkdir -p "$LOG" "$TMP/frame_analysis" "$TMP/in_003/f" "$TMP/out_003" "$TMP_OUT/in_003" "$TMP_OUT/out_003"; echo s > "$TMP/statistics.txt"; echo t > "$TMP/timeline.csv"; echo a > "$TMP/video_part_minute_003.mka"; echo s > "$TMP/video_part_minute_003_subtitles.mkv"; echo v > "$TMP_OUT/video_part_minute_003_rife_48.mkv"; for N in 001 002 003 004; do echo src > video_part_minute_${N}.mkv; done; echo p > video_part_minute_001_rife_48_merged.mkv; echo F > video_part_minute_001_rife_48_merged.mkv.done; echo p > video_part_minute_001_rife_48_encoded.mkv; echo F > video_part_minute_001_rife_48_encoded.mkv.done; echo p > video_part_minute_002_rife_48_merged.mkv; echo F > video_part_minute_002_rife_48_merged.mkv.done; echo p > video_part_minute_002_rife_48_encoded.mkv; echo p > video_part_minute_002_rife_48_encoded_video_only.mkv; echo p > video_part_minute_003_rife_48_merged.mkv; echo src > Film.mkv; sleep 30 > /dev/null 2>&1 & SLEEP_PID=$!'
# exit_function exits, so the results are printed by an EXIT trap (in a subshell, $$ is not its PID)
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; trap '"'"'echo "STATUS=$?"; if kill -0 "${SLEEP_PID}" 2>/dev/null; then echo "CHILD RUNNING"; fi; echo "LEFT: $(ls | tr "\n" " ")"; echo "TMP: $(ls tmp tmp_out | tr "\n" " ")"'"'"' EXIT; exit_function' 2>&1)"
assert_contains "Ctrl+C exits with 130" "${OUTPUT}" "STATUS=130"
assert_contains "Ctrl+C says what it does" "${OUTPUT}" "closing processes and cleaning"
if [[ ${OUTPUT} == *"CHILD RUNNING"* ]]; then fail "Ctrl+C stops the processes of the run"; else pass "Ctrl+C stops the processes of the run"; fi
assert_contains "Ctrl+C keeps finished parts and markers, removes source chunks and unfinished parts" "${OUTPUT}" "LEFT: Film.mkv log tmp tmp_out video_part_minute_001_rife_48_encoded.mkv video_part_minute_001_rife_48_encoded.mkv.done video_part_minute_001_rife_48_merged.mkv video_part_minute_001_rife_48_merged.mkv.done video_part_minute_002_rife_48_merged.mkv video_part_minute_002_rife_48_merged.mkv.done "
assert_contains "Ctrl+C removes frames and extracts, keeps statistics and timeline" "${OUTPUT}" "TMP: tmp: statistics.txt timeline.csv  tmp_out: "
assert_contains "Ctrl+C counts what it removed" "${OUTPUT}" "removed ${YELLOW:-}15"
# a grandchild (HandBrake in the encoding subshell) which writes its output after TERM, as on 8 Nov
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; ( bash -c '"'"'echo $$ > ../grandchild.pid; trap "sleep 1; echo late > video_part_minute_005_rife_48_encoded_video_only.mkv; exit 0" TERM; sleep 30 & wait'"'"'; : ) & sleep 0.5; trap '"'"'if kill -0 "$(cat ../grandchild.pid)" 2>/dev/null; then echo "GRANDCHILD RUNNING"; kill "$(cat ../grandchild.pid)"; fi; echo "LEFT: [$(ls | grep 005 | tr "\n" " ")]"'"'"' EXIT; exit_function' 2>&1)"
if [[ ${OUTPUT} == *"GRANDCHILD RUNNING"* ]]; then fail "Ctrl+C stops grandchildren too (HandBrake)" "$(tail -n3 <<< "${OUTPUT}" | tr "\n" " ")"; else pass "Ctrl+C stops grandchildren too (HandBrake)"; fi
assert_contains "Ctrl+C waits for grandchildren before removing their files" "${OUTPUT}" "LEFT: []"
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; KEEP_INTERMEDIATES=yes; trap '"'"'echo "LEFT: $(ls | wc -l) $(ls tmp tmp_out | wc -l)"'"'"' EXIT; exit_function' 2>&1)"
assert_contains "Ctrl+C with -k removes nothing" "${OUTPUT}" "LEFT: 17 13"
assert_contains "Ctrl+C with -k says so" "${OUTPUT}" "-k: intermediate files are kept"
# a failed run (exit 1, e.g. a lost GPU or a stopped encode) cleans up like Ctrl+C; before, its frames stayed
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; METRICS_SAMPLING_PID=123; trap '"'"'exiting_function; echo "LEFT: $(ls | tr "\n" " ")"; echo "TMP: $(ls tmp tmp_out | tr "\n" " ")"'"'"' EXIT; exit 1' 2>&1)"
assert_contains "a failed run removes frames and extracts, keeps statistics and timeline" "${OUTPUT}" "TMP: tmp: statistics.txt timeline.csv  tmp_out: "
assert_contains "a failed run keeps finished parts and markers" "${OUTPUT}" "LEFT: Film.mkv log tmp tmp_out video_part_minute_001_rife_48_encoded.mkv video_part_minute_001_rife_48_encoded.mkv.done video_part_minute_001_rife_48_merged.mkv video_part_minute_001_rife_48_merged.mkv.done video_part_minute_002_rife_48_merged.mkv video_part_minute_002_rife_48_merged.mkv.done "
# start-up: frames of earlier runs are removed only when their run.pid names an ended run
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; SCRIPT_NAME=interpolation_nncn; VAR="$PWD/var"; VAR_OUT="$VAR"; TMP="$VAR/tmp-interpolation_nncn_now"; TMP_OUT="$TMP"; sleep 0 & DEAD_PID=$!; wait "$DEAD_PID"; for RUN in ended running nopid now; do mkdir -p "$VAR/tmp-interpolation_nncn_$RUN/in_001" "$VAR/tmp-interpolation_nncn_$RUN/out_001"; echo m > "$VAR/tmp-interpolation_nncn_$RUN/metrics.csv"; echo v > "$VAR/tmp-interpolation_nncn_$RUN/v.mkv"; mkdir -p "$VAR/log-interpolation_nncn_$RUN"; echo l > "$VAR/log-interpolation_nncn_$RUN/x.log"; done; echo "$DEAD_PID" > "$VAR/tmp-interpolation_nncn_ended/run.pid"; echo "$SLEEP_PID" > "$VAR/tmp-interpolation_nncn_running/run.pid"; echo "$DEAD_PID" > "$TMP/run.pid"; cleaning_earlier_runs; kill "$SLEEP_PID"; echo "OUT"; for RUN in ended running nopid now; do echo "$RUN: $(ls "$VAR/tmp-interpolation_nncn_$RUN" | tr "\n" " ")"; echo "log-$RUN: $(ls "$VAR/log-interpolation_nncn_$RUN" | tr "\n" " ")"; done' 2>&1)"
assert_contains "start-up removes the frames and videos of an ended run, keeps its metrics" "${OUTPUT}" "ended: metrics.csv 
"
assert_contains "start-up compresses the logs of an ended run" "${OUTPUT}" "log-ended: x.log.gz "
assert_contains "start-up leaves the logs of a running run and of its own run alone" "${OUTPUT}" "log-running: x.log "
assert_contains "start-up does not compress its own logs" "${OUTPUT}" "log-now: x.log "
assert_contains "start-up says what it removed of earlier runs" "${OUTPUT}" "removed ${YELLOW:-}3"
assert_contains "start-up leaves a running run alone" "${OUTPUT}" "running: in_001 metrics.csv out_001 run.pid v.mkv "
assert_contains "start-up leaves a directory without run.pid alone (older runs, -k)" "${OUTPUT}" "nopid: in_001 metrics.csv out_001 v.mkv "
assert_contains "start-up leaves its own work directory alone" "${OUTPUT}" "now: in_001 metrics.csv out_001 run.pid v.mkv "
# a run stopped before its working-directory checks passed (by the lock, by another movie's parts,
# or Ctrl+C) removes only its own work files: the chunks in the directory may be another run's (12-16)
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; WORKING_DIRECTORY_CHECKED=no; BEFORE="$(ls | tr "\n" " ")"; trap '"'"'echo "SAME: $([[ "$(ls | tr "\n" " ")" == "${BEFORE}" ]] && echo yes)"; echo "TMP: $(ls tmp tmp_out | tr "\n" " ")"'"'"' EXIT; exit_function' 2>&1)"
assert_contains "Ctrl+C before the directory checks leaves the directory's chunks alone" "${OUTPUT}" "SAME: yes"
assert_contains "and says why" "${OUTPUT}" "the directory is not this run's"
assert_contains "but removes its own frames" "${OUTPUT}" "TMP: tmp: statistics.txt timeline.csv  tmp_out: "
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; WORKING_DIRECTORY_CHECKED=no; METRICS_SAMPLING_PID=123; BEFORE="$(ls | tr "\n" " ")"; trap '"'"'exiting_function; echo "SAME: $([[ "$(ls | tr "\n" " ")" == "${BEFORE}" ]] && echo yes)"'"'"' EXIT; exit 2' 2>&1)"
assert_contains "a run stopped by the lock or another movie's parts (exit 2) leaves the directory's chunks alone" "${OUTPUT}" "SAME: yes"
MAIN_ORDER="$(grep -n -e '^checking_working_directory ""' -e '^  metrics_sampling "' -e '^cleaning_earlier_runs$' -e '^checking_working_directory "${WHOLE' -e '^WORKING_DIRECTORY_CHECKED="yes"' "${REPO_ROOT}/interpolation_nncn" | cut -d: -f2- | cut -c1-30 | tr "\n" "|")"
assert_contains "the lock is taken before the run starts anything, the directory is the run's only after both checks" "${MAIN_ORDER}" 'checking_working_directory ""|cleaning_earlier_runs|  metrics_sampling "${TMP}/met|checking_working_directory "${|WORKING_DIRECTORY_CHECKED="yes|'
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; MOVIE_NAME_ARRAY=("Short Film"); echo p > "Short Film_rife_48_merged.mkv"; echo p > "Short Film_rife_48_encoded.mkv"; echo F > "Short Film_rife_48_encoded.mkv.done"; trap '"'"'echo "LEFT: $(ls | grep Short | tr "\n" " ")"'"'"' EXIT; exit_function' 2>&1)"
assert_contains "Ctrl+C on an unsplit movie removes only its unfinished part" "${OUTPUT}" "LEFT: Short Film_rife_48_encoded.mkv Short Film_rife_48_encoded.mkv.done "

OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; printf "a fail\nb fail\n" | gzip > "$LOG/video_part_minute_001_ncnn_rife.log.gz"; printf "c fail\nok\n" > "$LOG/video_part_minute_002_ncnn_rife.log"; trap "" EXIT; exit_function' 2>&1)"
assert_contains "Ctrl+C counts NCNN errors in compressed logs of finished chunks" "${OUTPUT}" "001_ncnn_rife.log.gz${WINE:-}, errors=2"
assert_contains "Ctrl+C counts NCNN errors in the log of the current chunk" "${OUTPUT}" "002_ncnn_rife.log${WINE:-}, errors=1"
OUTPUT="$(run_with_helpers "${INTERRUPT_SETUP}"'; SILENT_LOG="$LOG/interpolation_nncn_silent_x.log"; echo s > "$SILENT_LOG"; echo m > "$LOG/Film_splitting_video.log"; echo c > "$LOG/video_part_minute_003_inter_inframes.log"; trap '"'"'echo "LOGS: $(ls "$LOG" | tr "\n" " ")"'"'"' EXIT; exit_function' 2>&1)"
assert_contains "Ctrl+C compresses the remaining logs, the silent log stays plain" "${OUTPUT}" "LOGS: Film_splitting_video.log.gz interpolation_nncn_silent_x.log video_part_minute_003_inter_inframes.log.gz "

echo "frames lost at an open-GOP split are recovered (ffprobe and ffmpeg replaced by fakes)"
mkdir -p "${WORK_DIR}/recoverbin"
cat > "${WORK_DIR}/recoverbin/ffprobe" <<'EOF'
#!/usr/bin/env bash
# fake ffprobe of the next chunk: packets (decode order) from next_packets.csv, first frame from next_first.txt
if [[ " $* " == *"packet=pts_time,flags"* ]]
then
  cat next_packets.csv
else
  cat next_first.txt
fi
EOF
cat > "${WORK_DIR}/recoverbin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
# fake ffmpeg: records its arguments, writes -frames:v PNGs from -start_number (exits 1 with fail_ffmpeg)
printf '%s\n' "$@" > recover_args.txt
while [ $# -gt 1 ]
do
  case "$1" in
    -frames:v) COUNT="$2" ;;
    -start_number) FIRST="$2" ;;
  esac
  OUT="$2"
  shift
done
for N in $(seq "${FIRST}" $((FIRST + COUNT - 1)))
do
  echo png > "$(printf "${OUT}" "${N}")"
done
if [ -e fail_ffmpeg ]
then
  exit 1
fi
EOF
chmod +x "${WORK_DIR}/recoverbin/ffprobe" "${WORK_DIR}/recoverbin/ffmpeg"
# K of the next chunk at 0.042 in the chunk (= 120.120 s in the movie); 0.000 and -0.042 lost, 0.042 first decoded
RECOVER_SETUP='LOG="$PWD/log"; mkdir -p "$LOG" fr; rm -f fr/* recover_args.txt fail_ffmpeg; WHOLE_MOVIE_NAME_ARRAY=(Film); SPLIT_TIMESTAMPS="60.060s,120.120s"; TONE_MAPPING_FILTER="libplacebo=tm"; echo next > video_part_minute_003.mkv
printf "%s\n" 0.042000,K__ 0.000000,___ -0.042000,___ 0.209000,___ 0.125000,___ > next_packets.csv; echo 0.042000 > next_first.txt'
OUTPUT="$(PATH="${WORK_DIR}/recoverbin:${PATH}" run_with_helpers "${RECOVER_SETUP}"'; recovering_lost_frames video_part_minute_002 fr 1437; echo "RECOVERED=${RECOVERED_FRAMES_COUNT} FILES=$(ls fr | tr "\n" " ")"; tr "\n" " " < recover_args.txt' 2>&1)"
assert_contains "lost frames of the next chunk are recovered after the decoded ones" "${OUTPUT}" "RECOVERED=2 FILES=00001438.png 00001439.png"
assert_contains "they are tone-mapped, then selected by their movie timestamps (libplacebo after select waited for the movie's end)" "${OUTPUT}" "libplacebo=tm,select='lt(abs(t-120.036000),0.005)+lt(abs(t-120.078000),0.005)'"
assert_contains "the movie is decoded from before them, with its own timestamps" "${OUTPUT}" "-copyts -ss 119.036 -i Film.mkv"
OUTPUT="$(PATH="${WORK_DIR}/recoverbin:${PATH}" run_with_helpers "${RECOVER_SETUP}"'; touch fail_ffmpeg; recovering_lost_frames video_part_minute_002 fr 1437; echo "RECOVERED=${RECOVERED_FRAMES_COUNT} FILES=[$(ls fr)]"' 2>&1)"; STATUS=$?
assert_status   "a failed recovery does not stop the run" 0 "${STATUS}"
assert_contains "a failed recovery warns and removes its frames" "${OUTPUT}" "RECOVERED=0 FILES=[]"
assert_contains "a failed recovery says the part is short" "${OUTPUT}" "this part is 2 frame(s) short"
OUTPUT="$(PATH="${WORK_DIR}/recoverbin:${PATH}" run_with_helpers "${RECOVER_SETUP}"'; printf "%s\n" 0.000000,K__ 0.167000,___ > next_packets.csv; echo 0.000000 > next_first.txt; recovering_lost_frames video_part_minute_002 fr 1440; echo "CLOSED=${RECOVERED_FRAMES_COUNT}"; recovering_lost_frames video_part_minute_003 fr 1440; echo "LAST=${RECOVERED_FRAMES_COUNT}"; if [ -e recover_args.txt ]; then echo DECODED; fi' 2>&1)"
assert_contains "a closed-GOP split loses nothing" "${OUTPUT}" "CLOSED=0"
assert_contains "the last chunk has no next chunk to recover from" "${OUTPUT}" "LAST=0"
if [[ ${OUTPUT} == *DECODED* ]]; then fail "nothing is decoded when nothing is lost"; else pass "nothing is decoded when nothing is lost"; fi

echo "source_chunk_range: -N none reads a part from the whole movie (ffprobe replaced by a fake)"
mkdir -p "${WORK_DIR}/rangebin"
cat > "${WORK_DIR}/rangebin/ffprobe" <<'EOF'
#!/usr/bin/env bash
# fake ffprobe: the movie's start from movie_start.txt, the chunk's packet count and first packets (decode order)
if [[ " $* " == *"stream=start_time"* ]]
then
  cat movie_start.txt
elif [[ " $* " == *"-count_packets"* ]]
then
  echo 1446
else
  cat chunk_packets.csv
fi
EOF
chmod +x "${WORK_DIR}/rangebin/ffprobe"
# chunk 2 starts at K (0.083 in the chunk = 60.060 s in the movie); its 2 leading frames are shown before K
RANGE_SETUP='WHOLE_MOVIE_NAME_ARRAY=(Film); SPLIT_TIMESTAMPS="60.060s,120.120s"; echo 0.000000 > movie_start.txt
printf "%s\n" 0.083000,K__ 0.000000,___ 0.042000,___ 0.250000,___ > chunk_packets.csv'
RANGE_SHOW='; echo "RC=$? START=${SOURCE_RANGE_START_SEC} DURATION=${SOURCE_RANGE_DURATION_SEC} FRAMES=${SOURCE_RANGE_FRAMES}"'
OUTPUT="$(PATH="${WORK_DIR}/rangebin:${PATH}" run_with_helpers "${RANGE_SETUP}"'; source_chunk_range video_part_minute_002.mkv 002 24000/1001'"${RANGE_SHOW}" 2>&1)"
assert_contains "an open-GOP chunk starts at its leading frames, half a frame early, and lasts its frame count less a quarter (HandBrake counts it from its first frame)" "${OUTPUT}" "RC=0 START=59.956146 DURATION=60.299823 FRAMES=1446"
OUTPUT="$(PATH="${WORK_DIR}/rangebin:${PATH}" run_with_helpers "${RANGE_SETUP}"'; printf "%s\n" 0.000000,K__ 0.083000,___ > chunk_packets.csv; source_chunk_range video_part_minute_001.mkv 001 24000/1001'"${RANGE_SHOW}" 2>&1)"
assert_contains "chunk 1 starts at 0 and lasts the same (a frame count ending on the next frame took one frame too many)" "${OUTPUT}" "RC=0 START=0.000000 DURATION=60.299823"
OUTPUT="$(PATH="${WORK_DIR}/rangebin:${PATH}" run_with_helpers "${RANGE_SETUP}"'; echo 1.500000 > movie_start.txt; source_chunk_range video_part_minute_002.mkv 002 24000/1001'"${RANGE_SHOW}" 2>&1)"
assert_contains "a movie not starting at 0 keeps the chunk file" "${OUTPUT}" "RC=1 START= DURATION= FRAMES="
assert_contains "and says why" "${OUTPUT}" "does not start at 0"

echo "scene cuts: the frame RIFE made between two shots is replaced by the last frame before the cut"
OUTPUT="$(run_with_helpers '
mkdir -p cuts_out
for N in 1 2 3 4 5 6 7 8; do echo "frame ${N}" > "$(printf "cuts_out/%08d.png" "${N}")"; done
printf "%s\n" "[Parsed_metadata_2 @ 0x1] frame:0    pts:0 pts_time:0" "[Parsed_metadata_2 @ 0x1] frame:2    pts:2 pts_time:0.08" "[Parsed_metadata_2 @ 0x1] frame:9    pts:9 pts_time:0.37" > cuts.log
replacing_scene_cut_frames cuts_out cuts.log
echo "COUNT=${SCENE_CUTS_COUNT}"; for N in 1 2 3 4 5; do printf "%s|" "$(cat "$(printf "cuts_out/%08d.png" "${N}")")"; done
replacing_scene_cut_frames cuts_out missing.log; echo "MISSING=${SCENE_CUTS_COUNT}"
' 2>&1)"
assert_contains "a cut at original frame 3 (scdet frame:2): output 4 becomes output 3; frame:0 and frames past the end are skipped" "${OUTPUT}" "COUNT=1"
assert_contains "only the frame between the two shots changes" "${OUTPUT}" "frame 1|frame 2|frame 3|frame 3|frame 5|"
assert_contains "no scene cut log: nothing is replaced" "${OUTPUT}" "MISSING=0"

echo "merging_streams_mkv keeps the video in sync (mkvmerge replaced by a fake)"
mkdir -p "${WORK_DIR}/mkvbin"
cat > "${WORK_DIR}/mkvbin/mkvmerge" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > mkvmerge_args.txt
EOF
chmod +x "${WORK_DIR}/mkvbin/mkvmerge"
OUTPUT="$(PATH="${WORK_DIR}/mkvbin:${PATH}" run_with_helpers 'TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; NCNN_METHOD=rife; OUTPUT_FPS_ROUND=48; AUDIO_EXTRACTED=yes; VIDEO_START_MS=126; merging_streams_mkv c in out; tr "\n" " " < mkvmerge_args.txt' 2>&1)"
assert_contains "the processed video starts at the time of the first decoded frame" "${OUTPUT}" "--language 0:und --sync 0:126 out/c_rife_48.mkv in/c.mka"

echo "final encode of each part (-E; HandBrakeCLI and ffprobe replaced by fakes)"
mkdir -p "${WORK_DIR}/hbbin"
cat > "${WORK_DIR}/hbbin/HandBrakeCLI" <<'EOF'
#!/usr/bin/env bash
# fake HandBrakeCLI: a scan prints a title with the crop from crop.txt; an encode records its
# niceness and arguments, takes 2 s and writes the -o file (or fails when fail_hb exists, and is
# killed with SIGKILL like by the out-of-memory killer when fail_hb contains "kill")
if [[ " $* " == *" --scan "* ]]
then
  printf 'Version: {\n}\nJSON Title Set: {"TitleList": [{"Crop": [%s]}]}\n' "$(cat crop.txt)"
  echo "HandBrake has exited." >&2
  exit 0
fi
ps -o ni= -p $$ | tr -d ' ' > hb_nice.txt
printf '%s\n' "$@" > hb_args.txt
# "hang": the same percentage forever, like the hung encode of chunk 097 ("hang_noterm" also
# ignores SIGTERM)
if [[ $(cat fail_hb 2>/dev/null) == hang* ]]
then
  if [[ $(cat fail_hb) == hang_noterm ]]
  then
    trap '' TERM
  fi
  while true
  do
    printf 'Encoding: task 1 of 1, 99.96 %% (1.00 fps, avg 1.00 fps, ETA 00h00m01s)\r'
    sleep 0.2
  done
fi
sleep 2
if [ -e fail_hb ]
then
  if [[ $(cat fail_hb) == kill ]]
  then
    kill -9 $$
  fi
  exit 4
fi
while [ $# -gt 0 ]
do
  if [ "$1" = "-o" ]
  then
    echo "fake av1" > "$2"
  fi
  shift
done
EOF
cat > "${WORK_DIR}/hbbin/ffprobe" <<'EOF'
#!/usr/bin/env bash
# the time of the first frame of the merged part from start.txt (default 0), otherwise its streams
if [[ " $* " == *"best_effort_timestamp_time"* ]]
then
  cat start.txt 2>/dev/null || echo "0.000000"
  exit 0
fi
printf '{"streams":[{"index":0,"codec_type":"video"},{"index":1,"codec_type":"audio","tags":{"language":"eng"}},{"index":2,"codec_type":"subtitle","tags":{"language":"pol"}}]}\n'
EOF
cat > "${WORK_DIR}/hbbin/mkvmerge" <<'EOF'
#!/usr/bin/env bash
# fake mkvmerge: records its arguments and writes the -o file (fails with 2 when fail_mux exists)
printf '%s\n' "$@" > mux_args.txt
if [ -e fail_mux ]
then
  exit 2
fi
if [ "$1" = "-o" ]
then
  echo "fake muxed" > "$2"
fi
EOF
chmod +x "${WORK_DIR}/hbbin/HandBrakeCLI" "${WORK_DIR}/hbbin/ffprobe" "${WORK_DIR}/hbbin/mkvmerge"
PART_SETUP='TMP="$PWD/t"; LOG="$PWD/log"; mkdir -p "$TMP" "$LOG"; rm -f "$LOG"/* *.done fail_hb fail_mux start.txt; WHOLE_MOVIE_NAME_ARRAY=(My Movie); NCNN_METHOD=rife; KEEP_INTERMEDIATES=no; VERBOSE=yes; TARGET_FRAME_COUNT=2; INTER_FRAMES_COUNT=3000; INPUT_FPS=25; echo merged > p_merged.mkv; handbrake_encode_settings; HANDBRAKE_CROP=8:4:0:0'
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers 'LOG="$PWD/log"; mkdir -p "$LOG"; echo "8, 4, 0, 0" > crop.txt; detecting_crop whole.mkv; echo "CROP=${HANDBRAKE_CROP}"' 2>&1)"
assert_contains "the crop is read from one scan of the whole video" "${OUTPUT}" "CROP=8:4:0:0"
PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers 'LOG="$PWD/log"; mkdir -p "$LOG"; echo "" > crop.txt; detecting_crop whole.mkv' > /dev/null 2>&1
assert_status "an unreadable crop stops the run with 1" 1 $?
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; echo "My Movie" > p_merged.mkv.done; S=$(date +%s%3N); starting_part_encoding p_merged.mkv p_encoded.mkv ""; echo "RETURNED_MS=$(( $(date +%s%3N) - S ))"; if [ $(( $(date +%s%3N) - S )) -lt 1000 ]; then echo RETURNED_FAST; fi; finishing_part_encoding; echo "DONE=$(head -n1 p_encoded.mkv.done) PROFILE=$(sed -n 2p p_encoded.mkv.done) RUNTIME=${ENCODING_RUNTIME} NICE=$(cat hb_nice.txt) CONTENT=$(cat p_encoded.mkv)"; if [ -e p_merged.mkv ]; then echo MERGED_KEPT; fi; if [ -e p_merged.mkv.done ]; then echo MERGED_MARKER_KEPT; fi; if [ -e p_encoded_video_only.mkv ]; then echo VIDEO_ONLY_KEPT; fi; tr "\n" " " < hb_args.txt; echo; echo "MUX: $(tr "\n" " " < mux_args.txt)"' 2>&1)"
assert_contains "starting returns at once (the encode keeps running)" "${OUTPUT}" "RETURNED_FAST"
assert_contains "finishing marks the encoded part with the movie name and profile" "${OUTPUT}" "DONE=My Movie PROFILE=film RUNTIME=0s"
assert_contains "the encode runs with lower priority (nice 10)" "${OUTPUT}" "NICE=10"
assert_contains "every part gets the crop of the whole video" "${OUTPUT}" "--crop 8:4:0:0"
assert_contains "the movies_encoding encoder settings are used" "${OUTPUT}" "--encoder svt_av1_10bit --quality 22"
assert_contains "HandBrake encodes the video only (no frames dropped for A/V sync)" "${OUTPUT}" "-o p_encoded_video_only.mkv"
assert_contains "HandBrake gets no audio or subtitles" "${OUTPUT}" "--no-markers -a none -s none"
assert_contains "mkvmerge copies the chosen audio and subtitles from the part" "${OUTPUT}" "MUX: -o p_encoded.mkv p_encoded_video_only.mkv -D --no-chapters --no-attachments --no-global-tags --audio-tracks 1 --subtitle-tracks 2 p_merged.mkv"
assert_contains "the muxed file is the encoded part" "${OUTPUT}" "CONTENT=fake muxed"
if [[ ${OUTPUT} == *VIDEO_ONLY_KEPT* ]]; then fail "the video-only encode is removed after muxing"; else pass "the video-only encode is removed after muxing"; fi
if [[ ${OUTPUT} == *MERGED_KEPT* ]]; then fail "the merged part is removed after its encode"; else pass "the merged part is removed after its encode"; fi
if [[ ${OUTPUT} == *MERGED_MARKER_KEPT* ]]; then fail "the merged part's marker is removed with it"; else pass "the merged part's marker is removed with it"; fi
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; VIDEO_CODEC=x265; handbrake_encode_settings; starting_part_encoding p_merged.mkv p_encoded.mkv ""; finishing_part_encoding; echo "CODEC=$(sed -n 3p p_encoded.mkv.done)"; tr "\n" " " < hb_args.txt' 2>&1)"
assert_contains "-c x265 encodes with HandBrake's x265 10-bit" "${OUTPUT}" "--encoder x265_10bit --quality 18"
assert_contains "the encoded part's marker names its encoder (line 3)" "${OUTPUT}" "CODEC=x265"
OUTPUT="$(run_with_helpers 'GRAIN=yes; handbrake_encode_settings; echo "GRAIN_AV1=${VIDEO_ENCODER[*]}"; GRAIN=no; handbrake_encode_settings; echo "FILM_AV1=${VIDEO_ENCODER[*]}"; GRAIN=yes; VIDEO_CODEC=x265; handbrake_encode_settings; echo "GRAIN_X265=${VIDEO_ENCODER[*]}"' 2>&1)"
assert_contains "-g with AV1 removes the grain and lets the player add it back" "${OUTPUT}" "GRAIN_AV1=svt_av1_10bit --quality 22 --encoder-preset 5 --encopts tune=0:enable-overlays=0:aq-mode=2:film-grain=8:film-grain-denoise=1"
if [[ ${OUTPUT} == *FILM_AV1=*film-grain* ]]; then fail "without -g AV1 gets no film grain"; else pass "without -g AV1 gets no film grain"; fi
if [[ ${OUTPUT} == *GRAIN_X265=*film-grain* ]]; then fail "-g with x265 gets no AV1 film grain option"; else pass "-g with x265 gets no AV1 film grain option"; fi
assert_contains "-g with x265 warns that it changes nothing" "${OUTPUT}" "the grain profile (-g) changes nothing with x265"
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; echo 0.042000 > start.txt; starting_part_encoding p_merged.mkv p_encoded.mkv ""; finishing_part_encoding; echo "MUX: $(tr "\n" " " < mux_args.txt)"' 2>&1)"
assert_contains "the encoded video starts where the merged part's video starts" "${OUTPUT}" "MUX: -o p_encoded.mkv --sync 0:42 p_encoded_video_only.mkv -D"
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; KEEP_INTERMEDIATES=yes; echo "My Movie" > p_merged.mkv.done; starting_part_encoding p_merged.mkv p_encoded.mkv ""; finishing_part_encoding; if [ -e p_merged.mkv ] && [ -e p_merged.mkv.done ]; then echo MERGED_KEPT; fi' 2>&1)"
assert_contains "-k keeps the merged part and its marker" "${OUTPUT}" "MERGED_KEPT"
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${WORK_DIR}/vmafbin:${PATH}" run_with_helpers "${PART_SETUP}"'; touch fail_hb; QUALITY_METRIC_CHECK_PID=""; starting_part_encoding p_merged.mkv p_encoded.mkv o.mkv; finishing_part_encoding; echo "FLAG=${PART_ENCODING_FAILED}"; finishing_quality_metric; echo "MEAN=${VMAF_MEAN}"; if [ -e p_merged.mkv ]; then echo MERGED_KEPT; fi; if [ -e p_encoded.mkv.done ]; then echo MARKED; fi' 2>&1)"; STATUS=$?
assert_status   "finishing a failed encode returns, the caller stops the run" 0 "${STATUS}"
assert_contains "a failed encode is flagged for the caller" "${OUTPUT}" "FLAG=yes"
assert_contains "a failed encode is reported with HandBrake's exit code" "${OUTPUT}" "failed with exit code 4"
assert_contains "a failed encode keeps the merged part, VMAF is error" "${OUTPUT}" "MEAN=error"
assert_contains "a failed encode keeps its merged part" "${OUTPUT}" "MERGED_KEPT"
if [[ ${OUTPUT} == *MARKED* ]]; then fail "a failed encode is not marked as finished"; else pass "a failed encode is not marked as finished"; fi
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; touch fail_mux; starting_part_encoding p_merged.mkv p_encoded.mkv ""; finishing_part_encoding; if [ -e p_merged.mkv ]; then echo MERGED_KEPT; fi; if [ -e p_encoded.mkv.done ]; then echo MARKED; fi' 2>&1)"
assert_contains "a failed mux is reported with mkvmerge's exit code" "${OUTPUT}" "failed with exit code 2"
if [[ ${OUTPUT} == *"out-of-memory"* ]]; then fail "only exit code 137 is reported as out of memory"; else pass "only exit code 137 is reported as out of memory"; fi
assert_contains "a failed mux keeps its merged part" "${OUTPUT}" "MERGED_KEPT"
if [[ ${OUTPUT} == *MARKED* ]]; then fail "a failed mux is not marked as finished"; else pass "a failed mux is not marked as finished"; fi
OUTPUT="$(PATH="${WORK_DIR}/hbbin:${WORK_DIR}/vmafbin:${PATH}" run_with_helpers "${PART_SETUP}"'; QUALITY_METRIC_CHECK_PID=""; starting_part_encoding p_merged.mkv p_encoded.mkv o.mkv; finishing_part_encoding; finishing_quality_metric; echo "MEAN=${VMAF_MEAN}"; cat graph.txt' 2>&1)"
assert_contains "-Q: VMAF of the encoded part follows its encode" "${OUTPUT}" "MEAN=95.5"
assert_contains "-Q: the reference is cropped like the encode" "${OUTPUT}" "[1:v]crop=iw-0-0:ih-8-4:0:8,setpts="
OUTPUT="$(run_with_helpers 'GRAIN=yes; unset DESTINATION_DIR; handbrake_encode_settings; echo "DEST=${DESTINATION_DIR} ${VIDEO_ENCODER[*]}"; DESTINATION_DIR=/x; handbrake_encode_settings; echo "OVERRIDE=${DESTINATION_DIR}"' 2>&1)"
assert_contains "shared settings: profile and default destination" "${OUTPUT}" "DEST=/media/ready svt_av1_10bit --quality 22 --encoder-preset 5 --encopts tune=0:enable-overlays=0:aq-mode=2:film-grain=8"
assert_contains "shared settings: DESTINATION_DIR can be overridden" "${OUTPUT}" "OVERRIDE=/x"
OUTPUT="$(TERM=dumb bash "${REPO_ROOT}/interpolation_nncn" -h 2>&1)"
assert_contains "interpolation_nncn -h documents -E (final encode)" "${OUTPUT}" "-E  final encode"
# the parts must be joined after the last encode is waited for
LINE_JOIN="$(grep -n '^  joining_encoded_parts$' "${REPO_ROOT}/interpolation_nncn" | cut -d: -f1)"
if [ -n "${LINE_FINISH}" ] && [ -n "${LINE_JOIN}" ] && [ "${LINE_FINISH}" -lt "${LINE_JOIN}" ]; then pass "the last encode is waited for before the parts are joined"; else fail "the last encode is waited for before the parts are joined"; fi

OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; echo kill > fail_hb; starting_part_encoding p_merged.mkv p_encoded.mkv ""; finishing_part_encoding; if [ -e p_merged.mkv ]; then echo MERGED_KEPT; fi; grep -c "Killed" log/p_encoded.mkv_handbrake.log | sed "s/^/KILLED_IN_LOG=/"' 2>&1)"
assert_contains "an encode killed with SIGKILL is reported with 137" "${OUTPUT}" "failed with exit code 137"
assert_contains "bash's \"Killed\" notice goes to the encode's log" "${OUTPUT}" "KILLED_IN_LOG=1"
if grep -q "Killed  *nice" <<< "${OUTPUT}"; then fail "bash's \"Killed\" notice is not on the screen" "$(grep "Killed  *nice" <<< "${OUTPUT}")"; else pass "bash's \"Killed\" notice is not on the screen"; fi
assert_contains "an encode killed with SIGKILL points at the out-of-memory killer" "${OUTPUT}" "most likely by the out-of-memory killer"
assert_contains "a killed encode keeps its merged part" "${OUTPUT}" "MERGED_KEPT"
for HANG_MODE in hang hang_noterm
do
  OUTPUT="$(PATH="${WORK_DIR}/hbbin:${PATH}" run_with_helpers "${PART_SETUP}"'; echo '"${HANG_MODE}"' > fail_hb; HANDBRAKE_STALL_SEC=2; HANDBRAKE_WATCH_INTERVAL_SEC=1; S=$(date +%s); starting_part_encoding p_merged.mkv p_encoded.mkv ""; finishing_part_encoding; echo "TOOK=$(( $(date +%s) - S )) FLAG=${PART_ENCODING_FAILED}"; if [ -e p_merged.mkv ]; then echo MERGED_KEPT; fi; if pgrep -f "'"${WORK_DIR}"'/[h]bbin/HandBrakeCLI" > /dev/null; then echo HB_LEFT; fi; grep -a "^watchdog:" log/p_encoded.mkv_handbrake.log; tail -n1 t/memory.csv' 2>&1)"
  assert_contains "watchdog (${HANG_MODE}): a hung encode is reported with 124" "${OUTPUT}" "failed with exit code 124"
  assert_contains "watchdog (${HANG_MODE}): the reason is shown" "${OUTPUT}" "stopped by the watchdog"
  assert_contains "watchdog (${HANG_MODE}): the log tells why HandBrake was stopped" "${OUTPUT}" "watchdog: no progress for"
  assert_contains "watchdog (${HANG_MODE}): the run is stopped, the merged part kept" "${OUTPUT}" "FLAG=yes"
  assert_contains "watchdog (${HANG_MODE}): a failed encode gets its memory.csv row" "${OUTPUT}" "~124~"
  if [[ ${OUTPUT} == *HB_LEFT* ]]; then fail "watchdog (${HANG_MODE}): HandBrake does not stay behind"; else pass "watchdog (${HANG_MODE}): HandBrake does not stay behind"; fi
  if [[ ${OUTPUT} == *"_video_only.mkv: No such file"* ]]; then fail "watchdog (${HANG_MODE}): no error before HandBrake writes its output" "$(grep "_video_only.mkv: No such file" <<< "${OUTPUT}" | head -n1)"; else pass "watchdog (${HANG_MODE}): no error before HandBrake writes its output"; fi
done
mkdir -p "${WORK_DIR}/lobin"
printf '#!/usr/bin/env bash\nsleep 30\n' > "${WORK_DIR}/lobin/HandBrakeCLI"
chmod +x "${WORK_DIR}/lobin/HandBrakeCLI"
"${WORK_DIR}/lobin/HandBrakeCLI" &
LEFTOVER_TEST_PID=$!
OUTPUT="$(run_with_helpers 'eval "$(sed -n "/^warning_leftover_processes()/,/^  }/p" "'"${REPO_ROOT}"'/.config")"; warning_leftover_processes "HandBrakeCLI|-ncnn-vulkan|interpolation_nncn"' 2>&1)"
kill "${LEFTOVER_TEST_PID}" 2>/dev/null
assert_contains "after a stop, a still running HandBrake is listed" "${OUTPUT}" "still running (PID, time, command)"
assert_contains "with its PID" "${OUTPUT}" "${LEFTOVER_TEST_PID}"
if grep -B2 'exit 130' "${REPO_ROOT}/interpolation_nncn" | grep -q 'warning_leftover_processes'; then pass "Ctrl+C ends with the leftover check"; else fail "Ctrl+C ends with the leftover check"; fi
mkdir -p "${WORK_DIR}/exitvenv/.venv/bin"
printf '#!/bin/sh\n' > "${WORK_DIR}/exitvenv/.venv/bin/python3"
chmod +x "${WORK_DIR}/exitvenv/.venv/bin/python3"
OUTPUT=""
for EXIT_CASE in "1 123" "0 123" "130 123" "1 "
do
  read -r EXIT_TEST_STATUS EXIT_TEST_PID <<< "${EXIT_CASE}"
  OUTPUT+="${EXIT_TEST_STATUS}/${EXIT_TEST_PID:-none}:$(bash -c 'for FUNC in exiting_function descendant_pids stop_background_jobs; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn" "'"${REPO_ROOT}"'/.config")"; done; exporting_run_report() { echo REPORT; }; cleaning_after_interrupt() { printf CLEAN-; }; releasing_run_lock() { :; }; SCRIPTS_HOME="'"${WORK_DIR}"'/exitvenv"; METRICS_SAMPLING_PID="'"${EXIT_TEST_PID}"'"; trap exiting_function EXIT; exit '"${EXIT_TEST_STATUS}" 2>&1) "
done
assert_contains "an error exit cleans up and writes the report; success, Ctrl+C and an exit before the metrics do not" "${OUTPUT}" "1/123:CLEAN-REPORT 0/123: 130/123: 1/none: "
if grep -q '^trap "exiting_function" EXIT' "${REPO_ROOT}/interpolation_nncn"; then pass "the EXIT trap is exiting_function"; else fail "the EXIT trap is exiting_function"; fi
mkdir -p "${WORK_DIR}/namevenv/.venv/bin"
printf '#!/bin/sh\necho "FILE=$3"\n' > "${WORK_DIR}/namevenv/.venv/bin/python3"
chmod +x "${WORK_DIR}/namevenv/.venv/bin/python3"
REPORT_SETUP='eval "$(sed -n "/^exporting_run_report()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; python_venv_preparing() { :; }; SCRIPTS_HOME="'"${WORK_DIR}"'/namevenv"; TMP=/t; LOG=/l'
OUTPUT="$(run_with_helpers "${REPORT_SETUP}"'; LOG='"${WORK_DIR}"'; WHOLE_MOVIE_NAME_ARRAY=(S02E07 - Kindred); exporting_run_report > /dev/null; cat metrics_to_excel.log; unset WHOLE_MOVIE_NAME_ARRAY; exporting_run_report > /dev/null; cat metrics_to_excel.log' 2>&1)"
assert_contains "the report is named after the movie, plain report.xlsx before the name is known" "${OUTPUT}" "FILE=/t/S02E07 - Kindred_report.xlsx
FILE=/t/report.xlsx"
STOP_SETUP='eval "$(sed -n "/^stopping_after_failed_encode()/,/^  }/p;/^encoded_part_profile()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"'
run_with_helpers "${STOP_SETUP}"'; PART_ENCODING_FAILED=no; stopping_after_failed_encode' > /dev/null 2>&1
assert_status   "the run goes on after a successful encode" 0 $?
OUTPUT="$(run_with_helpers "${STOP_SETUP}"'; PART_ENCODING_FAILED=yes; stopping_after_failed_encode' 2>&1)"; STATUS=$?
assert_status   "the run stops with 1 after a failed encode" 1 "${STATUS}"
assert_contains "the stop tells how to continue" "${OUTPUT}" "run again with"
OUTPUT="$(run_with_helpers "${STOP_SETUP}"'; printf "M\ngrain\n" > new.done; echo M > old.done; echo "NEW=$(encoded_part_profile new.done) OLD=$(encoded_part_profile old.done)"' 2>&1)"
assert_contains "the profile is read from the marker, unknown for older markers" "${OUTPUT}" "NEW=grain OLD=unknown"
OUTPUT="$(run_with_helpers "${STOP_SETUP}"'; printf "M\nanimation\n" > a.done; printf "M\nhighmotion\n" > h.done; echo "A=$(encoded_part_profile a.done) H=$(encoded_part_profile h.done)"' 2>&1)"
assert_contains "parts of the removed -a/-H profiles count as film (they were encoded the same)" "${OUTPUT}" "A=film H=film"
# the run stops only after the chunk processed alongside the failed encode is marked as done
LINE_MARK="$(grep -n '_merged.mkv.done"$' "${REPO_ROOT}/interpolation_nncn" | tail -n1 | cut -d: -f1)"
LINE_STOP="$(awk -v M="${LINE_MARK}" 'NR > M && /^done$/ { exit } NR > M && /^ +stopping_after_failed_encode$/ { print NR; exit }' "${REPO_ROOT}/interpolation_nncn")"
if [ -n "${LINE_MARK}" ] && [ -n "${LINE_STOP}" ] && [ "${LINE_MARK}" -lt "${LINE_STOP}" ]; then pass "a failed encode stops the run after the current chunk is marked"; else fail "a failed encode stops the run after the current chunk is marked"; fi

echo "checking_space_background (space estimates of a small chunk)"
OUTPUT="$(run_with_helpers 'TMP=.; IN_DIR=in; OUT_DIR=out; MOVIE_NAME_ARRAY=(m); NCNN_METHOD=rife; OUTPUT_FPS_ROUND=50; VERBOSE=no; TERMINAL_HEIGHT=40; mkdir -p in/m; INPUT_FRAMES_MAX_TSPACE=0.00; INTER_FRAMES_MAX_TSPACE=0.40; sleep 4 & checking_space_background $! . .; wait; echo "OVERALL=$(cat MAX_SPACE_TAKEN_OVERALL)"' 2>&1)"
if [[ ${OUTPUT} == *"invalid number"* ]] || [[ ${OUTPUT} == *"Divide by zero"* ]]; then fail "a zero space estimate does not break the space monitor"; else pass "a zero space estimate does not break the space monitor"; fi
assert_contains "the space monitor writes its peak" "${OUTPUT}" "OVERALL=0"
if grep -A3 'PENDING_STATISTICS_SPACE="' "${REPO_ROOT}/interpolation_nncn" | grep -q 'rm -f -- "${TMP}/MAX_SPACE_TAKEN_INPUT_DIR"'; then pass "the peak space is reset after each chunk"; else fail "the peak space is reset after each chunk"; fi

echo "joining_encoded_parts (mkvmerge replaced by a fake that records its arguments)"
mkdir -p "${WORK_DIR}/joinbin"
cat > "${WORK_DIR}/joinbin/mkvmerge" <<'EOF'
#!/usr/bin/env bash
# fake mkvmerge: -J prints the track list in tracks.json, a join records its arguments
if [[ $1 == -J ]]; then cat tracks.json; exit 0; fi
printf '%s\n' "$@" > join_args.txt
EOF
chmod +x "${WORK_DIR}/joinbin/mkvmerge"
JOIN_SETUP='eval "$(sed -n "/^joining_encoded_parts()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; WHOLE_MOVIE_NAME_ARRAY=(S); NCNN_METHOD=rife; LAST_VIDEO_FRAGMENT_ID=002; LOG=.; TMP=.; FINAL_VIDEO_FILE=final.mkv; KEEP_INTERMEDIATES=yes; for N in 001 002; do echo part > video_part_minute_${N}_rife_50_encoded.mkv; echo S > video_part_minute_${N}_rife_50_encoded.mkv.done; done'
OUTPUT="$(PATH="${WORK_DIR}/joinbin:${PATH}" run_with_helpers "${JOIN_SETUP}"'; echo "{\"tracks\":[{\"id\":0,\"type\":\"video\"},{\"id\":1,\"type\":\"audio\",\"properties\":{\"language\":\"eng\"}},{\"id\":2,\"type\":\"audio\",\"properties\":{\"language\":\"ger\"}},{\"id\":3,\"type\":\"subtitles\",\"properties\":{\"language\":\"pol\"}},{\"id\":4,\"type\":\"subtitles\",\"properties\":{\"language\":\"fre\"}}]}" > tracks.json; joining_encoded_parts; echo "JOIN: $(tr "\n" " " < join_args.txt)"' 2>&1)"
assert_contains "the join takes only the video of the parts" "${OUTPUT}" "-o final.mkv --no-audio --no-subtitles video_part_minute_001_rife_50_encoded.mkv + --no-audio --no-subtitles video_part_minute_002_rife_50_encoded.mkv --no-video"
assert_contains "the join takes the chunks' audio and subtitles from the source" "${OUTPUT}" "--audio-tracks 1 --subtitle-tracks 3 S.mkv"
OUTPUT="$(PATH="${WORK_DIR}/joinbin:${PATH}" run_with_helpers "${JOIN_SETUP}"'; echo "{\"tracks\":[{\"id\":0,\"type\":\"video\"},{\"id\":1,\"type\":\"audio\",\"properties\":{\"language\":\"ger\"}},{\"id\":2,\"type\":\"audio\",\"properties\":{\"language\":\"fre\"}}]}" > tracks.json; joining_encoded_parts; echo "JOIN: $(tr "\n" " " < join_args.txt)"' 2>&1)"
assert_contains "without pl/nl/en audio the join takes all source audio, no subtitles" "${OUTPUT}" "--audio-tracks 1,2 --no-subtitles S.mkv"
assert_contains "a source without a title: the joined movie is titled with its name, not the first part's" "${OUTPUT}" "--append-mode track --title S -o final.mkv"
OUTPUT="$(PATH="${WORK_DIR}/joinbin:${PATH}" run_with_helpers "${JOIN_SETUP}"'; echo "{\"container\":{\"properties\":{\"title\":\"Ballerina (2025)\"}},\"tracks\":[]}" > tracks.json; joining_encoded_parts; echo "JOIN: $(tr "\n" " " < join_args.txt)"' 2>&1)"
assert_contains "the joined movie gets the source's title" "${OUTPUT}" "--append-mode track --title Ballerina (2025) -o final.mkv"
OUTPUT="$(PATH="${WORK_DIR}/joinbin:${PATH}" run_with_helpers "${JOIN_SETUP}"'; eval "$(sed -n "/^encoded_part_profile()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; OPTIMIZATION=grain; printf "S\ngrain\n" > video_part_minute_002_rife_50_encoded.mkv.done; echo "{\"tracks\":[]}" > tracks.json; joining_encoded_parts; echo "JOIN: $(tr "\n" " " < join_args.txt)"' 2>&1)"
assert_contains "the join warns about parts of another profile" "${OUTPUT}" "were encoded with another profile than"
assert_contains "the warning lists the parts and their profiles" "${OUTPUT}" "mixes them: 001 (unknown)"
assert_contains "parts with a profile line are still joined" "${OUTPUT}" "video_part_minute_002_rife_50_encoded.mkv"
OUTPUT="$(PATH="${WORK_DIR}/joinbin:${PATH}" run_with_helpers "${JOIN_SETUP}"'; for FUNC in encoded_part_profile encoded_part_codec; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; done; OPTIMIZATION=unknown; VIDEO_CODEC=av1; printf "S\nfilm\nx265\n" > video_part_minute_002_rife_50_encoded.mkv.done; echo "{\"tracks\":[]}" > tracks.json; rm -f join_args.txt; joining_encoded_parts; echo "JOINED=$(cat join_args.txt 2>/dev/null | head -c 2)"' 2>&1)"; STATUS=$?
assert_status   "the join stops when a part has another encoder (markers without one are av1)" 1 "${STATUS}"
assert_contains "the join names the part of another encoder" "${OUTPUT}" "chunk 002 was encoded with x265, not av1"

echo "encoding_source_chunk (-N none: the source chunk goes to the final encode)"
if [[ ${HAVE_FFMPEG} == yes ]]
then
  OUTPUT="$(run_with_helpers 'for FUNC in encoding_source_chunk statistics_row_file saving_statistics_row; do eval "$(sed -n "/^${FUNC}()/,/^  }/p" "'"${REPO_ROOT}"'/interpolation_nncn")"; done; finishing_previous_chunk() { echo PREVIOUS_FINISHED; }; stopping_after_failed_encode() { :; }; starting_part_encoding() { echo "ENCODE: $*"; }; timeline_entry() { :; }; start_time_collecting() { START_TIME=1; }; end_time_collecting() { RUNTIME=5[s]; }; rm -rf none; mkdir none; cd none || exit 99; ffmpeg -hide_banner -loglevel error -f lavfi -i testsrc2=size=160x120:rate=24000/1001 -t 2 -c:v libx264 video_part_minute_004.mkv; WHOLE_MOVIE_NAME_ARRAY=(Film); NCNN_METHOD=none; VIDEO_CODEC=x265; OPTIMIZATION=film; QUALITY_CHECK=yes; TONE_MAPPING_FILTER=old; encoding_source_chunk 004 video_part_minute_004.mkv; echo "FPS=${INPUT_FPS} FRAMES=${INTER_FRAMES_COUNT} TONE=[${TONE_MAPPING_FILTER}] PENDING=${PENDING_CHUNK_ID}"; tr "\n" "|" < video_part_minute_004_none.statistics' 2>&1)"
  assert_contains "the chunk before is finished first (one encode at a time)" "${OUTPUT}" "PREVIOUS_FINISHED"
  assert_contains "the source chunk itself is encoded, -Q compares with it" "${OUTPUT}" "ENCODE: video_part_minute_004.mkv video_part_minute_004_none_source_encoded.mkv video_part_minute_004.mkv"
  assert_contains "VMAF gets the source rate and frame count, no tone mapping" "${OUTPUT}" "FPS=23.976024 FRAMES=48 TONE=[] PENDING=004"
  assert_contains "the saved row has empty NCNN and space columns" "${OUTPUT}" "Film|004~~~~~|~|5[s]|"
else
  echo "  skipped: encoding_source_chunk (needs the real ffmpeg and ffprobe, not installed)"
fi

echo "intermediate_codec_options (ffmpeg replaced by a fake encoder list)"
mkdir -p "${WORK_DIR}/codecbin"
cat > "${WORK_DIR}/codecbin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
# fake ffmpeg -encoders: lists only libx264 and ffv1 (no libsvtav1)
printf ' V....D libx264              libx264 H.264\n V.S..D ffv1                 FFmpeg video codec #1\n'
EOF
chmod +x "${WORK_DIR}/codecbin/ffmpeg"
OUTPUT="$(unset INTERMEDIATE_CODEC; PATH="${WORK_DIR}/codecbin:${PATH}" run_with_helpers 'intermediate_codec_options; echo "OPTS=${INTERMEDIATE_CODEC_OPTIONS[*]}"' 2>&1)"; STATUS=$?
assert_status   "default codec is accepted" 0 "${STATUS}"
assert_contains "default is lossless x264" "${OUTPUT}" "OPTS=-c:v libx264 -qp 0 -preset ultrafast"
OUTPUT="$(INTERMEDIATE_CODEC=ffv1 PATH="${WORK_DIR}/codecbin:${PATH}" run_with_helpers 'intermediate_codec_options; echo "OPTS=${INTERMEDIATE_CODEC_OPTIONS[*]}"' 2>&1)"
assert_contains "ffv1 can be chosen" "${OUTPUT}" "OPTS=-c:v ffv1"
INTERMEDIATE_CODEC=nonsense PATH="${WORK_DIR}/codecbin:${PATH}" run_with_helpers 'intermediate_codec_options' > /dev/null 2>&1
assert_status   "unknown codec exits 2" 2 $?
INTERMEDIATE_CODEC=svtav1_crf10 PATH="${WORK_DIR}/codecbin:${PATH}" run_with_helpers 'intermediate_codec_options' > /dev/null 2>&1
assert_status   "missing encoder exits 127" 127 $?

echo "ffmpeg_feature_checks (fake ffmpeg filter list without libplacebo and libvmaf)"
mkdir -p "${WORK_DIR}/featurebin"
cat > "${WORK_DIR}/featurebin/ffmpeg" <<'EOF'
#!/usr/bin/env bash
printf ' .S tonemap           V->V       Conversion to/from different dynamic ranges.\n'
EOF
cat > "${WORK_DIR}/featurebin/ffprobe" <<'EOF'
#!/usr/bin/env bash
# the file name decides the transfer: hdr* is PQ, untagged* has none, everything else bt709
for ARG in "$@"; do LAST="${ARG}"; done
if [[ ${LAST} == hdr* ]]; then echo smpte2084; elif [[ ${LAST} == untagged* ]]; then echo unknown; else echo bt709; fi
EOF
chmod +x "${WORK_DIR}/featurebin/ffmpeg" "${WORK_DIR}/featurebin/ffprobe"
PATH="${WORK_DIR}/featurebin:${PATH}" run_with_helpers 'TONE_MAPPING=yes; ffmpeg_feature_checks hdr.mkv' > /dev/null 2>&1
assert_status   "HDR without libplacebo exits 127" 127 $?
OUTPUT="$(PATH="${WORK_DIR}/featurebin:${PATH}" run_with_helpers 'TONE_MAPPING=yes; ffmpeg_feature_checks hdr.mkv' 2>&1)"
assert_contains "error suggests leaving out -t" "${OUTPUT}" "leave out -t"
PATH="${WORK_DIR}/featurebin:${PATH}" run_with_helpers 'TONE_MAPPING=no; ffmpeg_feature_checks hdr.mkv' > /dev/null 2>&1
assert_status   "HDR without -t needs no libplacebo" 0 $?
PATH="${WORK_DIR}/featurebin:${PATH}" run_with_helpers 'TONE_MAPPING=yes; ffmpeg_feature_checks sdr.mkv' > /dev/null 2>&1
assert_status   "SDR needs no libplacebo" 0 $?
PATH="${WORK_DIR}/featurebin:${PATH}" run_with_helpers 'TONE_MAPPING=yes; ffmpeg_feature_checks untagged.mkv' > /dev/null 2>&1
assert_status   "untagged SDR needs no libplacebo" 0 $?
PATH="${WORK_DIR}/featurebin:${PATH}" run_with_helpers 'TONE_MAPPING=yes; QUALITY_CHECK=yes; ffmpeg_feature_checks sdr.mkv' > /dev/null 2>&1
assert_status   "-Q without libvmaf exits 127" 127 $?

echo "NCNN GPUs and threads (fake uname decides the OS)"
mkdir -p "${WORK_DIR}/linuxbin" "${WORK_DIR}/macbin"
printf '#!/usr/bin/env bash\necho Linux\n' > "${WORK_DIR}/linuxbin/uname"
printf '#!/usr/bin/env bash\necho Darwin\n' > "${WORK_DIR}/macbin/uname"
chmod +x "${WORK_DIR}/linuxbin/uname" "${WORK_DIR}/macbin/uname"
OUTPUT="$(unset NCNN_GPUS NCNN_THREADS; PATH="${WORK_DIR}/linuxbin:${PATH}" run_with_helpers 'echo "G=${NCNN_GPUS} J=${NCNN_THREADS}"' 2>&1)"
assert_contains "Linux defaults: two GPUs" "${OUTPUT}" "G=1,2 J=6:2,2:8"
OUTPUT="$(unset NCNN_GPUS NCNN_THREADS; PATH="${WORK_DIR}/macbin:${PATH}" run_with_helpers 'echo "G=${NCNN_GPUS} J=${NCNN_THREADS}"' 2>&1)"
assert_contains "macOS defaults: GPU 0" "${OUTPUT}" "G=0 J=1:2:2"
OUTPUT="$(NCNN_GPUS=0 NCNN_THREADS=1:2:2 run_with_helpers 'echo "G=${NCNN_GPUS} J=${NCNN_THREADS}"' 2>&1)"
assert_contains "environment overrides them" "${OUTPUT}" "G=0 J=1:2:2"

echo "throttling_ncnn (a sleeping process stands in for NCNN)"
THROTTLE_TEST='sleep 60 & PID=$!; mkdir -p l; NCNN_EXTRACTION_MARGIN=50
# STOP/CONT arrive asynchronously: wait up to 1 s for the state NCNN_PAUSED expects, then report what ps sees
state() {
  for _ in $(seq 20); do
    S="$(ps -o stat= -p "$PID" | cut -c1)"
    if [[ ( ${NCNN_PAUSED} == yes && ${S} == T ) || ( ${NCNN_PAUSED} != yes && ${S} == S ) ]]; then break; fi
    sleep 0.05
  done
  echo "${S}"
}
printf "frame=100\n" > l/ex.log; printf "/x/00000060.png /x/00000061.png 0.5 -> /y/00000121.png done\n" > l/nc.log
throttling_ncnn "$PID" l/ex.log l/nc.log; echo "GAP39=$(state) $NCNN_PAUSED"
printf "frame=150\n" >> l/ex.log; throttling_ncnn "$PID" l/ex.log l/nc.log; echo "GAP89=$(state) $NCNN_PAUSED"
printf "frame=161\n" >> l/ex.log; throttling_ncnn "$PID" l/ex.log l/nc.log; echo "GAP100=$(state) $NCNN_PAUSED"
throttling_ncnn "$PID" l/ex.log l/nc.log; echo "AGAIN=$(state) $NCNN_PAUSED"
printf "/x/00000130.png /x/00000131.png 0.5 -> /y/00000261.png done\n" >> l/nc.log; throttling_ncnn "$PID" l/ex.log l/nc.log; echo "CLOSE=$(state) $NCNN_PAUSED"
resuming_ncnn "$PID"; echo "RESUMED=$(state) $NCNN_PAUSED"
: > l/nc.log; printf "frame=0\n" > l/ex.log; throttling_ncnn "$PID" l/ex.log l/nc.log; echo "START=$(state) $NCNN_PAUSED"
resuming_ncnn "$PID"; kill "$PID"'
OUTPUT="$(run_with_helpers "${THROTTLE_TEST}" 2>&1)"
assert_contains "pauses NCNN closer than the margin" "${OUTPUT}" "GAP39=T yes"
assert_contains "keeps it paused below twice the margin" "${OUTPUT}" "GAP89=T yes"
assert_contains "resumes at twice the margin" "${OUTPUT}" "GAP100=S no"
assert_contains "stays running when far enough ahead" "${OUTPUT}" "AGAIN=S no"
assert_contains "pauses again when NCNN catches up" "${OUTPUT}" "CLOSE=T yes"
assert_contains "resuming_ncnn continues it" "${OUTPUT}" "RESUMED=S no"
assert_contains "pauses before anything is extracted" "${OUTPUT}" "START=T yes"

echo "portability"
if grep -n -- "ps --pid" "${REPO_ROOT}/.config_video" "${REPO_ROOT}/interpolation_nncn" "${REPO_ROOT}/movies_encoding" > /dev/null; then fail "no ps --pid (macOS ps has no --pid; use ps -p)"; else pass "no ps --pid (macOS ps has no --pid; use ps -p)"; fi

echo "timeline.csv (steps with wall clock times, percent of their chunk)"
OUTPUT="$(run_with_helpers 'TMP="$PWD/tl"; mkdir -p "$TMP"; echo "video_id~step~start~end~start_epoch~end_epoch~duration [s]~chunk [%]" > "$TMP/timeline.csv"; VIDEO_FRAGMENT_ID=007; START_TIME=1761742800.2500; END_TIME=1761742830.7500; timeline_entry interpolating; START_TIME=1761742800.0000; END_TIME=1761742861.0000; timeline_entry chunk; START_TIME=1761742861.0000; END_TIME=1761742891.5000; timeline_entry encoding; timeline_entry joining all; timeline_percentages; cat "$TMP/timeline.csv"' 2>&1)"
if grep -Eq '^007~interpolating~[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:00\.2~[0-9-]{10} [0-9:]{8}\.7~' <<< "${OUTPUT}"; then pass "a step row has human start/end times to 0.1 s"; else fail "a step row has human start/end times to 0.1 s"; fi
assert_contains "the duration is rounded to 0.1 s" "${OUTPUT}" "~1761742800.2500~1761742830.7500~30.5~"
assert_contains "the percent of the chunk is filled in at the end" "${OUTPUT}" "~30.5~50.0"
assert_contains "a background step is measured against its own chunk" "${OUTPUT}" "007~encoding~"
assert_contains "the chunk row is 100 percent" "${OUTPUT}" "~61.0~100.0"
assert_contains "a run-wide row has no percent" "${OUTPUT}" "all~joining~"
if grep -q '^all~joining~.*~$' <<< "${OUTPUT}"; then pass "a run-wide row keeps the percent empty"; else fail "a run-wide row keeps the percent empty"; fi

echo "joining parts"
if grep -A3 '^appending_mkvs()' "${REPO_ROOT}/.config_video" | grep -q -- "mkvmerge --append-mode track"; then pass "parts are joined with --append-mode track (no gaps from long subtitles)"; else fail "parts are joined with --append-mode track (no gaps from long subtitles)"; fi

echo "short chunks"
if grep -q 'frame_analysis/output0002' "${REPO_ROOT}/.config_video"; then fail "frame analysis reads the first sample (a chunk of up to 100 frames has only one)"; else pass "frame analysis reads the first sample (a chunk of up to 100 frames has only one)"; fi

echo "documenting (the facts of the PDF, generated without LaTeX)"
DOC_DIR="${WORK_DIR}/documenting"
mkdir -p "${DOC_DIR}"
cp -R "${REPO_ROOT}/documenting" "${REPO_ROOT}/.config" "${REPO_ROOT}/.config_video" "${REPO_ROOT}/interpolation_nncn" "${REPO_ROOT}/README.md" "${REPO_ROOT}/docs" "${DOC_DIR}/"
GENERATED="$("${DOC_DIR}/documenting" -g 2> /dev/null)"
assert_status "generating the facts succeeds" 0 $?
if [ "$(grep -c '^\\texttt{-' "${GENERATED}/options.tex" 2> /dev/null)" -ge 10 ]; then pass "every option of -h is a table row"; else fail "every option of -h is a table row"; fi
assert_contains "a method continued on the next line is one row, without a link when it has none" "$(cat "${GENERATED}/methods.tex" 2> /dev/null)" 'an HDR video stays HDR (-t cannot be used) &  \\'
assert_not_contains "the codecs of -c are not methods" "$(cat "${GENERATED}/methods.tex" 2> /dev/null)" 'texttt{av1}'
assert_contains "the sub-options (-c, -g, -M) are rows too" "$(grep -c 'texttt{-[cgM]}' "${GENERATED}/options.tex" 2> /dev/null)" "3"
assert_contains "-S tells which settings reach the service" "$(cat "${GENERATED}/settings.tex" 2> /dev/null)" 'PNG\_COMPRESSION\_LEVEL}\newline{\scriptsize .config\_video} & \texttt{1} & yes'
if grep -q ';nan;' "${GENERATED}/state_over_time.csv" 2> /dev/null && [ "$(wc -l < "${GENERATED}/state_over_time.csv")" -ge 8 ]; then pass "the "State over time" table becomes chart data, empty cells as nan"; else fail "the "State over time" table becomes chart data, empty cells as nan"; fi
printf '\nUNDOCUMENTED_SETTING="${UNDOCUMENTED_SETTING:-1}"\n' >> "${DOC_DIR}/.config_video"
OUTPUT="$("${DOC_DIR}/documenting" -g 2>&1)"
assert_status "a setting without a comment stops the build" 1 $?
assert_contains "and the error says why" "${OUTPUT}" "every setting needs a comment above it"

echo "standard header (identical in every script)"
HEADER_REFERENCE="$(sed -n '/^# standard header/,/^# end of the standard header/p' "${REPO_ROOT}/interpolation_nncn")"
for HEADER_FILE in movies_encoding documenting tests/run_tests.sh tests/shellcheck.sh
do
  if [ -n "${HEADER_REFERENCE}" ] && [[ "$(sed -n '/^# standard header/,/^# end of the standard header/p' "${REPO_ROOT}/${HEADER_FILE}")" == "${HEADER_REFERENCE}" ]]
  then
    pass "${HEADER_FILE} has the header of interpolation_nncn"
  else
    fail "${HEADER_FILE} has the header of interpolation_nncn"
  fi
done

echo
echo "passed: ${PASSED}, failed: ${FAILED}"
[ "${FAILED}" -eq 0 ]
