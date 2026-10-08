import { userAuth } from '@kit.UserAuthenticationKit'

/**
 * 应用锁：指纹 / 面容（userAuth）。
 * 与安卓端一致，仅在冷启动与应用回前台时触发。
 */
export class AppLock {

  /**
   * 拉起系统生物识别验证。
   * 成功 resolve(true)；设备未录入指纹/面容、用户取消或验证失败均 resolve(false)。
   * 未录入生物特征的设备无法通过验证，自然无法开启应用锁。
   */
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
      // 超时：设备未录入指纹/面容时系统不弹窗、回调不触发，
      // 3 秒后自动判定为不可用
      setTimeout(() => done(false), 3000)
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
