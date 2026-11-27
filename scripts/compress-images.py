#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
compress-images.py —— 文章配图批量压缩（供 scripts/import-articles.mjs 调用）

用法：
    python scripts/compress-images.py <jobs.json>
    jobs.json = [{ "src": "...", "dst": "...", "maxWidth": 1080, "quality": 72 }, ...]

输出（stdout 末行）：{"ok":N,"failed":[{"src":..,"err":..}],"srcBytes":N,"dstBytes":N}

为什么单独用 Python：本机没有 sharp（Node 侧无图片编解码），但 Python 3.12 + Pillow 12.3 可用。
所有图片统一转 WebP：PNG 保留 alpha，JPEG/GIF 取首帧转 RGB。
"""
import json
import os
import sys

from PIL import Image


def compress(job):
    src = job['src']
    dst = job['dst']
    max_width = int(job.get('maxWidth') or 1080)
    quality = int(job.get('quality') or 72)

    if not os.path.exists(src):
        raise FileNotFoundError(src)

    os.makedirs(os.path.dirname(dst), exist_ok=True)
    src_bytes = os.path.getsize(src)

    with Image.open(src) as im:
        im.load()
        # 动图取首帧
        if getattr(im, 'is_animated', False):
            im.seek(0)
        has_alpha = im.mode in ('RGBA', 'LA') or (im.mode == 'P' and 'transparency' in im.info)
        im = im.convert('RGBA' if has_alpha else 'RGB')
        w, h = im.size
        if w > max_width:
            new_h = max(1, round(h * max_width / w))
            im = im.resize((max_width, new_h), Image.LANCZOS)
        im.save(dst, 'WEBP', quality=quality, method=6)

    return src_bytes, os.path.getsize(dst)


def main():
    if len(sys.argv) < 2:
        print('usage: compress-images.py <jobs.json>', file=sys.stderr)
        return 2
    with open(sys.argv[1], 'r', encoding='utf-8') as fh:
        jobs = json.load(fh)

    ok = 0
    failed = []
    src_total = 0
    dst_total = 0
    for job in jobs:
        try:
            s, d = compress(job)
            ok += 1
            src_total += s
            dst_total += d
        except Exception as exc:  # noqa: BLE001 - 单张失败不应中断整批
            failed.append({'src': job.get('src'), 'err': f'{type(exc).__name__}: {exc}'})

    print(json.dumps({
        'ok': ok,
        'failed': failed,
        'srcBytes': src_total,
        'dstBytes': dst_total,
    }, ensure_ascii=False))
    return 0 if not failed else 1


if __name__ == '__main__':
    sys.exit(main())
