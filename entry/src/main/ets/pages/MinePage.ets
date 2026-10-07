import { Partner, PrefKeys } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { BackupManager, BackupData } from '../model/BackupManager'
import { AppLock } from '../model/AppLock'
import { ReminderSvc } from '../model/ReminderSvc'
import { Theme } from '../theme/Theme'
import { AppIcon, MIcon } from '../theme/AppIcons'
import { picker, fileIo as fs } from '@kit.CoreFileKit'
import { common } from '@kit.AbilityKit'
import { BusinessError } from '@kit.BasicServicesKit'

@Component
export struct MinePage {
  bottomPadding: number = 80
  onDataChanged: () => void = () => {}

  @State partners: Partner[] = []
  @State counts: Map<number, number> = new Map()
  @State showManage: boolean = false

  // 应用锁 / 提醒
  @State lockOn: boolean = false
  @State reminderOn: boolean = false
  @State reminderTime: string = '22:00'
  @State timeH: number = 22
  @State timeM: number = 0
  @State pickerDate: Date = new Date()
  @State showTimeDlg: boolean = false

  // 伴侣名输入弹窗
  @State showNameDlg: boolean = false
  @State nameModeAdd: boolean = true
  @State nameEditId: number = -1
  @State nameInput: string = ''

  // 备份密码弹窗 / 恢复确认
  @State showPwDlg: boolean = false
  @State pwModeExport: boolean = true
  @State pw: string = ''
  @State pw2: string = ''
  private exportUri: string = ''
  private importUri: string = ''
  @State pendingData: BackupData | null = null
  @State showPreview: boolean = false

  // 忙碌遮罩
  @State busy: boolean = false
  @State busyText: string = '处理中…'

  aboutToAppear(): void {
    this.reload()
    Db.getLockEnabled().then((v: boolean) => {
      this.lockOn = v
    })
    Db.getPref(PrefKeys.reminderEnabled, '0').then((v: string) => {
      this.reminderOn = v === '1'
    })
    Db.getPref(PrefKeys.reminderTime, '22:00').then((v: string) => {
      this.reminderTime = v
      const parts = v.split(':')
      if (parts.length === 2) {
        this.timeH = parseInt(parts[0])
        this.timeM = parseInt(parts[1])
        const d = new Date()
        d.setHours(this.timeH, this.timeM, 0, 0)
        this.pickerDate = d
      }
    })
  }

  toast(msg: string): void {
    this.getUIContext().getPromptAction().showToast({ message: msg, duration: 2500 })
  }

  reload(): void {
    Db.listPartners(true).then((list: Partner[]) => {
      this.partners = list
    })
    Db.partnerCounts().then((m: Map<number, number>) => {
      this.counts = m
    })
  }

  // ---------- 伴侣 ----------

  openAdd(): void {
    this.nameModeAdd = true
    this.nameEditId = -1
    this.nameInput = ''
    this.showNameDlg = true
  }

  openRename(p: Partner): void {
    this.nameModeAdd = false
    this.nameEditId = p.id
    this.nameInput = p.name
    this.showNameDlg = true
  }

  submitName(): void {
    const name = this.nameInput.trim()
    if (name === '') {
      this.toast('请输入别名')
      return
    }
    if (this.nameModeAdd) {
      Db.addPartner(name).then(() => {
        this.showNameDlg = false
        this.reload()
        this.toast('已添加')
      })
    } else {
      Db.renamePartner(this.nameEditId, name).then(() => {
        this.showNameDlg = false
        this.reload()
      })
    }
  }

  toggleArchive(p: Partner): void {
    Db.setPartnerArchived(p.id, !p.archived).then(() => {
      this.reload()
    })
  }

  // ---------- 应用锁 ----------

  async onToggleLock(isOn: boolean): Promise<void> {
    if (!isOn) {
      await Db.setPref(PrefKeys.lockEnabled, '0')
      this.lockOn = false
      return
    }
    if (!AppLock.available()) {
      this.toast('设备尚未设置指纹或面容')
      this.lockOn = true
      setTimeout(() => {
        this.lockOn = false
      }, 300)
      return
    }
    const ok = await AppLock.verify()
    if (ok) {
      await Db.setPref(PrefKeys.lockEnabled, '1')
      this.lockOn = true
      this.toast('应用锁已开启')
    } else {
      this.toast('验证未通过，未开启')
      this.lockOn = true
      setTimeout(() => {
        this.lockOn = false
      }, 300)
    }
  }

