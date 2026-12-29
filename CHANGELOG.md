# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](http://semver.org/spec/v2.0.0.html).

<!-- insertion marker -->
## Unreleased

<small>[Compare with latest](https://github.com/kamoyl/movies_management/compare/fd4378f30a45e184b8332729e72de01c51f96e39...HEAD)</small>

### Added

- Add BACKLOG.md: the noticed/backlog items of this repository ([04f22d2](https://github.com/kamoyl/movies_management/commit/04f22d20b5d4f8f3224179374402bcd6618bb113) by Kamoyl).
- Add documenting: a LaTeX process document with generated facts (PoC) ([c8d77a6](https://github.com/kamoyl/movies_management/commit/c8d77a6894c584fbcfa45c09b0a12630020f49f8) by Kamoyl).
- Added forgotten script ([fc629f0](https://github.com/kamoyl/movies_management/commit/fc629f03ce12cb7128a694322fae35012c7af3b7) by Kamoyl).

### Fixed

- Fix serialized background jobs and TrueHD frame drop; add timeline.csv ([07e7946](https://github.com/kamoyl/movies_management/commit/07e79461d3ab978b3a02b4a894e750105b419a8e) by Kamoyl).

### Changed

- CHANGELOG: list "Documented" commits too ([cd475bf](https://github.com/kamoyl/movies_management/commit/cd475bf934611df7d359a71eae206eef6f44707a) by Kamoyl).
- changelog_updating: working commit links for ssh-alias remotes ([e4e1a7e](https://github.com/kamoyl/movies_management/commit/e4e1a7e752b35be8901dc186f80dd14ba30ebc98) by Kamoyl).

### Removed

- Remove DAIN and CAIN; README: "Is it worth it?" measurements ([3589f3f](https://github.com/kamoyl/movies_management/commit/3589f3f53142a4a838d099af9bc401b81f730def) by Kamoyl).
- Remove -a and -H, and the HandBrake tunes that never did anything ([e5a6378](https://github.com/kamoyl/movies_management/commit/e5a63784d72ee2c56618e76056996e453fa8d133) by Kamoyl).
- Remove dead commented-out code from .config (shared) ([7a92934](https://github.com/kamoyl/movies_management/commit/7a9293408c19b4d309b2a281c1db8bb3d761ffdc) by Kamoyl).
- Remove the tone_mapping_runtime statistics column ([fe3bc96](https://github.com/kamoyl/movies_management/commit/fe3bc96fc68ad85f91ab95cc6033d826fcb4338e) by Kamoyl).

### Documented

- docs: Planned 3 came up again as a clean-sheet idea, stays closed ([479a303](https://github.com/kamoyl/movies_management/commit/479a3030cb2cc835d19ed4446c90c1198375f280) by Kamoyl).
- docs: -g with interpolation costs +30 % wall time, saves 20 % size ([c9aadee](https://github.com/kamoyl/movies_management/commit/c9aadee7021bc552ae583f02b6aec385f8e7a11a) by Kamoyl).

### Misc

- BACKLOG S62: keep our HandBrake build current (RPM Fusion removed) ([3ac7d95](https://github.com/kamoyl/movies_management/commit/3ac7d95ab3ea628df9fcae1be708aacaca2dbf85) by Kamoyl).
- S61: skip Blu-ray decoy playlists that repeat the same pieces ([0ae92f5](https://github.com/kamoyl/movies_management/commit/0ae92f506bc83ea7fbf75721b5b32f85e93ee49e) by Kamoyl).
- BACKLOG: S32 done (Ray Gunn -11 %), S61 Blu-ray decoy playlist ([8394563](https://github.com/kamoyl/movies_management/commit/8394563a91f341718a0c515f8711f8f19e8ffebf) by Kamoyl).
- S44: Ballerina test runs table (21 runs, times, VMAF, sizes) ([a284fbe](https://github.com/kamoyl/movies_management/commit/a284fbee8c834025b9021194520716efb02d5b47) by Kamoyl).
- BACKLOG: S59 (b) dropped, (a) covers it ([cf125af](https://github.com/kamoyl/movies_management/commit/cf125affb58191bf4ad5e911b0366357a4494eba) by Kamoyl).
- Split points file written atomically, never emptied (S59 a) ([83b368b](https://github.com/kamoyl/movies_management/commit/83b368bc935885c65723bb6bd19a9403078a6678) by Kamoyl).
- packaging: HandBrakeCLI 1.12.0 RPM with bundled SVT-AV1 4.3.1 (S32) ([5cf739b](https://github.com/kamoyl/movies_management/commit/5cf739b83ce8e84219f196a7075cf71fb557f5ed) by Kamoyl).
- BACKLOG: S32 own HandBrake 1.12.0 RPM (SVT-AV1 4.3.1) 39 % faster ([c42fdbf](https://github.com/kamoyl/movies_management/commit/c42fdbf1ef7635854442b06e6ac15284517a7c52) by Kamoyl).
- BACKLOG: S32 measured (SVT-AV1 4.3.0 ~25 % faster than 3.1.2) ([90135f6](https://github.com/kamoyl/movies_management/commit/90135f6036db6288f62d56641f1099a3f4badfd1) by Kamoyl).
- BACKLOG: park S60 (log watchdog is enough for now) ([956836a](https://github.com/kamoyl/movies_management/commit/956836a2d315d83b5a71b9425b53a9bf1d5d4088) by Kamoyl).
- S58: stop a stalled NCNN instead of waiting for it ([c2ce6ca](https://github.com/kamoyl/movies_management/commit/c2ce6cad917960d403cd4380007c82bd682a8732) by Kamoyl).
- BACKLOG: S58 add the stall as seen in the metrics ([b12449a](https://github.com/kamoyl/movies_management/commit/b12449a14b8f1e11491c0245205b1b5f27674f44) by Kamoyl).
- BACKLOG: S59 cause found - disk full while rewriting ([5b27129](https://github.com/kamoyl/movies_management/commit/5b27129156a5721aedd5d90e428d279db434732b) by Kamoyl).
- BACKLOG: S59 empty split points file blocks resume ([38d5686](https://github.com/kamoyl/movies_management/commit/38d5686aec1206ef8707cf210cae9cf0f38e46fd) by Kamoyl).
- BACKLOG: S58 RIFE stall when a GPU falls off the bus ([53b49fe](https://github.com/kamoyl/movies_management/commit/53b49febb4df69a5a1dbf9e956b602b444eb9d70) by Kamoyl).
- interpolation_nncn: estimated finish of the run after each chunk (Planned 11) ([ba01953](https://github.com/kamoyl/movies_management/commit/ba01953492bd225e6989b8f855895e5f821d51e9) by Kamoyl).
- BACKLOG: close S56 (display wrapping, the data is intact) ([6f01e2c](https://github.com/kamoyl/movies_management/commit/6f01e2cf81fb562661e7ebdcffb771144f925716) by Kamoyl).
- BACKLOG: S56 broken lines in statistics.txt ([28c3f66](https://github.com/kamoyl/movies_management/commit/28c3f66e5a01adcc34a3c69d23e29f9cf246f395) by Kamoyl).
- Run lock: the metrics sampler no longer keeps it (BACKLOG S53) ([064ec7b](https://github.com/kamoyl/movies_management/commit/064ec7ba1a4c103ef9c87207301d4dd51b172d95) by Kamoyl).
- Destination space: estimate untagged tracks by bit rate or codec (BACKLOG S55) ([61c0c52](https://github.com/kamoyl/movies_management/commit/61c0c52fb3c4ce672f469f37be5dab591b6e856a) by Kamoyl).
- BACKLOG: close S35 (no tile option) and S54 (-u ignored by v4 models) ([40d29d6](https://github.com/kamoyl/movies_management/commit/40d29d64afdb8b09ee1af90ee33d9ba7f17df7ea) by Kamoyl).
- interpolation_nncn: a rerun with every chunk encoded only joins (S51) ([2cf577c](https://github.com/kamoyl/movies_management/commit/2cf577c958f4af04254183e44c8e86b74a925ba3) by Kamoyl).
- BACKLOG: S52, review README and docs/ for outdated parts ([1af698e](https://github.com/kamoyl/movies_management/commit/1af698ebdd7a5faa7da52160ec6994c83b11476d) by Kamoyl).
- README: split into a short README and docs/ pages ([a725bde](https://github.com/kamoyl/movies_management/commit/a725bdeb26412b6273611038dab4a1a3a8af3da8) by Kamoyl).
- interpolation_nncn: free space at the destination before the join (Planned 10) ([67439a0](https://github.com/kamoyl/movies_management/commit/67439a0ad9390e2a57e32f36bb8f5dddceafc5f7) by Kamoyl).
- interpolation_nncn: a run stopped by the lock no longer cleans the working run's chunks ([a1da9b9](https://github.com/kamoyl/movies_management/commit/a1da9b98385948ddbf1b1f12c0f9e1b0ac7b54ba) by Kamoyl).
- interpolation_nncn: the run lock with flock (S37 follow-up) ([b0c6407](https://github.com/kamoyl/movies_management/commit/b0c640718341d503eeb64ed696c226e2e71f5135) by Kamoyl).
- interpolation_nncn: one run per working directory (S37, S48) ([564b81d](https://github.com/kamoyl/movies_management/commit/564b81d8be2724f37f0c8344adc3c610a40562d2) by Kamoyl).
- interpolation_nncn: check the free space before the split (S49) ([247275b](https://github.com/kamoyl/movies_management/commit/247275bc56af5d3512608d44c077c34e4fbd4ab8) by Kamoyl).
- BACKLOG: S50 - result of the mpv Dolby Vision check ([5239ce0](https://github.com/kamoyl/movies_management/commit/5239ce05395724b195c0bcca26ec5030a4941388) by Kamoyl).
- BACKLOG: S50 research - carry Dolby Vision over to the output ([8ad4f4f](https://github.com/kamoyl/movies_management/commit/8ad4f4f885a5cdfd5066a6476c893ae0e526b99b) by Kamoyl).
- BACKLOG: S42 Spider-Noir test with the keep-HDR default ([fe4f44e](https://github.com/kamoyl/movies_management/commit/fe4f44ec6411eb912e9f6c14c8343c6a78bff868) by Kamoyl).
- BACKLOG: S48 shared part names, S49 no free-space check ([10de0b8](https://github.com/kamoyl/movies_management/commit/10de0b8e7c9cce70e383d2afd98c64e381f7e303) by Kamoyl).
- S42: an HDR video stays HDR by default; -t tone-maps to SDR ([ab4adbe](https://github.com/kamoyl/movies_management/commit/ab4adbe247aee287f30414717df3d6862beba87b) by Kamoyl).
- BACKLOG: S42 -T verdict, grain analysis and -g test ([7e5fbca](https://github.com/kamoyl/movies_management/commit/7e5fbca7b8e9b75b0e44c3ffd603c1b44250de99) by Kamoyl).
- S47: the joined movie gets the source's title, not the first part's ([2637652](https://github.com/kamoyl/movies_management/commit/26376526485735a1a0b04dddeea3b68ad91e1942) by Kamoyl).
- S42: tag the merged frames themselves (setparams), -T is HDR10 now ([d96ffe3](https://github.com/kamoyl/movies_management/commit/d96ffe33f412fd1ab3d7a6c20d57f9263928fa86) by Kamoyl).
- S42 backlog: agreed Ballerina re-run plan ([ae3faee](https://github.com/kamoyl/movies_management/commit/ae3faee8d79e69f13f2e8ffae42608d78732f4f7) by Kamoyl).
- S42 backlog: Ballerina re-encode question ([a5ba649](https://github.com/kamoyl/movies_management/commit/a5ba649044e2324b3d6ff25decf0d3c5ba0ab5b0) by Kamoyl).
- S42: merge processed frames with the correct colour matrix and tags ([6050f69](https://github.com/kamoyl/movies_management/commit/6050f690168df1675be225513cc4ef0c58f1082b) by Kamoyl).
- S46: kernel BUG in amdgpu stopped the Ballerina run (reboot needed) ([f8cf19d](https://github.com/kamoyl/movies_management/commit/f8cf19d90a87067dd1f321c658fd854a7fa8f165) by Kamoyl).
- S42: the user's question whether tone mapping is still needed ([63ff3e1](https://github.com/kamoyl/movies_management/commit/63ff3e109599fb1ce019c147cd9abed0ca4afa66) by Kamoyl).
- S42: the user confirmed the -T fix by eye (HDR label inside the stream) ([80f9c01](https://github.com/kamoyl/movies_management/commit/80f9c010329ae5458dbbe15d9790389787e8e08c) by Kamoyl).
- S45 report note, S43 Ballerina audio at a chunk border explained ([323dd6f](https://github.com/kamoyl/movies_management/commit/323dd6f3ed6296030f2227ce17fd2d97df9e00f0) by Kamoyl).
- BACKLOG S42: the user's viewing result - container re-tag did not change the look ([5c8245c](https://github.com/kamoyl/movies_management/commit/5c8245ca9e211ea949426317b656327f57836e87) by Kamoyl).
- BACKLOG S42: -T output loses its HDR tags (cause of the bad look found) ([771b648](https://github.com/kamoyl/movies_management/commit/771b64863cc53e05ff045488c885ea015d79797b) by Kamoyl).
- BACKLOG S42: the user's test titles for -T (Spider-Noir, The Peripheral) ([b867b27](https://github.com/kamoyl/movies_management/commit/b867b274290e4f5a10aaa981fe0a0bed1571e5ad) by Kamoyl).
- BACKLOG S40: own kernel vs stock Fedora 45 kernel - no measurable difference ([cea42bf](https://github.com/kamoyl/movies_management/commit/cea42bfb79260b2c588a2138b44ea8b895517d6d) by Kamoyl).
- README: why HDR -> SDR tone mapping cannot be reversed; BACKLOG S38, S39, S42 ([7f6ac54](https://github.com/kamoyl/movies_management/commit/7f6ac54a4add187d08f99f36cae1484ba47e12f0) by Kamoyl).
- BACKLOG S37: aim clarified - protect the movie being made or already made ([b5ee8d2](https://github.com/kamoyl/movies_management/commit/b5ee8d2d73f7dc996bbe1999c5c96f5aa14fdf94) by Kamoyl).
- interpolation_nncn -S: the report venv lock is writable in the service (S41) ([e3c90b6](https://github.com/kamoyl/movies_management/commit/e3c90b6f84e48876ecbec82cecb02a49958b6da4) by Kamoyl).
- BACKLOG: S36 and S34 measured - GPU core clock and Mesa on Fedora 45 ([7443507](https://github.com/kamoyl/movies_management/commit/7443507b6b0412bcfcbecbbeba2d3ac0c0dd7070) by Kamoyl).
- S26: HDR10+ re-checked on Fedora 45, HandBrake stays ([833df37](https://github.com/kamoyl/movies_management/commit/833df3713e757fd861ec59e98fb1175f3031c536) by Kamoyl).
- BACKLOG S36: is NCNN limited by the GPU core clock (mining tune)? ([53561e1](https://github.com/kamoyl/movies_management/commit/53561e16c2c3722788ebf0afa72733bb42689969) by Kamoyl).
- BACKLOG S31 measured: the RX 580s do not throttle during NCNN ([bd91f78](https://github.com/kamoyl/movies_management/commit/bd91f78ae2b50a7c929afc88a55a70b16ef3d634) by Kamoyl).
- BACKLOG S29, S30 measured: RAM at rated speed, power profile ~1 % ([5efb717](https://github.com/kamoyl/movies_management/commit/5efb7173f618e3ee04a0ffb3452b67496bdc5a99) by Kamoyl).
- BACKLOG S29-S35: performance options outside the scripts ([7440e69](https://github.com/kamoyl/movies_management/commit/7440e69428c7e5a9d70df9d50b5a5ba8dbccbe9a) by Kamoyl).
- README Planned 12 and 13, BACKLOG S28: three ideas that had no entry ([0f09a8a](https://github.com/kamoyl/movies_management/commit/0f09a8aa8028ea18e216ed4af46ed8cfe4a9c4b4) by Kamoyl).
- tests: skip the real-ffmpeg tests where ffmpeg is missing (BACKLOG S10) ([a230a27](https://github.com/kamoyl/movies_management/commit/a230a272bb56f44356448238e2e59bf4e21d1ae6) by Kamoyl).
- -g help: say that VMAF scores synthetic grain lower (BACKLOG S14) ([0a1354a](https://github.com/kamoyl/movies_management/commit/0a1354af328066a5f1786a9a0f461c29ef76ce12) by Kamoyl).
- README: Planned item 3 closed (measured, not worth it); hdr10plus_tool not planned ([736da43](https://github.com/kamoyl/movies_management/commit/736da43ecd67149f3cb4327c24d74933ef364e4e) by Kamoyl).
- README: final encoder and HDR notes for planned items 3 and 6 ([d582846](https://github.com/kamoyl/movies_management/commit/d582846c936a27b56e77098c79f3bb36c1c3bd7b) by Kamoyl).
- README: HandBrake stays for the final encode (ffmpeg drops HDR10+) ([980d090](https://github.com/kamoyl/movies_management/commit/980d0906dd75c40e972ff5dfd486b31bf2d57802) by Kamoyl).
- README: newer RIFE models measured, rife-v4.6 stays ([043aa3f](https://github.com/kamoyl/movies_management/commit/043aa3f4ba0613bcc4aa94f60bd9fb1f0d7083e3) by Kamoyl).
- -S: no password prompt with passwordless sudo ([31fd993](https://github.com/kamoyl/movies_management/commit/31fd99393328e70a0818cb1c960cb2fe022ff347) by Kamoyl).
- .config synced with get-auditing (report .venv prepared under a lock: .venv.lock, report_venv_preparing); .venv.lock ignored ([bf8c61b](https://github.com/kamoyl/movies_management/commit/bf8c61b211ec520ee19b46e1992ed0324c395349) by Kamil Czarnecki).
- README: scene cut item names the RIFE model and the measurement method ([5a4a7ef](https://github.com/kamoyl/movies_management/commit/5a4a7ef8483c7de1ac3944aca7874dfffd0a9a3e) by Kamoyl).
- Replace the RIFE frame at scene cuts with the last frame before the cut ([8689853](https://github.com/kamoyl/movies_management/commit/86898535e905dfae2d2b37a3555bed52da282030) by Kamoyl).
- Keep only RIFE: remove realsr and the other NCNN methods; fix the PDF tables ([8b1f7f7](https://github.com/kamoyl/movies_management/commit/8b1f7f7b0755a89a3a10832b6db47d231943d142) by Kamoyl).
- config_syncing: a new copy gets the permissions of its source (synced from get-auditing) ([00c1e71](https://github.com/kamoyl/movies_management/commit/00c1e7111e2d5f0edd250b4148c69e607d28c491) by Kamil Czarnecki).
- .var_management: accept -o/-O whose parent directories do not exist (readlink -m, synced from get-auditing) ([50441af](https://github.com/kamoyl/movies_management/commit/50441af634040b5a138fef9d924fcc0b8632cf47) by Kamil Czarnecki).
- .config synced with get-auditing (python_choosing, requirements.txt, moved venv rebuilt) ([09fe5ce](https://github.com/kamoyl/movies_management/commit/09fe5cefa79d02ae58a4489c2167237fd67ce773) by Kamil Czarnecki).
- .config: external IP asked only with -v (shared with get-auditing) ([4785c4d](https://github.com/kamoyl/movies_management/commit/4785c4da8d1a691a6db35c7e7d578c447ddf3207) by Kamoyl).
- Excel: encode and VMAF in the steps-per-chunk chart, striped ([14915d7](https://github.com/kamoyl/movies_management/commit/14915d72ef91d4b3df948909145daf61d5841cba) by Kamoyl).
- README: Planned 11, estimated finish of the run (backlog) ([a5c527d](https://github.com/kamoyl/movies_management/commit/a5c527dbeabd0511bc0823bfd9c1caa2766a11d1) by Kamoyl).
- Excel charts sheet layout, and a plainer final-encode message ([219fafb](https://github.com/kamoyl/movies_management/commit/219fafb6518ed6f4c753e69c895152edab88fe19) by Kamoyl).
- Tell HDR by the transfer function, not by the colour primaries ([2f94afe](https://github.com/kamoyl/movies_management/commit/2f94afed218a043d014c0c2efeb6c5b30a8ef22e) by Kamoyl).
- -g: film grain synthesis for AV1 (opt-in), and -g's real effect corrected ([f3e8bd7](https://github.com/kamoyl/movies_management/commit/f3e8bd70824db964872b7de07a8452ad2004adca) by Kamoyl).
- README: Planned item 10, free space at the destination ([98fb635](https://github.com/kamoyl/movies_management/commit/98fb63580011424d62718828b446b87f52d23cc7) by Kamoyl).
- VMAF models: why the model follows the resolution (README and code comment) ([3af4112](https://github.com/kamoyl/movies_management/commit/3af4112c79f79f96ee4488c0154dd0508f82ca86) by Kamoyl).
- interpolation_nncn help: options named inside descriptions in the option colour ([6ba25ff](https://github.com/kamoyl/movies_management/commit/6ba25ffcb95dc294cfa02bb735afe5fd11b52b9f) by Kamoyl).
- VMAF model by resolution: vmaf_4k_v0.6.1 above 1080p, named in log and report ([0ee93c4](https://github.com/kamoyl/movies_management/commit/0ee93c4f500970e654a9846622312c9f0dcf18aa) by Kamoyl).
- README: -N none VMAF overlap measured (3.8 %, below 10 %), comparison done ([2a27db9](https://github.com/kamoyl/movies_management/commit/2a27db91864f097a067e2380e73e3376230bef66) by Kamoyl).
- -N none: encode each part from the whole movie, so open-GOP splits lose no frames ([a59a3c9](https://github.com/kamoyl/movies_management/commit/a59a3c94269c85a1dabc6a0bec3a177ad30fcb3a) by Kamoyl).
- README: Planned 9, fix option 1 tested and frame-accurate ([8540887](https://github.com/kamoyl/movies_management/commit/85408875ec8f65acf9228dd6503186dbe3dde4ab) by Kamoyl).
- README: cause of the 12 lost frames with -N none, and fix options ([12d2581](https://github.com/kamoyl/movies_management/commit/12d25819f7959ba7e74b460faaf9c6f1c89f9903) by Kamoyl).
- README: Planned 9 corrected with the measured lip-sync shift ([a9d51a2](https://github.com/kamoyl/movies_management/commit/a9d51a26ca521f81cf62b4d3eddb88b91ed67698) by Kamoyl).
- README: chunked vs one-shot VMAF measured; 12 frames lost in the join ([efe53fc](https://github.com/kamoyl/movies_management/commit/efe53fc64a7948023244958b9f6016f717ccf97d) by Kamoyl).
- README: what the VMAF number means; planned VMAF model and film grain ([9bd9138](https://github.com/kamoyl/movies_management/commit/9bd9138ed6b4b99a49ff7f99d3bab878d4f02f61) by Kamoyl).
- README: link to CHANGELOG.md, -N none in the introduction ([63ca03d](https://github.com/kamoyl/movies_management/commit/63ca03dc7155cdc19ca3314cf9b7876607161faa) by Kamoyl).
- interpolation_nncn: encode only (-N none) and the x265 encoder (-c av1|x265) ([db556ab](https://github.com/kamoyl/movies_management/commit/db556abb17524df1fd1dab5d14f94a166e5d440d) by Kamoyl).
- .config synced from get-auditing: reports use the repository's .venv; pyenv removed ([2d29bcc](https://github.com/kamoyl/movies_management/commit/2d29bcc1d7d0087356cb74dd355c741a17eef536) by Kamoyl).
- tests: fix three timing races that failed about one run in three ([73b5b84](https://github.com/kamoyl/movies_management/commit/73b5b84f4b9affb0d89cb93bc96d5867950c0061) by Kamoyl).
- .config: synced with get-auditing (unused tmpfs_creating and LDAPTLS_REQCERT=never removed) ([8d64e55](https://github.com/kamoyl/movies_management/commit/8d64e55b185c1b83400bbf33f233f4570c696caf) by Kamoyl).
- .gitignore: copilot_sessions (the user's link to ~/copilot_sessions) ([9ee9d1a](https://github.com/kamoyl/movies_management/commit/9ee9d1af2ba447fd54a773414a00f82e271a23fc) by Kamoyl).
- interpolation_nncn: Blu-ray folder as input (-i DISC, -P playlist) ([851c305](https://github.com/kamoyl/movies_management/commit/851c30599e7907a99a2693a6a30f3ec1e0ebba5f) by Kamoyl).
- interpolation_nncn: generic process helpers moved to the shared .config ([7e0cfe7](https://github.com/kamoyl/movies_management/commit/7e0cfe75c9d8fdc3f903c1d761ee56652eb78485) by Kamoyl).
- README: backlog item 5, Blu-ray folder (BDMV) as input ([5eedc8a](https://github.com/kamoyl/movies_management/commit/5eedc8aa56cb52804f590f18304086d2529a9c9f) by Kamoyl).
- interpolation_nncn: report of all runs of a video (-R), combined automatically ([debc9fd](https://github.com/kamoyl/movies_management/commit/debc9fd1c8f94c331bd9280f5b05d4fa8bd7608c) by Kamoyl).
- README: RIFE -j re-measured, the default 6:2,2:8 stays ([dcb1c32](https://github.com/kamoyl/movies_management/commit/dcb1c32ca264ae1af5cafc45f9fab936bf70997d) by Kamoyl).
- README: overlapping whole chunks measured, below the 10 % threshold ([584c3f5](https://github.com/kamoyl/movies_management/commit/584c3f51ea6478f41b438194e9de967f3cee0963) by Kamoyl).
- -S: harden the service (systemd-analyze security 9.2 -> 0.6) and cap its memory ([c4dec7f](https://github.com/kamoyl/movies_management/commit/c4dec7f21f5a3fb599d8c3b7814f723ac09dbe89) by Kamoyl).
- README: A/B test of the NCNN pinning and the CCD (chiplet) benchmark ([09abafd](https://github.com/kamoyl/movies_management/commit/09abafdbffac758da4d95bb2992d3b58d2a24e3b) by Kamoyl).
- -S: start the service with IgnoreSIGPIPE=no; README: real result of the pinning ([3af324c](https://github.com/kamoyl/movies_management/commit/3af324cf290a48f250c7838d247f8e92ef2f4365) by Kamoyl).
- Keep the part encode and VMAF off NCNN's cores ([afd02bb](https://github.com/kamoyl/movies_management/commit/afd02bb12b1034ffe26264d388680a4996d193ac) by Kamoyl).
- Explain the slower NCNN: the encode shares cores, not CPU time ([0b1854f](https://github.com/kamoyl/movies_management/commit/0b1854fefa754e222e63ef000caa95306fd59d4c) by Kamoyl).
- Name a mediainfo crash in its log ([bb78548](https://github.com/kamoyl/movies_management/commit/bb78548eaa8f213b9d07643c14287f4170efe3ec) by Kamoyl).
- .config: check for GNU tools first, stop clearly when BSD tools answer ([0d4cecb](https://github.com/kamoyl/movies_management/commit/0d4cecbacc8d075563b7aeacd7201b61d766413a) by Kamoyl).
- Lost GPU: probe it back at doubling intervals, never leave it out for good ([0165f5f](https://github.com/kamoyl/movies_management/commit/0165f5fc072847967f2a7cd2fd0486f916aaa8b7) by Kamoyl).
- Send bash's "Killed" job notice to the step's log, not the screen ([0d38309](https://github.com/kamoyl/movies_management/commit/0d3830960f52ba48a1630e97afd96fe328974408) by Kamoyl).
- metrics.csv: per-card power, temperature and shader clock, with charts ([9681400](https://github.com/kamoyl/movies_management/commit/96814000493654bad44ee2d5830c004c3956c3b6) by Kamoyl).
- Probe a lost GPU again before the next chunk (GPU_RETRY_AFTER_CHUNKS 2 -> 1) ([65df581](https://github.com/kamoyl/movies_management/commit/65df581ce000b4c8b6ace955823e1c84efc68122) by Kamoyl).
- A lost GPU no longer stops the run: continue on the cards which work ([6aeaf56](https://github.com/kamoyl/movies_management/commit/6aeaf563b8f10841ba18a1876aa7be88a08fb1b3) by Kamoyl).
- interpolation_nncn: a chunk's statistics row survives a stopped run ([69ca311](https://github.com/kamoyl/movies_management/commit/69ca3115f75bb1d1c5d79a42eca430c720c7c9e1) by Kamoyl).
- One standard header in every script: SCRIPTS_HOME from readlink -f "$0" ([b088670](https://github.com/kamoyl/movies_management/commit/b0886706d9f8d7f05d560e2c696b3ede4b373bd6) by Kamoyl).
- .config synced from get-auditing: github_release_downloading takes a pinned sha256 ([36249d1](https://github.com/kamoyl/movies_management/commit/36249d1695e865fdd103d8cc54fb5f01681a5e50) by Kamoyl).
- Start-up compresses logs of ended runs; -v messages; polling sleeps dropped ([542fec7](https://github.com/kamoyl/movies_management/commit/542fec7ec88ce7a86707f3e287ebb6d6b2a46900) by Kamoyl).
- Predictable deletion of input frames (no fixed 300-frame margin) ([832ea9d](https://github.com/kamoyl/movies_management/commit/832ea9d082de2dd6255f7f999836bd7aabc2122c) by Kamoyl).
- -S: pass the settings read from the environment to the service ([0b4fbf5](https://github.com/kamoyl/movies_management/commit/0b4fbf5404340f4bbae9091eda51ca21c2eaa85a) by Kamoyl).
- README: Edge of Tomorrow column and work-time row in the State-over-time table ([a968450](https://github.com/kamoyl/movies_management/commit/a9684508ad4f985f9dfaf5989171f5d51f17e63a) by Kamoyl).
- Chunk loop: configurable summary pause, extraction wait off the main path ([f89f817](https://github.com/kamoyl/movies_management/commit/f89f8176fac26d1016bbe18bc57136f9f4573b6d) by Kamoyl).
- README: real-run measurement of PNG level 1 + overlays off ([af2fc4e](https://github.com/kamoyl/movies_management/commit/af2fc4ea4eb6df4734162ddb8ee86e1ac10076fa) by Kamoyl).
- Quote VAR/VAR_OUT for df: free space was empty for paths with spaces ([4cd7dc3](https://github.com/kamoyl/movies_management/commit/4cd7dc3090f8a1c6235af766da59f10a45989499) by Kamoyl).
- Frame extraction: PNG compression level 1 (~35 % faster) ([3ddc003](https://github.com/kamoyl/movies_management/commit/3ddc003d6fc943618f017dc4b8b0f41bf457a644) by Kamoyl).
- Cleanup after a failed run, and of frames left by earlier runs ([cc6e768](https://github.com/kamoyl/movies_management/commit/cc6e76891be3a7c5ef9787aa03500ce4151a24e6) by Kamoyl).
- HandBrake overlays: correct the speed gain (~2 %, not ~32 %) ([2f64de7](https://github.com/kamoyl/movies_management/commit/2f64de7bc8d680c93bb9eb0c0b87410d0cda804d) by Kamoyl).
- HandBrake: SVT-AV1 enable-overlays=0 (fixes the hang at 99.96 %) ([98f6feb](https://github.com/kamoyl/movies_management/commit/98f6feb0515c8249de9284941abe0254a482cd0c) by Kamoyl).
- Background split: remove stale chunks first, remove chunks before -s early; CI installs ffmpeg ([507593d](https://github.com/kamoyl/movies_management/commit/507593dc8d6612788179e2f937c13ec1346a19ea) by Kamoyl).
- Explain Carnival Row's slow preparation (memory, not code); memory default 16 -> 20 GB ([c093b90](https://github.com/kamoyl/movies_management/commit/c093b90917caafe75b1cb9dc13b4bea0accc759f) by Kamoyl).
- Start chunk 001 while the movie is still being split (background mkvmerge) ([cd465d8](https://github.com/kamoyl/movies_management/commit/cd465d894513ff604a0f116895e0201e4ca4bb6a) by Kamoyl).
- README: on-demand chunk cutting measured and rejected, background split planned ([4707e15](https://github.com/kamoyl/movies_management/commit/4707e1551f85b27c407662c3f080468c2d665e9a) by Kamoyl).
- Reuse split points on resume when input and settings are unchanged ([ba94408](https://github.com/kamoyl/movies_management/commit/ba94408c5ceb798efc91cbbfef50e431519895a8) by Kamoyl).
- Make interpolation_nncn safe to edit during a run, GPU-lost hint, report name ([c01080b](https://github.com/kamoyl/movies_management/commit/c01080b8b29128def3a6a04ed47e6b8d3964bbff) by Kamoyl).
- Ctrl+C stops grandchildren, merged marker removed with its part, no stray wc error ([d2d1bd1](https://github.com/kamoyl/movies_management/commit/d2d1bd1741cff515a870a29743cc46510eadeeb9) by Kamoyl).
- report.xlsx also after an error exit (EXIT trap) ([c1f7cd0](https://github.com/kamoyl/movies_management/commit/c1f7cd0eeb51ec92e40d534a7b21f9708554a83a) by Kamoyl).
- memory.csv: memory estimate vs reality per encode; report sheet ([41bd21b](https://github.com/kamoyl/movies_management/commit/41bd21b611e913dc2f9584672bd00d62571d0f64) by Kamoyl).
- HandBrake watchdog; leftover processes listed after Ctrl+C ([4837cd5](https://github.com/kamoyl/movies_management/commit/4837cd5c2dfc895d7df2f7ce2b9e1c578ac4ddcd) by Kamoyl).
- .config synced from get-auditing; config_syncing added ([3f44637](https://github.com/kamoyl/movies_management/commit/3f44637150cbfcf9bf64e7c5037d9b315fce2660) by Kamoyl).
- Metrics sampling, memory warning before the encode, Excel report ([82894a0](https://github.com/kamoyl/movies_management/commit/82894a054ba50c06e24680bde10c87afea075e1b) by Kamoyl).
- README: optimization state over time; metrics planned first ([f73c3c3](https://github.com/kamoyl/movies_management/commit/f73c3c36fc3ae025cab337722202a92dc1c48b4f) by Kamoyl).
- Compress the remaining logs also after Ctrl+C / systemctl stop ([ce3e980](https://github.com/kamoyl/movies_management/commit/ce3e980a8294b8aa2dd069235d413cf3b5a37ac1) by Kamoyl).
- Compress logs with gzip; ToDo list moved from the script header to README ([fb42af2](https://github.com/kamoyl/movies_management/commit/fb42af229fdc9b4b4e2dfa718ad3a5938b365b94) by Kamoyl).
- Frame analysis: 7 sampled frames by seeking instead of decoding the whole chunk ([3d4a2cb](https://github.com/kamoyl/movies_management/commit/3d4a2cb6c50bf62ef3715bae88edca8212b437e1) by Kamoyl).
- recovering_lost_frames: tone mapping before select, recovery took ~8 min per open-GOP split ([b6541d0](https://github.com/kamoyl/movies_management/commit/b6541d0e69524377786e8634dc37fc546553427a) by Kamoyl).
- interpolation_nncn -S: start through /usr/bin/env (SELinux); Ctrl+C removes frame_analysis ([b682fe8](https://github.com/kamoyl/movies_management/commit/b682fe80c034af04698354ff6aa0bf4500fe2f25) by Kamoyl).
- interpolation_nncn -S: run in the background as a systemd service ([1f95de0](https://github.com/kamoyl/movies_management/commit/1f95de0833525f7aeaeac6247eeef9d689fadc9a) by Kamoyl).
- interpolation_nncn: Ctrl+C cleans up, keeping finished chunks ([d283cd3](https://github.com/kamoyl/movies_management/commit/d283cd3dc3088c52eeac80f10b48aa7d77da47c7) by Kamoyl).
- interpolation_nncn: resume by default; -F for a fresh start ([f75f929](https://github.com/kamoyl/movies_management/commit/f75f929c766630082cd51e404989c9cd305b927d) by Kamoyl).
- -E: stop the run after a failed encode; record the encode profile ([3fb04d3](https://github.com/kamoyl/movies_management/commit/3fb04d3db858386932b6b50c8680115848efb5cf) by Kamoyl).
- Space monitor: fix divide by zero and the run-wide peak ([c7a0121](https://github.com/kamoyl/movies_management/commit/c7a012111d65d0410c13bca0c5f99a53224dc7af) by Kamoyl).
- -E join: take audio and subtitles from the source, not the parts ([f18972f](https://github.com/kamoyl/movies_management/commit/f18972f0a5ea354a5e9926aa830431c6b14e8594) by Kamoyl).
- Updated CHANGELOG only ([3a6cd16](https://github.com/kamoyl/movies_management/commit/3a6cd167a550f3884a1379c44747340e48200b36) by Kamoyl).
- Joined movie in sync: recover open-GOP frames, exact frame rate ([b7f0359](https://github.com/kamoyl/movies_management/commit/b7f03598967c43e152176ab1ed115ee8cfcb9153) by Kamoyl).
- updated CHANGELOG ([0a402fa](https://github.com/kamoyl/movies_management/commit/0a402fadbad5472043b2fe7362b9eb5821a70561) by Kamoyl).
- README: add research item for interpolation above 8 bits ([3706956](https://github.com/kamoyl/movies_management/commit/370695631936248d08f5133f73ac50030653a0f0) by Kamoyl).
- interpolation_nncn: split only at keyframes the decoder can start from ([eff9fa3](https://github.com/kamoyl/movies_management/commit/eff9fa3d776bd58e94b1b82af9e3ce5b609eff5d) by Kamoyl).
- README: drop "frames on tmpfs" from the planned optimizations, with measurement ([4630449](https://github.com/kamoyl/movies_management/commit/463044948f7cb6a2f3966fa1c15c447be79eb210) by Kamoyl).
- .gitignore: ignore the local var and download symlinks ([745c3bd](https://github.com/kamoyl/movies_management/commit/745c3bd09171dbb1dff1e4b6c0a5279f6e022517) by Kamoyl).
- interpolation_nncn: split at closed-GOP keyframes, count decoded frames, keep video in sync ([7a987c3](https://github.com/kamoyl/movies_management/commit/7a987c3cbbd63652761cfab3cf6827c731e09ed9) by Kamoyl).
- Final encode of each part (-E), VMAF in the background, frame-analysis fix ([1261d29](https://github.com/kamoyl/movies_management/commit/1261d29ed18d7637456b6640fac61fa8ab3218b2) by Kamoyl).
- Join parts with --append-mode track; fix bc divide by zero; drop debug echoes ([9f45dc6](https://github.com/kamoyl/movies_management/commit/9f45dc6d6645e87275b0910e438fdccc6b482b77) by Kamoyl).
- Updated gitignore ([a03765b](https://github.com/kamoyl/movies_management/commit/a03765bf8ea9c47a0960e65340ba3108934c4973) by Kamoyl).
- Tone mapping inside frame extraction; first complete run on macOS ([0332370](https://github.com/kamoyl/movies_management/commit/033237061d6144b4de5f4907fd676e152f6fac0b) by Kamoyl).
- Free disk space per chunk, fail early on NCNN errors, 4K codec benchmark ([0fbcfad](https://github.com/kamoyl/movies_management/commit/0fbcfad3a91fb8361e23cfcd14b693dca00dc37a) by Kamoyl).
- Selectable lossless intermediate codec; name unsplit results after input ([a1557a5](https://github.com/kamoyl/movies_management/commit/a1557a596d11e77394b545f3cfec1ccc2cb9ff0c) by Kamoyl).
- Use -fps_mode instead of removed -vsync; tidy ToDo header ([923610f](https://github.com/kamoyl/movies_management/commit/923610f2c543a84a58f716b9e12ec51a6645b3cf) by Kamoyl).
- Stop tracking Vim swap files ([8554c76](https://github.com/kamoyl/movies_management/commit/8554c761ef69846f7c57540f935eb3727f9a51ca) by Kamoyl).
- VMAF: compare only original-position frames; use all CPU cores ([aea2e93](https://github.com/kamoyl/movies_management/commit/aea2e93cbc5a570c4f4dd3c3b73ad2e56d0bee34) by Kamoyl).
- Process short videos in one go; add -T to switch off tone mapping ([b590ff5](https://github.com/kamoyl/movies_management/commit/b590ff550b46d2cf2844045a7f98317f249ab22c) by Kamoyl).
- Build NCNN tool when missing; keep test files in a local tmp/ ([d17d896](https://github.com/kamoyl/movies_management/commit/d17d896c0f34a8eaa7ea06d10227f8c87b720fdd) by Kamoyl).
- Use a decimal point for numbers regardless of locale ([f8c1c28](https://github.com/kamoyl/movies_management/commit/f8c1c285da0ea4ae686c3745aa898c224d4f83e7) by Kamoyl).
- Make scripts robust, coherent and tested; add README and CI ([9b64032](https://github.com/kamoyl/movies_management/commit/9b640320b0faaa7e58eaba43300b8114fbda101b) by Kamoyl).
- Tiny yet important changes in regards to syntax, and quality ([64c4783](https://github.com/kamoyl/movies_management/commit/64c4783aa5b719a1410f90d853b898f5ef0874da) by Kamoyl).
- Updating all changes I have done so far ([0cad841](https://github.com/kamoyl/movies_management/commit/0cad841be7cbdb9935184ae78b4ddfe68823ccf5) by Kamoyl).
- * added update full directory ([7a81568](https://github.com/kamoyl/movies_management/commit/7a81568afe1039af7d35cd4653ec3c2a9ce033a4) by Kamil Czarnecki).
- * lots of cleaning ([092c007](https://github.com/kamoyl/movies_management/commit/092c0079935a70f8ee8fd631bde862f560968225) by Kamil Czarnecki).
- * corrected weird issue related to update metadata of the movie ([e545089](https://github.com/kamoyl/movies_management/commit/e5450892a004d8dbdae47e175cf2e5dc1db4de35) by Kamil Czarnecki).
- * corrected minidla restart and refresh ([1bf5c8c](https://github.com/kamoyl/movies_management/commit/1bf5c8c0707d1af21857df6a631075cfea7558a0) by Kamil Czarnecki).
- * Added update of single files, when IMDB is provided, and when not, and if cover url is manually provided ([b2803b7](https://github.com/kamoyl/movies_management/commit/b2803b79868de23c54c0e6e620c62f704ea55d35) by Kamil Czarnecki).
- * completely rewritten code, migrated to functions, to let parameters work ([b918d67](https://github.com/kamoyl/movies_management/commit/b918d67942a044d454e4bcf4df9c23f8285ccdfa) by Kamil Czarnecki).
- * some cleaning ([a5870fa](https://github.com/kamoyl/movies_management/commit/a5870fa776ab4c3c7fdda5d12429e3dd44b70683) by Kamil Czarnecki).
- * first commit ([a9a3d60](https://github.com/kamoyl/movies_management/commit/a9a3d6094afb9321d85fb6ae88aa51f17e5e6cc8) by Kamil Czarnecki).
- Update README.md ([b73be4b](https://github.com/kamoyl/movies_management/commit/b73be4be15df64ff805b570dc1853fc6749582c3) by Kamil Czarnecki).
- Initial commit ([fd4378f](https://github.com/kamoyl/movies_management/commit/fd4378f30a45e184b8332729e72de01c51f96e39) by Kamil Czarnecki).

<!-- insertion marker -->
