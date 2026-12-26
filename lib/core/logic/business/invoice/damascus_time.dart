/// The wall clock in Damascus at [instant], whatever the phone's own time
/// zone is: receipts always print shop time. Syria has kept UTC+3 all year
/// since October 2022, so this is one constant and no time zone data
/// (ADR-0009). Read its fields only; it is not an instant.
DateTime damascusTime(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 3));
