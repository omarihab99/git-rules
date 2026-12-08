const test = require('node:test');
const assert = require('node:assert/strict');
const { greet, direction } = require('../src/greet');

test('greets in English by default', () => {
  assert.equal(greet('Omar'), 'Hello, Omar!');
});

test('greets in Arabic', () => {
  assert.equal(greet('عمر', 'ar'), 'مرحباً، عمر!');
});

test('Arabic is right-to-left', () => {
  assert.equal(direction('ar'), 'rtl');
  assert.equal(direction('en'), 'ltr');
});

test('rejects empty names and unknown languages', () => {
  assert.throws(() => greet(''), TypeError);
  assert.throws(() => greet('Omar', 'fr'), RangeError);
});
