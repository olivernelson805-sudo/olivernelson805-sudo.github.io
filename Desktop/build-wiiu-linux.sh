#!/usr/bin/env bash
set -Eeuo pipefail

WORK="/Volumes/OLLIES 2TB/wiiu-linux-build"
KERNEL_SRC="$WORK/linux-wiiu"
OUTPUT="$WORK/output"
DOCKER_DIR="$WORK/docker-fix"
LOG="$HOME/Desktop/wiiu-build.log"

BASE_IMAGE="quarktheawesome/linux-wiiu-builder:latest"
BUILD_IMAGE="wiiu-builder-cpio:local"
KERNEL_REPO="https://gitlab.com/linux-wiiu/linux-wiiu.git"

mkdir -p "$WORK" "$OUTPUT" "$DOCKER_DIR"

# Save all build output to the Desktop log while showing it in Terminal.
exec > >(tee "$LOG") 2>&1

echo "=========================================="
echo " Wii U Linux kernel build"
echo " Architecture: PowerPC"
echo " Output: $OUTPUT"
echo " Log: $LOG"
echo "=========================================="

# Check required host tools.
for tool in docker git; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: Required command not found: $tool"
        exit 1
    fi
done

# Clone the Wii U kernel source only if it is not already present.
if [[ ! -d "$KERNEL_SRC/.git" ]]; then
    if [[ -e "$KERNEL_SRC" ]]; then
        echo "ERROR: $KERNEL_SRC exists but is not a Git repository."
        echo "Move or rename that folder before continuing."
        exit 1
    fi

    git clone "$KERNEL_REPO" "$KERNEL_SRC"
fi

# Verify the Wii U-specific configuration exists.
if [[ ! -f "$KERNEL_SRC/arch/powerpc/configs/wiiu_defconfig" ]]; then
    echo "ERROR: Wii U PowerPC configuration is missing."
    echo "Check the repository and current branch:"
    git -C "$KERNEL_SRC" status --short --branch
    exit 1
fi

echo
echo "[1/5] Checking Docker..."
docker info >/dev/null

echo
echo "[2/5] Pulling the existing Wii U builder image..."
docker pull --platform linux/amd64 "$BASE_IMAGE"

echo
echo "[3/5] Creating a builder image with cpio..."

cat > "$DOCKER_DIR/Dockerfile" <<'DOCKERFILE'
FROM --platform=linux/amd64 quarktheawesome/linux-wiiu-builder:latest

USER root

RUN printf '%s\n' \
    'deb [trusted=yes] http://archive.debian.org/debian stretch main' \
    > /etc/apt/sources.list \
    && rm -f /etc/apt/sources.list.d/* \
    && printf '%s\n' \
       'Acquire::Check-Valid-Until "false";' \
       'Acquire::AllowInsecureRepositories "true";' \
       > /etc/apt/apt.conf.d/99archive \
    && apt-get update \
    && apt-get install -y --no-install-recommends cpio xz-utils \
    && rm -rf /var/lib/apt/lists/*
DOCKERFILE

docker build \
    --platform linux/amd64 \
    -t "$BUILD_IMAGE" \
    "$DOCKER_DIR"

echo
echo "[4/5] Building the kernel for PowerPC..."
echo "This can take a while."

# ARCH=powerpc is essential: without it, make looks under arch/x86.
# The source tree is mounted, so generated kernel files remain on the Mac.
docker run --rm \
    --platform linux/amd64 \
    -v "$KERNEL_SRC:/linux-wiiu" \
    -v "$OUTPUT:/output" \
    -w /linux-wiiu \
    "$BUILD_IMAGE" \
    bash -lc '
        set -euo pipefail

        echo "Checking cpio..."
        command -v cpio

        echo "Checking Wii U configuration..."
        test -f arch/powerpc/configs/wiiu_defconfig

        echo "Configuring PowerPC Wii U kernel..."
        make wiiu_defconfig $LINUXMK

        echo "Building kernel..."
        make -j2 $LINUXMK

        echo "Looking for Wii U kernel artifacts..."
        found=0

        for artifact in \
            arch/powerpc/boot/dtbImage.wiiu \
            arch/powerpc/boot/zImage.wiiu \
            arch/powerpc/boot/zImage
        do
            if [ -f "$artifact" ]; then
                name=$(basename "$artifact")
                cp "$artifact" "/output/$name"
                echo "Copied: $artifact -> /output/$name"
                found=1
            fi
        done

        if [ "$found" -eq 0 ]; then
            echo "ERROR: No expected kernel artifact was found."
            echo "Inspect arch/powerpc/boot/ for available outputs."
            find arch/powerpc/boot -maxdepth 2 -type f \
                \( -name "*Image*" -o -name "zImage*" -o -name "vmlinux" \) \
                -print || true
            exit 1
        fi
    '

echo
echo "[5/5] Build step finished."
echo "Check the output directory:"
ls -lh "$OUTPUT"

echo
echo "Build log: $LOG"
echo "IMPORTANT: A compiled kernel is not yet a complete bootable SD image."
echo "No SD card or USB drive was written by this script."
