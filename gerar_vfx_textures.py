#!/usr/bin/env python3
"""Gera as 9 texturas PNG estilo Anime Battlegrounds em vfx_textures/ para upload no Roblox.

Padrao tecnico para Roblox ParticleEmitter e Beam:
- Fundo 100% transparente fora da silhueta (sem corte quadrado nas bordas).
- Canal RGB em branco puro (ou cel luminance 222..255 na fumaca) inclusive em pixels alpha=0,
  evitando halo escuro por filtragem bilinear no engine do Roblox e permitindo ColorSequence livre
  (inclusive preto puro ANIME_BLACK_INK com LightEmission = 0).
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image


OUTPUT_DIR = Path(__file__).resolve().parent / "vfx_textures"


def smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    """Interpolacao Hermite suave entre edge0 e edge1."""
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def value_noise_2d(
    height: int,
    width: int,
    grid_y: int,
    grid_x: int,
    seed: int,
    periodic_x: bool = False,
) -> np.ndarray:
    """Ruido 2D vetorizado com interpolacao quintica; suporta periodicidade em X para Beams."""
    rng = np.random.default_rng(seed)
    grid = rng.random((grid_y + 1, grid_x + (0 if periodic_x else 1)), dtype=np.float64)
    if not periodic_x:
        grid[-1, :] = grid[0, :]

    ys = np.linspace(0.0, float(grid_y), height, endpoint=False)
    xs = np.linspace(0.0, float(grid_x), width, endpoint=False)

    yi = np.floor(ys).astype(np.int32)
    xi = np.floor(xs).astype(np.int32)
    yf = ys - yi
    xf = xs - xi

    # Curva quintica C2 para evitar artefatos de grade
    uy = (yf * yf * yf * (yf * (yf * 6.0 - 15.0) + 10.0))[:, None]
    ux = (xf * xf * xf * (xf * (xf * 6.0 - 15.0) + 10.0))[None, :]

    yi0 = yi % grid_y
    yi1 = (yi0 + 1) % (grid_y + 1)
    if periodic_x:
        xi0 = xi % grid_x
        xi1 = (xi0 + 1) % grid_x
    else:
        xi0 = xi
        xi1 = xi + 1

    v00 = grid[np.ix_(yi0, xi0)]
    v10 = grid[np.ix_(yi0, xi1)]
    v01 = grid[np.ix_(yi1, xi0)]
    v11 = grid[np.ix_(yi1, xi1)]

    nx0 = v00 * (1.0 - ux) + v10 * ux
    nx1 = v01 * (1.0 - ux) + v11 * ux
    return nx0 * (1.0 - uy) + nx1 * uy


def fbm_2d(
    height: int,
    width: int,
    base_y: int,
    base_x: int,
    octaves: int,
    seed: int,
    periodic_x: bool = False,
) -> np.ndarray:
    """Fractal Brownian Motion normalizado em [0, 1]."""
    acc = np.zeros((height, width), dtype=np.float64)
    amp = 0.5
    norm = 0.0
    for i in range(octaves):
        scale = 1 << i
        acc += amp * value_noise_2d(
            height,
            width,
            max(2, base_y * scale),
            max(2, base_x * scale),
            seed + i * 97,
            periodic_x=periodic_x,
        )
        norm += amp
        amp *= 0.5
    return acc / max(1e-8, norm)


def save_rgba(
    filename: str,
    alpha: np.ndarray,
    luminance: np.ndarray | None = None,
    dither_seed: int = 0,
) -> Path:
    """Salva PNG RGBA preservando RGB branco/claro fora da borda para filtragem limpa no Roblox."""
    a = np.clip(alpha, 0.0, 1.0)
    if dither_seed:
        rng = np.random.default_rng(dither_seed)
        noise = (rng.random(a.shape) - rng.random(a.shape)) * (0.45 / 255.0)
        a = np.where(a > 0.002, np.clip(a + noise, 0.0, 1.0), 0.0)

    if luminance is None:
        lum_u8 = np.full(a.shape, 255, dtype=np.uint8)
    else:
        lum = np.clip(luminance, 0.0, 1.0)
        # Pixels totalmente transparentes ficam em 255 para zero halo escuro em ParticleEmitter
        lum_clean = np.where(a > 0.004, lum, 1.0)
        lum_u8 = np.round(lum_clean * 255.0).astype(np.uint8)

    alpha_u8 = np.round(a * 255.0).astype(np.uint8)
    rgba = np.stack([lum_u8, lum_u8, lum_u8, alpha_u8], axis=-1)

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    out_path = OUTPUT_DIR / filename
    Image.fromarray(rgba, mode="RGBA").save(out_path, format="PNG", optimize=True)
    return out_path


def seg_dist_field(
    xx: np.ndarray,
    yy: np.ndarray,
    p0: tuple[float, float],
    p1: tuple[float, float],
) -> tuple[np.ndarray, np.ndarray]:
    """Distancia euclidiana e parametro t in [0, 1] de todos os pixels ao segmento p0->p1."""
    vx = p1[0] - p0[0]
    vy = p1[1] - p0[1]
    len_sq = vx * vx + vy * vy
    if len_sq < 1e-12:
        return np.hypot(xx - p0[0], yy - p0[1]), np.zeros_like(xx)
    t = np.clip(((xx - p0[0]) * vx + (yy - p0[1]) * vy) / len_sq, 0.0, 1.0)
    px = p0[0] + t * vx
    py = p0[1] + t * vy
    return np.hypot(xx - px, yy - py), t


def generate_01_slash_beam() -> Path:
    """01_slash_beam.png (1024x512): Feixe de corte anime afiado e continuo em U para Beams."""
    h, w = 512, 1024
    u = np.linspace(0.0, 1.0, w, endpoint=False)[None, :]
    v = np.linspace(-1.0, 1.0, h)[:, None]

    # Onda sutil periodica na espinha do corte para evitar visual plastico reto
    spine_wave = 0.032 * np.sin(2.0 * math.pi * u) + 0.015 * np.sin(6.0 * math.pi * u + 1.1)
    y0 = -0.34 + spine_wave
    dy = v - y0

    # Ruidos estirados na horizontal (alta frequencia em V, longa em U, periodicos em X)
    streaks_coarse = fbm_2d(h, w, base_y=18, base_x=3, octaves=4, seed=101, periodic_x=True)
    streaks_fine = fbm_2d(h, w, base_y=52, base_x=5, octaves=3, seed=202, periodic_x=True)
    grain = 0.62 * streaks_coarse + 0.38 * streaks_fine

    # Borda de ataque super afiada acima e pinceladas longas descendo atras da lamina
    front_cut = np.exp(-np.maximum(0.0, -dy / 0.075) ** 2.4)
    razor_spine = np.exp(-np.abs(dy / 0.042) ** 1.8)

    trail_depth = np.clip(dy / 1.16, 0.0, 1.0)
    trail_envelope = np.where(dy >= 0.0, (1.0 - trail_depth) ** 1.55, 0.0)
    bristle_mask = smoothstep(0.26 + 0.38 * trail_depth, 0.62 + 0.25 * trail_depth, grain)
    trail_alpha = trail_envelope * (0.34 + 0.66 * bristle_mask)

    # Fio brilhante secundario paralelo para acabamento de anime desenhado
    sub_ribbons = 0.28 * np.exp(-((dy - 0.14 - 0.03 * np.sin(4.0 * math.pi * u)) / 0.032) ** 2)
    outer_guard = 1.0 - smoothstep(0.84, 0.97, np.abs(v))

    alpha = np.maximum(razor_spine, np.where(dy >= 0.0, trail_alpha + sub_ribbons, front_cut * 0.85))
    alpha = np.clip(alpha * outer_guard, 0.0, 1.0)
    return save_rgba("01_slash_beam.png", alpha, dither_seed=11)


def generate_02_wind_arc() -> Path:
    """02_wind_arc.png (1024x512): Feixe aerodinamico de vento para PunchWind e Dash."""
    h, w = 512, 1024
    u = np.linspace(0.0, 1.0, w, endpoint=False)[None, :]
    v = np.linspace(-1.0, 1.0, h)[:, None]

    flow = fbm_2d(h, w, base_y=28, base_x=4, octaves=4, seed=303, periodic_x=True)
    wisps = fbm_2d(h, w, base_y=70, base_x=6, octaves=3, seed=404, periodic_x=True)

    # Tres correntes de vento entrelaçadas com contraste limpo entre elas
    c1 = np.exp(-((v + 0.32 - 0.05 * np.sin(2.0 * math.pi * u)) / 0.11) ** 2)
    c2 = 0.88 * np.exp(-((v - 0.02 + 0.06 * np.cos(4.0 * math.pi * u)) / 0.14) ** 2)
    c3 = 0.58 * np.exp(-((v - 0.42 - 0.04 * np.sin(6.0 * math.pi * u)) / 0.10) ** 2)

    ribbons = np.maximum.reduce([c1, c2, c3])
    streak_cut = smoothstep(0.24, 0.68, 0.55 * flow + 0.45 * wisps)
    core_lines = 0.52 * np.exp(-((v + 0.30 - 0.04 * np.sin(2.0 * math.pi * u)) / 0.032) ** 2)
    core_lines += 0.42 * np.exp(-((v - 0.02 + 0.05 * np.cos(4.0 * math.pi * u)) / 0.028) ** 2)

    v_mask = 1.0 - smoothstep(0.80, 0.96, np.abs(v))
    alpha = np.clip((ribbons * (0.28 + 0.72 * streak_cut) + core_lines * 0.65) * v_mask, 0.0, 1.0)
    return save_rgba("02_wind_arc.png", alpha, dither_seed=22)


def _needle_spike(
    x_rot: np.ndarray,
    y_rot: np.ndarray,
    length: float,
    base_width: float,
) -> np.ndarray:
    """SDF suave de ponta de estrela afunilando ate zero na extremidade."""
    dist_along = np.abs(x_rot)
    t = np.clip(dist_along / length, 0.0, 1.0)
    local_half_w = base_width * ((1.0 - t) ** 1.65) + 0.0025
    within = np.exp(-((np.abs(y_rot) / local_half_w) ** 2.2))
    tip_fade = 1.0 - smoothstep(0.88, 1.0, t)
    return within * tip_fade * (dist_along <= length)


def generate_03_impact_star() -> Path:
    """03_impact_star.png (512x512): Estrela de impacto de 8 pontas anime com nucleo vivo."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)

    # 4 pontas principais (horizontal + vertical)
    h_spike = _needle_spike(xx, yy, length=0.92, base_width=0.115)
    v_spike = _needle_spike(yy, xx, length=0.84, base_width=0.095)

    # 4 pontas diagonais em 45 graus
    c45 = math.sqrt(0.5)
    d1 = xx * c45 + yy * c45
    d2 = -xx * c45 + yy * c45
    diag_a = _needle_spike(d1, d2, length=0.52, base_width=0.068) * 0.88
    diag_b = _needle_spike(d2, d1, length=0.52, base_width=0.068) * 0.88

    core = np.exp(-(r / 0.145) ** 2.1)
    halo = 0.55 * np.exp(-(r / 0.30) ** 1.8)
    inner_ring = 0.42 * np.exp(-((r - 0.25) / 0.032) ** 2)

    radial_border = 1.0 - smoothstep(0.88, 0.98, r)
    alpha = np.maximum.reduce([h_spike, v_spike, diag_a, diag_b, core, halo, inner_ring])
    return save_rgba("03_impact_star.png", alpha * radial_border, dither_seed=33)


