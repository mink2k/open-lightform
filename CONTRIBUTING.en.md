# Contributing to Open Lightform

[Deutsch](CONTRIBUTING.md) · **English**

Pick a task from the [roadmap](docs/ROADMAP.en.md). The [source guide](Source/README.en.md) points to the files involved.

## Report a bug

Name the affected step in the title. Describe the shortest sequence of clicks that reproduces the issue, the expected result, and what actually happened. Include the versions of macOS and Xcode and, for device issues, the LF1 model and firmware. For display issues, say whether they occur in the editor, the full PNG export, the live image, or the published show.

Use synthetic images and short test videos as examples. Remove personal scan images, network addresses, device identifiers, and private file paths before sharing.

## Prepare a contribution

1. Create a branch for one specific change. Use `bash Mac-App-bauen.command` to check the starting point.
2. If changing the JSON format, open an older project and save a copy. Existing effect IDs must retain their meaning.
3. Run the relevant [tests](Tests/README.en.md). Changes to effects should also update the [catalog](docs/EFFEKTE.en.md).
4. In the pull request, mention what changes for users, how you tested it, and any outstanding device checks. Provide the source and permission to distribute any new files.

Contributions are subject to the [MIT license](LICENSE). Only submit material you can share under these terms.

The [copyright notice](NOTICE.en.md) explains how the project handles Creator effects and licensing.
