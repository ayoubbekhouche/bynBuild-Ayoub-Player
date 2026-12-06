"""Adds optional release signing (from environment variables) to the generated
android/app/build.gradle. If KS_FILE is not set, the build keeps the default
debug signing. No keys or passwords are stored in the repository."""
import re
p = 'android/app/build.gradle'
s = open(p).read()
block = '''
    signingConfigs {
        release {
            if (System.getenv("KS_FILE") != null) {
                storeFile file(System.getenv("KS_FILE"))
                storePassword System.getenv("KS_PASS")
                keyAlias System.getenv("KS_ALIAS")
                keyPassword System.getenv("KS_KEY_PASS")
            }
        }
    }

    buildTypes {'''
if 'signingConfigs {' not in s.split('buildTypes')[0]:
    s = s.replace('\n    buildTypes {', block, 1)
s = re.sub(r'signingConfig\s*=?\s*signingConfigs\.debug',
           'signingConfig = (System.getenv("KS_FILE") != null) ? signingConfigs.release : signingConfigs.debug', s)
open(p, 'w').write(s)
print(s[s.index('signingConfigs'):][:900])
