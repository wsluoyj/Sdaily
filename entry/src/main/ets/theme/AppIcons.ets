/**
 * Material 图标（路径数据与 Android 端 Icons.Outlined / Icons.Rounded 同源，24x24 viewBox）
 */
export class AppIcon {
  static readonly HOME: string = 'home'
  static readonly CHART: string = 'chart'
  static readonly CALENDAR: string = 'calendar'
  static readonly PERSON: string = 'person'
  static readonly ADD: string = 'add'
  static readonly LOCK: string = 'lock'
  static readonly BACKUP: string = 'backup'
  static readonly CLOCK: string = 'clock'
  static readonly INFO: string = 'info'
  static readonly PEOPLE: string = 'people'
  static readonly EDIT: string = 'edit'
  static readonly CHEVRON: string = 'chevron'

  static path(name: string): string {
    if (name === AppIcon.HOME) {
      return 'M12 5.69l5 4.5V18h-2v-6H9v6H7v-7.81l5-4.5M12 3L2 12h3v8h6v-6h2v6h6v-8h3L12 3z'
    }
    if (name === AppIcon.CHART) {
      return 'M4 9h4v11H4z M16 13h4v7h-4z M10 4h4v16h-4z'
    }
    if (name === AppIcon.CALENDAR) {
      return 'M19 4h-1V2h-2v2H8V2H6v2H5C3.89 4 3.01 4.9 3.01 6L3 20c0 1.1 0.89 2 2 2h14c1.1 0 2-0.9 2-2V6C21 4.9 20.1 4 19 4z M19 20H5V10h14V20z M19 8H5V6h14V8z M9 14H7v-2h2z M13 14h-2v-2h2z M17 14h-2v-2h2z M9 18H7v-2h2z M13 18h-2v-2h2z M17 18h-2v-2h2z'
    }
    if (name === AppIcon.PERSON) {
      return 'M12 6c1.1 0 2 .9 2 2s-.9 2-2 2-2-.9-2-2 .9-2 2-2m0 10c2.7 0 5.8 1.29 6 2H6c.23-.72 3.31-2 6-2m0-12C9.79 4 8 5.79 8 8s1.79 4 4 4 4-1.79 4-4-1.79-4-4-4zm0 10c-2.67 0-8 1.34-8 4v2h16v-2c0-2.66-5.33-4-8-4z'
    }
    if (name === AppIcon.ADD) {
      return 'M18 13h-5v5c0 .55-.45 1-1 1s-1-.45-1-1v-5H6c-.55 0-1-.45-1-1s.45-1 1-1h5V6c0-.55.45-1 1-1s1 .45 1 1v5h5c.55 0 1 .45 1 1s-.45 1-1 1z'
    }
    if (name === AppIcon.LOCK) {
      return 'M18 8h-1V6c0-2.76-2.24-5-5-5S7 3.24 7 6v2H6c-1.1 0-2 .9-2 2v10c0 1.1.9 2 2 2h12c1.1 0 2-.9 2-2V10c0-1.1-.9-2-2-2zm-6 9c-1.1 0-2-.9-2-2s.9-2 2-2 2 .9 2 2-.9 2-2 2zm3.1-9H8.9V6c0-1.71 1.39-3.1 3.1-3.1 1.71 0 3.1 1.39 3.1 3.1v2z'
    }
    if (name === AppIcon.BACKUP) {
      return 'M19.35 10.04C18.67 6.59 15.64 4 12 4 9.11 4 6.6 5.64 5.35 8.04 2.34 8.36 0 10.91 0 14c0 3.31 2.69 6 6 6h13c2.76 0 5-2.24 5-5 0-2.64-2.05-4.78-4.65-4.96zM14 13v4h-4v-4H7l5-5 5 5h-3z'
    }
    if (name === AppIcon.CLOCK) {
      return 'M11.99 2C6.47 2 2 6.48 2 12s4.47 10 9.99 10C17.52 22 22 17.52 22 12S17.52 2 11.99 2zM12 20c-4.42 0-8-3.58-8-8s3.58-8 8-8 8 3.58 8 8-3.58 8-8 8zm.5-13H11v6l5.25 3.15.75-1.23-4.5-2.67z'
    }
    if (name === AppIcon.INFO) {
      return 'M11 7h2v2h-2zm0 4h2v6h-2zm1-9C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm0 18c-4.41 0-8-3.59-8-8s3.59-8 8-8 8 3.59 8 8-3.59 8-8 8z'
    }
    if (name === AppIcon.PEOPLE) {
      return 'M16 11c1.66 0 2.99-1.34 2.99-3S17.66 5 16 5c-1.66 0-3 1.34-3 3s1.34 3 3 3zm-8 0c1.66 0 2.99-1.34 2.99-3S9.66 5 8 5C6.34 5 5 6.34 5 8s1.34 3 3 3zm0 2c-2.33 0-7 1.17-7 3.5V19h14v-2.5c0-2.33-4.67-3.5-7-3.5zm8 0c-.29 0-.62.02-.97.05 1.16.84 1.97 1.97 1.97 3.45V19h6v-2.5c0-2.33-4.67-3.5-7-3.5z'
    }
    if (name === AppIcon.EDIT) {
      return 'M3 17.25V21h3.75L17.81 9.94l-3.75-3.75L3 17.25zM20.71 7.04c.39-.39.39-1.02 0-1.41l-2.34-2.34a.9959.9959 0 00-1.41 0l-1.83 1.83 3.75 3.75 1.83-1.83z'
    }
    if (name === AppIcon.CHEVRON) {
      return 'M10 6L8.59 7.41 13.17 12l-4.58 4.59L10 18l6-6z'
    }
    return ''
  }
}

@Component
export struct MIcon {
  name: string = ''
  iconSize: number = 22
  color: ResourceColor = '#556459'

  build() {
    Shape() {
      Path()
        .commands(AppIcon.path(this.name))
    }
    .viewPort({ x: 0, y: 0, width: 24, height: 24 })
    .width(this.iconSize)
    .height(this.iconSize)
    .fill(this.color)
  }
}
