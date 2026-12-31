"""Configure the Android scaffold that CI generates with `flutter create`.

The child stays in the lesson when the phone itself changes: see CHANGES.
What the family is told stays on the phone does not leave with Android's backup:
see BACKUP. And from the tap on the icon Android shows the app's own cream and mark:
see first_sight.

flutter_local_notifications needs:
  * core library desugaring in android/app/build.gradle.kts, and compileSdk 37
  * RECEIVE_BOOT_COMPLETED + the two scheduled-notification receivers in the
    manifest, so reminders survive a reboot and actually fire
  * its own white icon, and a rule that keeps it in the release build (tool/ci/res)

Idempotent, and fails loudly if the generated files change shape.

    python3 tool/ci/configure_android.py android
"""
import glob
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

# For any change that an app does not name, Android closes its screen and opens it
# again, and Flutter starts from the first page: a child would lose the lesson.
# Flutter's own list lacks these. assetsPaths is the colours of a new wallpaper
# (phones that change it by themselves do it every day); mcc and mnc are a SIM card
# on Android 7; navigation and touchscreen come with a remote or a gamepad;
# fontWeightAdjustment is bold text.
CHANGES = ('assetsPaths|colorMode|fontWeightAdjustment|grammaticalGender'
           '|mcc|mnc|navigation|touchscreen')

# Unless an app refuses, Android copies all its data to the parents' Google account
# by itself: here the child's voice, and what a teen writes. The rules are for
# Android 12 and newer, where a move to a new phone does not ask allowBackup.
BACKUP = '''        android:allowBackup="false"
        android:dataExtractionRules="@xml/data_extraction_rules"
'''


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
    if CHANGES not in src:
        anchor = 'android:configChanges="'
        if src.count(anchor) != 1:
            raise SystemExit('configChanges not found in AndroidManifest.xml')
        src = src.replace(anchor, f'{anchor}{CHANGES}|', 1)
    if BACKUP not in src:
        anchor = '    <application\n'
        if src.count(anchor) != 1 or 'allowBackup' in src:
            raise SystemExit('<application> is not as expected in AndroidManifest.xml')
        src = src.replace(anchor, anchor + BACKUP, 1)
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


def first_sight(root: str, main_dir: str) -> None:
    """The mark is one picture for Android and for the app, and our themes the only ones.

    The scaffold's own are white, and black in dark mode, when the app has no dark pages.
    """
    with open(os.path.join(main_dir, 'AndroidManifest.xml'), encoding='utf-8') as f:
        manifest = f.read()
    res = os.path.join(main_dir, 'res')
    picture = os.path.join(res, 'drawable-nodpi')
    os.makedirs(picture, exist_ok=True)
    shutil.copy(os.path.join(root, 'assets', 'brand', 'mark_gold.png'), picture)
    night = os.path.join(res, 'values-night', 'styles.xml')
    if os.path.exists(night):
        os.remove(night)
    for theme in ('LaunchTheme', 'NormalTheme'):
        found = [os.path.relpath(path, res)
                 for path in glob.glob(os.path.join(res, 'values*', '*.xml'))
                 if f'name="{theme}"' in open(path, encoding='utf-8').read()]
        if found != [os.path.join('values', 'styles.xml')] or f'@style/{theme}' not in manifest:
            raise SystemExit(f'{theme} is not as expected: {found}')


def edit(path, fn):
    with open(path, encoding='utf-8') as f:
        src = f.read()
    out = fn(src)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(out)


def main() -> None:
    android = sys.argv[1]
    edit(os.path.join(android, 'app', 'build.gradle.kts'), patch_gradle)
    main_dir = os.path.join(android, 'app', 'src', 'main')
    edit(os.path.join(main_dir, 'AndroidManifest.xml'), patch_manifest)
    here = os.path.dirname(os.path.abspath(__file__))
    shutil.copytree(os.path.join(here, 'res'), os.path.join(main_dir, 'res'), dirs_exist_ok=True)
    first_sight(os.path.dirname(os.path.dirname(here)), main_dir)
    print('android scaffold configured')


if __name__ == '__main__':
    main()
