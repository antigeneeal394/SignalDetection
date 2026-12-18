package com.signaldetection.app.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.BatteryChargingFull
import androidx.compose.material.icons.outlined.BatteryStd
import androidx.compose.material.icons.outlined.Memory
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.signaldetection.app.data.model.DeviceTabState
import com.signaldetection.app.ui.components.FreshCard
import com.signaldetection.app.ui.components.KeyValueRow
import com.signaldetection.app.ui.components.MetricTile
import com.signaldetection.app.ui.components.SectionHeader
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.TabularNumStyle
import java.util.Locale

@Composable
fun DeviceScreen(
    device: DeviceTabState,
    modifier: Modifier = Modifier
) {
    val colors = LocalFreshColors.current
    val hw = device.hardware
    val bat = device.battery
    val sys = device.system

    LazyColumn(
        modifier = modifier.fillMaxSize(),
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        // Hardware Hero + RAM & Storage Bars
        item(key = "device_hardware") {
            FreshCard {
                SectionHeader(
                    title = "硬件",
                    trailing = {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(colors.primarySoft)
                                .padding(horizontal = 8.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = hw.maxRefreshRateHz,
                                style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(
                                    fontWeight = FontWeight.Bold
                                ),
                                color = colors.primary
                            )
                        }
                    }
                )
                Spacer(modifier = Modifier.height(12.dp))

                // Device Identity Banner
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .clip(RoundedCornerShape(14.dp))
                        .background(colors.subtleTile)
                        .padding(12.dp),
                    verticalAlignment = Alignment.CenterVertically
                ) {
                    Box(
                        modifier = Modifier
                            .size(44.dp)
                            .clip(RoundedCornerShape(13.dp))
                            .background(colors.primarySoft),
                        contentAlignment = Alignment.Center
                    ) {
                        Icon(
                            imageVector = Icons.Outlined.Memory,
                            contentDescription = null,
                            tint = colors.primary,
                            modifier = Modifier.size(22.dp)
                        )
                    }
                    Spacer(modifier = Modifier.width(12.dp))
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            text = "${hw.brand} ${hw.model}",
                            style = MaterialTheme.typography.titleMedium.copy(fontWeight = FontWeight.Bold),
                            color = colors.textPrimary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                        Text(
                            text = "${hw.socModel}  ·  ${hw.screenSizeInches}  ·  ${hw.screenResolution}",
                            style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle),
                            color = colors.textSecondary,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis
                        )
                    }
                }

                Spacer(modifier = Modifier.height(12.dp))

                // RAM & Storage Usage Bars
                UsageProgressBar(
                    label = "运行内存（已用 / 全部）",
                    used = hw.ramUsedGb,
                    total = hw.ramTotalGb,
                    barColor = colors.primary
                )
                Spacer(modifier = Modifier.height(10.dp))
                UsageProgressBar(
                    label = "机身存储（已用 / 全部）",
                    used = hw.storageUsedGb,
                    total = hw.storageTotalGb,
                    barColor = colors.secondary
                )

                Spacer(modifier = Modifier.height(10.dp))

                KeyValueRow("品牌", hw.brand)
                KeyValueRow("型号", hw.model)
                KeyValueRow("硬件", hw.hardware)
                KeyValueRow("支持的 ABI", hw.supportedAbis)
                KeyValueRow("ID", hw.buildId)
                KeyValueRow("DISPLAY", hw.display)
                KeyValueRow("BOARD", hw.board)
                KeyValueRow("产品", hw.product)
                KeyValueRow("设备", hw.device)
                KeyValueRow("基带", hw.baseband)
                KeyValueRow("屏幕尺寸", hw.screenSizeInches)
                KeyValueRow("屏幕分辨率", hw.screenResolution)
                KeyValueRow("屏幕像素密度", hw.screenDensityDpi)
                KeyValueRow("屏幕最高帧率", hw.maxRefreshRateHz, showDivider = false)
            }
        }

        // Battery Card
        item(key = "device_battery") {
            val isCharging = bat.status == "充电中" || bat.status == "已充满"
            val batAccent = when {
                bat.levelPercent <= 20f -> colors.poor
                isCharging -> colors.excellent
                else -> colors.primary
            }

            FreshCard {
                SectionHeader(
                    title = "电池",
                    trailing = {
                        Row(
                            modifier = Modifier
                                .clip(RoundedCornerShape(50))
                                .background(if (bat.levelPercent <= 20f) colors.poorBg else colors.excellentBg)
                                .padding(horizontal = 10.dp, vertical = 4.dp),
                            verticalAlignment = Alignment.CenterVertically
                        ) {
                            Icon(
                                imageVector = if (isCharging) Icons.Outlined.BatteryChargingFull else Icons.Outlined.BatteryStd,
                                contentDescription = null,
                                tint = batAccent,
                                modifier = Modifier.size(15.dp)
                            )
                            Spacer(modifier = Modifier.width(4.dp))
                            Text(
                                text = String.format(Locale.US, "%.0f%% · %s", bat.levelPercent, bat.status),
                                style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(
                                    fontWeight = FontWeight.Bold
                                ),
                                color = batAccent
                            )
                        }
                    }
                )
                Spacer(modifier = Modifier.height(12.dp))

                Row(
                    modifier = Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp)
                ) {
                    MetricTile(
                        label = "电压",
                        value = String.format(Locale.US, "%.2f V", bat.voltageVolts),
                        modifier = Modifier.weight(1f)
                    )
                    MetricTile(
                        label = "温度",
                        value = String.format(Locale.US, "%.1f °C", bat.temperatureCelsius),
                        modifier = Modifier.weight(1f),
                        valueColor = if (bat.temperatureCelsius >= 42f) colors.poor else colors.textPrimary
                    )
                    MetricTile(
                        label = "容量",
                        value = bat.capacityMah,
                        modifier = Modifier.weight(1f)
                    )
                }

                Spacer(modifier = Modifier.height(8.dp))
                KeyValueRow("状态", bat.status)
                KeyValueRow("类型", bat.technology)
                KeyValueRow("健康", bat.health, valueColor = if (bat.health == "良好") colors.excellent else colors.fair)
                KeyValueRow("电源", bat.powerSource)
                KeyValueRow("百分比", String.format(Locale.US, "%.1f %%", bat.levelPercent), showDivider = false)
            }
        }

        // System Card
        item(key = "device_system") {
            FreshCard {
                SectionHeader(
                    title = "系统",
                    trailing = {
                        Box(
                            modifier = Modifier
                                .clip(RoundedCornerShape(8.dp))
                                .background(colors.secondarySoft)
                                .padding(horizontal = 9.dp, vertical = 4.dp)
                        ) {
                            Text(
                                text = "Android ${sys.release}",
                                style = MaterialTheme.typography.labelSmall.copy(fontWeight = FontWeight.Bold),
                                color = colors.secondary
                            )
                        }
                    }
                )
                Spacer(modifier = Modifier.height(8.dp))

                KeyValueRow("SDK_INT", sys.sdkInt.toString())
                KeyValueRow("RELEASE", sys.release)
                KeyValueRow("VERSION NAME", sys.versionName)
                KeyValueRow("安全补丁", sys.securityPatch)
                KeyValueRow("BOOTLOADER", sys.bootloader)
                KeyValueRow("JAVA VM", sys.javaVm)
                KeyValueRow("OS ARCHITECTURE", sys.osArchitecture)
                KeyValueRow("OS VERSION", sys.osVersion)
                KeyValueRow("RUNTIME VERSION", sys.runtimeVersion, showDivider = false)
            }
        }
    }
}

@Composable
private fun UsageProgressBar(
    label: String,
    used: Double,
    total: Double,
    barColor: Color
) {
    val colors = LocalFreshColors.current
    val frac = if (total > 0.0) (used / total).toFloat().coerceIn(0f, 1f) else 0f

    Column(modifier = Modifier.fillMaxWidth()) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween
        ) {
            Text(
                text = label,
                style = MaterialTheme.typography.labelSmall,
                color = colors.textSecondary
            )
            Text(
                text = String.format(Locale.US, "%.2f / %.2f GB (%.0f%%)", used, total, frac * 100f),
                style = MaterialTheme.typography.labelSmall.merge(TabularNumStyle).copy(
                    fontWeight = FontWeight.SemiBold,
                    fontSize = 11.sp
                ),
                color = colors.textPrimary
            )
        }
        Spacer(modifier = Modifier.height(5.dp))
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .height(8.dp)
                .clip(RoundedCornerShape(50))
                .background(colors.divider)
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth(frac)
                    .fillMaxHeight()
                    .clip(RoundedCornerShape(50))
                    .background(barColor)
            )
        }
    }
}
