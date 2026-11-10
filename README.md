# StudyCore

Shared Swift code for two iOS apps: [Ancient Languages](https://github.com/biganemone/ancient-languages) (a reader for Greek, Latin, Hebrew, Sanskrit, Coptic, Old English and Old Norse) and Latin Tutor (a course built on D'Ooge's *Latin for Beginners*). iOS 17+, no dependencies beyond the system SQLite, Foundation, SwiftUI and WebKit.

| | |
|---|---|
| `SQLiteDatabase` | A minimal SQLite wrapper: an immutable connection for bundled databases, read-write for the app's own. |
| `FSRS`, `CardState`, `DayCount` | The FSRS-6 spaced-repetition scheduler (open-spaced-repetition's published formulas) and a card's scheduling state. Decks, planners and study screens stay in each app. |
| `LexiconReader` | Reads a `lexicon.db` as the apps' pipelines write it. `resolve(lemmaKey:)` returns the entries and short definitions, precomputed per lemma. `readings(formKey:)` returns a word form's possible lemmas, if the file has a `form` table. Dictionary ids are strings; each app maps them to its own type. |
| `EntryWebView` | Renders dictionary HTML in WebKit, with a configurable stylesheet. Fonts load from the app bundle. |
| `ParseFormatter` | Readable grammar from AGDT postags, Coptic SCRIPTORIUM tags and Morpheus feature strings ("fem gen sg" → "feminine · genitive · singular", or "gen. sing."). |
| `LatinText` | Latin lookup keys (case, macrons, æ/œ, i/j, u/v ignored) and answer normalisation, identical to the Python pipelines'. |

## Using it

Add the package to an Xcode project: by local path during development, or by URL once published.

```
swift test        # macOS: FSRS against its Python twin, LatinText against the pipeline, LexiconReader, ParseFormatter
```

The fixtures in `Tests/StudyCoreTests/Fixtures` come from the Python originals. To regenerate them:

```
python3 Tests/make_fixtures.py ../latin-tutor/pipeline ../ancient-languages/pipeline
```

The lexicon fixture is synthetic: no dictionary text is included.

## Licence

MIT (see LICENSE). The code comes from Ancient Languages.