def generate_04_shockwave_ring() -> Path:
    """04_shockwave_ring.png (512x512): Anel de onda de choque com estrias radiais."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)
    theta = np.arctan2(yy, xx)

    # Ruido angular periodico de alta frequencia para quebrar a circunferencia perfeita
    ang_norm = ((theta / math.pi) + 1.0) * 0.5
    ang_idx = np.clip(np.round(ang_norm * 511.0).astype(np.int32), 0, 511)
    radial_noise = fbm_2d(512, 512, base_y=6, base_x=36, octaves=4, seed=505, periodic_x=True)
    r_idx = np.clip(np.round(np.clip(r, 0.0, 1.0) * 511.0).astype(np.int32), 0, 511)
    ang_var = radial_noise[r_idx, ang_idx]

    crest_r = 0.72 + (ang_var - 0.5) * 0.06
    dr = r - crest_r

    # Crista externa nitida e cauda interna rasgada em direcao ao centro
    outer_falloff = np.exp(-((np.maximum(0.0, dr)) / 0.085) ** 2.2)
    inner_falloff = np.exp(-((np.maximum(0.0, -dr)) / 0.165) ** 1.4) * (0.45 + 0.55 * ang_var)
    sharp_rim = np.exp(-(dr / 0.034) ** 2)

    # Anel secundario interno sutil + garantia de centro limpo e borda zero
    secondary = 0.36 * np.exp(-((r - 0.46) / 0.030) ** 2) * smoothstep(0.32, 0.75, ang_var)
    hole_mask = smoothstep(0.28, 0.44, r)
    edge_mask = 1.0 - smoothstep(0.86, 0.97, r)

    ring_body = np.where(dr >= 0.0, outer_falloff, inner_falloff)
    alpha = np.clip(np.maximum.reduce([ring_body, sharp_rim, secondary]) * hole_mask * edge_mask, 0.0, 1.0)
    return save_rgba("04_shockwave_ring.png", alpha, dither_seed=44)


def generate_05_spark_streak() -> Path:
    """05_spark_streak.png (512x512): Faisca agulha vertical (VelocityParallel no Roblox)."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)

    # Ponta brilhante perto de y = -0.35 se projetando para cima ate -0.84 e cauda longa ate +0.88
    y_norm = (yy + 0.84) / 1.72
    valid_y = (yy >= -0.84) & (yy <= 0.88)

    # Perfil de largura em gota/lanca alongada (pico proximo de y_norm = 0.24)
    profile_w = np.where(
        y_norm < 0.24,
        0.16 * np.sin(np.clip(y_norm / 0.24, 0.0, 1.0) * (math.pi * 0.5)) ** 0.72,
        0.16 * (1.0 - np.clip((y_norm - 0.24) / 0.76, 0.0, 1.0)) ** 1.35,
    )
    profile_w = np.maximum(profile_w, 0.002)

    core = np.exp(-((np.abs(xx) / (profile_w * 0.46)) ** 2.0))
    sheath = 0.65 * np.exp(-((np.abs(xx) / (profile_w * 1.15)) ** 1.7))

    end_fade = smoothstep(-0.84, -0.72, yy) * (1.0 - smoothstep(0.70, 0.88, yy))
    alpha = np.where(valid_y, np.maximum(core, sheath) * end_fade, 0.0)
    alpha *= 1.0 - smoothstep(0.45, 0.75, np.abs(xx))
    return save_rgba("05_spark_streak.png", np.clip(alpha, 0.0, 1.0), dither_seed=55)


