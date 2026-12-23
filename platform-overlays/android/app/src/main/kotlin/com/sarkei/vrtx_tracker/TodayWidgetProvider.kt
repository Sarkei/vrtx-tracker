package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Tagesform-Widget: Tagesform, Schritte, verbrannte Kalorien. */
class TodayWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_today).apply {
                val form = widgetData.getInt("tagesform", 0)
                val schritte = widgetData.getInt("schritte", 0)
                val kcal = widgetData.getInt("kcal_gesamt", 0)
                setTextViewText(R.id.widget_tagesform, "$form")
                setTextViewText(R.id.widget_schritte, "$schritte")
                setTextViewText(R.id.widget_kcal, "$kcal")
                setProgressBar(R.id.widget_zeiger, 100, form, false)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
