# StudyCore

Shared Swift code for three iOS apps:
- [Ancient Languages](https://github.com/biganemone/ancient-languages), a reader for Greek, Latin, Hebrew, Sanskrit, Coptic, Old English and Old Norse;
- Latin Tutor, a course built on D'Ooge's *Latin for Beginners*;
- Greek Tutor, a course in reading and writing Attic Greek (White, North & Hillard, Sidgwick). iOS 17+, no dependencies beyond the system SQLite, Foundation, SwiftUI and WebKit.

| | |
|---|---|
| `SQLiteDatabase` | A minimal SQLite wrapper: an immutable connection for bundled databases, read-write for the app's own. |
| `FSRS`, `CardState`, `DayCount` | The FSRS-6 spaced-repetition scheduler (open-spaced-repetition's published formulas) and a card's scheduling state. Decks, planners and study screens stay in each app. |
| `StudyProgress` | How far along a set of items is: **started** (any card answered) and **solid** (every card's stability at least 21 days, `CardState.solidStability`), with percentages that never round a start down to 0% or an unfinished set up to 100%. Every app measures progress the same way. |
| `CourseProgress`, `StudyQueue`, `Pace` | A course app's progress in one SQLite file (units read, cards and their schedules, quiz attempts, today's counts), keyed by the course's unit ids and order; the queue that picks the next card (due first, then new cards in course order, the day's new cards shared among decks by weight); and the pace that sets the daily limits. Each app declares its decks and paces. A Latin Tutor `progress.db` from before StudyCore is migrated on first open. |
| `LexiconReader` | Reads a `lexicon.db` as the apps' pipelines write it. `resolve(lemmaKey:)` returns the entries and short definitions, precomputed per lemma. `readings(formKey:)` returns a word form's possible lemmas, if the file has a `form` table. Dictionary ids are strings; each app maps them to its own type. |
| `EntryWebView` | Renders dictionary HTML in WebKit, with a configurable stylesheet. Fonts load from the app bundle. |
| `ParseFormatter` | Readable grammar from AGDT postags, Coptic SCRIPTORIUM tags and Morpheus feature strings ("fem gen sg" → "feminine · genitive · singular", or "gen. sing."). |
| `LatinText` | Latin lookup keys (case, macrons, æ/œ, i/j, u/v ignored) and answer normalisation, identical to the Python pipelines'. |
| `GreekText` | Greek keys, identical to the pipelines' `greek.py`. `lexKey` is the lookup key: accents kept, grave → acute, macrons and elision dropped. `bare` has no diacritics. `answerKey` is for grading typed Greek: macrons, case and punctuation are ignored, and accents, breathings and iota subscripts count. `words` tokenises. |

## Using it

Add the package to an Xcode project: by local path during development, or by URL once published.

```
swift test        # macOS: FSRS against its Python twin, StudyProgress, CourseProgress (with the Latin Tutor migration), StudyQueue, LatinText and GreekText against the pipelines, LexiconReader, ParseFormatter
```

The fixtures in `Tests/StudyCoreTests/Fixtures` come from the Python originals. To regenerate them:

```
python3 Tests/make_fixtures.py ../latin-tutor/pipeline ../ancient-languages/pipeline ../greek-tutor/pipeline/scripts
```

The lexicon fixture is synthetic: no dictionary text is included.

## Licence

MIT (see LICENSE). The code comes from Ancient Languages.
