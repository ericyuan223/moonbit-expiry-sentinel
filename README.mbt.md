# 到期哨兵 Expiry Sentinel

订阅续费、产品保修、证件、域名——这些东西总是在没人注意的时候悄悄过期。
**到期哨兵**是一个用 [MoonBit](https://www.moonbitlang.com/) 编写的到期提醒核心库：
把要盯的到期日登记进来，它负责校验日期、计算剩余天数、按紧急程度分级，
并能导出 JSON 存档或 iCalendar（.ics）文件导入手机/电脑日历提前提醒。

本项目为 MoonBit 线上开源黑客松 2026–2027 十二月赛参赛作品，个人参赛。

## 功能

- **日期解析与校验**：严格 `YYYY-MM-DD` 格式，拒绝 2026-02-29（非闰年）、
  2026-04-31（月末溢出）等不可能日期，闰年按格里高利规则判断。
- **剩余天数计算**：基于民用历天数算法（Howard Hinnant），跨月、跨年、
  跨闰日都准确，已过期为负数。
- **紧急分级**：已过期 / 7 天内到期 / 30 天内到期 / 正常。
- **条目管理**：增（同名更新）、删、查、按到期日排序（同日按名称稳定排序）。
- **JSON 导入导出**：使用 MoonBit 标准库 `moonbitlang/core/json`，
  导出为 JSON 数组，导入时校验每条记录，格式错误整体拒绝。
- **ICS 日历导出**：生成 RFC 5545 iCalendar 文档，每项一个全天事件，
  附带提前 1 天的提醒（VALARM），文本按规范转义逗号、分号、反斜杠与换行。

## 快速开始

需要 MoonBit 工具链（`moon` 命令）。

运行演示（内置 5 条示例数据，输出分级清单、JSON 与 ICS 片段）：

```bash
moon run cmd/main
```

运行测试（12 个测试，覆盖闰年、非法日期、跨年天数、分级边界、
增删查排序、JSON 往返、ICS 转义等）：

```bash
moon test
```

类型检查：

```bash
moon check
```

## 用法示例

```moonbit nocheck
let today = @expiry_sentinel.parse_date("2026-12-26").unwrap()
let store = @expiry_sentinel.Store::new()
store.add({
  name: "域名 example.com",
  category: "域名",
  expiry: @expiry_sentinel.parse_date("2027-01-02").unwrap(),
  note: "自动续费已关闭",
})
let level = @expiry_sentinel.urgency(
  today,
  store.find("域名 example.com").unwrap().expiry,
)
println(level.label()) // 7天内到期
println(store.to_json())
println(store.to_ics("20261226T010000Z"))
```

## 项目结构

- `expiry_sentinel.mbt` — 核心库：日期、条目存储、JSON/ICS 导出
- `expiry_sentinel_test.mbt` — 黑盒测试（公开 API 行为）
- `expiry_sentinel_wbtest.mbt` — 白盒测试（内部天数算法锚点）
- `cmd/main/main.mbt` — 可运行演示程序
- `CHANGELOG.md` — 开发记录

## AI 辅助说明

本项目使用 AI 编程工具辅助开发（代码生成、测试编写与文档整理），
选题、技术方案与最终质量由参赛者本人掌握并负责，符合赛事 AI 使用规则。

## 许可证

MIT License，见 [LICENSE](LICENSE)。
