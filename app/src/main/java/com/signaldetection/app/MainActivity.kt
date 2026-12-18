package com.signaldetection.app

import android.Manifest
import android.os.Bundle
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.animation.Crossfade
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.CellTower
import androidx.compose.material.icons.outlined.DarkMode
import androidx.compose.material.icons.outlined.LightMode
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.LockOpen
import androidx.compose.material.icons.outlined.MyLocation
import androidx.compose.material.icons.outlined.Smartphone
import androidx.compose.material.icons.outlined.Tune
import androidx.compose.material.icons.outlined.Visibility
import androidx.compose.material.icons.outlined.VisibilityOff
import androidx.compose.material.icons.outlined.Wifi
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Snackbar
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.signaldetection.app.data.model.AppTab
import com.signaldetection.app.ui.SignalViewModel
import com.signaldetection.app.ui.screens.CellularScreen
import com.signaldetection.app.ui.screens.DeviceScreen
import com.signaldetection.app.ui.screens.LocationScreen
import com.signaldetection.app.ui.screens.NmeaBottomSheet
import com.signaldetection.app.ui.screens.SettingsBottomSheet
import com.signaldetection.app.ui.screens.SignalMetricGuideDialog
import com.signaldetection.app.ui.screens.WifiScreen
import com.signaldetection.app.ui.theme.LocalFreshColors
import com.signaldetection.app.ui.theme.SignalClearTheme

class MainActivity : ComponentActivity() {

    private val viewModel: SignalViewModel by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()

