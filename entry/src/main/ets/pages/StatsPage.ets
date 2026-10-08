import { RecordItem } from '../model/RecordTypes'
import { Theme, METHOD_NAMES } from '../theme/Theme'

const DIMS: string[] = ['日', '月', '季', '年']

@Component
export struct StatsPage {
  @Prop records: RecordItem[] = []
  bottomPadding: number = 80
  @State @Watch('onDimChange') dim: number = 1 // 默认月
  @State filteredRecords: RecordItem[] = []
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true))
  private canvasReady: boolean = false

  aboutToAppear(): void {
    this.updateFiltered()
  }

  onDimChange(): void {
    this.updateFiltered()
    if (this.canvasReady) {
      this.drawPie()
    }
  }

  updateFiltered(): void {
    const now = new Date()
    this.filteredRecords = this.records.filter((r: RecordItem) => this.matchDate(r.date, now))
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

  /** 近8周每周次数（本周为最后一根柱） */
  weekBars(): number[] {
    const bars: number[] = [0, 0, 0, 0, 0, 0, 0, 0]
    const now = new Date()
    const day = (now.getDay() + 6) % 7
    const monday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - day)
    for (const r of this.records) {
      const parts = r.date.split('-')
      if (parts.length !== 3) continue
      const d = new Date(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2]))
      const dayDiff = Math.floor((d.getTime() - monday.getTime()) / 86400000)
      const weekIdx = Math.floor(dayDiff / 7)
      if (weekIdx >= -7 && weekIdx <= 0) {
        bars[7 + weekIdx]++
      }
    }
    return bars
  }

  /** 绘制饼图（donut 风格，中心显示总次数） */
  drawPie(): void {
    const percents = this.methodPercents(this.filteredRecords)
    const w = 130
    const h = 130
    const cx = w / 2
    const cy = h / 2
    const r = 56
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

    // donut 中心孔
    this.ctx.beginPath()
    this.ctx.arc(cx, cy, 27, 0, Math.PI * 2)
    this.ctx.fillStyle = Theme.card
    this.ctx.fill()

    // 中心文字
    if (hasData) {
      this.ctx.fillStyle = '#3A4A3C'
      this.ctx.font = 'bold 22px sans-serif'
      this.ctx.textAlign = 'center'
      this.ctx.textBaseline = 'middle'
      this.ctx.fillText(`${this.filteredRecords.length}`, cx, cy - 6)
      this.ctx.fillStyle = '#8A9A8C'
      this.ctx.font = '10px sans-serif'
      this.ctx.fillText(`${DIMS[this.dim]}计`, cx, cy + 12)
    } else {
      this.ctx.fillStyle = '#8A9A8C'
      this.ctx.font = '11px sans-serif'
      this.ctx.textAlign = 'center'
      this.ctx.textBaseline = 'middle'
      this.ctx.fillText('暂无', cx, cy)
    }
  }

  @Builder
  StatCard(label: string, value: string, sub: string) {
    Column() {
      Text(value)
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.primary)
      Text(label)
        .fontSize(13)
        .fontColor(Theme.textSub)
        .margin({ top: 3 })
      Text(sub)
        .fontSize(11)
        .fontColor(Theme.textSub)
    }
    .layoutWeight(1)
    .padding({ top: 14, bottom: 14 })
    .borderRadius(14)
    .backgroundColor(Theme.card)
    .shadow(Theme.softShadow)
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
        Column() {
          // 概览卡
          Row({ space: 8 }) {
            this.StatCard('次数', `${this.filteredRecords.length}`, DIMS[this.dim])
            this.StatCard('均分', this.avgRating(this.filteredRecords), '1-5 星')
            this.StatCard('防护率', `${this.protectionRate(this.filteredRecords)}%`, '带防护')
          }
          .width('100%')
          .padding({ left: 16, right: 16 })

          // 方式占比 — 饼图 + 图例（横排紧凑，消除空白）
          Row({ space: 14 }) {
            Canvas(this.ctx)
              .width(130)
              .height(130)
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
                  Text(`${pc}%`)
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Theme.methodColor(idx))
                }
              }, (pc: number, idx: number) => `${idx}-${pc}`)
            }
            .justifyContent(FlexAlign.Center)
          }
          .width('100%')
          .padding(12)
          .borderRadius(14)
          .backgroundColor(Theme.card)
          .shadow(Theme.softShadow)
          .margin({ top: 8, left: 16, right: 16 })
          .justifyContent(FlexAlign.Center)

          // 近8周柱状图
          Column() {
            Text('近 8 周')
              .fontSize(13)
              .fontColor(Theme.textSub)
              .width('100%')
            Row() {
              ForEach(this.weekBars(), (n: number, idx: number) => {
                Column() {
                  Blank()
                  Column()
                    .width(22)
                    .height(Math.max(5, n * 16))
                    .borderRadius(5)
                    .backgroundColor(n > 0 ? Theme.primary : Theme.line)
                  Text(`${n}`)
                    .fontSize(11)
                    .fontColor(Theme.textSub)
                    .margin({ top: 4 })
                }
                .layoutWeight(1)
                .height(130)
                .justifyContent(FlexAlign.End)
              }, (n: number, idx: number) => `${idx}-${n}`)
            }
            .width('100%')
            .margin({ top: 8 })
          }
          .padding(12)
          .borderRadius(14)
          .backgroundColor(Theme.card)
          .shadow(Theme.softShadow)
          .margin({ top: 8, left: 16, right: 16, bottom: this.bottomPadding + 12 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%')
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
