import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit'
import { hilog } from '@kit.PerformanceAnalysisKit'
import { window } from '@kit.ArkUI'
import { Db } from '../model/Db'

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, 'Sdaily', 'onCreate')
    Db.init(this.context).catch((e: Error) => {
      hilog.error(0x0000, 'Sdaily', 'db init failed: %{public}s', e.message)
    })
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, 'Sdaily', 'loadContent failed: %{public}s', JSON.stringify(err))
        return
      }
      hilog.info(0x0000, 'Sdaily', 'loadContent ok')
    })
  }
}
