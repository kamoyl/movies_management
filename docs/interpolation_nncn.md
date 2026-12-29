# `interpolation_nncn`

Use this script to process a video in one-minute chunks with the NCNN/Vulkan interpolation executable (RIFE).

```bash
./interpolation_nncn -i "Video.mkv" [options]
./interpolation_nncn -i "Disc.Folder" [ -P 00800 ] [options]   # a Blu-ray folder (BDMV)
./interpolation_nncn -R -i "Video.mkv" [ -o DIR ]   # report of all runs only
```

| Option | Argument | Description |
| --- | --- | --- |
| `-i` | `FILE` | Required input video. MP4 input is converted to MKV before processing. A Blu-ray folder (with `BDMV/`, e.g. `Project.Hail.Mary`) is converted to `<folder>.mkv` first: its longest playlist, with chapters and track languages. See [Blu-ray folder as input](#blu-ray-folder-as-input). |
| `-P` | `PLAYLIST` | With a Blu-ray folder: the playlist to convert instead of the longest, e.g. `00800` (`BDMV/PLAYLIST/00800.mpls`). Exit 2 without a Blu-ray folder or when the playlist does not exist. |
| `-N` | `METHOD` | NCNN method/executable name. Defaults to `rife`; see method notes below. `none`: no NCNN step, each source chunk goes straight to the final encode (needs `-E`, exit 2 without it or with `-t`); see [Encode only](#encode-only--n-none). |
| `-o` | `DIR` | Workspace root for temporary files and logs. Defaults to `$HOME/var`. |
| `-O` | `DIR` | Separate root for extracted/processed frames and related temporary data. Defaults to the `-o` workspace root. |
| `-s` | `NNN` | First three-digit chunk number to process, such as `003`. Defaults to `001`; this lets a run skip earlier chunks. |
| `-F` | — | Fresh start. By default a run resumes: it skips chunks already finished by an earlier run of the same movie and method in this directory (see "Resumable and predictable runs"). `-F` removes those results and processes the movie again; with `-s`, only from that chunk on. |
| `-r` | — | Resume. The default; still accepted so that existing commands work. Cannot be combined with `-F` (exit 2). |
| `-t` | — | Tone mapping: an HDR video is converted to SDR (BT.709, `libplacebo` BT.2390) during frame extraction. Without `-t` (the default since 15 Dec) an HDR video is processed as HDR: the merged frames get the source's colour tags (BT.2020/PQ) and its HDR10 mastering display and content light data (`mkvpropedit`), which HandBrake keeps in the output. HDR10+ and Dolby Vision are not carried over, and `rife-ncnn-vulkan` writes 8-bit frames, so PQ gradients may show banding (none seen on Ballerina, BACKLOG S42). The old `-T` (keep HDR) is refused with exit 2 and a pointer to `-t`. |
| `-k` | — | Keep the intermediate files of finished chunks: the frames-only video in `TMP_OUT` and the chunk's frame directories. Without `-k` they are removed once the chunk is done (its `.done` marker is written). The frames-only video is a full copy of the video track of `_merged.mkv`, so keeping it doubles the space needed per chunk. |
| `-Q` | — | Run the VMAF quality check for each processed chunk (processed chunk = distorted, first input; original chunk = reference, second input). For interpolation (`rife`) only the frames at original positions are compared, because in-between frames have no reference; the score shows what frame merging and encoding lost, not the quality of the interpolation itself. Uses all CPU cores. Requires an FFmpeg build with `libvmaf`; the model depends on the movie's resolution: `vmaf_4k_v0.6.1` above 1080p (wider than 1920 or taller than 1080, so a cropped 4K film counts as 4K), `vmaf_v0.6.1` otherwise; the file in `/usr/share/model/` when it exists (Linux packages), otherwise the model built into libvmaf (for example Homebrew). The model is chosen once per run, shown at the start, in every VMAF line and in the report column (`VMAF [mean, <model>]`). An HDR video compared as HDR (`-N none`, or without `-t`) gets a warning that its score is a guide only. An HDR reference is tone-mapped with the same filter as the extracted frames. VMAF runs in the background with lower priority (`nice -n 10`) alongside the next chunk; the source chunk is kept until its VMAF is done, and the last chunk's VMAF is waited for at the end. Off by default. |
| `-E` | — | Final encode of each part: after a chunk is merged, HandBrake encodes it in the background (`nice -n 10`) alongside the next chunk, with the same settings as `movies_encoding` (SVT-AV1 10-bit, quality 22, preset 5, audio copied). The crop is detected once, from the whole input, and passed to every part (HandBrake's automatic crop differs from part to part). After a successful encode the `_merged.mkv` part is removed (kept with `-k`). At the end the video of the encoded parts is joined with `mkvmerge --append-mode track`, with the audio and subtitle tracks taken from the source movie (the same tracks as the chunks), into `DESTINATION_DIR/<input name>.mkv` (default `/media/ready`) and removed (kept with `-k`). The run stops at start-up if the destination is missing or not writable (exit 1) or the final file already exists (exit 2). With `-Q`, VMAF compares the encoded part (not the merged one) with the source chunk, cropped the same way. A failed encode keeps its merged part and stops the run (exit 1) once the chunk processed alongside it is finished; run again with `-E`. See [Final encode of each part](#final-encode-of-each-part--e). |
| `-c` | `CODEC` | With `-E`: the encoder of the final encode, `av1` (default, SVT-AV1 10-bit as `movies_encoding`) or `x265` (x265 10-bit, quality 18, preset medium, `aq-mode=4`). Without `-E` or with another name: exit 2. See [Encoder of the final encode](#encoder-of-the-final-encode--c). |
| `-g` | — | With `-E`: grain profile (as `movies_encoding -g`: AV1 film grain synthesis). Without `-E`: exit 2. |
| `-S` | — | Silent, as a background service: the same command is started again as a transient systemd service `interpolation-<movie>-<timestamp>` in the system slice, run as your user in the current directory, and the launcher exits 0. All output goes to `LOG/interpolation_nncn_silent_<timestamp>.log`. Needs root or `sudo`: passwordless sudo (`NOPASSWD`) starts it without asking, otherwise sudo asks for your password; otherwise it exits (1, or 127 without `sudo`/`systemd-run`) and suggests running interactively. See [Silent run as a service](#silent-run-as-a-service--s). |
| `-M` | `SIZE` | With `-S`: `MemoryHigh` of the service, e.g. `20G`, `512M` or `50%`. Above it the kernel reclaims memory from the service's processes and slows them down, instead of letting memory run out. No limit by default. Without `-S` or with another format: exit 2. |
| `-R` | — | Report only: writes `VAR/<input name>_report.xlsx` from all runs of the video in the workspace (`-o`) and does nothing else; the video itself is not needed anymore. Takes only `-i`, `-o` and `-v` (otherwise exit 2); exit 1 when no run of the video is found. See [Report of all runs of a video](#report-of-all-runs-of-a-video--r). |
| `-v` | — | Enable verbose diagnostics. |
| `-h` | — | Print usage information. |

The script divides input into MKV chunks of about 60 seconds (`SPLIT_TIME_SEC`) in the current working directory, see [Split points](#split-points). A video of up to 90 seconds (`NO_SPLIT_MAX_SEC`) is not split: it is copied unchanged into one chunk, `video_part_minute_001.mkv`, and processed in one go; `-r`, `-Q`, and the statistics work the same way. It processes chunks from the selected start number, retains per-chunk merged outputs, and removes intermediate chunk data as it completes. Without `-E` the script does **not** create one combined output video. To join the merged parts yourself, take only their video (in `--append-mode track`) and the audio and subtitles from the source movie (add `--audio-tracks`/`--subtitle-tracks` IDs from `mkvmerge -i movie.mkv` to choose them):

```bash
mkvmerge --append-mode track -o joined.mkv \
  --no-audio --no-subtitles video_part_minute_001_rife_50_merged.mkv \
  + --no-audio --no-subtitles video_part_minute_002_rife_50_merged.mkv \
  + --no-audio --no-subtitles video_part_minute_003_rife_50_merged.mkv \
  --no-video --no-chapters movie.mkv
```

Joining the parts' own audio drifts: each part's audio starts at the source's first audio frame after the split (e.g. 20 ms after its video), and mkvmerge adds that start again at every join, see [Done](performance.md#done) item 14. Without `--append-mode track`, mkvmerge starts each part after the longest track of the previous one. A subtitle line that crosses the 60 s split keeps its full length (e.g. until 64 s), so the video gets a gap at that join, and an encoder later shows a frozen picture there. After each chunk, a `~`-separated row is appended to `TMP/statistics.txt` with stage runtimes, the chunk's peak space use (`max_space`, in GB, and as a percent of the estimate), the VMAF mean (with `-Q`), the total chunk runtime, and `gpus`: the GPUs which did the chunk (`2 (redone 1x)` after a lost GPU, see the GPU section below; empty for a row saved by an older version). With `-Q` or `-E` a chunk's row is written once its VMAF and encode are done, so after the next chunk; `encoding_runtime` is the HandBrake encode of the part (`-E`), `quality_check_runtime` is VMAF's own runtime, and `runtime` no longer includes it, because VMAF runs alongside the next chunk. Tone mapping has no column of its own: it is part of the frame extraction, so its time is included in `extracting_frames_runtime`. The columns follow the order the steps run in: `extracting_streams`, `extracting_frames`, `interpolating`, `merging_frames`, `merging_streams`. (Files from older versions have `merging_streams_runtime` before `merging_frames_runtime`; even older ones have an extra second column, `tone_mapping_runtime`, and no `encoding_runtime` column.)

Each step of each chunk also gets a row in `TMP/timeline.csv` (`~`-separated), so the overlap of the steps can be charted:

| Column | Content |
|---|---|
| `video_id` | chunk number; `all` for `joining` (`-E`) and `whole_run` |
| `step` | `preparation`, `extracting_streams`, `extracting_frames`, `interpolating`, `merging_frames`, `merging_streams`, `encoding` (`-E`, HandBrake and mkvmerge), `quality_check` (`-Q`), `chunk` (the chunk's own wall time), `joining`, `whole_run` |
| `start`, `end` | wall clock time to 0.1 s, e.g. `2026-10-29 14:05:07.3` |
| `start_epoch`, `end_epoch` | the same as seconds since 1970, for calculations |
| `duration [s]` | to 0.1 s |
| `chunk [%]` | the duration as a percent of the chunk's `chunk` row, filled in at the end of the run (empty for an interrupted run) |

`encoding` and `quality_check` run in the background alongside the next chunk, so they can end after their chunk and exceed 100 %. Rows are in the order the steps ended. The sum of the step durations (without the `chunk` and `whole_run` rows) divided by `whole_run` is the average number of steps running at the same time.

## Blu-ray folder as input

A disc copy keeps the film in pieces (`BDMV/STREAM/*.m2ts`), and their order, chapters and track languages in playlists (`BDMV/PLAYLIST/*.mpls`). Give the folder as `-i`; it is converted once to `<folder>.mkv` in the same directory, which is then processed like any `.mkv` (the final file and the reports are named after the folder):

```bash
cd /media/download && interpolation_nncn -i Project.Hail.Mary -o var -O var_out -Q -E -S
```

- `mkvmerge` reads the playlist directly: one pass joins the pieces in order and keeps the chapters and track languages (a Blu-ray stores no track names).
- The longest playlist is taken as the film; discs carry dozens of short ones for extras and menus. The run lists the five longest (length, size, the one used); `-P NNNNN` takes another one.
- A playlist that uses the same piece (`.m2ts`) more than once is a decoy and is skipped, with a warning naming it: Spider-Man - Brand New Day has a 4:33:16 playlist that is one 65 s clip 252 times, longer than the 2:25:02 film. If every playlist repeats pieces, the longest is taken, with a warning; `-P` takes a decoy too, with a warning.
- Some discs hide the film among several playlists of the same length, only one of them in the right order. Then a warning lists them; if the result has scenes out of order, run again with `-P`.
- `<folder>.mkv.done` records the playlist converted, so a resumed run reuses the `.mkv`; a different `-P` converts again. `-F` keeps it (it is the input, not a result).
- The free space in the directory is checked first (the `.mkv` is about as big as the playlist's pieces); the log is `LOG/<folder>_bluray-2-mkv.log`.
- The disc copy must be decrypted (e.g. a MakeMKV backup); `mkvmerge` cannot read an encrypted one.

## Report of all runs of a video (`-R`)

Each run writes its own `TMP/<movie>_report.xlsx`. A video is often processed in several runs (stopped with Ctrl+C and continued, restarted with `-s`, run again for a test), so the report of all of them is written too: `VAR/<movie>_report.xlsx`, next to the run directories. It is rebuilt at the end of every run of the video (also after Ctrl+C or an error exit) when there is an earlier run in the same workspace, and on demand with `-R`:

```bash
cd "/media/download/Good Omens" && interpolation_nncn -R -i "S3E1 - The Finale.mkv" -o var
```

- The runs are the `tmp-interpolation_nncn_*` directories in `VAR` whose `movie_name` file names the movie; directories from before it (17 Nov) are recognised by the movie's `_report.xlsx` or `_video_packets.csv` in them.
- A chunk processed in several runs comes from the latest run in which it is complete (it has a `statistics.txt` row); a chunk complete in no run comes from the latest run which has it, for example the last chunk of a stopped run.
- The runs are told apart by the movie only, not by their options. When the same video is run again with other options (a test of `-t`, `-g`, `-c x265`, ...), each chunk comes from the latest run and the combined report shows that run only, without its options. For such tests use each run's own `TMP/<movie>_report.xlsx` (it stays in its run directory), or give each test its own workspace (`-o`).
- Only the runs which supply a chunk are used. Their `metrics.csv` samples are combined (a sample of the same time once, e.g. from files appended by hand), with the columns of all runs; rows repeating the header are skipped.
- Every sheet has a `run` column with the row's run, and the `runs` sheet lists all runs found: used or not, first and last sample, the chunks in the run and those taken from it.
- `metrics_to_excel.py` does the combining: `metrics_to_excel.py RUN_DIR [RUN_DIR ...] OUTPUT.xlsx`; with one directory the report is the same as before.

## Silent run as a service (`-S`)

```bash
./interpolation_nncn -i "Movie.mkv" -E -g -S -M 24G
```

The launcher checks the options, the input and the tools as an interactive run does, so such errors show at once. Then it starts the same command with `sudo systemd-run` and prints the lines below. The service starts with a clean environment, so the launcher passes on the settings read from it: `INTERMEDIATE_CODEC`, `PNG_COMPRESSION_LEVEL`, `NCNN_EXTRACTION_MARGIN`, `NCNN_GPUS`, `NCNN_THREADS`, `NCNN_FREE_CORES`, `GPU_PROBE_TIMEOUT_SEC`, `GPU_RETRY_AFTER_CHUNKS`, `GPU_RETRY_MAX_CHUNKS`, `GPU_MAX_LOSSES`, `RUN_MEMORY_PEAK_DEFAULT_GB`, `METRICS_INTERVAL_SEC` and, when set, `DESTINATION_DIR` (`CHUNK_SUMMARY_PAUSE_SEC` does not apply to a service). `SERVICE_MEMORY_MAX` (default `75%` of RAM) is the service's `MemoryMax`. The launcher prints:

- the unit name, e.g. `interpolation-Smokin_Aces_2006_-2026.11.02-16.50.33` (the movie name with characters systemd does not allow replaced by `_`, and the run's timestamp, the same as in its log directory);
- the log, and how to follow it: `tail -f '<log>'`;
- `systemctl status '<unit>'`, `sudo systemctl stop '<unit>'` and `systemctl list-units 'interpolation-*'`.

Why a system service:

- It survives closing the terminal, an SSH disconnect or a logout.
- It runs in the system slice, not in the user slice that `systemd-oomd` watches under memory pressure.
- It does **not** protect against the kernel's OOM killer, which chooses by memory use, whatever the slice (as with Smokin' Aces, Done item 16). `OOMScoreAdjust` was left out on purpose: protecting the run means the kernel kills something else (e.g. a VM). `-M` (`MemoryHigh`) slows the run down before memory runs out instead.
- `MemoryMax` is always set (`SERVICE_MEMORY_MAX`, default `75%` of RAM, a size such as `40G` works too; another format: exit 2). It is generous on purpose: the tools' peak is ~19 GB in 4K, and the rest of the service's memory is page cache, which the kernel reclaims at the limit. Above it the kernel kills inside the run, not e.g. a VM; systemd then stops the service, so the Ctrl+C cleanup runs.

Hardening (`systemd-analyze security <unit>`: 9.2 UNSAFE without it, 0.6 SAFE with it; a real `-S -Q -E` run worked with every option):

- No network (`PrivateNetwork`, `IPAddressDeny=any`, only `AF_UNIX` sockets, which user lookups through SSSD need). The launcher therefore prepares the report's Python environment first, while it still has the network.
- No privileges: `NoNewPrivileges` (no `sudo` inside the run; it needs none), no capabilities, its own user namespace (`PrivateUsers`), no SUID files, no realtime, no namespaces, `@system-service` system calls without `@privileged`, `MemoryDenyWriteExecute`.
- A read-only system (`ProtectSystem=strict`, `ProtectHome=read-only`, a private `/tmp`). Writable only: the working directory (chunks, parts), `-o`, `-O`, the destination of `-E` (`DESTINATION_DIR`) and `~/.cache` (Mesa's shader cache). They are passed resolved: systemd cannot make a symlinked path writable (the default `~/var` is a symlink on rig2; the unit failed with exit 226, `Failed to set up mount namespacing: Permission denied`).
- Only the GPUs as devices (`DevicePolicy=closed`, `DeviceAllow=char-drm rw`); the kernel, its logs, modules, tunables, clock, hostname and cgroups are protected; other users' processes are hidden.
- Left open on purpose: `@resources` (`taskset`, `nice`), the GPU devices, `/proc/stat` and `/proc/meminfo` (metrics), `AF_UNIX`, and umask 022, as in a terminal (the movies are shared).
- Run as root, the service keeps root's capabilities and user (no `CapabilityBoundingSet=`, no `PrivateUsers`), so it can still write into the users' directories.

Details:

- Root or `sudo` is required, by choice: then the service has what an interactive run has (your user and groups, so the GPU, and `PATH`, `HOME`, `LANG`, `TERM`), and no fallbacks are needed. Run as root, it runs as root.
- `systemctl stop` sends SIGINT to every process of the service, as Ctrl+C does in a terminal, so the Ctrl+C cleanup runs (Done item 18) and finished chunks are kept; the run exits 130. Not to the script alone: bash runs its trap only after its current tool (NCNN, ffmpeg) ends. Whatever still runs after 120 s is killed.
- `IgnoreSIGPIPE=no`: systemd starts services with SIGPIPE ignored, which made every `tool | head -n1` run its tool to the end (Done item 39).
- `--collect`: the unit disappears when it ends, also after a failure; its exit code is in the log.
- To resume, run the same command again (with or without `-S`).
- SELinux (enforcing) works without a policy change or `setenforce`: the service starts `/usr/bin/env bash <script>`, not the script itself. systemd (`init_t`) may not execute a script with a label such as `httpd_sys_content_t` (Smokin' Aces: `Permission denied` at step EXEC), but `/usr/bin/env` is `bin_t`, so the policy's transition `init_t → unconfined_service_t` applies, and that domain may read the script.

## Split points

- Splits are made at closed-GOP keyframes, so every chunk decodes on its own and no frame is lost. An open-GOP keyframe (HEVC CRA, for example) has frames before it in display order that need the previous chunk; with a plain 60 s split those frames were lost and NCNN crashed (see item 10 in [Performance optimization](performance.md#performance-optimization)).
- For each split the script takes the closed-GOP keyframe nearest to 60 s after the previous split, within ±`SPLIT_KEYFRAME_WINDOW_SEC` (default 10), so chunks are 50–70 s long. If there is none, it uses the first keyframe after 60 s and warns. The points are listed in `LOG/<movie>_split_points.log` (`pts closed|open`).
- At such an open split the frames shown just before the keyframe are stored after it, so they land in the next chunk, which cannot decode them. They are **recovered**: while the chunk before the split is prepared, the script finds them in the next chunk (packets shown before its first decoded frame), decodes them from the whole movie (`ffmpeg -copyts -ss`, from a keyframe before them, tone-mapped like the extracted frames), and adds them after the chunk's own frames. Then each part's video ends exactly where its audio ends, and the parts join without drift. It takes ~3 s per open split; log `LOG/<chunk>_recovering_frames.log`. If the recovery fails, the run warns and continues without those frames. See [Done](performance.md#done) item 13.
- Only keyframes the decoder can really start from count. A container may flag ordinary frames as keyframes (Edge of Tomorrow: 239 of 1948 flags, HEVC `TRAIL_R` frames), so the script decodes only the keyframes of the whole video (`ffprobe -skip_frame nokey`, ~22 s for a 2-hour 1080p movie, log `LOG/<movie>_decoded_keyframes.log`) and ignores every other keyframe flag.
- Each chunk's frame count is the number of decoded frames, not packets, so the count always matches the extracted frames.
- A chunk that starts after an open split has no video for its first frames (they were recovered into the previous chunk), so its processed video is placed at the time of its first decoded frame (`mkvmerge --sync`), and picture and sound stay in sync. This also fixes a source whose video does not start at 0 (for example 83 ms), which before led the sound by that much.
- The chosen points are saved in `<movie>_split_points.txt` in the current directory. With `-r`, or `-s` other than `001`, the run stops with exit 2 if the existing chunks were split at other points, or by an older version (chunks marked `.done` but no points file). Then start the movie again with `-F`. Without `-k` the file is removed after the `-E` join. The file is written to a temporary file and renamed, and only when its content changes, so a full disk or a stop while writing keeps the previous file (a run on a full disk once left it empty, and every resume then stopped).
- Line 2 of that file is a fingerprint: the input's size and modification time and the split settings (`SPLIT_TIME_SEC`, `SPLIT_KEYFRAME_WINDOW_SEC`). A resumed run whose fingerprint still matches reuses the saved points and skips the scan (about 90 s for a 4K episode). With `-F`, a changed input or changed settings, or a file of an older version (one line), the points are chosen again.
- The movie is split by `mkvmerge --split timestamps:` in the background (log `LOG/<movie>_splitting_video.log`). Chunk N starts once `video_part_minute_(N+2).mkv` exists, so chunk N+1 is complete for the open-GOP recovery (mkvmerge closes a chunk before it opens the next one), or once mkvmerge has ended. Then the run checks mkvmerge's exit code and that the last chunk written is the expected one (one more than the split points); otherwise it stops with exit 1. Source chunks of an earlier run are removed before the split starts. With `-s`, each chunk before it is removed as soon as it is complete. Ctrl+C also stops mkvmerge and removes the chunks.

## Final encode of each part (`-E`)

```bash
INTERMEDIATE_CODEC=x264_crf10 ./interpolation_nncn -i "Episode.mkv" -E -Q
DESTINATION_DIR="$HOME/ready" ./interpolation_nncn -i "Episode.mkv" -E -g
```

- Each part is encoded while the next chunk is processed (~100 s per 4K 50 fps minute on the Linux rig, against ~6 min per chunk), so the final encode adds almost no time.
- The merged part is only a short-lived intermediate (HandBrake cannot read PNG frames or a pipe). It is removed right after its encode, so even lossless `x264_lossless` needs space for about two parts only.
- A finished part gets a `<part>_encoded.mkv.done` marker: the movie name, and on line 2 the profile (`film` or `grain`; `animation` and `highmotion` from before 22 Nov count as `film`, see Done item 47). With `-E`, encoded parts are skipped, and a merged part without its encode is encoded again. The join needs every part 001…last to be encoded; otherwise it stops with exit 1.
- A failed encode stops the run (exit 1), but only after the chunk processed alongside it is finished and marked, so no interpolation is lost; that chunk's row is saved and written by the next run (Done item 35). Going on would leave one merged part after another (13 GB each at 4K) when the encodes keep failing. Exit code 137 means HandBrake was killed (SIGKILL), most likely by the out-of-memory killer; the run says so (check `journalctl -k | grep -i oom`). Free memory and run again with `-E` (`-g` does not need more memory, measured 22 Nov). Bash's own notice of the killed job (`... Killed  nice -n 10 HandBrakeCLI ...`) is written to the part's HandBrake log, not to the screen; the same holds for the other background steps (frame analysis, track extraction, splitting, VMAF, final encode) when they are killed while the run waits for them.
- When resuming, a skipped part encoded with another profile than this run's (e.g. the run continued with `-g`) gets a warning, and the join lists such parts; markers of older versions have no profile (`unknown`). To encode such a part with the current profile, remove its `_encoded.mkv.done` marker: chunks are split again on every run, so the next run with `-E` processes it again.
- When every part is already encoded (for example the join stopped because the destination was full), the same command does not split the source: it only skips the chunks and joins the parts.
- HandBrake logs: `LOG/<part>_encoded.mkv_handbrake.log`, crop scan `LOG/handbrake_crop_scan.json` (result) and `.log`, join `LOG/<movie>_joining_encoded_parts.log`.
- HandBrake encodes only the video of a part (`-a none -s none`). `mkvmerge` then copies the chosen audio and subtitle tracks (the same language choice as `movies_encoding`) from the merged part; its output follows HandBrake's in the same log. Copying a TrueHD track through HandBrake made it drop one video frame near the start of every part, without a message, see [Done](performance.md#done) item 12. HandBrake's video starts at 0, so the mux places it at the start of the merged part's video (`--sync`), as `merging_streams_mkv` does.
- Copying the audio through HandBrake again would not help with sync: the drift found in a joined movie came from frames lost at open-GOP splits, from a rounded frame rate, and from audio start offsets added at every join, the same with either audio path, see [Done](performance.md#done) items 13 and 14.
- Why per part and not one encode of the joined movie: see the measurement in [Performance optimization](performance.md#performance-optimization).
- **What the VMAF number (`-Q`) means - read before judging settings by it:**
  - VMAF runs after each encode, not alongside it: in the 86 GB Project Hail Mary run (20 Nov, 157 parts, `-N none -E -Q`) it took 2.7 h of 6.9 h (encode 4.1 h). Leave `-Q` out when the time matters. Running it alongside the next encode would save only 3.8 % (measured 22 Nov, see Planned item 4).
  - The model follows the resolution (since 22 Nov, Done item 45): `vmaf_v0.6.1` is made for SDR 1080p seen from 3 picture heights, `vmaf_4k_v0.6.1` for 4K seen from 1.5 picture heights. The 4K model scores higher for the same encode (30 s of Project Hail Mary: 98.25 against 95.35), so compare only scores of the same model: runs before 22 Nov used `vmaf_v0.6.1` for every video. Why it matters (the user's question, 22 Nov: are the old scores still useful as statistics?): yes for ranking, since one model was used for all of them, but the gap between the models is not constant: worst part 121 +5.3 (81.45 → 86.75), median part 037 +3.1 (90.08 → 93.18), the 30 s clip +2.9 (95.35 → 98.25). The two models were trained for different screens and viewing distances, and on 4K the 1080p model marks weak parts down more than good ones: the order of the parts stays, the distances between their scores do not. That is why the model follows the resolution and is named next to every score.
  - VMAF was not trained on HDR (PQ/HLG): for an HDR video it is only a rough guide, not a quality verdict. Project Hail Mary (4K HDR, `svt_av1_10bit` RF 22) averaged 90 (81-96 per part).
  - Chunked against one-shot, measured 21 Nov on Project Hail Mary (the same HandBrake settings; one minute each, the source as reference, frames aligned exactly):

    | Part | Model | Chunked (`-N none -E`) | One-shot HandBrake |
    |---|---|---|---|
    | 121 (worst) | `vmaf_v0.6.1` | 81.45 | 81.42 |
    | 121 (worst) | `vmaf_4k_v0.6.1` | 86.75 | 86.72 |
    | 037 (median) | `vmaf_v0.6.1` | 90.08 | 90.08 |
    | 037 (median) | `vmaf_4k_v0.6.1` | 93.18 | 93.19 |

    No quality difference (±0.03), and the same size (18.42 against 18.48 GB). The 4K model scores 3-5 points higher, the same for both, so it changes the number, not the comparison.
  - Synthesized film grain (AV1 `film-grain=N`) lowers VMAF although it looks right, because the grain is not the same pixels as the source's.
  - `--nlmeans-tune` and `--lapsharp-tune` only tune the denoise/sharpen filters; without `--nlmeans`/`--lapsharp` those filters are off and the tunes do nothing (seen in the HandBrake log: only the frame-rate filter runs). Removed 22 Nov with `-a` and `-H` (Done item 47).

## Encode only (`-N none`)

```bash
./interpolation_nncn -i "Movie.mkv" -N none -E -Q
./interpolation_nncn -i "Movie.mkv" -N none -E -c x265 -g
```

- The chunked pipeline without interpolation: the movie is split as usual, each source chunk is encoded by HandBrake (with the `-E` settings, crop and profile), and the parts are joined into `DESTINATION_DIR/<input name>.mkv`. Resume, `-s`, `-F`, `-Q`, `-S`, the statistics and `-R` work as with an NCNN method.
- No frames, no NCNN tool (not needed, not built), no GPU, no tone mapping: an HDR source stays HDR, and `-t` is refused (exit 2).
- One HandBrake encode at a time: a chunk's encode starts after the previous one is finished, and with `-Q` VMAF compares the encoded part with the source chunk inside the same job. The CPU pinning of the NCNN flow is off, so HandBrake and VMAF use all cores.
- Parts are `video_part_minute_NNN_none_source_encoded.mkv` (with the usual `.done` marker); the statistics row has empty NCNN and space columns.
- Each part is read by HandBrake from the whole movie, not from its chunk file: from half a frame before the chunk's first frame, for the chunk's frame count less a quarter frame (`--start-at`/`--stop-at` in pts, `source_chunk_range`). A chunk starting at an open-GOP keyframe (used only when no closed one is near, see [Split points](#split-points)) begins with frames that reference the chunk before; read from the chunk, HandBrake dropped them (2 frames at each of 6 splits of Project Hail Mary, Done item 44). The chunk file still decides the audio and subtitle choice. With `-Q` VMAF compares the part with the same range of the movie. After each encode the part's frame count is checked against the chunk's; a difference is a warning, because it moves the picture against the sound from that part on. A movie whose video does not start at 0 is encoded from the chunk files, with a warning.
- VMAF of an HDR source compares PQ with PQ; the model is made for SDR, so the score is for comparison only.

## Encoder of the final encode (`-c`)

- `-c av1` (default) uses the `movies_encoding` settings; `-c x265` the x265 10-bit line kept in `.config_video` (`handbrake_encode_settings`). `movies_encoding` itself has no `-c` and encodes AV1.
- The part's marker gets the encoder on line 3. Markers of older versions have none and count as `av1`.
- Parts of two encoders cannot be joined into one video track. When resuming with another `-c`, a part encoded with the other encoder gets a warning, is removed and encoded again; the join stops (exit 1) when a part of another encoder is still there.


## Intermediate codec, methods and examples

The processed frames of each chunk are encoded into an intermediate video. HandBrake (`movies_encoding`) makes the final encode later. Choose its codec with the `INTERMEDIATE_CODEC` environment variable. The script checks the name and the FFmpeg encoder at start-up: an unknown name exits with `2`, and a missing encoder exits with `127`.

| `INTERMEDIATE_CODEC` | FFmpeg settings | Size per 60 s chunk, 4K* | VMAF* |
|---|---|---|---|
| `x264_lossless` (default) | `libx264 -qp 0 -preset ultrafast` | ~10.9 GB | 99.99 (lossless) |
| `ffv1` | `ffv1 -level 3 -slices 24` | about 0.8 × x264 lossless | lossless |
| `x264_crf10` | `libx264 -crf 10 -preset veryfast` | ~900 MB | 97.9 |
| `svtav1_crf10` | `libsvtav1 -crf 10 -preset 8` | ~330 MB | 93.3 |

\* Chunk 029 at its native 3840×1600, interpolated to 50 fps; see [Performance optimization](performance.md#performance-optimization) for times and the full comparison. Before this setting existed, the encoder was SVT-AV1 with `rc=1`, which is VBR at only about 2 Mbps (lossy).

The lossless codecs need a lot of disk space. At 4K, that is about 11 GB per minute of output, or ~1.3 TB for a 2-hour movie, because every per-chunk `_merged.mkv` is kept (with `-E` each one is removed after its encode). At 1080p it is roughly a quarter of that. If space is short, use `x264_crf10` (about 12× smaller, VMAF 97.9):

```bash
INTERMEDIATE_CODEC=x264_crf10 ./interpolation_nncn -i "Movie.mkv"
```

`interpolation_nncn` supports two methods: `rife` (the default, doubles the frame rate with the `rife-v4.6` model) and `none` (encode only, with `-E`). All the other NCNN methods were removed (Done items 51 and 52): DAIN and CAIN on 28 Nov, and on 29 Nov `realsr` with the unreachable `realesrgan`/`srmd` settings and the rejected `ifrnet`, `Real-ESRGAN`, `srmd`, `waifu2x`, `realcugan` and `zimage` names. None was used in any run or had a test; RIFE is the better choice overall (general knowledge, not measured here: DAIN is very slow, CAIN smears fast motion), and upscaling is a different job from interpolation. Any other `-N` value stops with exit code 2.

Examples:

```bash
# Interpolate with the default RIFE method
./interpolation_nncn -i "Episode.mkv"

# Use a separate workspace
./interpolation_nncn -i "Episode.mkv" -o "$HOME/video-work"

# Start processing from chunk 003 and store frame data on another volume
./interpolation_nncn -i "Episode.mkv" -N rife -s 003 -O "/mnt/fast-storage"

# Start the movie again from scratch (an earlier run's results are removed)
./interpolation_nncn -i "Episode.mkv" -E -F

# Also calculate VMAF for each processed chunk
./interpolation_nncn -i "Episode.mkv" -Q
```
