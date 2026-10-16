import { Theme } from '../theme/Theme'
import { AppIcon, MIcon } from '../theme/AppIcons'
import { AppLock } from '../model/AppLock'

/**
 * 全屏应用锁遮罩：冷启动 / 回前台时覆盖在所有内容之上。
 */
@Component
export struct LockGate {
  onUnlock: () => void = () => {}
  @State tip: string = '正在验证身份…'
  @State failed: boolean = false
  private finished: boolean = false

  aboutToAppear(): void {
    this.startVerify()
  }

  async startVerify(): Promise<void> {
    this.failed = false
    this.tip = '正在验证身份…'
    const ok = await AppLock.verify()
    if (this.finished) {
      return
    }
    if (ok) {
      this.tip = '验证成功'
      setTimeout(() => {
        this.onUnlock()
      }, 150)
    } else {
      this.failed = true
      this.tip = AppLock.lastUnavailable ? '未检测到可用指纹或面容' : '验证未通过，请重试'
    }
  }

  build() {
    Column() {
      Column() {
        MIcon({ name: AppIcon.LOCK, iconSize: 40, color: Theme.primary })
      }
      .width(96)
      .height(96)
      .borderRadius(48)
      .backgroundColor(Theme.primaryContainer)
      .justifyContent(FlexAlign.Center)
      .shadow(Theme.softShadow)

      Text('私迹已锁定')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.text)
        .margin({ top: 22 })

      Text(this.tip)
        .fontSize(13)
        .fontColor(Theme.textSub)
        .margin({ top: 8 })

      if (this.failed) {
        Row() {
          Text('指纹 / 面容解锁')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(Theme.white)
        }
        .height(48)
        .padding({ left: 32, right: 32 })
        .borderRadius(24)
        .backgroundColor(Theme.primary)
        .shadow(Theme.fabShadow)
        .margin({ top: 28 })
        .onClick(() => {
          this.startVerify()
        })
      } else {
        LoadingProgress()
          .width(34)
          .height(34)
          .color(Theme.primary)
          .margin({ top: 28 })
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor(Theme.bg)
  }
}
