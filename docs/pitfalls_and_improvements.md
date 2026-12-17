# Pitfalls and improvements

Part of the [README](../README.md).

## Pitfalls the scripts handle

The idea is simple: split, interpolate, merge, encode, join. But
real movies break many quiet assumptions, and most of them show up
only on full-length films, never on short test clips. Each item
below cost a failed or out-of-sync run; the details are in
[Done](performance.md#done) and the sections linked.

**Splitting and frame counts**

- *Open-GOP keyframes.* A split at an open keyframe (CRA) leaves
  the frames shown just before it in the next chunk, which cannot
  decode them: NCNN crashed on empty frames, or video lost frames
  against audio. Splits prefer closed-GOP keyframes, and the frames
  lost at open splits are decoded from the whole movie
  ([Split points](interpolation_nncn.md#split-points); Done 10, 13).
- *False keyframe flags.* Some sources flag ordinary HEVC frames
  as keyframes; only keyframes that really decode alone are used
  (Done 10).
- *Sparse closed GOPs.* Some sources have closed GOPs minutes
  apart, so many splits must be open (Done 13).
- *Packets are not frames.* Frame counts come from decoding, not
  from packets (Done 10).
- *Timestamp gaps.* FFmpeg's image2 default duplicated frames at
  gaps; extraction writes one PNG per decoded frame (Done 6).

**Timing and sync**

- *Rounded frame rate.* ffprobe's text says `23.98 fps`; the
  exact rate is `24000/1001`. The rounded value drifted ~1.2 s
  over 2 hours (Done 13).
- *Joining parts.* `--append-mode track` closes gaps, so any
  part whose video is shorter than its audio shifts every later
  part (Done 13). It also adds each part's audio start offset
  again at every join, so the join takes only the parts' video,
  and the audio and subtitles from the source (Done 14).
- *Video start offset.* A chunk's video may not start at 0;
  HandBrake's output always does, so the mux re-applies the offset
  (Done 13).

**HandBrake**

- *TrueHD.* With TrueHD copied, HandBrake silently dropped a video
  frame per part and once hung; it now encodes video only, and
  `mkvmerge` adds audio and subtitles (Done 12).
- *Auto-crop per part.* Different parts got different crops; one
  crop is computed for the whole source (Done 9).
- *A/V sync on a joined file.* Encoding one joined file lost
  frames at joins; parts are encoded separately (Done 9).
- *Out of memory.* The kernel killed HandBrake (exit 137) on 4K,
  and the run went on, leaving 13 GB merged parts
  until the disk was full; it now stops (Done 16).
- *Profile changed on resume.* Continuing with `-g` mixed two
  profiles in one movie; markers record it and a resumed run warns
  (Done 16).
- *Hang at 99.96 %.* SVT-AV1 `enable-overlays=1` deadlocked at
  the end of some parts; overlays are off, with the same quality
  (Done 28).

**Tools and encoders**

- *NCNN works on 8-bit images.* rife-ncnn-vulkan reads and writes
  8-bit images only, so HDR frames are interpolated as 8-bit PQ
  (no banding seen on Ballerina), or tone mapped to SDR with `-t`
  (Planned item 6 is the research on more than 8 bits).
- *NCNN racing the extraction.* NCNN could read frames not yet
  written, and a monitor could delete them; NCNN keeps a margin
  and early stops are detected (Done 5, 7).
- *"Lossless" settings that are not.* SVT-AV1 `rc=1` is VBR and
  overrides `-crf`; x265 `-crf 0` is not lossless (Done 4, 6).
- *VMAF pairs frames by number.* Only original frames are
  compared, and frames without a reference are skipped
  (Done 1, 12, 13).

**Shell and system**

- *Bare `wait`* waits for every background job, so background
  encodes and VMAF silently ran in series (Done 11).
- *Locale.* With a decimal comma (e.g. `nl_NL`), `printf` rejects
  `60.64`; `.config` sets `LC_NUMERIC=C`.
- *macOS.* `ps` has no `--pid`, so monitor loops ended at once
  (Done 7).
- *File names.* Dots, spaces and `$( )` in names; names are
  never split with `awk -F.` or evaluated ([Improvements](#improvements)).
- *Missing tracks.* No audio or subtitles in the wanted languages
  falls back with a warning instead of failing.

## Improvements

The scripts were improved step by step; each group below describes
what changed and why. Speed work has its own section:
[Performance optimization](performance.md#performance-optimization).

**Options and help.**

- `movies_encoding` no longer has the nonfunctional `-q` quality-check option, has full help output, reports unknown or incomplete options (exit code 2), and parses `-o` before initializing the workspace so the requested directory takes effect.
- `interpolation_nncn -S` redirects all terminal output to `LOG/interpolation_nncn_silent_<timestamp>.log`; the unused `-n` option was removed, and `-h` documents the per-chunk processing.
- With `-s`, the cleanup deletes the chunks *before* the start chunk (`seq -w 001 <start-1>`), and the per-chunk runtime is assigned correctly (`PART_VIDEO_RUNTIME=${RUNTIME}`).

**Explicit failures.** A run never silently continues after a broken step and never exits with code 0 after an error:

- `failed` (in `.config`) always exits non-zero. It uses `ERROR_CODE` when set, otherwise the last command's status, and logs the file, function, and line.
- `.config_video` provides `require_output FILE STEP` (fails when an expected output file is missing or empty) and `mkvtoolnix_status STATUS STEP` (MKVToolNix: 1 = warning, 2 = error).
- `.config_video` checks the results of MP4→MKV conversion, HDR→SDR tone mapping, stream and frame merging, `mkvmerge`/`mkvpropedit` calls, and OMDb/TheMovieDB responses. `mkvpropedit` output goes to `LOG/<name>_mkvpropedit.log` instead of `/dev/null`. A failed VMAF check is reported and recorded as `error` in the statistics, but does not stop the run. Optional steps (cover download, permissions, tag cleanup) produce warnings only.
- `encoding_process` fails early when the destination directory is not writable. It encodes the eng/pol/dut audio tracks (numbered among audio tracks, as HandBrakeCLI `-a` expects); with no such track it takes all audio tracks, and with no audio at all it uses `-a none`. Without an eng/pol/dut subtitle track it encodes without subtitles (`-s none`). Each fallback is reported with a warning. It reports a HandBrake start-up failure, and otherwise says clearly that the encode was only *started* in the background.
- `movies_encoding` also checks for `mediainfo`, `mkvpropedit`, and, with `-e`, `HandBrakeCLI`.
- `interpolation_nncn` checks the required tools (missing tool: exit 127) and the FFmpeg features it will need (the intermediate codec's encoder; `libplacebo` for an HDR video with `-t`; `libvmaf` with `-Q`) before doing any work, and accepts only `rife` and `none` (encode only, with `-E`). An invalid `-s` value or unsupported method exits with code 2. It validates the video duration, the `mkvmerge` split result, the last chunk number, and each chunk file. NCNN failures are reported as errors, and Ctrl+C reports the matching method's logs and exits with code 130.

Exit codes: `0` success, `1` processing error, `2` invalid usage or input, `127` missing tool, `130` interrupted. When an external tool fails, its own exit code is shown in the error message, but the script still exits with `1`, so a tool's code (for example `mkvmerge` exit `2`) is never mistaken for invalid usage.

**Quoting and path safety.** Unusual file names (spaces, dots, `$( )`) can never break a command or delete the wrong files:

- `safe_remove_dir DIR` deletes a directory only if it lies *inside* `TMP` or `TMP_OUT`. It refuses empty paths, `..`, and the work roots themselves, so an empty variable can no longer turn `rm -rf "${TMP}/${DIR}"` into a deletion of `/`.
- `remove_numbered_frames DIR FROM TO` replaces `eval rm {N..1}.png`. File names are never evaluated as code, and long ranges no longer hit "argument list too long". Already-deleted frames are tracked, so each frame is removed once.
- Names are derived with parameter expansion (`${FILE_NAME%.mp4}`, `${NAME%.mkv}`) instead of `awk -F.`, so `Movie.Name.2024.mkv` keeps its dots. Single files are removed with `rm -f --`.
- `movie_data_collecting` and `imdb_management` set `MOVIE_NAME` themselves, instead of relying on an unset `VIDEO_FILE_NAME`.
- Both scripts reject an `-i` value that contains `/` (exit 2): `cd` into the movie's directory and pass only the file name, because the scripts create work files next to the input.

**Resumable and predictable runs.**

- `interpolation_nncn` resumes an interrupted run by default (before Done item 17 only with `-r`, which is still accepted). After a chunk finishes, a marker `video_part_minute_NNN_<method>_<fps>_merged.mkv.done` is written next to the merged chunk; it contains the whole movie name. A chunk is skipped only when its marker exists, the marker names the same movie, and the merged `.mkv` is non-empty. Otherwise the chunk is processed again. Resuming works with `-s`. Chunks finished before markers existed have no marker and are therefore processed again.
- `-F` starts from scratch: before splitting, it removes the results of an earlier run of the same movie and method in the current directory (each removal is listed): the merged and encoded parts whose marker names this movie, with their markers, and the split points file. With `-s`, only the chunks from that number on are removed, and the split points stay (the earlier chunks are joined with the new ones). Other files (chunks, unfinished parts) have generic names and are overwritten as the chunks are processed again. `-F` with `-r` exits 2.
- On exit, error, or Ctrl+C, `interpolation_nncn` stops the background processes it started, also the indirect ones (for example HandBrake in the encoding subshell), so they do not keep running after the script ends. The cleanup waits for exactly those processes, because one whose parent already ended is no longer a child of the script (before 8 Nov HandBrake ended after the cleanup and left a 0-byte `_video_only.mkv`).
- After a chunk's final encode (`-E`), its merged `.mkv` is removed together with its `.done` marker (kept with `-k`); the encoded part's own marker is written first.
- Ctrl+C, and since Done item 29 also a failed run (exit 1), cleans up (see Done item 18): it waits up to 10 seconds for those processes to end, then removes what the interrupted work left behind, with a count: the frame directories, the frame samples (`frame_analysis`), frames-only videos and audio/subtitle extracts in the run's TMP/TMP_OUT directories, the source chunks in the current directory (every run splits the movie again), and the parts without a `.done` marker (an unfinished merge or encode). Finished parts, their markers, `statistics.txt`, `timeline.csv` and the logs stay, so the next run resumes. With `-k`, nothing is removed. A second Ctrl+C stops the cleanup at once. Ctrl+C exits with 130, a failed run keeps its 1. At start-up a run also removes the frames and intermediate videos that earlier runs left when they could not clean up (`kill -9`), see Done item 29.
- The VMAF progress loop sleeps 2 seconds between checks instead of busy-waiting on one CPU core.
- `movies_encoding` no longer calls `movie_data_collecting` twice, saving duplicate OMDb/TheMovieDB requests.

**ShellCheck and tests.** Real bugs found by [ShellCheck](https://www.shellcheck.net/) were fixed, and safe quoting was added where it cannot change behavior:

- `.config`: the Excel check no longer contains an always-true test; the Acrobat launch passes the program and its arguments as separate words; `BASH_SOURCE[0]` and `"${PYTHON_MODULES[@]}"` are used explicitly.
- `.config_video`: `cd` in `ncnn-release-build` stops on failure instead of building in the wrong directory; NCNN, HandBrake encoder options, and the VMAF filter are passed as quoted arrays or strings; `FUNCNAME[0]` is used explicitly.
- `interpolation_nncn` computes the previous chunk number in Bash arithmetic instead of `bc`.
- Remaining findings are intentional or harmless and are not changed: mostly unquoted variables whose values never contain spaces (SC2086/SC2046), intentional word splitting into arrays (SC2206, marked with `# shellcheck disable` where deliberate), `sudo` with redirects to logs you own (SC2024), and `local VAR=$(...)` (SC2155).

Run the checks from any directory (ShellCheck is needed only for the first command):

```bash
bash tests/shellcheck.sh   # gate: no errors, and none of the fixed warning classes may return
bash tests/run_tests.sh    # behavior tests; no extra test framework needed
```

`tests/run_tests.sh` does not load the full `.config`, because it contacts the network. It checks the command-line options (help, unknown options, missing values), the exit codes of `failed`, and the helpers `require_output`, `mkvtoolnix_status`, `safe_remove_dir`, `remove_numbered_frames`, `mp4_to_mkv` and `bluray_to_mkv`; for the last two, `ffmpeg` and `mkvmerge` are replaced by fake scripts. Its work files go to `tmp/tmp-run_tests_<timestamp>_XXXX` inside the repository (`tmp/` is gitignored) and are removed when the tests finish. A few tests run the real `ffmpeg`/`ffprobe` on small generated videos (`probing_gpu`, `sampling_frames`, `encoding_source_chunk`); where those are not installed they print `skipped:` instead of failing, like the `metrics_to_excel.py` tests without the `.venv`. `.github/workflows/checks.yml` runs both commands on GitHub Actions for each push and pull request.
