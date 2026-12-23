package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Kalorien-Widget: gegessen, Ziel, verbrannt. */
class CaloriesWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_calories).apply {
                val gegessen = widgetData.getInt("kcal_gegessen", 0)
                val ziel = widgetData.getInt("kcal_ziel", 2400)
                val verbrannt = widgetData.getInt("kcal_verbrannt", 0)
                setTextViewText(R.id.widget_gegessen, "$gegessen")
                setTextViewText(R.id.widget_budget, "${(ziel + verbrannt - gegessen)}")
                setProgressBar(R.id.widget_zeiger, ziel + verbrannt, gegessen, false)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
