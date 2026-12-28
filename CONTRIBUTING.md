# Contributing

Thank you for helping! A bug report with a small plot that shows the problem is
already a big help. For a bigger change, please open an issue first, so that we can
agree on it before you spend time.

## Set up

You need Flutter 3.47.1, the version in `.tool-versions`.

```bash
flutter pub get
flutter test
(cd example && flutter run -d chrome)
```

## Make a change

1. Read [how the package is built](doc/architecture.md). It is short, and it says
   where things go.
2. Add a test that fails without your change. For a series, also try a log axis, a
   200 × 200 plot, and values that are `NaN` or infinite.
3. When the public API changes, run `dart run tool/public_api.dart --update`, and
   change the guide in `doc/` and `CHANGELOG.md` with it.
4. Run all the checks:

   ```bash
   dart run tool/check.dart
   ```

Start the title of a commit with `feat:`, `fix:`, `refactor:`, `perf:`, `test:`,
`docs:` or `chore:`, and add a `!` when it breaks code that uses the package.

## Release checks

CI runs the package checks, previews the pub.dev archive and builds the web
gallery. See the [gallery guide](example/README.md#web-build) for the manual
GitHub Pages deployment.

A tag such as `v1.0.0-rc.1` must match the version in `pubspec.yaml`. The
release workflow verifies the tag and runs the checks again. After the first
manual release, configure [automated publishing](https://dart.dev/tools/pub/automated-publishing)
on pub.dev and set the GitHub repository variable `PUBLISH_TO_PUB_DEV` to
`true` to enable publishing from version tags.
