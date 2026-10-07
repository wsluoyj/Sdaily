import { userAuth } from '@kit.UserAuthenticationKit'

/**
 * 应用锁：指纹 / 面容（userAuth）。
 * 与安卓端一致，仅在冷启动与应用回前台时触发。
 */
export class AppLock {

  /** 设备是否录入了可用的指纹或面容 */
  static available(): boolean {
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.FINGERPRINT, userAuth.AuthTrustLevel.ATL1)
      return true
    } catch (e1) {
      // 继续尝试面容
    }
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.FACE, userAuth.AuthTrustLevel.ATL1)
      return true
    } catch (e2) {
      return false
    }
  }

  /** 拉起系统生物识别，成功 resolve(true) */
  static verify(): Promise<boolean> {
    return new Promise((resolve: (ok: boolean) => void) => {
      let finished = false
      const done = (ok: boolean): void => {
        if (finished) {
          return
        }
        finished = true
        resolve(ok)
      }
      try {
        const authParam: userAuth.AuthParam = {
          challenge: new Uint8Array(0),
          authType: [userAuth.UserAuthType.FINGERPRINT, userAuth.UserAuthType.FACE],
          authTrustLevel: userAuth.AuthTrustLevel.ATL1
        }
        const widgetParam: userAuth.WidgetParam = {
          title: '解锁 Sdaily 私迹',
          navigationButtonText: '取消'
        }
        const api = userAuth.getUserAuthInstance(authParam, widgetParam)
        api.on('result', {
          onResult(result: userAuth.AuthResultInfo) {
            done(result.result === userAuth.UserAuthResultCode.SUCCESS)
          }
        })
        api.start()
      } catch (e) {
        done(false)
      }
    })
  }
}
