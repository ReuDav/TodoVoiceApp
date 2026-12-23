package hu.david.hangteendo

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Közös widget-logika: adat a HomeWidgetPreferences-ből, koppintásra
 *  az app nyílik, a mikrofon gomb hangteendo://record deep linkkel. */
abstract class HangTeendoWidgetBase : HomeWidgetProvider() {
    abstract val layoutId: Int
    abstract fun bind(views: RemoteViews, data: SharedPreferences)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, layoutId)
            bind(views, widgetData)
            val openIntent = HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java, Uri.parse("hangteendo://open"))
            views.setOnClickPendingIntent(R.id.widget_root, openIntent)
            val recordIntent = HomeWidgetLaunchIntent.getActivity(
                context, MainActivity::class.java, Uri.parse("hangteendo://record"))
            views.setOnClickPendingIntent(R.id.widget_mic, recordIntent)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}

/** Kicsi: mikrofon gomb + következő teendő ideje. */
class HangTeendoWidgetSmall : HangTeendoWidgetBase() {
    override val layoutId = R.layout.widget_small
    override fun bind(views: RemoteViews, data: SharedPreferences) {
        views.setTextViewText(R.id.widget_time, data.getString("next_time", "—"))
        views.setTextViewText(
            R.id.widget_title, data.getString("next_title", "Nincs teendő"))
    }
}

/** Sáv: egy sor, Niagara keskeny widgethelyére. */
class HangTeendoWidgetStrip : HangTeendoWidgetBase() {
    override val layoutId = R.layout.widget_strip
    override fun bind(views: RemoteViews, data: SharedPreferences) {
        val time = data.getString("next_time", "") ?: ""
        val title = data.getString("next_title", "Nincs teendő") ?: "Nincs teendő"
        views.setTextViewText(
            R.id.widget_title,
            if (time.isEmpty() || time == "—") title else "$time · $title")
    }
}

/** Közepes: következő 3 teendő. */
class HangTeendoWidgetMedium : HangTeendoWidgetBase() {
    override val layoutId = R.layout.widget_medium
    override fun bind(views: RemoteViews, data: SharedPreferences) {
        views.setTextViewText(
            R.id.widget_list, data.getString("next3", "Nincs közelgő teendő"))
    }
}

/** Nagy: mai lista + mikrofon. */
class HangTeendoWidgetLarge : HangTeendoWidgetBase() {
    override val layoutId = R.layout.widget_large
    override fun bind(views: RemoteViews, data: SharedPreferences) {
        views.setTextViewText(
            R.id.widget_list, data.getString("today_list", "Ma nincs teendő."))
    }
}
