#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""为移动端生成东京23区「暑さ曝露」栅格热瓦片（PNG，透明底）。

读取 CRGR v1 紧凑二进制图（graph_tokyo23.bin），按 Web Mercator 把每条边的
Heat Exposure 颜色画到整块画布上，再切片为 {z}_{x}_{y}.png（与底图瓦片同约定）。

用法：conda-env\\python.exe tools/build_heat_tiles.py <bin路径> <输出目录>
（默认 bin=assets/data/graph_tokyo23.bin，输出=assets/tiles_heat/）
"""
import math
import os
import struct
import sys

from PIL import Image, ImageDraw

# 与 lib/config/presentation_config.dart 的 exposureLayerPresentation 一致
LOW = (42, 157, 143)      # 0x2A9D8F
MID = (244, 162, 97)      # 0xF4A261
HIGH = (196, 69, 54)      # 0xC44536
STOPS = 0.7
ALPHA = 150                # 半透明，叠加到底图上
ZOOMS = [12, 13, 14, 15]
BBOX = [139.559, 35.528, 139.918, 35.818]  # west, south, east, north


def lon_to_x(lon, z):
    return (lon + 180.0) / 360.0 * (2 ** z)


def lat_to_y(lat, z):
    r = math.radians(lat)
    return (1.0 - math.log(math.tan(r) + 1.0 / math.cos(r)) / math.pi) / 2.0 * (2 ** z)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def heat_color(v):
    v = max(0.0, min(1.0, v))
    if v <= STOPS:
        return lerp(LOW, MID, v / STOPS)
    return lerp(MID, HIGH, (v - STOPS) / (1.0 - STOPS))


def parse_bin(path):
    with open(path, 'rb') as f:
        data = f.read()
    magic, version, node_count, edge_count, point_count, scenario_count = struct.unpack_from('<6I', data, 0)
    assert magic == 0x52434752, 'bad magic'
    assert version == 1, 'bad version'
    off = 24
    node_lon = []
    node_lat = []
    for _ in range(node_count):
        lon_q, lat_q = struct.unpack_from('<2i', data, off)
        off += 8
        node_lon.append(lon_q / 1e7)
        node_lat.append(lat_q / 1e7)
    edge_source = []
    edge_target = []
    edge_len = []
    edge_green = []
    edge_water = []
    for _ in range(edge_count):
        src, tgt, ln, gr, wa = struct.unpack_from('<iiiff', data, off)
        off += 20
        edge_source.append(src)
        edge_target.append(tgt)
        edge_len.append(ln)
        edge_green.append(gr)
        edge_water.append(wa)
    geo_off = []
    for _ in range(edge_count + 1):
        geo_off.append(struct.unpack_from('<I', data, off)[0])
        off += 4
    geom = []
    for _ in range(point_count):
        lon_q, lat_q = struct.unpack_from('<2i', data, off)
        off += 8
        geom.append((lon_q / 1e7, lat_q / 1e7))
    return {
        'edge_count': edge_count,
        'edge_source': edge_source,
        'edge_target': edge_target,
        'edge_green': edge_green,
        'edge_water': edge_water,
        'geo_off': geo_off,
        'geom': geom,
    }


def render_zoom(graph, z, out_dir, width=1.5):
    west, south, east, north = BBOX
    x0 = int(math.floor(lon_to_x(west, z)))
    x1 = int(math.floor(lon_to_x(east, z)))
    y0 = int(math.floor(lat_to_y(north, z)))
    y1 = int(math.floor(lat_to_y(south, z)))
    w = (x1 - x0 + 1) * 256
    h = (y1 - y0 + 1) * 256
    print(f'z{z}: x[{x0}-{x1}] y[{y0}-{y1}] canvas {w}x{h}', flush=True)

    canvas = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)

    scale = 256.0 * (2 ** z)
    edge_count = graph['edge_count']
    geom = graph['geom']
    geo_off = graph['geo_off']
    for i in range(edge_count):
        # 快速剔除：跳过与画布无交集的边（用两端点粗判）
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
        heat = 0.7 * (1 - graph['edge_green'][i]) + 0.3 * graph['edge_water'][i]
        color = heat_color(heat) + (ALPHA,)
        line_width = int(width)
        if end - start == 2:
            draw.line([int(px0), int(py0), int(px1), int(py1)], fill=color, width=line_width)
        else:
            pts = []
            for j in range(start, end):
                lon, lat = geom[j]
                pts.append((int((lon_to_x(lon, z) - x0) * 256), int((lat_to_y(lat, z) - y0) * 256)))
            draw.line(pts, fill=color, width=line_width, joint='curve')
    print(f'z{z}: 绘制完成，开始切片', flush=True)

    os.makedirs(out_dir, exist_ok=True)
    for tx in range(x0, x1 + 1):
        for ty in range(y0, y1 + 1):
            tile = canvas.crop((((tx - x0) * 256), ((ty - y0) * 256),
                                ((tx - x0) * 256) + 256, ((ty - y0) * 256) + 256))
            tile.save(os.path.join(out_dir, f'{z}_{tx}_{ty}.png'))
    print(f'z{z}: 完成 {(x1 - x0 + 1) * (y1 - y0 + 1)} 张', flush=True)
    del canvas


def main():
    bin_path = sys.argv[1] if len(sys.argv) > 1 else os.path.join('assets', 'data', 'graph_tokyo23.bin')
    out_dir = sys.argv[2] if len(sys.argv) > 2 else os.path.join('assets', 'tiles_heat')
    graph = parse_bin(bin_path)
    print(f'edges={graph["edge_count"]}', flush=True)
    for z in ZOOMS:
        render_zoom(graph, z, out_dir)
    print('ALL DONE')


if __name__ == '__main__':
    main()
