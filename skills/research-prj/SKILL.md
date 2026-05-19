---
name: research-prj
description: "预研课题项目初始化与结构转换。当用户要在新目录开始一个预研项目、想把现有项目转为预研项目管理结构、或说"初始化项目""转成预研结构""建项目骨架"时触发。也适用于：用户刚创建了一个新目录想开始探索性研究、想把散乱的项目文件整理为实验+wiki的结构、把现有代码纳入实验管理体系。"
---

# 预研课题项目管理

本技能为长期预研课题建立标准化的工程管理结构。参考 color（追色）项目的成熟实践，将项目组织为「实验 + 知识库 + 日志」三位一体。

核心思路：预研项目的本质是**探索多条不确定的技术路径**，每条路径是一个实验，知识需要持续积累和交叉引用。

## 依赖

本技能依赖以下全局技能，确保它们已安装：
- `exp-manager` — 实验生命周期管理（new/branch/pack/unpack/delete）
- `llm-wiki` — 知识库构建与维护
- `work-diary` — 工作日志生成

## 工作流

### 第零步：判断当前状态

检查当前工作目录的内容：

1. **空目录**（仅有 .git 或完全为空）→ 执行「初始化」（第一步）
2. **非空目录**（有 src/、代码文件、笔记等）→ 执行「转换」（第二步）

### 第一步：初始化（空目录）

用 `bash {SKILL_DIR}/scripts/init.sh <课题名称> <课题描述>` 创建基础结构。

脚本会创建：

```
项目目录/
├── AGENTS.md              项目规范（描述结构、概念、环境）
├── exp-index.md           实验索引
├── public/                公共实验数据
├── assets/                实验产出（定期备份云盘）
├── wiki/                  知识库（Obsidian vault）
│   ├── SCHEMA.md          领域定义、标签分类法
│   ├── index.md           内容目录
│   ├── log.md             操作日志
│   ├── work-log.md        工作日志
│   ├── raw/               原始资料（不可变）
│   ├── entities/          实体页
│   ├── concepts/          概念页
│   ├── comparisons/       对比分析页
│   └── queries/           查询结果页
├── backup.sh              备份脚本
└── README.md              使用指南
```

脚本完成后，还需要手动完成：

1. **定制 wiki/SCHEMA.md** — 根据课题领域填写 `Domain`、`Tag Taxonomy`。询问用户课题涉及哪些技术方向，生成合适的标签分类
2. **定制 backup.sh** — 确认备份目标路径（默认 `/mnt/f/<项目名>`）
3. **创建 /end-day 命令** — 如果使用 OpenCode/Claude，在 `.claude/commands/end-day.md` 或 `.opencode/commands/end-day.md` 创建收工命令（调用 work-diary 生成日志 + 执行备份）
4. **创建 .gitignore** — 排除 assets、.sisyphus 等

向用户解释每个部分的用途，让用户理解这套体系的运作方式。

### 第二步：转换（非空目录）

转换比初始化复杂，需要分析现有内容并合理归类。

#### 2.1 分析现有结构

扫描目录，将内容分为四类：

| 类别 | 典型内容 | 目标位置 |
|------|---------|---------|
| **实验代码+配置** | src/、lib/、scripts/、*.py、pyproject.toml、package.json、.env、测试代码 | `exp-[name]/` |
| **项目文档** | README、笔记、技术文档、目标说明 | `wiki/concepts/` 或 `wiki/entities/` |
| **账号/配置** | 含密码、URL、服务器信息的文件 | `wiki/entities/` |
| **原始资料** | 论文PDF、专利、参考文章 | `wiki/raw/` |
| **构建产物** | dist/、node_modules/、__pycache__/ | .gitignore |

#### 2.2 提出转换方案

向用户展示分析结果和转换方案，例如：

```
当前目录内容分析：
- src/ → 代码目录，含工具脚本和VL评估代码
- vl-capability/ → 测试框架
- refer/ → 参考资料 + 笔记
- CLAUDE.md → 项目说明

建议转换方案：
1. src/ + vl-capability/ → 合并为 exp-qwenvl（VL模型构图评估实验）
2. pyproject.toml → 一并移入 exp-qwenvl（与代码同属一个实验）
3. refer/下的笔记 → 迁移到 wiki/（按内容拆分为 entity/concept 页）
4. CLAUDE.md 内容 → 合并到 AGENTS.md
5. refer/diary.md → 迁移到 wiki/work-log.md

是否执行？
```

等待用户确认后再操作。

#### 2.3 执行转换

按以下顺序执行（前面的步骤是后面步骤的前置条件）：

1. **先创建基础结构** — 调用 `init.sh` 创建 wiki/、public/、assets/ 等
2. **创建实验** — 用 `exp-manager` 的 `exp.sh new` 创建实验目录，将对应代码移入
3. **迁移文档到 wiki** — 将笔记、文档按内容性质写入 wiki/entities/ 或 wiki/concepts/，更新 wiki/index.md 和 wiki/log.md
4. **迁移日志** — 如果有日记/工作记录，合并到 wiki/work-log.md
5. **更新 .gitignore** — 添加新的排除规则
6. **清理原文件** — 删除已迁移的原始文件

每一步完成后向用户汇报进展。

#### 2.4 特殊情况处理

- **多个独立代码目录** → 每个创建为独立实验（如 src/ → exp-method-a，原型代码/ → exp-prototype）
- **代码和笔记混合的目录** → 代码进实验，笔记进 wiki，无法归类的放 wiki/raw/
- **已有 .git 仓库** → 根目录不需要 git 管理，各实验目录内部各自 git init
- **用户想保留原始目录** → 可以用软链接或直接跳过该目录的迁移

## README.md 模板

初始化时从 `{SKILL_DIR}/assets/README.template.md` 复制 README.md 到项目根目录。转换时同样创建，但需根据项目实际情况定制。

## 注意事项

- 转换前不需要 git commit——但提醒用户转换后应尽快 commit
- wiki/ 下的 SCHEMA.md 标签分类法需要和用户讨论确定，不要猜测——这决定了整个知识库的组织方式
- 实验名称要有意义（如 exp-qwenvl、exp-diffusion），不要用 exp-1、exp-test 这种无意义名称
- backup.sh 中的备份路径需要根据用户实际环境修改
