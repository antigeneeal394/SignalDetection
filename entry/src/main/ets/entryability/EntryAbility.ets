import { AbilityConstant, Configuration, ConfigurationConstant, EnvironmentCallback, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN: number = 0x0000;
const TAG: string = 'SignalClearAbility';

export default class EntryAbility extends UIAbility {
  private envCallbackId: number = -1;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    AppStorage.setOrCreate<string>('appFilesDir', this.context.filesDir);
    try {
      const initDark: boolean = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      AppStorage.setOrCreate<boolean>('systemDarkMode', initDark);
      const envCallback: EnvironmentCallback = {
        onConfigurationUpdated(config: Configuration): void {
          const mode: string = AppStorage.get<string>('pref_themeMode') ?? 'system';
          if (mode === 'system' && config.colorMode !== undefined && config.colorMode !== ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET) {
            const nextDark: boolean = config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
            AppStorage.setOrCreate<boolean>('systemDarkMode', nextDark);
          }
        },
        onMemoryLevel(_level: AbilityConstant.MemoryLevel): void {
          // No-op
        }
      };
      this.envCallbackId = this.context.getApplicationContext().on('environment', envCallback);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'register environment callback skipped: %{public}s', JSON.stringify(err));
    }
    hilog.info(DOMAIN, TAG, 'EntryAbility onCreate');
  }

  onDestroy(): void {
    if (this.envCallbackId >= 0) {
      try {
        this.context.getApplicationContext().off('environment', this.envCallbackId).catch((err: BusinessError) => {
          hilog.warn(DOMAIN, TAG, 'off environment failed: %{public}s', err.message);
        });
      } catch (_err) {
        // Ignore cleanup failure
      }
      this.envCallbackId = -1;
    }
    hilog.info(DOMAIN, TAG, 'EntryAbility onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageCreate');
    windowStage.getMainWindow().then((win: window.Window) => {
      AppStorage.setOrCreate<window.Window>('mainWindow', win);
      const themeMode: string = AppStorage.get<string>('pref_themeMode') ?? 'system';
      const sysDark: boolean = AppStorage.get<boolean>('systemDarkMode') ?? false;
      const isDark: boolean = themeMode === 'dark' || (themeMode === 'system' && sysDark);
      const barBg: string = isDark ? '#122124' : '#FFFFFF';
      const barFg: string = isDark ? '#EAF6F5' : '#0F292A';
      win.setWindowSystemBarProperties({
        statusBarColor: barBg,
        statusBarContentColor: barFg,
        navigationBarColor: barBg,
        navigationBarContentColor: barFg
      }).catch((err: BusinessError) => {
        hilog.warn(DOMAIN, TAG, 'setWindowSystemBarProperties failed: %{public}s', err.message);
      });
      const keepScreenOn: boolean = AppStorage.get<boolean>('pref_keepScreenOn') ?? false;
      if (keepScreenOn) {
        win.setWindowKeepScreenOn(true).catch((err: BusinessError) => {
          hilog.warn(DOMAIN, TAG, 'setWindowKeepScreenOn failed: %{public}s', err.message);
        });
      }
    }).catch((err: BusinessError) => {
      hilog.warn(DOMAIN, TAG, 'getMainWindow failed: %{public}s', err.message);
    });

    windowStage.loadContent('pages/Index', (err: BusinessError) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load pages/Index. Cause: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, TAG, 'Loaded pages/Index successfully.');
    });
  }

  onWindowStageDestroy(): void {
    AppStorage.delete('mainWindow');
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onBackground');
  }
}
