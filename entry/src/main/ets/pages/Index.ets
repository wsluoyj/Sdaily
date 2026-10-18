import { RecordItem } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { Theme } from '../theme/Theme'
import { AppIcon, MIcon } from '../theme/AppIcons'
import { HomePage } from './HomePage'
import { StatsPage } from './StatsPage'
import { CalendarPage } from './CalendarPage'
import { MinePage } from './MinePage'
import { RecordPage } from './RecordPage'
import { LockGate } from '../components/LockGate'
import { window } from '@kit.ArkUI'

@Component
struct BarItem {
  index: number = 0
  label: string = ''
  icon: string = ''
  @Prop selected: boolean = false
  onTap: (i: number) => void = () => {}
  @State pressed: boolean = false

  build() {
    // 纵向：图标在上、文字在下；选中时整体套胶囊背景
    Column({ space: 2 }) {
      MIcon({ name: this.icon, iconSize: 22, color: this.selected ? Theme.primary : Theme.textSub })
      Text(this.label)
        .fontSize(11)
        .fontWeight(this.selected ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.selected ? Theme.primary : Theme.textSub)
    }
    .justifyContent(FlexAlign.Center)
    .padding({ left: 16, right: 16, top: 5, bottom: 5 })
    .borderRadius(18)
    .backgroundColor(this.selected ? Theme.primaryContainer : Color.Transparent)
    .scale({ x: this.pressed ? 0.92 : 1, y: this.pressed ? 0.92 : 1 })
    .animation({ duration: 120, curve: Curve.EaseOut })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        animateTo({ duration: 120, curve: Curve.EaseOut }, () => { this.pressed = true })
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        animateTo({ duration: 160, curve: Curve.EaseOut }, () => { this.pressed = false })
        if (event.type === TouchType.Up) {
          this.onTap(this.index)
        }
      }
    })
  }
}

@Entry
@Component
struct Index {
  @State curTab: number = 0
  @State records: RecordItem[] = []
  @State showEditor: boolean = false
  @State editing: RecordItem | null = null
  @State safeTop: number = 0
  @State safeBottom: number = 0
  @StorageProp('appLocked') appLocked: boolean = false
  // 启动页
  @State splashShow: boolean = true
  @State splashIn: boolean = false
  @State splashOut: boolean = false
  private barHeight: number = 66

  // 「我的」页覆盖弹窗的返回处理器（由 MinePage 注册）
  private mineBackHandler: () => boolean = () => false

  // 返回键 / 侧滑返回手势：逐级收起，不直接退桌面
  onBackPress(): boolean {
    // 1. 记录编辑页（最上层覆盖）
    if (this.showEditor) {
      this.closeEditor()
      return true
    }
    // 2. 「我的」页内覆盖弹窗（关于/恢复预览/密码/命名/伴侣管理）
    if (this.mineBackHandler()) {
      return true
    }
    // 3. 非首页 tab 先回首页
    if (this.curTab !== 0) {
      this.switchTab(0)
      return true
    }
    // 4. 首页正常退出（锁定页/启动页也允许退出，回前台会重新加锁）
    return false
  }

  private destroyed: boolean = false

  aboutToDisappear(): void {
    this.destroyed = true
  }

