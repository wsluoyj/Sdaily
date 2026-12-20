import { RecordItem, Partner, PrefKeys, ACT_KEYS, ACT_NAMES, actOtherText, hasOtherAct } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { LocationHelper } from '../model/LocationHelper'
import { Theme, METHOD_NAMES } from '../theme/Theme'
import { promptAction } from '@kit.ArkUI'
import { common } from '@kit.AbilityKit'

/** 上次新建记录时的表单快照（时间、行为、时长、备注不预填） */
interface LastForm {
  method: number
  toys: boolean
  rating: number
  partnerId: number
  location: string
  extraOut: boolean
  intraIn: boolean
  protectedAct: boolean
}

@Component
export struct RecordPage {
  editing: RecordItem | null = null
  onClose: () => void = () => {}
  onSaved: () => void = () => {}

  @State method: number = 0
  @State toys: boolean = false
  @State acts: string = ''
  @State actOther: string = ''
  @State actOtherFocus: boolean = false
  @State locating: boolean = false
  @State durationText: string = ''
  @State rating: number = 0
  @State partners: Partner[] = []
  @State partnerId: number = -1
  @State location: string = ''
  @State extraOut: boolean = false  // 体外
  @State intraIn: boolean = false   // 体内
  @State protectedAct: boolean = false
  @State note: string = ''
  @State recordId: number = -1
  @State sheetUp: boolean = false
  @State dateText: string = ''   // yyyy-MM-dd
  @State timeText: string = ''   // HH:mm

  private readonly ratings: number[] = [1, 2, 3, 4, 5]

  aboutToAppear(): void {
    Db.listPartners(true).then((list: Partner[]) => {
      this.partners = list
    })
    const e = this.editing
    if (e !== null) {
      this.recordId = e.id
      this.method = e.method
      this.toys = e.toys
      this.acts = e.acts
      this.actOther = actOtherText(e.acts)
      this.durationText = e.durationMin > 0 ? `${e.durationMin}` : ''
      this.rating = e.rating
      this.partnerId = e.partnerId
      this.location = e.location
      this.extraOut = e.internal === 0
      this.intraIn = e.internal === 1
      this.protectedAct = e.protectedAct
      this.note = e.note
      this.dateText = e.date
      this.timeText = e.time
    } else {
      const d = new Date()
      const p = (n: number): string => n < 10 ? '0' + n : '' + n
      this.dateText = `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`
      this.timeText = `${p(d.getHours())}:${p(d.getMinutes())}`
      // 性生活默认体内，且默认已防护（首次使用的兜底值）
      this.intraIn = true
      this.protectedAct = true
      // 后续新建沿用上次选择的方式 / 器具 / 满意度 / 伴侣 / 地点 / 防护等
      // 行为（acts）与「其他」自定义内容不预填，每次新建都从空开始
      Db.getPref(PrefKeys.lastForm, '').then((s: string) => {
        if (this.destroyed || this.editing !== null || s === '') {
          return
        }
        try {
          const f = JSON.parse(s) as LastForm
          this.method = f.method
          this.toys = f.toys
          this.rating = f.rating
          this.partnerId = f.partnerId
          this.location = f.location
          this.extraOut = f.extraOut
          this.intraIn = f.intraIn
          this.protectedAct = f.protectedAct
        } catch (e) {
          // 旧版本或损坏的偏好数据：保持首次默认值
        }
      })
    }
    setTimeout(() => {
      animateTo({ duration: 280, curve: Curve.EaseOut }, () => {
        this.sheetUp = true
      })
    }, 16)
  }

  private destroyed: boolean = false

  aboutToDisappear(): void {
    this.destroyed = true
  }

  close(): void {
    animateTo({ duration: 200, curve: Curve.EaseIn }, () => {
      this.sheetUp = false
    })
    setTimeout(() => {
      if (!this.destroyed) {
        this.onClose()
      }
    }, 180)
  }

  /** 弹日期选择器（默认当前记录日期） */
  pickDate(): void {
    const parts = this.dateText.split('-')
    const sel = new Date(parseInt(parts[0], 10), parseInt(parts[1], 10) - 1, parseInt(parts[2], 10))
    DatePickerDialog.show({
      start: new Date(2000, 0, 1),
      end: new Date(2100, 11, 31),
      selected: sel,
      onAccept: (v: DatePickerResult) => {
        const p = (n: number): string => n < 10 ? '0' + n : '' + n
        const m = (v.month ?? 0) + 1
        this.dateText = `${v.year}-${p(m)}-${p(v.day ?? 1)}`
      }
    })
  }

