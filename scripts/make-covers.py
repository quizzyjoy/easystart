"""封面缩略图生成器（v1.0.2 新增）。

用途：学习页卡片的左侧缩略图（固定 4:3）。正文首图往往是手机竖屏截图（1280×2832），
直接放进 96×72 的框里既要原文件读取、又要缩到很小，列表滚动时解码开销明显；
这里统一裁成 320×240（4:3）的 WebP，卡片按目标尺寸解码即可。

输入：脚本 .index.json 的路径（由 import-articles.mjs 或 make-covers 直接调用时传入 jobs）
输出：把 jobs 里每条的 { src, dst } 处理成 4:3 居中裁切 + WebP

两种用法：
  1) python scripts/make-covers.py <jobs.json>
     jobs.json = [{ "src": "...png", "dst": "...封面.webp" }, ...]
  2) import-articles.mjs 内部生成同结构 jobs，交给本脚本执行

设计要点：
- **居中裁切**（ImageOps.fit + 顶部偏置）：手机截图的关键信息通常在上半部分，
  纯居中也容易切到状态栏；这里取「上偏 30%」的裁切窗，比正中更贴合截图类封面。
- 输出固定 320×240，卡片侧 96×72 缩放显示；2 倍图给 2in1 高 DPI 屏留余量。
- 质量 78：缩略图不需要高保真，但太低会让文字糊成一片（截图类封面尤其明显）。
- 失败不抛异常，记入 failed 数组由调用方决定是否中断。
"""

import json
import os
import sys

try:
    from PIL import Image, ImageOps
except ImportError:
    print(json.dumps({'ok': 0, 'failed': [{'src': '-', 'err': 'Pillow 未安装'}]}, ensure_ascii=False))
    sys.exit(1)

TARGET_W = 320
TARGET_H = 180
QUALITY = 78
# 官方封面本身就是 16:9（1200×675），这里只做等比缩放不做裁切；
# 仅当源图不是 16:9（例如来自正文首图的截图）时才走裁切，偏置取 0.3 保住状态栏下方内容。
CROP_BIAS = 0.3


def make_cover(job):
    src = job['src']
    dst = job['dst']
    if not os.path.exists(src):
        raise FileNotFoundError(f'源图不存在：{src}')
    os.makedirs(os.path.dirname(dst), exist_ok=True)

    with Image.open(src) as im:
        im = im.convert('RGB')
        w, h = im.size
        # 计算 4:3 裁切窗
        target_ratio = TARGET_W / TARGET_H
        src_ratio = w / h if h else target_ratio
        if src_ratio > target_ratio:
            # 图更宽：按高度取窗，左右裁
            crop_h = h
            crop_w = int(h * target_ratio)
            left = (w - crop_w) // 2
            top = 0
        else:
            # 图更高（手机截图）：按宽度取窗，上下裁，略偏上
            crop_w = w
            crop_h = int(w / target_ratio)
            left = 0
            top = int((h - crop_h) * CROP_BIAS)
        box = (left, top, left + crop_w, min(h, top + crop_h))
        cropped = im.crop(box)
        resized = cropped.resize((TARGET_W, TARGET_H), Image.LANCZOS)
        resized.save(dst, 'WEBP', quality=QUALITY, method=6)
    return os.path.getsize(dst)


def main():
    if len(sys.argv) < 2:
        print(json.dumps({'ok': 0, 'failed': [{'src': '-', 'err': '用法：make-covers.py <jobs.json>'}]},
                         ensure_ascii=False))
        sys.exit(1)

    with open(sys.argv[1], 'r', encoding='utf-8') as fh:
        jobs = json.load(fh)

    ok = 0
    failed = []
    for job in jobs:
        try:
            make_cover(job)
            ok += 1
        except Exception as exc:  # noqa: BLE001 - 汇总失败不中断
            failed.append({'src': job.get('src', ''), 'err': str(exc)[:160]})

    print(json.dumps({'ok': ok, 'failed': failed}, ensure_ascii=False))


if __name__ == '__main__':
    main()
