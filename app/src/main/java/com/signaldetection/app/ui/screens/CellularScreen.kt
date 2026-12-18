package com.signaldetection.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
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
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.FileDownload
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.SimCard
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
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
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.signaldetection.app.data.model.CellularMetricType
import com.signaldetection.app.data.model.NeighborCellInfo
import com.signaldetection.app.data.model.SignalUiState
import com.signaldetection.app.data.model.SimSlotState
import com.signaldetection.app.data.util.SignalConverters
import com.signaldetection.app.ui.components.FreshCard
import com.signaldetection.app.ui.components.InfoBanner
import com.signaldetection.app.ui.components.MetricTile
import com.signaldetection.app.ui.components.SectionHeader
import com.signaldetection.app.ui.components.SignalBarsIndicator
import com.signaldetection.app.ui.components.SignalQualityBadge
import com.signaldetection.app.ui.components.SignalTrendChart
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.TabularNumStyle
import java.util.Locale

@Composable
fun CellularScreen(
    uiState: SignalUiState,
    onSelectSlot: (Int) -> Unit,
    onSelectMetric: (CellularMetricType) -> Unit,
    onShowMetricGuide: () -> Unit,
    onExportText: () -> Unit,
    onCopyReport: () -> Unit,
    onRequestPermissions: () -> Unit,
    onEnableDemoMode: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    val privacy = uiState.settings.privacyMaskEnabled
    val selectedSlot = uiState.simSlots.getOrNull(uiState.selectedSimSlot) ?: SimSlotState(0)

    LazyColumn(
        modifier = modifier.fillMaxSize(),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // Permission banner if real mode & missing permissions
        if (!uiState.settings.demoMode && (!uiState.hasLocationPermission || !uiState.hasPhoneStatePermission)) {
            item(key = "perm_banner") {
                PermissionPromptCard(
                    onGrantClick = onRequestPermissions,
                    onDemoClick = onEnableDemoMode
                )
            }
        }

        // Dual SIM Segmented Switcher (卡槽 1 / 卡槽 2)
        item(key = "sim_switcher") {
            DualSimSegmentedBar(
                slots = uiState.simSlots,
                selectedIndex = uiState.selectedSimSlot,
                onSelect = onSelectSlot
            )
        }

        // Network Operator Hero Card
        item(key = "operator_card") {
            OperatorHeroCard(slot = selectedSlot, privacyMask = privacy)
        }

        // Serving Cell Card
        item(key = "serving_cell") {
            ServingCellCard(
                slot = selectedSlot,
                latitude = uiState.location.latitude,
                longitude = uiState.location.longitude,
                privacyMask = privacy
            )
        }

        // Signal Strength Trend Chart Card
        item(key = "signal_strength") {
            CellularSignalTrendCard(
                slot = selectedSlot,
                selectedMetric = uiState.selectedCellularMetric,
                onSelectMetric = onSelectMetric,
                onShowGuide = onShowMetricGuide
            )
        }

        // Neighbor Cells Card
        item(key = "neighbor_cells") {
            NeighborCellsCard(neighbors = selectedSlot.neighborCells)
        }

        // Offline Export Bar (matching Screenshot 4 bottom export action)
        item(key = "export_bar") {
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .padding(top = 2.dp, bottom = 10.dp),
                horizontalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Button(
                    onClick = onExportText,
                    modifier = Modifier
                        .weight(1f)
                        .height(48.dp),
                    shape = RoundedCornerShape(16.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = colors.primary,
                        contentColor = if (colors.isDark) Color(0xFF042F2E) else Color.White
                    )
                ) {
                    Icon(
                        imageVector = Icons.Outlined.FileDownload,
                        contentDescription = null,
                        modifier = Modifier.size(18.dp)
                    )
                    Spacer(modifier = Modifier.width(6.dp))
                    Text(
                        text = "当前状态导出（文本）",
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold)
                    )
                }
                OutlinedButton(
                    onClick = onCopyReport,
                    modifier = Modifier.height(48.dp),
                    shape = RoundedCornerShape(16.dp),
                    border = androidx.compose.foundation.BorderStroke(1.dp, colors.border),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = colors.primary)
                ) {
                    Icon(
                        imageVector = Icons.Outlined.ContentCopy,
                        contentDescription = "复制报告",
                        modifier = Modifier.size(18.dp)
                    )
                }
            }
        }
    }
}

