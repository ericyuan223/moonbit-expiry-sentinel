///|
/// 到期哨兵 Expiry Sentinel
///
/// A small, dependency-light MoonBit library for tracking expiry dates:
/// subscriptions, warranties, documents, domains and anything else that
/// silently expires. It validates calendar dates, computes how many days
/// remain, grades urgency, stores entries, and exports them as JSON or as
/// an iCalendar (.ics) file that calendar apps can import with reminders.

///|
/// A validated calendar date. Construct one with `make_date` or
/// `parse_date`; both reject impossible dates such as 2026-02-29.
#derive(Eq, Debug)
pub(all) struct Date {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// How urgent an expiry is, relative to "today".
#derive(Eq, Debug)
pub(all) enum Urgency {
  /// The expiry date is already in the past.
  Expired
  /// Expires today or within 7 days.
  Critical
  /// Expires within 8 to 30 days.
  Warning
  /// More than 30 days remain.
  Normal
}

///|
/// One tracked item.
#derive(Eq, Debug)
pub(all) struct Entry {
  name : String
  category : String
  expiry : Date
  note : String
}

///|
/// An in-memory collection of entries.
pub struct Store {
  mut entries : Array[Entry]
}

///|
/// Gregorian leap-year rule.
pub fn is_leap_year(year : Int32) -> Bool {
  (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

///|
/// Number of days in a month, or 0 for an invalid month.
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Build a date, rejecting out-of-range years, months and days
/// (including month-end overflow such as April 31).
pub fn make_date(year : Int32, month : Int32, day : Int32) -> Date? {
  if year < 1 || year > 9999 {
    return None
  }
  let dim = days_in_month(year, month)
  if dim == 0 || day < 1 || day > dim {
    return None
  }
  Some({ year, month, day, })
}

///|
fn parse_fixed_int(text : String, start : Int32, len : Int32) -> Int32? {
  let mut value = 0
  for i in 0..<len {
    match text.get_char(start + i) {
      Some(c) if c >= '0' && c <= '9' =>
        value = value * 10 + (c.to_int() - '0'.to_int())
      _ => return None
    }
  }
  Some(value)
}

///|
/// Parse a strict `YYYY-MM-DD` date. Anything else returns `None`.
pub fn parse_date(text : String) -> Date? {
  if text.length() != 10 {
    return None
  }
  match (text.get_char(4), text.get_char(7)) {
    (Some('-'), Some('-')) => ()
    _ => return None
  }
  match
    (
      parse_fixed_int(text, 0, 4),
      parse_fixed_int(text, 5, 2),
      parse_fixed_int(text, 8, 2),
    ) {
    (Some(y), Some(m), Some(d)) => make_date(y, m, d)
    _ => None
  }
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
fn pad4(n : Int32) -> String {
  let s = "\{n}"
  let mut out = s
  while out.length() < 4 {
    out = "0" + out
  }
  out
}

///|
/// Format a date as `YYYY-MM-DD`.
pub fn Date::to_string(self : Date) -> String {
  "\{pad4(self.year)}-\{pad2(self.month)}-\{pad2(self.day)}"
}

///|
/// Days since the civil epoch 1970-01-01 (Howard Hinnant's algorithm).
/// Works for any validated date, including dates before 1970.
pub fn Date::to_days(self : Date) -> Int32 {
  let y = if self.month <= 2 { self.year - 1 } else { self.year }
  let era = (if y >= 0 { y } else { y - 399 }) / 400
  let yoe = y - era * 400
  let mp = if self.month > 2 { self.month - 3 } else { self.month + 9 }
  let doy = (153 * mp + 2) / 5 + self.day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Days from `today` until `expiry`; negative when already expired.
pub fn days_until(today : Date, expiry : Date) -> Int32 {
  expiry.to_days() - today.to_days()
}

///|
/// Grade an expiry relative to `today`.
pub fn urgency(today : Date, expiry : Date) -> Urgency {
  let remaining = days_until(today, expiry)
  if remaining < 0 {
    Expired
  } else if remaining <= 7 {
    Critical
  } else if remaining <= 30 {
    Warning
  } else {
    Normal
  }
}

///|
/// Human-readable urgency label (Chinese, matching the demo output).
pub fn Urgency::label(self : Urgency) -> String {
  match self {
    Expired => "已过期"
    Critical => "7天内到期"
    Warning => "30天内到期"
    Normal => "正常"
  }
}

///|
/// Create an empty store.
pub fn Store::new() -> Store {
  { entries: [], }
}

///|
/// Add an entry. Entries with the same name replace the previous one,
/// so re-adding an item updates its expiry instead of duplicating it.
pub fn Store::add(self : Store, entry : Entry) -> Unit {
  for i in 0..<self.entries.length() {
    if self.entries[i].name == entry.name {
      self.entries[i] = entry
      return
    }
  }
  self.entries.push(entry)
}

///|
/// Remove an entry by name. Returns whether anything was removed.
pub fn Store::remove(self : Store, name : String) -> Bool {
  for i in 0..<self.entries.length() {
    if self.entries[i].name == name {
      let kept : Array[Entry] = []
      for j in 0..<self.entries.length() {
        if j != i {
          kept.push(self.entries[j])
        }
      }
      self.entries = kept
      return true
    }
  }
  false
}

///|
/// Look an entry up by name.
pub fn Store::find(self : Store, name : String) -> Entry? {
  for entry in self.entries {
    if entry.name == name {
      return Some(entry)
    }
  }
  None
}

///|
/// Number of entries in the store.
pub fn Store::length(self : Store) -> Int32 {
  self.entries.length()
}

///|
/// All entries sorted by expiry date, earliest first. Ties break by name
/// so the output order is stable.
pub fn Store::sorted(self : Store) -> Array[Entry] {
  let result : Array[Entry] = []
  for entry in self.entries {
    result.push(entry)
  }
  // Insertion sort: entry counts are small and this keeps the
  // implementation dependency-free and easy to audit.
  for i in 1..<result.length() {
    let key = result[i]
    let mut j = i - 1
    while j >= 0 &&
          (
            result[j].expiry.to_days() > key.expiry.to_days() ||
            (
              result[j].expiry.to_days() == key.expiry.to_days() &&
              result[j].name > key.name
            )
          ) {
      result[j + 1] = result[j]
      j = j - 1
    }
    result[j + 1] = key
  }
  result
}

///|
fn entry_to_json(entry : Entry) -> @json.Json {
  @json.Json::object(
    Map([
      ("name", @json.Json::string(entry.name)),
      ("category", @json.Json::string(entry.category)),
      ("expiry", @json.Json::string(entry.expiry.to_string())),
      ("note", @json.Json::string(entry.note)),
    ]),
  )
}

///|
/// Export the store as a JSON array string, sorted by expiry.
pub fn Store::to_json(self : Store) -> String {
  let items : Array[@json.Json] = []
  for entry in self.sorted() {
    items.push(entry_to_json(entry))
  }
  @json.Json::array(items).stringify()
}

///|
fn json_string_field(obj : Map[String, @json.Json], key : String) -> String? {
  match obj.get(key) {
    Some(@json.Json::String(value)) => Some(value)
    _ => None
  }
}

///|
/// Import a store from the JSON format produced by `to_json`.
/// Returns `None` for malformed JSON, a non-array document, or any
/// entry with a missing name or an invalid expiry date.
/// `category` and `note` default to empty strings when absent.
pub fn Store::from_json(text : String) -> Store? {
  let parsed = Some(@json.parse(text)) catch { _ => None }
  match parsed {
    Some(@json.Json::Array(items)) => {
      let store = Store::new()
      for item in items {
        match item {
          @json.Json::Object(obj) =>
            match
              (json_string_field(obj, "name"), json_string_field(obj, "expiry")) {
              (Some(name), Some(expiry_text)) =>
                match parse_date(expiry_text) {
                  Some(expiry) =>
                    store.add({
                      name,
                      category: json_string_field(obj, "category").unwrap_or(""),
                      expiry,
                      note: json_string_field(obj, "note").unwrap_or(""),
                    })
                  None => return None
                }
              _ => return None
            }
          _ => return None
        }
      }
      Some(store)
    }
    _ => None
  }
}

///|
/// Escape a text value for iCalendar (RFC 5545): backslash, semicolon,
/// comma and newlines must be escaped.
pub fn ics_escape(text : String) -> String {
  let mut out = ""
  for c in text {
    match c {
      '\\' => out = out + "\\\\"
      ';' => out = out + "\\;"
      ',' => out = out + "\\,"
      '\n' => out = out + "\\n"
      '\r' => ()
      _ => out = out + "\{c}"
    }
  }
  out
}

///|
fn ics_date(date : Date) -> String {
  "\{pad4(date.year)}\{pad2(date.month)}\{pad2(date.day)}"
}

///|
/// Export the store as an iCalendar document with one all-day event per
/// entry on its expiry date, plus a reminder one day before.
/// `dtstamp` is supplied by the caller (e.g. "20261226T010000Z") so the
/// output stays deterministic and testable.
pub fn Store::to_ics(self : Store, dtstamp : String) -> String {
  let mut out = "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Expiry Sentinel//EN\r\n"
  for entry in self.sorted() {
    out = out + "BEGIN:VEVENT\r\n"
    out = out + "UID:\{ics_escape(entry.name)}@expiry-sentinel\r\n"
    out = out + "DTSTAMP:\{dtstamp}\r\n"
    out = out + "DTSTART;VALUE=DATE:\{ics_date(entry.expiry)}\r\n"
    out = out + "SUMMARY:到期提醒：\{ics_escape(entry.name)}\r\n"
    if entry.note != "" {
      out = out + "DESCRIPTION:\{ics_escape(entry.note)}\r\n"
    }
    out = out + "BEGIN:VALARM\r\nTRIGGER:-P1D\r\nACTION:DISPLAY\r\n"
    out = out + "DESCRIPTION:明天到期：\{ics_escape(entry.name)}\r\n"
    out = out + "END:VALARM\r\nEND:VEVENT\r\n"
  }
  out + "END:VCALENDAR\r\n"
}
