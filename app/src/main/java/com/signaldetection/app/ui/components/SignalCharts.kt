package com.signaldetection.app.ui.components

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.TabularNumStyle

/**
 * Clean 60-second real-time area/line signal chart with reference bands and smooth Bezier curves.
 */
@Composable
fun SignalTrendChart(
    values: List<Float>,
    minValue: Float,
    maxValue: Float,
    gridLevels: List<Float>,
    unit: String,
    accentColor: Color,
    modifier: Modifier = Modifier,
    maxPoints: Int = 30
) {
    val colors = LocalFreshColors.current
    val gridColor = colors.divider
    val dashEffect = PathEffect.dashPathEffect(floatArrayOf(8f, 8f), 0f)

    Column(modifier = modifier.fillMaxWidth()) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(148.dp)
        ) {
            // Left Y-axis labels aligned with gridLevels
            Column(
                modifier = Modifier
                    .align(Alignment.CenterStart)
                    .padding(end = 6.dp)
                    .height(136.dp),
                verticalArrangement = Arrangement.SpaceBetween
            ) {
                gridLevels.forEach { lvl ->
                    val lbl = if (lvl == lvl.toInt().toFloat()) "${lvl.toInt()}" else String.format(java.util.Locale.US, "%.1f", lvl)
                    Text(
                        text = lbl,
                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(fontSize = 10.sp),
                        color = colors.textMuted
                    )
                }
            }

            // Main Canvas
            Canvas(
                modifier = Modifier
                    .fillMaxSize()
                    .padding(start = 34.dp, end = 12.dp, top = 8.dp, bottom = 8.dp)
            ) {
                val w = size.width
                val h = size.height
                val range = (maxValue - minValue).coerceAtLeast(1f)

                fun yFor(v: Float): Float {
                    val norm = ((v - minValue) / range).coerceIn(0f, 1f)
                    return h - norm * h
                }

                // Draw dashed horizontal grid lines
                gridLevels.forEach { lvl ->
                    val y = yFor(lvl)
                    drawLine(
                        color = gridColor,
                        start = Offset(0f, y),
                        end = Offset(w, y),
                        strokeWidth = 2f,
                        pathEffect = dashEffect
                    )
                }

                if (values.isEmpty()) return@Canvas

                val pts = values.takeLast(maxPoints)
                val count = pts.size
                val slotStep = w / (maxPoints - 1).coerceAtLeast(1)
                val startX = w - (count - 1) * slotStep

                val offsets = pts.mapIndexed { idx, v ->
                    Offset(
                        x = (startX + idx * slotStep).coerceIn(0f, w),
                        y = yFor(v)
                    )
                }

                if (offsets.size == 1) {
                    val p = offsets.first()
                    drawCircle(color = accentColor.copy(alpha = 0.22f), radius = 14f, center = p)
                    drawCircle(color = accentColor, radius = 6f, center = p)
                    return@Canvas
                }

                val linePath = Path().apply {
                    moveTo(offsets.first().x, offsets.first().y)
                    for (i in 0 until offsets.size - 1) {
                        val p0 = offsets[i]
                        val p1 = offsets[i + 1]
                        val midX = (p0.x + p1.x) / 2f
                        cubicTo(midX, p0.y, midX, p1.y, p1.x, p1.y)
                    }
                }

                val fillPath = Path().apply {
                    addPath(linePath)
                    lineTo(offsets.last().x, h)
                    lineTo(offsets.first().x, h)
                    close()
                }

                drawPath(
                    path = fillPath,
                    brush = Brush.verticalGradient(
                        colors = listOf(
                            accentColor.copy(alpha = if (colors.isDark) 0.30f else 0.22f),
                            accentColor.copy(alpha = 0.01f)
                        ),
                        startY = 0f,
                        endY = h
                    )
                )

                drawPath(
                    path = linePath,
                    color = accentColor,
                    style = Stroke(
                        width = 5f,
                        cap = StrokeCap.Round,
                        join = StrokeJoin.Round
                    )
                )

                // Current value indicator halo on rightmost point
                val last = offsets.last()
                drawCircle(color = accentColor.copy(alpha = 0.22f), radius = 13f, center = last)
                drawCircle(color = colors.card, radius = 7.5f, center = last)
                drawCircle(color = accentColor, radius = 5f, center = last)
            }
        }

        Spacer(modifier = Modifier.height(4.dp))
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(start = 34.dp, end = 8.dp),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            listOf("1分钟前", "40s前", "20s前", "现在 ($unit)").forEach { tick ->
                Text(
                    text = tick,
                    style = MaterialTheme.typography.labelSmall.copy(fontSize = 10.sp),
                    color = colors.textMuted
                )
            }
        }
    }
}
