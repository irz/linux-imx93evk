# Building for the NXP i.MX93 EVK

This branch is based on upstream Linux 7.4, tag `v7.4` (base commit
`87b69755cfd3`). Use arm64 `defconfig` plus
`arch/arm64/configs/imx93evk.config`; there is no `imx_v8_defconfig` here.
The base is the broad upstream arm64 configuration, not a minimal EVK kernel.
The fragment builds both Ethernet MAC drivers into the kernel for direct
NFS-root boot, along with the I3C core and i.MX93 Silvaco I3C controller
driver. It also enables the external pin multiplexer, i.MX audio card,
MQS, XCVR, and Ethos-U NPU drivers used by the board descriptions.
It enables compact RELR relocation metadata to reduce the uncompressed
`Image` size. The helper retains GCC for compilation and uses `ld.lld`,
`llvm-nm`, and `llvm-objcopy` for linking and binary processing; driver and
platform support are retained.
The earlier v7.4-rc1 build measured 42,682,880 bytes (42.7 MB / 40.7 MiB),
down from 53,627,392 bytes before relocation packing. Its source commits
remain on `backup/imx93evk-7.4-rc1`, and its local build outputs remain under
`build/imx93evk/`. Linux 7.4 uses the separate output directory
`build/imx93evk-7.4/` so the older artifacts are preserved.

Read `build/imx93evk-7.4/include/config/kernel.release` after a build for the
current release. Git automatically appends the local commit identity, and
adds `-dirty` when tracked source files are modified. Always install modules
under that generated release name alongside the matching Image.

Historical hardware testing on v7.4-rc1 reached the Linux console and
observed the temporary ST LSM6DSx I3C probe marker. One run subsequently
failed sensor initialization with error -110; this does not establish
working sensor sampling. Linux 7.4 needs its own hardware validation.

## Build and configuration

The host needs an AArch64 cross compiler and binutils, native GCC, make,
flex, bison, bc, OpenSSL development headers, libelf development headers,
and the LLVM linker/binary utilities (`ld.lld`, `llvm-nm`, `llvm-objcopy`).
These dependencies are available on the host used for this build. The cross
compiler is `aarch64-linux-gnu-gcc` 13.3.0 with binutils 2.42 and LLD 18.1.3.

Run from this directory:

```sh
./build-imx93evk.sh
```

The helper creates `build/imx93evk-7.4/.config` if absent, builds all seven EVK
DTBs listed below, then builds `Image` and modules using the available CPUs.
It preserves an existing configuration. Override `JOBS`, `CROSS_COMPILE`, or
`BUILD_DIR` as needed, for example `JOBS=12 ./build-imx93evk.sh`.
DTB targets run sequentially because separate recursive make invocations
otherwise race on shared base trees and overlays.

To adjust the current configuration or reapply the fragment:

```sh
./build-imx93evk.sh menuconfig
./build-imx93evk.sh imx93evk.config
./build-imx93evk.sh
```

To reset the output configuration to the supplied defaults explicitly:

```sh
make O=build/imx93evk-7.4 ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu- \
    LD=ld.lld NM=llvm-nm OBJCOPY=llvm-objcopy defconfig imx93evk.config
```

The kernel is `build/imx93evk-7.4/arch/arm64/boot/Image`, and DTBs are under
`build/imx93evk-7.4/arch/arm64/boot/dts/freescale/`. The helper records the latest
make output in `build/imx93evk-7.4/build.log`. Compiled modules remain in the
output tree until installed; stage them for a target root filesystem with:

```sh
./build-imx93evk.sh \
    INSTALL_MOD_PATH="$PWD/build/imx93evk-7.4/rootfs" INSTALL_MOD_STRIP=1 \
    modules_install
```

Use the helper, or pass the same `LD`, `NM`, and `OBJCOPY` overrides to every
manual make invocation, including configuration and module installation.
Using the default GNU linker would disable RELR and enlarge `Image` again.

SD/eMMC, ext4, both Ethernet MAC drivers, the serial console, the i.MX93 pin
controller, and the PMIC driver are built in. Wi-Fi, Bluetooth, audio, and other
peripherals use modules, so copy the matching `lib/modules/<kernel-release>`
into the target root filesystem. Firmware and userspace are separate from
this kernel build. NFS-root support and kernel IP autoconfiguration with DHCP
are built in, as are the Ethernet PHY and GPIO-expander drivers needed for
network initialization. The bootloader must supply the NFS server, export,
and network settings in the kernel command line.

## Device trees

The hardware description has three layers:

```text
imx91_93_common.dtsi                 shared i.MX91/i.MX93 hardware
  imx93.dtsi                        i.MX93 additions
    imx93-11x11-evk.dts              includes imx93-11x11-evk-common.dtsi
    imx93-14x14-evk.dts              separate board wiring
```

