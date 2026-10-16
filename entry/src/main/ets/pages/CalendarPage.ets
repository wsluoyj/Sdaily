import { RecordItem } from '../model/RecordTypes'
import { Theme } from '../theme/Theme'

const WEEK_HEAD: string[] = ['一', '二', '三', '四', '五', '六', '日']

// 圆点语义色：体内无防护红 / 体外与体内有防护绿 / 其他青
const DOT_RED: string = '#CC5A50'
const DOT_GREEN: string = '#5B9E6B'
const DOT_CYAN: string = '#4A9BC4'

@Component
export struct CalendarPage {
  @Prop records: RecordItem[] = []
  bottomPadding: number = 80
  onEdit: (r: RecordItem) => void = (_r: RecordItem) => {}
  @State year: number = new Date().getFullYear()
  @State month: number = new Date().getMonth() + 1
  @State selDate: string = ''
  private cellH: number = 43

  recordsOf(date: string): RecordItem[] {
    return this.records.filter((r: RecordItem) => r.date === date)
  }

  /** 记录集签名：任何增删改都会改变行键，强制网格重建以实时刷新圆点 */
  recordsSig(): string {
    return this.records.map((r: RecordItem): string => `${r.id}_${r.updated}`).join(',')
  }

  dateStr(d: number): string {
    const mm = this.month < 10 ? '0' + this.month : '' + this.month
    const dd = d < 10 ? '0' + d : '' + d
    return `${this.year}-${mm}-${dd}`
  }

  /** 计算日历网格（6行7列，0表示空格） */
  calendarRows(): number[][] {
    const first = new Date(this.year, this.month - 1, 1)
    const lead = (first.getDay() + 6) % 7
    const days = new Date(this.year, this.month, 0).getDate()
    const cells: number[] = []
    for (let i = 0; i < lead; i++) cells.push(0)
    for (let i = 1; i <= days; i++) cells.push(i)
    while (cells.length % 7 !== 0) cells.push(0)
    while (cells.length < 42) cells.push(0)
    const rows: number[][] = []
    for (let i = 0; i < cells.length; i += 7) {
      rows.push([cells[i], cells[i + 1], cells[i + 2], cells[i + 3], cells[i + 4], cells[i + 5], cells[i + 6]])
    }
    return rows
  }

  isToday(d: number): boolean {
    const n = new Date()
    return this.year === n.getFullYear() && this.month === n.getMonth() + 1 && d === n.getDate()
  }

  /** 圆点颜色：体内无防护红 / 体外与体内有防护绿 / 其他（未设内射或非性生活）青；绿底上绿点转白保证可见 */
  dotColor(r: RecordItem, d: number): string {
    let c: string
    if (r.method !== 0 || r.internal === -1) {
      c = DOT_CYAN
    } else if (r.internal === 1 && !r.protectedAct) {
      c = DOT_RED
    } else {
      c = DOT_GREEN
    }
    if (c === DOT_GREEN && (this.selDate === this.dateStr(d) || this.isToday(d))) {
      c = '#FFFFFF'
    }
    return c
  }

  @Builder
  DayCell(d: number) {
    Column() {
      Text(`${d}`)
        .fontSize(15)
        .fontWeight(this.isToday(d) || this.selDate === this.dateStr(d) ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.isToday(d) || this.selDate === this.dateStr(d) ? '#FFFFFF' : Theme.text)

      // 记录圆点：7px；红=体内无防护 / 绿=体外或体内有防护 / 青=其他（绿底上绿点转白）
      if (this.recordsOf(this.dateStr(d)).length > 0) {
        Row({ space: 3 }) {
          ForEach(this.recordsOf(this.dateStr(d)).slice(0, 4),
            (r: RecordItem) => {
              Column()
                .width(7)
                .height(7)
                .borderRadius(3.5)
                .backgroundColor(this.dotColor(r, d))
            }, (r: RecordItem, i: number) => `${r.id}_${r.updated}-${i}`)
        }
        .height(9)
        .margin({ top: 3 })
      }
    }
    .layoutWeight(1)
    .height(this.cellH)
    .justifyContent(FlexAlign.Center)
    // 选中=深绿底白字（醒目），今日未选中=主色绿底白字
    .backgroundColor(this.selDate === this.dateStr(d) ? Theme.primaryDark :
      (this.isToday(d) ? Theme.primary : Color.Transparent))
    .borderRadius(10)
    .onClick(() => {
      this.selDate = this.dateStr(d)
    })
  }

