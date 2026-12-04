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
            // The tallest the widget is shown at (portrait). Too short for a ring: fall back to the one-line layout.
            val height = mgr.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            val style = when {
                height in 1..99 -> Style.ROW
                large -> Style.LARGE
                else -> Style.CIRCLE
            }
            mgr.updateAppWidget(id, build(ctx, model, style))
        }
    }

    private fun accent(m: WidgetModel): Int = when (m.kind) {
        Kind.ELIGIBLE -> MINT
        Kind.NONE -> GOLD
        Kind.MISSING -> PERIWINKLE
        Kind.PENDING -> if (m.progress >= 0.75f) MINT else if (m.progress >= 0.4f) SKY else PERIWINKLE
    }

    private fun open(ctx: Context, route: String): PendingIntent {
        val intent = Intent(ctx, MainActivity::class.java)
            .putExtra(MainActivity.EXTRA_ROUTE, route)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getActivity(ctx, route.hashCode(), intent, flags)
    }

    private enum class Style { ROW, CIRCLE, LARGE }

    private fun build(ctx: Context, m: WidgetModel, style: Style): RemoteViews {
        val layout = when (style) {
            Style.ROW -> R.layout.widget_small
            Style.CIRCLE -> R.layout.widget_circle
            Style.LARGE -> R.layout.widget_large
        }
        val v = RemoteViews(ctx.packageName, layout)
        v.setOnClickPendingIntent(R.id.root, open(ctx, if (m.kind == Kind.MISSING) "/residency" else "/dashboard"))
        val acc = accent(m)
        val days = if (m.days == 1) "DAY LEFT" else "DAYS LEFT"
        val symbol = when (m.kind) { Kind.ELIGIBLE -> "✓"; Kind.NONE -> "?"; else -> "+" }
        val state = when (m.kind) { Kind.ELIGIBLE -> "ELIGIBLE"; Kind.NONE -> "NO DATE"; Kind.MISSING -> "SET UP"; else -> days }
        val action = when (m.kind) { Kind.ELIGIBLE -> "Open the app"; Kind.NONE -> "Review your trips"; Kind.MISSING -> "Tap to begin"; else -> m.dateLabel ?: "" }
        val headline = when (m.kind) {
            Kind.PENDING -> "${m.days} ${if (m.days == 1) "day" else "days"} left"
            Kind.ELIGIBLE -> "You're eligible!"
            Kind.NONE -> "No date yet"
            Kind.MISSING -> "Finish setup"
        }
        val pending = m.kind == Kind.PENDING
        when (style) {
            Style.CIRCLE -> {
                v.setImageViewBitmap(R.id.ring, ring(m.progress, acc))
                v.setTextViewText(R.id.number, if (pending) m.days.toString() else symbol)
                v.setTextViewText(R.id.unit, state)
                v.setTextViewText(R.id.sub, action)
                v.setContentDescription(R.id.root, if (pending) "$headline, $action" else "$headline. $action")
            }
            Style.LARGE -> {
                v.setImageViewBitmap(R.id.ring, ring(m.progress, acc))
                v.setTextViewText(R.id.number, if (pending) "${m.percent}%" else symbol)
                v.setTextViewText(R.id.unit, if (pending) "PASSED" else state)
                v.setTextViewText(R.id.label, when {
                    !pending -> "CITIZENSHIPNZ"
                    m.progress >= 0.75f -> "ALMOST THERE"
                    else -> "ON YOUR WAY"
                })
                v.setTextViewText(R.id.headline, headline)
                v.setTextViewText(R.id.date, if (pending) "Eligible ${m.dateLabel ?: ""}" else action)
                v.setTextColor(R.id.label, acc)
            }
            Style.ROW -> {
                v.setTextViewText(R.id.number, if (pending) m.days.toString() else headline)
                v.setTextViewTextSize(R.id.number, TypedValue.COMPLEX_UNIT_SP, if (pending) 30f else 18f)
                v.setTextViewText(R.id.unit, if (m.kind == Kind.MISSING) "CITIZENSHIPNZ" else state)
                v.setTextViewText(R.id.sub, action)
            }
        }
        v.setTextColor(R.id.unit, acc)
        return v
    }

    /** Progress ring as a bitmap (RemoteViews cannot host custom views): translucent track, solid accent arc. */
    private fun ring(progress: Float, color: Int): Bitmap {
        val size = 360
        val stroke = 30f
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