  aboutToAppear(): void {
    this.reload()
    // 应用锁状态由 EntryAbility.onForeground 统一设置，此处不再重复设置，
    // 避免异步回调在组件重建后执行导致 appLocked 被异常置为 true 的竞态
    const ctx = getContext(this)
    window.getLastWindow(ctx).then((win: window.Window) => {
      if (this.destroyed) return
      const sys = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM)
      // 真机上小白条（手势指示条）属于 NAVIGATION_BAR_INDICATOR，与 SYSTEM 取最大值
      const ind = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR)
      const topPx = Math.max(sys.topRect.height, ind.topRect.height)
      const bottomPx = Math.max(sys.bottomRect.height, ind.bottomRect.height)
      this.safeTop = px2vp(topPx)
      this.safeBottom = px2vp(bottomPx)
    }).catch(() => {})

    // 启动页：淡入 → 停留 → 淡出（组件销毁后不再执行回调）
    setTimeout(() => {
      if (this.destroyed) return
      animateTo({ duration: 450, curve: Curve.EaseOut }, () => {
        this.splashIn = true
      })
    }, 80)
    setTimeout(() => {
      if (this.destroyed) return
      animateTo({ duration: 400, curve: Curve.EaseIn }, () => {
        this.splashOut = true
      })
    }, 1500)
    setTimeout(() => {
      if (this.destroyed) return
      this.splashShow = false
    }, 1950)
  }

  reload(): void {
    Db.whenReady().then(() => {
      if (this.destroyed) return
      Db.listRecords().then((list: RecordItem[]) => {
        if (this.destroyed) return
        this.records = list
      })
    })
  }

  switchTab(i: number): void {
    animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.curTab = i
    })
  }

  toggleEditor(): void {
    // 点击切换：首次打开，再次点击关闭
    animateTo({ duration: 240, curve: Curve.EaseInOut }, () => {
      this.showEditor = !this.showEditor
      if (this.showEditor) {
        this.editing = null
      }
    })
  }

  openEditor(r: RecordItem | null): void {
    animateTo({ duration: 240, curve: Curve.EaseInOut }, () => {
      this.editing = r
      this.showEditor = true
    })
  }

  closeEditor(): void {
    animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.showEditor = false
    })
  }

  @Builder
  BottomBar() {
    Column() {
      Row() {
        // 左：首页 / 统计
        Row() {
          BarItem({ index: 0, label: '首页', icon: AppIcon.HOME, selected: !this.showEditor && this.curTab === 0, onTap: (i: number) => { this.closeEditor(); this.switchTab(i) } })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)

        Row() {
          BarItem({ index: 1, label: '统计', icon: AppIcon.CHART, selected: !this.showEditor && this.curTab === 1, onTap: (i: number) => { this.closeEditor(); this.switchTab(i) } })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)

        // 中央凸起 +（嵌入栏内，轻微上浮）
        Stack() {
          Column() {
            MIcon({ name: AppIcon.ADD, iconSize: 30, color: this.showEditor ? Theme.onPrimaryContainer : Theme.white })
          }
          .width(56)
          .height(56)
          .borderRadius(28)
          .justifyContent(FlexAlign.Center)
          .backgroundColor(this.showEditor ? Theme.primaryContainer : Theme.primary)
          .shadow(Theme.fabShadow)
          .rotate({ angle: this.showEditor ? 45 : 0 })
          .scale({ x: this.showEditor ? 0.94 : 1, y: this.showEditor ? 0.94 : 1 })
          .animation({ duration: 240, curve: Curve.EaseInOut })
        }
        .layoutWeight(1)
        .height(this.barHeight)
        .alignContent(Alignment.Center)
        .onClick(() => {
          this.toggleEditor()
        })

        // 右：日历 / 我的
        Row() {
          BarItem({ index: 2, label: '日历', icon: AppIcon.CALENDAR, selected: !this.showEditor && this.curTab === 2, onTap: (i: number) => { this.closeEditor(); this.switchTab(i) } })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)

        Row() {
          BarItem({ index: 3, label: '我的', icon: AppIcon.PERSON, selected: !this.showEditor && this.curTab === 3, onTap: (i: number) => { this.closeEditor(); this.switchTab(i) } })
        }
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .height(this.barHeight)
      // 背景延伸到系统导航栏后
      .padding({ bottom: 0 })
    }
    .width('100%')
    .padding({ bottom: this.safeBottom })
    .backgroundColor(Theme.card)
    .shadow({ radius: 10, color: '#1F3A4A3C', offsetX: 0, offsetY: -2 })
  }

  @Builder
  Content() {
    Stack() {
      if (this.curTab === 0) {
        HomePage({
          records: this.records,
          bottomPadding: 16,
          onAdd: () => { this.openEditor(null) },
          onEdit: (r: RecordItem) => { this.openEditor(r) }
        })
          .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 12 })))
      } else if (this.curTab === 1) {
        StatsPage({ records: this.records, bottomPadding: 16 })
          .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 12 })))
      } else if (this.curTab === 2) {
        CalendarPage({
          records: this.records,
          bottomPadding: 16,
          onEdit: (r: RecordItem) => { this.openEditor(r) }
        })
          .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 12 })))
      } else {
        MinePage({
          bottomPadding: 16,
          registerBack: (h: () => boolean) => { this.mineBackHandler = h },
          onDataChanged: () => {
            this.reload()
          }
        })
          .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 12 })))
      }
    }
    .width('100%')
    .layoutWeight(1)
  }

  @Builder
  SplashPage() {
    Stack() {
      // 健康励志插画（底色与应用背景一致，无缝衔接）
      Image($r('app.media.splash'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      Column() {
        Blank()
        // 图标 + 应用名
        Column() {
          Image($r('app.media.icon'))
            .width(72)
            .height(72)
            .borderRadius(20)
            .shadow({ radius: 16, color: '#334E8168', offsetX: 0, offsetY: 6 })
          Text('私迹')
            .fontSize(32)
            .fontWeight(FontWeight.Bold)
            .fontColor('#3F6E58')
            .margin({ top: 18 })
          Text('S D A I L Y')
            .fontSize(12)
            .fontColor('#6FA287')
            .letterSpacing(6)
            .margin({ top: 8 })
        }
        .justifyContent(FlexAlign.Center)

        Blank()
        Blank()
        // 励志标语（位于山丘上方的天空区）
        Text('记录每一天，遇见更好的自己')
          .fontSize(17)
          .fontColor('#66806C')
          .margin({ bottom: 340 })
      }
      .width('100%')
      .height('100%')
      .scale({ x: this.splashIn ? 1 : 1.05, y: this.splashIn ? 1 : 1.05 })
      .opacity(this.splashIn ? 1 : 0)
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .opacity(this.splashOut ? 0 : 1)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        Column() {
          this.Content()
        }
        .layoutWeight(1)
        .padding({ top: this.safeTop })

        this.BottomBar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor(Theme.bg)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      if (this.showEditor) {
        RecordPage({
          editing: this.editing,
          onClose: () => { this.closeEditor() },
          onSaved: () => {
            this.closeEditor()
            this.switchTab(0)
            this.reload()
          }
        })
          .transition(TransitionEffect.opacity(0).combine(TransitionEffect.translate({ y: 40 })))
      }

      if (this.appLocked) {
        LockGate({
          onUnlock: () => {
            AppStorage.setOrCreate('appLocked', false)
          }
        })
      }

      if (this.splashShow) {
        this.SplashPage()
      }
    }
    .width('100%')
    .height('100%')
  }
}