  @Builder
  EmptyCell() {
    Column()
      .layoutWeight(1)
      .height(this.cellH)
  }

  build() {
    Column() {
      Text('日历')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.text)
        .width('100%')
        .padding({ left: 16, top: 12, bottom: 8 })

      // 月份切换
      Row() {
        Text('‹')
          .fontSize(22)
          .fontColor(Theme.primary)
          .padding({ left: 16, right: 12 })
          .onClick(() => {
            if (this.month === 1) { this.year--; this.month = 12 } else { this.month-- }
          })
        Blank()
        Text(`${this.year} 年 ${this.month} 月`)
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.text)
        Blank()
        Text('›')
          .fontSize(22)
          .fontColor(Theme.primary)
          .padding({ left: 12, right: 16 })
          .onClick(() => {
            if (this.month === 12) { this.year++; this.month = 1 } else { this.month++ }
          })
      }
      .width('100%')
      .height(36)

      // 星期头
      Row() {
        ForEach(WEEK_HEAD, (w: string) => {
          Text(w)
            .fontSize(13)
            .fontColor(Theme.textSub)
            .layoutWeight(1)
            .textAlign(TextAlign.Center)
        }, (w: string) => w)
      }
      .width('100%')
      .padding({ left: 8, right: 8, top: 6, bottom: 4 })

      // 日历网格（Row 布局，固定行高，不受 Grid 自适应影响）
      Column() {
        ForEach(this.calendarRows(), (row: number[], rowIdx: number) => {
          Row() {
            ForEach(row, (d: number, colIdx: number) => {
              if (d > 0) {
                this.DayCell(d)
              } else {
                this.EmptyCell()
              }
            }, (d: number, colIdx: number) => `${rowIdx}-${colIdx}`)
          }
          .width('100%')
        }, (row: number[], rowIdx: number) => `${this.year}-${this.month}-${rowIdx}-${this.recordsSig()}`)
      }
      .width('100%')
      .padding({ left: 8, right: 8 })

      // 选中日期的记录
      if (this.selDate !== '') {
        Text(`${this.selDate} 的记录`)
          .fontSize(13)
          .fontColor(Theme.textSub)
          .width('100%')
          .padding({ left: 16, top: 8, bottom: 4 })

        List({ space: 6 }) {
          ForEach(this.recordsOf(this.selDate), (r: RecordItem) => {
            ListItem() {
              Row() {
                // 方式标签（彩色胶囊）
                Text(r.methodLabel())
                  .fontSize(12)
                  .fontColor('#FFFFFF')
                  .backgroundColor(Theme.methodColor(r.method))
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                  .borderRadius(8)

                Blank()

                // 时长 + 星级
                Column() {
                  if (r.durationMin > 0) {
                    Text(`${r.durationMin} 分钟`)
                      .fontSize(11)
                      .fontColor(Theme.textSub)
                  }
                  if (r.rating > 0) {
                    Text('★'.repeat(r.rating))
                      .fontSize(11)
                      .fontColor(Theme.primary)
                  }
                }
                .alignItems(HorizontalAlign.End)

                Text(r.time)
                  .fontSize(12)
                  .fontColor(Theme.textSub)
                  .margin({ left: 8 })
              }
              .width('100%')
              .padding({ left: 10, right: 10, top: 8, bottom: 8 })
              .borderRadius(12)
              .backgroundColor(Theme.card)
              .shadow(Theme.softShadow)
              .onClick(() => {
                this.onEdit(r)
              })
            }
          }, (r: RecordItem) => `${r.id}_${r.updated}`)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 12, right: 12, bottom: this.bottomPadding + 4 })
        .scrollBar(BarState.Off)
      } else {
        Column() {
          Text('点击日期查看当日记录')
            .fontSize(12)
            .fontColor(Theme.textSub)
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
  }
}
