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
import androidx.compose.material.icons.outlined.PhoneAndroid
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.Router
import androidx.compose.material.icons.outlined.SwapHoriz
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.signaldetection.app.data.model.SignalUiState
import com.signaldetection.app.data.model.WifiAccessPoint
import com.signaldetection.app.data.model.WifiBandFilter
import com.signaldetection.app.data.model.WifiListMode
import com.signaldetection.app.data.util.SignalConverters
import com.signaldetection.app.ui.components.FreshCard
import com.signaldetection.app.ui.components.InfoBanner
import com.signaldetection.app.ui.components.PillToggleChip
import com.signaldetection.app.ui.components.SectionHeader
import com.signaldetection.app.ui.components.SignalQualityBadge
import com.signaldetection.app.ui.components.SignalTrendChart
import com.signaldetection.app.ui.components.WifiChannelSpectrumChart
import com.signaldetection.app.ui.components.WifiStandardCircleBadge
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.TabularNumStyle

@Composable
fun WifiScreen(
    uiState: SignalUiState,
    onSelectBand: (WifiBandFilter) -> Unit,
    onSelectListMode: (WifiListMode) -> Unit,
    onTriggerScan: () -> Unit,
    onRequestPermissions: () -> Unit,
    onEnableDemoMode: () -> Unit,
    modifier: Modifier = Modifier
) {
    val wifi = uiState.wifi
    val privacy = uiState.settings.privacyMaskEnabled
    val has6G = wifi.scanResults.any { it.band == WifiBandFilter.BAND_6G }

    LazyColumn(
        modifier = modifier.fillMaxSize(),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        if (!uiState.settings.demoMode && !uiState.hasLocationPermission) {
            item(key = "wifi_perm") {
                PermissionPromptCard(
                    onGrantClick = onRequestPermissions,
                    onDemoClick = onEnableDemoMode
                )
            }
        }

        // Connected WiFi Card + Real-time 60s RSSI Curve
        item(key = "wifi_connected") {
            ConnectedWifiCard(
                uiState = uiState,
                privacyMask = privacy
            )
        }

        // Channel Analysis Card (2.4G / 5G / 6G / ALL + Congestion Advice)
        item(key = "wifi_channels") {
            WifiChannelCard(
                aps = wifi.scanResults,
                selectedBand = uiState.wifiBandFilter,
                has6G = has6G,
                privacyMask = privacy,
                onSelectBand = onSelectBand
            )
        }

        // Hotspot List Card (AP / MAC toggle + manual scan)
        item(key = "wifi_hotspots") {
            WifiHotspotListCard(
                aps = wifi.scanResults,
                listMode = uiState.wifiListMode,
                privacyMask = privacy,
                onSelectMode = onSelectListMode,
                onTriggerScan = onTriggerScan
            )
        }
    }
}

