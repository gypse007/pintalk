package app.circles.talkloc

import android.animation.ValueAnimator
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
import android.view.animation.DecelerateInterpolator
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

/**
 * Revamped Dynamic Island overlay.
 *
 * Uses a single persistent WindowManager view with smooth animated morphing
 * (no teardown flicker on expand/collapse), live horizontal drag feedback for
 * swiping between rooms/cards, speaking indicator dot, alert strip, and
 * thumb-sized action buttons.
 */
class IslandOverlay(
    private val context: Context,
    private val onEvent: (String, Map<String, Any?>) -> Unit
) {
    private val windows = context.getSystemService(Context.WINDOW_SERVICE) as WindowManager
    private var root: LinearLayout? = null
    private var lp: WindowManager.LayoutParams? = null
    private var expanded = false
    private var state: Map<*, *> = emptyMap<String, Any>()
    private var selectedId: String? = null
    private var holding = false
    private var downX = 0f
    private var downY = 0f
    private var dragging = false

    private var pillRow: LinearLayout? = null
    private var statusDot: View? = null
    private var title: TextView? = null
    private var badge: TextView? = null

    private var bodyBox: LinearLayout? = null
    private var line: TextView? = null
    private var alertBar: TextView? = null
    private var dots: TextView? = null
    private var talk: TextView? = null
    private var ring: TextView? = null
    private var navigate: TextView? = null
    private var bgShape: GradientDrawable? = null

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
        lp = null
        pillRow = null
        statusDot = null
        title = null
        badge = null
        bodyBox = null
        line = null
        alertBar = null
        dots = null
        talk = null
        ring = null
        navigate = null
        bgShape = null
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

    private fun buildLayoutParams(isExpanded: Boolean): WindowManager.LayoutParams {
        val screen = context.resources.displayMetrics.widthPixels
        val width = if (isExpanded) minOf(screen - dp(16), dp(372)) else minOf(screen - dp(80), dp(220))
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
            y = dp(6)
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
            background = shape(color, 20)
            isClickable = true
            setOnClickListener { action() }
        }

    private fun build() {
        val shapeBg = GradientDrawable().apply {
            setColor(0xF5111716.toInt())
            cornerRadius = dp(24).toFloat()
            setStroke(dp(1), 0x33FFFFFF)
        }
        bgShape = shapeBg

        val box = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            background = shapeBg
            setPadding(dp(14), dp(10), dp(14), dp(10))
            isClickable = true
            setOnTouchListener { _, e -> gesture(e) }
        }

        // Compact header pill (always visible)
        val header = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        pillRow = header

        val dot = View(context).apply {
            background = shape(0xFF34D399.toInt(), 6)
        }
        statusDot = dot
        header.addView(dot, LinearLayout.LayoutParams(dp(9), dp(9)).apply {
            marginEnd = dp(8)
        })

        val heading = text(14f).apply {
            gravity = Gravity.START or Gravity.CENTER_VERTICAL
        }
        title = heading
        header.addView(heading, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f))

        val pillBadge = text(11f, 0xFF9DE6CF.toInt()).apply {
            setPadding(dp(6), 0, 0, 0)
        }
        badge = pillBadge
        header.addView(pillBadge)

        box.addView(header)

        // Expanded control deck (toggled smoothly without recreating window)
        val body = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            visibility = if (expanded) View.VISIBLE else View.GONE
            setPadding(0, dp(6), 0, 0)
        }
        bodyBox = body

        line = text(12f, 0xFFB9C6C3.toInt()).apply {
            maxLines = 2
            gravity = Gravity.START
        }.also { body.addView(it) }

        alertBar = text(12f, 0xFFFFD8C8.toInt()).apply {
            maxLines = 2
            background = shape(0xFF5A220F.toInt(), 12)
            setPadding(dp(10), dp(6), dp(10), dp(6))
            visibility = View.GONE
        }.also {
            body.addView(it, LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT
            ).apply { topMargin = dp(6) })
        }

        dots = text(11.5f, 0xFF5DCAA5.toInt()).apply {
            setPadding(0, dp(6), 0, dp(2))
        }.also { body.addView(it) }

        val row = LinearLayout(context).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(6), 0, 0)
        }
        fun addBtn(view: TextView) {
            val btnLp = LinearLayout.LayoutParams(0, dp(46), 1f)
            btnLp.setMargins(dp(3), 0, dp(3), 0)
            row.addView(view, btnLp)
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
            view.setOnClickListener { send("talkToggle") }
            addBtn(view)
        }
        ring = button("Ring", 0xFF0B6B5D.toInt()) { send("ring") }.also { addBtn(it) }
        addBtn(button("Nudge", 0xFF253230.toInt()) { send("nudge") })
        navigate = button("Nav", 0xFF253230.toInt()) { send("navigate") }.also { addBtn(it) }
        body.addView(row)

        val open = button("Open PinTalk", 0xFF1D2A28.toInt()) { send("open") }
        body.addView(
            open,
            LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, dp(38)).apply {
                topMargin = dp(8)
            }
        )

        box.addView(body)

        val layoutParams = buildLayoutParams(expanded)
        lp = layoutParams
        try {
            windows.addView(box, layoutParams)
            root = box
            update()
        } catch (_: Exception) {
            root = null
            lp = null
        }
    }

    private fun update() {
        val all = rooms()
        val index = all.indexOfFirst { it["id"] == selectedId }.coerceAtLeast(0)
        val room = all.getOrNull(index)
        val live = selectedId == state["liveId"]
        val talking = state["talking"] == true
        val name = room?.get("name") as? String ?: "PinTalk"
        val liveTitle = state["title"] as? String ?: name
        val alert = state["alert"] as? String ?: ""

        statusDot?.background = shape(
            when {
                talking -> 0xFFFF6E3B.toInt()
                alert.isNotEmpty() -> 0xFFF59E0B.toInt()
                live -> 0xFF34D399.toInt()
                else -> 0xFF6B7C79.toInt()
            },
            6
        )

        title?.text = when {
            !expanded && alert.isNotEmpty() -> alert
            !expanded && talking -> "Talking · $name"
            !expanded -> liveTitle
            live -> liveTitle
            else -> name
        }
        title?.setTextColor(
            if (!expanded && talking) 0xFFFF966B.toInt() else Color.WHITE
        )

        badge?.text = if (!expanded && all.size > 1) "${index + 1}/${all.size}" else ""

        line?.text = when {
            live -> state["line"] as? String ?: ""
            else -> "Not in this room. Swipe for others, nudge, or open PinTalk."
        }

        alertBar?.visibility = if (expanded && alert.isNotEmpty()) View.VISIBLE else View.GONE
        alertBar?.text = alert

        dots?.text = if (all.size > 1) {
            all.indices.joinToString("  ") { i -> if (i == index) "●" else "○" }
        } else {
            ""
        }

        talk?.visibility = if (live) View.VISIBLE else View.GONE
        ring?.visibility = if (live) View.VISIBLE else View.GONE
        navigate?.visibility = if (live && state["navigate"] == true) View.VISIBLE else View.GONE
        talk?.text = if (talking) "Talking" else "Talk"
        talk?.background = shape(if (talking) 0xFFE64915.toInt() else 0xFFC93A08.toInt(), 20)
    }

    private fun send(action: String) {
        onEvent(action, mapOf("id" to selectedId))
    }

    private fun release() {
        if (holding) send("talkCancel")
        holding = false
    }

    private fun setExpanded(value: Boolean) {
        if (expanded == value) return
        expanded = value
        if (!value) {
            selectedId = state["liveId"] as? String
        }
        val box = root ?: return
        val params = lp ?: return
        bodyBox?.visibility = if (value) View.VISIBLE else View.GONE
        box.setPadding(dp(14), if (value) dp(12) else dp(10), dp(14), if (value) dp(12) else dp(10))

        val screen = context.resources.displayMetrics.widthPixels
        val startW = params.width
        val endW = if (value) minOf(screen - dp(16), dp(372)) else minOf(screen - dp(80), dp(220))
        val startR = if (value) dp(24).toFloat() else dp(28).toFloat()
        val endR = if (value) dp(28).toFloat() else dp(24).toFloat()

        ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 220L
            interpolator = DecelerateInterpolator()
            addUpdateListener { anim ->
                val f = anim.animatedValue as Float
                params.width = (startW + (endW - startW) * f).toInt()
                bgShape?.cornerRadius = startR + (endR - startR) * f
                try {
                    windows.updateViewLayout(box, params)
                } catch (_: Exception) {
                }
            }
            start()
        }
        update()
    }

    private fun swipeRoom(step: Int) {
        val all = rooms()
        if (all.size < 2) return
        release()
        val index = all.indexOfFirst { it["id"] == selectedId }.coerceAtLeast(0)
        selectedId = all[(index + step + all.size) % all.size]["id"] as? String
        if (!expanded) setExpanded(true) else update()
    }

    private fun gesture(e: MotionEvent): Boolean {
        val box = root
        when (e.actionMasked) {
            MotionEvent.ACTION_OUTSIDE -> if (expanded && !holding) setExpanded(false)
            MotionEvent.ACTION_DOWN -> {
                downX = e.rawX
                downY = e.rawY
                dragging = false
            }
            MotionEvent.ACTION_MOVE -> {
                val dx = e.rawX - downX
                if (expanded && abs(dx) > dp(10)) {
                    dragging = true
                    box?.translationX = (dx * 0.22f).coerceIn(-dp(28).toFloat(), dp(28).toFloat())
                }
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                box?.animate()?.translationX(0f)?.setDuration(140)?.start()
                val dx = e.rawX - downX
                val dy = e.rawY - downY
                val far = dp(42)
                when {
                    abs(dx) > far && abs(dx) > abs(dy) -> swipeRoom(if (dx < 0) 1 else -1)
                    dy < -far && expanded -> setExpanded(false)
                    !dragging -> setExpanded(!expanded)
                }
                dragging = false
            }
        }
        return true
    }
}
