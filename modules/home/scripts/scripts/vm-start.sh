#!/usr/bin/env bash

vm_name="win10"
export LIBVIRT_DEFAULT_URI="qemu:///system"

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE-}" ]; then
    hyprctl dispatch workspace 6
fi

virsh start "$vm_name"
virt-viewer -f -w -a "$vm_name"
