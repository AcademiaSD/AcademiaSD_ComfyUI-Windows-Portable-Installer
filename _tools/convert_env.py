# AcademiaSD - helper of 5_Convert_Old_ComfyUI.bat (runs with the NEW python_embeded)
#
#   scan    <old site-packages> <out.json>            packages of the old environment (works even if it is broken)
#   copy    <old site-packages> <name> [...]          copies installed packages file by file (same Python version only)
#   missing <custom_nodes> <old.json> <0|1 changed>   prints the requirements that are still not installed
import importlib.metadata as metadata
import json
import os
import re
import shutil
import sys

try:
    from packaging.requirements import InvalidRequirement, Requirement
    from packaging.version import InvalidVersion, Version
except ImportError:
    from pip._vendor.packaging.requirements import InvalidRequirement, Requirement
    from pip._vendor.packaging.version import InvalidVersion, Version

# installed by their own step (PyTorch, Triton/Sage) or by ComfyUI's requirements
OWN = re.compile(
    r"^(torch|torchvision|torchaudio|xformers|triton|triton-windows|sageattention|flash-attn|pip|uv|wheel|pygit2|"
    r"comfyui-manager|comfy-aimdo|comfy-kitchen|comfy-angle|comfyui-frontend-package|comfyui-embedded-docs|comfyui-workflow-templates.*)$"
)
# packages that provide the same module: one of them is enough
SAME = [
    {"opencv-python", "opencv-python-headless", "opencv-contrib-python", "opencv-contrib-python-headless"},
    {"onnxruntime", "onnxruntime-gpu", "onnxruntime-directml"},
]


def norm(name):
    return re.sub(r"[-_.]+", "-", name).lower()


def version_key(text):
    try:
        return Version(text)
    except InvalidVersion:
        return Version("0")


def distributions(path=None):
    """name -> newest distribution (old environments often keep leftovers of previous versions)"""
    found = {}
    for dist in metadata.distributions(path=[path]) if path else metadata.distributions():
        try:
            name, version = dist.metadata["Name"], dist.version
        except Exception:
            continue
        if not name or not version:
            continue
        key = norm(name)
        if key not in found or version_key(version) > version_key(found[key].version):
            found[key] = dist
    return found


def scan(site_packages, out):
    packages = []
    for key, dist in sorted(distributions(site_packages).items()):
        kind, url = "index", ""
        try:
            direct = json.loads(dist.read_text("direct_url.json") or "{}")
        except ValueError:
            direct = {}
        link = direct.get("url", "")
        if direct.get("dir_info", {}).get("editable"):
            kind, url = "editable", link
        elif "vcs_info" in direct:
            info = direct["vcs_info"]
            kind, url = "git", "%s+%s@%s" % (info.get("vcs", "git"), link, info.get("commit_id", ""))
        elif link.startswith("http"):
            kind, url = "url", link
        packages.append({"name": key, "version": dist.version.split("+")[0], "kind": kind, "url": url, "own": bool(OWN.match(key))})
    with open(out, "w", encoding="utf-8") as f:
        json.dump(packages, f, indent=1)
    print(len(packages))


def copy(site_packages, names):
    target_root = os.path.realpath(next(p for p in sys.path if p.lower().endswith("site-packages")))
    source_root = os.path.realpath(site_packages)
    old = distributions(site_packages)
    for name in names:
        dist = old.get(norm(name))
        count = 0
        for file in (dist.files or []) if dist else []:
            source = os.path.realpath(os.path.join(source_root, str(file)))
            # only modules: the .exe launchers of Scripts contain the old path
            if not source.startswith(source_root + os.sep) or not os.path.isfile(source):
                continue
            target = os.path.join(target_root, os.path.relpath(source, source_root))
            os.makedirs(os.path.dirname(target), exist_ok=True)
            shutil.copy2(source, target)
            count += 1
        print("%s %d" % (name, count))


def read_lines(path):
    with open(path, "rb") as f:
        raw = f.read()
    encoding = "utf-16" if raw[:2] in (b"\xff\xfe", b"\xfe\xff") else "utf-8-sig"
    return raw.decode(encoding, errors="replace").splitlines()


def missing(custom_nodes, old_json, changed):
    installed = set(distributions())
    with open(old_json, encoding="utf-8-sig") as f:
        before = {p["name"] for p in json.load(f)}
    wanted = {}

    def add(name, text, origin):
        if name in installed or OWN.match(name) or name in wanted:
            return
        for group in SAME:
            if name in group and (group & installed or group & set(wanted)):
                return
        wanted[name] = (text, origin)

    for node in sorted(os.listdir(custom_nodes)):
        path = os.path.join(custom_nodes, node, "requirements.txt")
        if node.endswith(".disabled") or node.startswith(".") or not os.path.isfile(path):
            continue
        # the classic Manager is now a package of ComfyUI
        if "comfyui-manager" in node.lower():
            continue
        for line in read_lines(path):
            line = re.split(r"\s+#|^#", line.strip())[0].strip()
            if not line or line.startswith("-"):
                continue
            if re.match(r"^(git\+|https?://)", line):
                egg = re.search(r"#egg=([\w.-]+)", line)
                name = egg.group(1) if egg else re.sub(r"(\.git)?(@[^/]*)?$", "", line.rstrip("/")).split("/")[-1]
                add(norm(name), line, node)
                continue
            try:
                req = Requirement(line)
            except InvalidRequirement:
                continue
            if req.marker is None or req.marker.evaluate():
                add(norm(req.name), line, node)

    # dependencies of the packages: only what the old environment had, or everything if Python changed
    for key, dist in distributions().items():
        for text in dist.requires or []:
            try:
                req = Requirement(text)
                if req.marker is not None and not req.marker.evaluate({"extra": ""}):
                    continue
            except Exception:
                continue
            name = norm(req.name)
            if changed or name in before:
                add(name, "%s%s" % (req.name, req.specifier), key)

    for name, (text, origin) in wanted.items():
        print("%s\t%s" % (text, origin))


if __name__ == "__main__":
    command = sys.argv[1]
    if command == "scan":
        scan(sys.argv[2], sys.argv[3])
    elif command == "copy":
        copy(sys.argv[2], sys.argv[3:])
    elif command == "missing":
        missing(sys.argv[2], sys.argv[3], sys.argv[4] == "1")
