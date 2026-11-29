#!/usr/bin/env python3
"""Cross-check package versions across every package and every document.

This is the umbrella-level release tool. It reads the current version of
every package from its pubspec.yaml (plus the umbrella package itself from
the root pubspec.yaml), then checks every structured version reference in
the repository against those versions:

  1. pubspec dependency floors on workspace packages
     (`cell: ^2.1.0` or an exact `cell: 2.1.0` must match the current
     version; range constraints such as `>=2.0.0 <3.0.0` only need to
     contain it);
  2. "**Version pin:**" lines, "The pin is ..." lines, and yaml-shaped
     dependency snippets in READMEs and guides;
  3. "Verified against (version pin)" blocks in guide documents
     (``- `package:cell` — `2.2.0` ``);
  4. doc-comment pins in lib/ and the generated decision matrices
     (``pinned at `cell: 2.2.0` ``);
  5. TEST_VERIFICATION.md package headers (`**Package:** cell (v2.2.0)`);
  6. the top release heading of every CHANGELOG.md (must carry the
     package's current version);
  7. version badges in READMEs (`badge/<name>-<version>-` and
     `badge/Version-<version>`);
  8. package table rows whose first cell is a package name and whose
     second cell is a version (`| `cell` | `2.2.0` | ...`).

What is deliberately not checked as an error (see --report-stray):
  - CHANGELOG history below the top heading,
  - generated API docs (doc/api/), build output, and IDE files,
  - arbitrary example data (a user-supplied version string in a test),
  - historical release notes (the umbrella's "Umbrella 3.1.0 (MINOR)"
    paragraphs describe what that release shipped and are not changed).

Skipped packages: by default the release policy's skipped set is ignored
entirely. Pass --include-skipped to check them as well, or --skip to
replace the default list (comma-separated).

Usage (from the repository root):

  python tool/check_release_versions.py                # report only
  python tool/check_release_versions.py --fix          # fix structured pins
  python tool/check_release_versions.py --report-stray # list loose old versions
  python tool/check_release_versions.py --include-skipped
  python tool/check_release_versions.py --skip cell_mind,cell_ontogeny

Exit code: 0 when every check passes, 1 otherwise. Run this script before
every release; see guide/HowTo-Release.md for the full sweep.
"""

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Release policy: these packages are not part of a pub.dev release sweep.
DEFAULT_SKIP = {
    "cell_mind",
    "cell_ontogeny",
    "cell_organ",
    "mitose_flutter",
    "cell_memory_sqlite",
}

# Path parts that never carry authoritative version references.
IGNORED_PART = {".dart_tool", "build", "node_modules", "research", ".idea", ".git",
                "END_GAME_PREDICTION"}
IGNORED_PAIR = {("doc", "api")}

VERSION_RE = r"[0-9]+\.[0-9]+\.[0-9]+(?:[-+][0-9A-Za-z.+-]+)?"
SEMVER_RE = re.compile(VERSION_RE)


def parse_version(text: str) -> tuple[int, ...] | None:
    m = re.match(r"([0-9]+)\.([0-9]+)\.([0-9]+)", text)
    if not m:
        return None
    return tuple(int(x) for x in m.groups())


def version_satisfies_caret(current: tuple[int, ...], floor: str) -> bool:
    f = parse_version(floor)
    if f is None:
        return False
    if f[0] > 0:
        return current[0] == f[0] and current >= f
    if f[1] > 0:
        return current[0] == 0 and current[1] == f[1] and current >= f
    return current[0] == 0 and current[1] == 0 and current >= f


def version_in_range(current: str, constraint: str) -> bool:
    cur = parse_version(current)
    if cur is None:
        return False
    for op, ver in re.findall(rf"(>=|<=|>|<|=)?\s*({VERSION_RE})", constraint):
        v = parse_version(ver)
        if v is None:
            continue
        op = op or "="
        if op == ">=" and not cur >= v:
            return False
        if op == ">" and not cur > v:
            return False
        if op == "<=" and not cur <= v:
            return False
        if op == "<" and not cur < v:
            return False
        if op == "=" and cur != v:
            return False
    return True


def ignored(path: Path) -> bool:
    try:
        rel = path.relative_to(ROOT).parts
    except ValueError:
        rel = path.parts
    # The root test/ tree holds generated Mitose fixture projects; it is
    # not authoritative documentation.
    if rel and rel[0] == "test":
        return True
    for i, part in enumerate(rel):
        if part in IGNORED_PART:
            return True
        if i > 0 and (rel[i - 1], part) in IGNORED_PAIR:
            return True
    return False


