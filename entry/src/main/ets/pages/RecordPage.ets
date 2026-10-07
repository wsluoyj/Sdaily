import { RecordItem, Partner } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { Theme, METHOD_NAMES } from '../theme/Theme'
import { promptAction } from '@kit.ArkUI'

@Component
export struct RecordPage {
  editing: RecordItem | null = null
  onClose: () => void = () => {}
  onSaved: () => void = () => {}

  @State method: number = 0
  @State toys: boolean = false
  @State durationText: string = ''
  @State rating: number = 0
  @State partners: Partner[] = []
  @State partnerId: number = -1
  @State location: string = ''
  @State internal: boolean = false
  @State protectedAct: boolean = false
  @State note: string = ''
  @State recordId: number = -1

  aboutToAppear(): void {
    Db.listPartners(true).then((list: Partner[]) => {
      this.partners = list
    })
    const e = this.editing
    if (e !== null) {
      this.recordId = e.id
      this.method = e.method
      this.toys = e.toys
      this.durationText = e.durationMin > 0 ? `${e.durationMin}` : ''
      this.rating = e.rating
      this.partnerId = e.partnerId
      this.location = e.location
      this.internal = e.internal === 1
      this.protectedAct = e.protectedAct
      this.note = e.note
    }
  }

  async save(): Promise<void> {
    const e = this.editing
    const now = Db.now()
    const r: RecordItem = new RecordItem()
    if (e !== null) {
      r.id = e.id
      r.date = e.date
      r.time = e.time
      r.created = e.created
    } else {
      const d = new Date()
      const p = (n: number): string => n < 10 ? '0' + n : '' + n
      r.date = `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`
      r.time = `${p(d.getHours())}:${p(d.getMinutes())}`
      r.created = now
    }
    r.updated = now
    r.method = this.method
    r.toys = this.method === 1 && this.toys
    r.durationMin = this.durationText === '' ? -1 : (parseInt(this.durationText) || -1)
    r.rating = this.rating
    r.partnerId = this.partnerId
    let pname = ''
    for (const p of this.partners) {
      if (p.id === this.partnerId) {
        pname = p.archived ? `${p.name}（已归档）` : p.name
      }
    }
    r.partnerName = pname
    r.location = this.location.trim()
    r.internal = this.method === 0 ? (this.internal ? 1 : 0) : -1
    r.protectedAct = this.protectedAct
    r.note = this.note.trim()

    if (e !== null) {
      await Db.updateRecord(r)
    } else {
      await Db.addRecord(r)
    }
    promptAction.showToast({ message: '已保存' })
    this.onSaved()
  }

  confirmDelete(): void {
    promptAction.showDialog({
      title: '删除这条记录？',
      message: '删除后不可恢复',
      buttons: [
        { text: '取消', color: Theme.textSub },
        { text: '删除', color: Theme.danger }
      ]
    }).then((result) => {
      if (result.index === 1) {
        Db.deleteRecord(this.recordId).then(() => {
          promptAction.showToast({ message: '已删除' })
          this.onSaved()
        })
      }
    })
  }

  @Builder
  SectionTitle(t: string) {
    Text(t)
      .fontSize(13)
      .fontColor(Theme.textSub)
      .width('100%')
      .margin({ top: 14, bottom: 6 })
  }