@Composable
private fun DualSimSegmentedBar(
    slots: List<SimSlotState>,
    selectedIndex: Int,
    onSelect: (Int) -> Unit
) {
    val colors = LocalFreshColors.current
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(colors.card)
            .border(1.dp, colors.border, RoundedCornerShape(16.dp))
            .padding(4.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp)
    ) {
        slots.forEachIndexed { index, slot ->
            val selected = index == selectedIndex
            val bg = if (selected) colors.primary else Color.Transparent
            val fg = if (selected) {
                if (colors.isDark) Color(0xFF042F2E) else Color.White
            } else {
                colors.textSecondary
            }
            val subFg = if (selected) fg.copy(alpha = 0.85f) else colors.textMuted

            Row(
                modifier = Modifier
                    .weight(1f)
                    .clip(RoundedCornerShape(12.dp))
                    .background(bg)
                    .clickable { onSelect(index) }
                    .padding(horizontal = 10.dp, vertical = 9.dp),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.Center
            ) {
                Icon(
                    imageVector = Icons.Outlined.SimCard,
                    contentDescription = null,
                    tint = fg,
                    modifier = Modifier.size(16.dp)
                )
                Spacer(modifier = Modifier.width(6.dp))
                Column(horizontalAlignment = Alignment.Start) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(
                            text = "卡槽 ${index + 1}",
                            style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                            color = fg
                        )
                        if (slot.isDefaultData && slot.hasSim) {
                            Spacer(modifier = Modifier.width(4.dp))
                            Box(
                                modifier = Modifier
                                    .size(6.dp)
                                    .clip(CircleShape)
                                    .background(if (selected) fg else colors.primary)
                            )
                        }
                    }
                    Text(
                        text = if (slot.hasSim) slot.carrierName else "未插卡",
                        style = MaterialTheme.typography.labelSmall,
                        color = subFg,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                }
            }
        }
    }
}

@Composable
private fun OperatorHeroCard(
    slot: SimSlotState,
    privacyMask: Boolean
) {
    val colors = LocalFreshColors.current
    val rsrp = slot.servingCell.rsrp
    val quality = SignalConverters.gradeRsrp(rsrp)
    val bars = SignalConverters.rsrpToBars(rsrp)
    val brandKey = SignalConverters.carrierBrandKey(slot.carrierName, slot.mnc)

    val (brandBg, brandFg, brandTag) = when (brandKey) {
        "CMCC" -> Triple(Color(0xFFE0F2FE), Color(0xFF0284C7), "移动")
        "CUCC" -> Triple(Color(0xFFFFF1F2), Color(0xFFE11D48), "联通")
        "CTCC" -> Triple(Color(0xFFEFF6FF), Color(0xFF2563EB), "电信")
        "CBN" -> Triple(Color(0xFFECFDF5), Color(0xFF059669), "广电")
        else -> Triple(colors.primarySoft, colors.primary, "SIM")
    }

    FreshCard {
        SectionHeader(
            title = "网络运营商",
            trailing = {
                if (slot.hasSim) {
                    SignalQualityBadge(quality = quality)
                }
            }
        )
        Spacer(modifier = Modifier.height(14.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            verticalAlignment = Alignment.CenterVertically
        ) {
            // Crisp carrier emblem
            Box(
                modifier = Modifier
                    .size(50.dp)
                    .clip(RoundedCornerShape(16.dp))
                    .background(if (colors.isDark) colors.primarySoft else brandBg),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = if (slot.hasSim) brandTag else "空",
                    style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                    color = if (colors.isDark) colors.primary else brandFg
                )
            }
            Spacer(modifier = Modifier.width(12.dp))
            Column(modifier = Modifier.weight(1f)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = if (slot.hasSim) slot.carrierName else "卡槽 ${slot.slotIndex + 1} 未检测到 SIM",
                        style = MaterialTheme.typography.titleLarge,
                        color = colors.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    if (slot.isRoaming) {
                        Spacer(modifier = Modifier.width(6.dp))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .background(colors.fairBg)
                                .padding(horizontal = 6.dp, vertical = 2.dp)
                        ) {
                            Text(
                                text = "漫游",
                                style = MaterialTheme.typography.labelSmall,
                                color = colors.fair
                            )
                        }
                    }
                }
                Spacer(modifier = Modifier.height(4.dp))
                Text(
                    text = "MCC ${SignalConverters.maskIfPrivate(slot.mcc, privacyMask, 1)}  ·  " +
                        "MNC ${SignalConverters.maskIfPrivate(slot.mnc, privacyMask, 1)}  ·  " +
                        if (slot.isDefaultData) "主数据卡" else "副卡",
                    style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle),
                    color = colors.textSecondary
                )
            }

            if (slot.hasSim) {
                Column(horizontalAlignment = Alignment.End) {
                    SignalBarsIndicator(
                        bars = bars,
                        activeColor = colors.qualityFg(quality),
                        maxHeight = 20.dp
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Text(
                        text = rsrp?.let { "$it dBm" } ?: "--",
                        style = MaterialTheme.typography.labelMedium.merge(TabularNumStyle).copy(
                            fontWeight = FontWeight.Bold
                        ),
                        color = colors.qualityFg(quality)
                    )
                }
            }
        }
    }
}

