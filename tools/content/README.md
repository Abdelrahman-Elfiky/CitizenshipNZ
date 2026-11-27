# Content pipeline

The app bundles content generated from citizenshipnz.com into `assets/data/*.json`.
It is a snapshot; the site has no public API.

```bash
cd tools/content
npm init -y && npm i cheerio      # one-off, only needed for regeneration
node crawl-content.js && node build-content.js
```

`build-content.js` writes the JSON files straight into `../../assets/data`.
Run `flutter test` afterwards: `test/content_quiz_test.dart` checks the shape and links of the content.
