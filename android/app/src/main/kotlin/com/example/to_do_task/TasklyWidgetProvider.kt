package com.example.to_do_task

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Paint
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetBackgroundReceiver
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import org.json.JSONObject

/**
 * Home screen widget: today's tasks, then the next days ("Upcoming").
 *
 * The Flutter app writes everything as ONE json value, "data_json"
 * (lib/core/home_widget/app_home_widget.dart), so the widget never reads
 * half old and half new rows.
 *
 * Buttons work without opening the app:
 *  - circle: mark done   (taskly://done?id=…)
 *  - ×:      delete      (taskly://delete?id=…)
 *  - +:      QuickAddActivity, then taskly://add?title=…
 * The widget changes at once here; then the Flutter code saves the change in
 * the background (lib/home/background/task_background.dart) and sends the
 * new list.
 *
 * Android 12+: the rows are given to the list directly (no service), so the
 * list never goes blank while it reloads.
 */
class TasklyWidgetProvider : HomeWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_ITEM) {
            val uri = intent.data
            val id = uri?.getQueryParameter("id")
            if (uri != null && !id.isNullOrEmpty()) onItemTapped(context, uri, id)
            return
        }
        super.onReceive(context, intent)
    }

    private fun onItemTapped(context: Context, uri: Uri, id: String) {
        when (uri.host) {
            HOST_DONE -> mark(context, "pending_$id")
            HOST_DELETE -> mark(context, "deleted_$id")
            else -> return
        }
        runInBackground(context, uri)
    }

    /** Saves a flag for the row and redraws the widget right away. */
    private fun mark(context: Context, key: String) {
        HomeWidgetPlugin.getData(context).edit().putBoolean(key, true).commit()
        refresh(context)
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        cleanFlags(widgetData)
        draw(context, appWidgetManager, appWidgetIds)
    }

    /** One row of the list: a task, or a small section title. */
    data class Item(
        val section: Boolean,
        val id: String,
        val title: String,
        val time: String,
        val late: Boolean,
        val ticked: Boolean,
        val later: Boolean,
    )

    /** Everything the widget shows. */
    class Data(
        val title: String,
        val subtitle: String,
        val empty: String,
        val date: String,
        val progress: Int,
        val progressText: String,
        val items: List<Item>,
    )

    companion object {
        private const val ACTION_ITEM = "com.example.to_do_task.WIDGET_ITEM"
        const val HOST_DONE = "done"
        const val HOST_DELETE = "delete"
        const val HOST_ADD = "add"

        private val CARDS = intArrayOf(
            R.drawable.widget_card_0, R.drawable.widget_card_1, R.drawable.widget_card_2,
            R.drawable.widget_card_3, R.drawable.widget_card_4,
        )

        private fun json(prefs: SharedPreferences): JSONObject =
            try {
                JSONObject(prefs.getString("data_json", null) ?: "{}")
            } catch (e: Exception) {
                JSONObject()
            }

        /** Ids of every task the app sent (today and upcoming). */
        private fun sentIds(data: JSONObject): Set<String> {
            val ids = mutableSetOf<String>()
            for (key in listOf("rows", "upcoming")) {
                val arr = data.optJSONArray(key) ?: continue
                for (i in 0 until arr.length()) ids += arr.optJSONObject(i)?.optString("id") ?: ""
            }
            return ids
        }

        /** Drops flags of rows the app has already removed from the list. */
        private fun cleanFlags(prefs: SharedPreferences) {
            val ids = sentIds(json(prefs))
            val stale = prefs.all.keys.filter { key ->
                val id = when {
                    key.startsWith("pending_") -> key.removePrefix("pending_")
                    key.startsWith("deleted_") -> key.removePrefix("deleted_")
                    else -> return@filter false
                }
                id !in ids
            }
            if (stale.isNotEmpty()) prefs.edit().apply { stale.forEach { remove(it) } }.apply()
        }

        /** The rows to show: sent by the app, minus deleted, plus just-added. */
        fun readData(context: Context): Data {
            val prefs = HomeWidgetPlugin.getData(context)
            val data = json(prefs)

            fun tasks(arr: JSONArray?, later: Boolean): List<Item> {
                val list = mutableListOf<Item>()
                if (arr == null) return list
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    val id = o.optString("id")
                    if (prefs.getBoolean("deleted_$id", false)) continue
                    list += Item(
                        section = false,
                        id = id,
                        title = o.optString("title"),
                        time = o.optString("time"),
                        late = o.optBoolean("late"),
                        ticked = prefs.getBoolean("pending_$id", false),
                        later = later,
                    )
                }
                return list
            }

            val today = tasks(data.optJSONArray("rows"), later = false).toMutableList()
            // Added from the widget but not saved by the app yet (skip the
            // ones the app has already sent, so nothing shows twice).
            val known = today.map { it.title }.toSet()
            val adding = (prefs.getString("adding", "") ?: "").split('\n')
                .filter { it.isNotBlank() && it !in known }
                .map { Item(false, "", it, "", false, false, false) }
            today.addAll(0, adding)

            val upcoming = tasks(data.optJSONArray("upcoming"), later = true)
            val items = mutableListOf<Item>()
            items += today
            if (upcoming.isNotEmpty()) {
                items += Item(true, "", data.optString("upcomingTitle", "Upcoming"), "", false, false, true)
                items += upcoming
            }
            return Data(
                title = data.optString("title", "Today"),
                subtitle = data.optString("subtitle"),
                empty = data.optString("empty"),
                date = data.optString("date"),
                progress = data.optInt("progress", 0),
                progressText = data.optString("progressText"),
                items = items,
            )
        }

        /** One row's views (used by the list on every Android version). */
        fun buildRow(context: Context, item: Item, position: Int): RemoteViews {
            if (item.section) {
                return RemoteViews(context.packageName, R.layout.taskly_widget_section).apply {
                    setTextViewText(R.id.section_title, item.title)
                }
            }
            val views = RemoteViews(context.packageName, R.layout.taskly_widget_row)
            val primary = ContextCompat.getColor(context, R.color.widget_text_primary)
            val hint = ContextCompat.getColor(context, R.color.widget_text_hint)
            val normalTime = ContextCompat.getColor(context, R.color.widget_text_secondary)
            val lateTime = ContextCompat.getColor(context, R.color.widget_danger)

            // Today: pastel cards, each row the next color. Upcoming: plain.
            views.setInt(
                R.id.row, "setBackgroundResource",
                if (item.later) R.drawable.widget_row_background else CARDS[position % CARDS.size],
            )
            views.setTextViewText(R.id.row_title, item.title)
            views.setTextColor(R.id.row_title, if (item.ticked) hint else primary)
            views.setInt(
                R.id.row_title, "setPaintFlags",
                if (item.ticked) Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG else Paint.ANTI_ALIAS_FLAG,
            )
            views.setImageViewResource(
                R.id.row_check,
                if (item.ticked) R.drawable.widget_check_done else R.drawable.widget_check_ring,
            )
            views.setTextViewText(R.id.row_time, item.time)
            views.setViewVisibility(R.id.row_time, if (item.time.isEmpty()) View.GONE else View.VISIBLE)
            views.setTextColor(R.id.row_time, if (item.late) lateTime else normalTime)
            // A row just added from the widget has no id yet: no buttons.
            views.setViewVisibility(R.id.row_delete, if (item.id.isEmpty()) View.INVISIBLE else View.VISIBLE)

            // Each part of the row fills in the click "template" of the list
            // with its own link.
            fun link(host: String) = Intent().setData(
                Uri.parse("taskly://$host?id=" + Uri.encode(item.id)),
            )
            if (!item.ticked && item.id.isNotEmpty()) {
                views.setOnClickFillInIntent(R.id.row_check, link(HOST_DONE))
                views.setOnClickFillInIntent(R.id.row_delete, link(HOST_DELETE))
            }
            return views
        }

        /** Draws the whole widget, for each of [ids]. */
        fun draw(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val data = readData(context)
            for (widgetId in ids) {
                val views = RemoteViews(context.packageName, R.layout.taskly_widget)

                views.setTextViewText(R.id.widget_title, data.title)
                views.setTextViewText(R.id.widget_subtitle, data.subtitle)
                views.setTextViewText(R.id.widget_date, data.date)
                views.setViewVisibility(R.id.widget_date, if (data.date.isEmpty()) View.GONE else View.VISIBLE)
                views.setProgressBar(R.id.widget_progress, 100, data.progress, false)
                views.setTextViewText(R.id.widget_progress_text, data.progressText)
                views.setViewVisibility(
                    R.id.widget_progress_row,
                    if (data.progressText.isEmpty()) View.GONE else View.VISIBLE,
                )

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    // The rows themselves: shown at once, no loading.
                    val builder = RemoteViews.RemoteCollectionItems.Builder()
                        .setHasStableIds(false)
                        .setViewTypeCount(2)
                    data.items.forEachIndexed { i, item ->
                        builder.addItem(i.toLong(), buildRow(context, item, i))
                    }
                    views.setRemoteAdapter(R.id.widget_list, builder.build())
                } else {
                    // Older phones: TasklyWidgetService gives the rows.
                    val service = Intent(context, TasklyWidgetService::class.java)
                        .putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId)
                        .setData(Uri.parse("taskly://widget/$widgetId"))
                    @Suppress("DEPRECATION")
                    views.setRemoteAdapter(R.id.widget_list, service)
                }
                views.setEmptyView(R.id.widget_list, R.id.widget_empty)
                views.setTextViewText(R.id.widget_empty, data.empty)

                // One click "template" for all rows; each row adds its own link.
                val template = Intent(context, TasklyWidgetProvider::class.java).setAction(ACTION_ITEM)
                val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0
                views.setPendingIntentTemplate(
                    R.id.widget_list,
                    PendingIntent.getBroadcast(
                        context, 1, template,
                        PendingIntent.FLAG_UPDATE_CURRENT or mutable,
                    ),
                )

                // Header: open the app. "+": the quick-add box.
                views.setOnClickPendingIntent(
                    R.id.widget_header,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
                views.setOnClickPendingIntent(
                    R.id.widget_add,
                    PendingIntent.getActivity(
                        context, 2,
                        Intent(context, QuickAddActivity::class.java)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK),
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )

                manager.updateAppWidget(widgetId, views)
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
                @Suppress("DEPRECATION")
                manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_list)
            }
        }

        /** Redraws every Taskly widget on the home screen, right now. */
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TasklyWidgetProvider::class.java))
            if (ids.isEmpty()) return
            draw(context, manager, ids)
        }

        /** Lets the Flutter code save the change (works when the app is closed). */
        fun runInBackground(context: Context, uri: Uri) {
            context.sendBroadcast(
                Intent(context, HomeWidgetBackgroundReceiver::class.java).apply {
                    action = "es.antonborri.home_widget.action.BACKGROUND"
                    data = uri
                },
            )
        }
    }
}