def generate_06_anime_smoke() -> Path:
    """06_anime_smoke.png (512x512): Nuvem de fumaca/tinta cel anime com lobulos organicos."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)

    fbm_low = fbm_2d(n, n, base_y=5, base_x=5, octaves=4, seed=606)
    fbm_hi = fbm_2d(n, n, base_y=12, base_x=12, octaves=3, seed=707)

    # 7 lobulos sobrepostos formando nuvem anime compacta sem borda quadrada
    lobes = [
        (0.00, 0.02, 0.56),
        (-0.34, 0.14, 0.38),
        (0.35, 0.10, 0.39),
        (-0.22, -0.28, 0.40),
        (0.24, -0.26, 0.37),
        (0.02, -0.36, 0.38),
        (0.04, 0.30, 0.36),
    ]
    cloud_sdf = np.full((n, n), 10.0, dtype=np.float64)
    for lx, ly, lr in lobes:
        d = np.hypot(xx - lx, yy - ly) - lr
        cloud_sdf = np.minimum(cloud_sdf, d)

    warped_sdf = cloud_sdf + (fbm_low - 0.5) * 0.24 + (fbm_hi - 0.5) * 0.09
    alpha = 1.0 - smoothstep(-0.04, 0.085, warped_sdf)
    alpha *= 1.0 - smoothstep(0.84, 0.96, r)

    # Cel shading sutil interno (222..255) mantendo tintavel para cores claras ou ANIME_BLACK_INK
    shade_axis = (-0.55 * xx - 0.72 * yy) + (fbm_low - 0.5) * 0.45
    cel_band = smoothstep(-0.18, 0.16, shade_axis)
    luminance = 0.87 + 0.13 * cel_band
    return save_rgba("06_anime_smoke.png", alpha, luminance=luminance, dither_seed=66)


def generate_07_crack_decal() -> Path:
    """07_crack_decal.png (512x512): Rachaduras radiais de impacto em parede ou solo."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)

    rng = np.random.default_rng(808)
    dist_map = np.full((n, n), 10.0, dtype=np.float64)

    # 9 fissuras radiais com desvios quebrados e bifurcacoes secundarias
    num_branches = 9
    for b in range(num_branches):
        base_ang = (b / num_branches) * (2.0 * math.pi) + rng.uniform(-0.14, 0.14)
        max_r = rng.uniform(0.68, 0.88)
        steps = 6
        px, py = math.cos(base_ang) * 0.06, math.sin(base_ang) * 0.06
        ang = base_ang
        for s in range(1, steps + 1):
            frac = s / steps
            rad = 0.06 + (max_r - 0.06) * frac
            ang += rng.uniform(-0.26, 0.26)
            nx, ny = math.cos(ang) * rad, math.sin(ang) * rad
            d, t = seg_dist_field(xx, yy, (px, py), (nx, ny))
            half_w = 0.022 * (1.0 - 0.72 * frac) + 0.003
            norm_d = d / half_w
            dist_map = np.minimum(dist_map, norm_d)

            # Sub-fissura ramificada no terco medio
            if s in (2, 4):
                fork_sign = 1.0 if ((b + s) % 2 == 0) else -1.0
                f_ang = ang + fork_sign * rng.uniform(0.42, 0.78)
                fx1 = nx + math.cos(f_ang) * 0.14
                fy1 = ny + math.sin(f_ang) * 0.14
                fx2 = fx1 + math.cos(f_ang + rng.uniform(-0.3, 0.3)) * 0.12
                fy2 = fy1 + math.sin(f_ang + rng.uniform(-0.3, 0.3)) * 0.12
                df1, tf1 = seg_dist_field(xx, yy, (nx, ny), (fx1, fy1))
                df2, tf2 = seg_dist_field(xx, yy, (fx1, fy1), (fx2, fy2))
                dist_map = np.minimum(dist_map, df1 / (0.011 * (1.0 - 0.4 * tf1) + 0.0025))
                dist_map = np.minimum(dist_map, df2 / (0.007 * (1.0 - 0.75 * tf2) + 0.002))
            px, py = nx, ny

    # Aneis de tensao concentricos quebrados
    theta = np.arctan2(yy, xx)
    crack_ring1 = np.abs(r - 0.20) / 0.014
    crack_ring2 = np.abs(r - 0.42) / (0.009 + 0.004 * np.sin(theta * 5.0))
    dist_map = np.minimum(dist_map, crack_ring1)
    dist_map = np.minimum(dist_map, np.where(np.sin(theta * 3.0 + 0.7) > -0.25, crack_ring2, 10.0))

    # Epicentro de estilhacamento central + queda radial antes das bordas
    epicenter = np.exp(-(r / 0.095) ** 2.2) * 0.85
    fissure_alpha = 1.0 - smoothstep(0.62, 1.15, dist_map)
    border_fade = 1.0 - smoothstep(0.76, 0.94, r)
    alpha = np.maximum(fissure_alpha, epicenter) * border_fade
    return save_rgba("07_crack_decal.png", np.clip(alpha, 0.0, 1.0), dither_seed=77)


