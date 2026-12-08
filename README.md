# Dreamweaver

**Dreamweaver** is a Debian and Devuan based distribution focused on minimalism and free software.

![screenshot.png](./pics/screenshot.png)

## Principles

- **Minimal**: dwm on Xorg, started at login without a desktop environment or display manager.
- **Free software by default**: packages come from `main`, plus `non-free-firmware` for device firmware. Proprietary software such as Steam is opt-in, through the gaming set or `-g`.
- **Debian or Devuan**: one image per base, and both install the same system.
- **No systemd on Devuan**: the Devuan image installs with a non-systemd init.
- **Secure Boot kept**: the Debian image boots its installer with Secure Boot on, through Debian's own signed boot chain.
- **Signed**: every image and the install script are signed with the Dreamweaver key, and so are the dotfiles, dwm, st, dmenu and sxac releases the installer downloads.

The [FAQ](docs/faq.md) covers requirements, installing, encryption, updates and drivers.

## Download

### ISO

Installer images are built from the current Debian and Devuan netinst releases, and the notes of each release give their versions. Both boot on BIOS and UEFI machines. The Debian image keeps the upstream signed Secure Boot chain, and the Devuan image needs Secure Boot off, as upstream Devuan does.

- [Debian based image](https://github.com/h3nc4/Dreamweaver/releases/latest/download/dreamweaver-debian-amd64.iso)
- [Devuan based image](https://github.com/h3nc4/Dreamweaver/releases/latest/download/dreamweaver-devuan-amd64.iso)

The release page also has the same images under versioned names, such as `dreamweaver-4.1.0-debian-amd64.iso`, and a list of every package an install gets with a link to its source, such as `dreamweaver-4.1.0-debian-packages.md`.

To verify the integrity of a downloaded image, run the following:

```console
$ iso=dreamweaver-debian-amd64.iso
$ wget "https://github.com/h3nc4/Dreamweaver/releases/latest/download/${iso}"
$ wget "https://github.com/h3nc4/Dreamweaver/releases/latest/download/${iso}.asc"
$ wget -qO- https://h3nc4.com/dreamweaver.asc | gpg --import
$ gpg --verify "${iso}.asc" "${iso}"
```

If you see an output similar to the following, the image is verified:

```
gpg: Signature made Sun Feb 16 18:40:30 2025 UTC
gpg:                using RSA key 3BC15CA502A834A6927527DA6B8614EABCBC4AA4
gpg: Good signature from "Dreamweaver <me@h3nc4.com>" [unknown]
```

`SHA256SUMS` lists a checksum for every file in the release, and `SHA256SUMS.asc` signs it. With both in the directory of the download, one signature check verifies the files beside them.

```console
$ wget https://github.com/h3nc4/Dreamweaver/releases/latest/download/SHA256SUMS
$ wget https://github.com/h3nc4/Dreamweaver/releases/latest/download/SHA256SUMS.asc
$ gpg --verify SHA256SUMS.asc SHA256SUMS
$ sha256sum --ignore-missing -c SHA256SUMS
```

### Script

Dreamweaver can also be installed on an already running Debian or Devuan machine.

```console
$ wget -qO- https://github.com/h3nc4/Dreamweaver/releases/latest/download/dreamweaver.tar.gz | tar xzf -
$ Dreamweaver/install
```

## Usage

### dwm on Xorg

Press `super + right shift` to open a menu and search any application.

For a full keybind list, press `super + q` to open a terminal and type:

```console
$ man dwm
```

## Flags

An image built from this repository asks two questions during the installation, in the text and the graphical installer alike. The first picks the session, offering **Xorg** or **headless**. The second picks any optional software sets, and takes more than one.

Answering neither installs the default: dwm on Xorg, plus the core packages.

### Script flags

Installing on an already running system, the same choices are flags:

- **`-o`**: include extra software.
- **`-d`**: install development software.
- **`-g`**: install gaming software and permit proprietary packages.
- **`-v`**: set up virtualization tools (QEMU, KVM, libvirt).
- **`-h`**: headless, with no graphical session. Overrides `-x`.
- **`-x`**: install the Xorg session. The default unless `-h` is given.
- **`-m <mirror>`**: use this one Debian or Devuan mirror. If omitted, the default is:
  - `https://deb.debian.org/debian/` on Debian, or
  - on Devuan, the HTTPS mirrors in `mirrors/devuan.list`, installed as `/etc/apt/mirrors/devuan.list` and read through apt's `mirror+file:` method. It lists only mirrors that serve Debian's packages themselves rather than redirecting to `deb.debian.org`, and `scripts/devuan-mirrors.sh` regenerates it. The install leaves out any mirror that cannot serve its `InRelease` within a few seconds, and installs the whole list when none can.

The installation is a set of numbered steps under `install.d/`, and any of them can be run on its own. Running `./install` again is safe. Each step is written so that a second run repeats only what a first run left undone.

```console
$ ./install --list                  # the steps, in order
$ ./install --dry-run -d            # what -d would run, without running it
$ ./install --only 070-packages     # just the packages
$ ./install --from 090-firefox      # resume from a step
```

The package set is defined in `packages/`, one file per category, with a per-distribution file alongside it where the two bases differ.

## Debian packages

Dreamweaver is also built as Debian packages, from the sources in `deb/`:

- **`dreamweaver-base`**: the `os-release` identity, `/etc/issue` and the GRUB defaults. It diverts the files `base-files` owns, so removing it brings them back.
- **`dreamweaver-branding`**: the wallpaper and the GRUB background.
- **`dreamweaver-archive-keyring`** and **`dreamweaver-apt-source`**: the signing key and the sources entry for the `dreamweaver` suite of `apt.h3nc4.com`, which serves both bases.
- **`dreamweaver-<set>`**: one metapackage per file in `packages/`, which pulls in that set.

Both the images and `./install` add `apt.h3nc4.com` and install `dreamweaver-base` with the metapackage of each chosen set, so `apt upgrade` moves an installed system to the next release. If `apt.h3nc4.com` does not answer, the install stops at `070-packages`, and `./install --from 070` resumes it once it does.

## Building

The dev container provides the toolchain, so Docker is the only thing the host needs.

```console
$ ./scripts/build-dev-image.sh      # once
$ ./scripts/build-iso.sh            # both images
$ ./scripts/build-iso.sh -d devuan  # just one
$ ./scripts/build-debs.sh           # the Debian packages, in the dev container
```

The images are written to the repository root and the packages to `dist/`. Open the repository in a dev container instead to get `xorriso`, QEMU, OVMF, `lintian` and the linters, then see [docs/development.md](docs/development.md) for how to work on it.

## License

<!-- vale off -->

Dreamweaver is free software. You can redistribute and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License or (at your option) any later version.

Dreamweaver is distributed in the hope that it will be useful, but **WITHOUT ANY WARRANTY**; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

For further information, please see the [LICENSE](LICENSE) file.
