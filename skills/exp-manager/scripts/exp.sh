#!/usr/bin/env bash
set -euo pipefail

info()    { echo "✔ $*"; }
error()   { echo "✖ $*" >&2; exit 1; }
today()   { date '+%Y-%m-%d'; }
exp_dir() { echo "exp-$1"; }

# ── 索引 ──

ensure_index() {
    [[ -f exp-index.md ]] && return
    cat > exp-index.md <<'EOF'
# 实验索引

| 名称 | 描述 | Git地址 | 状态 | 父实验 | 创建时间 | 总结 |
|------|------|---------|------|--------|----------|------|
EOF
    info "已创建 exp-index.md"
}

in_index()  { grep -q "^| $1 |" exp-index.md 2>/dev/null; }
is_active() { [[ -d "$(exp_dir "$1")" ]]; }
# worktree 的 .git 是文件（指向父仓库），独立 repo 的 .git 是目录
is_worktree() { local d="$(exp_dir "$1")"; [[ -f "$d/.git" ]]; }

add_to_index() {
    local name="$1" desc="$2" git="$3" status="$4" parent="${5:--}"
    printf '| %s | %s | %s | %s | %s | %s |  |\n' \
        "$name" "$desc" "$git" "$status" "$parent" "$(today)" >> exp-index.md
}

remove_from_index() { sed -i "/^| $1 |/d" exp-index.md; }

parse_field() {
    grep "^| $1 |" exp-index.md | awk -F'|' -v col="$2" '{
        gsub(/^ +| +$/, "", $(col+1)); print $(col+1)
    }'
}

# 更新索引行（可同时更新状态和 Git地址）
update_index() {
    local name="$1" new_status="$2" new_git="${3:-}"
    local desc git_addr parent created summary
    desc="$(parse_field "$name" 2)"
    git_addr="$(parse_field "$name" 3)"
    parent="$(parse_field "$name" 5)"
    created="$(parse_field "$name" 6)"
    summary="$(parse_field "$name" 7)"
    [[ -n "$new_git" ]] && git_addr="$new_git"
    remove_from_index "$name"
    printf '| %s | %s | %s | %s | %s | %s | %s |\n' \
        "$name" "$desc" "$git_addr" "$new_status" "$parent" "$created" "$summary" >> exp-index.md
}

# ── 目录结构 ──

setup_experiment_dirs() {
    local name="$1" dir="$(exp_dir "$name")" entry
    mkdir -p "$dir" "assets/$name" public
    ln -sfn ../public "$dir/public"
    ln -sfn "../assets/$name" "$dir/assets"
    local gi="$dir/.gitignore"
    touch "$gi"
    for entry in public assets; do
        grep -qxF "$entry" "$gi" 2>/dev/null || echo "$entry" >> "$gi"
    done
}

create_report() {
    local name="$1" desc="$2" report="assets/$name/report.md"
    [[ -f "$report" ]] && return
    mkdir -p "assets/$name"
    cat > "$report" <<EOF
# 实验报告: ${name}

> ${desc}

## 结论
EOF
}

# ── 辅助 ──

require_clean() {
    local dir="$1" label="$2"
    git -C "$dir" rev-parse HEAD >/dev/null 2>&1 || error "$label 没有提交记录"
    local changed
    changed="$(git -C "$dir" status --porcelain 2>/dev/null)"
    if [[ -n "$changed" ]]; then error "$label 有未提交的更改，请先提交"; fi
}

# 通过父仓库正确移除 worktree（fallback 到 rm -rf）
remove_worktree() {
    local name="$1"
    local dir="$(exp_dir "$name")"
    local parent parent_dir
    parent="$(parse_field "$name" 5)"
    parent_dir="$(exp_dir "$parent")"
    if [[ "$parent" != "-" ]] && [[ -d "$parent_dir" ]]; then
        git -C "$parent_dir" worktree remove "../$dir" 2>/dev/null || rm -rf "$dir"
    else
        rm -rf "$dir"
    fi
}

# ── 命令 ──

cmd_new() {
    local name="$1" desc="$2"
    local dir="$(exp_dir "$name")"

    ensure_index
    is_active "$name" && error "实验目录 $dir/ 已存在"
    in_index "$name" && error "实验 $name 已在索引中"

    mkdir -p "$dir"
    git init "$dir" >/dev/null 2>&1
    setup_experiment_dirs "$name"
    create_report "$name" "$desc"
    add_to_index "$name" "$desc" "-" "活跃"

    git -C "$dir" add -A
    git -C "$dir" commit -m "初始化实验: $name" >/dev/null 2>&1

    info "实验 $name 创建成功"
    echo "  目录: $dir/"
    echo "  报告: assets/$name/report.md"
}

cmd_branch() {
    local parent="$1" name="$2" desc="$3"
    local parent_dir="$(exp_dir "$parent")" dir="$(exp_dir "$name")"
    local branch="exp-$name"

    ensure_index
    is_active "$parent" || error "父实验 $parent 不存在或不活跃"
    in_index "$name" && error "实验 $name 已在索引中"
    is_active "$name" && error "实验目录 $dir/ 已存在"

    require_clean "$parent_dir" "父实验 $parent"
    git -C "$parent_dir" worktree add -b "$branch" "../$dir" HEAD 2>&1 \
        || error "无法从 $parent 创建 worktree 分支 $name"

    setup_experiment_dirs "$name"
    create_report "$name" "$desc"
    add_to_index "$name" "$desc" "worktree:$(exp_dir "$parent")" "活跃" "$parent"

    info "分支实验 $name 创建成功（基于 $parent）"
}

