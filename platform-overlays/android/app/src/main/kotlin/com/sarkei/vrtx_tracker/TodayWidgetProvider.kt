package com.sarkei.vrtx_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.DateFormat
import java.util.Date

/** Tagesform-Widget mit sichtbarer Quelle und Datenfrische. */
class TodayWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.widget_today).apply {
                val stand = widgetData.getLong("heute_daten_stand_ms", 0L)
                val hatDatenstand = stand > 0L
                val formVorhanden = hatDatenstand && widgetData.contains("tagesform")
                val form = if (formVorhanden) widgetData.getInt("tagesform", 0) else 0
                val schritteVorhanden = hatDatenstand && widgetData.contains("schritte")
                val kcalVorhanden = hatDatenstand && widgetData.contains("kcal_gesamt")
                val quelle = widgetData.getString("heute_quelle", null) ?: "Garmin"
                val zeit = DateFormat.getDateTimeInstance(DateFormat.SHORT, DateFormat.SHORT)
                    .format(Date(stand))

                setTextViewText(
                    R.id.widget_tagesform,
                    if (formVorhanden) form.toString() else "Keine Daten"
                )
                setTextViewText(
                    R.id.widget_schritte,
                    if (schritteVorhanden) widgetData.getInt("schritte", 0).toString() else "Keine Daten"
                )
                setTextViewText(
                    R.id.widget_kcal,
                    if (kcalVorhanden) "${widgetData.getInt("kcal_gesamt", 0)} kcal" else "Keine Daten"
                )
                setTextViewText(
                    R.id.widget_daten_frische,
                    if (hatDatenstand) "$quelle: $zeit" else "Keine aktuellen Garmin-Daten"
                )
                setProgressBar(R.id.widget_zeiger, 100, form.coerceIn(0, 100), false)
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
