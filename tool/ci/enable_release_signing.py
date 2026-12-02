"""Make the generated Android scaffold sign release builds with the upload key.

Reads android/key.properties (written by the release workflow from GitHub
secrets) and replaces the debug signing that `flutter create` puts on the
release build type. Works on build.gradle.kts (current Flutter) and fails
loudly on anything it does not recognise, so a release is never signed with
the debug key by accident.

    python3 tool/ci/enable_release_signing.py android/app/build.gradle.kts
"""
import sys

IMPORTS = '''import java.io.FileInputStream
import java.util.Properties

'''

# Gradle allows only imports before the plugins block, so the properties go after it.
PROPS = '''
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

'''

SIGNING = '''    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }

    buildTypes {'''

DEBUG = 'signingConfig = signingConfigs.getByName("debug")'
RELEASE = 'signingConfig = signingConfigs.getByName("release")'


def patch(src: str) -> str:
    if RELEASE in src:
        return src  # already patched
    if src.count(DEBUG) != 1 or src.count('    buildTypes {') != 1:
        raise SystemExit('unexpected build.gradle.kts layout; refusing to guess')
    src = src.replace('    buildTypes {', SIGNING, 1)
    src = src.replace(DEBUG, RELEASE, 1)
    start = src.find('plugins {')
    end = src.find('\n}\n', start)
    if start < 0 or end < 0:
        raise SystemExit('plugins block not found; refusing to guess')
    end += 3
    return IMPORTS + src[:end] + PROPS + src[end:]


def main() -> None:
    path = sys.argv[1]
    if not path.endswith('.kts'):
        raise SystemExit(f'only build.gradle.kts is supported, got {path}')
    with open(path, encoding='utf-8') as f:
        src = f.read()
    out = patch(src)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(out)
    print(f'release signing enabled in {path}')


if __name__ == '__main__':
    main()
