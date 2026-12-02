package com.replaymac.companion.data.demo

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.util.Base64
import java.io.ByteArrayOutputStream

/** Draws a demo clip's thumbnail as base64 JPEG, the form ReplayMac sends, or null if it can't. */
fun interface DemoThumbnailRenderer {
    fun render(clipId: String, isScreenshot: Boolean): String?
}

/** A 320x180 gradient, its hue picked by the clip id, with a play or camera glyph in the middle. */
object GradientThumbnailRenderer : DemoThumbnailRenderer {
    private const val WIDTH = 320
    private const val HEIGHT = 180
    private const val JPEG_QUALITY = 80

    override fun render(clipId: String, isScreenshot: Boolean): String? = runCatching {
        val bitmap = Bitmap.createBitmap(WIDTH, HEIGHT, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawGradient(canvas, hue = hueFor(clipId))
        if (isScreenshot) {
            drawCameraGlyph(canvas)
        } else {
            drawPlayGlyph(canvas)
        }
        val jpeg = ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, out)
            out.toByteArray()
        }
        bitmap.recycle()
        Base64.encodeToString(jpeg, Base64.NO_WRAP)
    }.getOrNull()

    /** Stable for a clip, so its thumbnail looks the same every time it's drawn. */
    private fun hueFor(clipId: String): Float = Math.floorMod(clipId.hashCode() * 47, 360).toFloat()

    private fun drawGradient(canvas: Canvas, hue: Float) {
        val light = Color.HSVToColor(floatArrayOf(hue, 0.6f, 0.85f))
        val dark = Color.HSVToColor(floatArrayOf((hue + 40f) % 360f, 0.75f, 0.3f))
        val paint = Paint().apply {
            shader = LinearGradient(0f, 0f, WIDTH.toFloat(), HEIGHT.toFloat(), light, dark, Shader.TileMode.CLAMP)
        }
        canvas.drawRect(0f, 0f, WIDTH.toFloat(), HEIGHT.toFloat(), paint)
    }

    private fun drawPlayGlyph(canvas: Canvas) {
        val centerX = WIDTH / 2f
        val centerY = HEIGHT / 2f
        val disc = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(80, 255, 255, 255) }
        canvas.drawCircle(centerX, centerY, 34f, disc)
        val triangle = Path().apply {
            moveTo(centerX - 10f, centerY - 16f)
            lineTo(centerX + 18f, centerY)
            lineTo(centerX - 10f, centerY + 16f)
            close()
        }
        canvas.drawPath(triangle, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE })
    }

    private fun drawCameraGlyph(canvas: Canvas) {
        val centerX = WIDTH / 2f
        val centerY = HEIGHT / 2f
        val disc = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(80, 255, 255, 255) }
        canvas.drawCircle(centerX, centerY, 34f, disc)
        val white = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        val body = RectF(centerX - 17f, centerY - 10f, centerX + 17f, centerY + 13f)
        canvas.drawRoundRect(body, 4f, 4f, white)
        val viewfinder = RectF(centerX - 7f, centerY - 15f, centerX + 7f, centerY - 8f)
        canvas.drawRoundRect(viewfinder, 2.5f, 2.5f, white)
        val lensCutout = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.argb(150, 24, 24, 28) }
        canvas.drawCircle(centerX, centerY + 1.5f, 6.5f, lensCutout)
        canvas.drawCircle(centerX, centerY + 1.5f, 3.2f, white)
    }
}
