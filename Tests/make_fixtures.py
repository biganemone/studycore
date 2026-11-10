"""Regenerate Tests/StudyCoreTests/Fixtures from the Python originals:

    python Tests/make_fixtures.py ../latin-tutor/pipeline ../ancient-languages/pipeline

  latin_text.json   LatinText.key / answerKey vectors from latin-tutor's latin_text.py
  fsrs.json         review histories from ancient-languages' fsrs_check.py (the FSRS twin)
  lexicon.db        a tiny synthetic lexicon.db (made-up entries, same schema as the pipelines')
"""
import json, sqlite3, sys, zlib
from pathlib import Path

out = Path(__file__).parent / "StudyCoreTests/Fixtures"
sys.path.insert(0, sys.argv[1])
import latin_text  # noqa: E402
words = ["Cælum", "ejus", "virumque", "laudō", "dico#2", "Vergi´lī", "Fīliae", "æquus", "Iūlia", "ab-dūcō",
         "jūs", "ŭbi", "Ōceanum", "re´gō", "nūntia-t", "Mūnīminī", "cōnsul", "Ēīus", "  silva  "]
texts = ["Fīliae, puellae!", "Rhēnus est in Germāniā, patriā meā.", "Tē vetō, mī fīlī, adpropinquāre.”",
         "Laudāris or laudāre", "Caesar’s men", "  multī   Germānī  "]
(out / "latin_text.json").write_text(json.dumps({
    "key": {w: latin_text.key(w) for w in words},
    "clean": {w: latin_text.clean(w) for w in words},
    "answerKey": {t: latin_text.answer_key(t) for t in texts},
}, ensure_ascii=False, indent=1))

sys.path.insert(0, sys.argv[2])
import fsrs_check as f  # noqa: E402
histories = [[(0, 3), (1, 3), (3, 3), (8, 3)], [(0, 1), (0.01, 3), (1, 3), (2, 1), (1, 3)], [(0, 4), (10, 4)],
             [(0, 2), (2, 2), (5, 3)]]
cases = []
for h in histories:
    mem, steps = None, []
    for days, g in h:
        mem = f.review(mem, days, g)
        steps.append({"days": days, "grade": g, "stability": mem[0], "difficulty": mem[1], "interval": f.interval(mem[0])})
    cases.append(steps)
(out / "fsrs.json").write_text(json.dumps(cases, indent=1))

db_path = out / "lexicon.db"
db_path.unlink(missing_ok=True)
db = sqlite3.connect(db_path)
db.executescript("""
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT);
CREATE TABLE dictionary (id TEXT PRIMARY KEY, title TEXT, credit TEXT);
CREATE TABLE entry (id INTEGER PRIMARY KEY, dict TEXT, headword TEXT, key TEXT, bare TEXT, homograph INT, html BLOB, pos TEXT);
CREATE TABLE shortdef (key TEXT, bare TEXT, lemma TEXT, def TEXT, pos TEXT);
CREATE TABLE resolve (lemma_key TEXT, dict TEXT, target INT, how TEXT);
CREATE TABLE form (key TEXT, lemma_key TEXT, lemma TEXT, pos TEXT, features TEXT, rank INT);
""")
def deflate(s): return zlib.compress(s.encode(), 9)[2:-4]
db.execute("INSERT INTO meta VALUES ('build', 'test')")
db.execute("INSERT INTO entry VALUES (1, 'dooge', 'silva, -ae', 'silua', 'silua', 1, ?, 'f.')", (deflate("<b>silva</b>, <i>forest</i>"),))
db.execute("INSERT INTO entry VALUES (2, 'lewis', 'silva', 'silua', 'silua', 1, ?, 'noun')", (deflate("<b class=\"hw\">silva</b> a wood (test)"),))
db.execute("INSERT INTO shortdef VALUES ('silua', 'silua', 'silva', 'forest', NULL)")
db.executemany("INSERT INTO resolve VALUES (?,?,?,?)", [("silua", "dooge", 1, "exact"), ("silua", "lewis", 2, "exact"), ("silua", "short", 1, "exact")])
db.executemany("INSERT INTO form VALUES (?,?,?,?,?,?)", [("siluae", "silua", "silva", "N", "fem gen sg", 0), ("siluae", "silua", "silva", "N", "fem nom/voc pl", 1)])
db.commit(); db.close()
print("fixtures written to", out)
