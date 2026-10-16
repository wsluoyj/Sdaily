import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { window } from '@kit.ArkUI'
import { Db } from '../model/Db'

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, 'Sdaily', 'onCreate')
    AppStorage.setOrCreate('appLocked', false)
    Db.init(this.context).catch((e: Error) => {
      hilog.error(0x0000, 'Sdaily', 'db init failed: %{public}s', e.message)
    })
  }

  onForeground(): void {
    // 回前台重新加锁（与安卓端一致，配置变更不会重建 Ability，不会误触发）
    Db.whenReady().then(() => {
      Db.getLockEnabled().then((on: boolean) => {
        if (on) {
          AppStorage.setOrCreate('appLocked', true)
        }
      })
    }).catch(() => {})
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    // 沉浸式：窗口全屏布局（背景铺到状态栏/手势条后面）+ 深色系统栏文字
    windowStage.getMainWindow().then((win: window.Window) => {
      win.setWindowLayoutFullScreen(true).catch((e: Error) => {
        hilog.error(0x0000, 'Sdaily', 'setWindowLayoutFullScreen failed: %{public}s', e.message)
      })
      win.setWindowSystemBarProperties({
        statusBarColor: '#00000000',
        statusBarContentColor: '#FF333333',
        navigationBarColor: '#00000000',
        navigationBarContentColor: '#FF333333'
      }).catch((e: Error) => {
        hilog.error(0x0000, 'Sdaily', 'setWindowSystemBarProperties failed: %{public}s', e.message)
      })
    }).catch(() => {})
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, 'Sdaily', 'loadContent failed: %{public}s', JSON.stringify(err))
        return
      }
      hilog.info(0x0000, 'Sdaily', 'loadContent ok')
    })
  }
}
