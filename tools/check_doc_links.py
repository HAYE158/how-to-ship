#!/usr/bin/env python3
"""检查（可选修复）本项目 markdown 里的相对链接。

用法：
    python tools/check_doc_links.py            # 只报告
    python tools/check_doc_links.py --fix      # 按唯一文件名补齐相对路径后写回
    python tools/check_doc_links.py --verbose  # 打印每个断链的候选

判定规则：
  * 只处理 `](path)` 与 `](<path>)` 两种写法，忽略 http(s)、mailto、纯锚点。
  * 代码块（``` 围栏）内的内容不处理，避免改坏示例。
  * 断链时按文件名在仓库内找唯一匹配；唯一则改写成从当前文件出发的相对路径。
  * 找不到或多于一个匹配时只报告，不改写。
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", ".godot", ".checks", "node_modules", ".workbuddy", ".w0rkbvddy"}
LINK_RE = re.compile(r"\]\((?P<raw>[^)\n]+?)\)")


def iter_files() -> list[Path]:
    files: list[Path] = []
    for path in ROOT.rglob("*"):
        if not path.is_file():
            continue
        if any(part in SKIP_DIRS for part in path.relative_to(ROOT).parts):
            continue
        files.append(path)
    return files


def iter_markdown() -> list[Path]:
    return [p for p in iter_files() if p.suffix.lower() == ".md"]


def split_target(raw: str) -> tuple[str, str]:
    raw = raw.strip()
    if raw.startswith("<") and raw.endswith(">"):
        raw = raw[1:-1].strip()
    # markdown 允许 ](path "title")
    if " " in raw and not raw.startswith("http"):
        raw = raw.split()[0]
    if "#" in raw:
        target, _, anchor = raw.partition("#")
        return target, anchor
    return raw, ""


def is_external(target: str) -> bool:
    return (
        not target
        or target.startswith(("http://", "https://", "mailto:", "#"))
        or target.startswith("data:")
    )


def build_index(files: list[Path]) -> dict[str, list[Path]]:
    index: dict[str, list[Path]] = {}
    for path in files:
        index.setdefault(path.name.lower(), []).append(path)
    # 目录链接（如 assets/UI/item_icons/）单独收录，避免和同名文件冲突。
    for path in files:
        parent = path.parent
        while parent != ROOT and ROOT in parent.parents:
            index.setdefault(parent.name.lower(), []).append(parent)
            parent = parent.parent
    return index


def unique_entry(hits: list[Path], prefer_dir: bool) -> list[Path]:
    hits = list(dict.fromkeys(hits))
    if not hits:
        return []
    dirs = [h for h in hits if h.is_dir()]
    regular = [h for h in hits if h.is_file()]
    if prefer_dir and dirs:
        return list(dict.fromkeys(dirs))
    if not prefer_dir and regular:
        return list(dict.fromkeys(regular))
    return hits


def process(text: str, md: Path, index: dict[str, list[Path]], fix: bool):
    lines = text.splitlines(keepends=True)
    out: list[str] = []
    fixes: list[tuple[str, str]] = []
    missing: list[str] = []
    ambiguous: list[tuple[str, list[Path]]] = []
    in_fence = False

    for line in lines:
        stripped = line.lstrip()
        if stripped.startswith("```") or stripped.startswith("~~~"):
            in_fence = not in_fence
            out.append(line)
            continue
        if in_fence or "](" not in line:
            out.append(line)
            continue

        def repl(match: re.Match[str]) -> str:
            raw = match.group("raw")
            target, anchor = split_target(raw)
            if is_external(target):
                return match.group(0)
            candidate = (md.parent / target).resolve()
            if candidate.exists():
                return match.group(0)
            hits = index.get(Path(target).name.lower(), [])
            hits = unique_entry(hits, target.endswith("/"))
            if len(hits) == 1:
                rel = os.path.relpath(hits[0], md.parent).replace(os.sep, "/")
                if target.endswith("/"):
                    rel = rel.rstrip("/") + "/"
                if anchor:
                    rel = f"{rel}#{anchor}"
                fixes.append((target, rel))
                return match.group(0).replace(raw, rel, 1)
            if len(hits) > 1:
                ambiguous.append((target, hits))
            else:
                missing.append(target)
            return match.group(0)

        out.append(LINK_RE.sub(repl, line))

    new_text = "".join(out)
    if fix and new_text != text:
        md.write_text(new_text, encoding="utf-8")
    return fixes, missing, ambiguous


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--fix", action="store_true", help="按唯一文件名补齐相对路径")
    parser.add_argument("--verbose", action="store_true", help="打印候选文件")
    args = parser.parse_args()

    files = iter_files()
    index = build_index(files)
    total_fixes = total_missing = total_amb = 0
    for md in iter_markdown():
        text = md.read_text(encoding="utf-8")
        fixes, missing, ambiguous = process(text, md, index, args.fix)
        rel = md.relative_to(ROOT)
        for old, new in fixes:
            total_fixes += 1
            print(f"{'FIX' if args.fix else 'CAN'} {rel}: {old} -> {new}")
        for target in missing:
            total_missing += 1
            print(f"MISS {rel}: {target}")
        for target, hits in ambiguous:
            total_amb += 1
            print(f"AMB  {rel}: {target} ({len(hits)} matches)")
            if args.verbose:
                for hit in hits:
                    print(f"       {hit.relative_to(ROOT)}")

    mode = "fixed" if args.fix else "fixable"
    print(
        f"\n{len(iter_markdown())} markdown files | {total_fixes} {mode} | "
        f"{total_missing} missing | {total_amb} ambiguous"
    )
    if args.fix:
        return 0 if total_missing == 0 else 1
    return 0 if (total_fixes + total_missing + total_amb) == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
