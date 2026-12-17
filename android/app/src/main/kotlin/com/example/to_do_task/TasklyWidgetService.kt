package com.example.to_do_task

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService

/**
 * Gives the widget's list its rows on phones older than Android 12.
 * (Android 12+ gets the rows directly, see TasklyWidgetProvider.draw.)
 */
class TasklyWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory = Factory(applicationContext)

    private class Factory(private val context: Context) : RemoteViewsFactory {

        private var items = emptyList<TasklyWidgetProvider.Item>()

        override fun onCreate() {}
        override fun onDestroy() {}

        /** Called by Android when the data changed: read it again. */
        override fun onDataSetChanged() {
            items = TasklyWidgetProvider.readData(context).items
        }

        override fun getCount() = items.size
        override fun getLoadingView(): RemoteViews? = null
        override fun getViewTypeCount() = 2
        override fun getItemId(position: Int) = position.toLong()
        override fun hasStableIds() = false

        override fun getViewAt(position: Int): RemoteViews {
            val item = items.getOrNull(position)
                ?: return RemoteViews(context.packageName, R.layout.taskly_widget_row)
            return TasklyWidgetProvider.buildRow(context, item, position)
        }
    }
}
