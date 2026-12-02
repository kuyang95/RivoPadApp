enum ServiceViewScripts {
    static let presentation = #"""
// Local presentation. Only the service adapter reads the provider document.
(() => {
  'use strict';
  if (
    window !== window.top ||
    location.protocol !== 'https:' ||
    location.port ||
    window.__rivoServiceView ||
    typeof window.HTMLDialogElement?.prototype.showModal !== 'function'
  )
    return;
  window.__rivoServiceView = function create(adapter) {
    let options, host, shadow, dialog, article, heading, toolbar, footer, returnButton, view, route, timer;
    let original = false,
      suspended = false,
      layoutChanged = true;
    const cards = new Map();
    const changed = new Set();
    const words = {
      ko: {
        original: '원본 화면',
        rivo: '리보 화면',
        you: '나',
        message: '메시지',
        send: '보내기',
        stop: '답변 중지',
        reply: '답장',
        history: '대화 목록',
        switchAI: '다른 AI',
        continueInOriginal: '원본 화면에서 계속해 주세요.',
        sendFailed: '메시지를 전송할 수 없어요. 입력 내용은 남아 있어요.',
        newChat: '새 대화',
        more: '더보기',
        attach: '첨부',
        model: '모델 선택',
        voice: '음성 입력',
        references: '답변 링크',
        actions: '작업',
        responseFinished: '답변 생성이 끝났어요.'
      },
      en: {
        original: 'Original view',
        rivo: 'Rivo view',
        you: 'You',
        message: 'Message',
        send: 'Send',
        stop: 'Stop response',
        reply: 'Reply',
        history: 'Chat history',
        switchAI: 'Switch AI',
        continueInOriginal: 'Continue in the original view.',
        sendFailed: 'Could not send. Your draft is still here.',
        newChat: 'New chat',
        more: 'More',
        attach: 'Attach',
        model: 'Select model',
        voice: 'Voice input',
        references: 'Response links',
        actions: 'Actions',
        responseFinished: 'The response has ended.'
      },
      ja: {
        original: '元の画面',
        rivo: 'リボ画面',
        you: '自分',
        message: 'メッセージ',
        send: '送信',
        stop: '回答を停止',
        reply: '返信',
        history: '会話履歴',
        switchAI: 'AIを切り替え',
        continueInOriginal: '元の画面で続けてください。',
        sendFailed: '送信できませんでした。下書きは残っています。',
        newChat: '新しい会話',
        more: 'その他',
        attach: '添付',
        model: 'モデルを選択',
        voice: '音声入力',
        references: '回答のリンク',
        actions: '操作',
        responseFinished: '回答の生成が終了しました。'
      }
    };
    const label = (key) => (words[options?.language] || words.ko)[key];
    function element(tag, value) {
      const node = document.createElement(tag);
      if (value != null) node.textContent = value;
      return node;
    }
    function button(name, action) {
      const node = element('button', name);
      node.type = 'button';
      node.addEventListener('click', (event) => {
        if (event.isTrusted) action(event);
      });
      return node;
    }
    const css = `
      :host {all:initial!important;display:contents!important}
      * {box-sizing:border-box}
      [hidden] {display:none!important}
      dialog,button,input,textarea,summary {font:inherit}
      dialog {color-scheme:var(--scheme,dark);position:fixed;inset:0;margin:0;padding:0;border:0;width:100%;max-width:none;top:var(--visible-top,0px);height:var(--visible-height,100%);max-height:none;
        color:var(--ink,#f1f3f4);background:var(--bg,#202124);font:clamp(18px,2.6vw,24px)/1.55 system-ui,sans-serif}
      dialog[open] {display:flex;flex-direction:column}
      dialog::backdrop {background:var(--bg,#202124)}
      header,footer {flex:none;padding:8px max(14px,env(safe-area-inset-left));background:var(--bg,#202124)}
      header {border-bottom:1px solid var(--line,#7f8788);max-height:48%;overflow:auto}
      .bar,.foot,.actions {display:flex;align-items:center;gap:8px;flex-wrap:wrap}
      .bar,.foot,main {width:min(100%,900px);margin-inline:auto}
      h1,h2,p {margin:0;overflow-wrap:anywhere}
      h1 {flex:1;min-width:8ch;font-size:1.12em;line-height:1.35}
      h2 {font-size:1em;margin-bottom:4px;color:var(--accent,#cce7d3)}
      .body {overflow-wrap:anywhere;white-space:pre-wrap}
      section+section {margin-top:1em;border-top:1px solid var(--line,#7f8788);padding-top:.8em}
      .scroll {flex:1;min-height:0;overflow:auto;overscroll-behavior:contain}
      main {padding:18px max(16px,env(safe-area-inset-left)) 24px}
      button,summary {color:inherit;background:var(--surface,#30383a);border:1px solid var(--line,#7f8788);border-radius:12px;
        min-height:48px;padding:7px 14px;font-weight:600;cursor:pointer}
      button:disabled {opacity:.55}
      :focus-visible {outline:3px solid var(--accent,#b3e7c8);outline-offset:2px}
      .return {position:fixed;z-index:2147483647;inset:max(8px,env(safe-area-inset-top)) auto auto 50%;transform:translateX(-50%);background:#20392f;color:white;font:600 17px/1.45 system-ui}
      footer:empty {display:none} footer {border-top:1px solid var(--line,#7f8788)}
      textarea {flex:1;min-width:6em;min-height:48px;max-height:26vh;resize:vertical;padding:8px 12px;border-radius:12px;
        border:1px solid var(--line,#7f8788);background:var(--surface,#30383a);color:inherit}
      .references {display:flex;flex-direction:column;align-items:flex-start;gap:4px;margin-top:8px}
      .references a {padding:4px 0}
      .announce {position:absolute;width:1px;height:1px;padding:0;overflow:hidden;clip-path:inset(50%);white-space:nowrap}
      .status {font-size:.85em}.status:empty {display:none}
      details {position:relative} details[open] nav {max-height:45vh;overflow:auto;padding:6px;min-width:12em}
      nav button {display:block;text-align:start;width:100%;margin-block:2px} a {color:var(--accent,#cce7d3)}
    `;
    function fitViewport() {
      const viewport = window.visualViewport;
      if (!dialog?.open || !viewport) return;
      // getBoundingClientRect includes the zoom applied by the accessible browser.
      const scale = dialog.getBoundingClientRect().width / dialog.offsetWidth || 1;
      dialog.style.setProperty('--visible-height', viewport.height / scale + 'px');
      dialog.style.setProperty('--visible-top', viewport.offsetTop / scale + 'px');
    }
    window.addEventListener('rivo-page-zoom', fitViewport);
    window.visualViewport?.addEventListener('resize', fitViewport);
    window.visualViewport?.addEventListener('scroll', fitViewport);
    function setOriginal(value) {
      if (value && !original && dialog?.open) {
        dialog.close();
        adapter.enterOriginal?.();
      }
      original = value;
      if (value) document.dispatchEvent(new Event('rivo-service-original'));
      if (returnButton) returnButton.hidden = !value;
      if (!value) schedule();
    }
    function mount() {
      host = element('rivo-service-view');
      shadow = host.attachShadow({ mode: 'open' });
      const style = element('style', css);
      dialog = element('dialog');
      const head = element('header'),
        bar = element('div'),
        scroll = element('div');
      heading = element('h1');
      heading.id = 'service-title';
      heading.tabIndex = -1;
      heading.autofocus = true;
      dialog.setAttribute('aria-labelledby', heading.id);
      toolbar = element('div');
      toolbar.className = 'actions';
      bar.className = 'bar';
      bar.append(
        heading,
        toolbar,
        button(label('original'), () => setOriginal(true))
      );
      head.append(bar);
      scroll.className = 'scroll';
      article = element('main');
      scroll.append(article);
      footer = element('footer');
      dialog.append(head, scroll, footer);
      returnButton = button(label('rivo'), () => setOriginal(false));
      returnButton.className = 'return';
      returnButton.hidden = true;
      dialog.addEventListener('cancel', (event) => {
        event.preventDefault();
        setOriginal(true);
      });
      for (const type of ['input', 'beforeinput', 'keydown', 'keyup', 'compositionstart', 'compositionend']) {
        shadow.addEventListener(type, (event) => event.stopPropagation());
      }
      shadow.append(style, dialog, returnButton);
      document.body.append(host);
      adapter.mount?.({
        toolbar,
        footer,
        label,
        element,
        button,
        setOriginal,
        schedule,
        current: () => !original && !!dialog?.open && route === location.href && !blockingDialog(),
        // Native editors must be focusable during the user's explicit transfer/send action.
        withSource: (work) => {
          if (!dialog.open || blockingDialog()) return false;
          suspended = true;
          dialog.close();
          try {
            return work();
          } finally {
            suspended = false;
            if (host?.isConnected && !original && route === location.href && !blockingDialog())
              dialog.showModal();
          }
        }
      });
    }
    function unmount() {
      adapter.unmount?.();
      const wasOpen = dialog?.open;
      if (wasOpen) dialog.close();
      host?.remove();
      if (wasOpen) document.dispatchEvent(new Event('rivo-service-original'));
      host = shadow = dialog = article = heading = toolbar = footer = returnButton = view = null;
      cards.clear();
      changed.clear();
    }
    function blockingDialog() {
      return [
        ...document.querySelectorAll('dialog[open],[role="alertdialog"],[role="dialog"][aria-modal="true"]')
      ].some((n) => n.getClientRects().length && getComputedStyle(n).visibility !== 'hidden');
    }
    function render() {
      timer = undefined;
      if (!document.body || !options?.enabled || document.hidden || suspended) return;
      if (route !== location.href) {
        unmount();
        route = location.href;
        original = false;
      }
      if (host && !host.isConnected) unmount();
      if (!layoutChanged && dialog?.open && !original) {
        const scroll = article.parentElement;
        const follow =
          view?.chat &&
          scroll.scrollHeight - scroll.clientHeight - scroll.scrollTop < 64 &&
          !window.getSelection()?.toString();
        for (const source of changed) {
          const card = cards.get(source);
          if (card && source.isConnected) adapter.paint(source, card.body);
        }
        changed.clear();
        if (follow) scroll.scrollTop = scroll.scrollHeight;
        return;
      }
      layoutChanged = false;
      if (blockingDialog() || !adapter.route()) {
        unmount();
        return;
      }
      if (original && host) return;
      if (!host) original = false;
      const next = adapter.read();
      if (!next) {
        unmount();
        return;
      }
      if (!host) mount();
      view = next;
      const palette =
        options.palette === 'light'
          ? {
              bg: '#fff',
              surface: '#f0f2f5',
              text: '#283546',
              edge: '#657080',
              link: '#704000',
              scheme: 'light'
            }
          : window.__rivoWebTheme || {};
      for (const [key, value] of Object.entries({
        bg: palette.bg,
        surface: palette.surface,
        ink: palette.text,
        line: palette.edge,
        accent: palette.link,
        scheme: palette.scheme
      })) {
        if (value && dialog.style.getPropertyValue('--' + key) !== value)
          dialog.style.setProperty('--' + key, value);
        else if (!value) dialog.style.removeProperty('--' + key);
      }
      if (heading.textContent !== next.title) heading.textContent = next.title;
      const scroll = article.parentElement,
        pinned = scroll.scrollHeight - scroll.clientHeight - scroll.scrollTop < 64;
      const wanted = new Set(next.rows.map((row) => row.source));
      for (const [source, card] of cards)
        if (!wanted.has(source)) {
          card.root.remove();
          cards.delete(source);
        }
      let previous = null;
      for (const row of next.rows) {
        let card = cards.get(row.source);
        if (!card) {
          const root = element('section'),
            by = element('h2'),
            body = element('div');
          body.className = 'body';
          root.append(by, body);
          card = { root, by, body };
          cards.set(row.source, card);
          changed.add(row.source);
        }
        const name = row.user ? label('you') : row.name;
        if (card.by.textContent !== name) card.by.textContent = name;
        if (changed.has(row.source)) adapter.paint(row.source, card.body, true);
        const expected = previous ? previous.nextElementSibling : article.firstElementChild;
        if (expected !== card.root) article.insertBefore(card.root, expected);
        previous = card.root;
      }
      changed.clear();
      adapter.update?.(next);
      if (!dialog.open) {
        dialog.showModal();
        fitViewport();
      }
      returnButton.hidden = true;
      if (
        next.chat &&
        pinned &&
        !article.contains(shadow.activeElement) &&
        !window.getSelection()?.toString()
      )
        scroll.scrollTop = scroll.scrollHeight;
    }
    function schedule(layout = true) {
      if (layout) layoutChanged = true;
      if (timer === undefined && options?.enabled && !document.hidden) timer = setTimeout(render, 100);
    }
    const observer = new MutationObserver((records) => {
      let needs = false,
        layout = false;
      for (const r of records) {
        if (r.target === host || (r.type === 'attributes' && host?.contains(r.target))) continue;
        needs = true;
        let owner = r.target.nodeType === 1 ? r.target : r.target.parentElement;
        while (owner && !cards.has(owner)) owner = owner.parentElement;
        if (owner) changed.add(owner);
        if (
          !owner ||
          r.type === 'attributes' ||
          (r.type === 'childList' && [...r.addedNodes, ...r.removedNodes].some((n) => n.nodeType === 1))
        )
          layout = true;
      }
      if (needs) schedule(layout);
    });
    function watch() {
      observer.disconnect();
      if (!options?.enabled) return;
      observer.observe(document, {
        subtree: true,
        childList: true,
        characterData: true,
        attributes: true,
        attributeFilter: [
          'hidden',
          'open',
          'aria-modal',
          'aria-hidden',
          'disabled',
          'aria-disabled',
          'data-message-author-role',
          'data-message-role',
          'href',
          'alt',
          'class'
        ]
      });
    }
    document.addEventListener('visibilitychange', () => {
      if (!document.hidden) {
        for (const source of cards.keys()) changed.add(source);
        schedule();
      }
    });
    function navigationChanged() {
      if (route !== location.href && host) {
        unmount();
        original = false;
      }
      schedule();
    }
    window.navigation?.addEventListener('currententrychange', navigationChanged);
    window.addEventListener('popstate', navigationChanged);
    window.addEventListener('hashchange', navigationChanged);
    window.addEventListener('pageshow', schedule);
    return {
      ready: () => !!dialog?.open || suspended,
      revealOriginal: () => {
        if (dialog?.open && route === location.href) setOriginal(true);
      },
      back: () => {
        const details = shadow?.querySelector('details[open]');
        if (!dialog?.open || !details) return false;
        details.open = false;
        details.querySelector('summary')?.focus();
        return true;
      },
      set(next) {
        if (!next || typeof next.enabled !== 'boolean') return;
        const previous = options;
        options = next;
        if (previous?.enabled !== next.enabled) watch();
        if (!next.enabled) {
          clearTimeout(timer);
          timer = undefined;
          unmount();
          original = false;
          return;
        }
        if (previous?.language !== next.language && host) unmount();
        schedule();
      }
    };
  };
})();
"""#
    static let mail = #"""
(() => {
  'use strict';
  const naver = ['https://mail.naver.com', 'https://m.mail.naver.com'].includes(location.origin);
  const gmail = location.origin === 'https://mail.google.com';
  if ((!naver && !gmail) || !window.__rivoServiceView || window.__rivoMailView) return;
  const route = () => {
    if (naver) return /^\/v2\/read\/\d+\/\d+\/?$/.test(location.pathname);
    const p = new URLSearchParams(location.search);
    return (
      /^\/mail\/u\/\d+\/$/.test(location.pathname) &&
      !location.hash &&
      p.get('ui') === '2' &&
      p.get('view') === 'pt' &&
      p.get('search') === 'all' &&
      /^[a-f\d]{10,32}$/i.test(p.get('th') || '')
    );
  };
  const text = (node) => node?.textContent?.trim() || '';
  const visible = (node) => node.getClientRects().length && getComputedStyle(node).visibility !== 'hidden';
  function readable(body, content = body?.innerText.trim()) {
    if (
      !body ||
      [...body.querySelectorAll('form,iframe,video,audio,button,input,select,textarea,object,embed')].some(
        visible
      )
    )
      return false;
    return content || [...body.querySelectorAll('img[alt]')].some((img) => visible(img) && img.alt.trim());
  }
  let lastMessage;
  function read() {
    if (naver) {
      const page = document.querySelector('.wrap.sub_page:has(.contents_area.is_read .mail_view_inner)');
      const title = text(page?.querySelector('.mail_view_header .mail_title'));
      const body = page?.querySelector('.mail_view_contents_inner');
      const warnings = page?.querySelectorAll('.spam_warning,[role="alert"]') || [];
      const content = body?.innerText.trim();
      if (!title || !readable(body, content) || [...warnings].some(visible)) return null;
      // The provider can change the URL before replacing the previous message.
      if (
        lastMessage &&
        lastMessage.href !== location.href &&
        lastMessage.body === body &&
        lastMessage.title === title &&
        lastMessage.content === content
      )
        return null;
      lastMessage = { href: location.href, body, title, content };
      const name = [
        text(page.querySelector('.mail_option_item.sender .button_user')),
        text(page.querySelector('.mail_view_header .info_area .date'))
      ]
        .filter(Boolean)
        .join(' · ');
      const reply = page.querySelector(':scope > header .sub_header .button_wrap .svg_reply');
      return {
        title,
        rows: [{ source: body, name }],
        reply: reply?.closest('button,a,[role=button]') || null
      };
    }
    const content = document.querySelector('body > .bodycontainer > .maincontent');
    const title = text(
      content?.querySelector(':scope > table:first-child > tbody > tr > td > font:first-child > b')
    );
    const messages = content?.querySelectorAll(':scope > table.message');
    if (!title || !messages?.length) return null;
    const rows = [];
    for (const message of messages) {
      const sender = message.querySelector(':scope > tbody > tr:first-child > td:first-child > font');
      const date = message.querySelector(':scope > tbody > tr > td[align="right"]');
      const source = message.querySelector(
        ':scope > tbody > tr > td > table[cellpadding="12"] > tbody > tr > td'
      );
      if (!sender || !readable(source)) return null;
      rows.push({ source, name: [text(sender), text(date)].filter(Boolean).join(' · ') });
    }
    return { title, rows };
  }
  // Mail HTML is untrusted. Rebuild readable content without copying markup, style, handlers or remote resources.
  const blocks = new Set([
    'P',
    'DIV',
    'SECTION',
    'ARTICLE',
    'LI',
    'TR',
    'H1',
    'H2',
    'H3',
    'H4',
    'BLOCKQUOTE',
    'PRE'
  ]);
  function paint(source, body) {
    const fragment = document.createDocumentFragment();
    let newline = true;
    function line() {
      if (!newline) {
        fragment.append('\n');
        newline = true;
      }
    }
    function visit(node, pre = false) {
      if (node.nodeType === 3) {
        const value = pre ? node.textContent : node.textContent.replace(/[\t\r\n ]+/g, ' ');
        if (value && !(newline && value === ' ')) {
          fragment.append(value);
          newline = false;
        }
        return;
      }
      if (
        node.nodeType !== 1 ||
        node.matches(
          'style,script,template,noscript,iframe,object,embed,form,[hidden],[aria-hidden="true"]'
        ) ||
        getComputedStyle(node).display === 'none' ||
        getComputedStyle(node).visibility === 'hidden'
      )
        return;
      if (node.tagName === 'BR') {
        fragment.append('\n');
        newline = true;
        return;
      }
      if (node.tagName === 'A' && node.hasAttribute('href')) {
        let url;
        try {
          url = new URL(node.getAttribute('href'), node.baseURI);
        } catch {}
        if (url && ['https:', 'http:'].includes(url.protocol) && !url.username && !url.password) {
          const link = document.createElement('a');
          link.href = url.href;
          link.textContent = text(node) || node.querySelector('img')?.alt || url.hostname;
          link.rel = 'noreferrer noopener';
          fragment.append(link);
          newline = false;
          return;
        }
      }
      if (node.tagName === 'IMG' && node.alt) {
        fragment.append(node.alt);
        newline = false;
      }
      if (blocks.has(node.tagName)) line();
      for (const child of node.childNodes) visit(child, pre || node.tagName === 'PRE');
      if (node.tagName === 'TD' || node.tagName === 'TH') {
        fragment.append(' ');
      }
      if (blocks.has(node.tagName)) line();
    }
    for (const child of source.childNodes) visit(child);
    body.replaceChildren(fragment);
  }
  let ui, reply, actions;
  window.__rivoMailView = window.__rivoServiceView({
    route,
    read,
    paint,
    mount(api) {
      ui = api;
      reply = api.button(api.label('reply'), () => {
        const target = read()?.reply;
        if (!ui.current() || !target || target.disabled) return;
        ui.setOriginal(true);
        target.click();
      });
      actions = api.button(api.label('actions'), (event) => {
        if (ui.current() && read()) window.__rivoMailActions?.open(event);
      });
      actions.setAttribute('aria-haspopup', 'dialog');
      api.toolbar.append(reply, actions);
    },
    update(state) {
      reply.hidden = !state.reply || state.reply.disabled;
      actions.hidden = !naver || !window.__rivoMailActions?.available();
    },
    unmount() {
      ui = reply = actions = null;
    }
  });
})();
"""#
}