@Composable
private fun ConnectedWifiCard(
    uiState: SignalUiState,
    privacyMask: Boolean
) {
    val colors = LocalFreshColors.current
    val w = uiState.wifi.connected
    val quality = SignalConverters.gradeWifiRssi(w.rssi)

    FreshCard {
        SectionHeader(
            title = "已连接",
            subtitle = if (w.isConnected) w.wifiStandardName else "当前无活跃 WiFi 链路",
            trailing = {
                if (w.isConnected) {
                    SignalQualityBadge(
                        quality = quality,
                        customText = "${w.rssi ?: "-"} dBm · ${quality.label}"
                    )
                }
            }
        )
        Spacer(modifier = Modifier.height(14.dp))

        if (!w.isConnected) {
            InfoBanner(
                text = if (uiState.wifi.wifiEnabled) {
                    "WiFi 已开启，当前未连接到无线热点，下方仍可查看周边信道与热点列表。"
                } else {
                    "当前手机 WiFi 处于关闭状态，请开启 WiFi 以检测无线信号与周边信道。"
                }
            )
        } else {
            // 3-column fresh topology row (Phone <-> Link <-> Router)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(16.dp))
                    .background(colors.subtleTile)
                    .border(0.8.dp, colors.divider, RoundedCornerShape(16.dp))
                    .padding(horizontal = 10.dp, vertical = 12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                // Left: Phone
                Column(
                    modifier = Modifier.weight(1f),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Box(
                        modifier = Modifier
                            .size(38.dp)
                            .clip(CircleShape)
                            .background(colors.primarySoft),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = Icons.Outlined.PhoneAndroid,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(20.dp)
                        )
                    }
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = w.deviceName,
                        style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
                        color = colors.textPrimary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = SignalConverters.maskIfPrivate(w.ipv4Address, privacyMask),
                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                        color = colors.textSecondary,
                        maxLines = 1
                    )
                    if (w.ipv6Address != "-") {
                        Text(
                            text = SignalConverters.maskIfPrivate(w.ipv6Address, privacyMask),
                            style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(fontSize = 9.5.sp),
                            color = colors.textMuted,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }

                // Center: Link telemetry
                Column(
                    modifier = Modifier
                        .weight(1.15f)
                        .padding(horizontal = 4.dp),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Text(
                        text = SignalConverters.maskIfPrivate(w.ssid, privacyMask, 3),
                        style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.Bold),
                        color = colors.primary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        textAlign = TextAlign.Center
                    )
                    Spacer(modifier = Modifier.height(3.dp))
                    Text(
                        text = "${w.linkSpeedMbps ?: "-"} Mbps",
                        style = MaterialTheme.typography.labelMedium.merge(TabularNumStyle).copy(
                            fontWeight = FontWeight.SemiBold
                        ),
                        color = colors.textPrimary
                    )
                    Text(
                        text = "${w.frequencyMhz ?: "-"} MHz · 信道 ${w.channel ?: "-"}",
                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                        color = colors.textSecondary,
                        maxLines = 1
                    )
                    Spacer(modifier = Modifier.height(4.dp))
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Box(
                            modifier = Modifier
                                .width(22.dp)
                                .height(2.dp)
                                .background(colors.primary.copy(alpha = 0.45f))
                        )
                        Icon(
                            imageVector = Icons.Outlined.SwapHoriz,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(16.dp)
                        )
                        Box(
                            modifier = Modifier
                                .width(22.dp)
                                .height(2.dp)
                                .background(colors.primary.copy(alpha = 0.45f))
                        )
                    }
                }

                // Right: Router
                Column(
                    modifier = Modifier.weight(1f),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    Box(contentAlignment = Alignment.TopEnd) {
                        Box(
                            modifier = Modifier
                                .size(38.dp)
                                .clip(CircleShape)
                                .background(colors.secondarySoft),
                            contentAlignment = Alignment.Center
                        ) {
                            Icon(
                                imageVector = Icons.Outlined.Router,
                                contentDescription = null,
                                tint = colors.secondary,
                                modifier = Modifier.size(20.dp)
                            )
                        }
                        if (w.wifiStandard > 0) {
                            WifiStandardCircleBadge(
                                standard = w.wifiStandard,
                                modifier = Modifier.size(18.dp)
                            )
                        }
                    }
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = SignalConverters.maskIfPrivate(w.gatewayIp, privacyMask),
                        style = MaterialTheme.typography.labelMedium.merge(TabularNumStyle).copy(
                            fontWeight = FontWeight.SemiBold
                        ),
                        color = colors.textPrimary,
                        maxLines = 1
                    )
                    Text(
                        text = SignalConverters.maskIfPrivate(w.bssid, privacyMask),
                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(fontSize = 9.5.sp),
                        color = colors.textSecondary,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis
                    )
                    Text(
                        text = w.securityType,
                        style = MaterialTheme.typography.labelSmall.copy(fontSize = 9.5.sp),
                        color = colors.textMuted,
                        maxLines = 1
                    )
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            // Local offline network parameters strip (DNS / Mask / Bandwidth)
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(6.dp)
            ) {
                NetworkMiniPill(
                    label = "DNS",
                    value = SignalConverters.maskIfPrivate(w.dnsServers, privacyMask),
                    modifier = Modifier.weight(1f)
                )
                NetworkMiniPill(
                    label = "掩码",
                    value = w.subnetMask,
                    modifier = Modifier.weight(1f)
                )
                if (w.bandwidthMhz != null) {
                    NetworkMiniPill(
                        label = "频宽",
                        value = "${w.bandwidthMhz}M",
                        modifier = Modifier.weight(0.65f)
                    )
                }
            }

            Spacer(modifier = Modifier.height(14.dp))
            HorizontalDivider(thickness = 0.7.dp, color = colors.divider)
            Spacer(modifier = Modifier.height(12.dp))

            SignalTrendChart(
                values = uiState.wifi.history.map { it.rssi.toFloat() },
                minValue = -95f,
                maxValue = -30f,
                gridLevels = listOf(-40f, -65f, -90f),
                unit = "dBm",
                accentColor = colors.secondary
            )
        }
    }
}

