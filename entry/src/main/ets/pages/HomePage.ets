import { RecordItem } from '../model/RecordTypes'
import { Theme } from '../theme/Theme'
import { AppIcon, MIcon } from '../theme/AppIcons'

function pad2(n: number): string {
  return n < 10 ? '0' + n : '' + n
}

function relativeDay(date: string): string {
  const today = new Date()
  const tstr = `${today.getFullYear()}-${pad2(today.getMonth() + 1)}-${pad2(today.getDate())}`
  if (date === tstr) return '今天'
  const y = new Date(today.getFullYear(), today.getMonth(), today.getDate() - 1)
  const ystr = `${y.getFullYear()}-${pad2(y.getMonth() + 1)}-${pad2(y.getDate())}`
  if (date === ystr) return '昨天'
  const parts = date.split('-')
  if (parts.length === 3) {
    return `${parseInt(parts[1])}月${parseInt(parts[2])}日`
  }
  return date
}

interface DayGroup {
  date: string
  list: RecordItem[]
}

@Component
export struct HomePage {
  @Prop records: RecordItem[] = []
  bottomPadding: number = 80
  onAdd: () => void = () => {}
  onEdit: (r: RecordItem) => void = (_r: RecordItem) => {}
  @State pressedId: number = -1
  private touchDownX: number = 0
  private touchDownY: number = 0

  private monthCount(): number {
    const now = new Date()
    const ym = `${now.getFullYear()}-${pad2(now.getMonth() + 1)}`
    let n = 0
    for (const r of this.records) {
      if (r.date.startsWith(ym)) n++
    }
    return n
  }

  private todayCount(): number {
    const now = new Date()
    const ds = `${now.getFullYear()}-${pad2(now.getMonth() + 1)}-${pad2(now.getDate())}`
    let n = 0
    for (const r of this.records) {
      if (r.date === ds) n++
    }
    return n
  }

  private avgGap(): string {
    const now = new Date()
    const ym = `${now.getFullYear()}-${pad2(now.getMonth() + 1)}`
    const times: number[] = []
    for (const r of this.records) {
      if (r.date.startsWith(ym)) {
        const p = r.date.split('-')
        const t = r.time.split(':')
        if (p.length === 3 && t.length >= 2) {
          times.push(new Date(parseInt(p[0]), parseInt(p[1]) - 1, parseInt(p[2]),
            parseInt(t[0]), parseInt(t[1])).getTime())
        }
      }
    }
    if (times.length < 2) return '—'
    times.sort((a: number, b: number) => a - b)
    const days = (times[times.length - 1] - times[0]) / 86400000
    return (days / (times.length - 1)).toFixed(1)
  }

  private groups(): DayGroup[] {
    const map = new Map<string, RecordItem[]>()
    for (const r of this.records) {
      const arr = map.get(r.date)
      if (arr === undefined) {
        map.set(r.date, [r])
      } else {
        arr.push(r)
      }
    }
    const out: DayGroup[] = []
    map.forEach((list: RecordItem[], date: string) => {
      out.push({ date, list })
    })
    return out
  }

