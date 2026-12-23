# Release log

The sha256 of every file published for the Off-Fair SDKs. The checksum monitor in this repository
compares the lines with what each platform's host serves.

- `android.sha256`: Android releases, paths on `https://maven.of-fair.com`. `canary.sha256`: the
  storage-lock test objects, same host. (`ios.sha256` comes with the first iOS release: its files are
  release assets of this GitHub repository.)
- Format: a provenance comment `# <platform> <version> commit <sha> <UTC time>`, then one
  `<sha256>  <path>` line per file (`shasum -a 256` format).
- A `PARTIAL` section (`# <platform> <version> PARTIAL commit ...`) records the files of a version
  that was never completed. Do not use that version.
- Lines are appended only from the release machine. A line is never edited or removed, including a
  poisoned version's.

To check a download: `shasum -a 256 <file>` and compare with its line here.
