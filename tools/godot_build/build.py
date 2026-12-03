"""Builds the slim Godot template. Reads options from custom.py and passes them as CLI args to scons
(profile=custom.py is not applied before platform option checks, e.g. d3d12, so we pass explicitly).
Usage: python tools/godot_build/build.py [godot_src_dir]   (default E:/godot-src)"""
import os, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1] if len(sys.argv) > 1 else "E:/godot-src"
ns = {}
exec(open(os.path.join(here, "custom.py")).read(), ns)
args = ["%s=%s" % (k, v) for k, v in ns.items() if not k.startswith("_") and k != "os"]
cmd = [sys.executable, "-m", "SCons", "-j8"] + args
print(" ".join(cmd), flush=True)
sys.exit(subprocess.call(cmd, cwd=src))
