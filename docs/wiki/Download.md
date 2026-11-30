# Download

The image is hosted on GitHub Releases:
https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/releases/tag/ISO1-stable

The ISO is 2.6 GiB, above GitHub's 2 GiB per-asset limit, so it is published as four
parts. Download **all four** parts plus the joiner and checksum.

| Asset | Size |
|---|---|
| `NicoOS-27-Extreme-x86_64.iso.part-01` | 700 MiB |
| `NicoOS-27-Extreme-x86_64.iso.part-02` | 700 MiB |
| `NicoOS-27-Extreme-x86_64.iso.part-03` | 700 MiB |
| `NicoOS-27-Extreme-x86_64.iso.part-04` | 567 MiB |
| `JOIN-AND-VERIFY.sh` | 526 B |
| `NicoOS-27-Extreme-x86_64.iso.sha256` | 95 B |
| `NicoOS-27-Extreme-x86_64.iso.manifest` | 389 B |

## Join and verify

Put all files in one folder, then:

```sh
chmod +x JOIN-AND-VERIFY.sh
./JOIN-AND-VERIFY.sh
```

Manually:

```sh
cat NicoOS-27-Extreme-x86_64.iso.part-* > NicoOS-27-Extreme-x86_64.iso
sha256sum -c NicoOS-27-Extreme-x86_64.iso.sha256
```

Windows:

```bat
copy /b NicoOS-27-Extreme-x86_64.iso.part-01 + NicoOS-27-Extreme-x86_64.iso.part-02 + NicoOS-27-Extreme-x86_64.iso.part-03 + NicoOS-27-Extreme-x86_64.iso.part-04 NicoOS-27-Extreme-x86_64.iso
certutil -hashfile NicoOS-27-Extreme-x86_64.iso SHA256
```

Expected SHA-256:
`0a9129cd7cd2e8c88af975c1e41f64b3ed67b741fd281f5a82220607330980ee`

## Write to USB

```sh
# replace /dev/sdX with the USB device (check with lsblk)
sudo dd if=NicoOS-27-Extreme-x86_64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

On Windows use Rufus or balenaEtcher in DD mode. Writing erases the whole device.
