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

## Release

CI runs the package checks, previews the pub.dev archive and builds the web gallery.
Every push to `main` that passes also updates the
[demo](https://karnadii.github.io/plotter/).

To release a version:

1. Set `version` in `pubspec.yaml` and describe the changes in `CHANGELOG.md`.
2. Merge that into `main` and wait for CI to pass.
3. Push a tag with the same version, for example `v1.0.0-rc.2`:

   ```bash
   git tag v1.0.0-rc.2
   git push origin v1.0.0-rc.2
   ```

The release workflow compares the tag with `pubspec.yaml`, runs the checks again and
publishes to pub.dev. A published version can't be deleted.
