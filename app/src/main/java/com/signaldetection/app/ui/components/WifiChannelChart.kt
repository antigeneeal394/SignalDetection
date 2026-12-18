package com.signaldetection.app.ui.components

import android.graphics.Paint
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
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
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.unit.dp
import com.signaldetection.app.data.model.WifiAccessPoint
import com.signaldetection.app.data.model.WifiBandFilter
import com.signaldetection.app.data.util.SignalConverters
import com.signaldetection.app.ui.theme.ChannelPalette
import com.signaldetection.app.ui.theme.LocalFreshColors
import kotlin.math.abs

/**
 * Clean, anti-overlap WiFi channel spectrum graph supporting 2.4G, 5G, 6G, and combined ALL view.
 */
@Composable
fun WifiChannelSpectrumChart(
    accessPoints: List<WifiAccessPoint>,
    bandFilter: WifiBandFilter,
    privacyMask: Boolean,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    val filtered = when (bandFilter) {
        WifiBandFilter.ALL -> accessPoints
        else -> accessPoints.filter { it.band == bandFilter }
    }

    if (filtered.isEmpty()) {
        Box(
            modifier = modifier
                .fillMaxWidth()
                .height(185.dp),
            contentAlignment = Alignment.Center
        ) {
            Text(
                text = "当前频段暂无扫描到的 WiFi 信号",
                style = MaterialTheme.typography.bodyMedium,
                color = colors.textMuted
            )
        }
        return
    }

    // Build clean logical X-axis slots so 2.4G and 5G channels never squish together
    val axisChannels: List<Int> = when (bandFilter) {
        WifiBandFilter.BAND_24G -> (1..13).toList()
        WifiBandFilter.BAND_5G -> {
            val active = filtered.map { it.channel }.distinct().sorted()
            val defaults = listOf(36, 40, 44, 48, 52, 64, 149, 153, 157, 161, 165)
            (active + defaults).distinct().sorted()
        }
        WifiBandFilter.BAND_6G -> {
            val active = filtered.map { it.channel }.distinct().sorted()
            if (active.size >= 4) active else (active + listOf(1, 33, 65, 97)).distinct().sorted()
        }
        WifiBandFilter.ALL -> {
            val ch24 = listOf(1, 3, 6, 9, 11, 13)
            val ch5 = filtered.filter { it.band == WifiBandFilter.BAND_5G }
                .map { it.channel }.distinct().sorted().ifEmpty { listOf(36, 44, 149, 157) }
            val ch6 = filtered.filter { it.band == WifiBandFilter.BAND_6G }
                .map { it.channel }.distinct().sorted()
            (ch24 + ch5 + ch6).distinct()
        }
    }

    // Group co-channel same-SSID APs for clean, non-overlapping peak labels
    data class LabelCluster(
        val channel: Int,
        val band: WifiBandFilter,
        val ssidLabel: String,
        val peakRssi: Int,
        val color: Color
    )

    val ssidColorMap = mutableMapOf<String, Color>()
    fun colorForAp(ap: WifiAccessPoint): Color {
        val key = ap.ssid.ifBlank { ap.bssid }
        return ssidColorMap.getOrPut(key) {
            ChannelPalette[abs(key.hashCode()) % ChannelPalette.size]
        }
    }

    val clusters = filtered
        .groupBy { Triple(it.band, it.channel, it.ssid.ifBlank { "<隐藏>" }) }
        .values
        .map { group ->
            val top = group.maxBy { it.rssi }
            val rawName = top.ssid.ifBlank { "<隐藏>" }
            val displayName = if (rawName == "<隐藏>") rawName else SignalConverters.maskIfPrivate(rawName, privacyMask, 3)
            val suffix = if (group.size > 1) " ×${group.size}" else ""
            val shortName = if (displayName.length > 11) displayName.take(10) + "…" else displayName
            LabelCluster(
                channel = top.channel,
                band = top.band,
                ssidLabel = shortName + suffix,
                peakRssi = top.rssi,
                color = colorForAp(top)
            )
        }
        .sortedByDescending { it.peakRssi }

    Canvas(
        modifier = modifier
            .fillMaxWidth()
            .height(210.dp)
    ) {
        val leftPad = 36.dp.toPx()
        val rightPad = 14.dp.toPx()
        val topPad = 24.dp.toPx()
        val bottomPad = 26.dp.toPx()

        val chartW = (size.width - leftPad - rightPad).coerceAtLeast(1f)
        val chartH = (size.height - topPad - bottomPad).coerceAtLeast(1f)
        val baseY = topPad + chartH

        val minDbm = -100f
        val maxDbm = -30f

        fun yForDbm(dbm: Int): Float {
            val clamped = dbm.toFloat().coerceIn(minDbm, maxDbm)
            val ratio = (clamped - minDbm) / (maxDbm - minDbm)
            return baseY - ratio * chartH
        }

        fun xForChannel(ch: Int): Float {
            if (axisChannels.size <= 1) return leftPad + chartW / 2f
            val idx = axisChannels.indexOf(ch)
            val pos = if (idx >= 0) {
                idx.toFloat()
            } else {
                // Interpolate closest position
                val lowerIdx = axisChannels.indexOfLast { it < ch }
                val upperIdx = axisChannels.indexOfFirst { it > ch }
                when {
                    lowerIdx < 0 -> 0f
                    upperIdx < 0 -> (axisChannels.size - 1).toFloat()
                    else -> {
                        val frac = (ch - axisChannels[lowerIdx]).toFloat() /
                            (axisChannels[upperIdx] - axisChannels[lowerIdx]).coerceAtLeast(1)
                        lowerIdx + frac
                    }
                }
            }
            val padSlots = 1.1f
            val usableW = chartW
            return leftPad + ((pos + padSlots * 0.5f) / (axisChannels.size - 1 + padSlots)) * usableW
        }

        val gridPaint = Paint().apply {
            isAntiAlias = true
            color = colors.textMuted.toArgb()
            textSize = 10.dp.toPx()
            textAlign = Paint.Align.RIGHT
        }

        val dash = PathEffect.dashPathEffect(floatArrayOf(8f, 8f), 0f)
        val dbmLines = listOf(-40, -60, -80, -100)
        dbmLines.forEach { lvl ->
            val y = yForDbm(lvl)
            drawLine(
                color = colors.divider,
                start = Offset(leftPad, y),
                end = Offset(size.width - rightPad, y),
                strokeWidth = 2f,
                pathEffect = if (lvl == -100) null else dash
            )
            drawContext.canvas.nativeCanvas.drawText(
                "$lvl",
                leftPad - 6.dp.toPx(),
                y + 3.5.dp.toPx(),
                gridPaint
            )
        }

        // Draw parabolic bell curve for each AP
        val slotW = chartW / (axisChannels.size + 1).coerceAtLeast(2)
        filtered.forEach { ap ->
            val cx = xForChannel(ap.channel)
            val peakY = yForDbm(ap.rssi)
            val halfSpan = when (ap.bandwidthMhz) {
                160 -> (slotW * 2.1f).coerceIn(28.dp.toPx(), chartW * 0.24f)
                80 -> (slotW * 1.45f).coerceIn(22.dp.toPx(), chartW * 0.18f)
                40 -> (slotW * 1.1f).coerceIn(18.dp.toPx(), chartW * 0.14f)
                else -> (slotW * 0.78f).coerceIn(14.dp.toPx(), chartW * 0.10f)
            }
            val startX = (cx - halfSpan).coerceAtLeast(leftPad)
            val endX = (cx + halfSpan).coerceAtMost(size.width - rightPad)
            val color = colorForAp(ap)

            val curvePath = Path().apply {
                moveTo(startX, baseY)
                cubicTo(
                    cx - halfSpan * 0.45f, baseY,
                    cx - halfSpan * 0.35f, peakY,
                    cx, peakY
                )
                cubicTo(
                    cx + halfSpan * 0.35f, peakY,
                    cx + halfSpan * 0.45f, baseY,
                    endX, baseY
                )
            }

            val fillPath = Path().apply {
                addPath(curvePath)
                lineTo(startX, baseY)
                close()
            }

            drawPath(
                path = fillPath,
                brush = Brush.verticalGradient(
                    colors = listOf(
                        color.copy(alpha = if (colors.isDark) 0.28f else 0.20f),
                        color.copy(alpha = 0.02f)
                    ),
                    startY = peakY,
                    endY = baseY
                )
            )
            drawPath(
                path = curvePath,
                color = color.copy(alpha = 0.9f),
                style = Stroke(width = 3.5f, cap = StrokeCap.Round)
            )
        }

        // Anti-overlap peak labels
        val labelPaint = Paint().apply {
            isAntiAlias = true
            textSize = 10.dp.toPx()
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val placedBoxes = mutableListOf<Pair<Float, Float>>() // (x, y)
        clusters.take(10).forEach { cluster ->
            val cx = xForChannel(cluster.channel)
            var ly = yForDbm(cluster.peakRssi) - 6.dp.toPx()
            // Nudge upward if colliding with a previously placed label
            var attempts = 0
            while (attempts < 4 && placedBoxes.any { (px, py) ->
                    abs(px - cx) < 48.dp.toPx() && abs(py - ly) < 13.dp.toPx()
                }
            ) {
                ly -= 12.dp.toPx()
                attempts++
            }
            ly = ly.coerceAtLeast(11.dp.toPx())
            placedBoxes.add(cx to ly)
            labelPaint.color = cluster.color.toArgb()
            drawContext.canvas.nativeCanvas.drawText(
                cluster.ssidLabel,
                cx.coerceIn(leftPad + 28.dp.toPx(), size.width - rightPad - 28.dp.toPx()),
                ly,
                labelPaint
            )
        }

        // X-axis channel ticks
        val xTickPaint = Paint().apply {
            isAntiAlias = true
            color = colors.textMuted.toArgb()
            textSize = 10.dp.toPx()
            textAlign = Paint.Align.CENTER
        }
        val maxTicks = 9
        val step = if (axisChannels.size > maxTicks) (axisChannels.size + maxTicks - 1) / maxTicks else 1
        axisChannels.forEachIndexed { idx, ch ->
            if (idx % step == 0 || idx == axisChannels.lastIndex) {
                val x = xForChannel(ch)
                drawContext.canvas.nativeCanvas.drawText(
                    "$ch",
                    x,
                    size.height - 6.dp.toPx(),
                    xTickPaint
                )
            }
        }
    }
}
