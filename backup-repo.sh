#!/usr/bin/env bash
set -euo pipefail

REPO_PARENT="/mnt/sda3"
REPO_NAME="0621V2-mt798x-6.6-mtwifi-auto-20260802-230353"
REPO_PATH="${REPO_PARENT}/${REPO_NAME}"
BACKUP_ROOT="/media/rz/284A-3698/repo-backups-0802"
MOUNT_POINT="/media/rz/284A-3698"
LOCK_FILE="/tmp/0621V2-mt798x-backup.lock"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="${BACKUP_ROOT}/${REPO_NAME}-auto-${STAMP}.tar"
LOG_DIR="${BACKUP_ROOT}/logs"
LOG="${LOG_DIR}/backup-${STAMP}.log"
KEEP_COUNT=96

if ! mountpoint -q "${MOUNT_POINT}"; then
  echo "ERROR: external disk is not mounted at ${MOUNT_POINT}" >&2
  exit 1
fi

exec 9>"${LOCK_FILE}"
if ! flock -n 9; then
  echo "ERROR: another backup is already running" >&2
  exit 1
fi

mkdir -p "${BACKUP_ROOT}" "${LOG_DIR}"

{
  echo "time=${STAMP}"
  echo "repo=${REPO_PATH}"
  echo "out=${OUT}"

  if [ ! -d "${REPO_PATH}/.git" ]; then
    echo "ERROR: repo not found: ${REPO_PATH}" >&2
    exit 1
  fi

  if ! mountpoint -q "${MOUNT_POINT}"; then
    echo "ERROR: external disk is not mounted at ${MOUNT_POINT}" >&2
    exit 1
  fi

  df -h "${BACKUP_ROOT}"

  tar \
    --exclude="${REPO_NAME}/build_dir" \
    --exclude="${REPO_NAME}/staging_dir" \
    -cf "${OUT}" \
    -C "${REPO_PARENT}" "${REPO_NAME}"

  sync "${OUT}" 2>/dev/null || sync
  ls -lh "${OUT}"

  # Keep newest ${KEEP_COUNT} automatic tar backups; never delete manually named backups.
  mapfile -t old_backups < <(ls -1t "${BACKUP_ROOT}/${REPO_NAME}-auto-"*.tar 2>/dev/null | tail -n +$((KEEP_COUNT + 1)) || true)
  if [ "${#old_backups[@]}" -gt 0 ]; then
    printf '%s\n' "${old_backups[@]}" | xargs -r rm -f --
    echo "removed_old_backups=${#old_backups[@]}"
  else
    echo "removed_old_backups=0"
  fi

  echo "done"
} 2>&1 | tee "${LOG}"
