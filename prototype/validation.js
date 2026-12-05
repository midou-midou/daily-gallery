/* ==========================================================================
   Exact Registration Validation Engine
   Aligned with specs/002-user-registration/spec.md (FR-002, FR-003)
   and specs/002-user-registration/contracts/validation.md
   ========================================================================== */

(function (global) {
  // Fixed Unicode White_Space set per contracts/validation.md
  const UNICODE_WS_TRIM_RE = /^[\u0009-\u000D\u0020\u0085\u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000]+|[\u0009-\u000D\u0020\u0085\u00A0\u1680\u2000-\u200A\u2028\u2029\u202F\u205F\u3000]+$/g;

  // ASCII email local part allowed chars: A-Z a-z 0-9 . ! # $ % & ' * + - / = ? ^ _ ` { | } ~
  const EMAIL_LOCAL_RE = /^[A-Za-z0-9.!#$%&'*+/=?^_`{|}~]+$/;
  const EMAIL_LABEL_RE = /^[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$/;
  // Control chars Cc (U+0000–U+001F, U+007F–U+009F)
  const CONTROL_CHAR_RE = /[\u0000-\u001F\u007F-\u009F]/;
  // Isolated zero-width / format / bidi / BOM / non-standard spaces in username
  const USERNAME_FORBIDDEN_RE = /[\u0000-\u001F\u007F-\u009F\u0085\u00A0\u1680\u2000-\u200A\u200B\u200E\u200F\u2028-\u202F\u205F\u2060-\u206F\u3000\uFEFF]/;

  const graphemeSegmenter = typeof Intl !== 'undefined' && Intl.Segmenter
    ? new Intl.Segmenter('zh-CN', { granularity: 'grapheme' })
    : null;

  function trimUnicodeWhiteSpace(str) {
    return String(str || '').replace(UNICODE_WS_TRIM_RE, '');
  }

  function splitGraphemes(str) {
    if (!str) return [];
    if (graphemeSegmenter) {
      return Array.from(graphemeSegmenter.segment(str), (s) => s.segment);
    }
    return Array.from(str);
  }

  function utf8ByteLength(str) {
    if (typeof TextEncoder !== 'undefined') {
      return new TextEncoder().encode(str).length;
    }
    return unescape(encodeURIComponent(str)).length;
  }

  function validateEmail(raw) {
    const normalized = trimUnicodeWhiteSpace(raw);
    if (!normalized) {
      return { valid: false, code: 'REQUIRED', message: '请输入邮箱地址', normalized };
    }
    if (/[^\x20-\x7E]/.test(normalized) || /\s/.test(normalized)) {
      return { valid: false, code: 'INVALID_EMAIL', message: '请输入有效邮箱地址', normalized };
    }
    if (normalized.length > 254) {
      return { valid: false, code: 'EMAIL_TOO_LONG', message: '邮箱长度不能超过254个字符', normalized };
    }
    const parts = normalized.split('@');
    if (parts.length !== 2) {
      return { valid: false, code: 'INVALID_EMAIL', message: '请输入有效邮箱地址', normalized };
    }
    const [local, domain] = parts;
    if (
      local.length < 1 || local.length > 64 ||
      local.startsWith('.') || local.endsWith('.') || local.includes('..') ||
      !EMAIL_LOCAL_RE.test(local)
    ) {
      return { valid: false, code: 'INVALID_EMAIL', message: '请输入有效邮箱地址', normalized };
    }
    if (domain.length < 3 || domain.length > 253) {
      return { valid: false, code: 'INVALID_EMAIL', message: '请输入有效邮箱地址', normalized };
    }
    const labels = domain.split('.');
    if (labels.length < 2 || labels.some((l) => !EMAIL_LABEL_RE.test(l))) {
      return { valid: false, code: 'INVALID_EMAIL', message: '请输入有效邮箱地址', normalized };
    }
    return { valid: true, code: null, message: '', normalized: normalized.toLowerCase() };
  }

  function validateUsername(raw) {
    const normalized = trimUnicodeWhiteSpace(raw);
    if (!normalized) {
      return { valid: false, code: 'REQUIRED', message: '请输入用户名', normalized, count: 0 };
    }
    if (USERNAME_FORBIDDEN_RE.test(normalized)) {
      return {
        valid: false,
        code: 'INVALID_USERNAME',
        message: '用户名不能包含换行或控制字符',
        normalized,
        count: splitGraphemes(normalized).length,
      };
    }
    const graphemes = splitGraphemes(normalized);
    // Reject lone ZWJ/ZWNJ/VS16 or standalone combining marks without a visible base character
    const hasIsolatedInvisible = graphemes.some(
      (g) => /^[\u200C\u200D\uFE0E\uFE0F]+$/.test(g) || /^\p{M}+$/u.test(g)
    );
    if (hasIsolatedInvisible) {
      return {
        valid: false,
        code: 'INVALID_USERNAME',
        message: '用户名不能包含换行或控制字符',
        normalized,
        count: graphemes.length,
      };
    }
    if (graphemes.length < 2 || graphemes.length > 30) {
      return {
        valid: false,
        code: 'USERNAME_LENGTH',
        message: '用户名需为2–30个字符',
        normalized,
        count: graphemes.length,
      };
    }
    return { valid: true, code: null, message: '', normalized, count: graphemes.length };
  }

  function validatePassword(raw) {
    // Password MUST NOT be trimmed or normalized
    const value = String(raw ?? '');
    const codePoints = Array.from(value).length;
    const bytes = utf8ByteLength(value);
    if (value.length === 0) {
      return { valid: false, code: 'REQUIRED', message: '请输入密码', codePoints, bytes };
    }
    if (CONTROL_CHAR_RE.test(value)) {
      return { valid: false, code: 'INVALID_PASSWORD', message: '密码不能包含控制字符', codePoints, bytes };
    }
    if (codePoints < 15) {
      return {
        valid: false,
        code: 'PASSWORD_TOO_SHORT',
        message: '密码至少15个字符，且不能超过72个UTF-8字节',
        codePoints,
        bytes,
      };
    }
    if (bytes > 72) {
      return {
        valid: false,
        code: 'PASSWORD_TOO_LONG',
        message: '密码至少15个字符，且不能超过72个UTF-8字节',
        codePoints,
        bytes,
      };
    }
    return { valid: true, code: null, message: '', codePoints, bytes };
  }

  function validateLoginPassword(raw) {
    // FR-009: Login password is checked verbatim; do NOT apply new-password length rules or trim
    const value = String(raw ?? '');
    if (value.length === 0) {
      return { valid: false, code: 'REQUIRED', message: '请输入密码' };
    }
    return { valid: true, code: null, message: '' };
  }

  function validatePasswordConfirmation(rawConfirm, rawPassword) {
    const confirm = String(rawConfirm ?? '');
    const pwd = String(rawPassword ?? '');
    if (confirm.length === 0) {
      return { valid: false, code: 'REQUIRED', message: '请再次输入密码' };
    }
    if (confirm !== pwd) {
      return { valid: false, code: 'PASSWORD_MISMATCH', message: '两次输入的密码不一致' };
    }
    return { valid: true, code: null, message: '' };
  }

  const api = {
    validateEmail,
    validateUsername,
    validatePassword,
    validateLoginPassword,
    validatePasswordConfirmation,
    splitGraphemes,
    utf8ByteLength,
  };

  global.RegistrationValidator = api;
  if (typeof module !== 'undefined' && module.exports) {
    module.exports = api;
  }
})(typeof window !== 'undefined' ? window : globalThis);