  @Builder
  OverviewCard() {
    Column() {
      Text(`${new Date().getMonth() + 1}月概览`)
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(Theme.onPrimaryContainer)
        .width('100%')
      Row() {
        Text(`${this.monthCount()}`)
          .fontSize(40)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.primary)
        Text(` 次 · 今日 ${this.todayCount()} 次`)
          .fontSize(14)
          .fontColor(Theme.onPrimaryContainer)
          .margin({ bottom: 8 })
      }
      .width('100%')
      .margin({ top: 12 })
      Text(this.records.length > 0 && this.records[0] !== undefined ?
        `上次记录：${relativeDay(this.records[0].date)} ${this.records[0].time}` : '上次记录：暂无')
        .fontSize(13)
        .fontColor(Theme.onPrimaryContainer)
        .width('100%')
        .margin({ top: 6 })
      Text(`平均间隔：${this.avgGap()} 天`)
        .fontSize(13)
        .fontColor(Theme.onPrimaryContainer)
        .width('100%')
        .margin({ top: 2 })
    }
    .width('100%')
    .padding(18)
    .borderRadius(20)
    .backgroundColor(Theme.primaryContainer)
    .shadow(Theme.softShadow)
  }

  @Builder
  AddButton() {
    Row() {
      MIcon({ name: AppIcon.ADD, iconSize: 22, color: Theme.white })
      Text(' 记录一次')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .fontColor(Theme.white)
        .margin({ left: 6 })
    }
    .width('100%')
    .height(52)
    .borderRadius(16)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(Theme.primary)
    .shadow(Theme.softShadow)
    .opacity(1)
    .onClick(() => {
      this.onAdd()
    })
  }

  @Builder
  RecordCard(r: RecordItem) {
    Column() {
      Row() {
        Text(r.methodLabel())
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.methodColor(r.method))
          .layoutWeight(1)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Blank()
        Text(r.time)
          .fontSize(12)
          .fontColor(Theme.textSub)
      }
      .width('100%')

      if (r.rating > 0 || r.durationMin > 0 || r.partnerName !== '' || r.location !== '') {
        Row() {
          if (r.rating > 0) {
            Text('★'.repeat(r.rating))
              .fontSize(13)
              .fontColor(Theme.star)
          }
          if (r.durationMin > 0) {
            Text(`${r.durationMin} 分钟`)
              .fontSize(12)
              .fontColor(Theme.textSub)
              .margin({ left: 8 })
          }
          if (r.partnerName !== '') {
            Text(`与 ${r.partnerName}`)
              .fontSize(12)
              .fontColor(Theme.textSub)
              .margin({ left: 8 })
          }
          if (r.location !== '') {
            Text(`@${r.location}`)
              .fontSize(12)
              .fontColor(Theme.textSub)
              .margin({ left: 8 })
          }
        }
        .width('100%')
        .margin({ top: 4 })
      }

      if (r.note !== '') {
        Text(r.note)
          .fontSize(12)
          .fontColor(Theme.textSub)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .margin({ top: 4 })
      }
    }
    .width('100%')
    .padding(14)
    .borderRadius(16)
    .backgroundColor(Theme.card)
    .shadow(Theme.softShadow)
    .scale({ x: this.pressedId === r.id ? 0.98 : 1, y: this.pressedId === r.id ? 0.98 : 1 })
    .animation({ duration: 120, curve: Curve.EaseOut })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressedId = r.id
        this.touchDownX = event.touches[0].x
        this.touchDownY = event.touches[0].y
      } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
        this.pressedId = -1
        if (event.type === TouchType.Up) {
          const dx = Math.abs(event.touches[0].x - this.touchDownX)
          const dy = Math.abs(event.touches[0].y - this.touchDownY)
          // 移动距离超过阈值视为滑动，不触发编辑
          if (dx < 10 && dy < 10) {
            this.onEdit(r)
          }
        }
      }
    })
  }

  build() {
    Column() {
      if (this.records.length === 0) {
        // 空态：概览卡 + 按钮 + 引导
        Scroll() {
          Column() {
            this.OverviewCard()
            this.AddButton()
            Column() {
              Text('🌿')
                .fontSize(44)
              Text('还没有记录')
                .fontSize(15)
                .fontColor(Theme.textSub)
                .margin({ top: 10 })
              Text('点击「记录一次」开始第一条')
                .fontSize(12)
                .fontColor(Theme.textSub)
                .margin({ top: 4 })
            }
            .width('100%')
            .padding({ top: 48 })
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 14, bottom: this.bottomPadding + 16 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      } else {
        List({ space: 10 }) {
          ListItem() {
            this.OverviewCard()
          }
          ListItem() {
            this.AddButton()
          }
          ForEach(this.groups(), (g: DayGroup) => {
            ListItem() {
              Text(`${relativeDay(g.date)} · ${g.list.length} 次`)
                .fontSize(13)
                .fontColor(Theme.textSub)
                .width('100%')
                .padding({ left: 4, top: 6, bottom: 2 })
            }
            ForEach(g.list, (r: RecordItem) => {
              ListItem() {
                this.RecordCard(r)
              }
            }, (r: RecordItem) => `${r.id}_${r.updated}`)
          }, (g: DayGroup) => `${g.date}|${g.list.map((r: RecordItem): string => `${r.id}_${r.updated}`).join(',')}`)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: this.bottomPadding })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Theme.bg)
  }
}
