import {
  FlutterPlugin,
  FlutterPluginBinding,
  MethodCall,
  MethodCallHandler,
  MethodChannel,
  MethodResult,
} from '@ohos/flutter_ohos';
import { appInfoManager } from '@kit.AppGalleryKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const CHANNEL_NAME = 'launcher_icon_switcher';
const TAG = 'LauncherIconSwitcher';
const ERR_NO_DYNAMIC_ICON_DATA = 1006800010;
const ERR_CUSTOM_THEME_IN_USE = 1006800013;

/**
 * HarmonyOS NEXT (API 15+) implementation backed by `@kit.AppGalleryKit` `appInfoManager`.
 *
 * Note:
 * - Dynamic icons only work for apps formally released on HUAWEI AppGallery with
 *   Icon Management Service enabled and approved `iconId`s.
 * - `defaultIcon` maps to `appInfoManager.disableDynamicIcon()`.
 * - Non-default icon names map directly to `iconId` via `appInfoManager.selectDynamicIcon(iconId)`.
 */
export class LauncherIconSwitcherPlugin implements FlutterPlugin, MethodCallHandler {
  private channel: MethodChannel | null = null;
  private icons: string[] = [];
  private defaultIcon: string = '';

  getUniqueClassName(): string {
    return 'LauncherIconSwitcherPlugin';
  }

  onAttachedToEngine(binding: FlutterPluginBinding): void {
    this.channel = new MethodChannel(binding.getBinaryMessenger(), CHANNEL_NAME);
    this.channel.setMethodCallHandler(this);
  }

  onDetachedFromEngine(_binding: FlutterPluginBinding): void {
    if (this.channel !== null) {
      this.channel.setMethodCallHandler(null);
      this.channel = null;
    }
  }

  onMethodCall(call: MethodCall, result: MethodResult): void {
    switch (call.method) {
      case 'initialize':
        this.handleInitialize(call, result);
        break;
      case 'getCurrentIcon':
        this.handleGetCurrentIcon(result);
        break;
      case 'setIcon':
        this.handleSetIcon(call, result);
        break;
      default:
        result.notImplemented();
        break;
    }
  }

  private handleInitialize(call: MethodCall, result: MethodResult): void {
    const rawIcons = call.argument('icons') as Array<Object> | undefined;
    const rawDefault = call.argument('defaultIcon') as string | undefined;

    if (!rawIcons || rawIcons.length === 0 || !rawDefault || rawDefault.length === 0) {
      result.error(
        'INVALID_ARGUMENTS',
        'icons must be a non-empty List<String> and defaultIcon must be a non-empty String.',
        null,
      );
      return;
    }

    const parsedIcons: string[] = rawIcons.map((item: Object) => String(item));
    if (!parsedIcons.includes(rawDefault)) {
      result.error(
        'INVALID_ARGUMENTS',
        'icons must contain defaultIcon.',
        null,
      );
      return;
    }

    this.icons = parsedIcons;
    this.defaultIcon = rawDefault;
    result.success(null);
  }

  private handleGetCurrentIcon(result: MethodResult): void {
    if (!this.defaultIcon) {
      result.error('NOT_INITIALIZED', 'Call initialize() before getCurrentIcon().', null);
      return;
    }

    try {
      appInfoManager.queryDynamicIcons().then((iconInfos: appInfoManager.DynamicIconInfo[]) => {
        const active = iconInfos.find((info: appInfoManager.DynamicIconInfo) => info.enabled);
        if (active && active.iconId && this.icons.includes(active.iconId)) {
          result.success(active.iconId);
          return;
        }
        result.success(this.defaultIcon);
      }).catch((error: BusinessError) => {
        if (error.code === ERR_NO_DYNAMIC_ICON_DATA) {
          hilog.info(0, TAG, 'No dynamic icon data configured; falling back to defaultIcon.');
          result.success(this.defaultIcon);
          return;
        }
        hilog.warn(0, TAG, `queryDynamicIcons failed: code=${error.code}, message=${error.message}`);
        result.success(this.defaultIcon);
      });
    } catch (error) {
      const bizErr = error as BusinessError;
      hilog.warn(0, TAG, `queryDynamicIcons threw: code=${bizErr.code}, message=${bizErr.message}`);
      result.success(this.defaultIcon);
    }
  }

  private handleSetIcon(call: MethodCall, result: MethodResult): void {
    if (!this.defaultIcon || this.icons.length === 0) {
      result.error('NOT_INITIALIZED', 'Call initialize() before setIcon().', null);
      return;
    }

    const icon = call.argument('icon') as string | undefined;
    if (!icon || !this.icons.includes(icon)) {
      result.error('INVALID_ICON', `Unknown icon: ${icon ?? 'null'}`, null);
      return;
    }

    // HarmonyOS does not require restarting the app when switching via AppGallery Kit.
    if (icon === this.defaultIcon) {
      try {
        appInfoManager.disableDynamicIcon().then(() => {
          result.success(null);
        }).catch((error: BusinessError) => {
          if (error.code === ERR_NO_DYNAMIC_ICON_DATA) {
            result.success(null);
            return;
          }
          hilog.error(0, TAG, `disableDynamicIcon failed: code=${error.code}, message=${error.message}`);
          result.error(String(error.code), error.message ?? 'disableDynamicIcon failed', null);
        });
      } catch (error) {
        const bizErr = error as BusinessError;
        result.error(String(bizErr.code ?? 'OHOS_ERROR'), bizErr.message ?? 'disableDynamicIcon threw', null);
      }
      return;
    }

    try {
      appInfoManager.selectDynamicIcon(icon).then(() => {
        result.success(null);
      }).catch((error: BusinessError) => {
        const msg = error.code === ERR_CUSTOM_THEME_IN_USE
          ? 'Custom theme icon is currently in use on this device.'
          : (error.message ?? 'selectDynamicIcon failed');
        hilog.error(0, TAG, `selectDynamicIcon failed: code=${error.code}, message=${msg}`);
        result.error(String(error.code), msg, null);
      });
    } catch (error) {
      const bizErr = error as BusinessError;
      result.error(String(bizErr.code ?? 'OHOS_ERROR'), bizErr.message ?? 'selectDynamicIcon threw', null);
    }
  }
}
