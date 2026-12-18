package com.signaldetection.app.ui.components

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.sizeIn
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.dp
import com.signaldetection.app.data.model.SatelliteInfo
import com.signaldetection.app.ui.theme.LocalFreshColors
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

/**
 * Clean, airy Mint-Teal polar GNSS skyplot displaying real-time satellite azimuth, elevation,
 * constellation color, and active fix status.
 */
@Composable
fun GnssSkyPlot(
    satellites: List<SatelliteInfo>,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current

    Box(
        modifier = modifier.fillMaxWidth(),
        contentAlignment = Alignment.Center
    ) {
        Canvas(
            modifier = Modifier
                .sizeIn(maxWidth = 270.dp, maxHeight = 270.dp)
                .fillMaxWidth(0.84f)
                .aspectRatio(1f)
        ) {
            val center = Offset(size.width / 2f, size.height / 2f)
            val maxR = (size.minDimension / 2f) - 20.dp.toPx()

            // Soft concentric radar fills
            drawCircle(
                color = colors.primarySoft.copy(alpha = if (colors.isDark) 0.35f else 0.55f),
                radius = maxR,
                center = center
            )
            drawCircle(
                color = colors.card,
                radius = maxR * 0.666f,
                center = center
            )
            drawCircle(
                color = colors.primarySoft.copy(alpha = if (colors.isDark) 0.45f else 0.7f),
                radius = maxR * 0.333f,
                center = center
            )

            // Concentric elevation rings (0°, 30°, 60°)
            val ringColor = colors.border
            val dash = PathEffect.dashPathEffect(floatArrayOf(6f, 6f), 0f)
            drawCircle(color = ringColor, radius = maxR, center = center, style = Stroke(width = 2.5f))
            drawCircle(color = ringColor, radius = maxR * 0.666f, center = center, style = Stroke(width = 2f, pathEffect = dash))
            drawCircle(color = ringColor, radius = maxR * 0.333f, center = center, style = Stroke(width = 2f, pathEffect = dash))

            // Azimuth cross-hairs (every 45°)
            for (deg in 0 until 360 step 45) {
                val rad = (deg - 90) * PI / 180.0
                val end = Offset(
                    x = center.x + (maxR * cos(rad)).toFloat(),
                    y = center.y + (maxR * sin(rad)).toFloat()
                )
                drawLine(
                    color = colors.divider,
                    start = center,
                    end = end,
                    strokeWidth = if (deg % 90 == 0) 2.2f else 1.5f
                )
            }

            // Cardinal compass labels
            val compassPaint = Paint().apply {
                isAntiAlias = true
                color = colors.textSecondary.toArgb()
                textSize = 11.dp.toPx()
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            val northPaint = Paint(compassPaint).apply {
                color = colors.primary.toArgb()
            }
            val labelOffset = maxR + 13.dp.toPx()
            drawContext.canvas.nativeCanvas.drawText("N", center.x, center.y - maxR - 5.dp.toPx(), northPaint)
            drawContext.canvas.nativeCanvas.drawText("S", center.x, center.y + labelOffset + 1.dp.toPx(), compassPaint)
            drawContext.canvas.nativeCanvas.drawText("E", center.x + labelOffset, center.y + 4.dp.toPx(), compassPaint)
            drawContext.canvas.nativeCanvas.drawText("W", center.x - labelOffset, center.y + 4.dp.toPx(), compassPaint)

            // Draw satellites
            val svidPaint = Paint().apply {
                isAntiAlias = true
                textSize = 8.5.dp.toPx()
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }

            satellites.forEach { sat ->
                val elevClamped = sat.elevationDeg.coerceIn(0f, 90f)
                val r = maxR * ((90f - elevClamped) / 90f)
                val azRad = (sat.azimuthDeg - 90f) * PI / 180.0
                val pos = Offset(
                    x = center.x + (r * cos(azRad)).toFloat(),
                    y = center.y + (r * sin(azRad)).toFloat()
                )
                val satColor = colors.constellationColor(sat.constellation)

                if (sat.usedInFix) {
                    // Glowing outer halo for satellites actively used in fix
                    drawCircle(
                        color = satColor.copy(alpha = 0.25f),
                        radius = 12.dp.toPx(),
                        center = pos
                    )
                    drawCircle(
                        color = satColor,
                        radius = 7.5.dp.toPx(),
                        center = pos
                    )
                    drawCircle(
                        color = Color.White,
                        radius = 7.5.dp.toPx(),
                        center = pos,
                        style = Stroke(width = 1.8f)
                    )
                    svidPaint.color = Color.White.toArgb()
                } else {
                    drawCircle(
                        color = colors.card,
                        radius = 7.dp.toPx(),
                        center = pos
                    )
                    drawCircle(
                        color = satColor.copy(alpha = 0.72f),
                        radius = 7.dp.toPx(),
                        center = pos,
                        style = Stroke(width = 3f)
                    )
                    svidPaint.color = satColor.toArgb()
                }

                drawContext.canvas.nativeCanvas.drawText(
                    sat.svid.toString(),
                    pos.x,
                    pos.y + 3.dp.toPx(),
                    svidPaint
                )
            }
        }
    }
}
