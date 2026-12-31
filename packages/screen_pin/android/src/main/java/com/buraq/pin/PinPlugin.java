package com.buraq.pin;

import android.app.Activity;
import android.app.ActivityManager;
import android.content.Context;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * تثبيت الشاشة في أندرويد: يبقى التطبيق وحده عليها. ولا يحتاج صلاحية، لأن أندرويد يسأل صاحب
 * الهاتف في نافذة منه، ويقول له فيها كيف يلغيه بيده.
 */
public final class PinPlugin
    implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
  private MethodChannel app;
  private Activity screen;

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
    app = new MethodChannel(binding.getBinaryMessenger(), "buraq/pin");
    app.setMethodCallHandler(this);
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    app.setMethodCallHandler(null);
  }

  // ---------- شاشة التطبيق ----------

  @Override
  public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
    screen = binding.getActivity();
  }

  @Override
  public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
    onAttachedToActivity(binding);
  }

  @Override
  public void onDetachedFromActivity() {
    screen = null;
  }

  @Override
  public void onDetachedFromActivityForConfigChanges() {
    onDetachedFromActivity();
  }

  // ---------- كلام التطبيق ----------

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    if (screen == null) {
      result.error("no_screen", null, null);
      return;
    }
    try {
      switch (call.method) {
        case "pin":
          screen.startLockTask();
          result.success(null);
          break;
        case "unpin":
          // ما ليس وحده على الشاشة لا يُطلق: أندرويد يُظهر حينها مكالمة قائمة.
          if (alone(screen)) screen.stopLockTask();
          result.success(null);
          break;
        case "pinned":
          result.success(alone(screen));
          break;
        default:
          result.notImplemented();
      }
    } catch (RuntimeException e) { // لا يسمح به أندرويد الآن
      result.error("refused", e.toString(), null);
    }
  }

  private static boolean alone(Activity screen) {
    ActivityManager phone =
        (ActivityManager) screen.getSystemService(Context.ACTIVITY_SERVICE);
    return phone.getLockTaskModeState() != ActivityManager.LOCK_TASK_MODE_NONE;
  }
}