@Composable
private fun ServingCellCard(
    slot: SimSlotState,
    latitude: Double?,
    longitude: Double?,
    privacyMask: Boolean
) {
    val colors = LocalFreshColors.current
    val cell = slot.servingCell

    val coordStr = if (longitude != null && latitude != null) {
        "${SignalConverters.maskCoordinate(longitude, privacyMask)}, ${SignalConverters.maskCoordinate(latitude, privacyMask)}"
    } else {
        "等待定位"
    }

    FreshCard {
        SectionHeader(
            title = "服务小区",
            subtitle = "位置: $coordStr",
            trailing = {
                if (cell.band != "-") {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(10.dp))
                            .background(colors.primarySoft)
                            .padding(horizontal = 9.dp, vertical = 4.dp)
                    ) {
                        Text(
                            text = cell.band,
                            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.Bold),
                            color = colors.primary
                        )
                    }
                }
            }
        )
        Spacer(modifier = Modifier.height(12.dp))

        // Clean 2-row x 3-col + 2-col metric tile grid
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            MetricTile("数据网", cell.dataNetworkType, Modifier.weight(1f), colors.primary)
            MetricTile("小区类型", cell.cellType, Modifier.weight(1f))
            MetricTile("频段", cell.band, Modifier.weight(1f))
        }
        Spacer(modifier = Modifier.height(8.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            MetricTile("频点 (ARFCN)", cell.arfcn?.toString() ?: "-", Modifier.weight(1f))
            MetricTile("PCI", cell.pci?.toString() ?: "-", Modifier.weight(1f))
            MetricTile("带宽", SignalConverters.formatBandwidthMhz(cell.bandwidthKhz), Modifier.weight(1f))
        }
        Spacer(modifier = Modifier.height(8.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            MetricTile(
                "TAC / LAC",
                SignalConverters.maskIfPrivate(cell.tac?.toString() ?: "-", privacyMask),
                Modifier.weight(1f)
            )
            MetricTile(
                "CI / 小区ID",
                SignalConverters.maskIfPrivate(cell.ci?.toString() ?: "-", privacyMask),
                Modifier.weight(1f)
            )
            MetricTile(
                "eNB / gNB",
                SignalConverters.maskIfPrivate(cell.enbId?.toString() ?: "-", privacyMask),
                Modifier.weight(1f)
            )
        }

        if (cell.apiRestrictedHint) {
            Spacer(modifier = Modifier.height(10.dp))
            InfoBanner(
                text = "当前设备或系统在部分网络制式下限制了底层小区详情 API，已自动切换至兼容信号接口持续监测。",
                isWarning = true
            )
        }
    }
}

