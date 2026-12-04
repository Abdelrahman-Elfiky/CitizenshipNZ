package nz.citizenship.citizenshipnz.widget

import android.content.Context
import org.json.JSONObject
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone

enum class Kind { PENDING, ELIGIBLE, NONE, MISSING }

/** What the widget draws. Built from the snapshot the Flutter app pushed; only date subtraction happens here. */
data class WidgetModel(val kind: Kind, val days: Int, val dateLabel: String?, val progress: Float) {
    /** Share of time passed, rounded down and never 100 while days remain. */
    val percent: Int get() = when (kind) {
        Kind.PENDING -> (progress * 100).toInt().coerceIn(0, 99)
        Kind.ELIGIBLE -> 100
        else -> 0
    }
}

/**
 * Cached snapshot written by the Flutter app (the single source of truth for eligibility). The widget never runs the
 * eligibility engine: it only keeps "days left" and the progress ring current as the calendar moves, so it stays
 * correct while the app is closed.
 */
object WidgetStore {
    private const val PREFS = "cnz_widget"
    private const val KEY = "snapshot"
    private val MONTHS = arrayOf("January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December")

    fun save(ctx: Context, json: String) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
    }

    fun load(ctx: Context): WidgetModel {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return missing()
        return try { parse(raw, todayLocal()) } catch (e: Exception) { missing() }
    }

    private fun missing() = WidgetModel(Kind.MISSING, 0, null, 0f)

    /** Reads the snapshot JSON the app pushed, then decides what to show for the device's local day [today]. */
    fun parse(raw: String, today: Long): WidgetModel {
        val j = JSONObject(raw)
        val earliest = if (j.isNull("earliestIso")) null else j.optString("earliestIso", "").ifEmpty { null }
        val visa = if (j.isNull("visaIso")) null else j.optString("visaIso", "").ifEmpty { null }
        return model(j.optString("status"), earliest, visa, today)
    }

    /**
     * Pure and unit-tested: [today] is the device's local calendar day as an epoch day. No eligibility rules live
     * here, only "has the engine's earliest date arrived yet" and the elapsed fraction of the journey.
     */
    fun model(status: String, earliest: String?, visa: String?, today: Long): WidgetModel {
        return when (status) {
            "pending" -> {
                if (earliest == null) return missing()
                val e = parseIso(earliest)
                val days = (e - today).toInt()
                // The engine's earliest date has arrived: eligible (the app refreshes this the next time it opens).
                if (days <= 0) return WidgetModel(Kind.ELIGIBLE, 0, label(earliest), 1f)
                var p = 0f
                if (visa != null) {
                    val total = e - parseIso(visa)
                    if (total > 0) p = ((today - parseIso(visa)).toFloat() / total).coerceIn(0f, 1f)
                }
                WidgetModel(Kind.PENDING, days, label(earliest), p)
            }
            "eligible" -> WidgetModel(Kind.ELIGIBLE, 0, earliest?.let { label(it) }, 1f)
            "none" -> WidgetModel(Kind.NONE, 0, null, 0f)
            else -> missing()
        }
    }

    fun label(iso: String): String {
        val p = iso.split("-")
        return "${p[2].toInt()} ${MONTHS[p[1].toInt() - 1]} ${p[0]}"
    }

    fun parseIso(iso: String): Long {
        val p = iso.split("-")
        return epochDay(p[0].toInt(), p[1].toInt(), p[2].toInt())
    }

    /** Whole days since 1970-01-01 for a calendar date (leap years handled by GregorianCalendar, no time zone drift). */
    fun epochDay(y: Int, m: Int, d: Int): Long {
        val c = GregorianCalendar(TimeZone.getTimeZone("UTC"))
        c.clear()
        c.set(y, m - 1, d)
        return Math.floorDiv(c.timeInMillis, 86_400_000L)
    }

    fun todayLocal(): Long {
        val c = Calendar.getInstance()
        return epochDay(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH))
    }
}