@Composable
private fun NetworkMiniPill(
    label: String,
    value: String,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    Row(
        modifier = modifier
            .clip(RoundedCornerShape(10.dp))
            .background(colors.subtleTile)
            .padding(horizontal = 8.dp, vertical = 6.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Text(
            text = "$label ",
            style = MaterialTheme.typography.labelSmall,
            color = colors.textMuted
        )
        Text(
            text = value,
            style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(fontWeight = FontWeight.Medium),
            color = colors.textPrimary,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis
        )
    }
}

@Composable
private fun WifiChannelCard(
    aps: List<WifiAccessPoint>,
    selectedBand: WifiBandFilter,
    has6G: Boolean,
    privacyMask: Boolean,
    onSelectBand: (WifiBandFilter) -> Unit
) {
    val recommended24G = SignalConverters.recommendBest24GChannels(aps)
    val bandOptions = buildList {
        add(WifiBandFilter.BAND_24G)
        add(WifiBandFilter.BAND_5G)
        if (has6G) add(WifiBandFilter.BAND_6G)
        add(WifiBandFilter.ALL)
    }

    FreshCard {
        SectionHeader(
            title = "信道分析",
            trailing = {
                Row(horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                    bandOptions.forEach { band ->
                        PillToggleChip(
                            text = band.label,
                            selected = selectedBand == band,
                            onClick = { onSelectBand(band) }
                        )
                    }
                }
            }
        )
        Spacer(modifier = Modifier.height(10.dp))

        WifiChannelSpectrumChart(
            accessPoints = aps,
            bandFilter = selectedBand,
            privacyMask = privacyMask
        )

        if ((selectedBand == WifiBandFilter.BAND_24G || selectedBand == WifiBandFilter.ALL) && aps.isNotEmpty()) {
            Spacer(modifier = Modifier.height(8.dp))
            InfoBanner(
                text = "离线信道评估：2.4G 频段当前干扰较少、推荐优先使用 信道 ${recommended24G.joinToString(" / ")}"
            )
        }
    }
}

@Composable
private fun WifiHotspotListCard(
    aps: List<WifiAccessPoint>,
    listMode: WifiListMode,
    privacyMask: Boolean,
    onSelectMode: (WifiListMode) -> Unit,
    onTriggerScan: () -> Unit
) {
    val colors = LocalFreshColors.current

    FreshCard {
        SectionHeader(
            title = "热点列表",
            subtitle = "共扫描到 ${aps.size} 个周边热点",
            trailing = {
                Row(
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(6.dp)
                ) {
                    Box(
                        modifier = Modifier
                            .clip(RoundedCornerShape(50))
                            .background(colors.primarySoft)
                            .clickable(onClick = onTriggerScan)
                            .padding(horizontal = 9.dp, vertical = 5.dp)
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Icon(
                                imageVector = Icons.Outlined.Refresh,
                                contentDescription = "重新扫描",
                                tint = colors.primary,
                                modifier = Modifier.size(14.dp)
                            )
                            Spacer(modifier = Modifier.width(3.dp))
                            Text(
                                text = "扫描",
                                style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.SemiBold),
                                color = colors.primary
                            )
                        }
                    }
                    PillToggleChip(
                        text = "MAC",
                        selected = listMode == WifiListMode.MAC,
                        onClick = { onSelectMode(WifiListMode.MAC) }
                    )
                    PillToggleChip(
                        text = "AP",
                        selected = listMode == WifiListMode.AP,
                        onClick = { onSelectMode(WifiListMode.AP) }
                    )
                }
            }
        )
        Spacer(modifier = Modifier.height(12.dp))

        if (aps.isEmpty()) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(12.dp))
                    .background(colors.subtleTile)
                    .padding(vertical = 20.dp),
                contentAlignment = Alignment.Center
            ) {
                Text(
                    text = "暂未发现周边 WiFi 热点，请点击右上角「扫描」",
                    style = MaterialTheme.typography.bodyMedium,
                    color = colors.textMuted
                )
            }
        } else if (listMode == WifiListMode.MAC) {
            aps.forEachIndexed { idx, ap ->
                WifiSingleApRow(ap = ap, privacyMask = privacyMask)
                if (idx < aps.lastIndex) {
                    HorizontalDivider(thickness = 0.6.dp, color = colors.divider)
                }
            }
        } else {
            // AP grouped mode: merge mesh/multi-BSSID nodes cleanly under one SSID
            val grouped = aps.groupBy { it.ssid.ifBlank { "<隐藏网络>" } }
                .entries
                .sortedByDescending { it.value.maxOf { ap -> ap.rssi } }

            grouped.forEachIndexed { gIdx, (ssidKey, nodes) ->
                val primaryAp = nodes.first()
                val displayName = if (ssidKey == "<隐藏网络>") ssidKey else SignalConverters.maskIfPrivate(ssidKey, privacyMask, 3)
                val q = SignalConverters.gradeWifiRssi(primaryAp.rssi)

                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(vertical = 9.dp)
                ) {
                    Row(
                        modifier = Modifier.fillMaxWidth(),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        WifiStandardCircleBadge(standard = primaryAp.wifiStandard)
                        Spacer(modifier = Modifier.width(8.dp))
                        Column(modifier = Modifier.weight(1f)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text(
                                    text = displayName,
                                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                                    color = colors.textPrimary,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                                if (nodes.size > 1) {
                                    Spacer(modifier = Modifier.width(6.dp))
                                    Box(
                                        modifier = Modifier
                                            .clip(RoundedCornerShape(6.dp))
                                            .background(colors.primarySoft)
                                            .padding(horizontal = 6.dp, vertical = 1.dp)
                                    ) {
                                        Text(
                                            text = "${nodes.size} 节点",
                                            style = MaterialTheme.typography.labelSmall.copy(fontSize = 10.sp),
                                            color = colors.primary
                                        )
                                    }
                                }
                            }
                            if (nodes.size == 1) {
                                Text(
                                    text = "${SignalConverters.maskIfPrivate(primaryAp.bssid, privacyMask)} · ${primaryAp.frequencyMhz}MHz · CH ${primaryAp.channel} · ${primaryAp.bandwidthMhz}M",
                                    style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                                    color = colors.textMuted,
                                    maxLines = 1,
                                    overflow = TextOverflow.Ellipsis
                                )
                            }
                        }
                        Spacer(modifier = Modifier.width(8.dp))
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(colors.qualityBg(q))
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = "${primaryAp.rssi} dBm",
                                style = MaterialTheme.typography.labelMedium.merge(TabularNumStyle).copy(
                                    fontWeight = FontWeight.Bold
                                ),
                                color = colors.qualityFg(q)
                            )
                        }
                    }

                    if (nodes.size > 1) {
                        Spacer(modifier = Modifier.height(6.dp))
                        Column(
                            modifier = Modifier
                                .fillMaxWidth()
                                .padding(start = 30.dp)
                                .clip(RoundedCornerShape(10.dp))
                                .background(colors.subtleTile)
                                .padding(horizontal = 10.dp, vertical = 6.dp),
                            verticalArrangement = Arrangement.spacedBy(4.dp)
                        ) {
                            nodes.forEach { node ->
                                val nq = SignalConverters.gradeWifiRssi(node.rssi)
                                Row(
                                    modifier = Modifier.fillMaxWidth(),
                                    horizontalArrangement = Arrangement.SpaceBetween,
                                    verticalAlignment = Alignment.CenterVertically
                                ) {
                                    Text(
                                        text = SignalConverters.maskIfPrivate(node.bssid, privacyMask),
                                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                                        color = colors.textSecondary
                                    )
                                    Text(
                                        text = "${node.frequencyMhz}MHz · CH ${node.channel} · ${node.bandwidthMhz}M",
                                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                                        color = colors.textMuted
                                    )
                                    Text(
                                        text = "${node.rssi} dBm",
                                        style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(
                                            fontWeight = FontWeight.SemiBold
                                        ),
                                        color = colors.qualityFg(nq)
                                    )
                                }
                            }
                        }
                    }
                }

                if (gIdx < grouped.lastIndex) {
                    HorizontalDivider(thickness = 0.6.dp, color = colors.divider)
                }
            }
        }
    }
}

