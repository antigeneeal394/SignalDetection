import { pasteboard } from '@kit.BasicServicesKit';
import { fileIo, picker } from '@kit.CoreFileKit';
import { common } from '@kit.AbilityKit';
import {
  AppSettings,
  DeviceTabState,
  LocationTabState,
  SimSlotState,
  WifiTabState
} from '../model/SignalModels';
import { ReportFormatter } from './ReportFormatter';

export interface ExportResult {
  success: boolean;
  message: string;
}

/**
 * Pure offline text diagnostic report exporter (Pasteboard, local sandbox, DocumentViewPicker).
 */
export class OfflineExporter {
  static buildFullTextReport(
    simSlots: SimSlotState[],
    wifi: WifiTabState,
    location: LocationTabState,
    device: DeviceTabState,
    settings: AppSettings
  ): string {
    return ReportFormatter.buildFullTextReport(simSlots, wifi, location, device, settings);
  }

  static async copyToPasteboard(text: string): Promise<ExportResult> {
    try {
      const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      const sysBoard: pasteboard.SystemPasteboard = pasteboard.getSystemPasteboard();
      await sysBoard.setData(data);
      return { success: true, message: '已复制到系统剪贴板' };
    } catch (_err) {
      return { success: false, message: '复制剪贴板失败' };
    }
  }

  static buildFileName(): string {
    return ReportFormatter.buildFileName();
  }

  static saveToSandbox(filesDir: string, text: string): ExportResult {
    try {
      const fileName: string = OfflineExporter.buildFileName();
      const filePath: string = `${filesDir}/${fileName}`;
      const f: fileIo.File = fileIo.openSync(filePath, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(f.fd, text);
      } finally {
        fileIo.closeSync(f.fd);
      }
      return { success: true, message: `已保存至应用目录: ${fileName}` };
    } catch (_err) {
      return { success: false, message: '保存本地文件失败' };
    }
  }

  static async saveWithPicker(context: common.UIAbilityContext, text: string): Promise<ExportResult> {
    try {
      const saveOptions: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      saveOptions.newFileNames = [OfflineExporter.buildFileName()];
      saveOptions.fileSuffixChoices = ['.txt'];
      const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
      const uris: Array<string> = await docPicker.save(saveOptions);
      if (uris.length === 0) {
        return { success: false, message: '已取消保存' };
      }
      const targetUri: string = uris[0];
      const f: fileIo.File = fileIo.openSync(targetUri, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
      try {
        fileIo.writeSync(f.fd, text);
      } finally {
        fileIo.closeSync(f.fd);
      }
      return { success: true, message: '离线检测报告 TXT 保存成功' };
    } catch (_err) {
      const fallback: ExportResult = OfflineExporter.saveToSandbox(context.filesDir, text);
      if (fallback.success) {
        return fallback;
      }
      return { success: false, message: '文件导出失败，请尝试复制文本' };
    }
  }
}
