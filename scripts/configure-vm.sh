#!/bin/bash
# configure-vm.sh
# Configures an XCP-ng VM for AMD iGPU passthrough.
#
# Usage: VM_UUID=<your-vm-uuid> VBIOS_PATH=<path-to-vbios.bin> ./configure-vm.sh
#
# Example:
#   VM_UUID=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx \
#   VBIOS_PATH=/tmp/vbios_8845hs.bin \
#   ./configure-vm.sh

set -e

if [ -z "$VM_UUID" ]; then
  echo "Error: VM_UUID is not set."
  echo "Usage: VM_UUID=<uuid> VBIOS_PATH=<path> ./configure-vm.sh"
  exit 1
fi

if [ -z "$VBIOS_PATH" ]; then
  VBIOS_PATH="/lib/firmware/vbios_8845hs.bin"
  echo "VBIOS_PATH not set, using default: $VBIOS_PATH"
fi

echo "Configuring VM $VM_UUID for AMD iGPU passthrough..."

# Disable emulated VGA device
xe vm-param-set uuid=$VM_UUID platform:vga=none

# Inject VBIOS into legacy ROM region at 0xC0000
xe vm-param-set uuid=$VM_UUID platform:device_model_args="-device loader,file=${VBIOS_PATH},addr=0xC0000"

echo "Done. Reboot the VM to apply changes."
