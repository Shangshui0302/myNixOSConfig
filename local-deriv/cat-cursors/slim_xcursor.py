#!/usr/bin/env python3
"""Trim an XCursor theme to a subset of nominal sizes.

Usage: slim_xcursor.py SRC_THEME_DIR DST_THEME_DIR SIZE [SIZE ...]

SRC_THEME_DIR must contain cursors/ and index.theme (the layout produced by
Simple Cursor Maker's Linux export). Every file in SRC/cursors is parsed as an
XCursor file; only image chunks whose nominal size is in the allowed set are
kept, with chunk bytes copied verbatim (pixels, hotspots and frame delays are
preserved, and the relative frame order within each size is unchanged).
index.theme is copied unchanged. The result is verified by re-parsing every
written file and comparing per-size frame counts and chunk bytes against the
source; any mismatch exits non-zero so a Nix build fails loudly.

XCursor layout (little endian):
  header: magic 'Xcur', header length, file version, ntoc
  TOC:    ntoc entries of (chunk type, nominal size, chunk offset)
  image chunk (type 0xfffd0002): 36-byte header
    (header length, type, nominal size, version, width, height,
     xhot, yhot, delay ms) followed by width*height ARGB pixels.
"""

import os
import shutil
import struct
import sys
from collections import Counter

XCURSOR_MAGIC = 0x72756358
XCURSOR_IMAGE_TYPE = 0xFFFD0002
IMAGE_HEADER_LEN = 36


def parse_toc(data):
    magic, header_len, version, ntoc = struct.unpack_from("<IIII", data, 0)
    if magic != XCURSOR_MAGIC:
        raise ValueError("not an XCursor file (bad magic)")
    if header_len != 16:
        raise ValueError(f"unexpected header length {header_len}")
    entries = []
    for i in range(ntoc):
        ctype, subtype, pos = struct.unpack_from("<III", data, 16 + i * 12)
        entries.append((ctype, subtype, pos))
    return version, entries


def image_chunk(data, pos):
    """Return (nominal_size, chunk_bytes) for the image chunk at pos."""
    (hsize, ctype, nominal, _version, w, h, _xhot, _yhot, _delay) = (
        struct.unpack_from("<IIIIIIIII", data, pos)
    )
    if hsize != IMAGE_HEADER_LEN or ctype != XCURSOR_IMAGE_TYPE:
        raise ValueError(f"bad image chunk header at {pos}")
    total = IMAGE_HEADER_LEN + w * h * 4
    return nominal, data[pos : pos + total]


def slim_file(src_path, dst_path, sizes):
    with open(src_path, "rb") as f:
        data = f.read()
    version, entries = parse_toc(data)

    kept = []
    for ctype, _subtype, pos in entries:
        if ctype != XCURSOR_IMAGE_TYPE:
            continue  # drop comment/metadata chunks
        nominal, chunk = image_chunk(data, pos)
        if nominal in sizes:
            kept.append((nominal, chunk))
    if not kept:
        raise ValueError(f"no image chunks left in {src_path} for sizes {sizes}")

    header = struct.pack("<IIII", XCURSOR_MAGIC, 16, version, len(kept))
    toc = bytearray()
    body = bytearray()
    pos = 16 + 12 * len(kept)
    for nominal, chunk in kept:
        toc += struct.pack("<III", XCURSOR_IMAGE_TYPE, nominal, pos)
        body += chunk
        pos += len(chunk)
    with open(dst_path, "wb") as f:
        f.write(header + toc + body)

    # Verify: re-parse the written file; frame counts per size and chunk bytes
    # must match the source restricted to the kept sizes, in the same order.
    with open(dst_path, "rb") as f:
        out = f.read()
    _v, out_entries = parse_toc(out)
    out_chunks = []
    for ctype, _subtype, pos in out_entries:
        if ctype != XCURSOR_IMAGE_TYPE:
            raise ValueError(f"unexpected non-image chunk in {dst_path}")
        out_chunks.append(image_chunk(out, pos))
    if out_chunks != kept:
        raise ValueError(f"verification failed for {dst_path}")
    src_counts = Counter(nominal for nominal, _ in kept)
    dst_counts = Counter(nominal for nominal, _ in out_chunks)
    if src_counts != dst_counts:
        raise ValueError(f"frame count mismatch for {dst_path}")
    return len(data), len(out)


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    src_dir, dst_dir = sys.argv[1], sys.argv[2]
    sizes = {int(x) for x in sys.argv[3:]}
    src_cursors = os.path.join(src_dir, "cursors")
    dst_cursors = os.path.join(dst_dir, "cursors")
    os.makedirs(dst_cursors, exist_ok=True)

    total_before = total_after = 0
    for name in sorted(os.listdir(src_cursors)):
        src = os.path.join(src_cursors, name)
        if not os.path.isfile(src):
            continue
        before, after = slim_file(src, os.path.join(dst_cursors, name), sizes)
        total_before += before
        total_after += after
        print(f"{name}: {before} -> {after} bytes")

    shutil.copyfile(
        os.path.join(src_dir, "index.theme"), os.path.join(dst_dir, "index.theme")
    )
    print(f"TOTAL: {total_before} -> {total_after} bytes "
          f"({total_after * 100 // total_before}% of original)")


if __name__ == "__main__":
    main()