@Composable
private fun CellularSignalTrendCard(
    slot: SimSlotState,
    selectedMetric: CellularMetricType,
    onSelectMetric: (CellularMetricType) -> Unit,
    onShowGuide: () -> Unit
) {
    val colors = LocalFreshColors.current
    val cell = slot.servingCell

    val chartValues = when (selectedMetric) {
        CellularMetricType.RSRP -> slot.history.mapNotNull { it.rsrp?.toFloat() }
        CellularMetricType.RSRQ -> slot.history.mapNotNull { it.rsrq?.toFloat() }
        CellularMetricType.SINR -> slot.history.mapNotNull { it.sinr }
    }

    val (minVal, maxVal, gridLevels, accent) = when (selectedMetric) {
        CellularMetricType.RSRP -> Quad(-125f, -60f, listOf(-65f, -90f, -115f), colors.primary)
        CellularMetricType.RSRQ -> Quad(-22f, -2f, listOf(-5f, -12f, -19f), colors.secondary)
        CellularMetricType.SINR -> Quad(-10f, 30f, listOf(25f, 10f, -5f), colors.excellent)
    }

    FreshCard {
        SectionHeader(
            title = "信号强度",
            subtitle = "点击下方指标卡片切换实时曲线",
            trailing = {
                IconButton(
                    onClick = onShowGuide,
                    modifier = Modifier.size(32.dp)
                ) {
                    Icon(
                        imageVector = Icons.Outlined.Info,
                        contentDescription = "信号指标说明",
                        tint = colors.textMuted,
                        modifier = Modifier.size(19.dp)
                    )
                }
            }
        )
        Spacer(modifier = Modifier.height(12.dp))

        // RSRP / RSRQ / SINR selectable cards
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            MetricSelectorBox(
                title = "RSRP",
                valueText = cell.rsrp?.toString() ?: "-",
                unit = "dBm",
                quality = SignalConverters.gradeRsrp(cell.rsrp),
                selected = selectedMetric == CellularMetricType.RSRP,
                onClick = { onSelectMetric(CellularMetricType.RSRP) },
                modifier = Modifier.weight(1f)
            )
            MetricSelectorBox(
                title = "RSRQ",
                valueText = cell.rsrq?.toString() ?: "-",
                unit = "dB",
                quality = SignalConverters.gradeRsrq(cell.rsrq),
                selected = selectedMetric == CellularMetricType.RSRQ,
                onClick = { onSelectMetric(CellularMetricType.RSRQ) },
                modifier = Modifier.weight(1f)
            )
            MetricSelectorBox(
                title = "SINR",
                valueText = cell.sinr?.let { String.format(Locale.US, "%.1f", it) } ?: "-",
                unit = "dB",
                quality = SignalConverters.gradeSinr(cell.sinr),
                selected = selectedMetric == CellularMetricType.SINR,
                onClick = { onSelectMetric(CellularMetricType.SINR) },
                modifier = Modifier.weight(1f)
            )
        }

        Spacer(modifier = Modifier.height(14.dp))
        SignalTrendChart(
            values = chartValues,
            minValue = minVal,
            maxValue = maxVal,
            gridLevels = gridLevels,
            unit = selectedMetric.unit,
            accentColor = accent
        )
    }
}

private data class Quad<A, B, C, D>(val first: A, val second: B, val third: C, val fourth: D)

