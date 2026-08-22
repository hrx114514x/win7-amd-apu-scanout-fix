#!/usr/bin/env python3
"""Build the Win7 AMD APU local-segment scanout patch.

The proprietary AMD driver is deliberately not distributed.  This program
accepts the exact unmodified supported driver and emits an unsigned derivative
that the user must load through a valid Windows 7 kernel-signing route.
"""

from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import struct

import pefile

SUPPORTED_SOURCE_SHA256 = (
    "78D27F147E866E3636DCF36E17CCF3D3CE665B2AEC6EEE358F877CD387EE652C"
)
IMAGE_BASE = 0x140000000
EXPECTED_SECTION_COUNT = 58

# Preserve the firmware-programmed eDP state instead of running the legacy
# driver's boot-only DC cleanup on unsupported newer firmware.
EDP_PRESERVE_VA = 0x141F95970
EDP_ORIGINAL = bytes.fromhex("48 89 4C 24 08")
EDP_PATCHED = bytes.fromhex("C3 90 90 90 90")

CREATE_REG_VA = 0x140009BAE
SET_REG_VA = 0x140009CEE
ORIGINAL_CREATE_VA = 0x140029FE0
ORIGINAL_SET_VA = 0x14002F600
SECTION_SIZE = 0x2000


def align(value: int, amount: int) -> int:
    return (value + amount - 1) & ~(amount - 1)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest().upper()


