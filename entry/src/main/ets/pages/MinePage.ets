import { Partner } from '../model/RecordTypes'
import { Db } from '../model/Db'
import { Theme } from '../theme/Theme'
import { promptAction } from '@kit.ArkUI'

@Component
export struct MinePage {
  @State partners: Partner[] = []
  @State counts: Map<number, number> = new Map()
  @State showManage: boolean = false

  aboutToAppear(): void {
    this.reload()
  }

  reload(): void {
    Db.listPartners(true).then((list: Partner[]) => {
      this.partners = list
    })
    Db.partnerCounts().then((m: Map<number, number>) => {
      this.counts = m
    })
  }

  addPartner(): void {
    promptAction.showDialog({
      title: '新增伴侣',
      message: '伴侣以别名保存，保护隐私',
      buttons: [{ text: '好的', color: Theme.primary }]
    }).then(() => {
      // 简化：入口先弹提示，正式输入用自定义弹窗
    })
  }

  @Builder
  MenuRow(icon: string, title: string, sub: string, onTap: () => void) {
    Row() {
      Text(icon)
        .fontSize(18)
        .width(32)
      Column() {
        Text(title)
          .fontSize(15)
          .fontColor(Theme.text)
        if (sub !== '') {
          Text(sub)
            .fontSize(11)
            .fontColor(Theme.textSub)
            .margin({ top: 1 })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      Text('›')
        .fontSize(16)
        .fontColor(Theme.textSub)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 13, bottom: 13 })
    .borderRadius(12)
    .backgroundColor(Theme.card)
    .margin({ bottom: 8 })
    .onClick(() => {
      onTap()
    })
  }

  build() {
    Column() {
      Text('我的')
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor(Theme.text)
        .width('100%')
        .padding({ left: 16, top: 12, bottom: 8 })

      Scroll() {
        Column() {
          if (this.showManage) {
            // 伴侣档案管理
            Row() {
              Text('伴侣档案')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(Theme.text)
              Blank()
              Text('+ 添加')
                .fontSize(13)
                .fontColor(Theme.primary)
                .onClick(() => {
                  this.addPartner()
                })
              Text(' | 收起')
                .fontSize(13)
                .fontColor(Theme.textSub)
                .onClick(() => {
                  this.showManage = false
                })
            }
            .width('100%')
            .padding({ bottom: 8 })

            ForEach(this.partners, (p: Partner) => {
              Row() {
                Column() {
                  Text(p.archived ? `${p.name}（已归档）` : p.name)
                    .fontSize(14)
                    .fontColor(p.archived ? Theme.textSub : Theme.text)
                  Text(`${this.counts.get(p.id) ?? 0} 条记录`)
                    .fontSize(11)
                    .fontColor(Theme.textSub)
                    .margin({ top: 1 })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
                Text(p.archived ? '恢复' : '归档')
                  .fontSize(12)
                  .fontColor(Theme.primary)
                  .padding(6)
                  .onClick(() => {
                    Db.setPartnerArchived(p.id, !p.archived).then(() => {
                      this.reload()
                    })
                  })
              }
              .width('100%')
              .padding(12)
              .borderRadius(10)
              .backgroundColor(Theme.card)
              .margin({ bottom: 6 })
            }, (p: Partner) => `${p.id}-${p.archived}`)

            if (this.partners.length === 0) {
              Text('暂无伴侣档案')
                .fontSize(12)
                .fontColor(Theme.textSub)
                .padding(10)
            }
          } else {
            this.MenuRow('👤', '伴侣档案', '别名管理与归档', () => {
              this.showManage = true
            })
          }

          this.MenuRow('🔐', '加密备份', '.mbak 导入导出（开发中）', () => {
            promptAction.showToast({ message: '备份功能开发中' })
          })
          this.MenuRow('👆', '指纹应用锁', '开发中', () => {
            promptAction.showToast({ message: '应用锁开发中' })
          })
          this.MenuRow('⏰', '记录提醒', '开发中', () => {
            promptAction.showToast({ message: '提醒功能开发中' })
          })
          this.MenuRow('ℹ️', '关于', 'v1.0.0', () => {
            promptAction.showToast({ message: 'Sdaily 私迹 · wsluoyj' })
          })
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 16 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
  }
}
