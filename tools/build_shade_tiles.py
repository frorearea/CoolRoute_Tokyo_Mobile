#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""为移动端生成东京23区「推定日陰」栅格瓦片（3 场景，透明底）。

读取 CRGR v1 紧凑二进制图（含 shade 段），按场景把每条边的 shadeScore 画成
深蓝色半透明线（透明度随 score 增强），输出 assets/tiles_shade/{scenario}_{z}_{x}_{y}.png。

用法：conda-env\\python.exe tools/build_shade_tiles.py <bin路径> <输出目录>
"""
import math
import os
import struct
import sys

from PIL import Image, ImageDraw

# 与 lib/config/presentation_config.dart 的 shadeLayerPresentation 一致
SHADE_COLOR = (51, 78, 92)   # 0x334E5C
MIN_ALPHA = int(0.08 * 255)  # ~20
MAX_ALPHA = int(0.58 * 255)  # ~148
ZOOMS = [12, 13, 14, 15]
SCENARIOS = 3
BBOX = [139.559, 35.528, 139.918, 35.818]  # west, south, east, north


def lon_to_x(lon, z):
    return (lon + 180.0) / 360.0 * (2 ** z)


def lat_to_y(lat, z):
    r = math.radians(lat)
    return (1.0 - math.log(math.tan(r) + 1.0 / math.cos(r)) / math.pi) / 2.0 * (2 ** z)


def parse_bin(path):
    with open(path, 'rb') as f:
        data = f.read()
    magic, version, node_count, edge_count, point_count, scenario_count = struct.unpack_from('<6I', data, 0)
    assert magic == 0x52434752, 'bad magic'
    assert version == 1, 'bad version'
    off = 24
    for _ in range(node_count):
        off += 8
    edge_source = []
    for _ in range(edge_count):
        src, _tgt, _ln, _gr, _wa = struct.unpack_from('<iiiff', data, off)
        off += 20
        edge_source.append(src)
    geo_off = []
    for _ in range(edge_count + 1):
        geo_off.append(struct.unpack_from('<I', data, off)[0])
        off += 4
    geom = []
    for _ in range(point_count):
        lon_q, lat_q = struct.unpack_from('<2i', data, off)
        off += 8
        geom.append((lon_q / 1e7, lat_q / 1e7))
    shade = []
    for _ in range(edge_count * scenario_count):
        shade.append(struct.unpack_from('<f', data, off)[0])
        off += 4
    return {
        'edge_count': edge_count,
        'scenario_count': scenario_count,
        'geo_off': geo_off,
        'geom': geom,
        'shade': shade,
    }


def render_scenario(graph, scenario, z, out_dir, width=2):
    west, south, east, north = BBOX
    x0 = int(math.floor(lon_to_x(west, z)))
    x1 = int(math.floor(lon_to_x(east, z)))
    y0 = int(math.floor(lat_to_y(north, z)))
    y1 = int(math.floor(lat_to_y(south, z)))
    w = (x1 - x0 + 1) * 256
    h = (y1 - y0 + 1) * 256
    print(f'scenario {scenario} z{z}: canvas {w}x{h}', flush=True)

    canvas = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    edge_count = graph['edge_count']
    geom = graph['geom']
    geo_off = graph['geo_off']
    shade = graph['shade']
    line_width = int(width)
    for i in range(edge_count):
        start = geo_off[i]
        end = geo_off[i + 1]
        if end - start < 2:
            continue
        lon0, lat0 = geom[start]
        lon1, lat1 = geom[end - 1]
        px0 = (lon_to_x(lon0, z) - x0) * 256
        py0 = (lat_to_y(lat0, z) - y0) * 256
        px1 = (lon_to_x(lon1, z) - x0) * 256
        py1 = (lat_to_y(lat1, z) - y0) * 256
        if (px0 < 0 and px1 < 0) or (px0 > w and px1 > w) or (py0 < 0 and py1 < 0) or (py0 > h and py1 > h):
            continue
        score = shade[i * graph['scenario_count'] + scenario] if graph['scenario_count'] > 0 else 0.0
        if score <= 0:
            continue
        alpha = MIN_ALPHA + int((MAX_ALPHA - MIN_ALPHA) * score)
        color = SHADE_COLOR + (alpha,)
        if end - start == 2:
            draw.line([int(px0), int(py0), int(px1), int(py1)], fill=color, width=line_width)
        else:
            pts = []
            for j in range(start, end):
                lon, lat = geom[j]
                pts.append((int((lon_to_x(lon, z) - x0) * 256), int((lat_to_y(lat, z) - y0) * 256)))
            draw.line(pts, fill=color, width=line_width, joint='curve')
    print(f'scenario {scenario} z{z}: 绘制完成，切片', flush=True)

    os.makedirs(out_dir, exist_ok=True)
    for tx in range(x0, x1 + 1):
        for ty in range(y0, y1 + 1):
            tile = canvas.crop((((tx - x0) * 256), ((ty - y0) * 256),
                                ((tx - x0) * 256) + 256, ((ty - y0) * 256) + 256))
            tile.save(os.path.join(out_dir, f'{scenario}_{z}_{tx}_{ty}.png'))
    print(f'scenario {scenario} z{z}: 完成 {(x1 - x0 + 1) * (y1 - y0 + 1)} 张', flush=True)
    del canvas


def main():
    bin_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join('assets', 'data', 'graph_tokyo23.bin')
    out_dir = sys.argv[2] if len(sys.argv) > 2 else os.path.join('assets', 'tiles_shade')
    graph = parse_bin(bin_path)
    print(f'edges={graph["edge_count"]} scenarios={graph["scenario_count"]}', flush=True)
    if graph['scenario_count'] < 3:
        print('警告：bin 无阴影段，瓦片将全空', flush=True)
    for scenario in range(SCENARIOS):
        for z in ZOOMS:
            render_scenario(graph, scenario, z, out_dir)
    print('ALL DONE')


if __name__ == '__main__':
    main()
