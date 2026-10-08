/**
 * 图标（Material 同源路径，存于 resources/rawfile/icons/*.svg，Image 渲染保证缩放）
 */
export class AppIcon {
  static readonly HOME: string = 'home'
  static readonly CHART: string = 'chart'
  static readonly CALENDAR: string = 'calendar'
  static readonly PERSON: string = 'person'
  static readonly ADD: string = 'add'
  static readonly LOCK: string = 'lock'
  static readonly BACKUP: string = 'backup'
  static readonly INFO: string = 'info'
  static readonly PEOPLE: string = 'people'
  static readonly EDIT: string = 'edit'
  static readonly CHEVRON: string = 'chevron'
}

@Component
export struct MIcon {
  name: string = ''
  iconSize: number = 22
  color: ResourceColor = '#556459'

  build() {
    Image($rawfile(`icons/${this.name}.svg`))
      .width(this.iconSize)
      .height(this.iconSize)
      .fillColor(this.color)
      .draggable(false)
  }
}
