# Translating Voidline

The shell is written in English. Every text on screen goes through
`Lang.t("English text")`, which looks the text up in the table of the language
in use. A text that is missing from the table is shown in English, so a
half-finished translation works and nothing breaks.

## Add a language

1. Copy `shell/core/lang/de.js` to `shell/core/lang/<code>.js`, where `<code>`
   is the two-letter language code (`fr`, `es`, `pl`, ...).
2. Replace the German side of every line with your language. Keep the English
   side exactly as it is: it is the key.
3. Register the file in `shell/core/Lang.qml`:
   ```qml
   import "lang/fr.js" as Fr
   ...
   readonly property var languages: [
       { value: "en", label: "English" },
       { value: "de", label: "Deutsch" },
       { value: "fr", label: "Français" }
   ]
   readonly property var tables: ({ de: De.words, fr: Fr.words })
   ```
4. Install your copy (`./install.sh`) and pick the language in
   Settings → Users & region → Language of Voidline. It changes at once.

## Rules of the table

```js
"Printers": "Drucker",
"%1 was added.": "%1 wurde hinzugefügt.",
"Windows##wm": "Fenster",
" on ": " auf ",
```

- **`%1`, `%2`** are values put in by the shell (a name, a number). Keep them,
  in whatever place your language needs them.
- **`##something`** tells two meanings of the same English word apart
  ("Windows" the style and "Windows" as in app windows). It is never shown;
  translate only the part before it.
- **Leading and trailing spaces** matter: such texts are put together from
  pieces. Keep them.
- **Search words** (the long lines of lowercase words) are what the Settings
  search finds. Keep the English words and add yours, so both work.
- Quotes inside a text: use the typographic ones of your language (`„…“`,
  `«…»`), not `"`.

## Finding texts that are not translated yet

Every `Lang.t("...")` in `shell/` is a text. This lists the ones your table
does not have yet (run from the repository root, with Node installed):

```bash
node -e '
const fs = require("fs"), path = require("path");
const code = process.argv[1];
const src = fs.readFileSync(`shell/core/lang/${code}.js`, "utf8").replace(".pragma library", "");
const words = new Function(src + "; return words")();
const seen = new Set();
(function walk(d) { for (const f of fs.readdirSync(d)) { const p = path.join(d, f);
  if (fs.statSync(p).isDirectory()) walk(p);
  else if (p.endsWith(".qml")) for (const m of fs.readFileSync(p, "utf8").matchAll(/Lang\.t\("((?:[^"\\]|\\.)*)"/g)) seen.add(m[1].replace(/\\"/g, "\""));
} })("shell");
for (const t of seen) if (!(t in words)) console.log(JSON.stringify(t));
' de
```

Replace `de` at the end with your code.

## Send it in

Open a pull request with your file and the two lines in `Lang.qml`. Partial
translations are welcome; say in the pull request how far you got.
