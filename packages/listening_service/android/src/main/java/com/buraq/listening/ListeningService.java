package com.buraq.listening;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.drawable.Icon;
import android.media.AudioFormat;
import android.media.AudioManager;
import android.media.AudioTrack;
import android.media.MediaMetadata;
import android.media.session.MediaSession;
import android.media.session.PlaybackState;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.IBinder;
import android.os.PowerManager;
import android.util.Log;
import io.flutter.plugin.common.MethodChannel;
import java.util.concurrent.TimeUnit;

/**
 * «ركن الاستماع» والشاشة مطفأة. الصوت نفسه في التطبيق، وهذه تُبقيه حيًّا: إشعار فيه ما
 * يُسمع الآن، وأزرار على شاشة القفل وفي السماعة. وتطلب الصوت من الهاتف مرة واحدة للّيلة
 * كلها، فتقف حين تأتي مكالمة وتعود بعدها.
 *
 * <p>كل ما فيها على الخيط الرئيسي.
 */
public final class ListeningService extends Service {
  private static final String CHANNEL = "listening";
  private static final int ID = 7001;

  /** التطبيق (null: أُغلق). */
  static MethodChannel app;

  /** شاشته (null: أُغلقت). */
  private static Activity screen;

  private static ListeningService now;
  private static boolean wanted;
  private static String title = "";
  private static boolean playing;

  private MediaSession session;

  /** ليل الركن من رسوم التطبيق: وراء الأزرار، وعلى شاشة القفل كلها في أندرويد 10 وما قبله. */
  private Bitmap night;

  private PowerManager.WakeLock awake;
  private AudioManager audio;
  private boolean hasSound;

  /** قطعه غيره لحظة (مكالمة)، فيعود وحده حين ينتهي. */
  private boolean cutOff;

  /** بدأ الصمت الذي يعرّف أندرويد بنا (becomeKnown). */
  private boolean known;

  /** يكتب ما يُسمع الآن، ويبدأ الخدمة إن لم تكن بدأت (والتطبيق على الشاشة). */
  static void show(Context context, String title, boolean playing) {
    ListeningService.title = title;
    ListeningService.playing = playing;
    wanted = true;
    if (now == null) {
      context.startService(new Intent(context, ListeningService.class));
    } else {
      now.refresh();
    }
  }

  static void hide() {
    wanted = false;
    if (now == null) return; // لم تبدأ بعد، وتعرف حين تبدأ
    ListeningService ending = now;
    now = null; // من طلبها بعد الآن بدأ غيرها
    giveKeys();
    ending.stopForeground(STOP_FOREGROUND_REMOVE);
    ending.stopSelf();
  }

