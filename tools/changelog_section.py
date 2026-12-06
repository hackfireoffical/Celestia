#!/usr/bin/env python3
"""Print the CHANGELOG.md section for one version, for use as release notes.

    python3 tools/changelog_section.py --latest-version      # newest "## [x.y.z]"
    python3 tools/changelog_section.py 3.0.0                 # its section body

Exits non-zero when the version has no section, so a release can never be
published with empty notes. The "## [version]" heading itself is not printed:
it becomes the release title instead.
"""
import re
import sys

CHANGELOG = "CHANGELOG.md"
HEADING = re.compile(r"^##\s+\[?v?(\d+\.\d+\.\d+[^\]\s]*)\]?.*$")


def sections():
    """[(version, body)] in file order (newest first)."""
    out, current, body = [], None, []
    with open(CHANGELOG, encoding="utf-8") as fh:
        for line in fh:
            match = HEADING.match(line)
            if match:
                if current:
                    out.append((current, "".join(body).strip("\n")))
                current, body = match.group(1), []
            elif current:
                body.append(line)
    if current:
        out.append((current, "".join(body).strip("\n")))
    return out


def main():
    entries = sections()
    if not entries:
        raise SystemExit(f"no version sections found in {CHANGELOG}")

    if sys.argv[1:] and sys.argv[1] == "--latest-version":
        print(entries[0][0])
        return

    if len(sys.argv) < 2 or not sys.argv[1]:
        raise SystemExit("usage: changelog_section.py <version> | --latest-version")

    wanted = sys.argv[1].lstrip("vV")
    for version, body in entries:
        if version == wanted or version.startswith(wanted + "-"):
            print(body)
            return
    known = ", ".join(v for v, _ in entries)
    raise SystemExit(f"no changelog section for {wanted} (known: {known})")


if __name__ == "__main__":
    main()
