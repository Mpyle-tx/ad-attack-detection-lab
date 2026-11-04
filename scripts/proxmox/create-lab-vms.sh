#!/bin/bash
# Create the lab VMs on Proxmox VE. Adjust ISO names and storage to your host.
# Assumes vmbr0 is VLAN-aware (see configs/proxmox/interfaces.example).
set -euo pipefail

FAST=ssd_fast          # small/fast pool for the firewall
BULK=SAS-Storage       # larger pool for Windows, SIEM, attacker
ISO=local:iso
OPNSENSE_ISO=OPNsense-26.7-dvd-amd64.iso
SERVER_ISO=SERVER_EVAL_x64FRE_en-us.iso
WIN11_ISO=Win11_Ent_Eval.iso
UBUNTU_ISO=ubuntu-24.04.5-live-server-amd64.iso
KALI_ISO=kali-linux-installer-amd64.iso
VIRTIO_ISO=virtio-win.iso

for id in 400 401 402 403 404; do
  if qm status "$id" &>/dev/null; then echo "VMID $id already exists, aborting"; exit 1; fi
done

# 400 OPNsense: WAN untagged, LAN VLAN 10, ATTACK VLAN 20. 4 GB (installer + Suricata headroom)
qm create 400 --name opnsense-lab --ostype other \
  --cores 2 --cpu host --memory 4096 --balloon 0 \
  --scsihw virtio-scsi-single --scsi0 $FAST:16,iothread=1 \
  --net0 virtio,bridge=vmbr0 \
  --net1 virtio,bridge=vmbr0,tag=10 \
  --net2 virtio,bridge=vmbr0,tag=20 \
  --ide2 $ISO/$OPNSENSE_ISO,media=cdrom \
  --boot order='scsi0;ide2' --onboot 0

# 401 DC01: Windows Server 2022
qm create 401 --name dc01 --ostype win11 --machine q35 \
  --cores 2 --cpu host --memory 4096 --balloon 0 \
  --scsihw virtio-scsi-single --scsi0 $BULK:60,iothread=1,discard=on \
  --net0 virtio,bridge=vmbr0,tag=10 \
  --ide2 $ISO/$SERVER_ISO,media=cdrom \
  --ide0 $ISO/$VIRTIO_ISO,media=cdrom \
  --boot order='scsi0;ide2' --agent 1

# 402 WS01: Windows 11 Enterprise (UEFI + Secure Boot + TPM 2.0)
qm create 402 --name ws01 --ostype win11 --machine q35 --bios ovmf \
  --efidisk0 $BULK:1,efitype=4m,pre-enrolled-keys=1 \
  --tpmstate0 $BULK:1,version=v2.0 \
  --cores 2 --cpu host --memory 4096 --balloon 0 \
  --scsihw virtio-scsi-single --scsi0 $BULK:64,iothread=1,discard=on \
  --net0 virtio,bridge=vmbr0,tag=10 \
  --ide2 $ISO/$WIN11_ISO,media=cdrom \
  --ide0 $ISO/$VIRTIO_ISO,media=cdrom \
  --boot order='scsi0;ide2' --agent 1

# 403 Wazuh: Ubuntu 24.04 all-in-one
qm create 403 --name wazuh --ostype l26 --machine q35 \
  --cores 4 --cpu host --memory 8192 --balloon 0 \
  --scsihw virtio-scsi-single --scsi0 $BULK:100,iothread=1,discard=on \
  --net0 virtio,bridge=vmbr0,tag=10 \
  --ide2 $ISO/$UBUNTU_ISO,media=cdrom \
  --boot order='scsi0;ide2' --agent 1

# 404 Kali: ATTACK VLAN only
qm create 404 --name kali --ostype l26 --machine q35 \
  --cores 2 --cpu host --memory 4096 --balloon 0 \
  --scsihw virtio-scsi-single --scsi0 $BULK:60,iothread=1,discard=on \
  --net0 virtio,bridge=vmbr0,tag=20 \
  --ide2 $ISO/$KALI_ISO,media=cdrom \
  --boot order='scsi0;ide2' --agent 1

echo "Created VMs 400-404. Install each OS, then snapshot: qm snapshot <id> clean-base"
