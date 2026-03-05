# xcp-ng-amdgpu-patch

Patches and scripts to enable AMD Phoenix iGPU (Radeon 780M) passthrough on XCP-ng / Xen.

For the full write-up, see: [Getting AMD Phoenix iGPU Passthrough Working on Xen / XCP-ng](https://medium.com/@timemaster5/getting-amd-phoenix-igpu-passthrough-working-on-xen-xcp-ng-8856593f9c0d)

---

## Background

XCP-ng's `qemu-wrapper` has two bugs that prevent AMD iGPU passthrough from working:

1. **`platform:device_model_args` is silently ignored** — extra QEMU arguments passed via XenStore are never appended to the QEMU command line. A bug report has been filed with the XCP-ng project.
2. **`platform:vga=none` does not suppress VGA emulation** — instead of removing the emulated VGA device, it replaces `-device VGA` with `-device cirrus-vga`, which still occupies the legacy ROM region at `0xC0000` ([xcp-ng/xcp#744](https://github.com/xcp-ng/xcp/issues/744)).

Both bugs are fixed by the patch in this repository.

The workaround also requires injecting the GPU VBIOS into the legacy ROM region, because Xen's `xen-pci-passthrough` does not expose the PCI Expansion ROM BAR to the guest. This has been reported upstream at [xcp-ng/xcp#786](https://github.com/xcp-ng/xcp/issues/786).

---

## Repository Structure

```
patches/
  qemu-wrapper-amdgpu-passthrough.patch   # Patch for /usr/lib64/xen/bin/qemu-wrapper
scripts/
  configure-vm.sh                         # Sets the required XenStore VM parameters
README.md
```

---

## Applying the Patch

> Tested on XCP-ng 8.3. The `qemu-wrapper` path may differ on other versions.

```bash
# Back up the original
cp /usr/lib64/xen/bin/qemu-wrapper /usr/lib64/xen/bin/qemu-wrapper.bak

# Apply the patch
patch /usr/lib64/xen/bin/qemu-wrapper < patches/qemu-wrapper-amdgpu-passthrough.patch
```

---

## Obtaining the VBIOS

You need to dump the VBIOS from the host before passing the GPU through.

```bash
# Find your GPU PCI address
lspci | grep -i vga

# Dump VBIOS (example for 0000:c4:00.0)
echo 1 > /sys/bus/pci/devices/0000:c4:00.0/rom
cat /sys/bus/pci/devices/0000:c4:00.0/rom > /lib/firmware/vbios_8845hs.bin
echo 0 > /sys/bus/pci/devices/0000:c4:00.0/rom
```

The VBIOS is stored in `/lib/firmware/` — the standard Linux location for firmware blobs — so it persists across reboots and is easy to reference from the QEMU command line.

> **Tip:** Dumping the VBIOS yourself can sometimes be tricky. The [isc30/ryzen-gpu-passthrough-proxmox](https://github.com/isc30/ryzen-gpu-passthrough-proxmox) project maintains a collection of pre-dumped VBIOS files for various Ryzen APUs, which may save you the effort.

---

## Configuring the VM

Set the required VM parameters using the helper script:

```bash
VM_UUID=<your-vm-uuid> VBIOS_PATH=/lib/firmware/vbios_8845hs.bin ./scripts/configure-vm.sh
```

Or manually:

```bash
xe vm-param-set uuid=$VM_UUID platform:vga=none
xe vm-param-set uuid=$VM_UUID platform:device_model_args='-device loader,file=/lib/firmware/vbios_8845hs.bin,addr=0xC0000'
```

Then reboot the VM.

---

## Verification

Inside the guest VM:

```bash
dmesg | grep amdgpu
```

Expected output:

```
amdgpu: Fetched VBIOS from ROM BAR
ATOM BIOS: 113-PHXGENERIC-001
```

```bash
vulkaninfo | grep deviceName
# AMD Radeon 780M Graphics (RADV PHOENIX)
```

---

## Related Issues

- [xcp-ng/xcp#786](https://github.com/xcp-ng/xcp/issues/786) — PCI ROM BAR not exposed to guest when using xen-pci-passthrough
- [xcp-ng/xcp#744](https://github.com/xcp-ng/xcp/issues/744) — `vga=none` installs cirrus-vga instead of removing VGA
- [xcp-ng/xcp#435](https://github.com/xcp-ng/xcp/issues/435) — Q35 machine type support in XCP-ng