  // ---------- 提醒 ----------

  async onToggleReminder(isOn: boolean): Promise<void> {
    this.busy = true
    this.busyText = isOn ? '正在开启提醒…' : '正在关闭提醒…'
    this.reminderOn = isOn
    try {
      if (isOn) {
        const ctx = getContext(this) as common.UIAbilityContext
        await ReminderSvc.setDaily(this.timeH, this.timeM, ctx)
        this.toast(`每天 ${this.reminderTime} 提醒`)
      } else {
        await ReminderSvc.cancel()
        this.toast('提醒已关闭')
      }
    } catch (e) {
      // 未获华为代理提醒审批的设备会返回 1700002（上限为0），真机申请权限后可用
      this.toast('当前设备不支持代理提醒（需通知权限及厂商授权）')
      this.reminderOn = isOn
      setTimeout(() => {
        this.reminderOn = !isOn
      }, 300)
    }
    this.busy = false
  }

  openTimeDlg(): void {
    const d = new Date()
    d.setHours(this.timeH, this.timeM, 0, 0)
    this.pickerDate = d
    this.showTimeDlg = true
  }

  async confirmTime(): Promise<void> {
    this.showTimeDlg = false
    this.reminderTime = `${ReminderSvc.pad(this.timeH)}:${ReminderSvc.pad(this.timeM)}`
    if (!this.reminderOn) {
      await Db.setPref(PrefKeys.reminderTime, this.reminderTime)
      return
    }
    this.busy = true
    this.busyText = '正在更新提醒…'
    try {
      const ctx = getContext(this) as common.UIAbilityContext
      await ReminderSvc.setDaily(this.timeH, this.timeM, ctx)
      this.toast('提醒时间已更新')
    } catch (e) {
      this.toast('更新失败')
    }
    this.busy = false
  }

  // ---------- 备份 ----------

  pickExport(): void {
    const ctx = getContext(this) as common.UIAbilityContext
    const opts = new picker.DocumentSaveOptions()
    const d = new Date()
    const stamp = `${d.getFullYear()}${ReminderSvc.pad(d.getMonth() + 1)}${ReminderSvc.pad(d.getDate())}` +
      `-${ReminderSvc.pad(d.getHours())}${ReminderSvc.pad(d.getMinutes())}`
    opts.newFileNames = [`sdaily-backup-${stamp}.mbak`]
    const view = new picker.DocumentViewPicker(ctx)
    view.save(opts, (err: BusinessError, result: string[]) => {
      if (err || !result || result.length === 0) {
        return
      }
      this.exportUri = result[0]
      this.pw = ''
      this.pw2 = ''
      this.pwModeExport = true
      this.showPwDlg = true
    })
  }

  pickImport(): void {
    const ctx = getContext(this) as common.UIAbilityContext
    const opts = new picker.DocumentSelectOptions()
    opts.maxSelectNumber = 1
    opts.fileSuffixFilters = ['.mbak']
    const view = new picker.DocumentViewPicker(ctx)
    view.select(opts, (err: BusinessError, result: string[]) => {
      if (err || !result || result.length === 0) {
        return
      }
      this.importUri = result[0]
      this.pw = ''
      this.pw2 = ''
      this.pwModeExport = false
      this.showPwDlg = true
    })
  }

