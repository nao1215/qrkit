#!/usr/bin/env python3
"""Keep a snapshot of a Gleam package's public API.

The snapshot lists every public module with its types, constructors,
type aliases, constants and function signatures, as reported by
`gleam export package-interface`. Documentation is left out, so only a
change to the API itself changes the snapshot.

    python3 scripts/public_api.py check [PACKAGE_DIR]
    python3 scripts/public_api.py update [PACKAGE_DIR]

`check` exits 1 and prints a diff when the API differs from the
committed snapshot. `update` rewrites the snapshot. PACKAGE_DIR is the
directory holding gleam.toml (default: the current directory); the
snapshot is PACKAGE_DIR/test/public_api.txt.
"""

import difflib
import json
import os
import subprocess
import sys
import tempfile

SNAPSHOT = os.path.join("test", "public_api.txt")
HEADER = (
    "// Public API of {name}, from `gleam export package-interface`.\n"
    "// Regenerate with `python3 scripts/public_api.py update` and review the diff:\n"
    "// a removed or changed line breaks callers, and so does a new constructor.\n"
)


def type_vars():
    names = {}

    def name(var_id):
        if var_id not in names:
            n = len(names)
            names[var_id] = chr(ord("a") + n % 26) + ("" if n < 26 else str(n // 26))
        return names[var_id]

    return name


def render_type(t, module, var):
    kind = t["kind"]
    if kind == "variable":
        return var(t["id"])
    if kind == "tuple":
        return "#(" + ", ".join(render_type(e, module, var) for e in t["elements"]) + ")"
    if kind == "fn":
        params = ", ".join(render_type(p, module, var) for p in t["parameters"])
        return "fn(" + params + ") -> " + render_type(t["return"], module, var)
    if kind == "named":
        name = t["name"]
        if t["module"] not in ("gleam", module):
            name = t["module"] + "." + name
        if t["parameters"]:
            name += "(" + ", ".join(render_type(p, module, var) for p in t["parameters"]) + ")"
        return name
    raise SystemExit("unknown type kind in package interface: " + kind)


def render_param(p, module, var):
    rendered = render_type(p["type"], module, var)
    return p["label"] + ": " + rendered if p.get("label") else rendered


def generics(count):
    if count == 0:
        return ""
    return "(" + ", ".join(chr(ord("a") + i) for i in range(count)) + ")"


def marks(item):
    # The compiler's per-target `implementations` flags are left out: they
    # are inferred, and a newer compiler can flip them without any change
    # to the package.
    return "  [deprecated]" if item.get("deprecation") else ""


def render_module(name, m):
    lines = ["module " + name]
    for tname in sorted(m["types"]):
        t = m["types"][tname]
        lines.append("  type " + tname + generics(t["parameters"]) + marks(t))
        for c in t["constructors"]:
            var = type_vars()
            ctor = c["name"]
            if c["parameters"]:
                ctor += "(" + ", ".join(render_param(p, name, var) for p in c["parameters"]) + ")"
            lines.append("    " + ctor + marks(c))
    for aname in sorted(m["type-aliases"]):
        a = m["type-aliases"][aname]
        var = type_vars()
        lines.append(
            "  type alias " + aname + generics(a["parameters"]) + " = "
            + render_type(a["alias"], name, var) + marks(a)
        )
    for cname in sorted(m["constants"]):
        c = m["constants"][cname]
        lines.append("  const " + cname + ": " + render_type(c["type"], name, type_vars()) + marks(c))
    for fname in sorted(m["functions"]):
        f = m["functions"][fname]
        var = type_vars()
        params = ", ".join(render_param(p, name, var) for p in f["parameters"])
        ret = render_type(f["return"], name, var)
        lines.append("  fn " + fname + "(" + params + ") -> " + ret + marks(f))
    return lines


def render(interface):
    out = HEADER.format(name=interface["name"])
    for name in sorted(interface["modules"]):
        out += "\n" + "\n".join(render_module(name, interface["modules"][name])) + "\n"
    return out


def export(package_dir):
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "interface.json")
        subprocess.run(
            ["gleam", "export", "package-interface", "--out", path],
            cwd=package_dir,
            check=True,
            stdout=subprocess.DEVNULL,
        )
        with open(path, encoding="utf-8") as f:
            return json.load(f)


def main(argv):
    if len(argv) not in (2, 3) or argv[1] not in ("check", "update"):
        sys.stderr.write(__doc__)
        return 2
    package_dir = argv[2] if len(argv) == 3 else "."
    snapshot = os.path.join(package_dir, SNAPSHOT)
    actual = render(export(package_dir))
    if argv[1] == "update":
        with open(snapshot, "w", encoding="utf-8") as f:
            f.write(actual)
        print("wrote " + snapshot)
        return 0
    try:
        with open(snapshot, encoding="utf-8") as f:
            expected = f.read()
    except FileNotFoundError:
        expected = ""
    if actual == expected:
        print("public API matches " + snapshot)
        return 0
    sys.stdout.writelines(
        difflib.unified_diff(
            expected.splitlines(keepends=True),
            actual.splitlines(keepends=True),
            fromfile=snapshot,
            tofile="current public API",
        )
    )
    print(
        "\nThe public API differs from " + snapshot + ".\n"
        "If the change is intended, run `python3 scripts/public_api.py update"
        + ("" if package_dir == "." else " " + package_dir)
        + "` and commit the snapshot."
    )
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
