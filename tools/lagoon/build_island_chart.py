"""Build a hand-drawn nautical ink-and-watercolor chart for Coconut Bay.

Reads .checks/lagoon/chart/overhead_raw.png, overhead_dry.png, and chart_data.json
produced by tools/lagoon/capture_island_chart.gd, and writes:
  - assets/岛屿/lagoon_island/island_chart.png (1024x1024 RGB)
  - assets/岛屿/lagoon_island/island_chart_meta.gd (world <-> UV constants)
"""

from __future__ import annotations

import json
import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
IN_DIR = ROOT / ".checks" / "lagoon" / "chart"
OUT_IMG = ROOT / "assets" / "岛屿" / "lagoon_island" / "island_chart.png"
OUT_META = ROOT / "assets" / "岛屿" / "lagoon_island" / "island_chart_meta.gd"


def fbm_noise(size: int, seed: int = 42, octaves: int = 4) -> np.ndarray:
    rng = np.random.default_rng(seed)
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    freq = 8
    total = 0.0
    for _ in range(octaves):
        small = rng.random((freq, freq), dtype=np.float32)
        up = cv2.resize(small, (size, size), interpolation=cv2.INTER_CUBIC)
        acc += up * amp
        total += amp
        amp *= 0.5
        freq = min(size, freq * 2)
    acc /= max(total, 1e-6)
    return (acc - acc.min()) / max(acc.max() - acc.min(), 1e-6)


