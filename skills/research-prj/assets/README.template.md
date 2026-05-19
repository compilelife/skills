# __PROJECT_NAME__

> __PROJECT_DESC__

## 项目结构

```
├── AGENTS.md          项目规范（目录结构、概念、环境）
├── exp-index.md       实验索引（全局视角）
├── public/            公共数据（测试集等，通过软链接共享给各实验）
├── assets/            实验产出（生成的文件、模型等，定期备份云盘）
├── assets/            实验产出（生成的文件、模型等，定期备份云盘）
├── wiki/              知识库（Obsidian vault，可用 Obsidian 直接打开）
├── exp-[name]/        实验目录（独立 git 仓库或 worktree）
│   ├── public -> ../public
│   └── assets -> ../assets/[name]
├── backup.sh          备份脚本
└── README.md          本文件
```

## 核心概念

- **实验**：一条技术路径的探索。每个实验是独立 git 仓库或从父实验创建的 worktree 分支
- **Wiki**：持续积累的知识库。原始资料不可变，wiki 页面可增删改，通过 `[[wikilinks]]` 交叉引用

## 日常使用

### 创建新实验

```
bash ~/.agents/skills/exp-manager/scripts/exp.sh new <名称> "<描述>"
```

### 归档/恢复实验

```
bash ~/.agents/skills/exp-manager/scripts/exp.sh pack <名称>    # 归档
bash ~/.agents/skills/exp-manager/scripts/exp.sh unpack <名称>  # 恢复
```

### 收工

使用 `/end-day` 命令自动生成工作日志并执行备份。

### 知识库操作

- 添加新知识 → 直接在 wiki/concepts/ 或 wiki/entities/ 创建 markdown 页面，更新 index.md
- 摄入论文/文章 → 放入 wiki/raw/，然后在 wiki 页面中引用
- 查询知识 → 阅读 wiki/index.md 找到相关页面

## Python 环境

```bash
uv run python <脚本>
```
