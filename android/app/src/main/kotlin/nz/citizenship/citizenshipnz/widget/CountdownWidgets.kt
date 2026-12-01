package nz.citizenship.citizenshipnz.widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle

/**
 * Home screen widgets. Android calls [onUpdate] on the periodic schedule (never faster than every 30 minutes), after
 * boot, and when the widget is added; the date/time/time-zone broadcasts below refresh it when the calendar day
 * changes. The Flutter app additionally refreshes every widget whenever it pushes new data.
 */
abstract class BaseCountdownProvider(private val large: Boolean) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        WidgetRenderer.update(context, manager, ids, large)
    }

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, newOptions: Bundle) {
        WidgetRenderer.update(context, manager, intArrayOf(id), large)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            Intent.ACTION_DATE_CHANGED, Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> WidgetRenderer.updateAll(context)
        }
    }
}

class CountdownWidgetSmall : BaseCountdownProvider(false)
class CountdownWidgetLarge : BaseCountdownProvider(true)
