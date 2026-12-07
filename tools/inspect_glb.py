#!/usr/bin/env python3
"""GLB v2 模型自动化质检脚本（对照 docs/小型动物模型规范.md v0.2）。

无需 trimesh / pygltflib，仅依赖 Python 标准库 + numpy + Pillow。
支持单个 .glb 文件或目录递归检查，输出 PASS / WARN / FAIL 报表或 JSON。
退出码：存在任意 FAIL 返回 1；全部 PASS / WARN 返回 0；参数或依赖错误返回 2。

示例：
    python tools/inspect_glb.py assets/beach_crab/beach_crab.glb
    python tools/inspect_glb.py assets/models --json
    python tools/inspect_glb.py foo.glb --size 0.45
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import math
import re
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

# 默认预算阈值（v0.2）
DEFAULT_MAX_TRIS = 3000
DEFAULT_MAX_KB = 500.0
DEFAULT_MAX_TEX = 512
DEFAULT_SIZE_TOL = 0.10
TARGET_ROUGHNESS = 0.85
ROUGHNESS_MIN = 0.78
ROUGHNESS_MAX = 0.92
PIVOT_PASS_TOL = 0.005
PIVOT_WARN_TOL = 0.02
UV_EPS = 1e-3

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

STATUS_ORDER = {"PASS": 0, "WARN": 1, "FAIL": 2}
SNAKE_CASE_RE = re.compile(r"^[a-z0-9]+(?:_[a-z0-9]+)*$")


def worst_status(*statuses: str) -> str:
    best = "PASS"
    for s in statuses:
        if STATUS_ORDER.get(s, 0) > STATUS_ORDER[best]:
            best = s
    return best


def match_species(path: Path) -> tuple[str | None, float | None]:
    stem_lower = path.stem.lower()
    # 按关键字长度降序匹配，避免短词抢占
    for key in sorted(SPECIES_SIZES.keys(), key=len, reverse=True):
        if key in stem_lower:
            return key, SPECIES_SIZES[key]
    return None, None


def read_glb(path: Path) -> tuple[dict[str, Any], bytes, int]:
    raw = path.read_bytes()
    file_size = len(raw)
    if file_size < 12:
        raise ValueError(f"文件过小（{file_size} B），不是有效的 GLB v2 文件")
    magic, version, declared_len = struct.unpack_from("<4sII", raw, 0)
    if magic != GLB_MAGIC:
        raise ValueError(f"无效 GLB magic: {magic!r}（期望 b'glTF'）")
    if version != 2:
        raise ValueError(f"不支持的 GLB 版本: {version}（仅支持 glTF 2.0）")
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
    return gltf_json, bin_chunk, file_size


def resolve_buffer_bytes(
    gltf: dict[str, Any], bin_chunk: bytes, buffer_index: int, base_dir: Path
) -> bytes:
    buffers = gltf.get("buffers", [])
    if buffer_index < 0 or buffer_index >= len(buffers):
        raise ValueError(f"buffer 索引越界: {buffer_index}")
    buf = buffers[buffer_index]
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
    accessors = gltf.get("accessors", [])
    if accessor_index < 0 or accessor_index >= len(accessors):
        raise ValueError(f"accessor 索引越界: {accessor_index}")
    acc = accessors[accessor_index]
    comp_type = int(acc["componentType"])
    acc_type = str(acc["type"])
    count = int(acc["count"])
    if comp_type not in COMPONENT_DTYPE:
        raise ValueError(f"不支持的 componentType: {comp_type}")
    if acc_type not in TYPE_COMPONENTS:
        raise ValueError(f"不支持的 accessor type: {acc_type}")

    dtype, comp_size = COMPONENT_DTYPE[comp_type]
    num_comps = TYPE_COMPONENTS[acc_type]
    elem_size = comp_size * num_comps

    bv_index = acc.get("bufferView")
    if bv_index is None:
        arr = np.zeros((count, num_comps), dtype=dtype)
    else:
        bv = gltf["bufferViews"][bv_index]
        buf_bytes = resolve_buffer_bytes(gltf, bin_chunk, int(bv["buffer"]), base_dir)
        bv_offset = int(bv.get("byteOffset", 0))
        acc_offset = int(acc.get("byteOffset", 0))
        start = bv_offset + acc_offset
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

    # 处理 sparse accessor 增量覆盖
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


def quat_to_mat4(q: list[float] | tuple[float, float, float, float]) -> np.ndarray:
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


def quat_angle_deg(q: list[float]) -> float:
    x, y, z, w = float(q[0]), float(q[1]), float(q[2]), float(q[3])
    n = math.sqrt(x * x + y * y + z * z + w * w)
    if n <= 1e-12:
        return 0.0
    cw = min(1.0, abs(w / n))
    return math.degrees(2.0 * math.acos(cw))


def node_local_matrix(node: dict[str, Any]) -> np.ndarray:
    if "matrix" in node:
        # glTF 矩阵按列主序存储
        return np.array(node["matrix"], dtype=np.float64).reshape((4, 4), order="F")
    t = node.get("translation", [0.0, 0.0, 0.0])
    r = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    s = node.get("scale", [1.0, 1.0, 1.0])
    tm = np.eye(4, dtype=np.float64)
    tm[0, 3], tm[1, 3], tm[2, 3] = float(t[0]), float(t[1]), float(t[2])
    rm = quat_to_mat4(r)
    sm = np.diag([float(s[0]), float(s[1]), float(s[2]), 1.0])
    return tm @ rm @ sm


def iter_scene_nodes(gltf: dict[str, Any]) -> list[tuple[int, dict[str, Any], np.ndarray]]:
    nodes = gltf.get("nodes", [])
    if not nodes:
        return []
    scenes = gltf.get("scenes", [])
    if scenes:
        scene_idx = int(gltf.get("scene", 0))
        if scene_idx < 0 or scene_idx >= len(scenes):
            scene_idx = 0
        roots = [int(i) for i in scenes[scene_idx].get("nodes", [])]
    else:
        child_set: set[int] = set()
        for nd in nodes:
            for c in nd.get("children", []):
                child_set.add(int(c))
        roots = [i for i in range(len(nodes)) if i not in child_set]

    result: list[tuple[int, dict[str, Any], np.ndarray]] = []
    visited_stack: set[int] = set()

    def dfs(idx: int, parent_mat: np.ndarray) -> None:
        if idx in visited_stack or idx < 0 or idx >= len(nodes):
            return
        visited_stack.add(idx)
        nd = nodes[idx]
        world = parent_mat @ node_local_matrix(nd)
        result.append((idx, nd, world))
        for c in nd.get("children", []):
            dfs(int(c), world)
        visited_stack.remove(idx)

    identity = np.eye(4, dtype=np.float64)
    for r in roots:
        dfs(r, identity)
    return result


def primitive_triangle_count(gltf: dict[str, Any], prim: dict[str, Any]) -> int:
    mode = int(prim.get("mode", 4))
    if "indices" in prim:
        cnt = int(gltf["accessors"][int(prim["indices"])]["count"])
    elif "POSITION" in prim.get("attributes", {}):
        cnt = int(gltf["accessors"][int(prim["attributes"]["POSITION"])]["count"])
    else:
        return 0
    if mode == 4:  # TRIANGLES
        return cnt // 3
    if mode in (5, 6):  # TRIANGLE_STRIP / TRIANGLE_FAN
        return max(0, cnt - 2)
    return 0


def read_image_bytes(
    gltf: dict[str, Any], bin_chunk: bytes, img_def: dict[str, Any], base_dir: Path
) -> tuple[bytes | None, str]:
    if "bufferView" in img_def:
        bv = gltf["bufferViews"][int(img_def["bufferView"])]
        buf = resolve_buffer_bytes(gltf, bin_chunk, int(bv["buffer"]), base_dir)
        off = int(bv.get("byteOffset", 0))
        ln = int(bv["byteLength"])
        return buf[off : off + ln], "embedded"
    uri = img_def.get("uri")
    if isinstance(uri, str):
        if uri.startswith("data:"):
            _, b64_part = uri.split(",", 1)
            return base64.b64decode(b64_part), "data-uri"
        ext_path = (base_dir / uri).resolve()
        if ext_path.is_file():
            return ext_path.read_bytes(), f"external:{uri}"
        return None, f"missing:{uri}"
    return None, "unknown"


def check_image_colorspace(im: Image.Image, is_base_color: bool) -> tuple[str, bool]:
    """返回 (颜色空间说明, 是否存在疑似非 sRGB 告警)。"""
    notes: list[str] = []
    warn = False
    if im.mode in ("CMYK", "YCbCr", "LAB", "HSV", "F", "I"):
        notes.append(f"非 RGB 模式({im.mode})")
        warn = True
    elif im.mode in ("L", "LA"):
        notes.append(f"灰度模式({im.mode})")
        warn = True

    info = im.info or {}
    if "srgb" in info:
        notes.append(f"PNG sRGB chunk({info['srgb']})")
    if "gamma" in info:
        gamma = float(info["gamma"])
        # PNG gAMA 存 1/2.2 ≈ 0.45455 表示 sRGB；约 1.0 表示线性
        if abs(gamma - 1.0) < 0.08:
            notes.append(f"PNG gAMA={gamma:.3f}(疑似线性)")
            warn = True
        else:
            notes.append(f"PNG gAMA={gamma:.4f}")
    if "icc_profile" in info:
        icc_bytes: bytes = info["icc_profile"]
        if b"sRGB" in icc_bytes or b"IEC61966" in icc_bytes:
            notes.append("ICC=sRGB")
        else:
            notes.append("含非标准 ICC Profile")
            warn = True

    if is_base_color:
        base_label = "sRGB (glTF baseColorTexture)"
    else:
        base_label = "非 baseColor 贴图"
    if notes:
        return f"{base_label} [{', '.join(notes)}]", warn
    return base_label, warn


def inspect_glb_file(
    path: Path,
    override_size: float | None = None,
    max_tris: int = DEFAULT_MAX_TRIS,
    max_kb: float = DEFAULT_MAX_KB,
    max_tex: int = DEFAULT_MAX_TEX,
    size_tol: float = DEFAULT_SIZE_TOL,
) -> dict[str, Any]:
    checks: list[dict[str, Any]] = []

    def add_check(key: str, label: str, status: str, summary: str, details: Any = None) -> None:
        item: dict[str, Any] = {
            "key": key,
            "label": label,
            "status": status,
            "summary": summary,
        }
        if details is not None:
            item["details"] = details
        checks.append(item)

    try:
        gltf, bin_chunk, file_bytes = read_glb(path)
    except Exception as exc:
        add_check("glb_parse", "GLB 解析", "FAIL", str(exc))
        return {
            "file": str(path),
            "filename": path.name,
            "status": "FAIL",
            "checks": checks,
        }

    base_dir = path.parent
    size_kb = file_bytes / 1024.0

    # 检查必需扩展中是否包含无法直接解码的扩展（如 Draco）
    ext_used = list(gltf.get("extensionsUsed", []))
    ext_req = list(gltf.get("extensionsRequired", []))
    draco_required = "KHR_draco_mesh_compression" in ext_req

    # 命名规范提示（§5）
    if not SNAKE_CASE_RE.match(path.stem):
        add_check(
            "naming",
            "文件命名",
            "WARN",
            f"'{path.name}' 不符合英文小写 snake_case 规范（§5 禁止空格/大写/中文）",
        )

    # 1. 文件体积
    size_status = "PASS" if size_kb <= max_kb else "FAIL"
    add_check(
        "file_size",
        "文件体积",
        size_status,
        f"{size_kb:.1f} KB / 上限 {max_kb:.0f} KB（{file_bytes:,} bytes）",
        {"bytes": file_bytes, "kb": round(size_kb, 2), "limit_kb": max_kb},
    )

    # 收集场景节点与世界矩阵
    scene_nodes = iter_scene_nodes(gltf)
    meshes = gltf.get("meshes", [])
    used_mesh_indices: list[tuple[int, str, np.ndarray]] = []
    if scene_nodes:
        for n_idx, nd, wmat in scene_nodes:
            if "mesh" in nd:
                used_mesh_indices.append((int(nd["mesh"]), str(nd.get("name", f"node_{n_idx}")), wmat))
    else:
        eye = np.eye(4, dtype=np.float64)
        for m_idx, m in enumerate(meshes):
            used_mesh_indices.append((m_idx, str(m.get("name", f"mesh_{m_idx}")), eye))

    # 2. 三角面数
    total_tris = 0
    total_verts = 0
    prim_count = 0
    unique_tris = 0
    for m in meshes:
        for pr in m.get("primitives", []):
            unique_tris += primitive_triangle_count(gltf, pr)
    for m_idx, _nname, _wmat in used_mesh_indices:
        if 0 <= m_idx < len(meshes):
            for pr in meshes[m_idx].get("primitives", []):
                prim_count += 1
                total_tris += primitive_triangle_count(gltf, pr)
                pos_idx = pr.get("attributes", {}).get("POSITION")
                if pos_idx is not None:
                    total_verts += int(gltf["accessors"][int(pos_idx)]["count"])

    tri_status = "PASS" if total_tris <= max_tris else "FAIL"
    tri_note = f"{total_tris:,} 面 / 上限 {max_tris:,} 面（顶点 {total_verts:,}，网格实例 {len(used_mesh_indices)}，图元 {prim_count}）"
    if unique_tris != total_tris:
        tri_note += f" [唯一网格 {unique_tris:,} 面]"
    if total_tris > max_tris:
        tri_note += " — 建议减面或配 LOD1"
    add_check(
        "triangles",
        "三角面数",
        tri_status,
        tri_note,
        {
            "triangles": total_tris,
            "unique_triangles": unique_tris,
            "vertices": total_verts,
            "mesh_instances": len(used_mesh_indices),
            "primitives": prim_count,
            "limit": max_tris,
        },
    )

    # 3. 材质数
    materials = gltf.get("materials", [])
    mat_count = len(materials)
    unassigned_prims = 0
    for m_idx, _nname, _wmat in used_mesh_indices:
        if 0 <= m_idx < len(meshes):
            for pr in meshes[m_idx].get("primitives", []):
                if "material" not in pr:
                    unassigned_prims += 1
    if mat_count == 1 and unassigned_prims == 0:
        mat_status = "PASS"
        mat_summary = f"1 个材质（{materials[0].get('name', 'unnamed')}）"
    elif mat_count == 0:
        mat_status = "FAIL"
        mat_summary = "0 个材质（v0.2 要求单材质 + albedo 贴图）"
    else:
        mat_status = "FAIL"
        names = [str(m.get("name", f"mat_{i}")) for i, m in enumerate(materials)]
        mat_summary = f"{mat_count} 个材质（要求 = 1）：{', '.join(names)}"
        if unassigned_prims > 0:
            mat_summary += f"；另有 {unassigned_prims} 个图元未绑定材质"
    add_check(
        "material_count",
        "材质数量",
        mat_status,
        mat_summary,
        {"count": mat_count, "unassigned_primitives": unassigned_prims},
    )

    # 4. PBR 参数
    base_color_tex_indices: set[int] = set()
    pbr_issues: list[str] = []
    pbr_warns: list[str] = []
    mat_details: list[dict[str, Any]] = []
    alpha_modes_by_tex: dict[int, set[str]] = {}
    if mat_count == 0:
        add_check("pbr", "PBR 参数", "FAIL", "无材质，无法检查 PBR 参数")
    else:
        for i, mat in enumerate(materials):
            mname = str(mat.get("name", f"mat_{i}"))
            pbr = mat.get("pbrMetallicRoughness", {})
            # glTF 2.0 默认 metallicFactor=1.0, roughnessFactor=1.0, doubleSided=false
            metallic = float(pbr.get("metallicFactor", 1.0))
            roughness = float(pbr.get("roughnessFactor", 1.0))
            double_sided = bool(mat.get("doubleSided", False))
            alpha_mode = str(mat.get("alphaMode", "OPAQUE"))
            bct = pbr.get("baseColorTexture")
            has_bct = isinstance(bct, dict) and "index" in bct
            has_mr_tex = "metallicRoughnessTexture" in pbr
            mat_exts = list(mat.get("extensions", {}).keys())

            if has_bct:
                t_idx = int(bct["index"])
                base_color_tex_indices.add(t_idx)
                alpha_modes_by_tex.setdefault(t_idx, set()).add(alpha_mode)
            else:
                pbr_issues.append(f"{mname}: 缺少 baseColorTexture（v0.2 必带 albedo 贴图）")

            if abs(metallic) > 1e-4:
                pbr_issues.append(f"{mname}: metallic={metallic:.3f}（要求 0.0）")
            if has_mr_tex:
                pbr_warns.append(f"{mname}: 含有 metallicRoughnessTexture（§3 建议不使用）")
            if not (ROUGHNESS_MIN - 5e-4 <= roughness <= ROUGHNESS_MAX + 5e-4):
                pbr_warns.append(
                    f"{mname}: roughness={roughness:.3f}（偏离 {TARGET_ROUGHNESS:.2f}，建议 {ROUGHNESS_MIN:.2f}–{ROUGHNESS_MAX:.2f}）"
                )
            if double_sided:
                pbr_issues.append(f"{mname}: doubleSided=true（要求 false）")
            if alpha_mode != "OPAQUE":
                pbr_warns.append(f"{mname}: alphaMode={alpha_mode}（请确认透明需求）")

            mat_details.append(
                {
                    "index": i,
                    "name": mname,
                    "metallicFactor": round(metallic, 4),
                    "roughnessFactor": round(roughness, 4),
                    "doubleSided": double_sided,
                    "alphaMode": alpha_mode,
                    "has_baseColorTexture": has_bct,
                    "has_metallicRoughnessTexture": has_mr_tex,
                    "extensions": mat_exts,
                }
            )

        if pbr_issues:
            pbr_status = "FAIL"
            pbr_summary = "; ".join(pbr_issues + pbr_warns)
        elif pbr_warns:
            pbr_status = "WARN"
            pbr_summary = "; ".join(pbr_warns)
        else:
            pbr_status = "PASS"
            d0 = mat_details[0]
            pbr_summary = (
                f"metallic={d0['metallicFactor']:.2f}, roughness={d0['roughnessFactor']:.2f}, "
                f"doubleSided={str(d0['doubleSided']).lower()}, alphaMode={d0['alphaMode']}, 含 baseColorTexture"
            )
        add_check("pbr", "PBR 参数", pbr_status, pbr_summary, mat_details)

    # 5. 贴图数量 / 分辨率 / sRGB / Alpha
    textures = gltf.get("textures", [])
    images = gltf.get("images", [])
    base_color_img_indices: set[int] = set()
    img_alpha_modes: dict[int, set[str]] = {}
    for t_idx in base_color_tex_indices:
        if 0 <= t_idx < len(textures) and "source" in textures[t_idx]:
            src_idx = int(textures[t_idx]["source"])
            base_color_img_indices.add(src_idx)
            img_alpha_modes.setdefault(src_idx, set()).update(alpha_modes_by_tex.get(t_idx, {"OPAQUE"}))

    tex_details: list[dict[str, Any]] = []
    tex_fails: list[str] = []
    tex_warns: list[str] = []
    if len(images) == 0:
        tex_fails.append("0 张贴图（v0.2 要求 1 张 ≤512×512 sRGB albedo 贴图）")
    else:
        if len(images) > 1:
            tex_warns.append(f"共 {len(images)} 张贴图（v0.2 规范推荐单张 albedo 贴图）")
        if not base_color_img_indices:
            tex_fails.append("存在 image 资源但未绑定到材质 baseColorTexture")

        for i, img_def in enumerate(images):
            iname = str(img_def.get("name", f"image_{i}"))
            mime = str(img_def.get("mimeType", ""))
            is_bc = i in base_color_img_indices
            modes_used = img_alpha_modes.get(i, {"OPAQUE"})
            raw_img, source_kind = read_image_bytes(gltf, bin_chunk, img_def, base_dir)
            if raw_img is None:
                tex_fails.append(f"{iname}: 无法读取贴图（{source_kind}）")
                tex_details.append({"index": i, "name": iname, "source": source_kind, "error": "missing"})
                continue
            try:
                with Image.open(io.BytesIO(raw_img)) as im:
                    w, h = im.size
                    fmt = str(im.format or mime or "unknown")
                    mode = str(im.mode)
                    has_alpha = ("A" in mode) or (mode == "P" and "transparency" in im.info)
                    alpha_actually_used = False
                    if has_alpha:
                        alpha_band = im.convert("RGBA").getchannel("A")
                        amin, _amax = alpha_band.getextrema()
                        alpha_actually_used = amin < 255
                    cs_desc, cs_warn = check_image_colorspace(im, is_bc)
            except Exception as exc:
                tex_fails.append(f"{iname}: 贴图解码失败 ({exc})")
                tex_details.append({"index": i, "name": iname, "error": str(exc)})
                continue

            if max(w, h) > max_tex:
                tex_fails.append(f"{iname}: 分辨率 {w}×{h} 超出上限 {max_tex}×{max_tex}")
            elif min(w, h) <= 64:
                tex_warns.append(f"{iname}: 分辨率 {w}×{h} 偏低（≤64）")

            if has_alpha and modes_used == {"OPAQUE"}:
                note_a = "含半透明像素" if alpha_actually_used else "全不透明但带冗余 Alpha 通道"
                tex_fails.append(f"{iname}: mode={mode}（{note_a}，OPAQUE 材质不得默认带 alpha）")
            elif has_alpha:
                tex_warns.append(f"{iname}: 含 Alpha 通道（alphaMode={','.join(sorted(modes_used))}）")

            if cs_warn:
                tex_warns.append(f"{iname}: 色彩空间需确认 — {cs_desc}")

            tex_details.append(
                {
                    "index": i,
                    "name": iname,
                    "source": source_kind,
                    "format": fmt,
                    "mimeType": mime,
                    "width": w,
                    "height": h,
                    "mode": mode,
                    "bytes": len(raw_img),
                    "kb": round(len(raw_img) / 1024.0, 2),
                    "is_base_color": is_bc,
                    "has_alpha": has_alpha,
                    "alpha_non_opaque_pixels": alpha_actually_used,
                    "colorspace": cs_desc,
                }
            )

    if tex_fails:
        tex_status = "FAIL"
        tex_summary = "; ".join(tex_fails + tex_warns)
    elif tex_warns:
        tex_status = "WARN"
        tex_summary = "; ".join(tex_warns)
    else:
        t0 = tex_details[0]
        tex_status = "PASS"
        tex_summary = (
            f"1 张 albedo（{t0['width']}×{t0['height']} {t0['format']} {t0['mode']}, "
            f"{t0['kb']:.1f} KB, 无 Alpha, {t0['colorspace']}）"
        )
    add_check("textures", "贴图规格", tex_status, tex_summary, tex_details)

    # 6. UV 完整性 + 顶点色提示 + 世界包围盒收集
    if draco_required:
        add_check("uv", "UV 完整性", "FAIL", "模型启用了 KHR_draco_mesh_compression，无法直接读取原始顶点/UV")
        add_check("size", "水平尺寸", "FAIL", "模型启用了 Draco 压缩，无法计算世界包围盒")
        add_check("pivot", "轴心归底", "FAIL", "模型启用了 Draco 压缩，无法计算轴心")
    else:
        uv_missing = 0
        uv_nan = 0
        uv_oob = 0
        uv_degenerate = 0
        uv_min = [math.inf, math.inf]
        uv_max = [-math.inf, -math.inf]
        has_color0 = False
        world_min = np.array([math.inf, math.inf, math.inf], dtype=np.float64)
        world_max = np.array([-math.inf, -math.inf, -math.inf], dtype=np.float64)
        pos_nan = 0
        any_pos = False

        for m_idx, _nname, wmat in used_mesh_indices:
            if not (0 <= m_idx < len(meshes)):
                continue
            for pr in meshes[m_idx].get("primitives", []):
                attrs = pr.get("attributes", {})
                if "COLOR_0" in attrs:
                    has_color0 = True
                if "TEXCOORD_0" not in attrs:
                    uv_missing += 1
                else:
                    uv = read_accessor(gltf, bin_chunk, int(attrs["TEXCOORD_0"]), base_dir).astype(np.float64)
                    if uv.size == 0:
                        uv_degenerate += 1
                    else:
                        bad_mask = ~np.isfinite(uv)
                        if np.any(bad_mask):
                            uv_nan += int(np.sum(np.any(bad_mask, axis=-1)))
                        valid = uv[np.all(np.isfinite(uv), axis=-1)]
                        if valid.size > 0:
                            umin = valid.min(axis=0)
                            umax = valid.max(axis=0)
                            uv_min[0] = min(uv_min[0], float(umin[0]))
                            uv_min[1] = min(uv_min[1], float(umin[1]))
                            uv_max[0] = max(uv_max[0], float(umax[0]))
                            uv_max[1] = max(uv_max[1], float(umax[1]))
                            if float(umax[0] - umin[0]) < 1e-6 and float(umax[1] - umin[1]) < 1e-6:
                                uv_degenerate += 1
                            oob_mask = (
                                (valid[:, 0] < -UV_EPS)
                                | (valid[:, 0] > 1.0 + UV_EPS)
                                | (valid[:, 1] < -UV_EPS)
                                | (valid[:, 1] > 1.0 + UV_EPS)
                            )
                            uv_oob += int(np.sum(oob_mask))

                if "POSITION" in attrs:
                    pos = read_accessor(gltf, bin_chunk, int(attrs["POSITION"]), base_dir).astype(np.float64)
                    if pos.size > 0:
                        finite_mask = np.all(np.isfinite(pos), axis=-1)
                        if not np.all(finite_mask):
                            pos_nan += int(np.sum(~finite_mask))
                            pos = pos[finite_mask]
                        if pos.size > 0:
                            wpos = (pos @ wmat[:3, :3].T) + wmat[:3, 3]
                            world_min = np.minimum(world_min, wpos.min(axis=0))
                            world_max = np.maximum(world_max, wpos.max(axis=0))
                            any_pos = True

        uv_issues: list[str] = []
        uv_warns: list[str] = []
        if prim_count == 0:
            uv_issues.append("无几何图元")
        if uv_missing > 0:
            uv_issues.append(f"{uv_missing}/{prim_count} 个图元缺少 TEXCOORD_0")
        if uv_nan > 0:
            uv_issues.append(f"存在 {uv_nan} 个 NaN/Inf UV 坐标")
        if uv_oob > 0:
            uv_issues.append(
                f"存在 {uv_oob} 个越界 UV（范围 U=[{uv_min[0]:.4f}, {uv_max[0]:.4f}], V=[{uv_min[1]:.4f}, {uv_max[1]:.4f}]）"
            )
        if uv_degenerate > 0:
            uv_warns.append(f"{uv_degenerate} 个图元 UV 坍缩为单点")
        if uv_issues:
            uv_status = "FAIL"
            uv_summary = "; ".join(uv_issues + uv_warns)
        elif uv_warns:
            uv_status = "WARN"
            uv_summary = "; ".join(uv_warns)
        else:
            uv_status = "PASS"
            uv_summary = (
                f"完整（{prim_count}/{prim_count} 图元含 TEXCOORD_0，"
                f"U=[{uv_min[0]:.4f}, {uv_max[0]:.4f}], V=[{uv_min[1]:.4f}, {uv_max[1]:.4f}]）"
            )
        if has_color0:
            uv_summary += " [含 COLOR_0 顶点色]"
        add_check(
            "uv",
            "UV 完整性",
            uv_status,
            uv_summary,
            {
                "primitives": prim_count,
                "missing": uv_missing,
                "nan_count": uv_nan,
                "oob_count": uv_oob,
                "degenerate": uv_degenerate,
                "uv_min": [round(uv_min[0], 6), round(uv_min[1], 6)] if math.isfinite(uv_min[0]) else None,
                "uv_max": [round(uv_max[0], 6), round(uv_max[1], 6)] if math.isfinite(uv_max[0]) else None,
                "has_color0": has_color0,
            },
        )

        # 7. 水平尺寸 & 8. 轴心
        if not any_pos:
            add_check("size", "水平尺寸", "FAIL", "未找到有效 POSITION 顶点数据")
            add_check("pivot", "轴心归底", "FAIL", "未找到有效 POSITION 顶点数据")
        else:
            span = world_max - world_min
            horiz = float(max(span[0], span[2]))
            center = (world_min + world_max) * 0.5
            if override_size is not None:
                species_key = "manual(--size)"
                target_size = float(override_size)
            else:
                species_key, target_size = match_species(path)

            if target_size is None:
                sz_status = "WARN"
                sz_summary = (
                    f"水平最大跨度 {horiz:.4f} m（X={span[0]:.4f}, Y={span[1]:.4f}, Z={span[2]:.4f}）"
                    " — 未匹配物种表，请用 --size 指定目标尺寸"
                )
                rel_err = None
            else:
                rel_err = abs(horiz - target_size) / target_size if target_size > 0 else math.inf
                sz_status = "PASS" if rel_err <= size_tol else "FAIL"
                scale_hint = (target_size / horiz) if horiz > 1e-9 else 0.0
                sz_summary = (
                    f"水平最大跨度 {horiz:.4f} m（目标 {target_size:.2f} m [{species_key}]，"
                    f"偏差 {rel_err * 100:.1f}% / 容差 ±{size_tol * 100:.0f}%；"
                    f"X={span[0]:.4f}, Y={span[1]:.4f}, Z={span[2]:.4f}）"
                )
                if sz_status == "FAIL":
                    sz_summary += f" [需缩放 ×{scale_hint:.4f}]"
            if pos_nan > 0:
                sz_status = "FAIL"
                sz_summary += f"；含 {pos_nan} 个 NaN/Inf 顶点"
            add_check(
                "size",
                "水平尺寸",
                sz_status,
                sz_summary,
                {
                    "species": species_key,
                    "target_m": target_size,
                    "horizontal_m": round(horiz, 6),
                    "span_m": [round(float(span[0]), 6), round(float(span[1]), 6), round(float(span[2]), 6)],
                    "aabb_min": [round(float(world_min[0]), 6), round(float(world_min[1]), 6), round(float(world_min[2]), 6)],
                    "aabb_max": [round(float(world_max[0]), 6), round(float(world_max[1]), 6), round(float(world_max[2]), 6)],
                    "rel_error": round(rel_err, 6) if rel_err is not None else None,
                    "tolerance": size_tol,
                    "pos_nan_count": pos_nan,
                },
            )

            y_err = abs(float(world_min[1]))
            xz_err = max(abs(float(center[0])), abs(float(center[2])))
            max_piv_err = max(y_err, xz_err)
            if max_piv_err <= PIVOT_PASS_TOL:
                piv_status = "PASS"
            elif max_piv_err <= PIVOT_WARN_TOL:
                piv_status = "WARN"
            else:
                piv_status = "FAIL"
            piv_summary = (
                f"y_min={world_min[1]:+.4f} m, 水平中心=({center[0]:+.4f}, {center[2]:+.4f}) m"
                f"（规范要求 y_min=0, x=0, z=0，容差 ±{PIVOT_PASS_TOL:.3f} m）"
            )
            add_check(
                "pivot",
                "轴心归底",
                piv_status,
                piv_summary,
                {
                    "y_min": round(float(world_min[1]), 6),
                    "x_center": round(float(center[0]), 6),
                    "z_center": round(float(center[2]), 6),
                },
            )

    # 9. 残余节点旋转 / 变换检查
    rot_nodes: list[str] = []
    neg_scale_nodes: list[str] = []
    non_unit_scale_nodes: list[str] = []
    translated_nodes: list[str] = []

    nodes = gltf.get("nodes", [])
    for idx, nd in enumerate(nodes):
        nname = str(nd.get("name", f"node_{idx}"))
        if "matrix" in nd:
            m = np.array(nd["matrix"], dtype=np.float64).reshape((4, 4), order="F")
            m3 = m[:3, :3]
            det = float(np.linalg.det(m3))
            if det < 0:
                neg_scale_nodes.append(f"{nname}(matrix det={det:.3f})")
            col_norms = np.linalg.norm(m3, axis=0)
            if np.any(np.abs(col_norms - 1.0) > 1e-4):
                non_unit_scale_nodes.append(f"{nname}(matrix scale={np.round(col_norms, 4).tolist()})")
            rot_part = np.divide(m3, np.where(col_norms > 1e-9, col_norms, 1.0))
            if det < 0:
                rot_part[:, 0] *= -1.0
            if not np.allclose(rot_part, np.eye(3), atol=1e-4):
                tr = max(-1.0, min(1.0, (float(np.trace(rot_part)) - 1.0) * 0.5))
                deg = math.degrees(math.acos(tr))
                rot_nodes.append(f"{nname}(matrix 旋转 {deg:.1f}°)")
            t_vec = m[:3, 3]
            if np.linalg.norm(t_vec) > 1e-4:
                translated_nodes.append(nname)
        else:
            if "rotation" in nd:
                deg = quat_angle_deg(nd["rotation"])
                if deg > 0.05:
                    q_fmt = [round(float(v), 4) for v in nd["rotation"]]
                    rot_nodes.append(f"{nname}(rot={q_fmt}, {deg:.1f}°)")
            if "scale" in nd:
                sc = [float(v) for v in nd["scale"]]
                if any(v < 0 for v in sc):
                    neg_scale_nodes.append(f"{nname}(scale={[round(v, 4) for v in sc]})")
                elif any(abs(v - 1.0) > 1e-4 for v in sc):
                    non_unit_scale_nodes.append(f"{nname}(scale={[round(v, 4) for v in sc]})")
            if "translation" in nd:
                tv = [float(v) for v in nd["translation"]]
                if math.sqrt(tv[0] ** 2 + tv[1] ** 2 + tv[2] ** 2) > 1e-4:
                    translated_nodes.append(nname)

    if rot_nodes or neg_scale_nodes:
        tr_status = "FAIL"
        parts = []
        if rot_nodes:
            parts.append("残余旋转: " + ", ".join(rot_nodes))
        if neg_scale_nodes:
            parts.append("负缩放(§3 禁止): " + ", ".join(neg_scale_nodes))
        if non_unit_scale_nodes:
            parts.append("非单位缩放: " + ", ".join(non_unit_scale_nodes))
        tr_summary = "; ".join(parts)
    elif non_unit_scale_nodes:
        tr_status = "WARN"
        tr_summary = "无残余旋转；非单位缩放: " + ", ".join(non_unit_scale_nodes)
    else:
        tr_status = "PASS"
        tr_summary = f"无残余节点旋转或缩放（共 {len(nodes)} 个节点）"
    if translated_nodes:
        tr_summary += f" [含位移节点 {len(translated_nodes)} 个: {', '.join(translated_nodes[:6])}{'...' if len(translated_nodes) > 6 else ''}]"
    add_check(
        "node_transforms",
        "节点旋转",
        tr_status,
        tr_summary,
        {
            "node_count": len(nodes),
            "rotated_nodes": rot_nodes,
            "negative_scale_nodes": neg_scale_nodes,
            "non_unit_scale_nodes": non_unit_scale_nodes,
            "translated_nodes": translated_nodes,
        },
    )

    # 10. 冗余 glTF 扩展
    inline_exts: list[str] = []
    if gltf.get("extensions"):
        for k in gltf["extensions"]:
            inline_exts.append(f"root:{k}")
    for section in ("materials", "meshes", "nodes", "textures", "images", "samplers", "accessors", "bufferViews"):
        for idx, obj in enumerate(gltf.get(section, [])):
            if isinstance(obj, dict) and obj.get("extensions"):
                for k in obj["extensions"]:
                    inline_exts.append(f"{section}[{idx}]:{k}")

    all_ext_names = sorted(set(ext_used) | set(ext_req))
    dirty_mat_exts = [e for e in all_ext_names if e.startswith("KHR_materials_")]
    if draco_required:
        ext_status = "FAIL"
        ext_summary = f"extensionsRequired={ext_req}, extensionsUsed={ext_used}"
    elif all_ext_names or inline_exts:
        ext_status = "WARN"
        pieces = []
        if ext_used:
            pieces.append(f"extensionsUsed={ext_used}")
        if ext_req:
            pieces.append(f"extensionsRequired={ext_req}")
        if dirty_mat_exts:
            pieces.append(f"含冗余材质扩展 {dirty_mat_exts}")
        if inline_exts:
            pieces.append(f"内联扩展={inline_exts}")
        ext_summary = "; ".join(pieces) + " — 建议用 glb_clean.py 清理"
    else:
        ext_status = "PASS"
        ext_summary = "无冗余 glTF 扩展"
    add_check(
        "extensions",
        "glTF 扩展",
        ext_status,
        ext_summary,
        {
            "extensionsUsed": ext_used,
            "extensionsRequired": ext_req,
            "inline_extensions": inline_exts,
        },
    )

    overall = worst_status(*(c["status"] for c in checks))
    return {
        "file": str(path),
        "filename": path.name,
        "status": overall,
        "generator": gltf.get("asset", {}).get("generator", ""),
        "counts": {
            "PASS": sum(1 for c in checks if c["status"] == "PASS"),
            "WARN": sum(1 for c in checks if c["status"] == "WARN"),
            "FAIL": sum(1 for c in checks if c["status"] == "FAIL"),
        },
        "checks": checks,
    }


def format_report_text(reports: list[dict[str, Any]]) -> str:
    lines: list[str] = []
    for rep in reports:
        counts = rep.get("counts", {"PASS": 0, "WARN": 0, "FAIL": 0})
        lines.append("=" * 78)
        lines.append(f"[{rep['status']}] {rep['file']}")
        if rep.get("generator"):
            lines.append(f"  Generator: {rep['generator']}")
        lines.append(
            f"  检查汇总: PASS={counts['PASS']}  WARN={counts['WARN']}  FAIL={counts['FAIL']}"
        )
        lines.append("-" * 78)
        for c in rep["checks"]:
            lines.append(f"  [{c['status']:4s}] {c['label']:<8s} | {c['summary']}")
    lines.append("=" * 78)
    total = len(reports)
    n_pass = sum(1 for r in reports if r["status"] == "PASS")
    n_warn = sum(1 for r in reports if r["status"] == "WARN")
    n_fail = sum(1 for r in reports if r["status"] == "FAIL")
    overall = "FAIL" if n_fail > 0 else ("WARN" if n_warn > 0 else "PASS")
    lines.append(
        f"总计 {total} 个 GLB 文件: PASS={n_pass}, WARN={n_warn}, FAIL={n_fail}  =>  结果: {overall}"
    )
    return "\n".join(lines)


def collect_glb_files(target: Path) -> list[Path]:
    if target.is_file():
        if target.suffix.lower() != ".glb":
            raise ValueError(f"输入文件不是 .glb 格式: {target}")
        return [target]
    if target.is_dir():
        return sorted(p for p in target.rglob("*") if p.is_file() and p.suffix.lower() == ".glb")
    raise FileNotFoundError(f"找不到路径: {target}")


def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(
        description="GLB v2 自动化质检脚本（对照 docs/小型动物模型规范.md v0.2）"
    )
    p.add_argument("input", type=Path, help="单个 .glb 文件或目录（目录将递归扫描）")
    p.add_argument("--size", type=float, default=None, help="手动指定目标水平尺寸（米），覆盖物种表")
    p.add_argument("--max-tris", type=int, default=DEFAULT_MAX_TRIS, help=f"三角面数上限（默认 {DEFAULT_MAX_TRIS}）")
    p.add_argument("--max-kb", type=float, default=DEFAULT_MAX_KB, help=f"GLB 体积上限 KB（默认 {DEFAULT_MAX_KB:.0f}）")
    p.add_argument("--max-tex", type=int, default=DEFAULT_MAX_TEX, help=f"贴图单边分辨率上限（默认 {DEFAULT_MAX_TEX}）")
    p.add_argument(
        "--size-tolerance",
        type=float,
        default=DEFAULT_SIZE_TOL,
        help=f"水平尺寸允许相对偏差（默认 {DEFAULT_SIZE_TOL:.2f}，即 ±10%%）",
    )
    p.add_argument("--json", action="store_true", dest="as_json", help="以 JSON 格式输出完整报表")
    return p


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.size is not None and args.size <= 0:
        sys.stderr.write("[ERROR] --size 必须大于 0\n")
        return 2

    try:
        files = collect_glb_files(args.input)
    except Exception as exc:
        sys.stderr.write(f"[ERROR] {exc}\n")
        return 2

    if not files:
        msg = f"在目录 {args.input} 下未找到任何 .glb 文件。"
        if args.as_json:
            print(json.dumps({"total": 0, "status": "PASS", "files": [], "note": msg}, ensure_ascii=False, indent=2))
        else:
            print(f"[WARN] {msg}")
        return 0

    reports = [
        inspect_glb_file(
            f,
            override_size=args.size,
            max_tris=args.max_tris,
            max_kb=args.max_kb,
            max_tex=args.max_tex,
            size_tol=args.size_tolerance,
        )
        for f in files
    ]

    has_fail = any(r["status"] == "FAIL" for r in reports)
    overall = "FAIL" if has_fail else ("WARN" if any(r["status"] == "WARN" for r in reports) else "PASS")

    if args.as_json:
        payload = {
            "spec_version": "v0.2",
            "status": overall,
            "total": len(reports),
            "summary": {
                "PASS": sum(1 for r in reports if r["status"] == "PASS"),
                "WARN": sum(1 for r in reports if r["status"] == "WARN"),
                "FAIL": sum(1 for r in reports if r["status"] == "FAIL"),
            },
            "files": reports,
        }
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        print(format_report_text(reports))

    return 1 if has_fail else 0


if __name__ == "__main__":
    sys.exit(main())
