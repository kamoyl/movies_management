# Backlog and "noticed" list

Small items noticed while working on these scripts: bugs, risks, ideas, checks. Each is triaged
first (do now, backlog, drop) and gets its status here. Features are planned in the README
([Planned](README.md#planned-in-agreed-order)) and recorded when done
([Done](README.md#done)); the history of changes is in [CHANGELOG.md](CHANGELOG.md).

Status: **open**, **next** (agreed for a coming session), **proposed** (waits for a decision),
**done**, **dropped**. IDs (S…) are kept from the earlier shared list, so older notes still match.

## Open

| # | Item | Noticed | Status |
|---|---|---|---|
| S27 | Idea: the "new edges" detector of S21 as a quality score per chunk (frames with edges that neither neighbour has) | 11-29 | open |
| S28 | Idea: the share of the intermediate encode in a chunk's time (from `timeline.csv` of earlier runs) decides whether "skip the intermediate encode" is worth designing (with Planned item 6) | 12-04 | open |
| S32 | Performance: newer SVT-AV1 inside the self-built HandBrake (2024 build, SVT-AV1 3.1.2): newer releases may be faster at the same preset; compare speed, size, VMAF on one clip. Estimate unknown; check: ~1 session | 12-07 | open |
| S33 | Performance: PGO (profile-guided optimization), LTO, `-march=native` for SVT-AV1/HandBrake (self-built anyway). Hot loops are hand-written SIMD assembly, which PGO does not touch, so expected 0-5 %; matters most with `-N none`. Test: normal vs PGO build, train on one clip, measure another, output must be bit-identical. ffmpeg stays from signed dnf. Check: ~1 session | 12-07 | open |
| S35 | Performance: rife-ncnn tile size (`-t`, auto now) on 4K and 1080p frames. Estimate small; check: short benchmark | 12-07 | open |
| S37 | A second start of the same movie (the user ran `interpolation_nncn -i Ballerina.mkv ... -S` twice by mistake, stopped the second): both runs would write into the same chunk folders and damage them. Options: (a) a lock per movie in the working folder, the second start stops with "already running (PID/unit ...)", covers `-S` and interactive runs, ~25 min + tests; (b) check only the `-S` unit names, ~10 min, misses interactive runs. Lean: (a) | 12-08 | next |
| S38 | Interpolation artefacts with thin repeating structures: a fence and a person running behind it (camera moving the same way or still) - parts of the person appear in place of a bar; visible only at ~30 % speed with pause. A known RIFE weakness (repeating bars confuse the motion estimate, plus occlusion). Next: note the scene (movie + time) as a test scene for newer models (S20) and for the S27 detector | 12-08 | open |
| S39 | The user's question: why not take the HDR data from the source (primaries, transfer, mastering display, MaxCLL, HDR10+) and re-apply it to the SDR-processed output? Short answer: the metadata can be copied, but after tone mapping the pixels are SDR, so labelling them HDR shows wrong colours/brightness; real HDR output needs the interpolation itself in HDR. Full answer: first item of the next movies session | 12-08 | next |
| S40 | First run on Fedora 45 with the stock Fedora kernel (normally the user's own build, `/usr/local/bin/kernel_compilation_new_03`): optionally compare its chunk times with earlier runs on the own kernel from `timeline.csv`. Estimate: small difference expected; check ~15 min | 12-08 | open |

## Done (recent, for reference)

| # | Item | Noticed | Status |
|---|---|---|---|
| S41 | `-S` runs skipped the report: ".venv.lock: Read-only file system" (seen 12-04, 12-07, 12-09). Cause: the `.config` sync of 12-01 (bf8c61b) put the report venv under a lock file in the repository, which is read-only inside the `-S` service (ProtectSystem=strict); deleting the lock did not help (the launcher creates it again). Fix: the lock file is one of the service's writable paths; checked with systemd-run (same protections: "Read-only file system" before, lock taken after) | 12-12 | done 12-12 |
| S36 | Is NCNN (RIFE) limited by the GPU core clock? The cards run a mining tune (the user's): core 1179 MHz instead of ~1340 (the last 340 MHz cost almost double the power), memory 2200 instead of 2000 MHz. Safe test (lowering, not raising): the 300 -> 600 4K frame NCNN benchmark at the 900 MHz state vs 1179 MHz. If time scales with clock, 1340 MHz would give up to ~13 % at ~double power - then the user decides; if not, nothing to gain. Estimate: RIFE is convolutions, likely more core-bound than mining; check: ~15 min, root for the sysfs clock state | 12-07 | done 12-12: NOT core-bound. Same 4K frames, same NVMe dir: 1179 MHz (auto) 50.7 s, 900 MHz 55.2 s - 24 % lower clock costs only ~9 %. 1340 MHz (+14 %) would give ~3-4 % at ~double power: not worth it, keep the mining tune |
| S34 | Performance: newer Mesa/RADV Vulkan driver for rife-ncnn (comes with Fedora 45, see S26): compare NCNN time per chunk before/after. Estimate unknown; check: free with the upgrade | 12-07 | done 12-12: inconclusive but faster. 300 -> 600 frames now ~51 s vs ~69 s in Nov (pre-F45), but frames/source differ, so not attributable to Mesa alone; no further check (not worth it) |
| S26 | After the Fedora 45 upgrade: does the new ffmpeg's `libsvtav1` (and `libx265`) keep HDR10+? Test: a 3 s clip of Blade Runner 2099 S1E1 (Dolby Vision + HDR10 + HDR10+), `mediainfo --Inform='Video;%HDR_Format%'` of a HandBrake and an ffmpeg encode. If yes, see S22 again. Also check that `HandBrakeCLI` still runs | 12-04 | done 12-12: on F45 (ffmpeg 9.0.3, SVT-AV1 3.1.2, x265 4.3) ffmpeg still drops HDR10+ (AV1 and x265); HandBrakeCLI runs and keeps it -> HandBrake stays (README) |
| S31 | Performance: RX 580 power/clock profile and throttling during NCNN (`metrics.csv` already has GPU clock, power, temperature). Estimate 0-10 % for NCNN; check: read existing metrics | 12-07 | done 12-07: measured, no throttling - run of 12-05 (S02E08, 4441 samples), while NCNN ran: both cards 100 % busy, clock always 1179 MHz (the highest of their 4 clock states), power median 90/93 W of the 170 W cap, temperature median 61/71 °C, max 72/79 °C. card0 idle refuses sysfs reads ("busy"): it is asleep (D3hot), normal |
| S29 | Performance: RAM speed - is the XMP/EXPO profile on in the BIOS (`sudo dmidecode -t memory`: configured vs rated speed)? Memory bandwidth is the suspected remaining cause of NCNN slowing next to the encode (Planned item 1). Estimate: could be 5-15 % if it is off; check: 1 command | 12-07 | done 12-07: measured, nothing to gain - all 4 modules (CMK32GX4M2E3200C16, 4x16 GB) run at the rated 3200 MT/s, XMP is on |
| S30 | Performance: CPU governor and boost (`cpupower frequency-info`, PBO in the BIOS). Estimate 0-5 %; check: 1 command | 12-07 | done 12-07: measured, not worth it - amd-pstate-epp, tuned "balanced" (EPP balance_performance) vs "throughput-performance": 10 s 4K clip, SVT-AV1 preset 5, 2 runs each: 13.69/13.55 s vs 13.51/13.46 s (~1 %, noise), identical output; balanced stays |
| S10 | 7 tests fail on a machine without a GPU and the full ffmpeg (GPU probe, `sampling_frames`, VMAF); the same before and after 50441af. Check where a GPU and ffmpeg exist (rig2) or in CI | 11-27 | done 12-04: reproduced on rig2 by hiding ffmpeg (the same 7 fail); all pass on rig2 and in CI; without ffmpeg the 3 blocks now print `skipped:` |
| S14 | `-g` help line: add "VMAF scores grain lower, judge by eye" (the grain profile lowers VMAF by design, Done item 46) | 11-28 | done 12-04: added to the `-g` help of `movies_encoding` and `interpolation_nncn` |
| S22 | HandBrake -> ffmpeg for the final encode (same SVT-AV1 library). Without HDR10+ the AV1 video is bit-identical, the ffmpeg crop scan matches on 42 of 47 movies, but ffmpeg drops HDR10+ (AV1 and x265) | 11-29 | done 12-04: HandBrake stays ([README](README.md#why-handbrake-and-not-ffmpeg-for-the-final-encode-measured-29-nov-and-4-dec), Done item 56) |
| S16 | Old measurement folders in `tmp/` (grain, VMAF): results already in the README | 11-28 | done 12-04 (all of `tmp/` removed, ~1.5 GB) |
| S24 | `-S` asked for the sudo password despite NOPASSWD (`sudo -v` needs every entry NOPASSWD) | 12-03 | done 31fd993 (Done item 54) |
| S20 | Newer RIFE models (v4.18-v4.26, TNTwise fork) against `rife-v4.6`, compared with the real frames | 11-29 | done 12-03: within ±0.5 dB, v4.22 hangs the RX 580, `rife-v4.6` stays (043aa3f, Done item 55) |
| S21 | "Stairs" in fast motion: 13 of the 25 worst frames were RIFE morphs across scene cuts | 11-29 | done 8689853: at a cut the original frame is copied (Done item 53); user: ~90 % better |
| S13 | `realsr` (upscaling) never used and untested | 11-28 | done 11-29: removed (8b1f7f7, Done item 52) |
| S11 | 50441af (`.var_management` `readlink -m`): CHANGELOG not regenerated, not pushed | 11-27 | done 11-28 (267174f, pushed) |
| S1 | No `changelog_updating` script | 11-25 | done 11-28: `source ./.config; changelog_updating "$PWD"` is enough |
