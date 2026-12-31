package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.DateFormat
import java.util.Date

/** Trainings-Widget mit Planstand statt scheinbar aktueller Standardwerte. */
class WorkoutWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_workout).apply {
                val stand = widgetData.getLong("training_daten_stand_ms", 0L)
                val hatPlanstand = stand > 0L
                val quelle = widgetData.getString("training_quelle", null)
                    ?: "Lokaler Trainingsplan"
                val zeit = DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT)
                    .format(Date(stand))
                setTextViewText(
                    R.id.widget_titel,
                    if (hatPlanstand) {
                        widgetData.getString("training_titel", null) ?: "Kein Training geplant"
                    } else {
                        "Trainingsplan nicht verfügbar"
                    }
                )
                setTextViewText(
                    R.id.widget_details,
                    if (hatPlanstand) {
                        widgetData.getString("training_details", null) ?: "Ruhetag"
                    } else {
                        "Keine aktuellen Plan-Daten"
                    }
                )
                setTextViewText(
                    R.id.widget_daten_frische,
                    if (hatPlanstand) "$quelle: $zeit" else "Planstand nicht verfügbar"
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
