import { batteryInfo, deviceInfo } from '@kit.BasicServicesKit';
import { display } from '@kit.ArkUI';
import { statfs } from '@kit.CoreFileKit';
import {
  BatteryInfoData,
  DeviceTabState,
  HardwareInfo,
  SystemInfoData
} from '../model/SignalModels';

/**
 * Pure offline HarmonyOS hardware, display, storage, battery, and system info collector.
 */
export class DeviceInfoCollector {
  private static mapChargingState(state: number): string {
    switch (state) {
      case 1:
        return '充电中';
      case 2:
        return '放电中';
      case 3:
        return '已充满';
      default:
        return '未充电';
    }
  }

  private static mapHealthState(state: number): string {
    switch (state) {
      case 1:
        return '良好';
      case 2:
        return '过热';
      case 3:
        return '过压';
      case 4:
        return '低温';
      case 5:
        return '老化损坏';
      default:
        return '未知';
    }
  }

  private static mapPluggedType(plugged: number): string {
    switch (plugged) {
      case 1:
        return '交流电源';
      case 2:
        return 'USB 供电';
      case 3:
        return '无线充电';
      default:
        return '电池';
    }
  }

  collect(filesDir: string): DeviceTabState {
    return {
      hardware: this.collectHardware(filesDir),
      battery: this.collectBattery(),
      system: this.collectSystem()
    };
  }

  private collectHardware(filesDir: string): HardwareInfo {
    let screenSize: string = '-';
    let screenRes: string = '-';
    let screenDpi: string = '-';
    let refreshHz: string = '-';

    try {
      const disp: display.Display = display.getDefaultDisplaySync();
      const w: number = disp.width;
      const h: number = disp.height;
      const dpi: number = disp.densityDPI;
      const xDpi: number = Number.isFinite(disp.xDPI) && disp.xDPI > 50 ? disp.xDPI : dpi;
      const yDpi: number = Number.isFinite(disp.yDPI) && disp.yDPI > 50 ? disp.yDPI : dpi;
      if (Number.isFinite(w) && w > 0 && Number.isFinite(h) && h > 0) {
        screenRes = `${w} × ${h} px`;
      }
      if (Number.isFinite(dpi) && dpi > 0) {
        screenDpi = `${dpi} dpi`;
      }
      if (Number.isFinite(disp.refreshRate) && disp.refreshRate > 0) {
        refreshHz = `${disp.refreshRate} Hz`;
      }
      if (Number.isFinite(w) && w > 0 && Number.isFinite(h) && h > 0 && Number.isFinite(xDpi) && xDpi > 0 && Number.isFinite(yDpi) && yDpi > 0) {
        const diag: number = Math.sqrt((w / xDpi) * (w / xDpi) + (h / yDpi) * (h / yDpi));
        screenSize = `${diag.toFixed(2)} inches`;
      }
    } catch (_err) {
      // Display metrics unavailable
    }

    let totalGb: number = 0;
    let usedGb: number = 0;
    if (filesDir.length > 0) {
      try {
        const rawTotal: number = statfs.getTotalSizeSync(filesDir);
        const rawFree: number = statfs.getFreeSizeSync(filesDir);
        const totalBytes: number = Number.isFinite(rawTotal) && rawTotal > 0 ? rawTotal : 0;
        const freeBytes: number = Number.isFinite(rawFree) ? Math.max(0, Math.min(totalBytes, rawFree)) : totalBytes;
        const gbDiv: number = 1024 * 1024 * 1024;
        totalGb = totalBytes / gbDiv;
        usedGb = Math.max(0, totalBytes - freeBytes) / gbDiv;
      } catch (_err) {
        totalGb = 0;
        usedGb = 0;
      }
    }

    let brand: string = '-';
    let manufacture: string = '-';
    let marketName: string = '-';
    let model: string = '-';
    let hwModel: string = '-';
    let abiList: string = '-';
    let displayVer: string = '-';
    let series: string = '-';
    let swModel: string = '-';
    let devType: string = '-';

    try {
      brand = deviceInfo.brand || '-';
      manufacture = deviceInfo.manufacture || '-';
      marketName = deviceInfo.marketName || '-';
      model = deviceInfo.productModel || '-';
      hwModel = deviceInfo.hardwareModel || '-';
      abiList = deviceInfo.abiList || '-';
      displayVer = deviceInfo.displayVersion || '-';
      series = deviceInfo.productSeries || '-';
      swModel = deviceInfo.softwareModel || '-';
      devType = deviceInfo.deviceType || '-';
    } catch (_err) {
      // Fallback values remain '-'
    }

    return {
      brand: brand,
      manufacture: manufacture,
      marketName: marketName,
      model: model,
      hardwareModel: hwModel,
      abiList: abiList,
      displayVersion: displayVer,
      productSeries: series,
      softwareModel: swModel,
      deviceType: devType,
      screenSizeInches: screenSize,
      screenResolution: screenRes,
      screenDensityDpi: screenDpi,
      maxRefreshRateHz: refreshHz,
      storageUsedGb: usedGb,
      storageTotalGb: totalGb
    };
  }

