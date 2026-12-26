///|
test "civil day numbers match known anchors" {
  // 1970-01-01 is day 0 by construction.
  assert_eq(parse_date("1970-01-01").unwrap().to_days(), 0)
  assert_eq(parse_date("1970-01-02").unwrap().to_days(), 1)
  assert_eq(parse_date("1969-12-31").unwrap().to_days(), -1)
  // 2000-01-01 is 10957 days after the epoch.
  assert_eq(parse_date("2000-01-01").unwrap().to_days(), 10957)
}

///|
test "fixed int parser rejects non-digits" {
  assert_eq(parse_fixed_int("2026", 0, 4), Some(2026))
  assert_eq(parse_fixed_int("20a6", 0, 4), None)
  assert_eq(parse_fixed_int("007", 0, 3), Some(7))
}
