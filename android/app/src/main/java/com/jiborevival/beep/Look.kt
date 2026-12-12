package com.jiborevival.beep

import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.util.TypedValue
import android.view.View
import android.widget.TextView

/** 5x1 colours (5x1.com) and BEep's sticker surfaces, shared by every screen. */
object Look {
    val backdrop = Color.parseColor("#0B1F2B")
    val accent = Color.parseColor("#2CC7F2")
    val fill = Color.parseColor("#0A9ED8")
    val onFill = Color.WHITE
    val text = Color.parseColor("#EAF6FB")
    val muted = Color.parseColor("#A9C6D4")
    val red = Color.parseColor("#FF8A80")

    fun Context.dp(value: Number) = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), resources.displayMetrics).toInt()

    /** Navy panel with a sticker outline, like BEacon's cards. */
    fun glass(context: Context, radius: Number, alpha: Int = 0xD9) = GradientDrawable().apply {
        cornerRadius = context.dp(radius).toFloat()
        setColor(Color.argb(alpha, 0x11, 0x2D, 0x3D))
        setStroke(context.dp(2), Color.parseColor("#1D4558"))
    }

    fun pill(context: Context, color: Int) = GradientDrawable().apply { cornerRadius = context.dp(999).toFloat(); setColor(color) }

    fun TextView.style(size: Number, color: Int = Look.text, bold: Boolean = false): TextView {
        setTextSize(TypedValue.COMPLEX_UNIT_SP, size.toFloat())
        setTextColor(color)
        typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
        return this
    }

    fun View.pad(context: Context, horizontal: Number, vertical: Number) =
        setPadding(context.dp(horizontal), context.dp(vertical), context.dp(horizontal), context.dp(vertical))
}