def walk_files(extensions: tuple[str, ...], start: Path, recurse: bool = True) -> list[Path]:
    out: list[Path] = []
    if recurse:
        candidates = sorted(start.rglob("*"))
    else:
        candidates = sorted(p for p in start.iterdir() if p.is_file())
        candidates += sorted(p for p in start.glob("*.md"))
    for path in candidates:
        if ignored(path) or not path.is_file():
            continue
        if path.suffix in extensions:
            out.append(path)
    return out


def read_lines(path: Path) -> list[str]:
    try:
        return path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return []


def write_text(path: Path, text: str) -> None:
    path.write_text(text, encoding="utf-8", newline="\n")


class Finding:
    def __init__(self, path: Path, line: int, message: str, fix=None):
        self.path = path
        self.line = line
        self.message = message
        self.fix = fix  # callable(file_text) -> (new_text, changed)


def load_packages() -> dict[str, dict]:
    """name -> {version, parsed, dir, dir_name, pubspec}"""
    packages: dict[str, dict] = {}
    pubspecs = [ROOT / "pubspec.yaml"] + sorted((ROOT / "packages").glob("*/pubspec.yaml"))
    for pubspec in pubspecs:
        text = pubspec.read_text(encoding="utf-8", errors="replace")
        name_m = re.search(r"^name:\s*([A-Za-z0-9_]+)\s*$", text, re.M)
        version_m = re.search(r"^version:\s*(\S+)\s*$", text, re.M)
        if not name_m or not version_m:
            continue
        name = name_m.group(1)
        packages[name] = {
            "version": version_m.group(1),
            "parsed": parse_version(version_m.group(1)),
            "dir": pubspec.parent,
            "dir_name": pubspec.parent.name,
            "pubspec": pubspec,
        }
    return packages


