import { RecordItem } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { Theme, METHOD_NAMES } from '../theme/Theme'

const DIMS: string[] = ['日', '月', '季', '年']

@Component
export struct StatsPage {
  @Prop records: RecordItem[] = []
  bottomPadding: number = 80
  @State dim: number = 1 // 默认月

  /** 当前维度的日期前缀匹配 */
  matchDate(date: string, now: Date): boolean {
    const p = (n: number): string => n < 10 ? '0' + n : '' + n
    const y = `${now.getFullYear()}`
    const ym = `${y}-${p(now.getMonth() + 1)}`
    const ymd = `${ym}-${p(now.getDate())}`
    if (this.dim === 0) return date === ymd
    if (this.dim === 1) return date.startsWith(ym)
    if (this.dim === 2) {
      const q = Math.floor(now.getMonth() / 3)
      const m = now.getMonth() + 1
      return date.startsWith(y) && m >= q * 3 + 1 && m <= q * 3 + 3
    }
    return date.startsWith(y)
  }

  filtered(): RecordItem[] {
    const now = new Date()
    return this.records.filter((r: RecordItem) => this.matchDate(r.date, now))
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

  /** 近8周每周次数（本周为最后一根柱） */
  weekBars(): number[] {
    const bars: number[] = [0, 0, 0, 0, 0, 0, 0, 0]
    const now = new Date()
    const day = (now.getDay() + 6) % 7 // 周一=0
    const monday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - day)
    for (const r of this.records) {
      const parts = r.date.split('-')
      if (parts.length !== 3) continue
      const d = new Date(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2]))
      const diff = Math.floor((monday.getTime() - d.getTime()) / (7 * 86400000))
      if (diff >= 0 && diff <= 7) {
        bars[7 - diff]++
      }
    }
    return bars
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
            this.StatCard('次数', `${this.filtered().length}`, DIMS[this.dim])
            this.StatCard('平均满意度', this.avgRating(this.filtered()), '1-5 星')
            this.StatCard('防护占比', `${this.filtered().length === 0 ? 0 : Math.round(this.filtered().filter((r: RecordItem) => r.protectedAct).length * 100 / this.filtered().length)}%`, '带防护')
          }
          .width('100%')
          .padding({ left: 16, right: 16 })

          // 方式占比
          Column() {
            Text('方式占比')
              .fontSize(13)
              .fontColor(Theme.textSub)
              .width('100%')
            Row({ space: 8 }) {
              ForEach(this.methodPercents(this.filtered()), (pc: number, idx: number) => {
                Row({ space: 6 }) {
                  Circle()
                    .width(8)
                    .height(8)
                    .fill(Theme.methodColor(idx))
                  Text(`${METHOD_NAMES[idx]} ${pc}%`)
                    .fontSize(12)
                    .fontColor(Theme.text)
                }
              }, (pc: number, idx: number) => `${idx}-${pc}`)
            }
            .width('100%')
            .margin({ top: 8 })
          }
          .padding(12)
          .borderRadius(14)
          .backgroundColor(Theme.card)
          .shadow(Theme.softShadow)
          .margin({ top: 8, left: 16, right: 16 })
          .alignItems(HorizontalAlign.Start)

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
