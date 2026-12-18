package com.signaldetection.app.ui.screens

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.DeleteOutline
import androidx.compose.material.icons.outlined.FileDownload
import androidx.compose.material.icons.outlined.PrivacyTip
import androidx.compose.material.icons.outlined.Share
import androidx.compose.material.icons.outlined.Shield
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.signaldetection.app.data.model.AppSettings
import com.signaldetection.app.data.model.NmeaEntry
import com.signaldetection.app.ui.components.FreshCard
import com.signaldetection.app.ui.components.PillToggleChip
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.TabularNumStyle

@Composable
fun PermissionPromptCard(
    onGrantClick: () -> Unit,
    onDemoClick: () -> Unit
) {
    val colors = LocalFreshColors.current
    FreshCard {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Box(
                modifier = Modifier
                    .size(36.dp)
                    .clip(RoundedCornerShape(11.dp))
                    .background(colors.primarySoft),
                contentAlignment = Alignment.Center
            ) {
                Icon(
                    imageVector = Icons.Outlined.PrivacyTip,
                    contentDescription = null,
                    tint = colors.primary,
                    modifier = Modifier.size(20.dp)
                )
            }
            Spacer(modifier = Modifier.width(10.dp))
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = "需要本地传感器权限以采集实时信号",
                    style = MaterialTheme.typography.titleSmall.copy(fontWeight = FontWeight.SemiBold),
                    color = colors.textPrimary
                )
                Text(
                    text = "Android 规定读取基站、WiFi 列表与卫星信息需授予定位与电话权限。本软件无联网权限，100% 离线运行。",
                    style = MaterialTheme.typography.bodySmall,
                    color = colors.textSecondary,
                    lineHeight = 16.sp
                )
            }
        }
        Spacer(modifier = Modifier.height(12.dp))
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(8.dp)
        ) {
            Button(
                onClick = onGrantClick,
                modifier = Modifier.weight(1f),
                shape = RoundedCornerShape(12.dp),
                colors = ButtonDefaults.buttonColors(
                    containerColor = colors.primary,
                    contentColor = if (colors.isDark) Color(0xFF042F2E) else Color.White
                )
            ) {
                Text("立即授权", style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold))
            }
            OutlinedButton(
                onClick = onDemoClick,
                modifier = Modifier.weight(1f),
                shape = RoundedCornerShape(12.dp),
                border = BorderStroke(1.dp, colors.border),
                colors = ButtonDefaults.outlinedButtonColors(contentColor = colors.textPrimary)
            ) {
                Text("体验演示数据", style = MaterialTheme.typography.labelMedium)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SettingsBottomSheet(
    settings: AppSettings,
    onDismiss: () -> Unit,
    onSetRefreshInterval: (Int) -> Unit,
    onToggleDarkMode: (Boolean) -> Unit,
    onTogglePrivacyMask: (Boolean) -> Unit,
    onToggleKeepScreenOn: (Boolean) -> Unit,
    onToggleDemoMode: (Boolean) -> Unit,
    onSaveReport: () -> Unit,
    onCopyReport: () -> Unit,
    onShareReport: () -> Unit
) {
    val colors = LocalFreshColors.current
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = colors.card,
        shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .verticalScroll(rememberScrollState())
                .padding(horizontal = 20.dp)
                .padding(bottom = 28.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp)
        ) {
            Text(
                text = "设置与离线导出",
                style = MaterialTheme.typography.titleLarge,
                color = colors.textPrimary
            )

            // Refresh interval selector
            Column {
                Text(
                    text = "采样刷新频率",
                    style = MaterialTheme.typography.titleSmall,
                    color = colors.textPrimary
                )
                Spacer(modifier = Modifier.height(8.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    listOf(1, 2, 3, 5).forEach { sec ->
                        PillToggleChip(
                            text = "${sec}秒",
                            selected = settings.refreshIntervalSec == sec,
                            onClick = { onSetRefreshInterval(sec) }
                        )
                    }
                }
            }

            HorizontalDivider(thickness = 0.7.dp, color = colors.divider)

            SettingSwitchRow(
                title = "深色护眼模式",
                subtitle = "在浅色清新薄荷与深青夜间界面间切换",
                checked = settings.darkMode,
                onCheckedChange = onToggleDarkMode
            )
            SettingSwitchRow(
                title = "隐私遮罩（截图脱敏）",
                subtitle = "自动隐藏经纬度、IP、路由器 MAC 与小区编号",
                checked = settings.privacyMaskEnabled,
                onCheckedChange = onTogglePrivacyMask
            )
            SettingSwitchRow(
                title = "保持屏幕常亮",
                subtitle = "路测或长时间观察信号曲线时不息屏",
                checked = settings.keepScreenOn,
                onCheckedChange = onToggleKeepScreenOn
            )
            SettingSwitchRow(
                title = "离线演示数据模式",
                subtitle = "使用内置模拟基站/WiFi/卫星数据预览全部图表",
                checked = settings.demoMode,
                onCheckedChange = onToggleDemoMode
            )

            HorizontalDivider(thickness = 0.7.dp, color = colors.divider)

            // Offline Export Actions
            Text(
                text = "导出完整离线检测报告",
                style = MaterialTheme.typography.titleSmall,
                color = colors.textPrimary
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(8.dp)
            ) {
                Button(
                    onClick = onSaveReport,
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(14.dp),
                    colors = ButtonDefaults.buttonColors(
                        containerColor = colors.primary,
                        contentColor = if (colors.isDark) Color(0xFF042F2E) else Color.White
                    )
                ) {
                    Icon(Icons.Outlined.FileDownload, null, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(4.dp))
                    Text("保存 TXT", style = MaterialTheme.typography.labelMedium)
                }
                OutlinedButton(
                    onClick = onCopyReport,
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, colors.border),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = colors.textPrimary)
                ) {
                    Icon(Icons.Outlined.ContentCopy, null, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(4.dp))
                    Text("复制", style = MaterialTheme.typography.labelMedium)
                }
                OutlinedButton(
                    onClick = onShareReport,
                    modifier = Modifier.weight(1f),
                    shape = RoundedCornerShape(14.dp),
                    border = BorderStroke(1.dp, colors.border),
                    colors = ButtonDefaults.outlinedButtonColors(contentColor = colors.textPrimary)
                ) {
                    Icon(Icons.Outlined.Share, null, modifier = Modifier.size(16.dp))
                    Spacer(modifier = Modifier.width(4.dp))
                    Text("分享", style = MaterialTheme.typography.labelMedium)
                }
            }

            // Pure offline guarantee badge
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(14.dp))
                    .background(colors.primarySoft)
                    .padding(12.dp),
                verticalAlignment = Alignment.CenterVertically
            ) {
                Icon(
                    imageVector = Icons.Outlined.Shield,
                    contentDescription = null,
                    tint = colors.primary,
                    modifier = Modifier.size(18.dp)
                )
                Spacer(modifier = Modifier.width(8.dp))
                Text(
                    text = "纯离线声明：本软件未声明任何网络访问权限（无 INTERNET 权限），绝不上传定位、基站或设备信息。",
                    style = MaterialTheme.typography.bodySmall,
                    color = colors.primary,
                    lineHeight = 16.sp
                )
            }
        }
    }
}