        setContent {
            val uiState by viewModel.uiState.collectAsStateWithLifecycle()

            // Synchronize system bar light/dark appearance with theme toggle
            LaunchedEffect(uiState.settings.darkMode) {
                val style = if (uiState.settings.darkMode) {
                    SystemBarStyle.dark(Color.Transparent.toArgb())
                } else {
                    SystemBarStyle.light(Color.Transparent.toArgb(), Color.Transparent.toArgb())
                }
                enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
            }

            // Synchronize keep-screen-on flag
            LaunchedEffect(uiState.settings.keepScreenOn) {
                if (uiState.settings.keepScreenOn) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
            }

            SignalClearTheme(darkTheme = uiState.settings.darkMode) {
                SignalClearAppShell(viewModel = viewModel)
            }
        }
    }

    override fun onStart() {
        super.onStart()
        viewModel.startSensors()
    }

    override fun onStop() {
        super.onStop()
        viewModel.stopSensors()
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SignalClearAppShell(viewModel: SignalViewModel) {
    val uiState by viewModel.uiState.collectAsStateWithLifecycle()
    val colors = LocalFreshColors.current
    val snackbarHostState = remember { SnackbarHostState() }

    var showSettingsSheet by remember { mutableStateOf(false) }
    var showNmeaSheet by remember { mutableStateOf(false) }
    var showMetricGuide by remember { mutableStateOf(false) }

    val permissionLauncher = rememberLauncherForActivityResult(
        contract = ActivityResultContracts.RequestMultiplePermissions()
    ) {
        viewModel.refreshPermissions()
    }

    val requestAllPermissions: () -> Unit = {
        permissionLauncher.launch(
            arrayOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION,
                Manifest.permission.READ_PHONE_STATE
            )
        )
    }

    LaunchedEffect(uiState.statusMessage) {
        val msg = uiState.statusMessage
        if (!msg.isNullOrBlank()) {
            snackbarHostState.showSnackbar(msg)
            viewModel.consumeStatusMessage()
        }
    }

    Scaffold(
        modifier = Modifier.fillMaxSize(),
        containerColor = colors.canvas,
        snackbarHost = {
            SnackbarHost(hostState = snackbarHostState) { data ->
                Snackbar(
                    snackbarData = data,
                    shape = RoundedCornerShape(14.dp),
                    containerColor = if (colors.isDark) colors.primaryContainer else Color(0xFF0F292A),
                    contentColor = Color.White
                )
            }
        },
        topBar = {
            Surface(
                color = colors.card,
                shadowElevation = if (colors.isDark) 0.dp else 1.dp
            ) {
                Column {
                    TopAppBar(
                        colors = TopAppBarDefaults.topAppBarColors(
                            containerColor = colors.card,
                            titleContentColor = colors.textPrimary
                        ),
                        title = {
                            Row(
                                verticalAlignment = Alignment.CenterVertically,
                                horizontalArrangement = Arrangement.spacedBy(8.dp)
                            ) {
                                Text(
                                    text = "清讯信号",
                                    style = MaterialTheme.typography.headlineSmall.copy(
                                        fontWeight = FontWeight.Bold,
                                        fontSize = 19.sp
                                    ),
                                    color = colors.textPrimary
                                )
                                Box(
                                    modifier = Modifier
                                        .clip(RoundedCornerShape(50))
                                        .background(
                                            if (uiState.settings.demoMode) colors.fairBg else colors.primarySoft
                                        )
                                        .padding(horizontal = 8.dp, vertical = 2.5.dp)
                                ) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Box(
                                            modifier = Modifier
                                                .size(6.dp)
                                                .clip(CircleShape)
                                                .background(
                                                    if (uiState.settings.demoMode) colors.fair else colors.primary
                                                )
                                        )
                                        Spacer(modifier = Modifier.width(4.dp))
                                        Text(
                                            text = if (uiState.settings.demoMode) "演示" else "纯离线",
                                            style = MaterialTheme.typography.labelSmall.copy(
                                                fontWeight = FontWeight.SemiBold,
                                                fontSize = 10.sp
                                            ),
                                            color = if (uiState.settings.demoMode) colors.fair else colors.primary
                                        )
                                    }
                                }
                            }
                        },
                        actions = {
                            // Privacy mask toggle (matches eye icon from screenshots)
                            IconButton(onClick = { viewModel.togglePrivacyMask() }) {
                                Icon(
                                    imageVector = if (uiState.settings.privacyMaskEnabled) {
                                        Icons.Outlined.VisibilityOff
                                    } else {
                                        Icons.Outlined.Visibility
                                    },
                                    contentDescription = "隐私遮罩",
                                    tint = if (uiState.settings.privacyMaskEnabled) colors.primary else colors.textSecondary,
                                    modifier = Modifier.size(21.dp)
                                )
                            }
                            // Freeze / Lock refresh toggle (matches lock icon from screenshots)
                            IconButton(onClick = { viewModel.toggleFreeze() }) {
                                Icon(
                                    imageVector = if (uiState.settings.isFrozen) {
                                        Icons.Outlined.Lock
                                    } else {
                                        Icons.Outlined.LockOpen
                                    },
                                    contentDescription = "锁定刷新",
                                    tint = if (uiState.settings.isFrozen) colors.fair else colors.textSecondary,
                                    modifier = Modifier.size(20.dp)
                                )
                            }
                            // Light / Dark theme toggle
                            IconButton(onClick = { viewModel.toggleDarkMode() }) {
                                Icon(
                                    imageVector = if (uiState.settings.darkMode) {
                                        Icons.Outlined.LightMode
                                    } else {
                                        Icons.Outlined.DarkMode
                                    },
                                    contentDescription = "切换浅色/深色模式",
                                    tint = colors.textSecondary,
                                    modifier = Modifier.size(20.dp)
                                )
                            }
                            // Settings & Export sheet
                            IconButton(onClick = { showSettingsSheet = true }) {
                                Icon(
                                    imageVector = Icons.Outlined.Tune,
                                    contentDescription = "设置",
                                    tint = colors.textSecondary,
                                    modifier = Modifier.size(21.dp)
                                )
                            }
                        }
                    )
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .background(colors.divider)
                            .padding(top = 0.7.dp)
                    )
                }
            }
        },
        bottomBar = {
            NavigationBar(
                containerColor = colors.card,
                tonalElevation = 0.dp,
                modifier = Modifier.border(0.7.dp, colors.divider)
            ) {
                val navItems = listOf(
                    Triple(AppTab.CELLULAR, "蜂窝", Icons.Outlined.CellTower),
                    Triple(AppTab.WIFI, "WiFi", Icons.Outlined.Wifi),
                    Triple(AppTab.LOCATION, "位置", Icons.Outlined.MyLocation),
                    Triple(AppTab.DEVICE, "设备", Icons.Outlined.Smartphone)
                )
                navItems.forEach { (tab, label, icon) ->
                    val selected = uiState.activeTab == tab
                    NavigationBarItem(
                        selected = selected,
                        onClick = { viewModel.selectTab(tab) },
                        icon = {
                            Icon(
                                imageVector = icon,
                                contentDescription = label,
                                modifier = Modifier.size(22.dp)
                            )
                        },
                        label = {
                            Text(
                                text = label,
                                style = MaterialTheme.typography.labelSmall.copy(
                                    fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium
                                )
                            )
                        },
                        colors = NavigationBarItemDefaults.colors(
                            selectedIconColor = colors.primary,
                            selectedTextColor = colors.primary,
                            indicatorColor = colors.primarySoft,
                            unselectedIconColor = colors.textMuted,
                            unselectedTextColor = colors.textMuted
                        )
                    )
                }
            }
        }
    ) { innerPadding ->
        Crossfade(
            targetState = uiState.activeTab,
            label = "tab_crossfade",
            modifier = Modifier
                .fillMaxSize()
                .padding(innerPadding)
        ) { tab ->
            when (tab) {
                AppTab.CELLULAR -> CellularScreen(
                    uiState = uiState,
                    onSelectSlot = viewModel::selectSimSlot,
                    onSelectMetric = viewModel::selectCellularMetric,
                    onShowMetricGuide = { showMetricGuide = true },
                    onExportText = viewModel::exportReportToDownloads,
                    onCopyReport = viewModel::copyFullReport,
                    onRequestPermissions = requestAllPermissions,
                    onEnableDemoMode = { viewModel.setDemoMode(true) }
                )

                AppTab.WIFI -> WifiScreen(
                    uiState = uiState,
                    onSelectBand = viewModel::selectWifiBand,
                    onSelectListMode = viewModel::selectWifiListMode,
                    onTriggerScan = viewModel::triggerWifiScan,
                    onRequestPermissions = requestAllPermissions,
                    onEnableDemoMode = { viewModel.setDemoMode(true) }
                )

                AppTab.LOCATION -> LocationScreen(
                    uiState = uiState,
                    onToggleUsedOnly = viewModel::setLocationUsedOnly,
                    onOpenNmeaSheet = { showNmeaSheet = true },
                    onCopyCoordinates = viewModel::copyCoordinates,
                    onRequestPermissions = requestAllPermissions,
                    onEnableDemoMode = { viewModel.setDemoMode(true) }
                )

                AppTab.DEVICE -> DeviceScreen(device = uiState.device)
            }
        }
    }

    if (showSettingsSheet) {
        SettingsBottomSheet(
            settings = uiState.settings,
            onDismiss = { showSettingsSheet = false },
            onSetRefreshInterval = viewModel::setRefreshInterval,
            onToggleDarkMode = viewModel::toggleDarkMode,
            onTogglePrivacyMask = viewModel::togglePrivacyMask,
            onToggleKeepScreenOn = viewModel::toggleKeepScreenOn,
            onToggleDemoMode = viewModel::setDemoMode,
            onSaveReport = {
                showSettingsSheet = false
                viewModel.exportReportToDownloads()
            },
            onCopyReport = {
                showSettingsSheet = false
                viewModel.copyFullReport()
            },
            onShareReport = {
                showSettingsSheet = false
                viewModel.shareFullReport()
            }
        )
    }

    if (showNmeaSheet) {
        NmeaBottomSheet(
            logs = uiState.location.nmeaLogs,
            onDismiss = { showNmeaSheet = false },
            onClear = viewModel::clearNmeaLogs,
            onCopyAll = viewModel::copyNmeaLogs
        )
    }

    if (showMetricGuide) {
        SignalMetricGuideDialog(onDismiss = { showMetricGuide = false })
    }
}
