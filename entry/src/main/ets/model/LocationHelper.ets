import { geoLocationManager } from '@kit.LocationKit'
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit'
import { site } from '@kit.MapKit'

/**
 * 当前位置获取：
 * 1. 申请定位权限（APPROXIMATELY_LOCATION / LOCATION）
 * 2. geoLocationManager 取经纬度
 * 3. 尝试逆地理编码得到地址文本；地图服务不可用时退回经纬度
 */
export class LocationHelper {

  private static async ensurePermission(ctx: common.UIAbilityContext): Promise<boolean> {
    const perms: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION']
    try {
      const at = abilityAccessCtrl.createAtManager()
      const res = await at.requestPermissionsFromUser(ctx, perms)
      for (let i = 0; i < res.authResults.length; i++) {
        if (res.authResults[i] === 0) {
          return true
        }
      }
      return false
    } catch (e) {
      return false
    }
  }

  static async currentPlace(ctx: common.UIAbilityContext): Promise<string> {
    const granted = await LocationHelper.ensurePermission(ctx)
    if (!granted) {
      throw new Error('未获得定位权限')
    }
    const loc = await geoLocationManager.getCurrentLocation({ timeoutMs: 10000 })
    const lat = loc.latitude
    const lon = loc.longitude
    try {
      const result = await site.reverseGeocode({ location: { latitude: lat, longitude: lon } })
      const text = result.addressDescription
      if (text !== undefined && text !== '') {
        return text
      }
    } catch (e) {
      // 地图服务不可用（如模拟器无地图能力）时退回经纬度
    }
    return `${lat.toFixed(4)}, ${lon.toFixed(4)}`
  }
}
