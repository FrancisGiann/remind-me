package dev.giann.remind_me

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle

class EventCountdownWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        appWidgetIds.forEach { id ->
            manager.updateAppWidget(id, WidgetContent.eventViews(context, manager.getAppWidgetOptions(id)))
        }
        WidgetContent.reconcileRefreshes(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle?,
    ) {
        super.onAppWidgetOptionsChanged(context, manager, appWidgetId, newOptions)
        manager.updateAppWidget(appWidgetId, WidgetContent.eventViews(context, newOptions))
    }

    override fun onDisabled(context: Context) = WidgetContent.reconcileRefreshes(context)
}
