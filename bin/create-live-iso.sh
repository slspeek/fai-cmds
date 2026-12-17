#! /bin/bash
set -e

profile_name=$1
fai_etc=$2
build_dir=$3

if [[ -z $profile_name || -z $fai_etc || -z $build_dir ]]; then
  echo "Usage: $0 <profile_name> <fai_config_dir> <fai_etc> <build_dir>"
  exit 1
fi

dirinstall_dir="$build_dir/live-${profile_name}.iso-dirinstall"
iso_name="live-${profile_name}.iso"

echo "Creating ISO image: $iso_name"
$DOCKER_CMD fai-cd -fMH $FAI_CD_LIVE_OPTS -c /srv/fai/config -d none -g ${fai_etc}/grub.cfg.live -n "${dirinstall_dir}" "$build_dir/$iso_name"
