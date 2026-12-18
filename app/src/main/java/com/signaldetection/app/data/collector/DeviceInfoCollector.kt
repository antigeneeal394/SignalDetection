package com.signaldetection.app.data.collector

import android.annotation.SuppressLint
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.display.DisplayManager
import android.os.BatteryManager
import android.os.Build
import android.os.Environment
import android.os.StatFs
import android.util.DisplayMetrics
import android.view.Display
import android.view.WindowManager
import com.signaldetection.app.data.model.BatteryInfo
import com.signaldetection.app.data.model.DeviceTabState
import com.signaldetection.app.data.model.HardwareInfo
import com.signaldetection.app.data.model.SystemInfo
import com.signaldetection.app.data.util.SignalConverters
import java.util.Locale
import kotlin.math.pow
import kotlin.math.sqrt

/**
 * Pure offline collector for Device Hardware, Screen, RAM/Storage, Battery, and Android System Info.
 */
class DeviceInfoCollector(private val context: Context) {

    fun collect(): DeviceTabState {
        return DeviceTabState(
            hardware = collectHardware(),
            battery = collectBattery(),
            system = collectSystem()
        )
    }

    private fun collectHardware(): HardwareInfo {
        val (sizeStr, resStr, dpiStr, maxHzStr) = collectDisplaySpecs()

        // RAM
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am?.getMemoryInfo(memInfo)
        val totalRamGb = memInfo.totalMem / (1024.0 * 1024.0 * 1024.0)
        val usedRamGb = (memInfo.totalMem - memInfo.availMem).coerceAtLeast(0L) / (1024.0 * 1024.0 * 1024.0)

        // Internal Storage
        val statFs = StatFs(Environment.getDataDirectory().path)
        val totalStorageBytes = statFs.totalBytes
        val availStorageBytes = statFs.availableBytes
        val totalStorageGb = totalStorageBytes / (1024.0 * 1024.0 * 1024.0)
        val usedStorageGb = (totalStorageBytes - availStorageBytes).coerceAtLeast(0L) / (1024.0 * 1024.0 * 1024.0)

        val soc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.SOC_MODEL.takeIf { it.isNotBlank() && it != Build.UNKNOWN } ?: Build.HARDWARE
        } else {
            Build.HARDWARE
        }

        val radio = runCatching { Build.getRadioVersion() }.getOrNull()
            ?.takeIf { it.isNotBlank() } ?: "unknown"