def main() -> None:
    meta = json.loads((IN_DIR / "chart_data.json").read_text(encoding="utf-8"))
    raw = np.array(Image.open(IN_DIR / "overhead_raw.png").convert("RGB"), dtype=np.float32) / 255.0
    px = raw.shape[0]
    heights_grid = np.array(meta["heights"], dtype=np.float32)
    shallow_grid = np.array(meta["shallow"], dtype=np.float32)

    heights = cv2.resize(heights_grid, (px, px), interpolation=cv2.INTER_CUBIC)
    shallow_raw = cv2.resize(shallow_grid, (px, px), interpolation=cv2.INTER_LINEAR)
    shallow_mask = cv2.GaussianBlur((shallow_raw > 0.45).astype(np.float32), (0, 0), 3.0)

    paper_noise = fbm_noise(px, seed=17, octaves=5)
    fine_grain = fbm_noise(px, seed=91, octaves=3)
    jitter = (fbm_noise(px, seed=23, octaves=3) - 0.5) * 0.14

    # Slight organic perturbation on contour fields so ink lines feel hand-drawn.
    h_ink = heights + jitter * 1.4
    land_mask = (h_ink > 0.12).astype(np.float32)
    land_soft = cv2.GaussianBlur(land_mask, (0, 0), 1.4)

    # Signed distances for shoreline ripples and coastal hatching.
    land_u8 = (heights > 0.08).astype(np.uint8)
    dist_out = cv2.distanceTransform(1 - land_u8, cv2.DIST_L2, 5)
    dist_in = cv2.distanceTransform(land_u8, cv2.DIST_L2, 5)

    # Color palette inspired by warm parchment & coastal teal charts.
    deep_sea = np.array([0.16, 0.34, 0.38], dtype=np.float32)
    mid_sea = np.array([0.24, 0.49, 0.51], dtype=np.float32)
    shallow_sea = np.array([0.46, 0.72, 0.68], dtype=np.float32)
    foam_col = np.array([0.89, 0.90, 0.80], dtype=np.float32)
    sand_col = np.array([0.86, 0.76, 0.57], dtype=np.float32)
    parchment = np.array([0.92, 0.86, 0.71], dtype=np.float32)
    ink_dark = np.array([0.15, 0.14, 0.12], dtype=np.float32)
    ink_sepia = np.array([0.30, 0.24, 0.17], dtype=np.float32)
    contour_col = np.array([0.40, 0.31, 0.20], dtype=np.float32)

    # Base sea wash: radial deep falloff + shallow lagoon shelves + rendered water nuance.
    yy, xx = np.mgrid[0:px, 0:px].astype(np.float32)
    sea_depth_t = np.clip(dist_out / 145.0, 0.0, 1.0)
    sea_col = mid_sea[None, None, :] * (1.0 - sea_depth_t[..., None]) + deep_sea[None, None, :] * sea_depth_t[..., None]

    # Blend authored shallow lagoon mask and shallow bathymetry.
    lagoon_t = np.clip(shallow_mask * 0.85 + np.exp(-dist_out / 26.0) * 0.55, 0.0, 1.0)
    sea_col = sea_col * (1.0 - lagoon_t[..., None]) + shallow_sea[None, None, :] * lagoon_t[..., None]

    # Stylized watercolor variation in the ocean.
    sea_col *= (0.94 + 0.12 * paper_noise[..., None])
    sea_col = np.clip(sea_col * 0.82 + raw * 0.18, 0.0, 1.0)

    # Concentric bathymetric contour rings outside the shoreline.
    for ring_dist, alpha in [(12.0, 0.42), (28.0, 0.28), (48.0, 0.20)]:
        ring = np.exp(-((dist_out + (paper_noise - 0.5) * 4.0 - ring_dist) / 1.35) ** 2)
        sea_col = sea_col * (1.0 - ring[..., None] * alpha) + foam_col[None, None, :] * (ring[..., None] * alpha)

    # Subtle organic hand-drawn wave strokes in open sea (gentle curves, not regular dashes).
    wave_canvas = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    wdraw = ImageDraw.Draw(wave_canvas)
    wrng = np.random.default_rng(73)
    for _ in range(210):
        wx = int(wrng.integers(24, px - 24))
        wy = int(wrng.integers(24, px - 24))
        if dist_out[wy, wx] < 24.0:
            continue
        seg = float(wrng.uniform(14.0, 34.0))
        arc_pts = []
        for s in range(7):
            t = s / 6.0
            px_i = wx + (t - 0.5) * seg
            py_i = wy + math.sin(t * math.pi * 2.0) * float(wrng.uniform(1.1, 1.9))
            arc_pts.append((px_i, py_i))
        wdraw.line(arc_pts, fill=(238, 234, 214, int(wrng.integers(26, 52))), width=1)
    wave_arr = np.array(wave_canvas, dtype=np.float32) / 255.0
    wave_a = wave_arr[..., 3:4]
    sea_col = sea_col * (1.0 - wave_a) + wave_arr[..., :3] * wave_a

    # Stylized painted land pass: flatten real scene render + blend parchment/sand/elevation.
    raw_u8 = np.clip(raw * 255.0, 0, 255).astype(np.uint8)
    painted = cv2.bilateralFilter(raw_u8, 9, 42, 42).astype(np.float32) / 255.0
    lum = (painted[..., 0] * 0.299 + painted[..., 1] * 0.587 + painted[..., 2] * 0.114)[..., None]
    painted = lum * 0.26 + painted * 0.74
    # Warm up vegetation & rocks toward sunlit island watercolor illustration.
    land_col = painted * 0.62 + parchment[None, None, :] * 0.38
    beach_t = np.clip(1.0 - np.maximum(heights - 0.2, 0.0) / 2.2, 0.0, 1.0)
    land_col = land_col * (1.0 - beach_t[..., None] * 0.58) + sand_col[None, None, :] * (beach_t[..., None] * 0.58)

    # Gentle hillshade from real terrain elevation (sun from NW).
    gy, gx = np.gradient(cv2.GaussianBlur(heights, (0, 0), 1.6))
    slope_shade = np.clip((-gx * 0.65 - gy * 0.65) * 0.42, -0.18, 0.18)
    land_col = np.clip(land_col * (1.0 + slope_shade[..., None]) * (0.94 + 0.11 * paper_noise[..., None]), 0.0, 1.0)

    # Compose sea + soft shallow shore + land.
    canvas = sea_col * (1.0 - land_soft[..., None]) + land_col * land_soft[..., None]

    # Topographic ink contours from real heightmap.
    contour_levels = [2.2, 5.2, 8.8, 12.6, 16.4, 20.0, 23.0]
    contour_strength = np.zeros((px, px), dtype=np.float32)
    for lvl in contour_levels:
        band = np.abs(h_ink - lvl)
        width = 0.24 if lvl in (5.2, 12.6, 20.0) else 0.17
        c = np.clip(1.0 - band / width, 0.0, 1.0)
        contour_strength = np.maximum(contour_strength, c * (0.52 if lvl in (5.2, 12.6, 20.0) else 0.34))
    contour_strength *= land_mask
    canvas = canvas * (1.0 - contour_strength[..., None]) + contour_col[None, None, :] * contour_strength[..., None]

    # Subtle interior edge darkening from bilateral render edges (shows pier, rocks, canopy clusters).
    gray = cv2.cvtColor(raw_u8, cv2.COLOR_RGB2GRAY)
    edges = cv2.Canny(cv2.GaussianBlur(gray, (5, 5), 1.0), 36, 108).astype(np.float32) / 255.0
    edges = cv2.dilate(edges, np.ones((2, 2), np.uint8), iterations=1)
    edges = cv2.GaussianBlur(edges, (0, 0), 0.7) * np.clip(land_soft + np.exp(-dist_out / 5.0) * 0.4, 0.0, 1.0)
    canvas = canvas * (1.0 - edges[..., None] * 0.24) + ink_sepia[None, None, :] * (edges[..., None] * 0.24)

    # Soft warm-ink outline around landmass + lighter interior structure lines (pier, shipwreck, rocks).
    coast_main = np.exp(-((h_ink - 0.12) / 0.24) ** 2)
    shore_grad = np.sqrt(gx * gx + gy * gy)
    coast_bin = (cv2.Canny((heights > 0.08).astype(np.uint8) * 255, 50, 150) > 0).astype(np.float32)
    coast_thick = cv2.GaussianBlur(cv2.dilate(coast_bin, np.ones((2, 2), np.uint8)), (0, 0), 0.7)
    coast_ink = np.clip(coast_thick * 0.85 + coast_main * np.clip(shore_grad * 1.0, 0.0, 0.30), 0.0, 1.0)
    canvas = canvas * (1.0 - coast_ink[..., None]) + ink_dark[None, None, :] * coast_ink[..., None]

    # Faint nautical rhumb lines radiating from a quiet sea corner (west-south ocean).
    overlay = Image.fromarray(np.clip(canvas * 255.0, 0, 255).astype(np.uint8), mode="RGB").convert("RGBA")
    rhumb = Image.new("RGBA", (px, px), (0, 0, 0, 0))
    draw = ImageDraw.Draw(rhumb)
    rx, ry = int(px * 0.12), int(px * 0.84)
    for k in range(16):
        ang = k * (math.tau / 16.0)
        ex = rx + math.cos(ang) * px * 1.3
        ey = ry + math.sin(ang) * px * 1.3
        draw.line((rx, ry, ex, ey), fill=(242, 234, 208, 28 if k % 4 == 0 else 15), width=1)
    # Subtle latitude/longitude chart border grid ticks.
    step = px // 8
    for i in range(1, 8):
        p = i * step
        draw.line((p, 0, p, 14), fill=(235, 224, 194, 72), width=2)
        draw.line((p, px - 14, p, px), fill=(235, 224, 194, 72), width=2)
        draw.line((0, p, 14, p), fill=(235, 224, 194, 72), width=2)
        draw.line((px - 14, p, px, p), fill=(235, 224, 194, 72), width=2)

    # Small compass rose drawn neatly in the SW open water.
    for radius, col, width in [(44, (240, 228, 196, 130), 2), (34, (240, 228, 196, 85), 1)]:
        draw.ellipse((rx - radius, ry - radius, rx + radius, ry + radius), outline=col, width=width)
    for k, length in enumerate([48, 28, 40, 28, 40, 28, 40, 28]):
        ang = -math.pi * 0.5 + k * (math.tau / 8.0)
        left_a = ang - 0.17
        right_a = ang + 0.17
        tip = (rx + math.cos(ang) * length, ry + math.sin(ang) * length)
        lpt = (rx + math.cos(left_a) * 11, ry + math.sin(left_a) * 11)
        rpt = (rx + math.cos(right_a) * 11, ry + math.sin(right_a) * 11)
        fill_a = (242, 228, 186, 200) if k == 0 else (216, 204, 172, 135)
        draw.polygon([(rx, ry), tip, lpt], fill=fill_a)
        draw.polygon([(rx, ry), tip, rpt], fill=(38, 52, 48, 150))
    # Subtle inner brass pin + cardinal N marker.
    draw.ellipse((rx - 4, ry - 4, rx + 4, ry + 4), fill=(242, 214, 146, 220))
    draw.text((rx - 4, ry - 64), "N", fill=(245, 232, 194, 215))

    composed = Image.alpha_composite(overlay, rhumb).convert("RGB")
    comp_arr = np.array(composed, dtype=np.float32) / 255.0

    # Paper tooth & gentle parchment vignette around the chart frame.
    comp_arr *= (0.955 + 0.08 * fine_grain[..., None])
    nx = (xx / px - 0.5) * 2.0
    ny = (yy / px - 0.5) * 2.0
    vig = 1.0 - 0.19 * np.clip(nx * nx + ny * ny - 0.45, 0.0, 1.0)
    comp_arr = np.clip(comp_arr * vig[..., None], 0.0, 1.0)

    out_pil = Image.fromarray(np.clip(comp_arr * 255.0, 0, 255).astype(np.uint8), mode="RGB")
    OUT_IMG.parent.mkdir(parents=True, exist_ok=True)
    out_pil.save(OUT_IMG, format="PNG", optimize=True)

    # Emit typed Godot constant metadata so runtime transforms are zero-overhead and exact.
    cx = float(meta["center_x"])
    cz = float(meta["center_z"])
    size = float(meta["ortho_size"])
    meta_gd = (
        "extends RefCounted\n"
        "## Generated by tools/lagoon/build_island_chart.py from capture_island_chart.gd.\n"
        "## Maps world XZ coordinates linearly onto island_chart.png UV (North -Z is up).\n"
        f"const CENTER := Vector2({cx:.3f}, {cz:.3f})\n"
        f"const ORTHO_SIZE := {size:.3f}\n"
        "const TEXTURE_PATH := \"res://assets/岛屿/lagoon_island/island_chart.png\"\n"
        "\n\n"
        "static func world_to_uv(pos: Vector3) -> Vector2:\n"
        "\treturn Vector2((pos.x - CENTER.x) / ORTHO_SIZE + 0.5, (pos.z - CENTER.y) / ORTHO_SIZE + 0.5)\n"
        "\n\n"
        "static func uv_to_world_xz(uv: Vector2) -> Vector2:\n"
        "\treturn Vector2((uv.x - 0.5) * ORTHO_SIZE + CENTER.x, (uv.y - 0.5) * ORTHO_SIZE + CENTER.y)\n"
    )
    OUT_META.write_text(meta_gd, encoding="utf-8")
    print(f"BUILD-CHART OK -> {OUT_IMG} ({OUT_IMG.stat().st_size // 1024} KB), {OUT_META}")


if __name__ == "__main__":
    main()
