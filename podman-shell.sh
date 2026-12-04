#!/usr/bin/env bash
# Enter an Ubuntu 22.04 shell with the ChipFoundry `cf` CLI, the repo mounted at /work.
#   ./podman-shell.sh            build the image if missing, then open a shell
#   ./podman-shell.sh --rebuild  rebuild the image first
#   ./podman-shell.sh cf --help  run one command instead of a shell
# Optional: PDK_ROOT=/path/to/pdk ./podman-shell.sh  mounts that PDK at /pdk (and sets PDK_ROOT=/pdk inside).
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
image=localhost/rxpsm32-ubuntu:22.04
engine=${ENGINE:-podman}

if [[ "${1:-}" == "--rebuild" ]] || ! "$engine" image exists "$image" 2>/dev/null; then
    [[ "${1:-}" == "--rebuild" ]] && shift
    "$engine" build -t "$image" -f "$here/Containerfile" "$here"
fi

args=(--rm -it
      --userns=keep-id --user "$(id -u):$(id -g)"
      -e HOME=/home/dev
      -v "$here:/work:Z" -w /work
      --hostname rxpsm32)

# Reuse your git identity and ssh keys (read-only) for pushes from inside.
[[ -f "$HOME/.gitconfig" ]] && args+=(-v "$HOME/.gitconfig:/home/dev/.gitconfig:ro,Z")
[[ -d "$HOME/.ssh" ]] && args+=(-v "$HOME/.ssh:/home/dev/.ssh:ro,Z")

if [[ -n "${PDK_ROOT:-}" ]]; then
    args+=(-v "$PDK_ROOT:/pdk:ro,Z" -e PDK_ROOT=/pdk)
fi

exec "$engine" run "${args[@]}" "$image" "${@:-/bin/bash}"
