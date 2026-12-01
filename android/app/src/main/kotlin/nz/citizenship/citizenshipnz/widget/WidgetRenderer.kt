package nz.citizenship.citizenshipnz.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import nz.citizenship.citizenshipnz.MainActivity
import nz.citizenship.citizenshipnz.R

object WidgetRenderer {
    private const val PERIWINKLE = 0xFF8FA2FF.toInt()
    private const val MINT = 0xFF4ADE80.toInt()
    private const val GOLD = 0xFFFBBF24.toInt()
    private const val SKY = 0xFF7DD3FC.toInt()

    fun updateAll(ctx: Context) {
        val mgr = AppWidgetManager.getInstance(ctx)
        update(ctx, mgr, mgr.getAppWidgetIds(ComponentName(ctx, CountdownWidgetSmall::class.java)), false)
        update(ctx, mgr, mgr.getAppWidgetIds(ComponentName(ctx, CountdownWidgetLarge::class.java)), true)
    }

    fun update(ctx: Context, mgr: AppWidgetManager, ids: IntArray, large: Boolean) {
        if (ids.isEmpty()) return
        val model = WidgetStore.load(ctx)
        for (id in ids) {
            // A detailed widget that the user shrinks below ~2 rows falls back to the compact layout.
            val minH = mgr.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            val detailed = large && (minH == 0 || minH >= 100)
            mgr.updateAppWidget(id, build(ctx, model, detailed))
        }
    }

    private fun accent(m: WidgetModel): Int = when (m.kind) {
        Kind.ELIGIBLE -> MINT
        Kind.NONE -> GOLD
        Kind.MISSING -> PERIWINKLE
        Kind.PENDING -> if (m.progress >= 0.75f) MINT else if (m.progress >= 0.4f) SKY else PERIWINKLE
    }

    private fun message(m: WidgetModel): String = when {
        m.kind == Kind.ELIGIBLE -> "Open the app for details."
        m.kind == Kind.NONE -> "Open the app to review your trips."
        m.kind == Kind.MISSING -> "Tap to add your residency date."
        m.progress >= 0.75f -> "Almost there. Keep going."
        m.progress >= 0.4f -> "Your journey is progressing."
        else -> "Your journey has begun."
    }

    private fun open(ctx: Context, route: String): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_ROUTE, route)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getActivity(ctx, route.hashCode(), intent, flags)
    }

    fun build(ctx: Context, m: WidgetModel, detailed: Boolean): RemoteViews {
        val v = RemoteViews(ctx.packageName, if (detailed) R.layout.widget_large else R.layout.widget_small)
        val route = if (m.kind == Kind.MISSING) "/residency" else "/dashboard"
        v.setOnClickPendingIntent(R.id.root, open(ctx, route))
        val acc = accent(m)
        val unit = if (m.days == 1) "DAY LEFT" else "DAYS LEFT"
        if (detailed) {
            v.setImageViewBitmap(R.id.ring, ring(m.progress, acc))
            val big = 34f
            when (m.kind) {
                Kind.PENDING -> {
                    v.setTextViewText(R.id.number, m.days.toString())
                    v.setTextViewText(R.id.unit, unit)
                    v.setTextViewText(R.id.label, "Remaining until eligibility")
                    v.setTextViewText(R.id.date, m.dateLabel ?: "")
                    v.setViewVisibility(R.id.dateBlock, View.VISIBLE)
                }
                Kind.ELIGIBLE -> {
                    v.setTextViewText(R.id.number, "✓")
                    v.setTextViewText(R.id.unit, "ELIGIBLE")
                    v.setTextViewText(R.id.label, "You're eligible!")
                    v.setViewVisibility(R.id.dateBlock, View.GONE)
                }
                Kind.NONE -> {
                    v.setTextViewText(R.id.number, "?")
                    v.setTextViewText(R.id.unit, "NO DATE")
                    v.setTextViewText(R.id.label, "No date found yet")
                    v.setViewVisibility(R.id.dateBlock, View.GONE)
                }
                Kind.MISSING -> {
                    v.setTextViewText(R.id.number, "…")
                    v.setTextViewText(R.id.unit, "SET UP")
                    v.setTextViewText(R.id.label, "Finish your setup")
                    v.setViewVisibility(R.id.dateBlock, View.GONE)
                }
            }
            v.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, big)
            v.setTextViewText(R.id.message, message(m))
            v.setTextColor(R.id.number, Color.WHITE)
            v.setTextColor(R.id.unit, acc)
        } else {
            when (m.kind) {
                Kind.PENDING -> {
                    v.setTextViewText(R.id.number, m.days.toString())
                    v.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, 30f)
                    v.setTextViewText(R.id.unit, unit)
                    v.setTextViewText(R.id.sub, m.dateLabel ?: "")
                }
                Kind.ELIGIBLE -> {
                    v.setTextViewText(R.id.number, "You're eligible!")
                    v.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, 18f)
                    v.setTextViewText(R.id.unit, "ELIGIBLE")
                    v.setTextViewText(R.id.sub, "Open the app")
                }
                Kind.NONE -> {
                    v.setTextViewText(R.id.number, "No date yet")
                    v.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, 18f)
                    v.setTextViewText(R.id.unit, "REVIEW TRIPS")
                    v.setTextViewText(R.id.sub, "Open the app")
                }
                Kind.MISSING -> {
                    v.setTextViewText(R.id.number, "Finish setup")
                    v.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, 18f)
                    v.setTextViewText(R.id.unit, "CITIZENSHIPNZ")
                    v.setTextViewText(R.id.sub, "Tap to begin")
                }
            }
            v.setTextColor(R.id.number, Color.WHITE)
            v.setTextColor(R.id.unit, acc)
        }
        return v
    }

    /** Progress ring as a bitmap (RemoteViews cannot host custom views): translucent track, solid accent arc. */
    private fun ring(progress: Float, color: Int): Bitmap {
        val size = 240
        val stroke = 20f
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val rect = RectF(stroke / 2, stroke / 2, size - stroke / 2, size - stroke / 2)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeWidth = stroke; strokeCap = Paint.Cap.ROUND }
        p.color = 0x1FFFFFFF
        c.drawArc(rect, 0f, 360f, false, p)
        if (progress > 0f) {
            p.color = color
            c.drawArc(rect, -90f, 360f * progress.coerceIn(0f, 1f), false, p)
        }
        return bmp
    }
}