  @Builder
  Card() {
    Column() {
      // 标题
      Row() {
        Text(this.editing !== null ? '编辑记录' : '新建记录')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        Blank()
        Text('✕')
          .fontSize(16)
          .fontColor(Theme.textSub)
          .padding(6)
          .onClick(() => {
            this.onClose()
          })
      }
      .width('100%')

      this.SectionTitle('方式')
      Row({ space: 8 }) {
        ForEach(METHOD_NAMES, (name: string, idx: number) => {
          Text(name)
            .fontSize(14)
            .fontColor(this.method === idx ? '#FFFFFF' : Theme.text)
            .backgroundColor(this.method === idx ? Theme.methodColor(idx) : Theme.input)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(18)
            .onClick(() => {
              this.method = idx
            })
        }, (name: string) => name)
      }
      .width('100%')

      if (this.method === 1) {
        Row() {
          Text('使用器具')
            .fontSize(14)
            .fontColor(Theme.text)
          Blank()
          Toggle({ type: ToggleType.Switch, isOn: this.toys })
            .selectedColor(Theme.primary)
            .onChange((on: boolean) => {
              this.toys = on
            })
        }
        .width('100%')
        .margin({ top: 10 })
      }

      this.SectionTitle('时长（分钟，选填）')
      TextInput({ text: this.durationText, placeholder: '未填' })
        .type(InputType.Number)
        .width('100%')
        .height(40)
        .backgroundColor(Theme.input)
        .borderRadius(8)
        .onChange((v: string) => {
          this.durationText = v
        })

      this.SectionTitle('满意度')
      Row({ space: 6 }) {
        ForEach([1, 2, 3, 4, 5], (n: number) => {
          Text(n <= this.rating ? '★' : '☆')
            .fontSize(28)
            .fontColor(n <= this.rating ? Theme.star : Theme.line)
            .onClick(() => {
              this.rating = n
            })
        }, (n: number) => `${n}`)
      }
      .width('100%')

      this.SectionTitle('伴侣')
      if (this.partners.length === 0) {
        Text('暂无伴侣档案，可在「我的 → 伴侣档案」中添加')
          .fontSize(12)
          .fontColor(Theme.textSub)
      } else {
        Flex({ wrap: FlexWrap.Wrap }) {
          Text('无')
            .fontSize(13)
            .fontColor(this.partnerId === -1 ? '#FFFFFF' : Theme.text)
            .backgroundColor(this.partnerId === -1 ? Theme.primary : Theme.input)
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .borderRadius(14)
            .margin({ right: 8, bottom: 8 })
            .onClick(() => {
              this.partnerId = -1
            })
          ForEach(this.partners, (p: Partner) => {
            Text(p.archived ? `${p.name}（已归档）` : p.name)
              .fontSize(13)
              .fontColor(this.partnerId === p.id ? '#FFFFFF' : Theme.text)
              .backgroundColor(this.partnerId === p.id ? Theme.primary : Theme.input)
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .borderRadius(14)
              .margin({ right: 8, bottom: 8 })
              .onClick(() => {
                this.partnerId = p.id
              })
          }, (p: Partner) => `${p.id}`)
        }
        .width('100%')
      }

      this.SectionTitle('地点')
      TextInput({ text: this.location, placeholder: '选填' })
        .width('100%')
        .height(40)
        .backgroundColor(Theme.input)
        .borderRadius(8)
        .onChange((v: string) => {
          this.location = v
        })

      if (this.method === 0) {
        Row() {
          Text('内射')
            .fontSize(14)
            .fontColor(Theme.text)
          Blank()
          Toggle({ type: ToggleType.Switch, isOn: this.internal })
            .selectedColor(Theme.primary)
            .onChange((on: boolean) => {
              this.internal = on
            })
        }
        .width('100%')
        .margin({ top: 10 })
      }

      Row() {
        Text('防护')
          .fontSize(14)
          .fontColor(Theme.text)
        Blank()
        Toggle({ type: ToggleType.Switch, isOn: this.protectedAct })
          .selectedColor(Theme.primary)
          .onChange((on: boolean) => {
            this.protectedAct = on
          })
      }
      .width('100%')
      .margin({ top: 10 })

      this.SectionTitle('备注')
      TextArea({ text: this.note, placeholder: '选填' })
        .width('100%')
        .height(72)
        .backgroundColor(Theme.input)
        .borderRadius(8)
        .onChange((v: string) => {
          this.note = v
        })

      Row({ space: 10 }) {
        if (this.editing !== null) {
          Text('删除')
            .fontSize(14)
            .fontColor(Theme.danger)
            .padding({ left: 16, right: 16, top: 10, bottom: 10 })
            .borderRadius(10)
            .backgroundColor(Theme.input)
            .onClick(() => {
              this.confirmDelete()
            })
        }
        Blank()
        Text('取消')
          .fontSize(14)
          .fontColor(Theme.textSub)
          .padding({ left: 16, right: 16, top: 10, bottom: 10 })
          .borderRadius(10)
          .backgroundColor(Theme.input)
          .onClick(() => {
            this.onClose()
          })
        Text('保存')
          .fontSize(14)
          .fontColor('#FFFFFF')
          .padding({ left: 24, right: 24, top: 10, bottom: 10 })
          .borderRadius(10)
          .backgroundColor(Theme.primary)
          .onClick(() => {
            this.save()
          })
      }
      .width('100%')
      .margin({ top: 18, bottom: 8 })
    }
    .padding(16)
    .borderRadius(16)
    .backgroundColor(Theme.card)
  }

  build() {
    Column() {
      // 遮罩
      Column()
        .layoutWeight(1)
        .width('100%')
        .backgroundColor('rgba(0,0,0,0.25)')
        .onClick(() => {
          this.onClose()
        })
      this.Card()
    }
    .width('100%')
    .height('100%')
    .backgroundColor('rgba(0,0,0,0.25)')
    .justifyContent(FlexAlign.End)
  }
}
