#!/usr/bin/env bash
# extract.sh - 从 OpenCode SQLite 数据库提取 session 数据，输出 JSON
#
# 用法:
#   bash extract.sh <项目路径> [--from YYYY-MM-DD|today|yesterday] [--to YYYY-MM-DD] [--layer 1|2|3]
#
# 示例:
#   bash extract.sh /home/cy/color --from today
#   bash extract.sh /home/cy/color --from 2026-04-25 --to 2026-04-25 --layer 3
#   bash extract.sh /home/cy/color --from yesterday --layer 1

set -euo pipefail

DB="${OPENCODE_DB:-$HOME/.local/share/opencode/opencode.db}"

# ── 参数解析 ──

PROJECT_PATH=""
FROM_DATE=""
TO_DATE=""
LAYER=1

while [[ $# -gt 0 ]]; do
    case "$1" in
        --from)   FROM_DATE="$2"; shift 2 ;;
        --to)     TO_DATE="$2"; shift 2 ;;
        --layer)  LAYER="$2"; shift 2 ;;
        --db)     DB="$2"; shift 2 ;;
        -h|--help)
            echo "用法: bash extract.sh <项目路径> [--from YYYY-MM-DD|today|yesterday] [--to YYYY-MM-DD] [--layer 1|2|3]"
            echo ""
            echo "  --from   起始日期 (默认: today)"
            echo "  --to     结束日期 (默认: 与 --from 相同，即单天)"
            echo "  --layer  信息层级: 1=元信息, 2=+文件路径, 3=+消息原文 (默认: 1)"
            echo "  --db     数据库路径 (默认: ~/.local/share/opencode/opencode.db)"
            exit 0 ;;
        *)
            PROJECT_PATH="$1"; shift ;;
    esac
done

[[ -z "$PROJECT_PATH" ]] && { echo "错误: 请提供项目路径" >&2; exit 1; }
[[ ! -f "$DB" ]] && { echo "错误: 数据库不存在: $DB" >&2; exit 1; }

# ── 日期转换 ──

resolve_date() {
    local input="$1"
    case "$input" in
        today)     date -u '+%Y-%m-%d' ;;
        yesterday) date -u -d 'yesterday' '+%Y-%m-%d' ;;
        *)         echo "$input" ;;
    esac
}

[[ -z "$FROM_DATE" ]] && FROM_DATE="today"
FROM_DATE=$(resolve_date "$FROM_DATE")
[[ -z "$TO_DATE" ]] && TO_DATE="$FROM_DATE"
TO_DATE=$(resolve_date "$TO_DATE")

# 转为 CST (UTC+8) 当天 00:00 的 UTC 时间戳（毫秒）
to_ms() {
    # 输入: YYYY-MM-DD，视为 CST 日期
    # CST 00:00 = UTC 前一天 16:00
    local date_str="$1"
    local utc_ts
    utc_ts=$(TZ=Asia/Shanghai date -d "${date_str} 00:00:00" +%s)
    echo "$((utc_ts * 1000))"
}

FROM_MS=$(to_ms "$FROM_DATE")
# TO 的结束时间 = TO日期的下一天 00:00（不含）
local_to_ms_exclusive() {
    local date_str="$1"
    local next_day
    next_day=$(date -u -d "${date_str} + 1 day" '+%Y-%m-%d')
    to_ms "$next_day"
}
TO_MS=$(local_to_ms_exclusive "$TO_DATE")

# ── 查询 project_id ──

PROJECT_ID=$(sqlite3 "$DB" "SELECT id FROM project WHERE worktree = '$PROJECT_PATH';")
if [[ -z "$PROJECT_ID" ]]; then
    # 尝试去掉末尾斜杠
    PROJECT_PATH="${PROJECT_PATH%/}"
    PROJECT_ID=$(sqlite3 "$DB" "SELECT id FROM project WHERE worktree = '$PROJECT_PATH';")
fi
[[ -z "$PROJECT_ID" ]] && { echo "错误: 未找到项目 '$PROJECT_PATH' 的记录" >&2; exit 1; }

# ── 构建通用 WHERE 条件 ──
# OpenCode 可能将 session 归到 global 项目（worktree='/'），但 directory 指向项目路径。
# 因此同时匹配 project_id 和 directory。

WHERE_PROJECT="(s.project_id = '$PROJECT_ID' OR s.directory = '$PROJECT_PATH' OR s.directory LIKE '$PROJECT_PATH/%')"

# ── Layer 1: Session 元信息 ──

