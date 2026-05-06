# Vtable 破解技巧

从虚函数表切入理解 C++ 类的方法集合、继承关系和多态调用。

## 定位 vtable

### 从构造函数定位（最可靠）

反编译中 `*this = &off_XXX` 就是 vtable 赋值：

```c
// 构造函数中的特征
sub_14201000(this);              // 先调基类构造
*(_QWORD *)this = &off_14567890; // vtable 赋值 ← 这就是 vtable 地址
*(this + 8) = 0;
*(this + 16) = param1;
```

从 `xrefs_to` 找 `off_14567890` 的所有引用——引用它的构造函数都属于同一个类（或其派生类，派生类会先调基类构造再覆盖 vtable）。

### 从 .rdata 扫描定位

如果还没找到构造函数，可以在 .rdata 段找连续的代码指针序列。特征：
- 一组连续的地址，每个都指向 `.text` 段内的函数
- 前面一项（vtable[-1]）在 MSVC 下指向 RTTI `type_info` 结构

用 `get_bytes` 读取一段 .rdata，然后用 `lookup_funcs` 逐个验证是否是函数地址。

### 从 RTTI 定位（MSVC）

MSVC 的 RTTI `type_info` 存储了类名字符串。搜索已知类名：

```
find_regex(pattern="\\.?AVClassName@@", limit=10)
```

找到 `type_info` 后，`type_info` 的 xref 指向 `RTTI Complete Object Locator`，该 locator 的 xref 指向 vtable[-1]。vtable 从 vtable[0] 开始。

## 读取 vtable 条目

已知 vtable 地址后，逐个读取函数指针：

```
// 读第 N 个条目（从 0 开始）
get_int(queries=[{"addr": "0x14567890", "ty": "u64"}])  // vtable[0]
get_int(queries=[{"addr": "0x14567898", "ty": "u64"}])  // vtable[1] (+8)
```

批量读取用 `get_bytes`：

```
get_bytes(regions=[{"addr": "0x14567890", "size": 200}])
```

然后逐 8 字节解析，用 `lookup_funcs` 确认每个条目是哪个函数。

## 反编译中识别虚调用

虚调用在反编译中的表现形式：

```c
// 形式 1：通过 this->vtable 间接调用（已应用 struct 类型后）
vfunc_ptr = this_ptr->vtable[5];
vfunc_ptr(this_ptr, arg1);

// 形式 2：未应用类型时的原始形态
vtable = *(_QWORD *)(this_ptr);
result = (*(_QWORD *)(vtable + 40))(this_ptr, arg1);
//                              ^^^^ = 5 * 8，即 vtable[5]

// 形式 3：析构函数中的虚调用
(*(_QWORD *)(*(_QWORD *)this_ptr + 8))(this_ptr, 1);
//                                          ^ = 标志位，1 表示是 deleting destructor
```

**索引计算**：反编译中的偏移 `N` 对应 vtable 索引 `N / 8`。

## 注释 vtable 条目

对 .rdata 中 vtable 的每个条目加注释，标注索引和函数名：

```
append_comments(items=[
    {"addr": "0x14567890", "comment": "[0]=~Destructor"},
    {"addr": "0x14567898", "comment": "[1]=Process"},
    {"addr": "0x145678A0", "comment": "[2]=Reset"},
    ...
])
```

注释后，任何引用该 vtable 条目的反编译输出中都会显示注释内容。

## 从 vtable 推断继承关系

### 基类/派生类识别

派生类的 vtable 以基类 vtable 为前缀，后面追加自己的虚函数：

```
BaseClass vtable:    [0]=Dtor  [1]=Process  [2]=Reset
DerivedClass vtable: [0]=Dtor  [1]=Process  [2]=Reset  [3]=Extended  [4]=Validate
```

如果两个 vtable 的前 N 个条目指向相同的函数，说明它们有继承关系。

### 多重继承

多重继承时对象有多个 vtable 指针。反编译中看到：

```c
*(_QWORD *)this = &off_14567890;           // 第一个 vtable（主基类）
*(_QWORD *)(this + 32) = &off_14568000;    // 第二个 vtable（次基类）
```

第二个 vtable 的成员函数接收的 `this` 指针是 `this + 32`（调整到次基类子对象），不是原始 `this`。

### 纯虚函数

vtable 条目指向 `__purecall` 或类似存根 → 该函数是纯虚函数（接口方法）。

## 从 vtable 找到所有成员函数

vtable 只包含**虚函数**。非虚成员函数不通过 vtable 调度，需要其他方式定位：

1. **从 rdata-sigs 找**——签名字符串中同名的类方法，参考 `{SKILL_DIR}/reference/rdata-sigs.md`
2. **从构造函数找**——构造函数中 `*(this + N) = value` 的初始化操作揭示了所有成员字段，间接暗示了需要哪些操作函数
3. **从已知的虚函数找 callee**——反编译每个虚函数，它的 callee 中直接调用（非虚调用）的就是同类的非虚成员函数

## 常见陷阱

- **vtable 不一定从索引 0 开始**：MSVC 下 vtable[-1] 是 RTTI 指针，vtable[0] 才是第一个虚函数。IDA 的 `off_XXX` 通常指向 vtable[0]
- **析构函数占两个条目**：MSVC 中析构通常占 vtable[0]（scalar deleting dtor）和 vtable[1]（vector deleting dtor），或者合为一个
- **thunk 函数**：vtable 条目可能指向一个跳转 thunk（`jmp real_func`），而非真正的函数体。`decompile` thunk 时会看到只有一条跳转，需要跟踪到目标
- **虚函数重写**：派生类 vtable 中的条目可能指向自身的实现（重写了基类方法），也可能仍然指向基类实现（未重写）。不要假设所有条目都指向不同的函数