def patch_rel32_marker(
    blob: bytearray, marker: int, section_va: int, target_va: int
) -> None:
    needle = struct.pack("<I", marker)
    at = blob.find(needle)
    if at < 0 or blob.find(needle, at + 1) != -1:
        raise RuntimeError(f"marker {marker:#x} is missing or not unique")
    blob[at : at + 4] = struct.pack("<i", target_va - (section_va + at + 4))


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Patch the supported Win7 amdkmdag.sys for local-segment scanout"
    )
    parser.add_argument("source", type=Path, help="unmodified supported amdkmdag.sys")
    parser.add_argument("hook_blob", type=Path, help="linked 0x2000-byte hook blob")
    parser.add_argument("output", type=Path, help="unsigned patched output")
    parser.add_argument(
        "--no-preserve-firmware-edp",
        action="store_true",
        help="do not apply the tested boot eDP preservation change",
    )
    args = parser.parse_args()

    source = args.source.resolve().read_bytes()
    actual_hash = sha256(source)
    if actual_hash != SUPPORTED_SOURCE_SHA256:
        raise RuntimeError(
            "unsupported source driver hash: "
            f"{actual_hash}; fixed virtual addresses make unknown builds unsafe"
        )

    data = bytearray(source)
    pe = pefile.PE(data=source, fast_load=False)
    if (
        pe.OPTIONAL_HEADER.ImageBase != IMAGE_BASE
        or pe.FILE_HEADER.NumberOfSections != EXPECTED_SECTION_COUNT
    ):
        raise RuntimeError("supported hash has an unexpected PE layout")

    if not args.no_preserve_firmware_edp:
        edp_at = pe.get_offset_from_rva(EDP_PRESERVE_VA - IMAGE_BASE)
        if data[edp_at : edp_at + len(EDP_ORIGINAL)] != EDP_ORIGINAL:
            raise RuntimeError("eDP preservation target bytes do not match")
        data[edp_at : edp_at + len(EDP_PATCHED)] = EDP_PATCHED

    security = pe.OPTIONAL_HEADER.DATA_DIRECTORY[4]
    if security.VirtualAddress:
        if security.VirtualAddress + security.Size != len(data):
            raise RuntimeError("unexpected Authenticode directory placement")
        del data[security.VirtualAddress :]

    file_alignment = pe.OPTIONAL_HEADER.FileAlignment
    section_alignment = pe.OPTIONAL_HEADER.SectionAlignment
    new_rva = align(pe.OPTIONAL_HEADER.SizeOfImage, section_alignment)
    new_va = IMAGE_BASE + new_rva
    new_raw = align(len(data), file_alignment)
    data.extend(b"\0" * (new_raw - len(data)))

    hooks = bytearray(args.hook_blob.resolve().read_bytes())
    if len(hooks) != SECTION_SIZE:
        raise RuntimeError(f"hook blob must be exactly {SECTION_SIZE:#x} bytes")
    if hooks[0x400 : 0x408] != b"W7AE0001":
        raise RuntimeError("hook blob identity does not match W7AE0001")
    patch_rel32_marker(hooks, 0x43524541, new_va, ORIGINAL_CREATE_VA)
    patch_rel32_marker(hooks, 0x5345544A, new_va, ORIGINAL_SET_VA)
    data.extend(hooks)

    section_table = pe.DOS_HEADER.e_lfanew + 24 + pe.FILE_HEADER.SizeOfOptionalHeader
    header_at = section_table + pe.FILE_HEADER.NumberOfSections * 40
    first_raw = min(s.PointerToRawData for s in pe.sections if s.PointerToRawData)
    if header_at + 40 > first_raw:
        raise RuntimeError("no room for an additional PE section header")
    data[header_at : header_at + 40] = struct.pack(
        "<8sIIIIIIHHI",
        # Keep the exact section identity used by the proved Patch AE build.
        b".w7ad\0\0\0",
        SECTION_SIZE,
        new_rva,
        SECTION_SIZE,
        new_raw,
        0,
        0,
        0,
        0,
        0xE0000020,
    )

    def set_u16(offset: int, value: int) -> None:
        data[offset : offset + 2] = struct.pack("<H", value)

    def set_u32(offset: int, value: int) -> None:
        data[offset : offset + 4] = struct.pack("<I", value)

    set_u16(
        pe.FILE_HEADER.get_field_absolute_offset("NumberOfSections"),
        EXPECTED_SECTION_COUNT + 1,
    )
    set_u32(
        pe.OPTIONAL_HEADER.get_field_absolute_offset("SizeOfImage"),
        align(new_rva + SECTION_SIZE, section_alignment),
    )
    set_u32(
        pe.OPTIONAL_HEADER.get_field_absolute_offset("SizeOfCode"),
        pe.OPTIONAL_HEADER.SizeOfCode + SECTION_SIZE,
    )
    set_u32(pe.OPTIONAL_HEADER.get_field_absolute_offset("CheckSum"), 0)
    set_u32(security.get_field_absolute_offset("VirtualAddress"), 0)
    set_u32(security.get_field_absolute_offset("Size"), 0)

    def va_to_file(va: int) -> int:
        return pe.get_offset_from_rva(va - IMAGE_BASE)

    for va, expected, wrapper_offset in (
        (CREATE_REG_VA, bytes.fromhex("488d052b040200"), 0x000),
        (SET_REG_VA, bytes.fromhex("488d050b590200"), 0x200),
    ):
        at = va_to_file(va)
        if data[at : at + 7] != expected:
            raise RuntimeError(f"registration bytes mismatch at {va:#x}")
        data[at + 3 : at + 7] = struct.pack(
            "<i", new_va + wrapper_offset - (va + 7)
        )

    args.output.resolve().parent.mkdir(parents=True, exist_ok=True)
    args.output.resolve().write_bytes(data)
    final_pe = pefile.PE(str(args.output.resolve()), fast_load=False)
    checksum_at = final_pe.OPTIONAL_HEADER.get_field_absolute_offset("CheckSum")
    checksum = final_pe.generate_checksum()
    with args.output.resolve().open("r+b") as stream:
        stream.seek(checksum_at)
        stream.write(struct.pack("<I", checksum))

    result = args.output.resolve().read_bytes()
    print(f"output={args.output.resolve()}")
    print(f"sha256={sha256(result)}")
    print(f"section_rva={new_rva:#x} section_va={new_va:#x}")
    print(f"preserve_firmware_edp={not args.no_preserve_firmware_edp}")
    print("signature=unsigned (end users should use the signed release installer)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
