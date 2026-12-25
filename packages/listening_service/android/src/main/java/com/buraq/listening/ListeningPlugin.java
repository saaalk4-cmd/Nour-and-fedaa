package com.buraq.listening;

import android.content.Context;
import androidx.annotation.NonNull;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/** ينقل كلام «ركن الاستماع» بين التطبيق وخدمته. */
public final class ListeningPlugin
    implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
  private Context context;
  private MethodChannel app;

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
    context = binding.getApplicationContext();
    app = new MethodChannel(binding.getBinaryMessenger(), "buraq/listening");
    app.setMethodCallHandler(this);
    ListeningService.app = app;
  }

  /** أُغلق التطبيق، فلا صوت بعده. */
  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    app.setMethodCallHandler(null);
    ListeningService.app = null;
    ListeningService.hide();
  }

  // ---------- شاشة التطبيق ----------

  @Override
  public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
    ListeningService.onScreen(binding.getActivity());
  }

  @Override
  public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
    onAttachedToActivity(binding);
  }

  @Override
  public void onDetachedFromActivity() {
    ListeningService.onScreen(null);
  }

  @Override
  public void onDetachedFromActivityForConfigChanges() {
    onDetachedFromActivity();
  }

  // ---------- كلام التطبيق ----------

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    switch (call.method) {
      case "show":
        try {
          ListeningService.show(
              context, call.argument("title"), Boolean.TRUE.equals(call.argument("playing")));
          result.success(null);
        } catch (RuntimeException e) { // أندرويد لا يسمح ببدئها الآن
          result.error("refused", e.toString(), null);
        }
        break;
      case "hide":
        ListeningService.hide();
        result.success(null);
        break;
      default:
        result.notImplemented();
    }
  }
}
