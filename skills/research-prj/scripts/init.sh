#!/usr/bin/env bash
# init.sh — 为预研课题创建标准化的目录结构和文件
#
# 用法: bash init.sh <课题名称> <课题描述>
# 在当前目录下创建完整的项目骨架

set -euo pipefail

PROJECT_NAME="${1:?用法: init.sh <课题名称> <课题描述>}"
PROJECT_DESC="${2:?用法: init.sh <课题名称> <课题描述>}"

SKILL_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TODAY=$(date '+%Y-%m-%d')

info() { echo "  ✔ $*"; }

echo "初始化预研项目: $PROJECT_NAME"
echo "描述: $PROJECT_DESC"
echo ""

# ── 目录结构 ──

mkdir -p public
mkdir -p assets
mkdir -p wiki/{raw/{articles,papers,transcripts,assets},entities,concepts,comparisons,queries,media}
info "目录结构已创建"

# ── AGENTS.md ──

cat > AGENTS.md <<EOF
这是一个长期预研课题的项目根目录

# 概念解释

- 实验：可能的技术路径，可大可小。子目录形式存在, git仓库或git worktree
- 外部项目：与当前课题相关的，其它人开发的项目
- 项目Wiki：记录论文/深度研究/学科知识/市场需求/账号信息/服务器信息/邮件/工作日记等

# 项目结构

\`\`\`
- exp-[xxx]        # 实验目录，git管理
  - public         # 软链接到../public
  - assets         # 软链接到../assets/[xxx]
  - tmp
- exp-index.md     # 实验索引，记录所有实验的名称、git地址等信息
- public           # 公共实验数据（如测试集）
- assets           # 实验产生的数据（如生成的权重文件/生成的图片），定期备份到云盘
  - [xxx]          # 某实验特定目录
    - report.md    # 实验报告
- wiki             # 项目Wiki（Obsidian vault）
  - SCHEMA.md      # Wiki结构规范
  - index.md       # 内容目录
  - log.md         # 操作日志
  - work-log.md    # 工作日志（由 /end-day 命令自动追加）
  - raw/           # 原始资料（不可变）
  - entities/      # 实体页
  - concepts/      # 概念页
  - comparisons/   # 对比分析页
  - queries/       # 查询结果页
\`\`\`

# Python环境

使用uv project管理python依赖

使用uv run执行python脚本
EOF
info "AGENTS.md"

# ── exp-index.md ──

cat > exp-index.md <<'EOF'
# 实验索引

| 名称 | 描述 | Git地址 | 状态 | 父实验 | 创建时间 |
|------|------|---------|------|--------|----------|
EOF
info "exp-index.md"

# ── wiki/SCHEMA.md ──

cat > wiki/SCHEMA.md <<SCHEMAEOF
# Wiki Schema

## Domain
${PROJECT_DESC}

## Conventions
- File names: lowercase, hyphens, no spaces (e.g., \`color-transfer-overview.md\`)
- Every wiki page starts with YAML frontmatter
- Use \`[[wikilinks]]\` to link between pages (minimum 2 outbound links per page)
- When updating a page, always bump the \`updated\` date
- Every new page must be added to \`index.md\` under the correct section
- Every action must be appended to \`log.md\`

## Frontmatter
\`\`\`yaml
---
title: Page Title
created: YYYY-MM-DD
updated: YYYY-MM-DD
type: entity | concept | comparison | query | journal
tags: [from taxonomy below]
sources: [raw/articles/source-name.md]
---
\`\`\`

## Tag Taxonomy
- TODO: 根据课题领域定义标签分类
- Meta: overview, comparison, survey, patent, work-log, journal, library, meta, tool, server

## Page Thresholds
- **Create a page** when a concept appears in 2+ sources OR is central to one source
- **Add to existing page** when a source mentions something already covered
- **Split a page** when it exceeds ~200 lines

## Update Policy
When new information conflicts with existing content:
1. Check dates — newer sources generally supersede
2. Note both positions with dates and sources
3. Mark contradiction in frontmatter
SCHEMAEOF
info "wiki/SCHEMA.md（标签分类法需要根据课题定制）"

# ── wiki/index.md ──

cat > wiki/index.md <<EOF
# Wiki Index

> Content catalog. Every wiki page listed under its type with a one-line summary.
> Read this first to find relevant pages for any query.
> Last updated: ${TODAY} | Total pages: 0

## Entities

## Concepts

## Comparisons

## Queries

## Journal

- [[work-log]] — 按日记录的项目工作日志（由 /end-day 命令自动追加）

## Raw Sources
EOF
info "wiki/index.md"

# ── wiki/log.md ──

cat > wiki/log.md <<EOF
# Wiki Log

> Chronological record of all wiki actions. Append-only.

## ${TODAY} create | Wiki initialized
- Domain: ${PROJECT_DESC}
- Structure created with SCHEMA.md, index.md, log.md
EOF
info "wiki/log.md"

# ── wiki/work-log.md ──

cat > wiki/work-log.md <<EOF
---
title: 工作日志
created: ${TODAY}
updated: ${TODAY}
type: journal
tags: [meta, work-log]
---

# 工作日志

> 按日记录的项目工作日志，由 \`/end-day\` 命令自动生成并追加。
> 每条日志聚焦：做了什么、关键转折、困难/瓶颈、结果/产出。
EOF
info "wiki/work-log.md"

# ── backup.sh ──

cat > backup.sh <<'BACKUPEOF'
#!/bin/bash
BACKUP_DIR="/mnt/f/__PROJECT_NAME__"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if ! mountpoint -q /mnt/f; then
    echo "正在挂载 F: 到 /mnt/f ..."
    sudo mount -t drvfs F: /mnt/f || { echo "挂载失败"; exit 1; }
fi

mkdir -p "$BACKUP_DIR"

EXCLUDE_ARGS=""
while IFS= read -r -d '' gitignore; do
    EXCLUDE_ARGS="$EXCLUDE_ARGS --exclude-from=$gitignore"
done < <(find "$SCRIPT_DIR" -name .gitignore -print0)

rsync -rlD --no-perms --no-owner --no-group --delete $EXCLUDE_ARGS "$SCRIPT_DIR/" "$BACKUP_DIR/"
echo "备份完成：$SCRIPT_DIR -> $BACKUP_DIR"
sudo umount /mnt/f
BACKUPEOF

sed -i "s|__PROJECT_NAME__|${PROJECT_NAME}|g" backup.sh
chmod +x backup.sh
info "backup.sh（目标: /mnt/f/${PROJECT_NAME}，请根据实际环境修改）"

# ── .gitignore ──

cat > .gitignore <<'GIIGNOREEOF'
*.pyc
__pycache__/
assets
GIIGNOREEOF
info ".gitignore"

# ── README.md ──

if [[ -f "${SKILL_DIR}/assets/README.template.md" ]]; then
    cp "${SKILL_DIR}/assets/README.template.md" README.md
    sed -i "s|__PROJECT_NAME__|${PROJECT_NAME}|g" README.md
    sed -i "s|__PROJECT_DESC__|${PROJECT_DESC}|g" README.md
else
    cat > README.md <<EOF
# ${PROJECT_NAME}

${PROJECT_DESC}
EOF
fi
info "README.md"

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "项目骨架已创建。接下来需要："
echo "  1. 定制 wiki/SCHEMA.md 的标签分类法"
echo "  2. 确认 backup.sh 的备份路径"
echo "  3. 创建 /end-day 命令（如果使用 OpenCode/Claude）"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
