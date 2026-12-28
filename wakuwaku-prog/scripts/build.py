#!/usr/bin/env python3
"""../index.html（元の画面。GitHub Pages でもそのまま開く）を、貼る用に gas/index.html へ写す。
使い方: python3 scripts/build.py（wakuwaku-prog フォルダで）。gas/index.html は直接直さない。"""
import pathlib, shutil
root = pathlib.Path(__file__).resolve().parent.parent
shutil.copyfile(root / 'index.html', root / 'gas' / 'index.html')
print('gas/index.html ← index.html')
