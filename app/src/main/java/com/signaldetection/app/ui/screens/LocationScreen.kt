package com.signaldetection.app.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Check
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.signaldetection.app.data.model.GnssConstellation
import com.signaldetection.app.data.model.SatelliteInfo
import com.signaldetection.app.data.model.SignalUiState
import com.signaldetection.app.data.util.SignalConverters
import com.signaldetection.app.ui.components.FreshCard
import com.signaldetection.app.ui.components.GnssSkyPlot
import com.signaldetection.app.ui.components.InfoBanner
import com.signaldetection.app.ui.components.MetricTile
import com.signaldetection.app.ui.components.PillToggleChip
import com.signaldetection.app.ui.components.SectionHeader
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.TabularNumStyle
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun LocationScreen(
    uiState: SignalUiState,
    onToggleUsedOnly: (Boolean) -> Unit,
    onOpenNmeaSheet: () -> Unit,
    onCopyCoordinates: () -> Unit,
    onRequestPermissions: () -> Unit,
    onEnableDemoMode: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    val loc = uiState.location
    val privacy = uiState.settings.privacyMaskEnabled

    val displayedSatellites = if (uiState.locationUsedOnlyFilter) {
        loc.satellites.filter { it.usedInFix }
    } else {
        loc.satellites
    }

    val usedCount = loc.satellites.count { it.usedInFix }
    val totalCount = loc.satellites.size

    LazyColumn(
        modifier = modifier.fillMaxSize(),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (!uiState.settings.demoMode && !uiState.hasLocationPermission) {
            item(key = "loc_perm") {
                PermissionPromptCard(
                    onGrantClick = onRequestPermissions,
                    onDemoClick = onEnableDemoMode
                )
            }
        }

        // Location Data Card
        item(key = "loc_data") {
            FreshCard {
                SectionHeader(
                    title = "定位数据",
                    subtitle = loc.fixTimestampMs?.let {
                        val fmt = SimpleDateFormat("HH:mm:ss", Locale.getDefault())
                        "最近更新 ${fmt.format(Date(it))} · 离线卫星定位"
                    } ?: "离线 GNSS 直连定位（无需联网）",
                    trailing = {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Box(
                                modifier = Modifier
                                    .clip(RoundedCornerShape(8.dp))
                                    .background(colors.primarySoft)
                                    .padding(horizontal = 8.dp, vertical = 4.dp)
                            ) {
                                Text(
                                    text = loc.coordinateType,
                                    style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.primary
                                )
                            }
                            if (loc.latitude != null && loc.longitude != null) {
                                IconButton(
                                    onClick = onCopyCoordinates,
                                    modifier = Modifier.size(32.dp)
                                ) {
                                    Icon(
                                        imageVector = Icons.Outlined.ContentCopy,
                                        contentDescription = "复制坐标",
                                        tint = colors.textMuted,
                                        modifier = Modifier.size(17.dp)
                                    )
                                }
                            }
                        }
                    }
                )
                Spacer(modifier = Modifier.height(12.dp))

                if (!loc.locationServiceEnabled && !uiState.settings.demoMode) {
                    InfoBanner(
                        text = "系统定位服务未开启，请在系统设置中打开位置信息开关以接收卫星信号。",
                        isWarning = true
                    )
                    Spacer(modifier = Modifier.height(10.dp))
                }

                // Clean 2-column grid of location telemetry
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    MetricTile(
                        label = "经度",
                        value = SignalConverters.maskCoordinate(loc.longitude, privacy),
                        modifier = Modifier.weight(1f),
                        valueColor = colors.primary
                    )
                    MetricTile(
                        label = "纬度",
                        value = SignalConverters.maskCoordinate(loc.latitude, privacy),
                        modifier = Modifier.weight(1f),
                        valueColor = colors.primary
                    )
                }
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    MetricTile("定位方式", loc.provider, Modifier.weight(1f))
                    MetricTile(
                        "精度",
                        loc.accuracyMeters?.let { String.format(Locale.US, "%.1f 米", it) } ?: "-",
                        Modifier.weight(1f)
                    )
                    MetricTile(
                        "高度",
                        loc.altitudeMeters?.let { String.format(Locale.US, "%.1f 米", it) } ?: "-",
                        Modifier.weight(1f)
                    )
                }
                Spacer(modifier = Modifier.height(8.dp))
                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    MetricTile(
                        "方位",
                        SignalConverters.bearingToCompass(loc.bearingDeg),
                        Modifier.weight(1f)
                    )
                    MetricTile(
                        "速度",
                        loc.speedMps?.let { String.format(Locale.US, "%.1f km/h", it * 3.6f) } ?: "-",
                        Modifier.weight(1f)
                    )
                }
                Spacer(modifier = Modifier.height(8.dp))
                MetricTile(
                    label = "GNSS 硬件",
                    value = loc.gnssHardware,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }

        // NMEA Viewer Button (matching Screenshot 2 NMEA pill)
        item(key = "nmea_btn") {
            OutlinedButton(
                onClick = onOpenNmeaSheet,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(46.dp),
                shape = RoundedCornerShape(16.dp),
                border = BorderStroke(1.dp, colors.primary.copy(alpha = 0.5f)),
                colors = androidx.compose.material3.ButtonDefaults.outlinedButtonColors(
                    containerColor = colors.card,
                    contentColor = colors.primary
                )
            ) {
                Icon(
                    imageVector = Icons.Outlined.Terminal,
                    contentDescription = null,
                    modifier = Modifier.size(18.dp)
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "NMEA 原始报文 (${loc.nmeaLogs.size})",
                    style = MaterialTheme.typography.titleSmall.merge(TabularNumStyle).copy(
                        fontWeight = FontWeight.SemiBold
                    )
                )
            }
        }

        // Satellite Sky Plot Card
        item(key = "skyplot_card") {
            val constellations = listOf(
                GnssConstellation.GPS,
                GnssConstellation.BEIDOU,
                GnssConstellation.GLONASS,
                GnssConstellation.GALILEO,
                GnssConstellation.QZSS
            )

            FreshCard {
                SectionHeader(
                    title = "卫星星空图",
                    subtitle = "实心光圈表示参与定位，空心表示已捕获",
                    trailing = {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(colors.primarySoft)
                                .padding(horizontal = 10.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = "$usedCount / $totalCount 颗",
                                style = MaterialTheme.typography.labelMedium.merge(TabularNumStyle).copy(
                                    fontWeight = FontWeight.Bold
                                ),
                                color = colors.primary
                            )
                        }
                    }
                )
                Spacer(modifier = Modifier.height(12.dp))

                // Constellation legend pills
                FlowRow(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(6.dp),
                    verticalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    constellations.forEach { c ->
                        val cAll = loc.satellites.filter { it.constellation == c }
                        val cUsed = cAll.count { it.usedInFix }
                        val dotColor = colors.constellationColor(c)
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(colors.subtleTile)
                                .border(0.7.dp, colors.divider, RoundedCornerShape(50))
                                .padding(horizontal = 9.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(7.dp)
                                    .clip(CircleShape)
                                    .background(dotColor)
                            )
                            Spacer(modifier = Modifier.width(5.dp))
                            Text(
                                text = "${c.shortName} $cUsed/${cAll.size}",
                                style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                                color = colors.textPrimary
                            )
                        }
                    }
                }

                Spacer(modifier = Modifier.height(12.dp))
                GnssSkyPlot(satellites = loc.satellites)
            }
        }

        // Satellite List Table Card
        item(key = "sat_list") {
            FreshCard {
                SectionHeader(
                    title = "卫星列表",
                    trailing = {
                        Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                            PillToggleChip(
                                text = "全部",
                                selected = !uiState.locationUsedOnlyFilter,
                                onClick = { onToggleUsedOnly(false) }
                            )
                            PillToggleChip(
                                text = "已使用",
                                selected = uiState.locationUsedOnlyFilter,
                                onClick = { onToggleUsedOnly(true) }
                            )
                        }
                    }
                )
                Spacer(modifier = Modifier.height(12.dp))

                if (displayedSatellites.isEmpty()) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(12.dp))
                            .background(colors.subtleTile)
                            .padding(vertical = 20.dp),
                        contentAlignment = Alignment.Center
                    ) {
                        Text(
                            text = "室外开阔环境下可更快搜星定位",
                            style = MaterialTheme.typography.bodyMedium,
                            color = colors.textMuted
                        )
                    }
                } else {
                    Row(
                        modifier = Modifier
                            .fillMaxWidth()
                            .clip(RoundedCornerShape(10.dp))
                            .background(colors.subtleTile)
                            .padding(horizontal = 8.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        SatHeader("类型/ID", Modifier.weight(1.25f), TextAlign.Start)
                        SatHeader("方位/高度", Modifier.weight(1.45f))
                        SatHeader("MHz", Modifier.weight(1.1f))
                        SatHeader("信噪比", Modifier.weight(0.95f))
                        SatHeader("历/星/用", Modifier.weight(1.05f), TextAlign.End)
                    }
                    Spacer(modifier = Modifier.height(4.dp))

                    displayedSatellites.forEachIndexed { idx, sat ->
                        SatelliteTableRow(sat = sat)
                        if (idx < displayedSatellites.lastIndex) {
                            HorizontalDivider(thickness = 0.6.dp, color = colors.divider)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun SatHeader(
    text: String,
    modifier: Modifier,
    align: TextAlign = TextAlign.Center
) {
    val colors = LocalFreshColors.current
    Text(
        text = text,
        style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
        color = colors.textMuted,
        textAlign = align,
        maxLines = 1,
        modifier = modifier
    )
}

@Composable
private fun SatelliteTableRow(sat: SatelliteInfo) {
    val colors = LocalFreshColors.current
    val cColor = colors.constellationColor(sat.constellation)

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 8.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        // Constellation + SVID
        Row(
            modifier = Modifier.weight(1.25f),
            verticalAlignment = Alignment.CenterVertically
        ) {
            Box(
                modifier = Modifier
                    .size(7.dp)
                    .clip(CircleShape)
                    .background(cColor)
            )
            Spacer(modifier = Modifier.width(5.dp))
            Text(
                text = "${sat.constellation.shortName} ${sat.svid}",
                style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle).copy(
                    fontWeight = FontWeight.SemiBold
                ),
                color = colors.textPrimary,
                maxLines = 1
            )
        }

        // Azimuth / Elevation
        Text(
            text = String.format(Locale.US, "%.0f° / %.0f°", sat.azimuthDeg, sat.elevationDeg),
            style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle),
            color = colors.textSecondary,
            textAlign = TextAlign.Center,
            modifier = Modifier.weight(1.45f),
            maxLines = 1
        )

        // Carrier Frequency
        Text(
            text = sat.carrierFrequencyMhz?.let { String.format(Locale.US, "%.1f", it) } ?: "-",
            style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle),
            color = colors.textSecondary,
            textAlign = TextAlign.Center,
            modifier = Modifier.weight(1.1f),
            maxLines = 1
        )

        // CN0
        val snrColor = when {
            sat.cn0DbHz >= 35f -> colors.excellent
            sat.cn0DbHz >= 25f -> colors.good
            sat.cn0DbHz > 0f -> colors.fair
            else -> colors.textMuted
        }
        Text(
            text = String.format(Locale.US, "%.1f", sat.cn0DbHz),
            style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle).copy(
                fontWeight = FontWeight.SemiBold
            ),
            color = snrColor,
            textAlign = TextAlign.Center,
            modifier = Modifier.weight(0.95f),
            maxLines = 1
        )

        // Almanac / Ephemeris / Used flags
        Row(
            modifier = Modifier.weight(1.05f),
            horizontalArrangement = Arrangement.End,
            verticalAlignment = Alignment.CenterVertically
        ) {
            FlagIndicator(sat.hasAlmanac)
            Spacer(modifier = Modifier.width(3.dp))
            FlagIndicator(sat.hasEphemeris)
            Spacer(modifier = Modifier.width(3.dp))
            FlagIndicator(sat.usedInFix, highlight = true)
        }
    }
}

@Composable
private fun FlagIndicator(active: Boolean, highlight: Boolean = false) {
    val colors = LocalFreshColors.current
    if (active) {
        Icon(
            imageVector = Icons.Outlined.Check,
            contentDescription = null,
            tint = if (highlight) colors.excellent else colors.primary,
            modifier = Modifier.size(13.dp)
        )
    } else {
        Text(
            text = "-",
            style = MaterialTheme.typography.labelSmall.copy(fontSize = 11.sp),
            color = colors.textMuted,
            textAlign = TextAlign.Center,
            modifier = Modifier.width(13.dp)
        )
    }
}
