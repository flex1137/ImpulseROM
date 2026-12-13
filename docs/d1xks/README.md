# Impulse ROM — Galaxy Note10 5G Korea (SM-N971N, d1xks) unofficial port

**Unofficial.** This branch ports the Impulse ROM One UI 9 / Android 17 bring-up
(`feature/oneui9`, OneUI9-alpha2, made for the Note10+ `d2s`) to the Galaxy
Note10 5G Korea (`d1xks`, SM-N971N). It is not an official Impulse ROM release
and is not supported by the Impulse ROM, EternityROM or UN1CA developers.

> 한국어 요약: 갤럭시 노트10 5G 한국판(SM-N971N)용 Impulse ROM One UI 9 비공식
> 포트입니다. 공식 Impulse 배포판이 아니며, 원작자들의 지원 대상이 아닙니다.

## Status (2026-12-12, first boot)

| Area | Status |
| --- | --- |
| Boot, One UI 9.0 / Android 17, SELinux enforcing | Works |
| Wi-Fi, Bluetooth | Works |
| S Pen: Air Command, writing | Works |
| Cameras, fingerprint | Works |
| KernelSU-Next (manager v1.0.9) | Works with the kernel from `flex1137/ExtremeKernel` `d1xks-oneui9` |
| Calls, SMS, mobile data | Not tested yet |
| Korean CSC (KOO/SKC/KTC/LUC) | Added in this branch (`zz_korean_csc`), not yet runtime-tested |
| Samsung Notes as a system app | Built in, but not registered at first boot; installs fine as a user app |
| Battery thermistor ADC | Read abnormally (cold) on the first boot, normal after a reboot; under observation |
| Device model shown in Settings | SM-S721B (source device), as on d2s |

## What changed versus `feature/oneui9`

- `target/d1xks`: config and floating features aligned with the d2s One UI 9
  profile (`essi85`, system-as-root, partition ceilings from the Exynos982X
  repartition with `systemsize=9000`/`prismsize=700`), AFC disabled
  (system_server crash), EROFS-aware postinstall.
- `target/d1xks/patches`: `android16_compat` (SDHMS thermal policy name read from
  `sff.sh`; the QHD-only DPI scaling patch dropped, since the d1xks panel is
  1080 wide), `zz_ueventd`, `zz_debug_adb`, and the new `zz_korean_csc`.
- Build scripts: d2s-only gates widened to d1xks (`make_rom.sh`, `debloat.sh`,
  preload); the N975F audio contract validator stays d2s-only.
- `platform/exynos9825/patches/extremekrnl`: `LOCAL_KERNEL_ZIP` to use a
  kernel built from source (ExtremeKRNL v2.0 has no d1xks build, and One UI 9
  needs the `cgroup_sk_clone()` fix).
- `unica/mods/preload/essi85`: `NOTES_ACCEPT_SAMSUNG_SIGNED=true` accepts the
  Samsung Notes version the Galaxy Store serves now when the pinned one is
  gone, but only if it is signed with Samsung's platform-app certificate
  (the same as the stock Note10 `Notes40.apk`).
- `scripts/internal/run_build_d1xks_sequential.sh`: downloads, extracts and
  deletes one firmware at a time (about 50 GB less peak disk), and makes
  signapk's Conscrypt provider optional on arm64 hosts.

## Kernel

Built from `Ocin4ever/ExtremeKernel` `sixteen` (`d1xks.config`, KernelSU-Next
v1.0.9) plus the one-line `cgroup_sk_clone()` fix. Source and build notes:
<https://github.com/flex1137/ExtremeKernel/tree/d1xks-oneui9>.

## Building (Docker on Apple silicon or Linux)

Run inside the builder image (`docker/Dockerfile`) with this checkout in a
**case-sensitive** volume (not a macOS bind mount):

```sh
export LOCAL_KERNEL_ZIP=/path/to/ExtremeKRNL-d1xks.zip   # files/boot.img, dtb.img, dtbo.img
export NOTES_ACCEPT_SAMSUNG_SIGNED=true PATCH_DRIFT_POLICY=skip
export FIRMWARE_PIN_SM_S721B_EUX="S721BXXSFEZJ1/S721BOXMFEZJ1/S721BXXSFEZJ1/S721BXXSFEZJ1"
export IMPULSE_DONOR_BUILD="S721BXXSFEZJ1/S721BOXMFEZJ1/S721BXXSFEZJ1"
export IMPULSE_DONOR_API=37 IMPULSE_DONOR_RELEASE=17
export FIRMWARE_PIN_SM_S711B_EUX="S711BXXSGGZF2/S711BOXMGGZF2/S711BXXSGGZF2/S711BXXSGGZF2"
./scripts/internal/run_build_d1xks_sequential.sh
```

Builds made this way are signed with the public AOSP test keys in `security/`.
Do not distribute them: sign release builds with your own private keys.

## Installing (wipes the device)

1. Unlock the bootloader; the KG/RMM state must not be Prenormal.
2. Flash the EternityROM TWRP OdinPack for N971N (recovery + vbmeta).
3. In TWRP: `Exynos982X_Repartition_v2.zip` with `systemsize=9000` and
   `prismsize=700` (the stock v2 values, 8000/620, are too small for this
   system image), then `Exynos982X_Cleaner_v2.zip`.
4. Flash the ROM zip. Back up `efs`/`sec_efs` first.

## Credits

Impulse ROM (TomasULR), EternityROM (Ocin4ever), UN1CA and the original build
system (salvogiangri), ExtremeKRNL / Exynos 9820 kernel work and the
repartition scripts (ExtremeXT, david42069), KernelSU-Next contributors,
TeamWin, and everyone credited in `README.md`.

## Licensing

The build system code in this repository is GPLv3 (see `LICENSE` and
`NOTICE.md`); this port's changes are GPLv3 too. The kernel is GPLv2.
Samsung firmware and apps included in built ROM zips are proprietary, are
not covered by these licenses, and are not redistributed by this repository.
