///|
test "leap year rules" {
  assert_true(@expiry_sentinel.is_leap_year(2024))
  assert_true(!@expiry_sentinel.is_leap_year(2026))
  assert_true(!@expiry_sentinel.is_leap_year(1900))
  assert_true(@expiry_sentinel.is_leap_year(2000))
}

///|
test "parse valid dates including leap day" {
  let d = @expiry_sentinel.parse_date("2024-02-29").unwrap()
  assert_eq(d.year, 2024)
  assert_eq(d.month, 2)
  assert_eq(d.day, 29)
  assert_eq(d.to_string(), "2024-02-29")
  assert_true(@expiry_sentinel.parse_date("2026-12-31") is Some(_))
}

///|
test "reject invalid dates" {
  // 2026 is not a leap year.
  assert_true(@expiry_sentinel.parse_date("2026-02-29") is None)
  // April has 30 days.
  assert_true(@expiry_sentinel.parse_date("2026-04-31") is None)
  assert_true(@expiry_sentinel.parse_date("2026-13-01") is None)
  assert_true(@expiry_sentinel.parse_date("2026-00-10") is None)
  assert_true(@expiry_sentinel.parse_date("2026-01-00") is None)
  assert_true(@expiry_sentinel.parse_date("2026/01/01") is None)
  assert_true(@expiry_sentinel.parse_date("2026-1-1") is None)
  assert_true(@expiry_sentinel.parse_date("not-a-date") is None)
  assert_true(@expiry_sentinel.make_date(2026, 2, 30) is None)
}

///|
test "days_until across month and year boundaries" {
  let today = @expiry_sentinel.parse_date("2026-12-26").unwrap()
  assert_eq(
    @expiry_sentinel.days_until(
      today,
      @expiry_sentinel.parse_date("2026-12-26").unwrap(),
    ),
    0,
  )
  assert_eq(
    @expiry_sentinel.days_until(
      today,
      @expiry_sentinel.parse_date("2027-01-02").unwrap(),
    ),
    7,
  )
  assert_eq(
    @expiry_sentinel.days_until(
      today,
      @expiry_sentinel.parse_date("2027-12-26").unwrap(),
    ),
    365,
  )
  // Leap year span includes 2024-02-29.
  assert_eq(
    @expiry_sentinel.days_until(
      @expiry_sentinel.parse_date("2024-01-01").unwrap(),
      @expiry_sentinel.parse_date("2025-01-01").unwrap(),
    ),
    366,
  )
  assert_eq(
    @expiry_sentinel.days_until(
      today,
      @expiry_sentinel.parse_date("2026-12-20").unwrap(),
    ),
    -6,
  )
}

///|
test "urgency grading boundaries" {
  let today = @expiry_sentinel.parse_date("2026-12-26").unwrap()
  let grade = fn(text : String) {
    @expiry_sentinel.urgency(today, @expiry_sentinel.parse_date(text).unwrap())
  }
  assert_eq(grade("2026-12-25"), @expiry_sentinel.Urgency::Expired)
  assert_eq(grade("2026-12-26"), @expiry_sentinel.Urgency::Critical)
  assert_eq(grade("2027-01-02"), @expiry_sentinel.Urgency::Critical)
  assert_eq(grade("2027-01-03"), @expiry_sentinel.Urgency::Warning)
  assert_eq(grade("2027-01-25"), @expiry_sentinel.Urgency::Warning)
  assert_eq(grade("2027-01-26"), @expiry_sentinel.Urgency::Normal)
}

///|
fn sample_store() -> @expiry_sentinel.Store {
  let store = @expiry_sentinel.Store::new()
  store.add({
    name: "域名",
    category: "域名",
    expiry: @expiry_sentinel.parse_date("2027-03-15").unwrap(),
    note: "",
  })
  store.add({
    name: "保修",
    category: "保修",
    expiry: @expiry_sentinel.parse_date("2026-12-20").unwrap(),
    note: "保修卡,抽屉;二层",
  })
  store.add({
    name: "订阅",
    category: "订阅",
    expiry: @expiry_sentinel.parse_date("2027-01-23").unwrap(),
    note: "",
  })
  store
}

///|
test "store add find remove and sort" {
  let store = sample_store()
  assert_eq(store.length(), 3)
  assert_true(store.find("订阅") is Some(_))
  assert_true(store.find("不存在") is None)
  let sorted = store.sorted()
  assert_eq(sorted[0].name, "保修")
  assert_eq(sorted[1].name, "订阅")
  assert_eq(sorted[2].name, "域名")
  // Re-adding the same name updates instead of duplicating.
  store.add({
    name: "订阅",
    category: "订阅",
    expiry: @expiry_sentinel.parse_date("2027-02-23").unwrap(),
    note: "已续费",
  })
  assert_eq(store.length(), 3)
  assert_eq(store.find("订阅").unwrap().expiry.to_string(), "2027-02-23")
  assert_true(store.remove("保修"))
  assert_true(!store.remove("保修"))
  assert_eq(store.length(), 2)
}

///|
test "json round trip" {
  let store = sample_store()
  let text = store.to_json()
  let restored = @expiry_sentinel.Store::from_json(text).unwrap()
  assert_eq(restored.length(), 3)
  assert_eq(restored.to_json(), text)
  assert_eq(restored.find("保修").unwrap().note, "保修卡,抽屉;二层")
}

///|
test "json import rejects malformed input" {
  assert_true(@expiry_sentinel.Store::from_json("not json") is None)
  assert_true(@expiry_sentinel.Store::from_json("{}") is None)
  assert_true(
    @expiry_sentinel.Store::from_json(
      "[{\"name\":\"x\",\"expiry\":\"2026-02-29\"}]",
    )
    is None,
  )
  assert_true(
    @expiry_sentinel.Store::from_json("[{\"expiry\":\"2027-01-01\"}]") is None,
  )
  // category and note are optional.
  let minimal = @expiry_sentinel.Store::from_json(
    "[{\"name\":\"x\",\"expiry\":\"2027-01-01\"}]",
  ).unwrap()
  assert_eq(minimal.find("x").unwrap().category, "")
}

///|
test "ics escape" {
  assert_eq(@expiry_sentinel.ics_escape("a,b;c"), "a\\,b\\;c")
  assert_eq(@expiry_sentinel.ics_escape("a\\b"), "a\\\\b")
  assert_eq(
    @expiry_sentinel.ics_escape("第一行\n第二行"),
    "第一行\\n第二行",
  )
  assert_eq(@expiry_sentinel.ics_escape("普通文本"), "普通文本")
}

///|
test "ics export structure" {
  let store = sample_store()
  let ics = store.to_ics("20261226T010000Z")
  assert_true(ics.contains("BEGIN:VCALENDAR"))
  assert_true(ics.contains("DTSTART;VALUE=DATE:20261220"))
  assert_true(ics.contains("SUMMARY:到期提醒：保修"))
  assert_true(ics.contains("DESCRIPTION:保修卡\\,抽屉\\;二层"))
  assert_true(ics.contains("TRIGGER:-P1D"))
  assert_true(ics.contains("END:VCALENDAR"))
}