  @Override
  public void onCreate() {
    super.onCreate();
    if (!wanted) return;
    if (Build.VERSION.SDK_INT >= 26) {
      NotificationChannel channel =
          new NotificationChannel(
              CHANNEL, getString(R.string.listening_corner), NotificationManager.IMPORTANCE_LOW);
      channel.setShowBadge(false);
      channel.setLockscreenVisibility(Notification.VISIBILITY_PUBLIC);
      getSystemService(NotificationManager.class).createNotificationChannel(channel);
    }
    session = new MediaSession(this, "buraq.listening");
    session.setFlags(
        MediaSession.FLAG_HANDLES_MEDIA_BUTTONS | MediaSession.FLAG_HANDLES_TRANSPORT_CONTROLS);
    session.setCallback(
        new MediaSession.Callback() {
          @Override
          public void onPlay() {
            pressed("play");
          }

          @Override
          public void onPause() {
            pressed("pause");
          }

          @Override
          public void onSkipToNext() {
            pressed("next");
          }

          @Override
          public void onStop() {
            pressed("stop");
          }

          @Override
          public void onCustomAction(String action, Bundle extras) {
            pressed(action);
          }
        });
    night = BitmapFactory.decodeResource(getResources(), R.drawable.listening_night);
    describe();
    try {
      startForeground(ID, notification());
    } catch (RuntimeException e) { // يكمل الصوت ما دام التطبيق على الشاشة
      Log.w("buraq", "listening service refused", e);
      session.release();
      session = null;
      return;
    }
    now = this;
    session.setActive(true);
    awake =
        getSystemService(PowerManager.class)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "buraq:listening");
    awake.acquire(TimeUnit.HOURS.toMillis(2));
    audio = getSystemService(AudioManager.class);
    registerReceiver(unplugged, new IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY));
    askForSound();
    becomeKnown();
    giveKeys();
  }

  @Override
  public int onStartCommand(Intent intent, int flags, int startId) {
    if (now != this) {
      stopSelf();
    } else if (intent != null && intent.getAction() != null) {
      pressed(intent.getAction()); // زر في الإشعار
    }
    return START_NOT_STICKY;
  }

  @Override
  public void onDestroy() {
    if (awake != null) {
      unregisterReceiver(unplugged);
      audio.abandonAudioFocus(focus);
      if (awake.isHeld()) awake.release();
      session.release();
    }
    if (now == this) now = null;
    giveKeys();
    super.onDestroy();
  }

  @Override
  public IBinder onBind(Intent intent) {
    return null;
  }

  private void refresh() {
    describe();
    getSystemService(NotificationManager.class).notify(ID, notification());
    askForSound();
    becomeKnown();
  }

  // ---------- الأزرار ----------

  static void onScreen(Activity activity) {
    screen = activity;
    giveKeys();
  }

  /**
   * زر السماعة السلكية مفتاح كأي مفتاح: يعطيه أندرويد للشاشة المفتوحة، وعليها أن تردّه إن لم
   * تعرفه. ومحرّك Flutter لا يردّه، فلا يصل إلى أحد. فتسلّمه الشاشة إلينا ما دمنا نعمل، ومعه
   * زرا الصوت.
   */
  private static void giveKeys() {
    if (screen == null) return;
    screen.setMediaController(now == null ? null : now.session.getController());
  }

  private void pressed(String what) {
    cutOff = false;
    tell(what);
  }

  private static void tell(String what) {
    if (app != null) app.invokeMethod("press", what);
  }

  /**
   * أندرويد 8 وما بعده يرسل زر السماعة إلى آخر تطبيق بدأ صوتًا. ومكتبة الصوت (audioplayers)
   * تبدأ المقطع بضبط سرعته لا بأمر start، فلا يُحسب لنا، ويذهب الزر إلى تطبيق آخر. فمع كل
   * تشغيل نصف ثانية من الصمت، تبدأ كما يعرفها أندرويد.
   */
  private void becomeKnown() {
    if (known == playing) return;
    known = playing;
    if (!playing) return;
    byte[] silence = new byte[8000];
    try {
      AudioTrack track =
          new AudioTrack(
              AudioManager.STREAM_MUSIC,
              8000,
              AudioFormat.CHANNEL_OUT_MONO,
              AudioFormat.ENCODING_PCM_16BIT,
              silence.length,
              AudioTrack.MODE_STATIC);
      new Handler(getMainLooper()).postDelayed(track::release, 1000);
      track.write(silence, 0, silence.length);
      track.play();
    } catch (RuntimeException e) { // يكمل الصوت بلا زر السماعة
      Log.w("buraq", "headset buttons may go elsewhere", e);
    }
  }

  /** نُزعت السماعة: لا يخرج الصوت فجأة من الهاتف والطفل نائم. */
  private final BroadcastReceiver unplugged =
      new BroadcastReceiver() {
        @Override
        public void onReceive(Context context, Intent intent) {
          pressed("pause");
        }
      };

  // ---------- الصوت مع غيره ----------

  private void askForSound() {
    if (!playing || hasSound) return;
    hasSound =
        audio.requestAudioFocus(focus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
            == AudioManager.AUDIOFOCUS_REQUEST_GRANTED;
    if (!hasSound) tell("pause"); // مكالمة جارية
  }

  private final AudioManager.OnAudioFocusChangeListener focus =
      change -> {
        if (change == AudioManager.AUDIOFOCUS_GAIN) {
          if (cutOff) tell("play");
          cutOff = false;
        } else if (change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
          cutOff = playing;
          tell("pause");
        } else if (change == AudioManager.AUDIOFOCUS_LOSS) { // صوت تطبيق آخر
          cutOff = false;
          hasSound = false;
          tell("pause");
        }
      };

  // ---------- ما يراه الأهل ----------

  private void describe() {
    session.setMetadata(
        new MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, title)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, getString(R.string.listening_corner))
            .putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, night)
            .build());
    session.setPlaybackState(
        new PlaybackState.Builder()
            .setActions(
                PlaybackState.ACTION_PLAY
                    | PlaybackState.ACTION_PAUSE
                    | PlaybackState.ACTION_PLAY_PAUSE
                    | PlaybackState.ACTION_SKIP_TO_NEXT
                    | PlaybackState.ACTION_STOP)
            // أندرويد 13 وما بعده يأخذ الأزرار من هنا، لا من الإشعار.
            .addCustomAction(
                "stop", getString(R.string.listening_stop), R.drawable.listening_stop)
            .setState(
                playing ? PlaybackState.STATE_PLAYING : PlaybackState.STATE_PAUSED,
                PlaybackState.PLAYBACK_POSITION_UNKNOWN,
                playing ? 1 : 0)
            .build());
  }

  private Notification notification() {
    Notification.Builder note =
        Build.VERSION.SDK_INT >= 26
            ? new Notification.Builder(this, CHANNEL)
            : new Notification.Builder(this);
    if (Build.VERSION.SDK_INT >= 31) {
      note.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE);
    }
    return note.setSmallIcon(R.drawable.listening_moon)
        .setLargeIcon(Icon.createWithResource(this, R.drawable.listening_night))
        .setContentTitle(title)
        .setContentText(getString(R.string.listening_corner))
        .setColor(0xFF0E1630)
        .setContentIntent(
            PendingIntent.getActivity(
                this,
                0,
                getPackageManager().getLaunchIntentForPackage(getPackageName()),
                PendingIntent.FLAG_IMMUTABLE))
        .setVisibility(Notification.VISIBILITY_PUBLIC)
        .setCategory(Notification.CATEGORY_TRANSPORT)
        .setShowWhen(false)
        .setOngoing(true)
        .addAction(
            playing
                ? button("pause", R.string.listening_pause, R.drawable.listening_pause)
                : button("play", R.string.listening_play, R.drawable.listening_play))
        .addAction(button("next", R.string.listening_next, R.drawable.listening_next))
        .addAction(button("stop", R.string.listening_stop, R.drawable.listening_stop))
        .setStyle(
            new Notification.MediaStyle()
                .setMediaSession(session.getSessionToken())
                .setShowActionsInCompactView(0, 1, 2))
        .build();
  }

  private Notification.Action button(String what, int name, int icon) {
    return new Notification.Action.Builder(
            Icon.createWithResource(this, icon),
            getString(name),
            PendingIntent.getService(
                this,
                0,
                new Intent(this, ListeningService.class).setAction(what),
                PendingIntent.FLAG_IMMUTABLE))
        .build();
  }
}
