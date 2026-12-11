# Publish Open Lightform on GitHub

[Deutsch](GITHUB.md) · **English**

## Set up the repository

1. Unpack the ZIP and open the `open-lightform` folder. Its root contains `README.md` and `Source`.
2. Create an empty repository named `open-lightform` on GitHub. The README, MIT license, and `.gitignore` are already included, so leave those GitHub initialization options unchecked.
3. In Finder press **⌘ ⇧ .** to reveal `.github` and `.gitignore`. If a local `.DS_Store` appears, leave it out.
4. For an empty repository, select **uploading an existing file**. For an existing repository, use **Add file → Upload files**. Drag in all the unpacked files and folders, preserving their paths.
5. Check the file list. `LICENSE` and `README.md` should be at the root; the workflow must be at `.github/workflows/mac-app.yml`. Before publishing, check any linked shared chat for personal information.
6. Use a commit message such as “Open Lightform 2.7 with Metal effects and local Creator import.” Save via **Commit changes**. The repository home should show the project overview below the files.

Alternatively, clone the empty repository with GitHub Desktop. Copy in the files including the two hidden entries, review and commit the changes, then choose **Push origin**. This preserves the scripts' executable permissions. After a browser upload, you can run either script with Bash from the project folder instead.

## Short description for the About field

Open Lightform is an independent macOS projection-mapping editor for the Lightform LF1. It includes SwiftUI and Metal, 116 effects and variants, precise masks, videos that loop on the LF1, and optional local import of your own Creator packs.

**Topics:** `projection-mapping`, `lightform`, `lf1`, `macos`, `swiftui`, `metal`, `video-mapping`

## Prepare the app for a release

A push to `main` or `master` triggers the [Mac build](../.github/workflows/README.en.md) if GitHub Actions is enabled. Open **Actions → Mac-App bauen**, select a successful run, and find **Open-Lightform-Mac.zip** under **Artifacts**. To build another branch, run the workflow manually once its definition is on the default branch.

Unpack and test the app on a Mac. Developer ID signing and Apple notarization are separate steps for public downloads with a verified developer identity. Under **Releases → Draft a new release**, choose a suitable tag, attach the tested app ZIP, and describe the Macs you tested on, the signing status, and any external device tools. After publication, users can download the ZIP from the release assets.

[Upload to GitHub](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository) · [Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository) · [Apple Developer ID](https://developer.apple.com/developer-id/) · [Project overview](../README.en.md)
