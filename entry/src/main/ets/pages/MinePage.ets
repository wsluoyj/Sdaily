import { Partner, PrefKeys } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { BackupManager, BackupData } from '../model/BackupManager'
import { ExcelManager } from '../model/ExcelManager'
import { AppLock } from '../model/AppLock'
import { CHANGELOG, ChangelogEntry } from '../model/Changelog'
import { Theme } from '../theme/Theme'
import { AppIcon, MIcon } from '../theme/AppIcons'
import { picker, fileIo as fs } from '@kit.CoreFileKit'
import { bundleManager, common } from '@kit.AbilityKit'
import { BusinessError } from '@kit.BasicServicesKit'

@Component
export struct MinePage {
  bottomPadding: number = 80
  onDataChanged: () => void = () => {}
  // 注册自己的返回处理器，让 Index 统一拦截侧滑/返回键
  registerBack: (handler: () => boolean) => void = () => {}

  @State partners: Partner[] = []
  @State counts: Map<number, number> = new Map()
  @State showManage: boolean = false

  // 应用锁
  @State lockOn: boolean = false

  // 伴侣名输入弹窗
  @State showNameDlg: boolean = false
  @State nameModeAdd: boolean = true
  @State nameEditId: number = -1
  @State nameInput: string = ''

  // 备份密码弹窗 / 恢复确认
  // pwAction: mbakExport | mbakImport | xlsxExport | xlsxImport
  @State showPwDlg: boolean = false
  @State pwAction: string = 'mbakExport'
  @State pw: string = ''
  @State pw2: string = ''
  private exportUri: string = ''
  private importUri: string = ''
  private xlsxPassword: string = ''
  @State pendingData: BackupData | null = null
  @State showPreview: boolean = false
  @State previewSource: string = 'mbak'

  // 忙碌遮罩
  @State busy: boolean = false
  @State busyText: string = '处理中…'

  // 关于
  @State showAbout: boolean = false
  @State versionName: string = '1.0.0'

