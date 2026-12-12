#!/bin/bash -e
# Standard pi-gen stage prerun: clone previous stage rootfs if needed.
if [ ! -d "${ROOTFS_DIR}" ]; then
	copy_previous
fi
