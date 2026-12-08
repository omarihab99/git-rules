// Tiny bilingual module, just enough code to give CI something real to test.
const messages = {
  en: (name) => `Hello, ${name}! omar`,
  ar: (name) => `مرحباً، ${name}!`,
};

function greet(name, lang = 'en') {
  if (!name || typeof name !== 'string') throw new TypeError('name must be a non-empty string');
  const format = messages[lang];
  if (!format) throw new RangeError(`unsupported language: ${lang}`);
  return format(name.trim());
}

function direction(lang) {
  return lang === 'ar' ? 'rtl' : 'ltr';
}

module.exports = { greet, direction };
// touched 1796759224