  async confirmPw(): Promise<void> {
    if (this.pw.length < 4) {
      this.toast('密码至少 4 位')
      return
    }
    if (this.pwModeExport) {
      if (this.pw !== this.pw2) {
        this.toast('两次输入的密码不一致')
        return
      }
      this.showPwDlg = false
      this.busy = true
      this.busyText = '正在加密导出…'
      try {
        const bytes = await BackupManager.exportBytes(this.pw)
        const f = fs.openSync(this.exportUri, fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
        fs.writeSync(f.fd, bytes.buffer as ArrayBuffer)
        fs.fsyncSync(f.fd)
        fs.closeSync(f)
        await Db.setPref(PrefKeys.lastBackup, Db.now())
        this.toast('加密备份已导出')
      } catch (e) {
        console.error(`SdailyBackup export failed: ${(e as BusinessError).code} ${(e as Error).message}`)
        this.toast('导出失败，请重试')
      }
      this.busy = false
      this.pw = ''
      this.pw2 = ''
    } else {
      this.busy = true
      this.busyText = '正在解密…'
      try {
        const f = fs.openSync(this.importUri, fs.OpenMode.READ_ONLY)
        const st = fs.statSync(f.fd)
        const buf = new ArrayBuffer(st.size)
        fs.readSync(f.fd, buf)
        fs.closeSync(f)
        const data = BackupManager.parseBytes(new Uint8Array(buf), this.pw)
        this.pendingData = data
        this.showPwDlg = false
        this.showPreview = true
      } catch (e) {
        this.toast((e as Error).message)
      }
      this.busy = false
      this.pw = ''
      this.pw2 = ''
    }
  }

  async confirmRestore(): Promise<void> {
    const data = this.pendingData
    if (data === null) {
      return
    }
    this.showPreview = false
    this.busy = true
    this.busyText = '正在恢复…'
    try {
      await BackupManager.apply(data)
      this.toast(`恢复完成：${data.partners.length} 位伴侣 · ${data.records.length} 条记录`)
      this.pendingData = null
      this.reload()
      this.onDataChanged()
    } catch (e) {
      this.toast('恢复失败，数据未改动')
    }
    this.busy = false
  }

  // ---------- UI 构件 ----------

  @Builder
  LeadingIcon(icon: string) {
    Column() {
      MIcon({ name: icon, iconSize: 20, color: Theme.primary })
    }
    .width(38)
    .height(38)
    .borderRadius(12)
    .backgroundColor(Theme.primaryContainer)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  ArrowRow(icon: string, title: string, sub: string, onTap: () => void) {
    Row() {
      this.LeadingIcon(icon)
      Column() {
        Text(title)
          .fontSize(15)
          .fontColor(Theme.text)
        if (sub !== '') {
          Text(sub)
            .fontSize(11)
            .fontColor(Theme.textSub)
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })
      MIcon({ name: AppIcon.CHEVRON, iconSize: 18, color: Theme.textSub })
    }
    .width('100%')
    .padding({ left: 12, right: 14, top: 11, bottom: 11 })
    .onClick(() => {
      onTap()
    })
  }

  @Builder
  SwitchRow(icon: string, title: string, sub: string, isOn: boolean, onChange: (b: boolean) => void) {
    Row() {
      this.LeadingIcon(icon)
      Column() {
        Text(title)
          .fontSize(15)
          .fontColor(Theme.text)
        if (sub !== '') {
          Text(sub)
            .fontSize(11)
            .fontColor(Theme.textSub)
            .margin({ top: 2 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })
      Toggle({ type: ToggleType.Switch, isOn: isOn })
        .selectedColor(Theme.primary)
        .onChange((v: boolean) => {
          onChange(v)
        })
    }
    .width('100%')
    .padding({ left: 12, right: 14, top: 11, bottom: 11 })
  }

  @Builder
  SectionLabel(t: string) {
    Text(t)
      .fontSize(12)
      .fontColor(Theme.primaryDark)
      .fontWeight(FontWeight.Medium)
      .width('100%')
      .padding({ left: 4, top: 4, bottom: 8 })
  }

  @Builder
  PartnerPanel() {
    Column() {
      ForEach(this.partners, (p: Partner) => {
        Row() {
          Column() {
            Text(p.archived ? `${p.name}（已归档）` : p.name)
              .fontSize(14)
              .fontColor(p.archived ? Theme.textSub : Theme.text)
            Text(`${this.counts.get(p.id) ?? 0} 条记录`)
              .fontSize(11)
              .fontColor(Theme.textSub)
              .margin({ top: 2 })
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Column() {
            MIcon({ name: AppIcon.EDIT, iconSize: 17, color: Theme.primaryDark })
          }
          .width(36)
          .height(36)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.openRename(p)
          })

          Text(p.archived ? '恢复' : '归档')
            .fontSize(12)
            .fontColor(Theme.textSub)
            .height(36)
            .padding({ left: 6, right: 6 })
            .textAlign(TextAlign.Center)
            .onClick(() => {
              this.toggleArchive(p)
            })
        }
        .width('100%')
        .padding({ left: 12, right: 8, top: 6, bottom: 6 })
      }, (p: Partner) => `${p.id}-${p.archived}-${p.name}`)

      if (this.partners.length === 0) {
        Text('暂无伴侣档案')
          .fontSize(12)
          .fontColor(Theme.textSub)
          .padding({ top: 8, bottom: 8 })
      }

      Row() {
        Text('+ 添加伴侣')
          .fontSize(14)
          .fontColor(Theme.primaryDark)
          .fontWeight(FontWeight.Medium)
      }
      .width('100%')
      .height(42)
      .borderRadius(12)
      .backgroundColor(Theme.primaryContainer)
      .justifyContent(FlexAlign.Center)
      .margin({ top: 6, bottom: 4, left: 12, right: 12 })
      .onClick(() => {
        this.openAdd()
      })
    }
    .width('100%')
    .padding({ bottom: 8 })
  }

  @Builder
  DialogButton(label: string, primary: boolean, onTap: () => void) {
    Text(label)
      .fontSize(15)
      .fontWeight(primary ? FontWeight.Medium : FontWeight.Normal)
      .fontColor(primary ? Theme.primaryDark : Theme.textSub)
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .height(44)
      .onClick(() => {
        onTap()
      })
  }

  build() {
    Stack() {
      Column() {
        Text('我的')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
          .width('100%')
          .padding({ left: 16, top: 12, bottom: 8 })

        Scroll() {
          Column() {
            // ---- 数据与备份 ----
            this.SectionLabel('数据与备份')
            Column() {
              this.ArrowRow(AppIcon.PEOPLE, '伴侣档案', '别名管理、重命名与归档', () => {
                this.showManage = !this.showManage
              })
              if (this.showManage) {
                this.PartnerPanel()
              }
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.BACKUP, '导出加密备份', '.mbak · 可与安卓端互通', () => {
                this.pickExport()
              })
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.BACKUP, '恢复加密备份', '从文件恢复，将覆盖当前数据', () => {
                this.pickImport()
              })
            }
            .width('100%')
            .borderRadius(16)
            .backgroundColor(Theme.card)
            .shadow(Theme.softShadow)

            // ---- 安全与提醒 ----
            this.SectionLabel('安全与提醒')
            Column() {
              this.SwitchRow(AppIcon.LOCK, '指纹 / 面容应用锁', '回前台与冷启动时解锁', this.lockOn, (v: boolean) => {
                this.onToggleLock(v)
              })
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.SwitchRow(AppIcon.CLOCK, '每日记录提醒',
                this.reminderOn ? `每天 ${this.reminderTime} 提醒` : '未开启', this.reminderOn, (v: boolean) => {
                this.onToggleReminder(v)
              })
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.CLOCK, '提醒时间', this.reminderTime, () => {
                this.openTimeDlg()
              })
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.INFO, '关于', 'Sdaily 私迹 v1.0.0', () => {
                this.toast('Sdaily 私迹 · 数据仅保存在本机')
              })
            }
            .width('100%')
            .borderRadius(16)
            .backgroundColor(Theme.card)
            .shadow(Theme.softShadow)
          }
          .width('100%')
          .padding({ left: 16, right: 16, bottom: this.bottomPadding + 12 })
        }
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')

      // 弹窗层
      if (this.showNameDlg) {
        this.NameDialog()
      }
      if (this.showPwDlg) {
        this.PasswordDialog()
      }
      if (this.showPreview) {
        this.RestoreDialog()
      }
      if (this.showTimeDlg) {
        this.TimeDialog()
      }
      if (this.busy) {
        this.BusyMask()
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  Scrim() {
    Column()
      .width('100%')
      .height('100%')
      .backgroundColor('#66000000')
  }

  @Builder
  NameDialog() {
    Stack() {
      this.Scrim()
      Column() {
        Text(this.nameModeAdd ? '添加伴侣' : '重命名')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        TextInput({ text: this.nameInput, placeholder: '输入别名（仅本机保存）' })
          .margin({ top: 14 })
          .height(46)
          .borderRadius(12)
          .backgroundColor(Theme.bg)
          .onChange((v: string) => {
            this.nameInput = v
          })
        Row() {
          this.DialogButton('取消', false, () => {
            this.showNameDlg = false
          })
          Divider().vertical(true).height(22).color(Theme.lineSoft)
          this.DialogButton('确定', true, () => {
            this.submitName()
          })
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .width('78%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  PasswordDialog() {
    Stack() {
      this.Scrim()
      Column() {
        Text(this.pwModeExport ? '设置备份密码' : '输入备份密码')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        Text(this.pwModeExport ? '密码用于加密备份文件，请妥善保管，忘记后无法恢复' : '该文件由 Sdaily 加密，需用导出时的密码解密')
          .fontSize(12)
          .fontColor(Theme.textSub)
          .margin({ top: 8 })
        TextInput({ text: this.pw, placeholder: '密码（至少 4 位）' })
          .type(InputType.Password)
          .margin({ top: 14 })
          .height(46)
          .borderRadius(12)
          .backgroundColor(Theme.bg)
          .onChange((v: string) => {
            this.pw = v
          })
        if (this.pwModeExport) {
          TextInput({ text: this.pw2, placeholder: '再次输入密码' })
            .type(InputType.Password)
            .margin({ top: 10 })
            .height(46)
            .borderRadius(12)
            .backgroundColor(Theme.bg)
            .onChange((v: string) => {
              this.pw2 = v
            })
        }
        Row() {
          this.DialogButton('取消', false, () => {
            this.showPwDlg = false
          })
          Divider().vertical(true).height(22).color(Theme.lineSoft)
          this.DialogButton(this.pwModeExport ? '导出' : '解密', true, () => {
            this.confirmPw()
          })
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .width('82%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  RestoreDialog() {
    Stack() {
      this.Scrim()
      Column() {
        Text('确认恢复备份？')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        if (this.pendingData !== null) {
          Text(`备份包含 ${this.pendingData!.partners.length} 位伴侣、${this.pendingData!.records.length} 条记录。`)
            .fontSize(13)
            .fontColor(Theme.text)
            .margin({ top: 10 })
        }
        Text('恢复后将覆盖当前全部数据，建议先导出一份当前备份。')
          .fontSize(12)
          .fontColor(Theme.textSub)
          .margin({ top: 8 })
        Row() {
          this.DialogButton('取消', false, () => {
            this.showPreview = false
            this.pendingData = null
          })
          Divider().vertical(true).height(22).color(Theme.lineSoft)
          this.DialogButton('恢复', true, () => {
            this.confirmRestore()
          })
        }
        .width('100%')
        .margin({ top: 14 })
      }
      .width('82%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  TimeDialog() {
    Stack() {
      this.Scrim()
      Column() {
        Text('每日提醒时间')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        TimePicker({ selected: this.pickerDate })
          .useMilitaryTime(true)
          .margin({ top: 12 })
          .onChange((value: TimePickerResult) => {
            this.timeH = value.hour
            this.timeM = value.minute
          })
        Row() {
          this.DialogButton('取消', false, () => {
            this.showTimeDlg = false
          })
          Divider().vertical(true).height(22).color(Theme.lineSoft)
          this.DialogButton('确定', true, () => {
            this.confirmTime()
          })
        }
        .width('100%')
        .margin({ top: 10 })
      }
      .width('82%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  BusyMask() {
    Column() {
      Column() {
        LoadingProgress()
          .width(36)
          .height(36)
          .color(Theme.primary)
        Text(this.busyText)
          .fontSize(13)
          .fontColor(Theme.text)
          .margin({ top: 12 })
      }
      .padding(24)
      .borderRadius(18)
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#55000000')
    .justifyContent(FlexAlign.Center)
    .hitTestBehavior(HitTestMode.Block)
  }
}