  private collectBattery(): BatteryInfoData {
    try {
      const soc: number = batteryInfo.batterySOC;
      const rawVolt: number = batteryInfo.voltage;
      let voltageV: number = 0;
      if (Number.isFinite(rawVolt) && rawVolt > 0) {
        if (rawVolt > 100000) {
          voltageV = rawVolt / 1000000;
        } else if (rawVolt > 100) {
          voltageV = rawVolt / 1000;
        } else {
          voltageV = rawVolt;
        }
      }
      const rawTemp: number = batteryInfo.batteryTemperature;
      const tempC: number = Number.isFinite(rawTemp) ? rawTemp / 10 : 0;
      const currentMa: number = batteryInfo.nowCurrent;
      return {
        status: DeviceInfoCollector.mapChargingState(Number(batteryInfo.chargingStatus)),
        technology: batteryInfo.technology && batteryInfo.technology.length > 0 ? batteryInfo.technology : 'Li-poly',
        health: DeviceInfoCollector.mapHealthState(Number(batteryInfo.healthStatus)),
        powerSource: DeviceInfoCollector.mapPluggedType(Number(batteryInfo.pluggedType)),
        levelPercent: Number.isFinite(soc) ? Math.max(0, Math.min(100, soc)) : 0,
        voltageVolts: voltageV,
        temperatureCelsius: tempC,
        nowCurrentMa: Number.isFinite(currentMa) ? `${currentMa} mA` : '-'
      };
    } catch (_err) {
      return {
        status: '-',
        technology: '-',
        health: '-',
        powerSource: '-',
        levelPercent: 0,
        voltageVolts: 0,
        temperatureCelsius: 0,
        nowCurrentMa: '-'
      };
    }
  }

  private collectSystem(): SystemInfoData {
    try {
      return {
        distributionOSName: deviceInfo.distributionOSName || 'HarmonyOS',
        distributionOSVersion: deviceInfo.distributionOSVersion || '-',
        osFullName: deviceInfo.osFullName || '-',
        sdkApiVersion: Number.isFinite(deviceInfo.sdkApiVersion) && deviceInfo.sdkApiVersion > 0 ? deviceInfo.sdkApiVersion : 0,
        firstApiVersion: Number.isFinite(deviceInfo.firstApiVersion) && deviceInfo.firstApiVersion > 0 ? deviceInfo.firstApiVersion : 0,
        osReleaseType: deviceInfo.osReleaseType || '-',
        securityPatchTag: deviceInfo.securityPatchTag || '-',
        bootloaderVersion: deviceInfo.bootloaderVersion || '-',
        buildType: deviceInfo.buildType || '-'
      };
    } catch (_err) {
      return {
        distributionOSName: 'HarmonyOS',
        distributionOSVersion: '-',
        osFullName: '-',
        sdkApiVersion: 0,
        firstApiVersion: 0,
        osReleaseType: '-',
        securityPatchTag: '-',
        bootloaderVersion: '-',
        buildType: '-'
      };
    }
  }
}
