import { RecordItem } from '../model/RecordTypes'
import { Theme, METHOD_NAMES } from '../theme/Theme'

const DIMS: string[] = ['日', '月', '季', '年']

// 概览卡独立组件：@Prop 单向同步，维度/数据变化时才会刷新（按值 @Builder 不更新）
@Component
struct StatCardView {
  @Prop label: string = ''
  @Prop value: string = ''
  @Prop sub: string = ''

  build() {
    Column() {
      Text(this.value)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.primary)
      Text(this.label)
        .fontSize(13)
        .fontColor(Theme.textSub)
        .margin({ top: 3 })
      Text(this.sub)
        .fontSize(11)
        .fontColor(Theme.textSub)
    }
    .layoutWeight(1)
    .padding({ top: 14, bottom: 14 })
    .borderRadius(14)
    .backgroundColor(Theme.card)
    .shadow(Theme.softShadow)
  }
}

@Component
export struct StatsPage {
  @Prop @Watch('refresh') records: RecordItem[] = []
  bottomPadding: number = 80
  @State @Watch('refresh') dim: number = 1 // 默认月
  @State filteredRecords: RecordItem[] = []
  @State periodLabels: string[] = ['-', '-', '-']
  @State periodCounts: number[] = [0, 0, 0]
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true))
  private canvasReady: boolean = false

  aboutToAppear(): void {
    this.refreshData()
  }

  refresh(): void {
    this.refreshData()
    if (this.canvasReady) {
      this.drawPie()
    }
  }

  refreshData(): void {
    const now = new Date()
    this.filteredRecords = this.records.filter((r: RecordItem) => this.matchDate(r.date, now))
    this.updatePeriodBars(now)
  }

  /** 当前维度的日期过滤 */
  matchDate(date: string, now: Date): boolean {
    const p = (n: number): string => n < 10 ? '0' + n : '' + n
    const y = `${now.getFullYear()}`
    const ym = `${y}-${p(now.getMonth() + 1)}`
    const ymd = `${ym}-${p(now.getDate())}`
    if (this.dim === 0) return date === ymd
    if (this.dim === 1) return date.startsWith(ym)
    if (this.dim === 2) {
      const q = Math.floor(now.getMonth() / 3)
      const recMonth = parseInt(date.substring(5, 7), 10)
      return date.startsWith(y) && recMonth >= q * 3 + 1 && recMonth <= q * 3 + 3
    }
    return date.startsWith(y)
  }

  /** 最大余数法：整数百分比之和恒等于 100 */
  methodPercents(list: RecordItem[]): number[] {
    const counts: number[] = [0, 0, 0, 0]
    for (const r of list) {
      if (r.method >= 0 && r.method <= 3) counts[r.method]++
    }
    const total = list.length
    if (total === 0) return [0, 0, 0, 0]
    const raw: number[] = counts.map((c: number) => c * 100 / total)
    const floor: number[] = raw.map((v: number) => Math.floor(v))
    let remain = 100 - floor.reduce((a: number, b: number) => a + b, 0)
    const order: number[] = [0, 1, 2, 3].sort((a: number, b: number) => (raw[b] - floor[b]) - (raw[a] - floor[a]))
    for (const idx of order) {
      if (remain <= 0) break
      if (counts[idx] > 0) {
        floor[idx]++
        remain--
      }
    }
    return floor
  }

  avgRating(list: RecordItem[]): string {
    let sum = 0
    let n = 0
    for (const r of list) {
      if (r.rating > 0) {
        sum += r.rating
        n++
      }
    }
    return n === 0 ? '-' : (sum / n).toFixed(1)
  }

  protectionRate(list: RecordItem[]): number {
    if (list.length === 0) return 0
    let c = 0
    for (const r of list) {
      if (r.protectedAct) c++
    }
    return Math.round(c * 100 / list.length)
  }

  /** 与当前维度对应的前三个时间段（含当前），随 日/月/季/年 联动 */
  updatePeriodBars(now: Date): void {
    const p = (n: number): string => n < 10 ? '0' + n : '' + n
    const labels: string[] = []
    const counts: number[] = []
    const countIn = (test: (date: string) => boolean): number => {
      let c = 0
      for (const r of this.records) {
        if (test(r.date)) c++
      }
      return c
    }
    if (this.dim === 0) {
      // 近 3 天：前天 / 昨天 / 今天
      for (let i = 2; i >= 0; i--) {
        const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - i)
        const key = `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`
        labels.push(i === 2 ? '前天' : (i === 1 ? '昨天' : '今天'))
        counts.push(countIn((date: string): boolean => date === key))
      }
    } else if (this.dim === 1) {
      // 近 3 月
      for (let i = 2; i >= 0; i--) {
        const d = new Date(now.getFullYear(), now.getMonth() - i, 1)
        const key = `${d.getFullYear()}-${p(d.getMonth() + 1)}`
        labels.push(`${d.getMonth() + 1}月`)
        counts.push(countIn((date: string): boolean => date.startsWith(key)))
      }
    } else if (this.dim === 2) {
      // 近 3 季（跨年回退）
      const curQ = Math.floor(now.getMonth() / 3)
      for (let i = 2; i >= 0; i--) {
        const qIdx = curQ - i
        const year = now.getFullYear() + Math.floor(qIdx / 4)
        const q = ((qIdx % 4) + 4) % 4
        const m1 = q * 3 + 1
        const m2 = q * 3 + 3
        labels.push(`Q${q + 1}`)
        counts.push(countIn((date: string): boolean => {
          if (!date.startsWith(`${year}`)) return false
          const rm = parseInt(date.substring(5, 7), 10)
          return rm >= m1 && rm <= m2
        }))
      }
    } else {
      // 近 3 年
      for (let i = 2; i >= 0; i--) {
        const yy = now.getFullYear() - i
        labels.push(`${yy}`)
        counts.push(countIn((date: string): boolean => date.startsWith(`${yy}`)))
      }
    }
    this.periodLabels = labels
    this.periodCounts = counts
  }

  maxPeriodCount(): number {
    let m = 1
    for (const n of this.periodCounts) {
      if (n > m) m = n
    }
    return m
  }

  /** 绘制实心饼图 */
  drawPie(): void {
    const percents = this.methodPercents(this.filteredRecords)
    const w = 110
    const h = 110
    const cx = w / 2
    const cy = h / 2
    const r = 52
    this.ctx.clearRect(0, 0, w, h)

    let startAngle = -Math.PI / 2
    let hasData = false

    for (let i = 0; i < 4; i++) {
      if (percents[i] === 0) continue
      hasData = true
      const sweep = percents[i] / 100 * Math.PI * 2
      this.ctx.beginPath()
      this.ctx.moveTo(cx, cy)
      this.ctx.arc(cx, cy, r, startAngle, startAngle + sweep)
      this.ctx.closePath()
      this.ctx.fillStyle = Theme.methodColor(i)
      this.ctx.fill()
      startAngle += sweep
    }

    if (!hasData) {
      this.ctx.beginPath()
      this.ctx.arc(cx, cy, r, 0, Math.PI * 2)
      this.ctx.fillStyle = Theme.line
      this.ctx.fill()
    }
  }

  build() {
    Column() {
      Text('统计')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.text)
        .width('100%')
        .padding({ left: 16, top: 12, bottom: 8 })

      Row({ space: 8 }) {
        ForEach(DIMS, (d: string, idx: number) => {
          Text(d)
            .fontSize(14)
            .fontColor(this.dim === idx ? '#FFFFFF' : Theme.text)
            .backgroundColor(this.dim === idx ? Theme.primary : Theme.card)
            .padding({ left: 18, right: 18, top: 6, bottom: 6 })
            .borderRadius(16)
            .onClick(() => {
              this.dim = idx
            })
        }, (d: string) => d)
      }
      .width('100%')
      .padding({ left: 16, bottom: 8 })

      Scroll() {
        // 统一左右 16 边距，三块卡片完全对齐
        Column() {
          // 概览卡
          Row({ space: 8 }) {
            StatCardView({ label: '次数', value: `${this.filteredRecords.length}`, sub: DIMS[this.dim] })
            StatCardView({ label: '均分', value: this.avgRating(this.filteredRecords), sub: '1-5 星' })
            StatCardView({ label: '防护率', value: `${this.protectionRate(this.filteredRecords)}%`, sub: '带防护' })
          }
          .width('100%')

          // 方式占比 — 实心饼图 + 图例（百分比右对齐填满块宽）
          Row({ space: 16 }) {
            Canvas(this.ctx)
              .width(110)
              .height(110)
              .onReady(() => {
                this.canvasReady = true
                this.drawPie()
              })

            Column({ space: 8 }) {
              ForEach(this.methodPercents(this.filteredRecords), (pc: number, idx: number) => {
                Row({ space: 6 }) {
                  Circle()
                    .width(10)
                    .height(10)
                    .fill(Theme.methodColor(idx))
                  Text(METHOD_NAMES[idx])
                    .fontSize(12)
                    .fontColor(Theme.text)
                  Blank()
                  Text(`${pc}%`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Theme.methodColor(idx))
                }
                .width('100%')
              }, (pc: number, idx: number) => `${idx}-${pc}`)
            }
            .layoutWeight(1)
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .padding(12)
          .borderRadius(14)
          .backgroundColor(Theme.card)
          .shadow(Theme.softShadow)
          .margin({ top: 8 })

          // 近 3 个时间段柱状图（随 日/月/季/年 联动）
          Column() {
            Text(`近 3 ${DIMS[this.dim]}`)
              .fontSize(13)
              .fontColor(Theme.textSub)
              .width('100%')
            Row({ space: 24 }) {
              ForEach(this.periodCounts, (n: number, idx: number) => {
                Column() {
                  Text(`${n}`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(n > 0 ? Theme.primary : Theme.textSub)
                  Column()
                    .width(36)
                    .height(Math.max(6, Math.round(90 * n / this.maxPeriodCount())))
                    .borderRadius(6)
                    .backgroundColor(n > 0 ? Theme.primary : Theme.line)
                    .margin({ top: 4 })
                  Text(this.periodLabels[idx])
                    .fontSize(11)
                    .fontColor(Theme.textSub)
                    .margin({ top: 6 })
                }
                .layoutWeight(1)
                .height(140)
                .justifyContent(FlexAlign.End)
              }, (n: number, idx: number) => `${this.dim}-${idx}-${n}`)
            }
            .width('100%')
            .margin({ top: 10 })
          }
          .padding(12)
          .borderRadius(14)
          .backgroundColor(Theme.card)
          .shadow(Theme.softShadow)
          .margin({ top: 8, bottom: this.bottomPadding + 12 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
        .padding({ left: 16, right: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
