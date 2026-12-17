package com.example.to_do_task

import android.app.Activity
import android.net.Uri
import android.os.Bundle
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.widget.EditText
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import es.antonborri.home_widget.HomeWidgetPlugin

/**
 * The small "Add a task" box opened by the widget's "+".
 * The app is not opened: the task is shown in the widget at once and saved
 * by the Flutter code in the background.
 */
class QuickAddActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.quick_add)
        window.setSoftInputMode(
            WindowManager.LayoutParams.SOFT_INPUT_STATE_VISIBLE or
                WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE,
        )

        // Android 15 draws apps under the keyboard ("edge to edge"), so
        // adjustResize alone does nothing: push the box up by the keyboard's
        // height ourselves (or the navigation bar's, when it is closed).
        val root = findViewById<android.view.View>(R.id.quick_add_outside)
        ViewCompat.setOnApplyWindowInsetsListener(root) { v, insets ->
            val ime = insets.getInsets(WindowInsetsCompat.Type.ime())
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            v.setPadding(0, bars.top, 0, maxOf(ime.bottom, bars.bottom))
            WindowInsetsCompat.CONSUMED
        }

        val text = findViewById<EditText>(R.id.quick_add_text)
        // Opened from another app's Share menu: the shared text is the
        // task (a page title + link, a message…).
        if (intent?.action == android.content.Intent.ACTION_SEND) {
            val shared = listOfNotNull(
                intent.getStringExtra(android.content.Intent.EXTRA_SUBJECT),
                intent.getStringExtra(android.content.Intent.EXTRA_TEXT),
            ).joinToString(" ").replace('\n', ' ').trim().take(120)
            text.setText(shared)
            text.setSelection(shared.length)
        }
        text.requestFocus()
        text.setOnEditorActionListener { _, action, _ ->
            if (action == EditorInfo.IME_ACTION_DONE) {
                add(text.text.toString())
                true
            } else {
                false
            }
        }
        findViewById<android.view.View>(R.id.quick_add_button).setOnClickListener {
            add(text.text.toString())
        }
        // Tap outside the card: close.
        findViewById<android.view.View>(R.id.quick_add_outside).setOnClickListener { finish() }
    }

    private fun add(raw: String) {
        val title = raw.trim().replace('\n', ' ')
        if (title.isEmpty()) {
            finish()
            return
        }
        // Show it in the widget right away…
        val prefs = HomeWidgetPlugin.getData(this)
        val adding = prefs.getString("adding", "") ?: ""
        prefs.edit().putString("adding", if (adding.isEmpty()) title else "$adding\n$title").apply()
        TasklyWidgetProvider.refresh(this)
        // …and let the app save it.
        TasklyWidgetProvider.runInBackground(
            this,
            Uri.parse("taskly://${TasklyWidgetProvider.HOST_ADD}?title=" + Uri.encode(title)),
        )
        finish()
    }
}
