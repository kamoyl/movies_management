# Interpolation reference notes

These notes were moved from the header comments of `interpolation_nncn` (the "Documentation" and "Helpers" sections). The open ToDo list stays in the script.

## Further reading

- [HDR tone mapping in IPTV: BT.2390 vs BT.2446 vs Hable, explained](https://nightmaretv.net/learn/hdr-tone-mapping)
- [FFmpeg HDR to SDR tone mapping that doesn't look washed out](https://dev.to/masonwritescode/ffmpeg-hdr-to-sdr-tone-mapping-that-doesnt-look-washed-out-2026-24ie)
- [Understanding container formats: MP4, MKV, TS](https://www.shoutcastnet.com/school/understanding-container-formats-mp4-mkv-ts.php)
- [SVT-AV1 parameters](https://github.com/BlueSwordM/SVT-AV1/blob/master/Docs/Parameters.md)
- [Video encoder comparison](https://colinmckellar.com/2024/01/11/video-encoder-comparison/)
- [How to calculate a VMAF score using FFmpeg](https://salivity.github.io/ffmpeg/article/how-to-calculate-vmaf-score-using-f-fmpeg)
- [VMAF: using FFmpeg (Netflix)](https://github.com/Netflix/vmaf/blob/master/resource/doc/ffmpeg.md)

## AMD GPU monitoring and tuning

```bash
# Show GPU usage
amdgpu_top -n 1 -J | jq

# One line per GPU with its current activity
amdgpu_top --json | jq -c -r '(.devices[] | (.Info | .DeviceName + " (" + .PCI + "): ") + ([.gpu_activity | to_entries[] | .key + ": " + (.value.value|tostring) + .value.unit] | join(", ")))'

# Check memory timings (works only on older cards whose BIOS is not locked)
sudo amdmemtweak --current | grep -E "REF:|GPU [0-9]:" >> "${LOG}/${VIDEO_FILE_NAME}_ncnn_${NCNN_METHOD}.log" 2>&1
```

NCNN thread settings (`-j load:process:save`) measured on the same chunk:

| `-j` value | Time [min] |
| --- | --- |
| `2:2,2:4` | 5:45 |
| `3:2,2:5` | 4:03 |
| `3:3,3:5` | 4:07 |
| `4:2,2:6` | 3:09 |
| `6:2,2:8` (memory REF 5 & 30) | 2:01 |
| `8:2,2:10` | 1:48 |

Re-measured on 17 Nov with the current command (`-g 1,2 -u -m rife-v4.6`, 300 → 600 4K frames of Good Omens S3E1, nothing else running, two rounds each; agreed threshold: at least 5 % faster):

| `-j` value | Time [s] |
| --- | --- |
| `4:2,2:6` | 74.2, 78.0 |
| `6:1,1:8` | 70.2, 70.3 |
| `6:2,2:8` (default) | 68.4, 68.8 |
| `6:3,3:8` | 68.8, 69.5 |
| `8:2,2:10` | 69.3, 68.4 |
| `8:3,3:10` | 68.3, 68.3 |
| `10:2,2:12` | 68.4, 68.4 |

From `6:2,2:8` upwards the times stay within 1 %, so the GPUs, not the threads, now set the pace; the default stays. With the encode running beside NCNN, more threads would only move CPU time from the encode to NCNN, as the pinning A/B test showed (Done item 38).

The GPUs and threads depend on the machine, not on a choice per run, so the script picks them by OS: on Linux `-g 1,2 -j 6:2,2:8` (the two AMD GPUs, tuned above), on macOS `-g 0 -j 1:2:2` (one GPU). A machine with another GPU set can override both with the environment variables `NCNN_GPUS` and `NCNN_THREADS`; `-j` needs one process value per GPU, for example:

```bash
NCNN_GPUS=0,1 NCNN_THREADS=4:2,2:6 ./interpolation_nncn -i "Episode.mkv"
```

The previous chunk's encode and VMAF run next to NCNN, at `nice -n 10`, and on Linux they are also kept off the first `NCNN_FREE_CORES` physical cores (default 4, both threads of each; `taskset`). The encode slows NCNN's CPU threads, which load and save the PNGs, even at the lowest CPU priority, because it shares their cores, cache and memory bandwidth (measured in backlog item 1). `NCNN_FREE_CORES=0` turns this off; it is off as well without `taskset` (macOS) and on a CPU with fewer than twice as many cores.

With a wrong GPU number, NCNN stops at once (`invalid gpu device` in its log); the script reports it immediately instead of after the frame extraction.

**A lost GPU** (NCNN logs `vkQueueSubmit failed -4`, `VK_ERROR_DEVICE_LOST`; on this rig an RX 580 hung with `ring comp_1.0.1 timeout` in the kernel log) no longer stops the run (see [Done](performance.md#done) item 36):

1. NCNN is stopped at the first such line. The other card would go on, but the frames sent to the lost one are missing, so the chunk is done again from its extraction.
2. The lost card is named from the kernel log (`journalctl -k`, a ring timeout of its PCI address since the chunk started; the address comes from the Vulkan device UUID, `vulkaninfo --summary`). Each card not named there is probed: two small test frames are interpolated on it alone, within `GPU_PROBE_TIMEOUT_SEC` (default 60; a working RX 580 needs about 1 s). The named and failing cards are left out, and `-j` keeps the process value of each card left (`6:2,2:8` on `-g 2` becomes `6:2:8`).
3. The chunk is done again on the cards left. When none is left, the run stops (finished chunks are kept). When no card can be named (every probe passes), the chunk is done again on all of them, at most `GPU_MAX_LOSSES` times.
4. A lost card is probed again before every chunk once `GPU_RETRY_AFTER_CHUNKS` chunks (default 1: from the next chunk on) have passed since it was lost, and is used again when it passes. One chunk is enough: in both hangs the kernel's soft reset of the card finished ~0.1 s after the ring timeout (`Successful gfx_v8_0 IP block soft reset`), so only the running NCNN lost its device, not the card; the chunk which hit the hang is still redone without it. Each further loss of the card, or failed probe, doubles the wait, up to `GPU_RETRY_MAX_CHUNKS` (default 8), so a card which keeps hanging costs little, but no card is left out for good. On 15 Nov card0 hung twice within 14 minutes (21:01 and 21:15); then it was left out for the rest of the run, which went on at about 13 minutes per chunk instead of 8, while the next day it ran every chunk fine. With the doubled wait it would have been probed again after 2 chunks, then 4.

**A stalled NCNN** is handled the same way ([Done](performance.md#done) item 64): a card can also fail with no error from NCNN (25 Dec: card0 fell off the PCIe bus, NCNN waited for 4.5 h). When NCNN's log does not grow for `NCNN_STALL_SEC` (default 300 s) while it runs and is not paused by the throttling, NCNN is stopped and steps 2-4 follow. An NCNN which cannot be stopped even with SIGKILL is stuck in the driver: the run stops and says a reboot is needed.

The `gpus` column of `statistics.txt` shows the GPUs which did each chunk, with `(redone Nx)` for a chunk done again. These settings and `NCNN_STALL_SEC` are environment variables, like `NCNN_GPUS`.

NCNN is started through the real path of its executable (symlinks resolved), because it looks for its models (for example `rife-v4.6`) next to the path it was started with; a symlink such as `/usr/local/bin/rife-ncnn-vulkan` would otherwise make every frame fail.

NCNN and the frame extraction run in parallel, and NCNN sees all input frames from the start (empty placeholder files). If NCNN gets closer than `NCNN_EXTRACTION_MARGIN` input frames (default 50) to the extraction, the script pauses it (`SIGSTOP`) and resumes it (`SIGCONT`) once the extraction is twice the margin ahead or finished, so NCNN never reads a frame that is not written yet. Each pause and resume is logged in `LOG/<chunk>_ncnn_<method>_throttle.log`. NCNN starts with the extraction, so one pause at the start of each chunk is normal; more pauses mean the extraction is slower than NCNN.

Between chunks the summary stays on screen for `CHUNK_SUMMARY_PAUSE_SEC` seconds (default 10, `0` = no pause; never under `-S`), for example `CHUNK_SUMMARY_PAUSE_SEC=0 ./interpolation_nncn -i "Movie.mkv"`.

## Blu-ray (BDMV/M2TS) stream details

The `.mpls` playlist describes all streams:

```bash
mediainfo --Output=JSON 00000.mpls | jq -r '.media.track[] | select(.ID == "4769") | .Language + "," + .Format'
```

## Recognizing HDR and SDR

| Field | HDR | SDR |
| --- | --- | --- |
| Transfer characteristics (`color_transfer`) | PQ (`smpte2084`) or HLG | `bt709` |
| Color primaries (`color_primaries`) | `bt2020` | `bt709` |
| Color space (`color_space`) | `bt2020nc` | `bt709` |
| Bit depth | 10 bits or higher | usually 8 bits |

## Tone mapping operators

| Operator | FFmpeg filter | Character |
| --- | --- | --- |
| `bt.2390` | `libplacebo` | ITU standard, broadcast-safe default |
| `hable` | `zscale` + `tonemap` | Filmic curve; keeps shadow and highlight detail |
| `reinhard` | `zscale` + `tonemap` | Brighter output if `hable` is too dark |
| `st2094-40` | `libplacebo` | HDR10+ with dynamic per-scene metadata |

## HDR to SDR (tone mapping)

```bash
# zscale + hable -> 1449 frames in 230.05 s (6.30 fps), 153166.02 kb/s, Avg QP 4.00
ffmpeg -i input.mkv -vf "zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=tonemap=hable:desat=0,zscale=t=bt709:m=bt709:r=tv,format=yuv420p" -c:v libx264 -crf 20 -c:a copy output.mp4

# libplacebo + bt.2390 (used by the script) -> 1449 frames in 216.78 s (6.68 fps), 174360.50 kb/s, Avg QP 3.30
ffmpeg -i "peripheral_video_part_minute_045_for_test-conversion.mkv" -vf "libplacebo=tonemapping=bt.2390:colorspace=bt709:color_primaries=bt709:color_trc=bt709:format=yuv420p" -c:v libx265 -crf 0 -c:a copy "peripheral_video_part_minute_045_for_test-conversion_x265_lossless_libplacebo.mkv"
```

## SDR to HDR (dropped)

Inverse tone mapping was considered and dropped: it cannot restore highlight and color detail that the SDR master never had, so the result only looks brighter. Keeping an HDR source as HDR (the default since 15 Dec) is the better path.

Why the HDR -> SDR step cannot simply be reversed, even though the encode (high VMAF) and RIFE hardly change colours (the user's question, 12 Dec). Tone mapping is built to look good, not to be reversible:

- **Highlights are squeezed.** HDR reaches about 1000+ nits, SDR about 100. Everything from roughly 400 to 1000 nits lands in the top few SDR values, so a reverse can only stretch those few values back: banding, no detail.
- **Colours are squeezed.** Colours outside the SDR range (BT.2020 -> BT.709) are pulled inside it; many different colours become one.
- **The curve changes per scene.** libplacebo measures each scene's brightness and adapts the curve; those values are not saved.
- **Fewer steps.** 8-bit SDR has 256 steps per colour, 10-bit HDR 1024; the lost steps cannot come back.

Saving libplacebo's per-scene settings (or using one fixed curve, which is then known exactly) would only give the reverse the right shape, not the lost detail: where several HDR values (e.g. 600, 700 and 800 nits) became one SDR value, there is no way to know which it was. Like a good summary of a book: it reads well, but the book cannot be rebuilt from it.

So HDR output means not leaving HDR, which is the default since 15 Dec (`-t` tone-maps instead). Before 12-13 it looked bad on most HDR videos. The cause was found (12-13): the processed parts lost their HDR colour tags (BT.2020/PQ), so players showed them washed out; fixed, see [BACKLOG](../BACKLOG.md) S42. Whether RIFE (trained on SDR pictures) handles HDR frames well is still to be watched.

## VMAF (encoding quality)

```bash
# Simplest form: prints the VMAF score
ffmpeg -i encoded.mkv -i reference.mkv -lavfi libvmaf -f null -

# Aligned timestamps, JSON log, explicit model and 24 threads
ffmpeg -i reference.mkv -r 20 -i encoded.mkv -lavfi "[0:v]setpts=PTS-STARTPTS[reference];[1:v]setpts=PTS-STARTPTS[distorted];[distorted][reference]libvmaf=log_fmt=json:log_path=/tmp/turniej_rumba.json:model='path=/usr/share/model/vmaf_v0.6.1.json':n_threads=24" -f null -
```

VMAF scores range from 0 to 100, where 0 is the lowest possible quality and 100 means identical to the reference. A score of 93–95 is generally considered the threshold for "broadcast quality" or "visually lossless": the average viewer cannot tell the compressed video from the source.
