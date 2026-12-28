package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/** Kalorien-Widget: Essensbudget und separat Garmin-Gesamtverbrauch. */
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
                val budget = ziel - gegessen
                val maxProgress = ziel.coerceAtLeast(1)
                setTextViewText(R.id.widget_gegessen, "$gegessen / $ziel kcal")
                setTextViewText(
                    R.id.widget_budget,
                    if (budget >= 0) "$budget kcal übrig" else "${-budget} kcal über Ziel"
                )
                setTextViewText(
                    R.id.widget_garmin_gesamt,
                    if (widgetData.contains("kcal_gesamt")) {
                        val garminGesamt = widgetData.getInt("kcal_gesamt", 0)
                        "Garmin-Gesamtverbrauch: $garminGesamt kcal"
                    } else {
                        "Garmin-Gesamtverbrauch: noch nicht verfügbar"
                    }
                )
                setProgressBar(
                    R.id.widget_zeiger,
                    maxProgress,
                    gegessen.coerceIn(0, maxProgress),
                    false
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
