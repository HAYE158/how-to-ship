#!/usr/bin/env python3
"""GLB v2 自动化清洗脚本（对照 docs/小型动物模型规范.md v0.2 §6）。

无需 trimesh / pygltflib，仅依赖 Python 标准库 + numpy + Pillow。
v0.2 默认开启 --keep-texture（保留贴图与 UV），仅做去扩展、关双面、规范 PBR、
烘焙节点层级矩阵（含 Z-up +90° X 旋转）、绕 Y 轴朝向修正、按物种缩放、pivot 归底、
超分辨率贴图等比缩小与 4 字节对齐 GLB v2 写回。

严禁覆盖源文件：若输出路径解析后与源文件相同，脚本将直接报错拒绝。

示例：
    python tools/glb_clean.py assets/beach_crab/beach_crab.glb --out out_dir --palette 32
    python tools/glb_clean.py assets_raw --out assets/models --palette 32
    python tools/glb_clean.py assets_raw --report-only
    python tools/glb_clean.py src.glb --out out_dir --vertex-color --flat --sample brightest
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import math
import os
import struct
import sys
from pathlib import Path
from typing import Any

# Windows PowerShell 5.1 控制台 UTF-8 输出保护
if hasattr(sys.stdout, "reconfigure"):
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
if hasattr(sys.stderr, "reconfigure"):
    try:
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

_missing_deps: list[str] = []
try:
    import numpy as np
except ImportError:
    _missing_deps.append("numpy")
try:
    from PIL import Image
except ImportError:
    _missing_deps.append("Pillow")

if _missing_deps:
    sys.stderr.write(
        f"[ERROR] 缺少 Python 依赖：{', '.join(_missing_deps)}\n"
        "请先执行以下命令安装（无需 trimesh / pygltflib）：\n"
        "    pip install -r tools/requirements.txt\n"
    )
    sys.exit(2)


GLB_MAGIC = b"glTF"
CHUNK_JSON = b"JSON"
CHUNK_BIN = b"BIN\x00"

TARGET_METALLIC = 0.0
TARGET_ROUGHNESS = 0.85
DEFAULT_MAX_TEX = 512

# 对照 docs/小型动物模型规范.md §1 物种水平尺寸表（单位：米）
SPECIES_SIZES: dict[str, float] = {
    "squirrel": 0.30,
    "rabbit": 0.35,
    "crab": 0.40,
    "lobster": 0.40,
    "clam": 0.25,
    "scallop": 0.25,
    "conch": 0.25,
    "shell": 0.25,
    "fox": 0.90,
    "raccoon": 0.70,
}

COMPONENT_DTYPE: dict[int, tuple[np.dtype[Any], int]] = {
    5120: (np.dtype("<i1"), 1),  # BYTE
    5121: (np.dtype("<u1"), 1),  # UNSIGNED_BYTE
    5122: (np.dtype("<i2"), 2),  # SHORT
    5123: (np.dtype("<u2"), 2),  # UNSIGNED_SHORT
    5125: (np.dtype("<u4"), 4),  # UNSIGNED_INT
    5126: (np.dtype("<f4"), 4),  # FLOAT
}

TYPE_COMPONENTS: dict[str, int] = {
    "SCALAR": 1,
    "VEC2": 2,
    "VEC3": 3,
    "VEC4": 4,
    "MAT2": 4,
    "MAT3": 9,
    "MAT4": 16,
}

# --flat 面内 10 点重心采样权重（3 顶点 + 3 边中点 + 重心 + 3 偏心内点）
BARYCENTRIC_SAMPLES = np.array(
    [
        [1.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        [0.0, 0.0, 1.0],
        [0.5, 0.5, 0.0],
        [0.0, 0.5, 0.5],
        [0.5, 0.0, 0.5],
        [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0],
        [0.6, 0.2, 0.2],
        [0.2, 0.6, 0.2],
        [0.2, 0.2, 0.6],
    ],
    dtype=np.float64,
)


def match_species(path: Path) -> tuple[str | None, float | None]:
    stem_lower = path.stem.lower()
    for key in sorted(SPECIES_SIZES.keys(), key=len, reverse=True):
        if key in stem_lower:
            return key, SPECIES_SIZES[key]
    return None, None


def is_same_path(a: Path, b: Path) -> bool:
    try:
        ra = a.resolve()
        rb = b.resolve()
    except OSError:
        ra = Path(os.path.abspath(str(a)))
        rb = Path(os.path.abspath(str(b)))
    if os.path.normcase(str(ra)) == os.path.normcase(str(rb)):
        return True
    if ra.exists() and rb.exists():
        try:
            return os.path.samefile(ra, rb)
        except OSError:
            return False
    return False


def srgb_to_linear(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.04045, c / 12.92, np.power((c + 0.055) / 1.055, 2.4))


def linear_to_srgb(c: np.ndarray) -> np.ndarray:
    c = np.clip(c, 0.0, 1.0)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1.0 / 2.4) - 0.055)


def read_glb(path: Path) -> tuple[dict[str, Any], bytes, int]:
    raw = path.read_bytes()
    file_size = len(raw)
    if file_size < 12:
        raise ValueError(f"文件过小（{file_size} B），不是有效的 GLB v2 文件")
    magic, version, declared_len = struct.unpack_from("<4sII", raw, 0)
    if magic != GLB_MAGIC:
        raise ValueError(f"无效 GLB magic: {magic!r}")
    if version != 2:
        raise ValueError(f"不支持的 GLB 版本: {version}")
    if declared_len > file_size:
        raise ValueError(f"GLB 头部声明长度 {declared_len} 大于实际文件大小 {file_size}")

    offset = 12
    gltf_json: dict[str, Any] | None = None
    bin_chunk = b""
    while offset + 8 <= declared_len:
        chunk_len, chunk_type = struct.unpack_from("<I4s", raw, offset)
        offset += 8
        if offset + chunk_len > declared_len:
            raise ValueError(f"GLB chunk 越界: type={chunk_type!r}, len={chunk_len}")
        chunk_data = raw[offset : offset + chunk_len]
        offset += chunk_len
        if chunk_type == CHUNK_JSON and gltf_json is None:
            gltf_json = json.loads(chunk_data.decode("utf-8"))
        elif chunk_type == CHUNK_BIN and not bin_chunk:
            bin_chunk = chunk_data

    if gltf_json is None:
        raise ValueError("GLB 缺少 JSON chunk")
    if "KHR_draco_mesh_compression" in gltf_json.get("extensionsRequired", []):
        raise ValueError("暂不支持 Draco 压缩网格（KHR_draco_mesh_compression）")
    return gltf_json, bin_chunk, file_size


def resolve_buffer_bytes(
    gltf: dict[str, Any], bin_chunk: bytes, buffer_index: int, base_dir: Path
) -> bytes:
    buf = gltf["buffers"][buffer_index]
    uri = buf.get("uri")
    if uri is None:
        return bin_chunk
    if uri.startswith("data:"):
        _, b64_part = uri.split(",", 1)
        return base64.b64decode(b64_part)
    ext_path = (base_dir / uri).resolve()
    if not ext_path.is_file():
        raise ValueError(f"找不到外部 buffer 文件: {uri}")
    return ext_path.read_bytes()


def read_accessor(
    gltf: dict[str, Any], bin_chunk: bytes, accessor_index: int, base_dir: Path
) -> np.ndarray:
    acc = gltf["accessors"][accessor_index]
    comp_type = int(acc["componentType"])
    acc_type = str(acc["type"])
    count = int(acc["count"])
    dtype, comp_size = COMPONENT_DTYPE[comp_type]
    num_comps = TYPE_COMPONENTS[acc_type]
    elem_size = comp_size * num_comps

    bv_index = acc.get("bufferView")
    if bv_index is None:
        arr = np.zeros((count, num_comps), dtype=dtype)
    else:
        bv = gltf["bufferViews"][int(bv_index)]
        buf_bytes = resolve_buffer_bytes(gltf, bin_chunk, int(bv["buffer"]), base_dir)
        start = int(bv.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
        stride = int(bv.get("byteStride", 0))
        if stride == 0 or stride == elem_size:
            raw_slice = buf_bytes[start : start + count * elem_size]
            arr = np.frombuffer(raw_slice, dtype=dtype, count=count * num_comps).copy()
            arr = arr.reshape((count, num_comps))
        else:
            out = np.empty((count, num_comps), dtype=dtype)
            for i in range(count):
                s = start + i * stride
                out[i] = np.frombuffer(buf_bytes[s : s + elem_size], dtype=dtype, count=num_comps)
            arr = out

    sparse = acc.get("sparse")
    if sparse:
        s_count = int(sparse["count"])
        s_idx_info = sparse["indices"]
        s_idx_bv = gltf["bufferViews"][int(s_idx_info["bufferView"])]
        s_idx_buf = resolve_buffer_bytes(gltf, bin_chunk, int(s_idx_bv["buffer"]), base_dir)
        s_idx_start = int(s_idx_bv.get("byteOffset", 0)) + int(s_idx_info.get("byteOffset", 0))
        s_idx_dtype, _ = COMPONENT_DTYPE[int(s_idx_info["componentType"])]
        s_indices = np.frombuffer(s_idx_buf, dtype=s_idx_dtype, count=s_count, offset=s_idx_start)

        s_val_info = sparse["values"]
        s_val_bv = gltf["bufferViews"][int(s_val_info["bufferView"])]
        s_val_buf = resolve_buffer_bytes(gltf, bin_chunk, int(s_val_bv["buffer"]), base_dir)
        s_val_start = int(s_val_bv.get("byteOffset", 0)) + int(s_val_info.get("byteOffset", 0))
        s_vals = np.frombuffer(
            s_val_buf, dtype=dtype, count=s_count * num_comps, offset=s_val_start
        ).reshape((s_count, num_comps))
        arr[s_indices] = s_vals

    if acc.get("normalized", False):
        f_arr = arr.astype(np.float64)
        if comp_type == 5120:
            f_arr = np.maximum(f_arr / 127.0, -1.0)
        elif comp_type == 5121:
            f_arr = f_arr / 255.0
        elif comp_type == 5122:
            f_arr = np.maximum(f_arr / 32767.0, -1.0)
        elif comp_type == 5123:
            f_arr = f_arr / 65535.0
        arr = f_arr

    if num_comps == 1:
        return arr.reshape((count,))
    return arr


def read_image_bytes(
    gltf: dict[str, Any], bin_chunk: bytes, img_def: dict[str, Any], base_dir: Path
) -> tuple[bytes | None, str]:
    mime = str(img_def.get("mimeType", ""))
    if "bufferView" in img_def:
        bv = gltf["bufferViews"][int(img_def["bufferView"])]
        buf = resolve_buffer_bytes(gltf, bin_chunk, int(bv["buffer"]), base_dir)
        off = int(bv.get("byteOffset", 0))
        ln = int(bv["byteLength"])
        return buf[off : off + ln], mime
    uri = img_def.get("uri")
    if isinstance(uri, str):
        if uri.startswith("data:"):
            header, b64_part = uri.split(",", 1)
            if not mime and ";" in header:
                mime = header[5:].split(";", 1)[0]
            return base64.b64decode(b64_part), mime
        ext_path = (base_dir / uri).resolve()
        if ext_path.is_file():
            if not mime:
                suf = ext_path.suffix.lower()
                mime = "image/jpeg" if suf in (".jpg", ".jpeg") else "image/png"
            return ext_path.read_bytes(), mime
    return None, mime


def quat_to_mat4(q: list[float]) -> np.ndarray:
    x, y, z, w = float(q[0]), float(q[1]), float(q[2]), float(q[3])
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n > 1e-12:
        x, y, z, w = x / n, y / n, z / n, w / n
    else:
        x, y, z, w = 0.0, 0.0, 0.0, 1.0
    m = np.eye(4, dtype=np.float64)
    m[0, 0] = 1.0 - 2.0 * (y * y + z * z)
    m[0, 1] = 2.0 * (x * y - z * w)
    m[0, 2] = 2.0 * (x * z + y * w)
    m[1, 0] = 2.0 * (x * y + z * w)
    m[1, 1] = 1.0 - 2.0 * (x * x + z * z)
    m[1, 2] = 2.0 * (y * z - x * w)
    m[2, 0] = 2.0 * (x * z - y * w)
    m[2, 1] = 2.0 * (y * z + x * w)
    m[2, 2] = 1.0 - 2.0 * (x * x + y * y)
    return m


def rot_y_mat3(angle_deg: float) -> np.ndarray:
    rad = math.radians(angle_deg)
    c = math.cos(rad)
    s = math.sin(rad)
    # 右手系绕 +Y 轴旋转（与 glTF / Godot 约定一致）
    return np.array(
        [
            [c, 0.0, s],
            [0.0, 1.0, 0.0],
            [-s, 0.0, c],
        ],
        dtype=np.float64,
    )


def node_local_matrix(node: dict[str, Any]) -> np.ndarray:
    if "matrix" in node:
        return np.array(node["matrix"], dtype=np.float64).reshape((4, 4), order="F")
    t = node.get("translation", [0.0, 0.0, 0.0])
    r = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    s = node.get("scale", [1.0, 1.0, 1.0])
    tm = np.eye(4, dtype=np.float64)
    tm[0, 3], tm[1, 3], tm[2, 3] = float(t[0]), float(t[1]), float(t[2])
    rm = quat_to_mat4(r)
    sm = np.diag([float(s[0]), float(s[1]), float(s[2]), 1.0])
    return tm @ rm @ sm


def normalize_vectors(vecs: np.ndarray, fallback: tuple[float, float, float] = (0.0, 1.0, 0.0)) -> np.ndarray:
    norms = np.linalg.norm(vecs, axis=-1, keepdims=True)
    safe = np.where(norms > 1e-12, norms, 1.0)
    out = vecs / safe
    zero_mask = (norms.squeeze(-1) <= 1e-12)
    if np.any(zero_mask):
        out[zero_mask] = np.array(fallback, dtype=vecs.dtype)
    return out


def expand_primitive_indices(raw_indices: np.ndarray | None, vert_count: int, mode: int) -> np.ndarray:
    if raw_indices is None:
        idx = np.arange(vert_count, dtype=np.uint32)
    else:
        idx = raw_indices.astype(np.uint32, copy=False).reshape(-1)
    if mode == 4:  # TRIANGLES
        usable = (len(idx) // 3) * 3
        return idx[:usable].reshape((-1, 3)).copy()
    if mode == 5:  # TRIANGLE_STRIP
        if len(idx) < 3:
            return np.zeros((0, 3), dtype=np.uint32)
        tris = []
        for i in range(len(idx) - 2):
            a, b, c = idx[i], idx[i + 1], idx[i + 2]
            if a == b or b == c or a == c:
                continue
            tris.append((a, b, c) if i % 2 == 0 else (b, a, c))
        return np.array(tris, dtype=np.uint32).reshape((-1, 3)) if tris else np.zeros((0, 3), dtype=np.uint32)
    if mode == 6:  # TRIANGLE_FAN
        if len(idx) < 3:
            return np.zeros((0, 3), dtype=np.uint32)
        tris = [(idx[0], idx[i], idx[i + 1]) for i in range(1, len(idx) - 1)]
        return np.array(tris, dtype=np.uint32).reshape((-1, 3))
    raise ValueError(f"不支持的图元模式 mode={mode}（仅支持三角面 4/5/6）")


def apply_wrap(coord: np.ndarray, wrap_mode: int) -> np.ndarray:
    if wrap_mode == 33071:  # CLAMP_TO_EDGE
        return np.clip(coord, 0.0, 1.0)
    if wrap_mode == 33648:  # MIRRORED_REPEAT
        mod2 = np.mod(coord, 2.0)
        return np.where(mod2 <= 1.0, mod2, 2.0 - mod2)
    # 10497 REPEAT（glTF 默认）
    return np.mod(coord, 1.0)


def sample_image_bilinear(
    img_srgb: np.ndarray, uv: np.ndarray, wrap_s: int = 10497, wrap_t: int = 10497
) -> np.ndarray:
    """img_srgb: (H, W, 3) float64 [0, 1]; uv: (..., 2) -> (..., 3) float64 [0, 1]."""
    h, w, _ = img_srgb.shape
    u = apply_wrap(uv[..., 0], wrap_s)
    v = apply_wrap(uv[..., 1], wrap_t)
    x = u * max(w - 1, 0)
    y = v * max(h - 1, 0)
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    x1 = np.clip(x0 + 1, 0, w - 1)
    y1 = np.clip(y0 + 1, 0, h - 1)
    x0 = np.clip(x0, 0, w - 1)
    y0 = np.clip(y0, 0, h - 1)
    fx = (x - x0)[..., None]
    fy = (y - y0)[..., None]
    c00 = img_srgb[y0, x0]
    c10 = img_srgb[y0, x1]
    c01 = img_srgb[y1, x0]
    c11 = img_srgb[y1, x1]
    return (
        c00 * (1.0 - fx) * (1.0 - fy)
        + c10 * fx * (1.0 - fy)
        + c01 * (1.0 - fx) * fy
        + c11 * fx * fy
    )


def sample_image_brightest_3x3(
    img_srgb: np.ndarray, uv: np.ndarray, wrap_s: int = 10497, wrap_t: int = 10497
) -> np.ndarray:
    """在每个顶点 UV 周围 3×3 纹素窗口内取亮度最高的颜色。"""
    h, w, _ = img_srgb.shape
    u = apply_wrap(uv[:, 0], wrap_s)
    v = apply_wrap(uv[:, 1], wrap_t)
    cx = np.rint(u * max(w - 1, 0)).astype(np.int64)
    cy = np.rint(v * max(h - 1, 0)).astype(np.int64)
    offsets = [(-1, -1), (0, -1), (1, -1), (-1, 0), (0, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]
    samples = []
    for dx, dy in offsets:
        sx = (cx + dx) % w if wrap_s == 10497 else np.clip(cx + dx, 0, w - 1)
        sy = (cy + dy) % h if wrap_t == 10497 else np.clip(cy + dy, 0, h - 1)
        samples.append(img_srgb[sy, sx])
    stack = np.stack(samples, axis=1)  # (N, 9, 3)
    lum = 0.2126 * stack[..., 0] + 0.7152 * stack[..., 1] + 0.0722 * stack[..., 2]
    best = np.argmax(lum, axis=1)
    return stack[np.arange(len(cx)), best]


def normalize_rgb_brightness(rgb_01: np.ndarray, target: float) -> tuple[np.ndarray, float, float]:
    """按 Rec.709 均值亮度将 sRGB [0,1] 归一到 target，返回 (新数组, 缩放前均值, 增益)。"""
    lum = 0.2126 * rgb_01[..., 0] + 0.7152 * rgb_01[..., 1] + 0.0722 * rgb_01[..., 2]
    non_dark = lum[lum > 0.01]
    mean_lum = float(non_dark.mean()) if non_dark.size > 0 else float(lum.mean())
    if mean_lum <= 1e-6:
        return rgb_01, mean_lum, 1.0
    gain = float(target) / mean_lum
    return np.clip(rgb_01 * gain, 0.0, 1.0), mean_lum, gain


def process_albedo_image(
    im_raw: Image.Image,
    src_mime: str,
    alpha_mode: str,
    max_tex: int,
    palette_n: int,
    normalize_target: float | None,
    base_color_factor: list[float] | None,
) -> dict[str, Any]:
    """处理 albedo 贴图：去冗余 Alpha、等比缩放、叠乘 baseColorFactor、亮度归一、量化。"""
    orig_w, orig_h = im_raw.size
    orig_mode = im_raw.mode
    keep_alpha = alpha_mode != "OPAQUE" and (
        ("A" in orig_mode) or (orig_mode == "P" and "transparency" in im_raw.info)
    )
    alpha_channel: Image.Image | None = None
    if keep_alpha:
        rgba = im_raw.convert("RGBA")
        rgb_im = rgba.convert("RGB")
        alpha_channel = rgba.getchannel("A")
    else:
        rgb_im = im_raw.convert("RGB")

    # 超分辨率等比缩小
    resized = False
    w, h = rgb_im.size
    if max_tex > 0 and max(w, h) > max_tex:
        scale = max_tex / float(max(w, h))
        new_w = max(1, int(round(w * scale)))
        new_h = max(1, int(round(h * scale)))
        rgb_im = rgb_im.resize((new_w, new_h), Image.Resampling.LANCZOS)
        if alpha_channel is not None:
            alpha_channel = alpha_channel.resize((new_w, new_h), Image.Resampling.LANCZOS)
        resized = True

    arr_srgb = np.asarray(rgb_im, dtype=np.float64) / 255.0

    # 若材质存在非白色 baseColorFactor，则烘焙进贴图以便将 baseColorFactor 统一为 [1,1,1,1]
    tinted = False
    if base_color_factor is not None and len(base_color_factor) >= 3:
        bcf = np.array(base_color_factor[:3], dtype=np.float64)
        if np.max(np.abs(bcf - 1.0)) > 1e-3:
            arr_lin = srgb_to_linear(arr_srgb) * np.clip(bcf, 0.0, 4.0)
            arr_srgb = linear_to_srgb(arr_lin)
            tinted = True

    norm_info: dict[str, float] | None = None
    if normalize_target is not None:
        arr_srgb, prev_lum, gain = normalize_rgb_brightness(arr_srgb, normalize_target)
        norm_info = {"before_lum": round(prev_lum, 4), "target": normalize_target, "gain": round(gain, 4)}

    rgb_im = Image.fromarray(np.rint(arr_srgb * 255.0).clip(0, 255).astype(np.uint8), mode="RGB")

    quantized_im: Image.Image | None = None
    if palette_n > 0:
        n_colors = max(2, min(256, int(palette_n)))
        quantized_im = rgb_im.quantize(
            colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE
        )
        rgb_im = quantized_im.convert("RGB")
        arr_srgb = np.asarray(rgb_im, dtype=np.float64) / 255.0

    # 编码侧车 PNG 与 GLB 内嵌图
    if alpha_channel is not None:
        sidecar_im = rgb_im.copy()
        sidecar_im.putalpha(alpha_channel)
        png_buf = io.BytesIO()
        sidecar_im.save(png_buf, format="PNG", optimize=True)
        sidecar_png_bytes = png_buf.getvalue()
        embed_bytes = sidecar_png_bytes
        embed_mime = "image/png"
    else:
        png_buf = io.BytesIO()
        if quantized_im is not None:
            # 量化后使用无透明度的索引 PNG，无损保留精确调色且体积显著减小
            quantized_im.save(png_buf, format="PNG", optimize=True)
        else:
            rgb_im.save(png_buf, format="PNG", optimize=True)
        png_bytes = png_buf.getvalue()
        sidecar_png_bytes = png_bytes

        is_src_jpeg = src_mime.lower() in ("image/jpeg", "image/jpg") or (im_raw.format == "JPEG")
        if is_src_jpeg and palette_n <= 0:
            jpg_buf = io.BytesIO()
            rgb_im.save(jpg_buf, format="JPEG", quality=90, optimize=True)
            jpg_bytes = jpg_buf.getvalue()
            if len(jpg_bytes) < len(png_bytes):
                embed_bytes = jpg_bytes
                embed_mime = "image/jpeg"
            else:
                embed_bytes = png_bytes
                embed_mime = "image/png"
        else:
            embed_bytes = png_bytes
            embed_mime = "image/png"

    final_w, final_h = rgb_im.size
    return {
        "orig_size": (orig_w, orig_h),
        "orig_mode": orig_mode,
        "final_size": (final_w, final_h),
        "has_alpha": alpha_channel is not None,
        "stripped_alpha": ("A" in orig_mode or (orig_mode == "P" and "transparency" in im_raw.info))
        and alpha_channel is None,
        "resized": resized,
        "tinted": tinted,
        "palette": palette_n,
        "norm_info": norm_info,
        "srgb_array": arr_srgb,
        "embed_bytes": embed_bytes,
        "embed_mime": embed_mime,
        "sidecar_png_bytes": sidecar_png_bytes,
    }


class BinBuilder:
    """4 字节对齐的 GLB 二进制 buffer / bufferView / accessor 构建器。"""

    def __init__(self) -> None:
        self.buf = bytearray()
        self.buffer_views: list[dict[str, Any]] = []
        self.accessors: list[dict[str, Any]] = []

    def _align4(self) -> None:
        rem = len(self.buf) % 4
        if rem:
            self.buf.extend(b"\x00" * (4 - rem))

    def add_bytes(self, data: bytes, target: int | None = None) -> int:
        self._align4()
        offset = len(self.buf)
        self.buf.extend(data)
        bv: dict[str, Any] = {
            "buffer": 0,
            "byteOffset": offset,
            "byteLength": len(data),
        }
        if target is not None:
            bv["target"] = target
        idx = len(self.buffer_views)
        self.buffer_views.append(bv)
        return idx

    def add_accessor(
        self,
        arr: np.ndarray,
        component_type: int,
        acc_type: str,
        target: int | None = None,
        normalized: bool = False,
        include_minmax: bool = True,
    ) -> int:
        dtype, _ = COMPONENT_DTYPE[component_type]
        arr_c = np.ascontiguousarray(arr.astype(dtype, copy=False))
        bv_idx = self.add_bytes(arr_c.tobytes(), target=target)
        acc: dict[str, Any] = {
            "bufferView": bv_idx,
            "componentType": component_type,
            "count": int(arr_c.shape[0]),
            "type": acc_type,
        }
        if normalized:
            acc["normalized"] = True
        if include_minmax and arr_c.shape[0] > 0:
            if acc_type == "SCALAR":
                flat = arr_c.reshape(-1)
                if component_type == 5126:
                    acc["min"] = [float(flat.min())]
                    acc["max"] = [float(flat.max())]
                else:
                    acc["min"] = [int(flat.min())]
                    acc["max"] = [int(flat.max())]
            else:
                mins = arr_c.min(axis=0)
                maxs = arr_c.max(axis=0)
                if component_type == 5126:
                    acc["min"] = [float(v) for v in mins]
                    acc["max"] = [float(v) for v in maxs]
                else:
                    acc["min"] = [int(v) for v in mins]
                    acc["max"] = [int(v) for v in maxs]
        idx = len(self.accessors)
        self.accessors.append(acc)
        return idx

    def finalize_bytes(self) -> bytes:
        self._align4()
        return bytes(self.buf)


def build_glb_bytes(gltf: dict[str, Any], bin_data: bytes) -> bytes:
    # JSON chunk 必须以空格 0x20 补齐至 4 字节（glTF 2.0 §4.4.3）
    json_raw = json.dumps(gltf, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    json_pad = (4 - (len(json_raw) % 4)) % 4
    json_chunk = json_raw + (b" " * json_pad)

    # BIN chunk 必须以 0x00 补齐至 4 字节
    bin_pad = (4 - (len(bin_data) % 4)) % 4
    bin_chunk = bin_data + (b"\x00" * bin_pad)

    total_len = 12 + 8 + len(json_chunk) + (8 + len(bin_chunk) if len(bin_chunk) > 0 else 0)
    out = bytearray()
    out.extend(struct.pack("<4sII", GLB_MAGIC, 2, total_len))
    out.extend(struct.pack("<I4s", len(json_chunk), CHUNK_JSON))
    out.extend(json_chunk)
    if len(bin_chunk) > 0:
        out.extend(struct.pack("<I4s", len(bin_chunk), CHUNK_BIN))
        out.extend(bin_chunk)
    return bytes(out)


def clean_single_glb(src_path: Path, dst_path: Path | None, args: argparse.Namespace) -> dict[str, Any]:
    keep_texture = not bool(args.vertex_color)
    warnings: list[str] = []

    if dst_path is not None and not args.report_only:
        if is_same_path(src_path, dst_path):
            raise ValueError(f"拒绝覆盖源文件！输入与输出路径相同: {src_path.resolve()}")

    gltf, bin_chunk, orig_bytes = read_glb(src_path)
    base_dir = src_path.parent
    orig_ext_used = list(gltf.get("extensionsUsed", []))
    orig_ext_req = list(gltf.get("extensionsRequired", []))

    orig_materials = gltf.get("materials", [])
    orig_textures = gltf.get("textures", [])
    orig_images = gltf.get("images", [])
    orig_samplers = gltf.get("samplers", [])
    if len(orig_materials) > 1:
        warnings.append(f"原模型含 {len(orig_materials)} 个材质，已合并为规范单材质（以材质 0 为主）")

    # 预加载每个材质对应的 albedo 贴图与 sampler（用于保留贴图或烘顶点色）
    mat_image_cache: dict[int, dict[str, Any] | None] = {}
    mat_sampler_wrap: dict[int, tuple[int, int]] = {}
    mat_alpha_modes: dict[int, str] = {}
    mat_bcf: dict[int, list[float]] = {}

    for m_idx, mat in enumerate(orig_materials):
        pbr = mat.get("pbrMetallicRoughness", {})
        am = str(mat.get("alphaMode", "OPAQUE"))
        mat_alpha_modes[m_idx] = am
        bcf = [float(v) for v in pbr.get("baseColorFactor", [1.0, 1.0, 1.0, 1.0])]
        mat_bcf[m_idx] = bcf
        bct = pbr.get("baseColorTexture")
        if isinstance(bct, dict) and "index" in bct:
            t_idx = int(bct["index"])
            if 0 <= t_idx < len(orig_textures):
                tex_def = orig_textures[t_idx]
                s_idx = tex_def.get("sampler")
                if s_idx is not None and 0 <= int(s_idx) < len(orig_samplers):
                    samp = orig_samplers[int(s_idx)]
                    mat_sampler_wrap[m_idx] = (
                        int(samp.get("wrapS", 10497)),
                        int(samp.get("wrapT", 10497)),
                    )
                else:
                    mat_sampler_wrap[m_idx] = (10497, 10497)
                src_i = tex_def.get("source")
                if src_i is not None and 0 <= int(src_i) < len(orig_images):
                    raw_img, mime = read_image_bytes(gltf, bin_chunk, orig_images[int(src_i)], base_dir)
                    if raw_img is not None:
                        with Image.open(io.BytesIO(raw_img)) as im:
                            im.load()
                            mat_image_cache[m_idx] = process_albedo_image(
                                im_raw=im,
                                src_mime=mime,
                                alpha_mode=am,
                                max_tex=args.max_tex,
                                palette_n=args.palette,
                                normalize_target=args.normalize_target,
                                base_color_factor=bcf,
                            )
                    else:
                        warnings.append(f"材质 {m_idx} 引用的贴图无法读取")
                        mat_image_cache[m_idx] = None
                else:
                    mat_image_cache[m_idx] = None
            else:
                mat_image_cache[m_idx] = None
        else:
            mat_image_cache[m_idx] = None

    # 选定主贴图（优先材质 0，其次首个有效材质贴图，其次 images[0]）
    primary_tex: dict[str, Any] | None = None
    primary_alpha_mode = mat_alpha_modes.get(0, "OPAQUE")
    primary_mat_name = str(orig_materials[0].get("name", f"{src_path.stem}_mat")) if orig_materials else f"{src_path.stem}_mat"
    for m_idx in range(len(orig_materials)):
        if mat_image_cache.get(m_idx) is not None:
            primary_tex = mat_image_cache[m_idx]
            primary_alpha_mode = mat_alpha_modes.get(m_idx, "OPAQUE")
            break
    if primary_tex is None and orig_images:
        raw_img, mime = read_image_bytes(gltf, bin_chunk, orig_images[0], base_dir)
        if raw_img is not None:
            with Image.open(io.BytesIO(raw_img)) as im:
                im.load()
                primary_tex = process_albedo_image(
                    im_raw=im,
                    src_mime=mime,
                    alpha_mode=primary_alpha_mode,
                    max_tex=args.max_tex,
                    palette_n=args.palette,
                    normalize_target=args.normalize_target,
                    base_color_factor=mat_bcf.get(0, [1.0, 1.0, 1.0, 1.0]),
                )

    if keep_texture and primary_tex is None:
        warnings.append("源模型无内嵌/外部 albedo 贴图（v0.2 要求补充 ≤512×512 sRGB albedo 贴图）")
    if args.flat and keep_texture:
        warnings.append("--flat 仅在 --vertex-color 模式下生效，本次保留贴图模式已忽略")

    # 收集场景树并保留节点层级命名，但将所有变换烘焙到顶点并清零节点 TRS
    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    scenes = gltf.get("scenes", [])
    if scenes:
        scene_idx = int(gltf.get("scene", 0))
        if scene_idx < 0 or scene_idx >= len(scenes):
            scene_idx = 0
        root_indices = [int(i) for i in scenes[scene_idx].get("nodes", [])]
    elif nodes:
        child_set = {int(c) for nd in nodes for c in nd.get("children", [])}
        root_indices = [i for i in range(len(nodes)) if i not in child_set]
    else:
        root_indices = []

    baked_nodes: list[dict[str, Any]] = []
    baked_meshes: list[dict[str, Any]] = []  # {"name": str, "primitives": list[dict]}
    baked_trs_count = 0
    orig_tris = 0
    orig_verts = 0

    def bake_mesh_instance(mesh_idx: int, world_mat: np.ndarray) -> int:
        nonlocal orig_tris, orig_verts
        src_mesh = meshes[mesh_idx]
        m3 = world_mat[:3, :3]
        t3 = world_mat[:3, 3]
        det = float(np.linalg.det(m3))
        if abs(det) > 1e-12:
            norm_mat = np.linalg.inv(m3).T
        else:
            norm_mat = np.eye(3, dtype=np.float64)
            warnings.append(f"节点网格 {mesh_idx} 变换矩阵奇异（det≈0），法线未做逆转置变换")
        flip_winding = det < 0.0

        prims_out: list[dict[str, Any]] = []
        for pr in src_mesh.get("primitives", []):
            attrs = pr.get("attributes", {})
            if "POSITION" not in attrs:
                continue
            mode = int(pr.get("mode", 4))
            pos = read_accessor(gltf, bin_chunk, int(attrs["POSITION"]), base_dir).astype(np.float64)
            orig_verts += len(pos)
            raw_idx = (
                read_accessor(gltf, bin_chunk, int(pr["indices"]), base_dir)
                if "indices" in pr
                else None
            )
            tris = expand_primitive_indices(raw_idx, len(pos), mode)
            orig_tris += len(tris)
            if flip_winding and len(tris) > 0:
                tris = tris[:, [0, 2, 1]].copy()

            wpos = (pos @ m3.T) + t3

            wnorm: np.ndarray | None = None
            if "NORMAL" in attrs:
                norm = read_accessor(gltf, bin_chunk, int(attrs["NORMAL"]), base_dir).astype(np.float64)
                wnorm = normalize_vectors(norm @ norm_mat.T)

            wtang: np.ndarray | None = None
            if keep_texture and "TANGENT" in attrs:
                tang = read_accessor(gltf, bin_chunk, int(attrs["TANGENT"]), base_dir).astype(np.float64)
                txyz = normalize_vectors(tang[:, :3] @ m3.T, fallback=(1.0, 0.0, 0.0))
                tw = -tang[:, 3:4] if flip_winding else tang[:, 3:4]
                wtang = np.concatenate([txyz, tw], axis=1)

            uv0: np.ndarray | None = None
            if "TEXCOORD_0" in attrs:
                uv0 = read_accessor(gltf, bin_chunk, int(attrs["TEXCOORD_0"]), base_dir).astype(np.float64)

            color0: np.ndarray | None = None
            if keep_texture and "COLOR_0" in attrs:
                c_raw = read_accessor(gltf, bin_chunk, int(attrs["COLOR_0"]), base_dir).astype(np.float64)
                if c_raw.shape[-1] == 3:
                    c_raw = np.concatenate([c_raw, np.ones((len(c_raw), 1), dtype=np.float64)], axis=1)
                color0 = np.clip(c_raw, 0.0, 1.0)

            prims_out.append(
                {
                    "pos": wpos,
                    "norm": wnorm,
                    "tang": wtang,
                    "uv0": uv0,
                    "color0": color0,
                    "tris": tris,
                    "src_material": int(pr.get("material", 0)),
                }
            )

        new_m_idx = len(baked_meshes)
        baked_meshes.append({"name": str(src_mesh.get("name", "")), "primitives": prims_out})
        return new_m_idx

    visited_stack: set[int] = set()

    def clone_node(n_idx: int, parent_mat: np.ndarray) -> int:
        nonlocal baked_trs_count
        visited_stack.add(n_idx)
        nd = nodes[n_idx]
        if any(k in nd for k in ("translation", "rotation", "scale", "matrix")):
            baked_trs_count += 1
        wmat = parent_mat @ node_local_matrix(nd)
        new_nd: dict[str, Any] = {}
        if "name" in nd:
            new_nd["name"] = str(nd["name"])
        new_idx = len(baked_nodes)
        baked_nodes.append(new_nd)
        if "mesh" in nd and 0 <= int(nd["mesh"]) < len(meshes):
            new_nd["mesh"] = bake_mesh_instance(int(nd["mesh"]), wmat)
        children_out: list[int] = []
        for c in nd.get("children", []):
            ci = int(c)
            if ci not in visited_stack and 0 <= ci < len(nodes):
                children_out.append(clone_node(ci, wmat))
        if children_out:
            new_nd["children"] = children_out
        visited_stack.remove(n_idx)
        return new_idx

    new_roots: list[int] = []
    eye4 = np.eye(4, dtype=np.float64)
    if root_indices:
        for r in root_indices:
            new_roots.append(clone_node(r, eye4))
    else:
        for m_idx in range(len(meshes)):
            nm = bake_mesh_instance(m_idx, eye4)
            ni = len(baked_nodes)
            baked_nodes.append({"name": str(meshes[m_idx].get("name", f"mesh_{m_idx}")), "mesh": nm})
            new_roots.append(ni)

    all_prims = [pr for m in baked_meshes for pr in m["primitives"] if len(pr["pos"]) > 0]
    if not all_prims:
        raise ValueError("模型不包含任何有效网格顶点")

    # 记录原始世界包围盒
    orig_min = np.min([pr["pos"].min(axis=0) for pr in all_prims], axis=0)
    orig_max = np.max([pr["pos"].max(axis=0) for pr in all_prims], axis=0)
    orig_span = orig_max - orig_min
    orig_horiz = float(max(orig_span[0], orig_span[2]))
    orig_center = (orig_min + orig_max) * 0.5

    # 1) 绕 +Y 轴应用 --forward-axis 旋转
    yaw_deg = float(args.forward_axis)
    if abs(yaw_deg) > 1e-6:
        ry = rot_y_mat3(yaw_deg)
        for pr in all_prims:
            pr["pos"] = pr["pos"] @ ry.T
            if pr["norm"] is not None:
                pr["norm"] = normalize_vectors(pr["norm"] @ ry.T)
            if pr["tang"] is not None:
                pr["tang"][:, :3] = normalize_vectors(pr["tang"][:, :3] @ ry.T, fallback=(1.0, 0.0, 0.0))

    # 2) 按物种表或 --size 缩放到目标水平最大跨度
    rot_min = np.min([pr["pos"].min(axis=0) for pr in all_prims], axis=0)
    rot_max = np.max([pr["pos"].max(axis=0) for pr in all_prims], axis=0)
    rot_span = rot_max - rot_min
    rot_horiz = float(max(rot_span[0], rot_span[2]))

    if args.size is not None:
        species_key = "manual(--size)"
        target_size = float(args.size)
    else:
        species_key, target_size = match_species(src_path)

    scale_factor = 1.0
    if target_size is not None and rot_horiz > 1e-9:
        scale_factor = target_size / rot_horiz
        for pr in all_prims:
            pr["pos"] = pr["pos"] * scale_factor
    elif target_size is None:
        warnings.append("文件名未匹配物种表且未指定 --size，保持原始尺寸（仅做旋转/归底）")

    # 3) Pivot 归底至脚底中心（y_min = 0, x_center = 0, z_center = 0）
    sc_min = np.min([pr["pos"].min(axis=0) for pr in all_prims], axis=0)
    sc_max = np.max([pr["pos"].max(axis=0) for pr in all_prims], axis=0)
    pivot_offset = np.array(
        [(sc_min[0] + sc_max[0]) * 0.5, sc_min[1], (sc_min[2] + sc_max[2]) * 0.5],
        dtype=np.float64,
    )
    for pr in all_prims:
        pr["pos"] = pr["pos"] - pivot_offset

    # 4) --vertex-color 模式：将贴图烘成 COLOR_0 顶点色
    if not keep_texture:
        for pr in all_prims:
            sm = pr["src_material"]
            tex_info = mat_image_cache.get(sm) or primary_tex
            wrap_s, wrap_t = mat_sampler_wrap.get(sm, (10497, 10497))
            bcf = mat_bcf.get(sm, [1.0, 1.0, 1.0, 1.0])
            tris = pr["tris"]
            uv0 = pr["uv0"]

            if args.flat:
                # 展开为非索引三角面并按面取色、重算平面法线
                flat_idx = tris.reshape(-1)
                new_pos = pr["pos"][flat_idx]
                p0 = new_pos[0::3]
                p1 = new_pos[1::3]
                p2 = new_pos[2::3]
                fn = normalize_vectors(np.cross(p1 - p0, p2 - p0))
                new_norm = np.repeat(fn, 3, axis=0)

                if tex_info is not None and uv0 is not None and len(tris) > 0:
                    img_srgb = tex_info["srgb_array"]
                    tri_uv = uv0[tris]  # (T, 3, 2)
                    # (T, 10, 2) = einsum('tij,ki->tkj', tri_uv, BARYCENTRIC_SAMPLES)
                    sample_uv = np.einsum("tij,ki->tkj", tri_uv, BARYCENTRIC_SAMPLES)
                    sampled = sample_image_bilinear(img_srgb, sample_uv, wrap_s, wrap_t)  # (T, 10, 3)
                    if args.sample == "brightest":
                        lum = 0.2126 * sampled[..., 0] + 0.7152 * sampled[..., 1] + 0.0722 * sampled[..., 2]
                        best = np.argmax(lum, axis=1)
                        face_srgb = sampled[np.arange(len(tris)), best]
                    else:
                        face_srgb = sampled.mean(axis=1)
                    face_lin = srgb_to_linear(face_srgb)
                else:
                    face_lin = np.tile(np.clip(np.array(bcf[:3], dtype=np.float64), 0.0, 1.0), (len(tris), 1))

                vert_lin = np.repeat(face_lin, 3, axis=0)
                alpha_col = np.ones((len(vert_lin), 1), dtype=np.float64)
                pr["pos"] = new_pos
                pr["norm"] = new_norm
                pr["tang"] = None
                pr["uv0"] = None
                pr["color0"] = np.concatenate([vert_lin, alpha_col], axis=1)
                pr["tris"] = None  # 非索引三角面
            else:
                if tex_info is not None and uv0 is not None:
                    img_srgb = tex_info["srgb_array"]
                    if args.sample == "brightest":
                        vert_srgb = sample_image_brightest_3x3(img_srgb, uv0, wrap_s, wrap_t)
                    else:
                        vert_srgb = sample_image_bilinear(img_srgb, uv0, wrap_s, wrap_t)
                    vert_lin = srgb_to_linear(vert_srgb)
                else:
                    vert_lin = np.tile(np.clip(np.array(bcf[:3], dtype=np.float64), 0.0, 1.0), (len(pr["pos"]), 1))
                alpha_col = np.ones((len(vert_lin), 1), dtype=np.float64)
                pr["tang"] = None
                pr["uv0"] = None
                pr["color0"] = np.concatenate([vert_lin, alpha_col], axis=1)

    # 统计清洗后 float32 几何包围盒与顶点数/面数
    final_min = np.array([math.inf, math.inf, math.inf], dtype=np.float64)
    final_max = np.array([-math.inf, -math.inf, -math.inf], dtype=np.float64)
    final_verts = 0
    final_tris = 0
    for pr in all_prims:
        p32 = pr["pos"].astype(np.float32)
        final_min = np.minimum(final_min, p32.min(axis=0))
        final_max = np.maximum(final_max, p32.max(axis=0))
        final_verts += len(p32)
        if pr["tris"] is None:
            final_tris += len(p32) // 3
        else:
            final_tris += len(pr["tris"])

    final_span = final_max - final_min
    final_horiz = float(max(final_span[0], final_span[2]))
    final_center = (final_min + final_max) * 0.5

    # 构建新 GLB v2
    out_bytes_len: int | None = None
    sidecar_path: Path | None = None
    if not args.report_only and dst_path is not None:
        bb = BinBuilder()
        out_meshes: list[dict[str, Any]] = []
        for bm in baked_meshes:
            out_prims: list[dict[str, Any]] = []
            for pr in bm["primitives"]:
                attrs: dict[str, int] = {}
                pos32 = pr["pos"].astype(np.float32)
                attrs["POSITION"] = bb.add_accessor(pos32, 5126, "VEC3", target=34962)
                if pr["norm"] is not None:
                    norm32 = normalize_vectors(pr["norm"]).astype(np.float32)
                    attrs["NORMAL"] = bb.add_accessor(norm32, 5126, "VEC3", target=34962)
                if keep_texture and pr["tang"] is not None:
                    tang32 = pr["tang"].astype(np.float32)
                    attrs["TANGENT"] = bb.add_accessor(tang32, 5126, "VEC4", target=34962)
                if keep_texture and pr["uv0"] is not None:
                    uv32 = pr["uv0"].astype(np.float32)
                    attrs["TEXCOORD_0"] = bb.add_accessor(uv32, 5126, "VEC2", target=34962)
                if pr["color0"] is not None:
                    c_u8 = np.rint(np.clip(pr["color0"], 0.0, 1.0) * 255.0).astype(np.uint8)
                    attrs["COLOR_0"] = bb.add_accessor(c_u8, 5121, "VEC4", target=34962, normalized=True)

                prim_obj: dict[str, Any] = {
                    "attributes": attrs,
                    "material": 0,
                    "mode": 4,
                }
                if pr["tris"] is not None:
                    flat_i = pr["tris"].reshape(-1)
                    max_v = len(pos32)
                    # glTF 2.0 避免将 255 / 65535 用作图元重启保留值
                    if max_v < 255:
                        i_comp = 5121
                    elif max_v < 65535:
                        i_comp = 5123
                    else:
                        i_comp = 5125
                    prim_obj["indices"] = bb.add_accessor(flat_i, i_comp, "SCALAR", target=34963)
                out_prims.append(prim_obj)

            mesh_obj: dict[str, Any] = {"primitives": out_prims}
            if bm["name"]:
                mesh_obj["name"] = bm["name"]
            out_meshes.append(mesh_obj)

        out_mat: dict[str, Any] = {
            "name": primary_mat_name,
            "doubleSided": False,
            "pbrMetallicRoughness": {
                "baseColorFactor": [1.0, 1.0, 1.0, 1.0],
                "metallicFactor": TARGET_METALLIC,
                "roughnessFactor": TARGET_ROUGHNESS,
            },
        }
        if keep_texture and primary_alpha_mode != "OPAQUE":
            out_mat["alphaMode"] = primary_alpha_mode
            if primary_alpha_mode == "MASK" and orig_materials:
                if "alphaCutoff" in orig_materials[0]:
                    out_mat["alphaCutoff"] = float(orig_materials[0]["alphaCutoff"])

        out_gltf: dict[str, Any] = {
            "asset": {
                "version": "2.0",
                "generator": "how-to-ship glb_clean.py (v0.2)",
            },
            "scene": 0,
            "scenes": [{"nodes": new_roots}],
            "nodes": baked_nodes,
            "meshes": out_meshes,
            "materials": [out_mat],
        }

        if keep_texture and primary_tex is not None:
            img_bv = bb.add_bytes(primary_tex["embed_bytes"])
            out_mat["pbrMetallicRoughness"]["baseColorTexture"] = {"index": 0}
            out_gltf["samplers"] = [
                {
                    "magFilter": 9729,
                    "minFilter": 9987,
                    "wrapS": 10497,
                    "wrapT": 10497,
                }
            ]
            out_gltf["images"] = [
                {
                    "bufferView": img_bv,
                    "mimeType": primary_tex["embed_mime"],
                    "name": f"{src_path.stem}_albedo",
                }
            ]
            out_gltf["textures"] = [{"sampler": 0, "source": 0}]

        bin_final = bb.finalize_bytes()
        out_gltf["buffers"] = [{"byteLength": len(bin_final)}]
        out_gltf["bufferViews"] = bb.buffer_views
        out_gltf["accessors"] = bb.accessors

        glb_bytes = build_glb_bytes(out_gltf, bin_final)
        dst_path.parent.mkdir(parents=True, exist_ok=True)
        dst_path.write_bytes(glb_bytes)
        out_bytes_len = len(glb_bytes)

        # 保留贴图模式下同步导出同名 <stem>_albedo.png 副本（对照规范 §5）
        if keep_texture and primary_tex is not None:
            cand_sidecar = dst_path.parent / f"{dst_path.stem}_albedo.png"
            if is_same_path(cand_sidecar, src_path):
                raise ValueError(f"侧车贴图路径与源文件冲突: {cand_sidecar}")
            cand_sidecar.write_bytes(primary_tex["sidecar_png_bytes"])
            sidecar_path = cand_sidecar

    mode_label = "保留贴图（v0.2 标准）" if keep_texture else "无贴图（调试）— 贴图已烘成 COLOR_0 顶点色"
    return {
        "src": str(src_path),
        "dst": str(dst_path) if (dst_path is not None and not args.report_only) else None,
        "sidecar_albedo": str(sidecar_path) if sidecar_path is not None else None,
        "report_only": bool(args.report_only),
        "mode_label": mode_label,
        "keep_texture": keep_texture,
        "flat": bool(args.flat and not keep_texture),
        "sample": args.sample if not keep_texture else None,
        "species": species_key,
        "target_size_m": target_size,
        "forward_axis_deg": yaw_deg,
        "scale_factor": scale_factor,
        "baked_trs_nodes": baked_trs_count,
        "removed_extensions": sorted(set(orig_ext_used) | set(orig_ext_req)),
        "orig_bytes": orig_bytes,
        "out_bytes": out_bytes_len,
        "orig_tris": orig_tris,
        "final_tris": final_tris,
        "orig_verts": orig_verts,
        "final_verts": final_verts,
        "orig_span": orig_span.tolist(),
        "orig_horiz": orig_horiz,
        "orig_y_min": float(orig_min[1]),
        "orig_xz_center": [float(orig_center[0]), float(orig_center[2])],
        "final_span": final_span.tolist(),
        "final_horiz": final_horiz,
        "final_y_min": float(final_min[1]),
        "final_xz_center": [float(final_center[0]), float(final_center[2])],
        "texture": (
            {
                "orig_size": primary_tex["orig_size"],
                "final_size": primary_tex["final_size"],
                "embed_mime": primary_tex["embed_mime"],
                "embed_kb": round(len(primary_tex["embed_bytes"]) / 1024.0, 2),
                "sidecar_kb": round(len(primary_tex["sidecar_png_bytes"]) / 1024.0, 2),
                "stripped_alpha": primary_tex["stripped_alpha"],
                "resized": primary_tex["resized"],
                "palette": primary_tex["palette"],
                "norm_info": primary_tex["norm_info"],
            }
            if primary_tex is not None
            else None
        ),
        "warnings": warnings,
    }


def print_clean_report(rep: dict[str, Any]) -> None:
    tag = "REPORT-ONLY" if rep["report_only"] else "CLEANED"
    print("=" * 78)
    print(f"[{tag}] {rep['src']}")
    print(f"  模式      : {rep['mode_label']}")
    if not rep["keep_texture"]:
        flat_txt = "flat 非索引按面取色" if rep["flat"] else "smooth 逐顶点采样"
        print(f"  顶点色    : {flat_txt} | sample={rep['sample']} | [标注: 无贴图（调试）]")
    if rep["dst"]:
        print(f"  输出 GLB  : {rep['dst']}")
    if rep["sidecar_albedo"]:
        print(f"  输出贴图  : {rep['sidecar_albedo']}")
    orig_kb = rep["orig_bytes"] / 1024.0
    if rep["out_bytes"] is not None:
        out_kb = rep["out_bytes"] / 1024.0
        delta = (out_kb - orig_kb) / orig_kb * 100.0 if orig_kb > 0 else 0.0
        print(f"  文件体积  : {orig_kb:.1f} KB -> {out_kb:.1f} KB ({delta:+.1f}%)")
    else:
        print(f"  文件体积  : {orig_kb:.1f} KB（仅统计，未写出）")
    print(
        f"  网格统计  : {rep['orig_tris']:,} -> {rep['final_tris']:,} 面 | "
        f"顶点 {rep['orig_verts']:,} -> {rep['final_verts']:,} | "
        f"已烘焙 TRS 节点 {rep['baked_trs_nodes']} 个"
    )
    os_x, os_y, os_z = rep["orig_span"]
    fs_x, fs_y, fs_z = rep["final_span"]
    tgt_txt = f"{rep['target_size_m']:.2f} m [{rep['species']}]" if rep["target_size_m"] else "未匹配（保持原尺寸）"
    print(
        f"  水平尺寸  : {rep['orig_horiz']:.4f} m -> {rep['final_horiz']:.4f} m "
        f"(目标 {tgt_txt}, 缩放 ×{rep['scale_factor']:.4f}, 朝向 yaw={rep['forward_axis_deg']:+.1f}°)"
    )
    print(
        f"  包围盒    : ({os_x:.4f}, {os_y:.4f}, {os_z:.4f}) -> ({fs_x:.4f}, {fs_y:.4f}, {fs_z:.4f}) m"
    )
    print(
        f"  轴心归底  : y_min {rep['orig_y_min']:+.4f} -> {rep['final_y_min']:+.4f} m | "
        f"XZ中心 ({rep['orig_xz_center'][0]:+.4f}, {rep['orig_xz_center'][1]:+.4f}) -> "
        f"({rep['final_xz_center'][0]:+.4f}, {rep['final_xz_center'][1]:+.4f}) m"
    )
    print("  PBR 规范  : doubleSided=false, metallic=0.0, roughness=0.85")
    if rep["removed_extensions"]:
        print(f"  移除扩展  : {', '.join(rep['removed_extensions'])}")
    else:
        print("  移除扩展  : 无")
    tex = rep["texture"]
    if tex is not None:
        ow, oh = tex["orig_size"]
        fw, fh = tex["final_size"]
        extras = []
        if tex["resized"]:
            extras.append("已等比缩小")
        if tex["stripped_alpha"]:
            extras.append("已移除冗余Alpha")
        if tex["palette"] > 0:
            extras.append(f"量化={tex['palette']}色")
        if tex["norm_info"] is not None:
            ni = tex["norm_info"]
            extras.append(f"亮度归一 {ni['before_lum']:.3f}->{ni['target']:.2f} (×{ni['gain']:.2f})")
        extra_str = f" [{', '.join(extras)}]" if extras else ""
        if rep["keep_texture"]:
            print(
                f"  贴图处理  : {ow}×{oh} -> {fw}×{fh} ({tex['embed_mime']}, 内嵌 {tex['embed_kb']:.1f} KB, "
                f"PNG副本 {tex['sidecar_kb']:.1f} KB){extra_str}"
            )
        else:
            print(f"  源贴图采样: {ow}×{oh} -> {fw}×{fh}（已烘焙后移除贴图）{extra_str}")
    if rep["warnings"]:
        for w in rep["warnings"]:
            print(f"  [WARN] {w}")


def collect_glb_pairs(input_path: Path, out_dir: Path | None) -> list[tuple[Path, Path | None]]:
    if input_path.is_file():
        if input_path.suffix.lower() != ".glb":
            raise ValueError(f"输入文件不是 .glb 格式: {input_path}")
        dst = (out_dir / input_path.name) if out_dir is not None else None
        return [(input_path, dst)]
    if input_path.is_dir():
        files = sorted(p for p in input_path.rglob("*") if p.is_file() and p.suffix.lower() == ".glb")
        pairs: list[tuple[Path, Path | None]] = []
        for f in files:
            rel = f.relative_to(input_path)
            dst = (out_dir / rel) if out_dir is not None else None
            pairs.append((f, dst))
        return pairs
    raise FileNotFoundError(f"找不到输入路径: {input_path}")


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(
        description="GLB v2 自动化清洗脚本（对照 docs/小型动物模型规范.md v0.2 §6）"
    )
    p.add_argument("input", type=Path, help="单个 .glb 文件或目录（目录将递归处理）")
    p.add_argument("--out", type=Path, default=None, help="输出目录（绝不覆盖源文件；非 --report-only 时必填）")

    tex_group = p.add_mutually_exclusive_group()
    tex_group.add_argument(
        "--keep-texture",
        action="store_true",
        help="保留贴图与 UV（v0.2 默认开启）",
    )
    tex_group.add_argument(
        "--vertex-color",
        action="store_true",
        help="显式关闭 --keep-texture，将贴图烘成 COLOR_0 顶点色（调试用，输出标注「无贴图（调试）」）",
    )

    p.add_argument(
        "--flat",
        action="store_true",
        help="烘顶点色时展开为非索引三角面并按面取色（顶点数约为原来的 3 倍）",
    )
    p.add_argument(
        "--palette",
        type=int,
        default=0,
        help="颜色量化到 N 色（推荐 24–32；默认 0 关闭）",
    )
    p.add_argument(
        "--sample",
        choices=("mean", "brightest"),
        default="mean",
        help="烘顶点色时采样方式（默认 mean，可选 brightest）",
    )
    p.add_argument(
        "--normalize-target",
        type=float,
        default=None,
        help="亮度归一目标（0–1 之间，如 0.7）",
    )
    p.add_argument(
        "--size",
        type=float,
        default=None,
        help="手动指定目标水平尺寸（米），覆盖物种表",
    )
    p.add_argument(
        "--forward-axis",
        type=float,
        default=0.0,
        help="绕 +Y 轴旋转角度（度，如 90 / 180 / -90），纠正 -Z 朝向",
    )
    p.add_argument(
        "--report-only",
        action="store_true",
        help="只统计清洗计划与指标，不写出任何文件",
    )
    p.add_argument(
        "--max-tex",
        type=int,
        default=DEFAULT_MAX_TEX,
        help=f"贴图单边最大分辨率，超出时自动等比缩小（默认 {DEFAULT_MAX_TEX}）",
    )
    return p


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if not args.report_only and args.out is None:
        sys.stderr.write("[ERROR] 非 --report-only 模式必须指定 --out <输出目录>（禁止覆盖源文件）\n")
        return 2
    if args.size is not None and args.size <= 0:
        sys.stderr.write("[ERROR] --size 必须大于 0\n")
        return 2
    if args.palette < 0 or args.palette > 256:
        sys.stderr.write("[ERROR] --palette 必须在 0–256 之间\n")
        return 2
    if args.max_tex <= 0:
        sys.stderr.write("[ERROR] --max-tex 必须大于 0\n")
        return 2
    if args.normalize_target is not None and not (0.0 < args.normalize_target <= 1.0):
        sys.stderr.write("[ERROR] --normalize-target 必须在 (0, 1] 之间\n")
        return 2

    try:
        pairs = collect_glb_pairs(args.input, args.out)
    except Exception as exc:
        sys.stderr.write(f"[ERROR] {exc}\n")
        return 2

    if not pairs:
        print(f"[WARN] 在路径 {args.input} 下未找到任何 .glb 文件。")
        return 0

    # 预先拦截任何可能覆盖源文件的路径冲突
    if not args.report_only:
        for src, dst in pairs:
            if dst is not None and is_same_path(src, dst):
                sys.stderr.write(
                    f"[ERROR] 拒绝覆盖源文件：{src.resolve()} == {dst.resolve()}\n"
                    "请将 --out 指向独立目录。\n"
                )
                return 2

    errors = 0
    for src, dst in pairs:
        try:
            rep = clean_single_glb(src, dst, args)
            print_clean_report(rep)
        except Exception as exc:
            errors += 1
            sys.stderr.write(f"[ERROR] 处理失败 {src}: {exc}\n")

    print("=" * 78)
    print(f"完成：{len(pairs) - errors}/{len(pairs)} 个 GLB 成功，失败 {errors} 个。")
    return 1 if errors > 0 else 0


if __name__ == "__main__":
    sys.exit(main())