cmd_pack() {
    local name="$1"
    local dir="$(exp_dir "$name")"

    ensure_index
    if ! is_active "$name"; then
        in_index "$name" && { echo "⚠ 实验 $name 已归档" >&2; return; }
        error "实验 $name 不存在"
    fi
    require_clean "$dir" "实验 $name"

    local parent
    parent="$(parse_field "$name" 5)"

    if [[ "$parent" != "-" ]]; then
        # worktree: 移除目录，分支保留在父实验 repo
        remove_worktree "$name"
        update_index "$name" "已归档"
        info "实验 $name 已归档（分支保留在 $parent）"
    else
        # 独立实验: 必须有 remote 且 push
        local remote_url
        remote_url="$(git -C "$dir" remote get-url origin 2>/dev/null || true)"
        if [[ -z "$remote_url" ]]; then
            error "独立实验 $name 没有远程仓库，pack 后无法恢复。请先: git remote add origin <url> && git push -u origin HEAD"
        fi
        git -C "$dir" push origin HEAD >/dev/null 2>&1 || error "push 到 $remote_url 失败"
        rm -rf "$dir"
        update_index "$name" "已归档" "$remote_url"
        info "实验 $name 已归档（已推送到 $remote_url）"
    fi
}

cmd_unpack() {
    local name="$1"
    local dir="$(exp_dir "$name")"

    ensure_index
    in_index "$name" || error "实验 $name 不在索引中"
    is_active "$name" && error "实验 $name 已是活跃状态"

    local parent
    parent="$(parse_field "$name" 5)"

    if [[ "$parent" != "-" ]]; then
        # worktree: 从父实验恢复
        local parent_dir="$(exp_dir "$parent")"
        is_active "$parent" || error "父实验 $parent 未激活，请先 unpack $parent"
        git -C "$parent_dir" worktree add "../$dir" "exp-$name" 2>&1 \
            || error "无法从 $parent 恢复分支 $name"
    else
        # 独立实验: 从远程 clone
        local git_addr
        git_addr="$(parse_field "$name" 3)"
        [[ "$git_addr" != "-" ]] || error "实验 $name 没有远程地址，无法恢复"
        git clone "$git_addr" "$dir" >/dev/null 2>&1 \
            || error "从 $git_addr clone 失败"
    fi

    setup_experiment_dirs "$name"
    update_index "$name" "活跃"
    info "实验 $name 已恢复"
}

cmd_delete() {
    local name="$1"
    local dir="$(exp_dir "$name")"

    ensure_index
    is_active "$name" || in_index "$name" || error "实验 $name 不存在"

    if is_active "$name"; then
        if is_worktree "$name"; then
            local parent parent_dir
            parent="$(parse_field "$name" 5)"
            parent_dir="$(exp_dir "$parent")"
            remove_worktree "$name"
            # 删除父 repo 中的分支
            if [[ "$parent" != "-" ]] && [[ -d "$parent_dir" ]]; then
                git -C "$parent_dir" branch -D "exp-$name" 2>/dev/null || true
            fi
        else
            rm -rf "$dir"
        fi
    fi

    in_index "$name" && remove_from_index "$name"
    [[ -d "assets/$name" ]] && rm -rf "assets/$name"
    info "实验 $name 已彻底删除"
}

cmd_help() {
    cat <<'EOF'
实验管理工具

用法: bash scripts/exp.sh <命令> [参数...]

命令:
  new <名称> <描述>              创建独立实验（git init）
  branch <父实验> <名称> <描述>  基于父实验创建分支（git worktree）
  pack <名称>                    归档（移除目录；独立实验需先 push 到远程）
  unpack <名称>                  恢复（worktree 从父实验恢复，独立从远程 clone）
  delete <名称>                  彻底删除（目录 + 索引 + assets + 分支）
  help                           显示帮助

实验类型:
  独立实验  - new 创建，pack 需有远程仓库
  分支实验  - branch 创建，依赖父实验

目录结构:
  ├── exp-index.md         实验索引
  ├── public/              共享数据
  ├── assets/[name]/       实验产出（report.md）
  └── exp-[name]/          实验目录
      ├── public  -> ../public
      └── assets  -> ../assets/[name]
EOF
}

# ── 入口 ──

main() {
    local cmd="${1:-help}"; shift || true
    case "$cmd" in
        new)    [[ $# -lt 2 ]] && error "用法: exp.sh new <名称> <描述>";             cmd_new "$1" "$2" ;;
        branch) [[ $# -lt 3 ]] && error "用法: exp.sh branch <父实验> <名称> <描述>"; cmd_branch "$1" "$2" "$3" ;;
        pack)   [[ $# -lt 1 ]] && error "用法: exp.sh pack <名称>";                   cmd_pack "$1" ;;
        unpack) [[ $# -lt 1 ]] && error "用法: exp.sh unpack <名称>";                 cmd_unpack "$1" ;;
        delete) [[ $# -lt 1 ]] && error "用法: exp.sh delete <名称>";                 cmd_delete "$1" ;;
        help|--help|-h) cmd_help ;;
        *) error "未知命令: $cmd，运行 'exp.sh help' 查看帮助" ;;
    esac
}

main "$@"