  /** 弹时间选择器（默认当前记录时间） */
  pickTime(): void {
    const dp = this.dateText.split('-')
    const tp = this.timeText.split(':')
    const sel = new Date(parseInt(dp[0], 10), parseInt(dp[1], 10) - 1, parseInt(dp[2], 10),
      parseInt(tp[0], 10), parseInt(tp[1], 10))
    TimePickerDialog.show({
      selected: sel,
      useMilitaryTime: true,
      onAccept: (v: TimePickerResult) => {
        const p = (n: number): string => n < 10 ? '0' + n : '' + n
        this.timeText = `${p(v.hour)}:${p(v.minute)}`
      }
    })
  }

  private hasAct(idx: number): boolean {
    const key = ACT_KEYS[idx]
    if (key === 'other') {
      return hasOtherAct(this.acts)
    }
    return this.acts !== '' && this.acts.split(',').indexOf(key) >= 0
  }

  private toggleAct(idx: number): void {
    const key = ACT_KEYS[idx]
    const arr: string[] = this.acts === '' ? [] : this.acts.split(',')
    if (key === 'other') {
      if (hasOtherAct(this.acts)) {
        const keep: string[] = []
        for (const k of arr) {
          if (k !== 'other' && !k.startsWith('other:')) {
            keep.push(k)
          }
        }
        this.acts = keep.join(',')
        this.actOtherFocus = false
      } else {
        arr.push('other')
        this.acts = arr.join(',')
      }
      return
    }
    const i = arr.indexOf(key)
    if (i >= 0) {
      arr.splice(i, 1)
    } else {
      arr.push(key)
    }
    this.acts = arr.join(',')
  }

  /** 保存前把「其他」项合并为 other:自定义文本 */
  private buildActs(): string {
    if (!hasOtherAct(this.acts)) {
      return this.acts
    }
    const out: string[] = []
    for (const k of this.acts.split(',')) {
      if (k === '' || k === 'other' || k.startsWith('other:')) {
        continue
      }
      out.push(k)
    }
    // 逗号、顿号、斜杠是 acts / Excel 的字段分隔符，自定义内容中的这些字符替换为空格，避免往返被拆分
    const t = this.actOther.trim().replace(/[,，、\/]/g, ' ')
    out.push(t === '' ? 'other' : `other:${t}`)
    return out.join(',')
  }

  /** 读取当前位置并填入地点（地图服务不可用时填入经纬度） */
  async fillLocation(): Promise<void> {
    if (this.locating) {
      return
    }
    this.locating = true
    try {
      const ctx = getContext(this) as common.UIAbilityContext
      const place = await LocationHelper.currentPlace(ctx)
      if (!this.destroyed) {
        this.location = place
      }
    } catch (e) {
      if (!this.destroyed) {
        promptAction.showToast({ message: '定位失败，请检查系统定位开关与权限是否开启' })
      }
    }
    if (!this.destroyed) {
      this.locating = false
    }
  }

  async save(): Promise<void> {
    const e = this.editing
    const now = Db.now()
    const r: RecordItem = new RecordItem()
    if (e !== null) {
      r.id = e.id
      r.created = e.created
    } else {
      r.created = now
    }
    r.date = this.dateText
    r.time = this.timeText
    r.updated = now
    r.method = this.method
    r.toys = this.method === 1 && this.toys
    r.acts = this.method === 0 ? this.buildActs() : ''
    r.durationMin = this.durationText === '' ? -1 : (parseInt(this.durationText) || -1)
    r.rating = this.rating
    r.partnerId = this.partnerId
    let pname = ''
    for ( const p of this.partners) {
      if (p.id === this.partnerId) {
        pname = p.archived ? `${p.name}（已归档）` : p.name
      }
    }
    r.partnerName = pname
    r.location = this.location.trim()
    r.internal = this.method === 0 ? (this.intraIn ? 1 : (this.extraOut ? 0 : -1)) : -1
    r.protectedAct = ((this.method === 0 && this.intraIn) || (this.method === 1 && this.toys) || this.method === 3) && this.protectedAct
    r.note = this.note.trim()

    if (e !== null) {
      await Db.updateRecord(r)
    } else {
      await Db.addRecord(r)
    }
    // 记住本次选择，供下次新建时预填（行为不记住）
    const last: LastForm = {
      method: this.method,
      toys: this.toys,
      rating: this.rating,
      partnerId: this.partnerId,
      location: r.location,
      extraOut: this.extraOut,
      intraIn: this.intraIn,
      protectedAct: r.protectedAct
    }
    await Db.setPref(PrefKeys.lastForm, JSON.stringify(last))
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
      .margin({ top: 16, bottom: 8 })
  }

