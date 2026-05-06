---
name: exp-manager
description: 用于预研项目的实验管理。在需要对预研项目的进行以下动作时触发：新建实验、创建分支实验、归档实验、删除实验、了解都做过什么实验（技术路径）、了解实验状态
---

# 概念解释

实验，也叫作技术方向、技术路径，是预研时的一次想法验证、一个技术方向的探索

每个实验是一个独立的 git 仓库（`git init`），或者是从另一个实验创建的 git 分支（`git worktree`）

实验索引：实验索引是一个 markdown 文件，记录都做过什么实验。记录的信息有实验名称、描述、Git地址、状态

# 目录关系

```
- 项目根目录（普通目录，不需要是 git 仓库）
  - exp-index.md              实验索引
  - public/                   公共实验数据（如测试集）
  - assets/                   实验产生的数据（如生成的权重文件/生成的图片）
    - [name]/
      - report.md             实验报告
  - exp-[name]/               实验目录（独立 git 仓库 或 worktree）
    - public -> ../public
    - assets -> ../assets/[name]
```

# 实验的状态

判断实验是否存在过的唯一证据 —— 查看实验索引

- 活跃：实验目录 `exp-[name]/` 存在
- 已归档：索引有记录，目录已删除，可恢复
- 已删除：索引和目录都不存在，完全丢弃

# 实验之间的关系

## 独立实验

```
exp-foo    # git init 创建，独立 git 仓库
```

## 分支实验

```
exp-foo    # 主实验（独立 git 仓库）
exp-bar    # git worktree of exp-foo，共享 git 对象
```

# 实验管理

所有操作通过 `bash scripts/exp.sh <命令> [参数...]` 调用

前置条件：必须在项目根目录下执行

## 命令参考

| 命令 | 用法 | 说明 |
|------|------|------|
| new | `new <名称> <描述>` | 创建独立实验（git init） |
| branch | `branch <父实验> <名称> <描述>` | 基于父实验创建 worktree 分支 |
| pack | `pack <名称>` | 归档 |
| unpack | `unpack <名称>` | 恢复|
| delete | `delete <名称>` | 彻底删除（目录 + 索引 + assets + 分支） |

## 交互规范

### 未提交更改处理（pack / branch 失败时）

当 `pack` 或 `branch` 因未提交更改失败时：

1. 查看改动内容：
   - `git -C exp-<name> status`
   - `git -C exp-<name> diff`（已跟踪文件的改动）
2. 根据改动内容自动生成 commit message
3. 向用户展示改动摘要和建议的 commit message，确认是否提交
4. 用户确认后执行提交：
   ```bash
   git -C exp-<name> add -A
   git -C exp-<name> commit -m "<message>"
   ```
5. 重新执行原命令（pack / branch）

### 删除确认（delete）

`delete` 命令直接执行删除，脚本无交互确认。**调用前必须与用户确认**，告知将删除的内容：目录、索引记录、assets、分支。