  aboutToAppear(): void {
    this.registerBack(() => this.closeTopOverlay())
    this.reload()
    Db.getLockEnabled().then((v: boolean) => {
      this.lockOn = v
    })
    try {
      const info = bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT)
      this.versionName = info.versionName
    } catch (e) {
      // 读取失败时保持默认版本号
    }
  }

  // 返回时逐级收起最上层弹窗，返回 true 表示已消费该次返回
  closeTopOverlay(): boolean {
    if (this.showAbout) { this.showAbout = false; return true }
    if (this.showPreview) { this.showPreview = false; return true }
    if (this.showPwDlg) { this.showPwDlg = false; return true }
    if (this.showNameDlg) { this.showNameDlg = false; return true }
    if (this.showManage) { this.showManage = false; return true }
    return false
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
    // 状态同步（isOn 与当前 lockOn 一致，如 aboutToAppear 读取 pref 后触发）不进入验证流程
    if (isOn === this.lockOn) {
      return
    }
    if (!isOn) {
      await Db.setPref(PrefKeys.lockEnabled, '0')
      this.lockOn = false
      return
    }
    // 乐观更新：先显示 ON，验证失败后回滚
    this.lockOn = true
    const ok = await AppLock.verify()
    if (ok) {
      await Db.setPref(PrefKeys.lockEnabled, '1')
      this.toast('应用锁已开启')
    } else {
      // 验证失败但 pref 仍为开启：提示用户锁保持开启，不回滚 UI 避免状态闪烁
      this.toast(`${AppLock.failText(false)}，应用锁保持开启`)
      // 无需回滚 this.lockOn，因为 aboutToAppear 会重新读取 pref 同步状态
    }
  }

  // ---------- 备份 ----------

  pickExport(): void {
    const ctx = getContext(this) as common.UIAbilityContext
    const opts = new picker.DocumentSaveOptions()
    const d = new Date()
    const pad = (n: number): string => n < 10 ? '0' + n : '' + n
    const stamp = `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}` +
      `-${pad(d.getHours())}${pad(d.getMinutes())}`
    opts.newFileNames = [`sdaily-backup-${stamp}.mbak`]
    const view = new picker.DocumentViewPicker(ctx)
    view.save(opts, (err: BusinessError, result: string[]) => {
      if (err || !result || result.length === 0) {
        return
      }
      this.exportUri = result[0]
      this.pw = ''
      this.pw2 = ''
      this.pwAction = 'mbakExport'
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
      this.pwAction = 'mbakImport'
      this.showPwDlg = true
    })
  }

  // ---------- Excel 导出 / 导入 ----------

  /** Excel 导出：先设置密码（可留空不加密），再选保存位置 */
  pickExportXlsx(): void {
    this.pw = ''
    this.pw2 = ''
    this.pwAction = 'xlsxExport'
    this.showPwDlg = true
  }

  private doExportXlsx(password: string): void {
    const ctx = getContext(this) as common.UIAbilityContext
    const opts = new picker.DocumentSaveOptions()
    const d = new Date()
    const pad = (n: number): string => n < 10 ? '0' + n : '' + n
    const stamp = `${d.getFullYear()}${pad(d.getMonth() + 1)}${pad(d.getDate())}` +
      `-${pad(d.getHours())}${pad(d.getMinutes())}`
    const ext = password === '' ? 'xlsx' : 'sdxlsx'
    opts.newFileNames = [`sdaily-records-${stamp}.${ext}`]
    const view = new picker.DocumentViewPicker(ctx)
    view.save(opts, (err: BusinessError, result: string[]) => {
      if (err || !result || result.length === 0) {
        return
      }
      this.exportXlsxTo(result[0], password)
    })
  }

  private async exportXlsxTo(uri: string, password: string): Promise<void> {
    this.busy = true
    this.busyText = '正在导出表格…'
    try {
      const bytes = await ExcelManager.exportBytes(password)
      const f = fs.openSync(uri, fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
      fs.writeSync(f.fd, bytes.buffer as ArrayBuffer)
      fs.fsyncSync(f.fd)
      fs.closeSync(f)
      await Db.setPref(PrefKeys.lastBackup, Db.now())
      this.toast(password === '' ? 'Excel 表格已导出' : '加密 Excel 表格已导出')
    } catch (e) {
      this.toast('导出失败，请重试')
    }
    this.busy = false
  }

  /** Excel 导入：选中后自动识别是否加密 */
  pickImportXlsx(): void {
    const ctx = getContext(this) as common.UIAbilityContext
    const opts = new picker.DocumentSelectOptions()
    opts.maxSelectNumber = 1
    opts.fileSuffixFilters = ['.xlsx', '.sdxlsx']
    const view = new picker.DocumentViewPicker(ctx)
    view.select(opts, (err: BusinessError, result: string[]) => {
      if (err || !result || result.length === 0) {
        return
      }
      this.readXlsx(result[0])
    })
  }

  private async readXlsx(uri: string): Promise<void> {
    this.busy = true
    this.busyText = '正在读取表格…'
    try {
      const f = fs.openSync(uri, fs.OpenMode.READ_ONLY)
      const st = fs.statSync(f.fd)
      const buf = new ArrayBuffer(st.size)
      fs.readSync(f.fd, buf)
      fs.closeSync(f)
      const bytes = new Uint8Array(buf)
      if (ExcelManager.isEncrypted(bytes)) {
        this.importUri = uri
        this.pw = ''
        this.pw2 = ''
        this.pwAction = 'xlsxImport'
        this.showPwDlg = true
        this.busy = false
        return
      }
      const data = await ExcelManager.parseBytes(bytes, '')
      this.pendingData = data
      this.previewSource = 'xlsx'
      this.showPreview = true
    } catch (e) {
      this.toast((e as Error).message)
    }
    this.busy = false
  }

  async confirmPw(): Promise<void> {
    const needPw = !(this.pwAction === 'xlsxExport' && this.pw === '')
    if (needPw && this.pw.length < 4) {
      this.toast('密码至少 4 位')
      return
    }
    if (this.pwAction === 'mbakExport' || this.pwAction === 'xlsxExport') {
      if (this.pw !== this.pw2) {
        this.toast('两次输入的密码不一致')
        return
      }
    }
    if (this.pwAction === 'xlsxExport') {
      this.showPwDlg = false
      const pwd = this.pw
      this.pw = ''
      this.pw2 = ''
      this.doExportXlsx(pwd)
      return
    }
    if (this.pwAction === 'xlsxImport') {
      this.showPwDlg = false
      this.busy = true
      this.busyText = '正在解密…'
      try {
        const f = fs.openSync(this.importUri, fs.OpenMode.READ_ONLY)
        const st = fs.statSync(f.fd)
        const buf = new ArrayBuffer(st.size)
        fs.readSync(f.fd, buf)
        fs.closeSync(f)
        const data = await ExcelManager.parseBytes(new Uint8Array(buf), this.pw)
        this.pendingData = data
        this.previewSource = 'xlsx'
        this.showPreview = true
      } catch (e) {
        this.toast((e as Error).message)
      }
      this.busy = false
      this.pw = ''
      this.pw2 = ''
      return
    }
    if (this.pwAction === 'mbakExport') {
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
        this.previewSource = 'mbak'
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
    this.busyText = this.previewSource === 'xlsx' ? '正在导入…' : '正在恢复…'
    try {
      await BackupManager.apply(data)
      const verb = this.previewSource === 'xlsx' ? '导入完成' : '恢复完成'
      this.toast(`${verb}：${data.partners.length} 位伴侣 · ${data.records.length} 条记录`)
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
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.BACKUP, '导出 Excel 表格', '.xlsx · 可设置密码加密保护', () => {
                this.pickExportXlsx()
              })
              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.BACKUP, '导入 Excel 表格', '从表格恢复，将覆盖当前数据', () => {
                this.pickImportXlsx()
              })
            }
            .width('100%')
            .borderRadius(16)
            .backgroundColor(Theme.card)
            .shadow(Theme.softShadow)

            // ---- 安全 ----
            this.SectionLabel('安全')
            Column() {
              // 内联 Toggle（@Builder 不传播 isOn 变化）
              Row() {
                MIcon({ name: AppIcon.LOCK, iconSize: 24, color: Theme.primary })
                Column() {
                  Text('指纹 / 面容应用锁')
                    .fontSize(15)
                    .fontColor(Theme.text)
                  Text('回前台与冷启动时解锁')
                    .fontSize(12)
                    .fontColor(Theme.textSub)
                }
                .alignItems(HorizontalAlign.Start)
                .margin({ left: 12 })
                Blank()
                Toggle({ type: ToggleType.Switch, isOn: this.lockOn })
                  .selectedColor(Theme.primary)
                  .scale({ x: 0.92, y: 0.92 })
                  .onChange((v: boolean) => {
                    this.onToggleLock(v)
                  })
              }
              .width('100%')
              .padding({ left: 16, right: 12, top: 12, bottom: 12 })
              .height(64)
              .borderRadius(0)
              .backgroundColor(Theme.card)

              Divider().color(Theme.lineSoft).strokeWidth(1).margin({ left: 62 })
              this.ArrowRow(AppIcon.INFO, '关于', `Sdaily 私迹 v${this.versionName}`, () => {
                this.showAbout = true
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
      if (this.showAbout) {
        this.AboutDialog()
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

  private isPwExport(): boolean {
    return this.pwAction === 'mbakExport' || this.pwAction === 'xlsxExport'
  }

  private pwTitle(): string {
    if (this.pwAction === 'mbakExport') {
      return '设置备份密码'
    }
    if (this.pwAction === 'xlsxExport') {
      return '设置表格密码'
    }
    if (this.pwAction === 'xlsxImport') {
      return '输入表格密码'
    }
    return '输入备份密码'
  }

  private pwSubtitle(): string {
    if (this.pwAction === 'mbakExport') {
      return '密码用于加密备份文件，请妥善保管，忘记后无法恢复'
    }
    if (this.pwAction === 'xlsxExport') {
      return '密码用于加密表格文件；留空则导出未加密的 .xlsx'
    }
    if (this.pwAction === 'xlsxImport') {
      return '该表格已加密，需用导出时的密码解密'
    }
    return '该文件由 Sdaily 加密，需用导出时的密码解密'
  }

  @Builder
  PasswordDialog() {
    Stack() {
      this.Scrim()
      Column() {
        Text(this.pwTitle())
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        Text(this.pwSubtitle())
          .fontSize(12)
          .fontColor(Theme.textSub)
          .margin({ top: 8 })
        TextInput({ text: this.pw,
          placeholder: this.pwAction === 'xlsxExport' ? '密码（至少 4 位，留空不加密）' : '密码（至少 4 位）' })
          .type(InputType.Password)
          .margin({ top: 14 })
          .height(46)
          .borderRadius(12)
          .backgroundColor(Theme.bg)
          .onChange((v: string) => {
            this.pw = v
          })
        if (this.isPwExport()) {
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
          this.DialogButton(this.isPwExport() ? '导出' : '解密', true, () => {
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
        Text(this.previewSource === 'xlsx' ? '确认导入表格？' : '确认恢复备份？')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        if (this.pendingData !== null) {
          Text(`${this.previewSource === 'xlsx' ? '表格' : '备份'}包含 ${this.pendingData!.partners.length} 位伴侣、${this.pendingData!.records.length} 条记录。`)
            .fontSize(13)
            .fontColor(Theme.text)
            .margin({ top: 10 })
        }
        Text(this.previewSource === 'xlsx'
          ? '导入后将覆盖当前全部数据；伴侣按表格中的名称重建，归档状态不保留。'
          : '恢复后将覆盖当前全部数据，建议先导出一份当前备份。')
          .fontSize(12)
          .fontColor(Theme.textSub)
          .margin({ top: 8 })
        Row() {
          this.DialogButton('取消', false, () => {
            this.showPreview = false
            this.pendingData = null
          })
          Divider().vertical(true).height(22).color(Theme.lineSoft)
          this.DialogButton(this.previewSource === 'xlsx' ? '导入' : '恢复', true, () => {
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
  AboutDialog() {
    Stack() {
      this.Scrim()
      Column() {
        Text('Sdaily 私迹')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor(Theme.text)
        Text(`版本 v${this.versionName} · 数据仅保存在本机`)
          .fontSize(12)
          .fontColor(Theme.textSub)
          .margin({ top: 6 })
        Scroll() {
          Column() {
            Text('更新记录')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(Theme.primaryDark)
              .width('100%')
              .margin({ top: 12, bottom: 4 })
            ForEach(CHANGELOG, (c: ChangelogEntry) => {
              Column() {
                Row({ space: 8 }) {
                  Text(`v${c.version}`)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(Theme.text)
                  Text(c.date)
                    .fontSize(11)
                    .fontColor(Theme.textSub)
                }
                .width('100%')
                .margin({ top: 8 })

                ForEach(c.items, (it: string, idx: number) => {
                  Row({ space: 6 }) {
                    Column()
                      .width(4)
                      .height(4)
                      .borderRadius(2)
                      .backgroundColor(Theme.primary)
                      .margin({ top: 6 })
                    Text(it)
                      .fontSize(12)
                      .fontColor(Theme.textSub)
                      .layoutWeight(1)
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Top)
                  .margin({ top: 4 })
                }, (it: string, idx: number) => `${idx}-${it}`)
              }
              .width('100%')
            }, (c: ChangelogEntry) => c.version)
          }
          .width('100%')
        }
        .constraintSize({ maxHeight: 360 })
        .align(Alignment.Top)
        .scrollBar(BarState.Off)

        Row() {
          this.DialogButton('关闭', true, () => {
            this.showAbout = false
          })
        }
        .width('100%')
        .margin({ top: 12 })
      }
      .width('82%')
      .padding(20)
      .borderRadius(20)
      .backgroundColor(Theme.card)
      .shadow(Theme.cardShadow)
      .constraintSize({ maxHeight: '88%' })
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
