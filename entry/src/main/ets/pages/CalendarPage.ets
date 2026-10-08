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

  recordsOf(date: string): RecordItem[] {
    return this.records.filter((r: RecordItem) => r.date === date)
  }

  dateStr(d: number): string {
    const mm = this.month < 10 ? '0' + this.month : '' + this.month
    const dd = d < 10 ? '0' + d : '' + d
    return `${this.year}-${mm}-${dd}`
  }

  leadDays(): number[] {
    const first = new Date(this.year, this.month - 1, 1)
    const lead = (first.getDay() + 6) % 7
    const arr: number[] = []
    for (let i = 0; i < lead; i++) {
      arr.push(i)
    }
    return arr
  }

  monthDays(): number[] {
    const days = new Date(this.year, this.month, 0).getDate()
    const arr: number[] = []
    for (let i = 1; i <= days; i++) {
      arr.push(i)
    }
    return arr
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
        .fontWeight(this.isToday(d) || this.selDate === this.dateStr(d) ? FontWeight.Medium : FontWeight.Normal)
        .fontColor(this.isToday(d) ? '#FFFFFF' : Theme.text)
      Row({ space: 3 }) {
        ForEach(this.recordsOf(this.dateStr(d)),
          (r: RecordItem) => {
            Circle()
              .width(5)
              .height(5)
              .fill(Theme.methodColor(r.method))
          }, (r: RecordItem, i: number) => `${r.id}-${i}`)
      }
      .height(7)
    }
    .width('100%')
    .height('100%')
    .margin(2)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.selDate === this.dateStr(d) ? Theme.cardAlt :
      (this.isToday(d) ? Theme.primary : Color.Transparent))
    .borderRadius(10)
    .onClick(() => {
      this.selDate = this.dateStr(d)
    })
  }

  build() {
    Column() {
      Text('日历')
        .fontSize(22)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.text)
        .width('100%')
        .padding({ left: 16, top: 12, bottom: 10 })

      // 月份切换
      Row() {
        Text('‹')
          .fontSize(22)
          .fontColor(Theme.primary)
          .padding({ left: 16, right: 12 })
          .onClick(() => {
            if (this.month === 1) {
              this.year--
              this.month = 12
            } else {
              this.month--
            }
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
            if (this.month === 12) {
              this.year++
              this.month = 1
            } else {
              this.month++
            }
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
      .padding({ left: 12, right: 12, top: 6, bottom: 2 })

      // 网格（6 行自适应高度，确保日期格足够大）
      Grid() {
        ForEach(this.leadDays(), (i: number) => {
          GridItem() {
            Column()
          }
        }, (i: number) => `lead-${i}`)
        ForEach(this.monthDays(), (d: number) => {
          GridItem() {
            this.DayCell(d)
          }
        }, (d: number) => `day-${d}`)
      }
      .columnsTemplate('1fr 1fr 1fr 1fr 1fr 1fr 1fr')
      .rowsTemplate('1fr 1fr 1fr 1fr 1fr 1fr')
      .width('100%')
      .aspectRatio(0.86)
      .padding({ left: 10, right: 10 })
      .enableScrollInteraction(false)
      .scrollBar(BarState.Off)

      // 选中日期的记录
      if (this.selDate !== '') {
        Text(`${this.selDate} 的记录`)
          .fontSize(13)
          .fontColor(Theme.textSub)
          .width('100%')
          .padding({ left: 16, top: 10, bottom: 4 })

        List({ space: 8 }) {
          ForEach(this.recordsOf(this.selDate), (r: RecordItem) => {
            ListItem() {
              Column() {
                Row() {
                  Text(r.methodLabel())
                    .fontSize(14)
                    .fontColor(Theme.methodColor(r.method))
                  Blank()
                  Text(r.time)
                    .fontSize(12)
                    .fontColor(Theme.textSub)
                }
                .width('100%')
                if (r.note !== '') {
                  Text(r.note)
                    .fontSize(12)
                    .fontColor(Theme.textSub)
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%')
                    .margin({ top: 4 })
                }
              }
              .padding(10)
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
        .padding({ left: 12, right: 12, bottom: this.bottomPadding + 8 })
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
