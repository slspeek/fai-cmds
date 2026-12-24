#! /bin/bash
set -e

profile_name=$1
build_dir=$2

if [[ -z $profile_name || -z $build_dir ]]; then
  echo "Usage: $0 <profile_name> <build_dir>"
  exit 1
fi

dirinstall_dir="$build_dir/live-${profile_name}.iso-dirinstall"
iso_name="live-${profile_name}.iso"

echo "Creating ISO image: $iso_name"
sudo fai-cd -fMH $FAI_CD_LIVE_OPTS -c /var/lib/fai/config -d none -g /etc/fai/grub.cfg.live -n "${dirinstall_dir}" "$build_dir/$iso_name"
