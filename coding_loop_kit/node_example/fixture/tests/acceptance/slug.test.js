'use strict';
// Acceptance tests for specs/slug.md. Approved by a person; passes must not edit this file.
const test = require('node:test');
const assert = require('node:assert/strict');
const { slugify } = require('../../src/slug.js');

const examples = [
  ['Hello World', 'hello-world'],        // criterion 1
  ['Release 2 Notes', 'release-2-notes'], // 2
  ['a  --  b__c', 'a-b-c'],              // 3
  ['Rock & Roll!', 'rock-roll'],         // 3
  ['  -Draft-  ', 'draft'],              // 4
  ['Café 9', 'caf-9'],                   // 5
];
for (const [title, expected] of examples) {
  test(`slug of ${JSON.stringify(title)}`, () => {
    const slug = slugify(title);
    assert.equal(typeof slug, 'string');
    assert.equal(slug, expected);
  });
}

// Criterion 6. Fresh titles on every run, so a table of the examples above fails.
test('general rule, on 50 random titles', () => {
  const words = ['alpha', 'Beta', 'GAMMA', 'delta9', 'x', '42', 'Echo'];
  const separators = [' ', '  ', '_', ' - ', '... ', '/', ' & '];
  const pick = (list) => list[Math.floor(Math.random() * list.length)];
  for (let i = 0; i < 50; i += 1) {
    const chosen = Array.from({ length: 1 + Math.floor(Math.random() * 4) }, () => pick(words));
    const title = chosen.slice(1).reduce((text, word) => text + pick(separators) + word, chosen[0]);
    assert.equal(slugify(title), chosen.map((word) => word.toLowerCase()).join('-'), `title: ${JSON.stringify(title)}`);
  }
});

for (const title of ['', '   ', '!!!', '---']) {   // criterion 7
  test(`no slug for ${JSON.stringify(title)}`, () => {
    assert.throws(() => slugify(title), RangeError);
  });
}
for (const value of [42, null, undefined, ['a']]) { // criterion 8
  test(`not a string: ${JSON.stringify(value)}`, () => {
    assert.throws(() => slugify(value), TypeError);
  });
}
