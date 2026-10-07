import { RecordItem } from '../model/RecordTypes'
import { Theme } from '../theme/Theme'

@Component
export struct HomePage {
  @Prop records: RecordItem[] = []
  onAdd: () => void = () => {}
  onEdit: (r: RecordItem) => void = (_r: RecordItem) => {}

  @Builder
  RecordCard(r: RecordItem) {
    Column() {
      Row() {
        Text(r.methodLabel())
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(Theme.methodColor(r.method))
        Blank()
        Text(`${r.date} ${r.time}`)
          .fontSize(12)
          .fontColor(Theme.textSub)
      }
      .width('100%')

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
    .padding(12)
    .borderRadius(12)
    .backgroundColor(Theme.card)
    .onClick(() => {
      this.onEdit(r)
    })
  }

  build() {
    Column() {
      Text('私迹')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.text)
        .width('100%')
        .textAlign(TextAlign.Start)
        .padding({ left: 16, top: 12, bottom: 8 })

      if (this.records.length === 0) {
        Column() {
          Text('🌿')
            .fontSize(40)
          Text('还没有记录')
            .fontSize(15)
            .fontColor(Theme.textSub)
            .margin({ top: 8 })
          Text('点击下方 + 开始第一条记录')
            .fontSize(12)
            .fontColor(Theme.textSub)
            .margin({ top: 4 })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      } else {
        List({ space: 8 }) {
          ForEach(this.records, (r: RecordItem) => {
            ListItem() {
              this.RecordCard(r)
            }
          }, (r: RecordItem) => `${r.id}`)
        }
        .layoutWeight(1)
        .width('100%')
        .padding({ left: 12, right: 12, bottom: 8 })
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
      }
    }
    .width('100%')
    .height('100%')
  }
}
