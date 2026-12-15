enum AIAccountAppearance {
    static let source = #"""
// Account WebView only. Keep the original form, validation and submission events.
(() => {
  'use strict';
  const host = location.hostname;
  // The OAuth approval step is separate from Google's email and password forms.
  if (window === top && location.origin === 'https://accounts.google.com' && !window.__rivoApproval &&
      /^\/(?:signin\/oauth|o\/oauth2|v3\/signin\/oauth)/.test(location.pathname)) {
    window.__rivoApproval = true;
    const theme = window.__rivoWebTheme;
    const apply = () => {
      const main = document.querySelector('main:has(#headingText)');
      if (!main || main.querySelector('input:not([type=hidden])') || document.querySelector('#rivo-approval')) return;
      const s = document.createElement('style');
      s.id = 'rivo-approval';
      s.textContent = `
        html,body,body div:has(main),main {background:${theme.bg}!important;color:${theme.text}!important}
        body {display:flex!important;flex-direction:column!important;justify-content:safe center!important;min-height:100dvh!important}
        body div:has(main) {width:100%!important;min-width:0!important;max-width:640px!important;margin-inline:auto!important;box-sizing:border-box!important}
        main {display:flex!important;flex-direction:column!important;gap:20px!important;max-width:560px!important;margin:auto!important;padding:24px!important}
        main > div {width:100%!important;max-width:none!important;flex-basis:auto!important;padding:0!important;margin:0!important}
        main :is(h1,p,span,div) {color:inherit!important;overflow-wrap:anywhere}
        main #headingText {font-size:28px!important;line-height:1.4!important}
        main [role=link], main [role=button]:has(img), main button:has(img) {background:${theme.surface}!important;color:${theme.text}!important;max-width:100%!important}
        main a, main a * {color:${theme.link}!important}
        main button {min-height:56px!important;min-width:112px!important;font-size:20px!important;background:${theme.surface}!important;color:${theme.text}!important;border:1px solid ${theme.edge}!important}
        main :focus-visible {outline:3px solid ${theme.link}!important}
        footer {display:none!important}
      `;
      document.documentElement.appendChild(s);
    };
    new MutationObserver(apply).observe(document,{subtree:true,childList:true}); apply();
    return;
  }
  if (window !== top || location.protocol !== 'https:' || !['claude.ai','chatgpt.com','auth.openai.com','auth0.openai.com'].includes(host) || window.__rivoAccountStyle) return;
  window.__rivoAccountStyle = true;
  const p = window.__rivoWebTheme;
  if (host === 'auth.openai.com' || host === 'auth0.openai.com') {
    let loginStyle, loginConfig = {enabled:true,palette:'dark'};
    const mountLogin = () => {
      if (!document.documentElement) return;
      const known = !!document.querySelector('form input:is([type="email"],[type="password"],[autocomplete="username"],[autocomplete="one-time-code"])');
      document.documentElement.toggleAttribute('data-rivo-ai-login', loginConfig.enabled && known);
      const codeStage = location.pathname === '/email-verification' && !!document.querySelector('form input[autocomplete="one-time-code"]');
      document.documentElement.toggleAttribute('data-rivo-ai-code-stage', loginConfig.enabled && codeStage);
      if (!known || !loginConfig.enabled) { loginStyle?.remove(); loginStyle = null; return; }
      if (!loginStyle) { loginStyle = document.createElement('style'); document.documentElement.appendChild(loginStyle); }
      const p = !window.__rivoWebTheme?.custom && loginConfig.palette === 'light' ? {bg:'#FFFFFF',surface:'#F0F2F5',text:'#283546',edge:'#536176',link:'#704000'} : window.__rivoWebTheme;
      if (!p) return;
      const scale = document.documentElement.currentCSSZoom || parseFloat(getComputedStyle(document.documentElement).zoom) || 1;
      const availableHeight = Math.floor((window.visualViewport?.height || innerHeight) / scale);
      const css = `html[data-rivo-ai-login],html[data-rivo-ai-login] body {background:${p.bg}!important;color:${p.text}!important;}
        html[data-rivo-ai-login] :is(main,#root,#auth0-lock-container) {background:transparent!important;}
        html[data-rivo-ai-login] form {box-sizing:border-box!important;width:100%!important;max-width:560px!important;margin-inline:auto!important;padding:24px!important;}
        html[data-rivo-ai-login] :is(h1,h2) {font-size:30px!important;line-height:1.5!important;}
        html[data-rivo-ai-login] form :is(label,p,a) {font-size:20px!important;line-height:1.7!important;}
        html[data-rivo-ai-login] form input:not([type="checkbox"]):not([type="radio"]) {box-sizing:border-box!important;min-height:64px!important;width:100%!important;font-size:24px!important;background:${p.surface}!important;color:${p.text}!important;}
        html[data-rivo-ai-login] form button {min-height:56px!important;font-size:22px!important;white-space:normal!important;}
        html[data-rivo-ai-login] form button[type="submit"] {width:100%!important;background:${p.custom ? p.text : '#CCE7D3'}!important;color:${p.custom ? p.bg : '#14271E'}!important;-webkit-text-fill-color:${p.custom ? p.bg : '#14271E'}!important;border-radius:14px!important;}
        html[data-rivo-ai-login] form :is(input,button,a):focus-visible {outline:3px solid ${p.link}!important;outline-offset:4px!important;}
        html[data-rivo-ai-code-stage] div:has(> div > fieldset input[autocomplete="one-time-code"]) {
          display:flex!important; align-items:center!important; justify-content:safe center!important;
          box-sizing:border-box!important; min-height:${availableHeight}px!important; height:auto!important; padding:24px 18px!important;
          background:${p.bg}!important;
        }
        html[data-rivo-ai-code-stage] div:has(> fieldset input[autocomplete="one-time-code"]) {
          width:100%!important; max-width:560px!important; min-width:0!important; margin-inline:auto!important;
        }
        html[data-rivo-ai-code-stage] form:has(input[autocomplete="one-time-code"]) {padding:16px 0 0!important;}
        html[data-rivo-ai-code-stage] :is(h1,h2) {font-size:clamp(24px,4.5vw,32px)!important;line-height:1.35!important;text-wrap:balance;}
        html[data-rivo-ai-code-stage] div:has(> input[autocomplete="one-time-code"]) {
          display:flex!important; flex-direction:column!important; align-items:stretch!important; gap:6px!important;
          height:auto!important; border:0!important; box-shadow:none!important; background:transparent!important;
        }
        html[data-rivo-ai-code-stage] div:has(> input[autocomplete="one-time-code"]) > label {
          position:static!important; inset:auto!important; height:auto!important; padding:0!important;
          margin:0!important; transform:none!important; translate:none!important; pointer-events:auto!important;
          font-size:16px!important; line-height:1.4!important; color:${p.text}!important; -webkit-text-fill-color:${p.text}!important;
        }
        html[data-rivo-ai-code-stage] input[autocomplete="one-time-code"] {
          box-sizing:border-box!important; width:100%!important; border:1px solid ${p.edge}!important;
          border-radius:14px!important; padding:10px 14px!important; caret-color:${p.link}!important;
          -webkit-text-fill-color:${p.text}!important; scroll-margin-block:12px;
        }
        html[data-rivo-ai-code-stage] input[autocomplete="one-time-code"]::placeholder {opacity:0!important;}
        html[data-rivo-ai-code-stage] input[autocomplete="one-time-code"]:focus-visible {outline-offset:-3px!important;}
        html[data-rivo-ai-code-stage] button[name="intent"][value="resend"] {
          background:${p.surface}!important; border:1px solid ${p.edge}!important;
          color:${p.text}!important; -webkit-text-fill-color:${p.text}!important;
        }`;
      if (loginStyle.textContent !== css) loginStyle.textContent = css;
    };
    new MutationObserver(mountLogin).observe(document,{subtree:true,childList:true});
    mountLogin();
    return;
  }
  const visible = node => !!node?.getClientRects().length && getComputedStyle(node).visibility !== 'hidden';
  const label = node => (node.getAttribute('aria-label') || node.innerText || node.title || '').trim();
  const mark = (node,attr,value='') => { if (node.getAttribute(attr) !== value) node.setAttribute(attr,value); };
  const unmark = (node,attr) => node.removeAttribute(attr);
  const lang = navigator.language.slice(0,2);
  const text = () => ({authEmail:lang==='ko'?'이메일':lang==='ja'?'メール':'Email',authPhone:lang==='ko'?'전화번호':lang==='ja'?'電話番号':'Phone'});
  let authMethodRow, activeAuthDialog;
  function styleAuthMethodRow(dialog, sheet) {
    const actions = [...sheet.querySelectorAll('[data-rivo-auth-action="method"]')].filter(visible);
    const phoneMode = visible(sheet.querySelector('#mobile-auth-phone'));
    const cards = [
      [actions.find(node => /Google/i.test(label(node))), 'Google'],
      [actions.find(node => /Apple/i.test(label(node))), 'Apple'],
      [actions.find(node => node.querySelector('svg use[href$="#lightweight-auth-phone"],svg use[href$="#lightweight-auth-email"]')),
        phoneMode ? text().authEmail : text().authPhone],
    ];
    const row = cards[0][0]?.parentElement;
    const matched = row && cards.every(([node]) => node?.parentElement === row && node.childElementCount === 1 && node.firstElementChild.matches('span:has(svg,img)') &&
      ![...node.childNodes].some(child => child.nodeType === Node.TEXT_NODE && child.textContent.trim()));
    if (authMethodRow && authMethodRow !== (matched ? row : null)) {
      unmark(authMethodRow, 'data-rivo-auth-method-row');
      for (const node of authMethodRow.querySelectorAll('[data-rivo-auth-short]')) {
        unmark(node, 'data-rivo-auth-short');
        unmark(node, 'aria-label');
      }
      authMethodRow = null;
    }
    if (!matched) { unmark(dialog, 'aria-describedby'); return; }
    authMethodRow = row;
    mark(row, 'data-rivo-auth-method-row');
    mark(dialog, 'aria-describedby', '');
    for (const [node, shortName] of cards) {
      const originalName = node.textContent?.trim() || label(node);
      mark(node, 'aria-label', originalName);
      mark(node, 'data-rivo-auth-short', shortName);
    }
  }
  function styleAuthDialog() {
    const dialog = document.querySelector('#mobile-auth-dialog[open]');
    const sheet = dialog?.querySelector(':scope > div > div > section');
    if (!sheet) { activeAuthDialog = null; return; }
    if (activeAuthDialog !== dialog) {
      activeAuthDialog = dialog;
      requestAnimationFrame(() => {
        if (activeAuthDialog !== dialog || !dialog.open) return;
        const focused = document.activeElement;
        if (sheet.contains(focused) && focused.matches('input,textarea,[contenteditable="true"],iframe')) return;
        const title = sheet.querySelector('#mobile-auth-title,h1,h2,[role="heading"]');
        if (title) {
          mark(title, 'tabindex', '-1');
          title.focus({preventScroll:true});
        }
        dialog.scrollTop = 0;
      });
    }
    for (const [attr, kind] of [['aria-labelledby', 'title'], ['aria-describedby', 'description']]) {
      for (const id of dialog.getAttribute(attr)?.split(/\s+/) || []) {
        const node = document.getElementById(id);
        if (sheet.contains(node)) mark(node, 'data-rivo-auth-copy', kind);
      }
    }
    for (const button of sheet.querySelectorAll('button,[role="button"],a[href]')) {
      const name = label(button);
      if (/^(?:닫기|Close|閉じる)$/i.test(name)) mark(button, 'data-rivo-auth-action', 'close');
      else if (/국가 코드|country code|国番号/i.test(name)) mark(button, 'data-rivo-auth-action', 'dial-code');
      else if (button.matches('button[type="submit"]') || (button.closest('form') &&
        !button.querySelector('svg use[href$="#lightweight-auth-phone"],svg use[href$="#lightweight-auth-email"]') &&
        /^(?:휴대 전화 번호로 계속하기|Continue with (?:a )?phone(?: number)?|電話番号で続ける)$/i.test(name)))
        mark(button, 'data-rivo-auth-action', 'continue');
      else if (/Google|Apple|Microsoft|이메일|e-?mail|メール|전화\s*번호|phone|電話番号/i.test(name))
        mark(button, 'data-rivo-auth-action', 'method');
      else if (/^(?:계속|다음|로그인|Continue|Next|Log in|Sign in|続ける|次へ|ログイン)$/i.test(name))
        mark(button, 'data-rivo-auth-action', 'continue');
      else unmark(button, 'data-rivo-auth-action');
    }
    styleAuthMethodRow(dialog, sheet);
  }
  const style = document.createElement('style');
  const claude = 'html[data-rivo-claude-login]';
  const {bg,surface,text:ink,edge} = p;
  const auth = '#mobile-auth-dialog[open]', authSheet = auth + ' > div > div > section';
  style.textContent = `
        ${claude},${claude} body,${claude} body > div,${claude} .cds-root,${claude} .root,
        ${claude} div:has(> main) { background:${bg}!important; color:${ink}!important; }
        ${claude} nav.fixed:has(a[href="/"]),
        ${claude} a[href="/"]:not(main *):has(> svg[aria-label="Claude"]) { display:none!important; }
        ${claude} div:has(> div > main) > div:empty[class*="h-[4.5rem]"] { display:none!important; }
        ${claude} main { min-width:0!important; padding-bottom:0!important; }
        ${claude} main > div:has(> :is(#features,#pricing,#faq)),
        ${claude} footer.cds-root:has(a[href]),
        ${claude} claude-sign-in .si-or { display:none!important; }
        ${claude} main div:has(claude-sign-in) {
          display:flex!important; flex-direction:column!important; align-items:center!important; justify-content:start!important;
          width:100%!important; max-width:100%!important; min-width:0!important; height:auto!important; min-height:0!important;
          padding-block:0!important; box-sizing:border-box!important; background:transparent!important;
        }
        ${claude} main > div:has(claude-sign-in) {
          min-height:100dvh!important; justify-content:safe center!important; padding:16px 0!important;
        }
        ${claude} main div:has(> claude-sign-in) { padding:20px 18px!important; gap:12px!important; }
        ${claude} main div:has(> claude-sign-in) > :is(h1,p):not([data-rivo-claude-title]) { display:none!important; }
        ${claude} [data-rivo-claude-title] {
          font:700 clamp(22px,4.5vw,30px)/1.4 system-ui,sans-serif!important; margin:0!important;
          text-align:center!important; color:${ink}!important; -webkit-text-fill-color:${ink}!important;
        }
        ${claude} claude-sign-in,${claude} .si-card { min-width:0; }
        ${claude} claude-sign-in {
          display:block!important; width:100%!important; max-width:560px!important; margin-inline:auto!important;
        }
        ${claude} claude-sign-in .si-card { background:transparent!important; border:0!important; box-shadow:none!important; padding:0!important; margin-top:0!important; }
        ${claude} claude-sign-in .si-steps { padding-block:0!important; margin-block:0!important; }
        ${claude} claude-sign-in .si-social button,
        ${claude} claude-sign-in #signin :is(button,input:not([type="hidden"])) {
          box-sizing:border-box!important; width:100%!important; min-height:52px!important;
          border:1px solid ${edge}!important; border-radius:14px!important;
          background:${surface}!important; color:${ink}!important; -webkit-text-fill-color:${ink}!important;
          font-size:clamp(16px,3.5vw,21px)!important; white-space:normal!important; line-height:1.4!important;
        }
        ${claude} .si-social:has([data-testid="login-with-google"]):has([data-testid="login-with-apple"]) {
          display:grid!important; grid-template-columns:repeat(2,minmax(0,1fr))!important; gap:10px!important;
        }
        ${claude} .si-social > div:not(:has(> cds-button)) { grid-column:1/-1; }
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]) {
          display:flex!important; justify-content:center!important; gap:8px!important; padding-inline:6px!important;
          min-height:56px!important; font-size:clamp(14px,3.5vw,19px)!important; font-weight:600!important;
        }
        ${claude} .si-social button[data-testid="login-with-google"] {
          background-color:${surface}!important;
          background-image:linear-gradient(90deg,${p.custom ? p.text+'12' : 'rgba(66,133,244,.30)'},transparent 78%)!important;
        }
        ${claude} .si-social button[data-testid="login-with-apple"] {
          background-color:${surface}!important;
          background-image:linear-gradient(90deg,${p.custom ? p.text+'12' : 'rgba(217,224,225,.23)'},transparent 78%)!important;
        }
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]) > span:has(> svg) {
          display:flex!important; align-items:center!important; width:auto!important; gap:0!important;
          font-size:0!important; line-height:0!important;
        }
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]) svg {
          flex:none!important; width:24px!important; height:24px!important;
        }
        ${claude} .si-social button[data-testid="login-with-google"]::after { content:'Google'; }
        ${claude} .si-social button[data-testid="login-with-apple"]::after { content:'Apple'; }
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]) > span[aria-hidden="true"] span,
        ${claude} #signin button[type="submit"]:not(:disabled) > span[aria-hidden="true"] span {
          background:transparent!important;
        }
        ${claude} #signin button[type="submit"]:not(:disabled) > span:not([aria-hidden="true"]) * {
          color:${p.custom ? p.bg : '#14271E'}!important; -webkit-text-fill-color:${p.custom ? p.bg : '#14271E'}!important;
        }
        ${claude} claude-sign-in #signin button[type="submit"]:not(:disabled) {
          background:${p.custom ? p.text : '#CCE7D3'}!important; color:${p.custom ? p.bg : '#14271E'}!important; -webkit-text-fill-color:${p.custom ? p.bg : '#14271E'}!important;
        }
        ${claude} claude-sign-in #signin input::placeholder { color:${ink}!important; opacity:.82!important; }

        ${claude} claude-sign-in :is(input,button,a[href]):focus-visible {
          outline:3px solid ${edge}!important; outline-offset:2px!important;
        }
        ${claude} { -webkit-text-size-adjust:100%!important; }
        ${claude} :is(body,body *):has(claude-sign-in) {
          transform:none!important;filter:none!important;contain:none!important;perspective:none!important;
          clip-path:none!important;overflow:visible!important;will-change:auto!important;
        }
        ${claude} main div:has(> claude-sign-in) {
          position:fixed!important; inset:0!important; width:100%!important; height:var(--rivo-ai-viewport-height,100dvh)!important;
          overflow:auto!important; justify-content:safe center!important; background:${bg}!important; z-index:99999!important;
        }
        ${claude} main div:has(> claude-sign-in) > :not(claude-sign-in,[data-rivo-claude-title],[role=alert],[role=dialog],iframe) {display:none!important}
        ${claude} [role="region"]:has(> [data-testid="consent-banner"]),
        ${claude} footer, ${claude} main > :not(:has(claude-sign-in),claude-sign-in,[role=dialog],[role=alert]) {display:none!important}
        ${claude} main div:has(> claude-sign-in) > * {flex-shrink:0!important}
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]),
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]) *:not(svg,svg *) {
          font-size:0!important;line-height:0!important;
        }
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"])::after {
          display:block!important;font:600 20px/1.4 system-ui!important;position:static!important;align-self:center!important;
        }
        ${claude} .si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"]) span:has(svg) {
          position:static!important;inset:auto!important;transform:none!important;max-width:28px!important;
        }
        ${claude} .si-social {margin-bottom:12px!important}
        ${claude} #signin input {margin-bottom:8px!important}
        ${claude} main > div:has(claude-sign-in) {justify-content:safe center!important}
        ${claude} main :is(input,button) {scroll-margin-block:20px}
      ${auth}::backdrop { background:transparent!important; }
      ${auth} {
        position:fixed!important; inset:0 auto auto 0!important; display:flex!important; flex-direction:column!important;
        margin:0!important; border:0!important; border-radius:0!important; box-shadow:none!important;
        width:var(--rivo-ai-viewport-width,100vw)!important; max-width:none!important;
        height:var(--rivo-ai-viewport-height,100dvh)!important; max-height:var(--rivo-ai-viewport-height,100dvh)!important;
        min-height:0!important; box-sizing:border-box!important; transform:none!important;
        padding:24px 18px!important; overflow:auto!important; overscroll-behavior:contain;
        background:${p.bg}!important;
        color:${p.text}!important; scroll-padding-block:16px!important;
      }
      /* Flatten the known mobile sheet wrappers without moving inputs or forms. */
      ${auth} > div:has(> div > section), ${auth} > div > div:has(> section), ${authSheet}, ${authSheet} > div:has(header) {
        position:relative!important; inset:auto!important; min-height:0!important; height:auto!important; max-height:none!important;
        min-width:0!important; width:100%!important; max-width:none!important;
        transform:none!important; translate:none!important; overflow:visible!important; flex:none!important;
        box-sizing:border-box!important; padding:0!important; background:transparent!important; box-shadow:none!important; border:0!important;
      }
      ${auth} > div:has(> div > section) { margin-block:auto!important; }
      ${auth} > div > div:has(> section) > form[method="dialog"] {
        position:absolute!important; inset:0!important; width:100%!important; height:100%!important; min-height:0!important;
        margin:0!important; overflow:hidden!important; background:transparent!important;
      }
      ${authSheet} div:has(> #mobile-auth-title) { gap:8px!important; padding-block-end:20px!important; }
      ${authSheet} > div:has(header) > div:first-child:empty { display:none!important; }
      ${authSheet} #mobile-auth-title { margin:0!important; padding-inline:12px!important; }
      ${authSheet} #mobile-auth-description { margin:0!important; }
      ${authSheet} {
        z-index:1!important; max-width:560px!important; margin:0 auto!important;
        padding-block:36px 8px!important; font-family:system-ui,-apple-system,sans-serif!important; color:${p.text}!important;
      }
      ${authSheet} :is(h1,h2,[role="heading"],[data-rivo-auth-copy="title"]) {
        font-size:clamp(22px,4vw,28px)!important; line-height:1.35!important;
        font-weight:700!important; text-align:center!important; word-break:keep-all!important; overflow-wrap:anywhere;
      }
      ${authSheet} :is(p,[data-rivo-auth-copy="description"]) {
        font-size:clamp(16px,3.5vw,19px)!important; line-height:1.55!important; word-break:keep-all!important; overflow-wrap:anywhere;
      }
      ${authSheet} :is([data-rivo-auth-action="method"],[data-rivo-auth-action="continue"],input:not([type="hidden"]):not([type="checkbox"]):not([type="radio"])) {
        width:100%!important; max-width:100%!important; min-height:56px!important; min-width:0!important;
        box-sizing:border-box!important; white-space:normal!important; overflow-wrap:anywhere;
        border:1px solid ${p.edge}!important; border-radius:14px!important;
        padding:10px 14px!important; font-size:clamp(16px,4vw,22px)!important; line-height:1.35!important;
        background:${p.surface}!important; color:${p.text}!important; -webkit-text-fill-color:${p.text}!important;
        scroll-margin-block:16px!important;
      }
      ${authSheet}:has([data-rivo-auth-method-row]) #mobile-auth-description { display:none!important; }
      ${authSheet} [data-rivo-auth-method-row] {
        display:grid!important; grid-template-columns:repeat(3,minmax(0,1fr))!important;
        gap:8px!important; width:100%!important; align-items:stretch!important; margin-top:8px!important;
      }
      ${authSheet} [data-rivo-auth-method-row] > :not([data-rivo-auth-short]) { grid-column:1/-1; }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-action="method"][data-rivo-auth-short] {
        grid-row:1; grid-column:var(--rivo-auth-method-column);
        display:flex!important; flex-direction:column!important; align-items:center!important; justify-content:center!important;
        gap:4px!important; text-align:center!important; padding-inline:4px!important;
        font-size:clamp(14px,3.5vw,18px)!important; font-weight:600!important; text-decoration:none!important;
      }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short="Google"] { --rivo-auth-method-column:1; }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short="Apple"] { --rivo-auth-method-column:2; }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short]:not([data-rivo-auth-short="Google"]):not([data-rivo-auth-short="Apple"]) { --rivo-auth-method-column:3; }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short] > span {
        display:flex!important; align-items:center!important; justify-content:center!important; margin:0!important;
      }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short] > span > :not(:has(svg,img)) { display:none!important; }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short] :is(svg,img) {
        width:20px!important; height:20px!important; flex:none!important;
      }
      ${authSheet} [data-rivo-auth-method-row] > [data-rivo-auth-short]::after {
        content:attr(data-rivo-auth-short); white-space:nowrap!important; font-size:clamp(14px,3vw,18px)!important;
      }
      ${authSheet} [data-rivo-auth-action="continue"] {
        background:${p.custom ? p.text : '#CCE7D3'}!important; border-color:${p.custom ? p.text : '#CCE7D3'}!important; color:${p.custom ? p.bg : '#14271E'}!important; -webkit-text-fill-color:${p.custom ? p.bg : '#14271E'}!important;
        font-weight:700!important;
      }
      ${authSheet} [data-rivo-auth-action="dial-code"] {
        min-height:56px!important; width:100%!important; padding-inline:14px!important; font-size:18px!important;
      }
      ${authSheet} [data-rivo-auth-action="close"] { display:none!important; }
      ${authSheet} :is(button,input,a[href]):focus-visible { outline:3px solid ${p.link}!important; outline-offset:-3px!important; }
      ${auth}::backdrop {background:${p.bg}!important}
  `;
  let opened = false;
  function update() {
    const root = document.documentElement;
    if (!root) return;
    if (!style.isConnected) root.appendChild(style);
    const h = Math.floor(window.visualViewport?.height || innerHeight);
    if (h > 0) root.style.setProperty('--rivo-ai-viewport-height', h+'px');
    if (host === 'claude.ai') {
      const signIn = document.querySelector('main claude-sign-in:has(#signin input#email)');
      root.toggleAttribute('data-rivo-claude-login', !!signIn);
      for (const el of document.querySelectorAll('[data-rivo-unrelated]')) {
        if (!signIn || el.contains(signIn)) { el.inert = false; el.removeAttribute('data-rivo-unrelated'); }
      }
      const current = document.querySelector('[data-rivo-claude-title]');
      if (!signIn) { current?.remove(); return; }
      for (const el of document.querySelectorAll('footer,main > div:has(> :is(#features,#pricing,#faq))')) {
        if (!el.inert && !el.contains(signIn)) { el.inert = true; el.setAttribute('data-rivo-unrelated',''); }
      }
      if (!current) {
        const title = document.createElement('h1');
        title.setAttribute('data-rivo-claude-title','');
        title.textContent = lang === 'ko' ? 'Claude 로그인' : lang === 'ja' ? 'Claudeにログイン' : 'Sign in to Claude';
        signIn.before(title);
      }
      for (const b of signIn.querySelectorAll('.si-social button')) {
        if (!b.hasAttribute('aria-label') && b.textContent.trim()) b.setAttribute('aria-label',b.textContent.trim());
      }
      return;
    }
    styleAuthDialog();
    if (activeAuthDialog) opened = true;
    if (!opened && document.readyState === 'complete' && location.pathname === '/' && !document.querySelector('dialog[open],[aria-modal=true]')) {
      const button = [...document.querySelectorAll('button,a[href]')].find(n => visible(n) &&
        (n.matches('[data-testid="login-button"]') || /^(로그인|Log in|Sign in|ログイン)$/i.test(label(n))));
      if (button && !button.disabled) { opened = true; button.click(); }
    }
  }
  new MutationObserver(update).observe(document,{childList:true,subtree:true,attributes:true,attributeFilter:['open','hidden','aria-expanded']});
  window.addEventListener('load',()=>requestAnimationFrame(update),{once:true});
  window.visualViewport?.addEventListener('resize',update);
  document.addEventListener('DOMContentLoaded',update,{once:true});
  update();
})();
"""#
}
