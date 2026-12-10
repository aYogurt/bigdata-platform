"""汇总裁判文书爬取目录中各法院 info.txt 的 finished_idx。

info.txt 是 Python 字典字面量。finished_idx 为已完成记录的最后下标（从 0 起）。
尚未开爬时 finished_idx 与 next_idx 都是 0，对应 0 条；已开爬时条数等于 next_idx
（即 finished_idx + 1）。
"""

import ast
import sys
from pathlib import Path

ROOTS = [
    Path(r"d:\Data\judgment-raw\2014_2_1_1865"),
    Path(r"d:\Data\judgment-raw\2014_2_1_3691"),
]


def parse_info(path: Path) -> dict:
    text = path.read_text(encoding="utf-8").strip()
    data = ast.literal_eval(text)
    if not isinstance(data, dict) or "finished_idx" not in data:
        raise ValueError("缺少 finished_idx")
    return data


def crawled_count(info: dict) -> int:
    finished = int(info["finished_idx"])
    next_idx = int(info.get("next_idx", 0))
    if next_idx <= 0 and finished <= 0:
        return 0
    if next_idx > 0:
        return next_idx
    return finished + 1


def dir_size(root: Path) -> int:
    total = 0
    for path in root.rglob("*"):
        if path.is_file():
            total += path.stat().st_size
    return total


def collect(root: Path) -> dict:
    rows = []
    errors = []
    for info_path in sorted(root.rglob("info.txt")):
        try:
            info = parse_info(info_path)
            finished = int(info["finished_idx"])
            next_idx = int(info.get("next_idx", 0))
            total_count = int(info.get("total_count", 0))
            court_id = info.get("court_id", info_path.parent.name)
            rows.append(
                {
                    "court_id": court_id,
                    "finished_idx": finished,
                    "next_idx": next_idx,
                    "total_count": total_count,
                    "crawled": crawled_count(info),
                    "path": info_path,
                }
            )
        except (OSError, SyntaxError, ValueError, TypeError) as exc:
            errors.append((info_path, str(exc)))
    return {"root": root, "rows": rows, "errors": errors, "bytes": dir_size(root)}


def fmt_bytes(n: int) -> str:
    value = float(n)
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if value < 1024 or unit == "TB":
            return f"{value:.2f} {unit}" if unit != "B" else f"{int(value)} B"
        value /= 1024
    return f"{n} B"


def print_root(result: dict) -> None:
    rows = result["rows"]
    finished_sum = sum(row["finished_idx"] for row in rows)
    crawled_sum = sum(row["crawled"] for row in rows)
    total_sum = sum(row["total_count"] for row in rows)
    started = [row for row in rows if row["crawled"] > 0]
    empty = len(rows) - len(started)
    mismatch = [
        row
        for row in rows
        if not (
            (row["next_idx"] == 0 and row["finished_idx"] == 0)
            or row["next_idx"] == row["finished_idx"] + 1
        )
    ]
    incomplete = sum(1 for row in rows if row["total_count"] > row["crawled"])

    print(f"目录: {result['root']}")
    print(f"  info.txt 数量: {len(rows)}")
    print(f"  解析失败: {len(result['errors'])}")
    print(f"  finished_idx 合计: {finished_sum}")
    print(f"  已开爬法院: {len(started)}    未开爬法院: {empty}")
    print(f"  已爬文书条数: {crawled_sum}")
    print(f"  total_count 合计: {total_sum}")
    print(f"  未爬完法院（total_count > 已爬条数）: {incomplete}")
    print(f"  finished_idx 与 next_idx 不一致: {len(mismatch)}")
    print(f"  目录体积: {fmt_bytes(result['bytes'])} ({result['bytes']} 字节)")
    if result["errors"]:
        print("  失败样例:")
        for path, message in result["errors"][:5]:
            print(f"    {path}: {message}")
    print()


def main() -> int:
    missing = [root for root in ROOTS if not root.is_dir()]
    if missing:
        for root in missing:
            print(f"目录不存在: {root}", file=sys.stderr)
        return 1

    results = [collect(root) for root in ROOTS]
    print("2014 年刑事案件爬取进度（按 info.txt 的 finished_idx）")
    print("已爬条数：未开爬记 0；已开爬记 next_idx（finished_idx 从 0 起，条数 = finished_idx + 1）")
    print()
    for result in results:
        print_root(result)

    all_rows = [row for result in results for row in result["rows"]]
    court_ids = [row["court_id"] for row in all_rows]
    unique_ids = set(court_ids)
    finished_sum = sum(row["finished_idx"] for row in all_rows)
    crawled_sum = sum(row["crawled"] for row in all_rows)
    total_sum = sum(row["total_count"] for row in all_rows)
    byte_sum = sum(result["bytes"] for result in results)

    print("汇总")
    print(f"  法院目录数: {len(all_rows)}")
    print(f"  法院编号去重: {len(unique_ids)}")
    print(f"  法院编号重叠: {len(court_ids) - len(unique_ids)}")
    print(f"  finished_idx 合计: {finished_sum}")
    print(f"  已爬文书条数: {crawled_sum}")
    print(f"  total_count 合计: {total_sum}")
    print(f"  尚未爬取条数（total_count - 已爬）: {total_sum - crawled_sum}")
    print(f"  原始数据体积: {fmt_bytes(byte_sum)} ({byte_sum} 字节)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