extract_layer1() {
    sqlite3 -json "$DB" "
    SELECT
        s.id,
        s.title,
        s.parent_id,
        datetime(s.time_created / 1000, 'unixepoch', '+8 hours') AS created,
        s.directory,
        (SELECT COUNT(*) FROM message m WHERE m.session_id = s.id) AS msg_count
    FROM session s
    WHERE $WHERE_PROJECT
      AND s.parent_id IS NULL
      AND s.time_created >= $FROM_MS
      AND s.time_created < $TO_MS
    ORDER BY s.time_created ASC;"
}

# ── Layer 2: 文件操作线索 ──

extract_layer2() {
    # 为每个 session 聚合涉及到的文件路径（来自工具调用的 filePath 参数）
    # 输出 JSON 数组: [{session_id, files: [...]}]
    python3 << PYEOF
import sqlite3, json

db = sqlite3.connect("$DB")

sessions = db.execute("""
    SELECT s.id FROM session s
    WHERE $WHERE_PROJECT
      AND s.parent_id IS NULL
      AND s.time_created >= $FROM_MS
      AND s.time_created < $TO_MS
    ORDER BY s.time_created ASC
""").fetchall()

results = []
for (sid,) in sessions:
    parts = db.execute("""
        SELECT data FROM part
        WHERE session_id = ? AND data LIKE '%"filePath"%'
    """, (sid,)).fetchall()

    files = []
    seen = set()
    for (data_json,) in parts:
        try:
            d = json.loads(data_json)
            fp = d.get("state", {}).get("input", {}).get("filePath", "")
            if fp and fp not in seen and len(seen) < 10:
                seen.add(fp)
                files.append(fp)
        except:
            pass
    results.append({"session_id": sid, "files": files})

print(json.dumps(results, ensure_ascii=False))
db.close()
PYEOF
}

# ── Layer 3: 消息原文截断 ──

extract_layer3() {
    # 为每个 session 提取所有 text 类型 part，截断前 50 字符
    # 输出 JSON 数组: [{session_id, messages: [{role, text}]}]
    python3 << PYEOF
import sqlite3, json

db = sqlite3.connect("$DB")

sessions = db.execute("""
    SELECT s.id FROM session s
    WHERE $WHERE_PROJECT
      AND s.parent_id IS NULL
      AND s.time_created >= $FROM_MS
      AND s.time_created < $TO_MS
    ORDER BY s.time_created ASC
""").fetchall()

results = []
for (sid,) in sessions:
    # 获取该 session 的所有 part + 对应 message 的 role
    rows = db.execute("""
        SELECT p.data, m.data as msg_data
        FROM part p
        JOIN message m ON p.message_id = m.id
        WHERE p.session_id = ?
        ORDER BY p.time_created ASC
    """, (sid,)).fetchall()

    messages = []
    for (part_data, msg_data) in rows:
        try:
            pd = json.loads(part_data)
            md = json.loads(msg_data)
            if pd.get("type") != "text":
                continue
            text = pd.get("text", "")[:50]
            # 清理控制字符（换行、制表符等），避免破坏 JSON
            text = text.replace("\n", " ").replace("\r", " ").replace("\t", " ")
            if not text.strip():
                continue
            role = md.get("role", "")
            messages.append({"role": role, "text": text})
        except:
            pass
    results.append({"session_id": sid, "messages": messages})

print(json.dumps(results, ensure_ascii=False))
db.close()
PYEOF
}

# ── 合并输出 ──

# Layer 1 总是取
L1_JSON=$(extract_layer1)

if [[ "$LAYER" -eq 1 ]]; then
    echo "$L1_JSON"
    exit 0
fi

# Layer 2+: 合并到 Layer 1，通过文件传递 JSON 避免特殊字符问题
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

echo "$L1_JSON" > "$TMPDIR/l1.json"

if [[ "$LAYER" -ge 2 ]]; then
    extract_layer2 > "$TMPDIR/l2.json"
else
    echo '[]' > "$TMPDIR/l2.json"
fi

if [[ "$LAYER" -ge 3 ]]; then
    extract_layer3 > "$TMPDIR/l3.json"
else
    echo '[]' > "$TMPDIR/l3.json"
fi

python3 << PYEOF
import json

with open("$TMPDIR/l1.json") as f: l1 = json.load(f)
with open("$TMPDIR/l2.json") as f: l2 = json.load(f)
with open("$TMPDIR/l3.json") as f: l3 = json.load(f)

l1_map = {s["id"]: s for s in l1}

if l2:
    l2_map = {s["session_id"]: s for s in l2}
    for sid, s in l1_map.items():
        s["files"] = l2_map[sid]["files"] if sid in l2_map else []

if l3:
    l3_map = {s["session_id"]: s for s in l3}
    for sid, s in l1_map.items():
        s["messages"] = l3_map[sid]["messages"] if sid in l3_map else []

print(json.dumps(list(l1_map.values()), ensure_ascii=False, indent=2))
PYEOF
