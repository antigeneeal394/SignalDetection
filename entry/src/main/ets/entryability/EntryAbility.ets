import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN: number = 0x0000;
const TAG: string = 'SignalClearAbility';

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    try {
      this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    } catch (err) {
      hilog.warn(DOMAIN, TAG, 'setColorMode skipped: %{public}s', JSON.stringify(err));
    }
    AppStorage.setOrCreate<string>('appFilesDir', this.context.filesDir);
    hilog.info(DOMAIN, TAG, 'EntryAbility onCreate');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageCreate');
    windowStage.getMainWindow().then((win: window.Window) => {
      AppStorage.setOrCreate<window.Window>('mainWindow', win);
      const isDark: boolean = AppStorage.get<boolean>('pref_darkMode') ?? false;
      const barBg: string = isDark ? '#122224' : '#FFFFFF';
      const barFg: string = isDark ? '#EAF6F5' : '#0F292A';
      win.setWindowSystemBarProperties({
        statusBarColor: barBg,
        statusBarContentColor: barFg,
        navigationBarColor: barBg,
        navigationBarContentColor: barFg
      }).catch((err: BusinessError) => {
        hilog.warn(DOMAIN, TAG, 'setWindowSystemBarProperties failed: %{public}s', err.message);
      });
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
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onBackground');
  }
}