@Composable
private fun SettingSwitchRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit
) {
    val colors = LocalFreshColors.current
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Column(modifier = Modifier.weight(1f).padding(end = 12.dp)) {
            Text(
                text = title,
                style = MaterialTheme.typography.bodyLarge.copy(fontWeight = FontWeight.Medium),
                color = colors.textPrimary
            )
            Text(
                text = subtitle,
                style = MaterialTheme.typography.bodySmall,
                color = colors.textMuted
            )
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = if (colors.isDark) Color(0xFF042F2E) else Color.White,
                checkedTrackColor = colors.primary
            )
        )
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun NmeaBottomSheet(
    logs: List<NmeaEntry>,
    onDismiss: () -> Unit,
    onClear: () -> Unit,
    onCopyAll: () -> Unit
) {
    val colors = LocalFreshColors.current
    val sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true)

    ModalBottomSheet(
        onDismissRequest = onDismiss,
        sheetState = sheetState,
        containerColor = colors.card,
        shape = RoundedCornerShape(topStart = 24.dp, topEnd = 24.dp)
    ) {
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .padding(horizontal = 18.dp)
                .padding(bottom = 24.dp)
        ) {
            Row(
                modifier = Modifier.fillMaxWidth(),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.SpaceBetween
            ) {
                Column {
                    Text(
                        text = "NMEA-0183 原始报文",
                        style = MaterialTheme.typography.titleLarge,
                        color = colors.textPrimary
                    )
                    Text(
                        text = "实时缓存最近 ${logs.size} 条卫星原始语句",
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.textMuted
                    )
                }
                Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                    TextButton(onClick = onCopyAll) {
                        Icon(Icons.Outlined.ContentCopy, null, modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(4.dp))
                        Text("复制")
                    }
                    TextButton(onClick = onClear) {
                        Icon(Icons.Outlined.DeleteOutline, null, modifier = Modifier.size(16.dp))
                        Spacer(modifier = Modifier.width(4.dp))
                        Text("清空")
                    }
                }
            }

            Spacer(modifier = Modifier.height(10.dp))

            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = 180.dp, max = 380.dp)
                    .clip(RoundedCornerShape(14.dp))
                    .background(colors.subtleTile)
                    .border(0.8.dp, colors.border, RoundedCornerShape(14.dp))
                    .padding(12.dp)
            ) {
                if (logs.isEmpty()) {
                    Text(
                        text = "暂未收到 NMEA 报文，请确保定位权限已授予并在室外接收卫星信号。",
                        style = MaterialTheme.typography.bodySmall,
                        color = colors.textMuted,
                        modifier = Modifier.align(Alignment.Center)
                    )
                } else {
                    LazyColumn(
                        verticalArrangement = Arrangement.spacedBy(6.dp)
                    ) {
                        items(logs.asReversed()) { entry ->
                            Text(
                                text = entry.sentence,
                                style = MaterialTheme.typography.bodySmall.merge(TabularNumStyle).copy(
                                    fontFamily = FontFamily.Monospace,
                                    fontSize = 11.sp,
                                    lineHeight = 15.sp
                                ),
                                color = colors.textPrimary
                            )
                        }
                    }
                }
            }
        }
    }
}