        return HardwareInfo(
            brand = Build.BRAND.uppercase(Locale.US),
            model = Build.MODEL,
            hardware = Build.HARDWARE,
            socModel = soc,
            supportedAbis = Build.SUPPORTED_ABIS.joinToString(", "),
            buildId = Build.ID,
            display = Build.DISPLAY,
            board = Build.BOARD,
            product = Build.PRODUCT,
            device = Build.DEVICE,
            baseband = radio,
            screenSizeInches = sizeStr,
            screenResolution = resStr,
            screenDensityDpi = dpiStr,
            maxRefreshRateHz = maxHzStr,
            ramUsedGb = usedRamGb,
            ramTotalGb = totalRamGb,
            storageUsedGb = usedStorageGb,
            storageTotalGb = totalStorageGb
        )
    }

    private data class DisplaySpecs(
        val inches: String,
        val resolution: String,
        val dpi: String,
        val maxHz: String
    )

    private fun collectDisplaySpecs(): DisplaySpecs {
        val dm = context.resources.displayMetrics
        val displayManager = context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
        val display = displayManager?.getDisplay(Display.DEFAULT_DISPLAY)

        val realMetrics = DisplayMetrics()
        val widthPx: Int
        val heightPx: Int
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val wm = context.getSystemService(Context.WINDOW_SERVICE) as? WindowManager
            val bounds = wm?.maximumWindowMetrics?.bounds
            widthPx = bounds?.width() ?: dm.widthPixels
            heightPx = bounds?.height() ?: dm.heightPixels
        } else {
            @Suppress("DEPRECATION")
            display?.getRealMetrics(realMetrics)
            widthPx = realMetrics.widthPixels.takeIf { it > 0 } ?: dm.widthPixels
            heightPx = realMetrics.heightPixels.takeIf { it > 0 } ?: dm.heightPixels
        }

        val xdpi = dm.xdpi.takeIf { it > 50f } ?: dm.densityDpi.toFloat()
        val ydpi = dm.ydpi.takeIf { it > 50f } ?: dm.densityDpi.toFloat()
        val diagonal = sqrt((widthPx / xdpi).toDouble().pow(2.0) + (heightPx / ydpi).toDouble().pow(2.0))

        val maxRefresh = runCatching {
            display?.supportedModes?.maxOfOrNull { it.refreshRate } ?: display?.refreshRate ?: 60f
        }.getOrDefault(60f)

        return DisplaySpecs(
            inches = String.format(Locale.US, "%.2f inches", diagonal),
            resolution = "$widthPx × $heightPx px",
            dpi = "${dm.densityDpi} dpi",
            maxHz = "${maxRefresh.toInt()} Hz"
        )
    }

    private fun collectBattery(): BatteryInfo {
        val intent = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        if (intent == null) return BatteryInfo()

        val statusInt = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        val status = when (statusInt) {
            BatteryManager.BATTERY_STATUS_CHARGING -> "充电中"
            BatteryManager.BATTERY_STATUS_DISCHARGING -> "放电中"
            BatteryManager.BATTERY_STATUS_FULL -> "已充满"
            BatteryManager.BATTERY_STATUS_NOT_CHARGING -> "未充电"
            else -> "未知"
        }

        val healthInt = intent.getIntExtra(BatteryManager.EXTRA_HEALTH, -1)
        val health = when (healthInt) {
            BatteryManager.BATTERY_HEALTH_GOOD -> "良好"
            BatteryManager.BATTERY_HEALTH_OVERHEAT -> "过热"
            BatteryManager.BATTERY_HEALTH_DEAD -> "老化损坏"
            BatteryManager.BATTERY_HEALTH_OVER_VOLTAGE -> "过压"
            BatteryManager.BATTERY_HEALTH_COLD -> "过冷"
            else -> "未知"
        }

        val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)
        val powerSource = when (plugged) {
            BatteryManager.BATTERY_PLUGGED_AC -> "交流电源"
            BatteryManager.BATTERY_PLUGGED_USB -> "USB 供电"
            BatteryManager.BATTERY_PLUGGED_WIRELESS -> "无线充电"
            else -> "电池"
        }

        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, 100).coerceAtLeast(1)
        val percent = if (level >= 0) (level * 100f / scale) else 0f

        val voltageMv = intent.getIntExtra(BatteryManager.EXTRA_VOLTAGE, 0)
        val voltageV = if (voltageMv > 100) voltageMv / 1000f else voltageMv.toFloat()

        val tempTenth = intent.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0)
        val tempC = tempTenth / 10f

        val tech = intent.getStringExtra(BatteryManager.EXTRA_TECHNOLOGY)?.ifBlank { "Li-ion" } ?: "Li-ion"
        val capacity = readBatteryCapacityMah(percent)

        return BatteryInfo(
            status = status,
            technology = tech,
            health = health,
            powerSource = powerSource,
            levelPercent = percent,
            voltageVolts = voltageV,
            temperatureCelsius = tempC,
            capacityMah = capacity
        )
    }

    @SuppressLint("PrivateApi")
    private fun readBatteryCapacityMah(percent: Float): String {
        // Attempt standard PowerProfile reflection first
        val reflected = runCatching {
            val clazz = Class.forName("com.android.internal.os.PowerProfile")
            val ctor = clazz.getConstructor(Context::class.java)
            val profile = ctor.newInstance(context)
            val method = clazz.getMethod("getBatteryCapacity")
            (method.invoke(profile) as? Double)?.toInt()
        }.getOrNull()

        if (reflected != null && reflected in 1000..20000) {
            return "$reflected mAh"
        }

        // Fallback: estimate from charge counter & percentage if available
        val bm = context.getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
        val chargeUah = bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CHARGE_COUNTER) ?: 0
        if (chargeUah > 0 && percent >= 5f) {
            val estimated = ((chargeUah / 1000.0) / (percent / 100.0)).toInt()
            if (estimated in 1000..20000) {
                return "约 $estimated mAh"
            }
        }
        return "-"
    }

    private fun collectSystem(): SystemInfo {
        val vmName = System.getProperty("java.vm.name") ?: "ART"
        val vmVer = System.getProperty("java.vm.version") ?: ""
        val javaVm = "$vmName $vmVer".trim()

        return SystemInfo(
            sdkInt = Build.VERSION.SDK_INT,
            release = Build.VERSION.RELEASE,
            versionName = SignalConverters.mapAndroidVersionName(Build.VERSION.SDK_INT),
            securityPatch = Build.VERSION.SECURITY_PATCH,
            bootloader = Build.BOOTLOADER,
            javaVm = javaVm,
            osArchitecture = System.getProperty("os.arch") ?: "-",
            osVersion = System.getProperty("os.version") ?: "-",
            runtimeVersion = System.getProperty("java.vm.specification.version") ?: "0.9"
        )
    }
}
