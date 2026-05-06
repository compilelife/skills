# 结构体恢复

从反编译代码中的内存访问模式推断结构体字段布局。

## 步骤

### 1. 识别目标结构体指针

用 `ida-pro-mcp_decompile` 反编译目标函数，找到被当作结构体指针使用的参数（通过 offset 访问模式识别）。

### 2. 收集内存访问模式

在反编译代码中搜索以下模式：

**直接偏移访问：**
```c
*(a1 + 0x10)           // offset 0x10
*(_DWORD *)(a1 + 8)    // offset 0x8, DWORD type
*(_QWORD *)(a1 + 0x20) // offset 0x20, QWORD type
*(_BYTE *)(a1 + 4)     // offset 0x4, BYTE type
```

**数组访问：**
```c
*(a1 + 8 * i)          // 数组，元素大小 8 字节
a1[i]                  // 数组访问
```

**嵌套结构体：**
```c
*(*a1 + 0x10)          // a1 指向的结构体的第一个字段是指针，解引用后偏移 0x10
```

记录格式：
```
offset=0x00, size=8, access=read/write, type=QWORD
offset=0x08, size=4, access=read, type=DWORD
```

### 3. 从 callers 收集更多信息

用 `ida-pro-mcp_xrefs_to` 找到所有调用目标函数的地方，然后逐个反编译分析：

1. **参数传递**：调用时传了什么？
   ```c
   sub_401000(v1);        // v1 可能是结构体指针
   sub_401000(&v2);       // v2 是结构体
   sub_401000(malloc(64)); // 结构体大小约 64 字节
   ```

2. **调用前后的操作**：
   ```c
   v1 = malloc(0x40);     // 分配 0x40 字节 → 结构体大小
   *v1 = 0;               // offset 0x00 初始化
   *(v1 + 8) = callback;  // offset 0x08 是函数指针
   sub_401000(v1);
   ```

3. **收集更多偏移访问**

### 4. 从 callees 收集更多信息

用 `ida-pro-mcp_callees` 获取目标函数调用的所有子函数，逐个反编译分析：

1. **参数如何被使用**：
   ```c
   int callee(void *a1) {
       return *(a1 + 0x18);  // 访问 offset 0x18
   }
   ```

2. **传递给其他函数**：
   ```c
   another_func(a1 + 0x20);  // offset 0x20 可能是嵌套结构体
   ```

### 5. 汇总推断

1. **合并所有偏移信息**，按 offset 排序
2. **计算结构体大小**：max(offset) + 最后一个字段大小
3. **推断字段类型**：
   - 被当作函数指针调用 → 函数指针
   - 传给 `strlen`/`printf` → 字符串指针
   - 与常量比较 → enum/flags
   - 自增/自减操作 → 计数器/索引
4. **识别常见模式**：
   - offset 0 是函数指针表 → vtable（C++ 对象）
   - next/prev 指针 → 链表节点
   - refcount 字段 → 引用计数对象

## 定义到 IDA

推断完成后，用 `ida-pro-mcp_declare_type` 定义结构体：

```c
struct suggested_name {
    void *vtable;           // vtable pointer
    int refcount;           // reference count
    int flags;              // flags
    char *name;             // string
    void *data;             // data pointer
    size_t size;            // size field
    struct node *next;      // linked list next
    struct node *prev;      // linked list prev
    callback_fn handler;    // callback
    void *user_data;        // user data
};
```

然后用 `ida-pro-mcp_set_type` 将结构体类型应用到使用它的函数参数上。

定义后用 `ida-pro-mcp_decompile` 验证：字段名是否正确显示、嵌套访问是否正确解引用。