@Composable
private fun WifiSingleApRow(
    ap: WifiAccessPoint,
    privacyMask: Boolean
) {
    val colors = LocalFreshColors.current
    val q = SignalConverters.gradeWifiRssi(ap.rssi)
    val displaySsid = if (ap.ssid.isBlank()) "<隐藏网络>" else SignalConverters.maskIfPrivate(ap.ssid, privacyMask, 3)

    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(vertical = 9.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        WifiStandardCircleBadge(standard = ap.wifiStandard)
        Spacer(modifier = Modifier.width(10.dp))
        Column(modifier = Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text(
                    text = displaySsid,
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.textPrimary,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                    modifier = Modifier.weight(1f, fill = false)
                )
                Spacer(modifier = Modifier.width(6.dp))
                Box(
                    modifier = Modifier
                        .clip(RoundedCornerShape(5.dp))
                        .background(colors.subtleTile)
                        .padding(horizontal = 5.dp, vertical = 1.dp)
                ) {
                    Text(
                        text = ap.band.label,
                        style = MaterialTheme.typography.labelSmall.copy(fontSize = 9.5.sp),
                        color = colors.textSecondary
                    )
                }
            }
            Spacer(modifier = Modifier.height(2.dp))
            Text(
                text = "${SignalConverters.maskIfPrivate(ap.bssid, privacyMask)}  ·  ${ap.frequencyMhz} MHz  ·  信道 ${ap.channel}  ·  ${ap.bandwidthMhz}M",
                style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle),
                color = colors.textMuted,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis
            )
        }
        Spacer(modifier = Modifier.width(8.dp))
        Box(
            modifier = Modifier
                .clip(RoundedCornerShape(8.dp))
                .background(colors.qualityBg(q))
                .padding(horizontal = 8.dp, vertical = 4.dp)
        ) {
            Text(
                text = "${ap.rssi} dBm",
                style = MaterialTheme.typography.labelMedium.merge(TabularNumStyle).copy(
                    fontWeight = FontWeight.Bold
                ),
                color = colors.qualityFg(q)
            )
        }
    }
}