The SoC files describe addresses, interrupts, clocks, and controllers. The
board files enable controllers and supply pin multiplexing, regulators,
external chips, and connections. The 11x11 common board include is also used
by other board descriptions; it is not a standalone bootable tree.

| DTB | Intended hardware/configuration |
| --- | --- |
| `imx93-11x11-evk.dtb` | Base 11x11-package EVK |
| `imx93-11x11-evk-i3c.dtb` | 11x11 EVK with I3C1 on the I2C1 pads and the WM8962 codec as a legacy I2C device |
| `imx93-11x11-evk-i3c-pure.dtb` | Experimental I3C1 configuration targeting 12.5 MHz SDR with the codec omitted |
| `imx93-11x11-evk-dy1212w-4856.dtb` | 11x11 EVK with the DY1212W-4856 LVDS display assembly, BOE 1280x800 panel |
| `imx93-11x11-evk-mqs.dtb` | 11x11 EVK with MQS audio routing |
| `imx93-14x14-evk.dtb` | Base 14x14-package EVK |
| `imx93-14x14-evk-mqs.dtb` | 14x14 EVK with MQS audio routing |

The package dimensions identify different boards; their DTBs are not
interchangeable. The 11x11 board describes the PCA9451A PMIC and ADP5585
expanders, while the 14x14 board uses PCA9452 and different expander and CAN
wiring. Both use LPUART1 for console output, USDHC1 for eMMC, and USDHC2 for
the removable SD card. The base 11x11 tree also enables both Ethernet MACs,
USB role switching, SDIO wireless, audio, and Cortex-M33 remoteproc.

The display variant combines the base DTB with
`imx93-11x11-evk-dy1212w-4856.dtbo`. The MQS variants combine their respective
base DTB with `imx9-mqs.dtbo`. Kbuild produces complete, merged `.dtb` files,
so these variants do not require a separate overlay application at boot.
MQS disables the conflicting Bluetooth audio card and PDM microphone on
11x11, or CAN1 on 14x14, because they share routing or pins.

The I3C core (`CONFIG_I3C=y`) and Silvaco controller driver
(`CONFIG_SVC_I3C_MASTER=y`) are built in. Use `imx93-11x11-evk-i3c.dtb` to
enable I3C1 with the I2C1 SCL/SDA pads configured as in the reference BSP DTB
at `/home/irz/imx93-evk/imx93-11x11-evk-i3c.dtb`. This variant disables
LPI2C1, sets the legacy I2C transfer rate to 400 kHz, moves the WM8962 codec
to the I3C controller, and updates the sound card to reference that codec.
The codec retains I2C protocol operation; native I3C targets can be discovered
through dynamic address assignment. I3C2 remains disabled.

The pure-I3C experiment omits the codec and its sound card from the device
tree so the I3C core selects pure mode. It requests a 50 MHz I3C1 functional
clock to obtain 12.5 MHz SDR using the Silvaco divider, and retains the 400 kHz
initial broadcast timing. The physical legacy I2C devices on an unreworked
EVK remain connected and may interfere with fast I3C traffic. This variant
is intended for the current lab experiment. Build it in a separate output
directory with `BUILD_DIR=build/imx93evk-7.4-pure ./build-imx93evk.sh`.

The inertial sensor under LPI2C1 is unavailable in this variant, matching
the reference DTB. The BSP reference also moves an ADV7535 HDMI bridge, but
this upstream EVK description has no corresponding HDMI/DSI pipeline, so
that display configuration is not imported. The base EVK and other variants
retain their original I2C routing and disabled I3C controllers.

Configure the bootloader to load the DTB matching the physical board and
attachments alongside this kernel's `Image`. Building a DTB does not select
it in the bootloader, and an older BSP DTB is not a substitute for checking
the bindings expected by this kernel. These sources leave ordinary RAM size
and root filesystem boot arguments to the bootloader; they do reserve CMA
and Cortex-M33 communication memory. A successful build checks compilation,
not board boot, firmware compatibility, or peripheral operation.

## Git history and fork

The development branch is `linux-imx93evk`; the fork remote is `imx93evk`
with URL `git@github.com:irz/linux-imx93evk.git`. The existing `origin` remote
continues to identify Torvalds' upstream repository because this checkout
shares Git storage with other kernel worktrees.

The local rc1 backup branch is `backup/imx93evk-7.4-rc1`. The changes are
separate commits for the I3C DTS, EVK build configuration, and temporary
sensor probe instrumentation. Build artifacts and local validation logs
are ignored and are not part of the kernel Git history.
