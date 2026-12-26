package app.circles.talkloc

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.provider.Settings
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

/**
 * The floating island. A small pill under the status bar that expands into a
 * panel. Swipe left or right to change person or group, swipe up to close.
 * It only draws and reports touches; Dart decides what they do.
 */
class IslandOverlay(
    private val context: Context,
    private val onEvent: (String, Map<String, Any?>) -> Unit
) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var root: LinearLayout? = null
    private var expanded = false
    private var state: Map<*, *> = emptyMap<String, Any>()
    private var selectedId: String? = null
    private var holding = false
    private var downX = 0f
    private var downY = 0f

    private var title: TextView? = null
    private var line: TextView? = null
    private var dots: TextView? = null
    private var talk: TextView? = null
    private var ring: TextView? = null
    private var navigate: TextView? = null

    fun allowed(): Boolean =
        Build.VERSION.SDK_INT >= 26 && Settings.canDrawOverlays(context)

    fun show(next: Map<*, *>) {
        if (!allowed()) return
        state = next
        if (rooms().none { it["id"] == selectedId }) selectedId = next["liveId"] as? String
        if (root == null) build() else update()
    }

    fun hide() {
        release()
        root?.let {
            try {
                windows.removeView(it)
            } catch (_: Exception) {
            }
        }
        root = null
        title = null
        line = null
        dots = null
        talk = null
        ring = null
        navigate = null
        expanded = false
    }

    private fun rooms(): List<Map<*, *>> =
        (state["rooms"] as? List<*>)?.filterIsInstance<Map<*, *>>() ?: emptyList()

    private fun dp(v: Int): Int = (v * context.resources.displayMetrics.density).toInt()

    private fun shape(color: Int, radius: Int): GradientDrawable =
        GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radius).toFloat()
        }

    private fun params(): WindowManager.LayoutParams {
        val screen = context.resources.displayMetrics.widthPixels
        val width = if (expanded) minOf(screen - dp(16), dp(360))
        else WindowManager.LayoutParams.WRAP_CONTENT
        @Suppress("DEPRECATION")
        val type = if (Build.VERSION.SDK_INT >= 26) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            WindowManager.LayoutParams.TYPE_PHONE
        }
        return WindowManager.LayoutParams(
            width,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(4)
        }
    }

    private fun text(size: Float, color: Int = Color.WHITE): TextView =
        TextView(context).apply {
            textSize = size
            setTextColor(color)
            gravity = Gravity.CENTER
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }

    private fun button(label: String, color: Int, action: () -> Unit): TextView =
        text(13f).apply {
            text = label
            background = shape(color, 24)
            isClickable = true
            setOnClickListener { action() }
        }

    private fun build() {
        val box = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            background = shape(Color.BLACK, if (expanded) 32 else 18)
            val pad = if (expanded) dp(14) else dp(8)
            setPadding(dp(14), pad, dp(14), pad)
            isClickable = true
            setOnTouchListener { _, e -> gesture(e) }
        }

        val heading = text(if (expanded) 16f else 13f)
        title = heading
        box.addView(heading)

        if (expanded) {
            line = text(12f, 0xFFB3B3B3.toInt()).also {
                it.maxLines = 2
                box.addView(it)
            }
            dots = text(12f, 0xFF5DCAA5.toInt()).also { box.addView(it) }

            val row = LinearLayout(context).apply {
                orientation = LinearLayout.HORIZONTAL
                setPadding(0, dp(8), 0, 0)
            }
            fun add(view: TextView) {
                val lp = LinearLayout.LayoutParams(0, dp(48), 1f)
                lp.setMargins(dp(3), 0, dp(3), 0)
                row.addView(view, lp)
            }
            talk = button("Talk", 0xFFC93A08.toInt()) {}.also { view ->
                view.setOnTouchListener { _, e ->
                    when (e.actionMasked) {
                        MotionEvent.ACTION_DOWN -> {
                            holding = true
                            send("talkDown")
                        }
                        MotionEvent.ACTION_UP -> {
                            if (holding) send("talkUp")
                            holding = false
                        }
                        MotionEvent.ACTION_CANCEL -> release()
                    }
                    true
                }
                // TalkBack users get tap on, tap off.
                view.setOnClickListener { send("talkToggle") }
                add(view)
            }
            ring = button("Ring", 0xFF0B6B5D.toInt()) { send("ring") }.also { add(it) }
            add(button("Nudge", 0xFF2C2C2C.toInt()) { send("nudge") })
            navigate = button("Navigate", 0xFF2C2C2C.toInt()) { send("navigate") }.also { add(it) }
            box.addView(row)

            val open = button("Open PinTalk", Color.BLACK) { send("open") }
            box.addView(open, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(40)))
        }

        try {
            windows.addView(box, params())
            root = box
            update()
        } catch (_: Exception) {
            root = null
        }
    }

    private fun update() {
        val all = rooms()
        val index = all.indexOfFirst { it["id"] == selectedId }
        val room = all.getOrNull(index)
        val live = selectedId == state["liveId"]
        val talking = state["talking"] == true
        val name = room?.get("name") as? String ?: "PinTalk"
        val liveTitle = state["title"] as? String ?: name

        title?.text = when {
            !expanded && talking -> "\u25CF Talking"
            !expanded -> liveTitle
            live -> liveTitle
            else -> name
        }
        title?.setTextColor(if (!expanded && talking) 0xFFFF7A45.toInt() else Color.WHITE)
        val alert = state["alert"] as? String ?: ""
        line?.text = when {
            alert.isNotEmpty() -> alert
            live -> state["line"] as? String ?: ""
            else -> "Not in this room. Nudge them, or open PinTalk to join."
        }
        dots?.text = if (all.size > 1) "\u2039  ${index + 1} of ${all.size}  \u203A" else ""
        // Talk, Ring and Navigate only act on the room you are in.
        talk?.visibility = if (live) View.VISIBLE else View.GONE
        ring?.visibility = if (live) View.VISIBLE else View.GONE
        navigate?.visibility =
            if (live && state["navigate"] == true) View.VISIBLE else View.GONE
        talk?.text = if (talking) "Talking" else "Talk"
    }

    private fun send(action: String) {
        onEvent(action, mapOf("id" to selectedId))
    }

    /** Never leave the mic open if the button disappears under a finger. */
    private fun release() {
        if (holding) send("talkCancel")
        holding = false
    }

    private fun setExpanded(value: Boolean) {
        val keep = state
        val selected = selectedId
        hide()
        expanded = value
        state = keep
        // Closing goes back to the room you are actually in.
        selectedId = if (value) selected else keep["liveId"] as? String
        build()
    }

    private fun swipeRoom(step: Int) {
        val all = rooms()
        if (all.size < 2) return
        release()
        val index = all.indexOfFirst { it["id"] == selectedId }
        selectedId = all[(index + step + all.size) % all.size]["id"] as? String
        if (!expanded) setExpanded(true) else update()
    }

    private fun gesture(e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_OUTSIDE -> if (expanded && !holding) setExpanded(false)
            MotionEvent.ACTION_DOWN -> {
                downX = e.rawX
                downY = e.rawY
            }
            MotionEvent.ACTION_UP -> {
                val dx = e.rawX - downX
                val dy = e.rawY - downY
                val far = dp(40)
                when {
                    abs(dx) > far && abs(dx) > abs(dy) -> swipeRoom(if (dx < 0) 1 else -1)
                    dy < -far && expanded -> setExpanded(false)
                    !expanded -> setExpanded(true)
                }
            }
        }
        return true
    }
}