  @Builder
  SwitchRow(label: string, isOn: boolean, onChange: (v: boolean) => void, enabled: boolean = true) {
    Row() {
      Text(label)
        .fontSize(15)
        .fontColor(enabled ? Theme.text : Theme.textSub)
      Blank()
      Toggle({ type: ToggleType.Switch, isOn: isOn })
        .selectedColor(Theme.primary)
        .scale({ x: 0.92, y: 0.92 })
        .enabled(enabled)
        .onChange((on: boolean) => {
          onChange(on)
        })
    }
    .width('100%')
    .padding({ left: 14, right: 8, top: 4, bottom: 4 })
    .height(48)
    .borderRadius(14)
    .backgroundColor(Theme.input)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // 遮罩
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor(this.sheetUp ? '#66000000' : '#00000000')
        .onClick(() => {
          this.close()
        })

      // 底部卡片
      Column() {
        // 抓手 + 标题
        Column()
          .width(40)
          .height(4)
          .borderRadius(2)
          .backgroundColor(Theme.lineSoft)
          .margin({ top: 10, bottom: 8 })

        Row() {
          Text(this.editing !== null ? '编辑记录' : '新建记录')
            .fontSize(19)
            .fontWeight(FontWeight.Bold)
            .fontColor(Theme.text)
          Blank()
          Text('✕')
            .fontSize(15)
            .fontColor(Theme.textSub)
            .textAlign(TextAlign.Center)
            .width(34)
            .height(34)
            .borderRadius(17)
            .backgroundColor(Theme.input)
            .onClick(() => {
              this.close()
            })
        }
        .width('100%')
        .padding({ left: 4, right: 4, bottom: 4 })

        Scroll() {
          Column() {
            // 时间（默认当前时间，可修改）
            this.SectionTitle('时间')
            Row({ space: 10 }) {
              Text(this.dateText)
                .fontSize(15)
                .fontColor(Theme.text)
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
                .height(46)
                .borderRadius(12)
                .backgroundColor(Theme.input)
                .onClick(() => {
                  this.pickDate()
                })
              Text(this.timeText)
                .fontSize(15)
                .fontColor(Theme.text)
                .textAlign(TextAlign.Center)
                .layoutWeight(1)
                .height(46)
                .borderRadius(12)
                .backgroundColor(Theme.input)
                .onClick(() => {
                  this.pickTime()
                })
            }
            .width('100%')

            // 方式
            this.SectionTitle('方式')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(METHOD_NAMES, (name: string, idx: number) => {
                Text(name)
                  .fontSize(14)
                  .fontWeight(this.method === idx ? FontWeight.Medium : FontWeight.Regular)
                  .fontColor(this.method === idx ? Theme.white : Theme.text)
                  .backgroundColor(this.method === idx ? Theme.methodColor(idx) : Theme.input)
                  .padding({ left: 18, right: 18, top: 9, bottom: 9 })
                  .borderRadius(20)
                  .margin({ right: 10, bottom: 4 })
                  .scale({ x: this.method === idx ? 1.04 : 1, y: this.method === idx ? 1.04 : 1 })
                  .animation({ duration: 160, curve: Curve.EaseOut })
                  .onClick(() => {
                    animateTo({ duration: 160, curve: Curve.EaseOut }, () => {
                      this.method = idx
                    })
                  })
              }, (name: string) => name)
            }
            .width('100%')

            // 性生活行为（可多选）
            if (this.method === 0) {
              this.SectionTitle('行为（可多选）')
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(ACT_NAMES, (name: string, idx: number) => {
                  Text(name)
                    .fontSize(13)
                    .fontWeight(this.hasAct(idx) ? FontWeight.Medium : FontWeight.Regular)
                    .fontColor(this.hasAct(idx) ? Theme.white : Theme.text)
                    .backgroundColor(this.hasAct(idx) ? Theme.methodColor(0) : Theme.input)
                    .padding({ left: 16, right: 16, top: 7, bottom: 7 })
                    .borderRadius(16)
                    .margin({ right: 8, bottom: 8 })
                    .scale({ x: this.hasAct(idx) ? 1.04 : 1, y: this.hasAct(idx) ? 1.04 : 1 })
                    .animation({ duration: 150, curve: Curve.EaseOut })
                    .onClick(() => {
                      this.toggleAct(idx)
                    })
                }, (name: string) => name)
              }
              .width('100%')
              if (hasOtherAct(this.acts)) {
                // 未聚焦时显示灰字提示「请填写」，点击输入框（聚焦）即消失
                TextInput({ text: this.actOther, placeholder: this.actOtherFocus ? '' : '请填写' })
                  .width('100%')
                  .height(46)
                  .borderRadius(12)
                  .backgroundColor(Theme.input)
                  .placeholderColor(Theme.line)
                  .margin({ top: 2 })
                  .onFocus(() => {
                    this.actOtherFocus = true
                  })
                  .onBlur(() => {
                    this.actOtherFocus = false
                  })
                  .onChange((v: string) => {
                    this.actOther = v
                  })
              }
            }

            // 开关组
            Column({ space: 8 }) {
              if (this.method === 1) {
                this.SwitchRow('使用器具', this.toys, (on: boolean) => {
                  this.toys = on
                  if (!on) this.protectedAct = false
                })
              }
              if (this.method === 0) {
                Row() {
                  Text('体外')
                    .fontSize(15)
                    .fontColor(Theme.text)
                  Blank()
                  Toggle({ type: ToggleType.Switch, isOn: this.extraOut })
                    .selectedColor(Theme.primary)
                    .scale({ x: 0.92, y: 0.92 })
                    .onChange((on: boolean) => {
                      this.extraOut = on
                      if (on) {
                        this.intraIn = false
                        this.protectedAct = false
                      }
                    })
                }
                .width('100%')
                .padding({ left: 14, right: 8, top: 4, bottom: 4 })
                .height(48)
                .borderRadius(14)
                .backgroundColor(Theme.input)

                Row() {
                  Text('体内')
                    .fontSize(15)
                    .fontColor(Theme.text)
                  Blank()
                  Toggle({ type: ToggleType.Switch, isOn: this.intraIn })
                    .selectedColor(Theme.primary)
                    .scale({ x: 0.92, y: 0.92 })
                    .onChange((on: boolean) => {
                      this.intraIn = on
                      if (on) {
                        this.extraOut = false
                      }
                      if (!on) {
                        this.protectedAct = false
                      }
                    })
                }
                .width('100%')
                .padding({ left: 14, right: 8, top: 4, bottom: 4 })
                .height(48)
                .borderRadius(14)
                .backgroundColor(Theme.input)
              }
              // 防护：性生活+体内 / 自慰+器具 / 其他
              if ((this.method === 0 && this.intraIn) || (this.method === 1 && this.toys) || this.method === 3) {
                this.SwitchRow('防护', this.protectedAct, (on: boolean) => {
                  this.protectedAct = on
                })
              }
            }
            .width('100%')
            .margin({ top: 12 })

            // 时长
            this.SectionTitle('时长（分钟，选填）')
            TextInput({ text: this.durationText, placeholder: '未填' })
              .type(InputType.Number)
              .width('100%')
              .height(46)
              .borderRadius(12)
              .backgroundColor(Theme.input)
              .placeholderColor(Theme.line)
              .onChange((v: string) => {
                this.durationText = v
              })

            // 满意度
            this.SectionTitle('满意度')
            Row({ space: 10 }) {
              ForEach(this.ratings, (n: number) => {
                Text(n <= this.rating ? '★' : '☆')
                  .fontSize(30)
                  .fontColor(n <= this.rating ? Theme.star : Theme.line)
                  .scale({ x: n === this.rating && this.rating > 0 ? 1.18 : 1,
                    y: n === this.rating && this.rating > 0 ? 1.18 : 1 })
                  .animation({ duration: 150, curve: Curve.EaseOut })
                  .onClick(() => {
                    animateTo({ duration: 150, curve: Curve.EaseOut }, () => {
                      this.rating = this.rating === n ? 0 : n
                    })
                  })
              }, (n: number) => `${n}`)
            }
            .width('100%')
            .height(48)

            // 伴侣
            this.SectionTitle('伴侣')
            if (this.partners.length === 0) {
              Text('暂无伴侣档案，可在「我的 → 伴侣档案」中添加')
                .fontSize(12)
                .fontColor(Theme.textSub)
                .width('100%')
            } else {
              Flex({ wrap: FlexWrap.Wrap }) {
                Text('无')
                  .fontSize(13)
                  .fontColor(this.partnerId === -1 ? Theme.white : Theme.text)
                  .backgroundColor(this.partnerId === -1 ? Theme.primary : Theme.input)
                  .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                  .borderRadius(16)
                  .margin({ right: 8, bottom: 8 })
                  .onClick(() => {
                    this.partnerId = -1
                  })
                ForEach(this.partners, (p: Partner) => {
                  Text(p.archived ? `${p.name}（已归档）` : p.name)
                    .fontSize(13)
                    .fontColor(this.partnerId === p.id ? Theme.white : Theme.text)
                    .backgroundColor(this.partnerId === p.id ? Theme.primary : Theme.input)
                    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                    .borderRadius(16)
                    .margin({ right: 8, bottom: 8 })
                    .onClick(() => {
                      this.partnerId = p.id
                    })
                }, (p: Partner) => `${p.id}`)
              }
              .width('100%')
            }

            // 地点
            this.SectionTitle('地点')
            Row({ space: 8 }) {
              TextInput({ text: this.location, placeholder: '选填，可点击右侧「定位」' })
                .layoutWeight(1)
                .height(46)
                .borderRadius(12)
                .backgroundColor(Theme.input)
                .placeholderColor(Theme.line)
                .onChange((v: string) => {
                  this.location = v
                })
              Text(this.locating ? '定位中' : '定位')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.locating ? Theme.textSub : Theme.primaryDark)
                .textAlign(TextAlign.Center)
                .height(46)
                .padding({ left: 14, right: 14 })
                .borderRadius(12)
                .backgroundColor(Theme.primaryContainer)
                .onClick(() => {
                  this.fillLocation()
                })
            }
            .width('100%')

            // 备注
            this.SectionTitle('备注')
            TextArea({ text: this.note, placeholder: '选填' })
              .width('100%')
              .height(76)
              .borderRadius(12)
              .backgroundColor(Theme.input)
              .placeholderColor(Theme.line)
              .onChange((v: string) => {
                this.note = v
              })
          }
          .width('100%')
          .padding({ left: 18, right: 18, top: 4, bottom: 12 })
        }
        .layoutWeight(1)
        .width('100%')
        .scrollBar(BarState.Off)
        .align(Alignment.Top)

        // 底部操作
        Row({ space: 10 }) {
          if (this.editing !== null) {
            Text('删除')
              .fontSize(15)
              .fontColor(Theme.danger)
              .textAlign(TextAlign.Center)
              .height(46)
              .padding({ left: 18, right: 18 })
              .borderRadius(14)
              .backgroundColor(Theme.input)
              .onClick(() => {
                this.confirmDelete()
              })
          }
          Text('取消')
            .fontSize(15)
            .fontColor(Theme.textSub)
            .textAlign(TextAlign.Center)
            .height(46)
            .padding({ left: 22, right: 22 })
            .borderRadius(14)
            .backgroundColor(Theme.input)
            .onClick(() => {
              this.close()
            })
          Text('保存')
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(Theme.white)
            .textAlign(TextAlign.Center)
            .layoutWeight(1)
            .height(46)
            .borderRadius(14)
            .backgroundColor(Theme.primary)
            .shadow(Theme.softShadow)
            .onClick(() => {
              this.save()
            })
        }
        .width('100%')
        .padding({ left: 18, right: 18, top: 10, bottom: 16 })
      }
      .width('100%')
      .constraintSize({ maxHeight: '88%' })
      .borderRadius({ topLeft: 24, topRight: 24 })
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
      .translate({ y: this.sheetUp ? 0 : 720 })
      .opacity(this.sheetUp ? 1 : 0.6)
    }
    .width('100%')
    .height('100%')
  }
}