@Composable
fun SignalMetricGuideDialog(onDismiss: () -> Unit) {
    val colors = LocalFreshColors.current
    AlertDialog(
        onDismissRequest = onDismiss,
        containerColor = colors.card,
        shape = RoundedCornerShape(22.dp),
        title = {
            Text(
                text = "蜂窝信号指标参考（离线指南）",
                style = MaterialTheme.typography.titleMedium,
                color = colors.textPrimary
            )
        },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                GuideBlock(
                    title = "RSRP（参考信号接收功率，单位 dBm）",
                    body = "衡量信号覆盖强弱。数值越接近 0 越好：\n• ≥ -85：极佳   • -85 ~ -100：良好\n• -100 ~ -112：一般   • < -112：较差"
                )
                GuideBlock(
                    title = "RSRQ（参考信号接收质量，单位 dB）",
                    body = "综合反映信号强度与小区负载干扰：\n• ≥ -8：极佳   • -8 ~ -12：良好\n• -12 ~ -16：一般   • < -16：干扰较重"
                )
                GuideBlock(
                    title = "SINR（信号与干扰加噪声比，单位 dB）",
                    body = "直接决定 4G/5G 实际下载速率：\n• ≥ 15：高速流畅   • 8 ~ 15：良好\n• 0 ~ 8：一般   • < 0：噪底过高易卡顿"
                )
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) {
                Text("知道了", color = colors.primary, fontWeight = FontWeight.SemiBold)
            }
        }
    )
}

@Composable
private fun GuideBlock(title: String, body: String) {
    val colors = LocalFreshColors.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(12.dp))
            .background(colors.subtleTile)
            .padding(10.dp)
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold),
            color = colors.primary
        )
        Spacer(modifier = Modifier.height(4.dp))
        Text(
            text = body,
            style = MaterialTheme.typography.bodySmall,
            color = colors.textSecondary,
            lineHeight = 17.sp
        )
    }
}
