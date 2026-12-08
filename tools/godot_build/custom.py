# Godot 4.7-stable slim template for Claw & Crown / Cartitas (2D, GDScript, gl_compatibility).
# Usage: scons platform=windows target=template_release custom_modules= ... see README.md
# (SCons loads this via `profile=` / custom.py lookup; we pass it with profile=path.)
import os

target = "template_release"
platform = "windows"
arch = "x86_64"

# --- optimisation ---
production = "yes"        # implies lto=auto, debug_symbols=no
optimize = "size"
lto = "full"
debug_symbols = "no"
use_static_cpp = "yes"
disable_exceptions = "yes"
deprecated = "yes"   # project uses deprecated APIs (e.g. Image.create in loading_screen.gd)
accesskit = "no"        # needs external deps; screen reader not needed

# --- rendering drivers: only OpenGL (gl_compatibility) ---
vulkan = "no"
d3d12 = "no"
opengl3 = "yes"
angle = "no"
use_volk = "no"

# --- engine feature cuts ---
disable_3d = "yes"
disable_navigation_2d = "yes"
disable_xr = "yes"
openxr = "no"
minizip = "no"
brotli = "no"
graphite = "no"
modules_enabled_by_default = "yes"

# Keep: gdscript, freetype, text_server_fb, svg, webp, png(core), mp3, ogg, vorbis, noise (FastNoiseLite),
#       godot_physics_2d, regex, jpg(small), zip off
_off = [
    "astcenc", "basis_universal", "bcdec", "betsy", "bmp", "camera", "csg", "cvtt", "dds", "enet",
    "etcpak", "fbx", "gltf", "gridmap", "hdr", "interactive_music", "jolt_physics", "jsonrpc", "ktx",
    "lightmapper_rd", "mbedtls", "meshoptimizer", "mobile_vr", "mono", "msdfgen", "multiplayer",
    "navigation_2d", "navigation_3d", "objectdb_profiler", "godot_physics_3d", "openxr", "raycast",
    "text_server_adv", "theora", "tinyexr", "tga", "upnp", "vhacd", "visual_shader", "webrtc",
    "websocket", "webxr", "xatlas_unwrap", "zip",
]
for _m in _off:
    globals()["module_%s_enabled" % _m] = "no"
module_text_server_fb_enabled = "yes"
