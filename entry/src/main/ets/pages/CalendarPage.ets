import { RecordItem } from '../model/RecordTypes'
import { Theme } from '../theme/Theme'

const WEEK_HEAD: string[] = ['一', '二', '三', '四', '五', '六', '日']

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

  @Builder
  DayCell(d: number) {
    Column() {
      Text(`${d}`)
        .fontSize(15)
        .fontWeight(this.isToday(d) || this.selDate === this.dateStr(d) ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(this.isToday(d) ? '#FFFFFF' : Theme.text)

      // 记录圆点：7px；今日用白色（绿底可见），其他用方式色
      if (this.recordsOf(this.dateStr(d)).length > 0) {
        Row({ space: 3 }) {
          ForEach(this.recordsOf(this.dateStr(d)).slice(0, 4),
            (r: RecordItem) => {
              Column()
                .width(7)
                .height(7)
                .borderRadius(3.5)
                .backgroundColor(this.isToday(d) && this.selDate !== this.dateStr(d) ? '#FFFFFF' : Theme.methodColor(r.method))
            }, (r: RecordItem, i: number) => `${r.id}-${i}`)
        }
        .height(9)
        .margin({ top: 3 })
      }
    }
    .layoutWeight(1)
    .height(this.cellH)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.selDate === this.dateStr(d) ? Theme.cardAlt :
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
        }, (row: number[], rowIdx: number) => `row-${rowIdx}`)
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
          }, (r: RecordItem) => `${r.id}`)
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
