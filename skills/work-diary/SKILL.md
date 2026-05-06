---
name: work-diary
description: 从 OpenCode session 数据生成项目工作日志。当用户要求写日志、总结会话、回顾进展、daily log 时触发
---

# 工作日志生成

基于 OpenCode 的 session 对话数据，生成项目工作日志。

## 流程

### 第一步：理解项目

读取项目根目录的 `AGENTS.md`（或 `README.md`），理解项目的结构、模块划分、子项目关系。**这决定日志的分类维度**——日志的话题分组应与项目自身的结构一致，而非硬编码。

### 第二步：提取 Session 数据

调用 `{本SKILL所在目录}/scripts/extract.sh` 提取数据：

```bash
bash scripts/extract.sh <项目绝对路径> --from <日期> [--to <日期>] --layer 3
```

- `--from`：起始日期，支持 `YYYY-MM-DD`、`today`、`yesterday`
- `--to`：结束日期，默认与 `--from` 相同（单天）。可指定范围，如 `--from 2026-04-20 --to 2026-04-25`
- `--layer`：信息层级，建议固定用 3（三层全取）

输出为 JSON 数组，每个元素包含：

```json
{
  "id": "session id",
  "title": "session 标题（通常是用户意图的自然摘要）",
  "parent_id": null,
  "created": "2026-04-25 17:30:26",
  "directory": "/home/user/project",
  "msg_count": 9,
  "files": ["path/to/file1", "path/to/file2"],
  "messages": [
    {"role": "user", "text": "创建 exp.sh 实验管理脚本..."},
    {"role": "assistant", "text": "The user wants me to implement..."}
  ]
}
```

说明：
- `parent_id IS NULL`：已过滤子 agent session，只保留用户直接创建的 session
- `files`：该 session 中工具调用涉及的文件路径（最多 10 个）
- `messages`：每条消息截断前 50 字符，包含所有消息

### 第三步：生成日志

#### 识别话题，合并相关 session

根据第一步对项目结构的理解，将 session 按话题分组。同一话题下跨时间的多个 session **合并为一条**，体现演进过程而非逐条罗列。

#### 每条日志聚焦四件事

1. **做了什么**：用 1 个动词开头（设计/实现/调试/重构/搭建/讨论/配置/部署...）
2. **关键转折**：方向有变化时一句话点明"从 A 到 B"
3. **困难/瓶颈**：卡住的地方、反复试错的问题、未解决的阻塞点（如有）
4. **结果/产出**：当前状态（完成/进行中/待验证），关键产出物

#### 区分信号与噪音

- **信号**：创建/修改了项目文件、做出了架构决策、解决了阻塞问题
- **噪音**：ping 测试、空 session、调试中的多次试错（除非试错本身是关键发现）

#### 输出格式

```
## YYYY-MM-DD 工作日志 — <课题名>

1. 【<话题>】<1句话：做了什么 + 关键转折 + 结果>
2. 【<话题>】...
3. ...

（如有困难/瓶颈，在相关条目中补充）
```

- 总条数控制在 3-5 条
- 只输出到对话，不自动写文件
