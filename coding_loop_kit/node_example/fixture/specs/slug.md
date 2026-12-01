# Spec: slugify

## Goal
`slugify(title)` in `src/slug.js` turns a page title into the part of a URL that names the page.

## Acceptance criteria
1. `slugify("Hello World")` returns `"hello-world"`.
2. Letters are lowercased and digits are kept: `"Release 2 Notes"` gives `"release-2-notes"`.
3. Every run of characters other than a to z and 0 to 9 becomes one hyphen:
   `"a  --  b__c"` gives `"a-b-c"` and `"Rock & Roll!"` gives `"rock-roll"`.
4. The slug never starts or ends with a hyphen: `"  -Draft-  "` gives `"draft"`.
5. Only ASCII letters and digits are kept: `"Café 9"` gives `"caf-9"`.
6. General rule: for words made of a to z and 0 to 9, joined by any separators,
   the slug is the lowercased words joined by single hyphens.
7. A title with no letter or digit throws a `RangeError`: `""`, `"   "`, `"!!!"`, `"---"`.
8. A value that is not a string throws a `TypeError`: `42`, `null`, `undefined`, `["a"]`.

## Constraints
- No dependencies. CommonJS: `module.exports = { slugify }`.
- Do not change `package.json` or anything under `tests/acceptance/`.
