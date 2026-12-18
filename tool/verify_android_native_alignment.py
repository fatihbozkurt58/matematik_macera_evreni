#!/usr/bin/env python3
"""Verify 16 KiB ELF LOAD alignment for the 64-bit libraries in an APK or AAB."""
import argparse
import struct
import zipfile


def check_elf(data):
    if data[:6] != b'\x7fELF\x02\x01':
        return False
    offset = struct.unpack_from('<Q', data, 32)[0]
    entry_size, entry_count = struct.unpack_from('<HH', data, 54)
    segments = [
        struct.unpack_from('<II6Q', data, offset + entry * entry_size)
        for entry in range(entry_count)
    ]
    loads = [(file_offset, address, alignment)
             for kind, _, file_offset, address, _, _, _, alignment in segments if kind == 1]
    return bool(loads) and all(
        alignment >= 16384 and (file_offset - address) % 16384 == 0
        for file_offset, address, alignment in loads
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('archive')
    args = parser.parse_args()
    with zipfile.ZipFile(args.archive) as archive:
        libraries = [
            name for name in archive.namelist()
            if name.endswith('.so') and any(f'lib/{abi}/' in name for abi in ('arm64-v8a', 'x86_64'))
        ]
        invalid = [name for name in libraries if not check_elf(archive.read(name))]
        if not libraries or invalid:
            raise SystemExit('Missing 64-bit ELF libraries or invalid 16 KiB alignment: ' + ', '.join(invalid))
        print(f'16 KiB ELF alignment verified for {len(libraries)} native libraries.')


if __name__ == '__main__':
    main()
