# 函数符号恢复

从函数内部特征和交叉引用推断函数的功能和命名。

## 步骤

### 1. 分析函数内部特征

用 `ida-pro-mcp_decompile` 反编译目标函数，寻找：

- **字符串常量**：函数中使用的字符串可能直接揭示用途。用 `ida-pro-mcp_analyze_function` 获取函数引用的所有字符串
- **数值常量 / Magic Numbers**：
  - MD5：`0x67452301`, `0xEFCDAB89`, `0x98BADCFE`, `0x10325476`
  - CRC32：`0xEDB88320`
  - Base64 字符集：`ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/`
  - AES S-Box：`0x63, 0x7C, 0x77, 0x7B...`
  - Zlib：`0x78`, `0x9C`（压缩头）
  - 其他算法特征常量
- **代码结构**：循环模式、位运算、特定算法流程

如果通过常量/结构能识别出已知算法，直接告诉用户。

### 2. 分析交叉引用

**分析 callees（被调用的函数）：**

用 `ida-pro-mcp_callees` 获取目标函数调用的所有子函数。用 `ida-pro-mcp_imports_query` 或 `ida-pro-mcp_list_funcs` 检查每个 callee 是否有已知符号。

识别调用模式：

**配对函数模式：**
```c
// malloc/free
xx = sub_A(0x100);    // alloc: 接收 size，返回指针
...
sub_B(xx);            // free: 接收同一指针

// lock/unlock
sub_A(lock_ptr);      // lock
...                   // 临界区
sub_B(lock_ptr);      // unlock

// open/close
fd = sub_A("/path", 0);  // open: 路径 + flags
...
sub_B(fd);               // close: handle
```

**参数模式识别：**
```c
sub_XXX(2, 1, 0);        // socket(AF_INET, SOCK_STREAM, 0)
sub_XXX(fd, &var, 16);   // connect/bind: addr struct, len=16 for IPv4
sub_XXX(dst, src, n);     // memcpy: dst, src, count
sub_XXX(ptr, 0, 0x100);   // memset: ptr, value, count
if (sub_XXX(s1, s2) == 0) // strcmp: 返回 0 表示相等
```

**分析 callers（调用者）：**

用 `ida-pro-mcp_xrefs_to` 找到所有调用目标函数的地方。如果 caller 有符号（通过 `ida-pro-mcp_list_funcs` 检查），可以从上下文推断 callee 的用途。递归向上追踪，直到找到有符号的函数。

### 3. 综合推断

收集的信息：
- 函数中的字符串
- Magic Numbers / 常量
- 已知的导入函数调用
- Caller/callee 的符号
- 配对调用模式

基于这些信息推断函数功能。如果本地推理不够确定，可以使用 Web Search 搜索：
- Magic Numbers：`0x67452301 0xEFCDAB89 algorithm`
- 代码模式：`rotate left xor constant algorithm`
- 函数中的独特字符串

### 4. 应用到 IDA

确定函数功能后：

- **重命名**：`ida-pro-mcp_rename` — 用有意义的名称替代 `sub_XXXXX`
- **设置类型**：`ida-pro-mcp_set_type` — 如果能推断出参数类型和返回值类型
- **添加注释**：`ida-pro-mcp_set_comments` — 在函数入口和关键位置添加说明

## 输出格式

```
## 函数分析：<函数名或地址>

### 函数特征
- 字符串：<发现的字符串>
- 常量：<关键常量>
- 调用的导入函数：<列表>

### 交叉引用分析
- Callers：<调用者及其符号>
- Callees：<被调用者及其符号>

### 推断结果
- **建议符号名**：<建议的名称>
- **置信度**：高 / 中 / 低
- **推理过程**：<解释为什么建议这个名称>
```
