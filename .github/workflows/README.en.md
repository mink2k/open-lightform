# Build the Mac app

[Deutsch](README.md) · **English**

The [workflow](mac-app.yml) runs on pushes to `main` or `master`. To run it manually, choose **Actions → Mac-App bauen → Run workflow** once the workflow file is on the default branch and the repository has Actions enabled.

Pull requests from a branch in the same repository also run a build when they change app, tool, test, or build files. The workflow has read-only repository access. Fork pull requests do not run this build.

The GitHub macOS runner checks the Metal compiler, runs the C geometry test, and starts [Mac-App-bauen.command](../../Mac-App-bauen.command). The script requests both processor architectures. Before packaging, the workflow checks the app's executable for arm64 and x86_64, verifies its ad hoc signature, and checks the bundled LF1 resources.

After a successful run, sign into GitHub and find **Open-Lightform-Mac.zip** under **Artifacts**. Unpack it, drag **Open Lightform.app** into **Applications**, and run the [tests](../../Tests/README.en.md) on a Mac. For distribution, see the [release guide](../../docs/GITHUB.en.md).

The build is ad hoc signed. Gatekeeper may block the downloaded app. The workflow does not use a Developer ID signature or Apple notarization. If a run fails, open the first red step to see its log.
