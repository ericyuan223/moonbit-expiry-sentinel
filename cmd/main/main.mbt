///|
/// Demo entry point: builds a small store with sample data and prints the
/// expiry list graded by urgency. Run with `moon run cmd/main`.
fn main {
  let today = @expiry_sentinel.parse_date("2026-12-26").unwrap()
  let store = @expiry_sentinel.Store::new()
  let samples = [
    ("Tello eSIM 月租", "订阅", "2027-01-23", "下次账单日"),
    ("域名 example.com", "域名", "2027-01-02", "自动续费已关闭"),
    ("笔记本保修", "保修", "2026-12-20", "保修卡在抽屉里"),
    ("云服务器试用", "订阅", "2027-03-15", ""),
    ("护照", "证件", "2027-01-30", "提前半年换发"),
  ]
  for (name, category, expiry, note) in samples {
    store.add({
      name,
      category,
      expiry: @expiry_sentinel.parse_date(expiry).unwrap(),
      note,
    })
  }
  println("到期哨兵 Expiry Sentinel（今天：\{today.to_string()}）")
  println("共 \{store.length()} 项，按到期日排序：")
  for entry in store.sorted() {
    let remaining = @expiry_sentinel.days_until(today, entry.expiry)
    let level = @expiry_sentinel.urgency(today, entry.expiry)
    println(
      "[\{level.label()}] \{entry.name}（\{entry.category}）到期 \{entry.expiry.to_string()}，剩余 \{remaining} 天",
    )
  }
  println("")
  println("JSON 导出：")
  println(store.to_json())
  println("")
  println("ICS 日历导出（前 12 行）：")
  let ics = store.to_ics("20261226T010000Z")
  let mut shown = 0
  for line in ics.split("\r\n") {
    if shown < 12 {
      println(line.to_owned())
      shown = shown + 1
    }
  }
}
