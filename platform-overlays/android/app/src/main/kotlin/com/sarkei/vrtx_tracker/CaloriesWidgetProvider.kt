package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.DateFormat
import java.util.Date

/** Kalorien-Widget mit getrennten lokalen und Garmin-Datenständen. */
class CaloriesWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_calories).apply {
                val formatter = DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT)
                val berechnet = widgetData.getLong("kalorien_berechnet_ms", 0L)
                val hatBudget = berechnet > 0L &&
                    widgetData.contains("kcal_gegessen") &&
                    widgetData.contains("kcal_ziel")
                val gegessen = if (hatBudget) widgetData.getInt("kcal_gegessen", 0) else 0
                val ziel = if (hatBudget) widgetData.getInt("kcal_ziel", 0) else 0
                val budget = ziel - gegessen
                val maxProgress = ziel.coerceAtLeast(1)
                val quelle = widgetData.getString("kalorien_quelle", null)
                    ?: "Lokale Einträge und Profil"

                setTextViewText(
                    R.id.widget_gegessen,
                    if (hatBudget) "$gegessen / $ziel kcal" else "Keine Daten"
                )
                setTextViewText(
                    R.id.widget_budget,
                    if (!hatBudget) {
                        "Budget nicht verfügbar"
                    } else if (budget >= 0) {
                        "$budget kcal übrig"
                    } else {
                        "${-budget} kcal über Ziel"
                    }
                )
                setTextViewText(
                    R.id.widget_daten_frische,
                    if (hatBudget) {
                        "$quelle: ${formatter.format(Date(berechnet))}"
                    } else {
                        "Berechnungsstand nicht verfügbar"
                    }
                )

                val garminStand = widgetData.getLong("garmin_daten_stand_ms", 0L)
                val hatGarmin = garminStand > 0L && widgetData.contains("kcal_gesamt")
                setTextViewText(
                    R.id.widget_garmin_gesamt,
                    if (hatGarmin) {
                        val garminGesamt = widgetData.getInt("kcal_gesamt", 0)
                        val garminQuelle = widgetData.getString("garmin_quelle", null)
                            ?: "Garmin Connect"
                        "$garminQuelle: $garminGesamt kcal, ${formatter.format(Date(garminStand))}"
                    } else {
                        "Garmin-Gesamtverbrauch: keine Daten"
                    }
                )
                setProgressBar(
                    R.id.widget_zeiger,
                    maxProgress,
                    if (hatBudget) gegessen.coerceIn(0, maxProgress) else 0,
                    false
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