class VersionChecker:
    def __init__(self, packages: dict[str, dict], fix: bool,
                 skip_dirs: set[Path] | None = None):
        self.packages = packages
        self.fix = fix
        self.skip_dirs = skip_dirs or set()
        self.findings: list[Finding] = []
        self.fixed = 0
        self._seen: set[tuple[str, int, str]] = set()

    def _skipped(self, path: Path) -> bool:
        try:
            path.relative_to(ROOT)
        except ValueError:
            return False
        for d in self.skip_dirs:
            try:
                path.relative_to(d)
                return True
            except ValueError:
                pass
        return False

    # ------------------------------------------------------------------ #
    def compare(self, path: Path, line_no: int, name: str, found: str) -> None:
        pkg = self.packages.get(name)
        if pkg is None or pkg["parsed"] is None:
            return
        current = pkg["version"]
        if found == current:
            return
        key = (str(path), line_no, f"{name}|{found}")
        if key in self._seen:
            return
        self._seen.add(key)
        self.findings.append(Finding(
            path, line_no,
            f"{name} {found} != current {current}",
            fix=self._line_fix(line_no, found, current) if self.fix else None))

    def _line_fix(self, line_no: int, old_token: str, new_token: str):
        """Replace old_token on the exact reported line only."""
        def fix(lines: list[str]):
            idx = line_no - 1
            if 0 <= idx < len(lines) and old_token in lines[idx]:
                lines[idx] = lines[idx].replace(old_token, new_token, 1)
                return True
            return False
        return fix

    def finish(self) -> int:
        errors = 0
        by_file: dict[Path, list[Finding]] = {}
        for f in self.findings:
            by_file.setdefault(f.path, []).append(f)
        for path, findings in sorted(by_file.items()):
            findings.sort(key=lambda f: f.line)
            rel = path.relative_to(ROOT) if path.is_relative_to(ROOT) else path
            lines: list[str] | None = None
            for f in findings:
                fixed_now = False
                if self.fix and f.fix is not None:
                    if lines is None:
                        lines = read_lines(path)
                    if f.fix(lines):
                        self.fixed += 1
                        fixed_now = True
                tag = "FIXED" if fixed_now else "ERROR"
                print(f"{tag} {rel}:{f.line}: {f.message}")
                if not fixed_now:
                    errors += 1
            if self.fix and lines is not None:
                write_text(path, "\n".join(lines) + "\n")
        if self.fix:
            print(f"\nFixed {self.fixed} reference(s). Re-run without --fix to confirm.")
        return 1 if errors else 0

    # ------------------------------------------------------------------ #
    def check_pubspec_floors(self, pubspec: Path, pkg_name: str) -> None:
        lines = read_lines(pubspec)
        in_deps = False
        for i, raw in enumerate(lines, start=1):
            if raw.strip().startswith("dependencies:"):
                in_deps = True
                continue
            if in_deps and raw and not raw[0].isspace():
                in_deps = False
            if not in_deps:
                continue
            m = re.match(r"^(\s+)([A-Za-z0-9_]+):\s*(.*?)\s*(?:#.*)?$", raw)
            if not m:
                continue
            dep, constraint = m.group(2), m.group(3).strip()
            target = self.packages.get(dep)
            if target is None or target["parsed"] is None or not constraint:
                continue
            current = target["version"]
            if constraint.startswith("^"):
                floor = constraint[1:]
                f = parse_version(floor)
                if f == target["parsed"]:
                    continue
                if f is None or not version_satisfies_caret(target["parsed"], floor):
                    self.findings.append(Finding(
                        pubspec, i,
                        f"{dep} {constraint} does not admit current {current}"))
                    continue
                self.findings.append(Finding(
                    pubspec, i,
                    f"{dep} floor {floor} != current {current}",
                    fix=self._line_fix(i, constraint, f"^{current}")
                    if self.fix else None))
            elif re.fullmatch(VERSION_RE, constraint):
                if constraint != current:
                    self.findings.append(Finding(
                        pubspec, i,
                        f"{dep} {constraint} != current {current}",
                        fix=self._line_fix(i, constraint, current)
                        if self.fix else None))
            elif any(op in constraint for op in (">=", "<=", ">", "<")):
                if not version_in_range(current, constraint):
                    self.findings.append(Finding(
                        pubspec, i,
                        f"{dep} {constraint} does not admit current {current}"))

    # ------------------------------------------------------------------ #
    def _md_token(self, line: str, token: re.Pattern) -> list[tuple[str, str]]:
        return [(m.group(1), m.group(2)) for m in token.finditer(line)]

    def check_md_pins(self, start: Path, recurse: bool = True) -> None:
        token = re.compile(r"`([A-Za-z0-9_]+)\s+(" + VERSION_RE + r")`")
        for path in walk_files((".md",), start, recurse=recurse):
            if self._skipped(path) or path.name == "CHANGELOG.md":
                continue
            lines = read_lines(path)
            for i, line in enumerate(lines, start=1):
                prev = lines[i - 2] if i >= 2 else ""
                in_pin_context = bool(
                    re.search(r"Version pin|The pin is|version pin", line)
                    or re.search(r"Version pin|The pin is|version pin", prev))
                for name, found in self._md_token(line, token):
                    if in_pin_context:
                        self.compare(path, i, name, found)
                # Yaml-shaped dependency snippets in code fences:
                #   cell: ^2.2.0
                m = re.match(r"^(\s+)([A-Za-z0-9_]+):\s*(\^?)(" + VERSION_RE + r")\s*(?:#.*)?$", line)
                if m and m.group(2) in self.packages:
                    name, found = m.group(2), m.group(4)
                    self.compare(path, i, name, found)

    # ------------------------------------------------------------------ #
    def check_verified_blocks(self, start: Path) -> None:
        token = re.compile(r"`package:([A-Za-z0-9_]+)`\s*—\s*`(" + VERSION_RE + r")`")
        for path in walk_files((".md",), start):
            if path.name == "CHANGELOG.md":
                continue
            lines = read_lines(path)
            for i, line in enumerate(lines, start=1):
                for name, found in self._md_token(line, token):
                    self.compare(path, i, name, found)

    # ------------------------------------------------------------------ #
    def check_pinned_at(self, start: Path) -> None:
        token = re.compile(r"pinned at `([A-Za-z0-9_]+):\s*(" + VERSION_RE + r")`")
        for path in walk_files((".dart", ".md"), start):
            if self._skipped(path) or path.name == "CHANGELOG.md":
                continue
            lines = read_lines(path)
            for i, line in enumerate(lines, start=1):
                for name, found in self._md_token(line, token):
                    self.compare(path, i, name, found)

    # ------------------------------------------------------------------ #
    def check_test_verification(self) -> None:
        token = re.compile(r"\*\*Package:\*\*\s*([A-Za-z0-9_]+)\s*\(v(" + VERSION_RE + r")\)")
        for path in walk_files(("TEST_VERIFICATION.md",), ROOT):
            if self._skipped(path):
                continue
            lines = read_lines(path)
            for i, line in enumerate(lines, start=1):
                for name, found in self._md_token(line, token):
                    self.compare(path, i, name, found)

    # ------------------------------------------------------------------ #
    def check_changelog_tops(self) -> None:
        for name, pkg in sorted(self.packages.items()):
            changelog = pkg["dir"] / "CHANGELOG.md"
            if not changelog.exists():
                continue
            for i, line in enumerate(read_lines(changelog), start=1):
                if not line.startswith("#"):
                    continue
                m = SEMVER_RE.search(line)
                if m:
                    found = m.group(0)
                    if found != pkg["version"]:
                        self.findings.append(Finding(
                            changelog, i,
                            f"top CHANGELOG heading {found} != pubspec "
                            f"{pkg['version']} (edit the CHANGELOG; no auto-fix)"))
                    break

    # ------------------------------------------------------------------ #
    def check_shields(self) -> None:
        badge = re.compile(r"img\.shields\.io/badge/([^-]+)-(" + VERSION_RE + r")-")
        for path in walk_files((".md",), ROOT):
            if self._skipped(path):
                continue
            owner = None
            for pkg_name, pkg in self.packages.items():
                try:
                    path.relative_to(pkg["dir"])
                    owner = pkg_name
                    break
                except ValueError:
                    pass
            lines = read_lines(path)
            for i, line in enumerate(lines, start=1):
                for m in badge.finditer(line):
                    label, found = m.group(1), m.group(2)
                    if label in self.packages:
                        self.compare(path, i, label, found)
                    elif label.lower() == "version" and owner:
                        self.compare(path, i, owner, found)

    # ------------------------------------------------------------------ #
    def check_table_rows(self) -> None:
        token = re.compile(
            r"^\|\s*`?([A-Za-z0-9_]+)`?\s*\|\s*`?(" + VERSION_RE + r")`?\s*\|")
        for path in walk_files((".md",), ROOT):
            if self._skipped(path) or path.name == "CHANGELOG.md":
                continue
            lines = read_lines(path)
            for i, line in enumerate(lines, start=1):
                for name, found in self._md_token(line, token):
                    if name in self.packages:
                        self.compare(path, i, name, found)

    # ------------------------------------------------------------------ #
    def report_stray(self) -> int:
        current_versions = {p["version"] for p in self.packages.values()}
        seen: dict[str, list[str]] = {}
        for path in walk_files((".md", ".dart", ".yaml"), ROOT):
            if path.name == "CHANGELOG.md":
                continue
            for i, line in enumerate(read_lines(path), start=1):
                for m in SEMVER_RE.finditer(line):
                    v = m.group(0)
                    if v in current_versions:
                        continue
                    rel = str(path.relative_to(ROOT))
                    seen.setdefault(v, []).append(f"{rel}:{i}")
        if not seen:
            print("No stray version strings found.")
            return 0
        print("Stray version strings (informational — review by hand):")
        for v in sorted(seen, key=lambda x: parse_version(x) or (0, 0, 0)):
            print(f"  {v}: {len(seen[v])} occurrence(s), e.g. {seen[v][0]}")
        return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fix", action="store_true",
                        help="rewrite structured pins/floors in place")
    parser.add_argument("--skip", default="",
                        help="comma-separated package names to skip "
                             "(defaults to the release policy set)")
    parser.add_argument("--include-skipped", action="store_true",
                        help="also check the release-policy skipped packages")
    parser.add_argument("--report-stray", action="store_true",
                        help="list loose old-version strings for human review")
    args = parser.parse_args()

    if not (ROOT / "pubspec.yaml").exists() or not (ROOT / "packages").is_dir():
        print("Run from the repository root (umbrella project).", file=sys.stderr)
        return 2

    packages = load_packages()
    if not packages:
        print("No packages found.", file=sys.stderr)
        return 2

    skip = set() if args.include_skipped else set(DEFAULT_SKIP)
    skip.update({s.strip() for s in args.skip.split(",") if s.strip()})
    skip_dirs: set[Path] = set()
    for name in list(packages):
        if name in skip or packages[name]["dir_name"] in skip:
            skip_dirs.add(packages[name]["dir"])
            packages.pop(name, None)

    checker = VersionChecker(packages, args.fix, skip_dirs=skip_dirs)

    for name, pkg in sorted(packages.items()):
        checker.check_pubspec_floors(pkg["pubspec"], name)
    for name, pkg in sorted(packages.items()):
        if pkg["dir"] != ROOT:
            checker.check_md_pins(pkg["dir"])
    checker.check_md_pins(ROOT, recurse=False)  # root README and root docs
    checker.check_md_pins(ROOT / "guide")
    checker.check_verified_blocks(ROOT / "guide")
    for name, pkg in sorted(packages.items()):
        if pkg["dir"] != ROOT:
            checker.check_pinned_at(pkg["dir"])
            skills = pkg["dir"] / "skills"
            if skills.is_dir():
                checker.check_pinned_at(skills)

    checker.check_test_verification()
    checker.check_changelog_tops()
    checker.check_shields()
    checker.check_table_rows()

    if args.report_stray:
        checker.report_stray()

    print("\nChecked packages: " + ", ".join(sorted(packages)))
    print("Current versions: " +
          ", ".join(f"{n} {p['version']}" for n, p in sorted(packages.items())))
    return checker.finish()


if __name__ == "__main__":
    sys.exit(main())
