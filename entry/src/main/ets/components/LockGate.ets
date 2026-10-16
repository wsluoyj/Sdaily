import { Theme } from '../theme/Theme'
import { AppIcon, MIcon } from '../theme/AppIcons'
import { AppLock } from '../model/AppLock'
import { Db } from '../model/Db'
import { promptAction } from '@kit.ArkUI'

/**
 * 全屏应用锁遮罩：冷启动 / 回前台时覆盖在所有内容之上。
 * 验证失败时提供「重试」与「关闭应用锁」两个选项，避免用户被卡死在锁屏页。
 */
@Component
export struct LockGate {
  onUnlock: () => void = () => {}
  @State tip: string = '正在验证身份…'
  @State failed: boolean = false
  @State failCount: number = 0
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
      this.failCount += 1
      this.tip = AppLock.failText(true)
    }
  }

  disableLock(): void {
    promptAction.showDialog({
      title: '关闭应用锁？',
      message: '关闭后下次启动将不再验证指纹 / 面容',
      buttons: [
        { text: '取消', color: Theme.textSub },
        { text: '关闭', color: Theme.danger }
      ]
    }).then((result) => {
      if (result.index === 1) {
        Db.setPref('lock_enabled', '0').then(() => {
          this.finished = true
          this.onUnlock()
        })
      }
    })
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
        Column({ space: 20 }) {
          Row() {
            Text('重试验证')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(Theme.white)
          }
          .height(48)
          .padding({ left: 32, right: 32 })
          .borderRadius(24)
          .backgroundColor(Theme.primary)
          .shadow(Theme.fabShadow)
          .onClick(() => {
            this.startVerify()
          })

          // 连续失败 10 次后才显示关闭应用锁选项（防绕过，也防误触）
          if (this.failCount >= 10) {
            Text('无法验证？关闭应用锁')
              .fontSize(12)
              .fontColor(Theme.textSub)
              .opacity(0.7)
              .onClick(() => {
                this.disableLock()
              })
          } else {
            Text(`验证失败 ${this.failCount} 次，连续失败 10 次后可选择关闭应用锁`)
              .fontSize(11)
              .fontColor(Theme.textSub)
              .opacity(0.6)
          }
        }
        .margin({ top: 28 })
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
