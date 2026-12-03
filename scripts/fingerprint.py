"""Hash the portable application, companion, launchers, build inputs and developer checks."""
import hashlib
import json
from pathlib import Path
import sys

root = Path(__file__).resolve().parents[1]
top = (
    "App.tsx", "index.js", "app.json", "package.json", "package-lock.json", "babel.config.js",
    "metro.config.js", "tsconfig.json", ".eslintrc.cjs", ".prettierrc.json", ".gitignore",
    ".watchmanconfig",
)
ignored = {"node_modules", ".build", "Pods", "build", "xcuserdata", "__pycache__", ".git",
           ".DS_Store", ".xcode.env.local"}
inputs = [root / name for name in top]
for folder in ("src", "specs", "native", "ios", "scripts"):
    inputs.extend(p for p in (root / folder).rglob("*")
                  if p.is_file() and not (set(p.relative_to(root).parts) & ignored)
                  and not p.name.endswith((".pyc", ".xcuserstate")))
files = {p.relative_to(root).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
         for p in sorted(inputs)}
digest = hashlib.sha256("".join(f"{name}\0{value}\n" for name, value in sorted(files.items())).encode()).hexdigest()
manifest = {"algorithm": "sha256(sorted(relative-path + NUL + file-sha256 + LF))",
            "sourceSHA256": digest, "count": len(files), "files": files}
if len(sys.argv) == 2:
    Path(sys.argv[1]).write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n")
print(digest)
