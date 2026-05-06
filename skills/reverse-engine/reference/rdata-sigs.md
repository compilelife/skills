# 从 .rdata 签名字符串批量恢复函数类型

## 为什么这可行

编译器会在 `.rdata` 段存储人类可读的函数签名完整字符串，通常出现在断言失败消息/打印信息（如 `"%s, line 98: InitCMFToneFeatures input image format must be kCPU_16UC3"`）的第二个参数中。这些字符串包含完整的 C++ 函数签名，是恢复类型信息的可靠来源——因为它们是编译器自己生成的，不会骗人。

## 完整工作流

### 第一步：搜索签名字符串

查ida strings

**发现的线索记录**：搜索结果中的类名、命名空间、方法关系，都是重要的结构信息。记录到报告的"调用链全景"和"待跟踪线索"中。比如发现了 `TSRE::CPUCMFToneUtils` 类有 10 个方法，这 10 个方法之间的调用关系就值得记录。

### 第二步：通过交叉引用定位函数

对每个字符串地址执行 `ida-pro-mcp_xrefs_to`，找到引用该字符串的代码位置：

```
xrefs_to(addrs=["0x14915f6b0", "0x14915f770", ...])
```

返回的 xref 地址所在的函数就是目标函数。**如果每个字符串只有唯一一个 xref，说明匹配是确定的**，直接确认。

如果有多个 xref，需要进一步判断哪个是断言函数调用点（通常是 `sub_XXXX("%s, line NN: ...", "签名")` 这种模式的第二个参数引用处）。

### 第三步：反编译验证

对定位到的函数执行 `ida-pro-mcp_decompile`，检查：
1. 函数参数个数是否与签名匹配
2. 函数体中是否确实引用了该签名字符串（作为断言/错误消息参数）
3. 参数的使用方式是否与签名描述一致

### 第四步：定义必要的类型

在应用签名之前，签名中涉及的类型必须先在 IDA 中定义。

#### 命名空间和类

IDA 的 C 类型系统不支持 `namespace` 和 `template`，需要变通：

```c
// 正确：用 :: 分隔的嵌套 struct
struct TSRE::CMFToneParam { ... };

// 错误：namespace 不被支持
namespace TSRE { struct CMFToneParam { ... }; }
```

前向声明用于指针类型：
```c
struct TSRE::CPUBuffer;   // 前向声明，足以定义指针
struct TSRE::CPUCMFToneUtils;
```

#### std::shared_ptr 的替代

IDA 不支持模板，用具体结构体替代：

```c
// 为每个需要 shared_ptr 的类型定义一个替代结构
struct shared_ptr_CPUBuffer {
    TSRE::CPUBuffer *ptr;
    void *ctrl;  // 控制块指针
};
```

#### 结构体字段推断

如果结构体定义未知，需要从反编译代码中推断——这时可以切换到 `struct.md` 的方法。或者如果信息不足以推断出完整结构体，先用前向声明（指针类型），待后续收集更多信息再补充。

### 第五步：重命名函数

按照 C++ 成员函数的 C 链接约定命名：

```
命名空间_类名_方法名
```

例如 `TSRE::CPUCMFToneUtils::InitCMFToneFeatures` → `TSRE_CPUCMFToneUtils_InitCMFToneFeatures`

用 `ida-pro-mcp_rename` 批量执行：
```
rename(batch={
    "func": [
        {"addr": "0x1457bada0", "name": "TSRE_CPUCMFToneUtils_InitCMFToneFeatures"},
        ...
    ]
})
```

### 第六步：应用函数签名

用 `ida-pro-mcp_set_type` 应用类型化的函数签名。注意事项：

1. **第一个参数是 this 指针**：C++ 成员函数在 x64 下通过 rcx 传递 this，类型应为类指针而非 `__int64`
2. **IDA 不接受成员函数语法**：不能写 `void Class::Method(...)`，要写自由函数形式 `void __fastcall Class_Method(Class *thisptr, ...)`
3. **`__fastcall` 不是 `__cdecl`**：虽然签名字符串写的是 `__cdecl`，但 x64 下只有 `__fastcall` 一种调用约定，实际应用时要用 `__fastcall`

示例：
```
set_type(edits=[{
    "addr": "0x1457bada0",
    "signature": "void __fastcall TSRE_CPUCMFToneUtils_InitCMFToneFeatures(TSRE::CPUCMFToneUtils *thisptr, shared_ptr_CPUBuffer *buf, bool flag)"
}])
```

### 第七步：验证

反编译已应用签名的函数，确认：
1. 函数名正确显示
2. 参数类型正确（如 `buf->ptr` 能正确访问结构体字段）
3. 虚表调用中的 `thisptr` 类型也被识别

## 常见陷阱

- **超时**：`find_regex` 搜索范围太大时会超时（30s），尽量用具体的类名而不是泛词
- **类型不存在的错误**：`set_type` 会在签名中引用的任何未定义类型时报错，必须先用 `declare_type` 定义所有依赖类型
- **成员函数语法被拒绝**：IDA 的 `set_type` 只接受自由函数形式的签名，不支持 `Class::Method` 语法
- **MCP 健康检查**：操作间隔较长时先调用 `server_health` 确认 MCP 还活着