@Composable
private fun MetricSelectorBox(
    title: String,
    valueText: String,
    unit: String,
    quality: com.signaldetection.app.data.model.SignalQuality,
    selected: Boolean,
    onClick: () -> Unit,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    val borderColor = if (selected) colors.primary else colors.border
    val bgColor = if (selected) colors.primarySoft else colors.subtleTile
    val valColor = if (valueText == "-") colors.textMuted else colors.qualityFg(quality)

    Column(
        modifier = modifier
            .clip(RoundedCornerShape(14.dp))
            .background(bgColor)
            .border(if (selected) 1.5.dp else 0.8.dp, borderColor, RoundedCornerShape(14.dp))
            .clickable(onClick = onClick)
            .padding(horizontal = 10.dp, vertical = 10.dp),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
            color = if (selected) colors.primary else colors.textSecondary
        )
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = valueText,
            style = MaterialTheme.typography.titleLarge.merge(TabularNumStyle).copy(
                fontWeight = FontWeight.Bold,
                fontSize = 18.sp
            ),
            color = valColor,
            maxLines = 1
        )
        Text(
            text = unit,
            style = MaterialTheme.typography.labelSmall.copy(fontSize = 9.5.sp),
            color = colors.textMuted
        )
    }
}

@Composable
private fun NeighborCellsCard(neighbors: List<NeighborCellInfo>) {
    val colors = LocalFreshColors.current
    FreshCard {
        SectionHeader(
            title = "邻小区",
            trailing = {
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(50))
                        .background(colors.subtleTile)
                        .border(0.8.dp, colors.border, RoundedCornerShape(50))
                        .padding(horizontal = 10.dp, vertical = 3.dp)
                ) {
                    Text(
                        text = "共 ${neighbors.size} 个",
                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                        color = colors.textSecondary
                    )
                }
            }
        )
        Spacer(modifier = Modifier.height(12.dp))

        if (neighbors.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .background(colors.subtleTile)
                    .padding(vertical = 20.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = "暂未扫描到邻小区数据",
                    style = MaterialTheme.typography.bodyMedium,
                    color = colors.textMuted
                )
            }
        } else {
            // Table header
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(10.dp))
                    .background(colors.subtleTile)
                    .padding(horizontal = 8.dp, vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                TableHeaderCell("BAND", Modifier.weight(1.05f), TextAlign.Start)
                TableHeaderCell("频点", Modifier.weight(1.25f))
                TableHeaderCell("PCI", Modifier.weight(0.9f))
                TableHeaderCell("RSSI", Modifier.weight(0.95f))
                TableHeaderCell("RSRP", Modifier.weight(1.15f))
                TableHeaderCell("RSRQ", Modifier.weight(0.95f))
            }

            Spacer(modifier = Modifier.height(4.dp))

            neighbors.take(20).forEachIndexed { idx, nc ->
                val rsrpQuality = SignalConverters.gradeRsrp(nc.rsrp)
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 8.dp, vertical = 8.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Text(
                        text = nc.band,
                        style = MaterialTheme.typography.bodySmall.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.primary,
                        modifier = Modifier.weight(1.05f),
                        maxLines = 1
                    )
                    TableValueCell(nc.arfcn?.toString() ?: "-", Modifier.weight(1.25f))
                    TableValueCell(nc.pci?.toString() ?: "-", Modifier.weight(0.9f))
                    TableValueCell(nc.rssi?.toString() ?: "-", Modifier.weight(0.95f))
                    Box(
                        modifier = Modifier.weight(1.15f),
                        contentAlignment = Alignment.Center
                    ) {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(6.dp))
                                .background(colors.qualityBg(rsrpQuality))
                                .padding(horizontal = 6.dp, vertical = 2.dp)
                        ) {
                            Text(
                                text = nc.rsrp?.toString() ?: "-",
                                style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle).copy(
                                    fontWeight = FontWeight.SemiBold
                                ),
                                color = colors.qualityFg(rsrpQuality)
                            )
                        }
                    }
                    TableValueCell(nc.rsrq?.toString() ?: "-", Modifier.weight(0.95f))
                }
                if (idx < neighbors.take(20).lastIndex) {
                    HorizontalDivider(thickness = 0.6.dp, color = colors.divider)
                }
            }
        }
    }
}

@Composable
private fun TableHeaderCell(
    text: String,
    modifier: Modifier = Modifier,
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
private fun TableValueCell(
    text: String,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    Text(
        text = text,
        style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle),
        color = colors.textPrimary,
        textAlign = TextAlign.Center,
        maxLines = 1,
        modifier = modifier
    )
}
