package nz.citizenship.citizenshipnz.widget

import org.junit.Assert.assertEquals
import org.junit.Test

class WidgetStoreTest {
    private fun day(iso: String) = WidgetStore.parseIso(iso)

    @Test fun percentRoundsDownAndNeverReachesAHundredWhilePending() {
        assertEquals(99, WidgetModel(Kind.PENDING, 1, null, 0.9999f).percent)
        assertEquals(62, WidgetModel(Kind.PENDING, 10, null, 0.629f).percent)
        assertEquals(100, WidgetModel(Kind.ELIGIBLE, 0, null, 1f).percent)
        assertEquals(0, WidgetModel(Kind.MISSING, 0, null, 0f).percent)
    }

    @Test fun epochDayHandlesLeapYears() {
        // 2028 is a leap year: 28 Feb -> 1 Mar is two days, not one.
        assertEquals(2L, day("2028-03-01") - day("2028-02-28"))
        // 2027 is not: 28 Feb -> 1 Mar is one day.
        assertEquals(1L, day("2027-03-01") - day("2027-02-28"))
        // 1900 was not a leap year, 2000 was (Gregorian rules).
        assertEquals(1L, day("1900-03-01") - day("1900-02-28"))
        assertEquals(2L, day("2000-03-01") - day("2000-02-28"))
        assertEquals(0L, day("1970-01-01"))
    }

    @Test fun pendingCountsDaysAndProgress() {
        val m = WidgetStore.model("pending", "2027-07-14", "2022-07-14", day("2026-11-27"))
        assertEquals(Kind.PENDING, m.kind)
        assertEquals((day("2027-07-14") - day("2026-11-27")).toInt(), m.days)
        assertEquals("14 July 2027", m.dateLabel)
        val expected = (day("2026-11-27") - day("2022-07-14")).toFloat() / (day("2027-07-14") - day("2022-07-14"))
        assertEquals(expected, m.progress, 0.0001f)
    }

    @Test fun lastDayThenEligibleOnTheBoundary() {
        val earliest = "2027-07-14"
        assertEquals(1, WidgetStore.model("pending", earliest, "2022-07-14", day(earliest) - 1).days)
        // On the earliest date itself the widget flips to the eligible state, never "0 days".
        val on = WidgetStore.model("pending", earliest, "2022-07-14", day(earliest))
        assertEquals(Kind.ELIGIBLE, on.kind)
        assertEquals(Kind.ELIGIBLE, WidgetStore.model("pending", earliest, "2022-07-14", day(earliest) + 30).kind)
    }

    @Test fun eligibleNoneAndMissingStates() {
        assertEquals(Kind.ELIGIBLE, WidgetStore.model("eligible", "2026-11-27", "2019-01-10", day("2026-11-27")).kind)
        assertEquals(Kind.NONE, WidgetStore.model("none", null, "2024-01-10", 0).kind)
        assertEquals(Kind.MISSING, WidgetStore.model("missing", null, null, 0).kind)
        assertEquals(Kind.MISSING, WidgetStore.model("pending", null, null, 0).kind)
        assertEquals(Kind.MISSING, WidgetStore.model("garbage", null, null, 0).kind)
    }

    @Test fun progressIsClamped() {
        // before the residency start and absurd dates never go outside 0..1
        val early = WidgetStore.model("pending", "2027-07-14", "2022-07-14", day("2020-01-01"))
        assertEquals(0f, early.progress, 0f)
        val noVisa = WidgetStore.model("pending", "2027-07-14", null, day("2026-11-27"))
        assertEquals(0f, noVisa.progress, 0f)
    }

    @Test fun labelsAreReadable() {
        assertEquals("1 January 2030", WidgetStore.label("2030-01-01"))
        assertEquals("29 February 2028", WidgetStore.label("2028-02-29"))
    }
}
