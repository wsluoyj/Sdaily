import { RecordItem } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { HomePage } from './HomePage'
import { StatsPage } from './StatsPage'
import { CalendarPage } from './CalendarPage'
import { MinePage } from './MinePage'
import { RecordPage } from './RecordPage'

const TAB_NAMES: string[] = ['首页', '统计', '日历', '我的']

@Entry
@Component
struct Index {
  @State curTab: number = 0
  @State records: RecordItem[] = []
  @State showEditor: boolean = false
  @State editing: RecordItem | null = null

  aboutToAppear(): void {
    this.reload()
  }

  reload(): void {
    Db.listRecords().then((list: RecordItem[]) => {
      this.records = list
    })
  }

  @Builder
  TabItem(index: number, label: string, icon: ResourceStr) {
    Column() {
      Text(icon)
        .fontSize(22)
        .fontColor(this.curTab === index ? '#6FA287' : '#A9B5AB')
      Text(label)
        .fontSize(11)
        .margin({ top: 1 })
        .fontColor(this.curTab === index ? '#6FA287' : '#A9B5AB')
    }
    .layoutWeight(1)
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      this.curTab = index
    })
  }

  @Builder
  BottomBar() {
    Row() {
      this.TabItem(0, '首页', '⌂')
      this.TabItem(1, '统计', '◷')
      // 中央 + 按钮：完全嵌入底栏内、垂直居中
      Column() {
        Text('+')
          .fontSize(26)
          .fontColor('#FFFFFF')
          .width(46)
          .height(46)
          .borderRadius(23)
          .backgroundColor('#6FA287')
          .textAlign(TextAlign.Center)
      }
      .layoutWeight(1)
      .height('100%')
      .justifyContent(FlexAlign.Center)
      .onClick(() => {
        this.editing = null
        this.showEditor = true
      })
      this.TabItem(2, '日历', '▦')
      this.TabItem(3, '我的', '☰')
    }
    .width('100%')
    .height(56)
    .backgroundColor('#F7FAF2')
    .border({ width: { top: 0.5 }, color: '#D8E2D0' })
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        Column() {
          if (this.curTab === 0) {
            HomePage({
              records: this.records,
              onAdd: () => {
                this.editing = null
                this.showEditor = true
              },
              onEdit: (r: RecordItem) => {
                this.editing = r
                this.showEditor = true
              }
            })
          } else if (this.curTab === 1) {
            StatsPage({ records: this.records })
          } else if (this.curTab === 2) {
            CalendarPage({
              records: this.records,
              onEdit: (r: RecordItem) => {
                this.editing = r
                this.showEditor = true
              }
            })
          } else {
            MinePage()
          }
        }
        .width('100%')
        .layoutWeight(1)

        this.BottomBar()
      }
      .width('100%')
      .height('100%')
      .backgroundColor('#EEF3E8')

      if (this.showEditor) {
        RecordPage({
          editing: this.editing,
          onClose: () => {
            this.showEditor = false
          },
          onSaved: () => {
            this.showEditor = false
            this.reload()
          }
        })
      }
    }
    .width('100%')
    .height('100%')
  }
}
