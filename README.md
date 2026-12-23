# of-fair-sdk-ios
Of-Fair Offerwall SDK for iOS - Swift Package (binary)

## Android

The Off-Fair offerwall SDK is published at `https://maven.of-fair.com` (no credentials). Declare the
repository as exclusive for our group, so our coordinates resolve only from our host:

```kotlin
// settings.gradle.kts
dependencyResolutionManagement {
    repositories {
        exclusiveContent {
            forRepository { maven { url = uri("https://maven.of-fair.com") } }
            filter { includeGroup("com.of-fair") }
        }
        google()
        mavenCentral()
    }
}

// app/build.gradle.kts
dependencies {
    implementation("com.of-fair:offerwall:1.0.0")
}
```

Use exact versions only: no `maven-metadata.xml` is published, so dynamic versions such as `1.+`
do not resolve. New versions are announced in the SDK changelog. `minSdk` 26; only `kotlin-stdlib`
besides.

### Verify what you download

Every published file is GPG signed.

Signing key fingerprint: `E68670FDD9BE2B91AB3C74AA9FC32E7C724A080F`

Cross-check it on [keys.openpgp.org](https://keys.openpgp.org/vks/v1/by-fingerprint/E68670FDD9BE2B91AB3C74AA9FC32E7C724A080F)
and
[keyserver.ubuntu.com](https://keyserver.ubuntu.com/pks/lookup?op=index&fingerprint=on&search=0xE68670FDD9BE2B91AB3C74AA9FC32E7C724A080F).
Then turn on Gradle dependency verification:

```bash
./gradlew --write-verification-metadata pgp,sha256 --export-keys help
```

In `gradle/verification-metadata.xml`, check what was generated before committing it (generation
accepts whatever it downloaded):

- the trusted key for group `com.of-fair` is exactly the 40-hex fingerprint above:
  `<trusted-key id="E68670FDD9BE2B91AB3C74AA9FC32E7C724A080F" group="com.of-fair"/>`;
- delete every other key trusted for that group, and any `<pgp>` entry naming another key under a
  `com.of-fair` component;
- keep key servers disabled, `<key-servers enabled="false"/>`, with the exported keyring
  (`gradle/verification-keyring.keys`) holding our public key.

The sha256 of every released file is in [release-log/](release-log/).

```
-----BEGIN PGP PUBLIC KEY BLOCK-----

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
=Qa/S
-----END PGP PUBLIC KEY BLOCK-----
```

Protocol spoken: 1.0.0 speaks protocol 1.4.0. Licence: Apache-2.0, see [LICENSE.md](LICENSE.md).
