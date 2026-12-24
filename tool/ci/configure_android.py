"""Configure the Android scaffold that CI generates with `flutter create`.

flutter_local_notifications needs:
  * core library desugaring in android/app/build.gradle.kts, and compileSdk 37
  * RECEIVE_BOOT_COMPLETED + the two scheduled-notification receivers in the
    manifest, so reminders survive a reboot and actually fire
  * its own white icon, and a rule that keeps it in the release build (tool/ci/res)

Idempotent, and fails loudly if the generated files change shape.

    python3 tool/ci/configure_android.py android
"""
import os
import shutil
import sys

RECEIVERS = '''        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
'''
BOOT = '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n'
# «سمّعني»: تسجيل تلاوة الطفل على الجهاز فقط.
MIC = '    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n'


def patch_gradle(src: str) -> str:
    # flutter_local_notifications 23 and androidx.core 1.19 compile against API 37.
    # compileSdk only; targetSdk and minSdk stay as Flutter sets them.
    sdk = '    compileSdk = flutter.compileSdkVersion\n'
    if sdk in src:
        src = src.replace(sdk, '    compileSdk = maxOf(flutter.compileSdkVersion, 37)\n', 1)
    elif 'compileSdk = maxOf(' not in src:
        raise SystemExit('compileSdk line not found in build.gradle.kts')
    if 'isCoreLibraryDesugaringEnabled' in src:
        return src
    anchor = '    compileOptions {\n'
    if src.count(anchor) != 1:
        raise SystemExit('compileOptions block not found in build.gradle.kts')
    src = src.replace(anchor, anchor + '        isCoreLibraryDesugaringEnabled = true\n', 1)
    src += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    return src


def patch_manifest(src: str) -> str:
    if 'ScheduledNotificationReceiver' not in src:
        if src.count('</application>') != 1:
            raise SystemExit('</application> not found in AndroidManifest.xml')
        src = src.replace('</application>', RECEIVERS + '    </application>', 1)
    if 'RECEIVE_BOOT_COMPLETED' not in src:
        i = src.index('>', src.index('<manifest')) + 1
        src = src[:i] + '\n' + BOOT + src[i:]
    if 'RECORD_AUDIO' not in src:
        i = src.index('>', src.index('<manifest')) + 1
        src = src[:i] + '\n' + MIC + src[i:]
    return src


def edit(path, fn):
    with open(path, encoding='utf-8') as f:
        src = f.read()
    out = fn(src)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(out)


def main() -> None:
    root = sys.argv[1]
    edit(os.path.join(root, 'app', 'build.gradle.kts'), patch_gradle)
    main_dir = os.path.join(root, 'app', 'src', 'main')
    edit(os.path.join(main_dir, 'AndroidManifest.xml'), patch_manifest)
    shutil.copytree(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'res'),
                    os.path.join(main_dir, 'res'), dirs_exist_ok=True)
    print('android scaffold configured for scheduled notifications')


if __name__ == '__main__':
    main()
