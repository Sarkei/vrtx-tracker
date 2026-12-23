package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Trainings-Widget: heutige geplante Einheit als Titel und Details. */
class WorkoutWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_workout).apply {
                setTextViewText(
                    R.id.widget_titel,
                    widgetData.getString("training_titel", "Kein Training geplant")
                )
                setTextViewText(
                    R.id.widget_details,
                    widgetData.getString("training_details", "Ruhetag")
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