def generate_08_black_flash_bolt() -> Path:
    """08_black_flash_bolt.png (512x512): Raios pontudos e serrilhados de Fulgor Negro / Chidori."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)

    rng = np.random.default_rng(909)
    bolt_sdf = np.full((n, n), 10.0, dtype=np.float64)

    def add_polyline(pts: list[tuple[float, float]], w_start: float, w_end: float) -> None:
        nonlocal bolt_sdf
        total = max(1, len(pts) - 1)
        for i in range(total):
            f0 = i / total
            f1 = (i + 1) / total
            d, t = seg_dist_field(xx, yy, pts[i], pts[i + 1])
            width = w_start * (1.0 - (f0 + (f1 - f0) * t)) + w_end * (f0 + (f1 - f0) * t)
            bolt_sdf = np.minimum(bolt_sdf, d / np.maximum(0.002, width))

    # 3 arcos cruzados em X irregular + 6 ramificacoes agudas saindo do centro
    main_arcs = [
        [(-0.78, -0.66), (-0.42, -0.44), (-0.18, -0.05), (0.14, 0.10), (0.46, 0.42), (0.80, 0.72)],
        [(-0.74, 0.62), (-0.36, 0.34), (-0.08, 0.04), (0.22, -0.26), (0.54, -0.48), (0.78, -0.76)],
        [(-0.08, -0.82), (0.06, -0.42), (-0.10, 0.02), (0.09, 0.44), (-0.06, 0.82)],
    ]
    for pts in main_arcs:
        add_polyline(pts, 0.020, 0.015)

    for k in range(6):
        ang = (k / 6.0) * 2.0 * math.pi + 0.35
        pts = []
        cur_r = 0.08
        for step in range(5):
            cur_r += 0.16
            jitter = ang + rng.uniform(-0.38, 0.38)
            pts.append((math.cos(jitter) * cur_r, math.sin(jitter) * cur_r))
        add_polyline([(0.0, 0.0)] + pts, 0.022, 0.004)

    core = 1.0 - smoothstep(0.45, 0.92, bolt_sdf)
    plasma_sheath = 0.72 * np.exp(-(bolt_sdf / 1.45) ** 1.6)
    center_node = 0.88 * np.exp(-(r / 0.14) ** 2.0)

    border_fade = 1.0 - smoothstep(0.80, 0.96, r)
    alpha = np.maximum.reduce([core, plasma_sheath, center_node]) * border_fade
    return save_rgba("08_black_flash_bolt.png", np.clip(alpha, 0.0, 1.0), dither_seed=88)


def generate_09_anime_glow_soft() -> Path:
    """09_anime_glow_soft.png (512x512): Brilho radial suave + flare anamorfico sem banding."""
    n = 512
    coords = np.linspace(-1.0, 1.0, n)
    xx, yy = np.meshgrid(coords, coords)
    r = np.hypot(xx, yy)

    hot_core = np.exp(-(r / 0.22) ** 2.0)
    bloom = 0.72 * ((1.0 - smoothstep(0.0, 0.94, r)) ** 2.6)
    anamorphic = 0.55 * np.exp(-(np.abs(yy) / 0.055) ** 1.8) * np.exp(-(np.abs(xx) / 0.54) ** 2.0)
    vert_glint = 0.28 * np.exp(-(np.abs(xx) / 0.042) ** 1.8) * np.exp(-(np.abs(yy) / 0.42) ** 2.0)

    border_fade = 1.0 - smoothstep(0.85, 0.97, r)
    alpha = np.maximum(np.maximum(hot_core, bloom), np.maximum(anamorphic, vert_glint)) * border_fade
    return save_rgba("09_anime_glow_soft.png", np.clip(alpha, 0.0, 1.0), dither_seed=99)


def main() -> None:
    generators = [
        generate_01_slash_beam,
        generate_02_wind_arc,
        generate_03_impact_star,
        generate_04_shockwave_ring,
        generate_05_spark_streak,
        generate_06_anime_smoke,
        generate_07_crack_decal,
        generate_08_black_flash_bolt,
        generate_09_anime_glow_soft,
    ]
    print(f"Gerando {len(generators)} texturas VFX em: {OUTPUT_DIR}")
    for fn in generators:
        out_path = fn()
        print(f"  [OK] {out_path.name} -> {out_path}")
    print("Concluido! Faca upload dos 9 PNGs no Roblox e envie os rbxassetid://.")


if __name__ == "__main__":
    main()
