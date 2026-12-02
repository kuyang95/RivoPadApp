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
    static let chat = #"""
(() => {
  'use strict';
  const providers = {
    'https://gemini.google.com': {
      name: 'Gemini',
      path: /^\/(?:u\/\d+\/)?app(?:\/[\w-]+)?\/?$/,
      editor: 'chat-window input-area-v2 :is(rich-textarea [contenteditable=true],textarea)',
      form: 'input-area-v2',
      send: 'button.send-button,gem-icon-button.send-button button,button[aria-label="Send message"]',
      stop: 'button[aria-label*="Stop" i],button[aria-label*="중지"],button[aria-label*="停止"]',
      roles: 'chat-window user-query,chat-window model-response',
      user: 'user-query',
      content: '.query-text,.model-response-text,message-content,.markdown',
      history: 'a[href*="/app/"]'
    },
    'https://claude.ai': {
      name: 'Claude',
      path: /^\/(?:new|chat\/[\w-]+)\/?$/,
      editor: 'main [data-testid="chat-input"][contenteditable=true]',
      form: 'fieldset,form',
      send: 'button[data-testid="chat-input-send"]',
      stop: 'button[data-testid="chat-input-stop"],button[aria-label*="Stop" i],button[aria-label*="중지"],button[aria-label*="停止"]',
      roles:
        'main [data-testid="user-message"],main [data-testid="assistant-message"],main .font-claude-response',
      user: '[data-testid="user-message"]',
      content: '.standard-markdown,.prose',
      history: 'a[href*="/chat/"]'
    },
    'https://chatgpt.com': {
      name: 'GPT',
      path: /^\/(?:c\/[\w-]+\/?|g\/[\w-]+(?:\/c\/[\w-]+)?\/?)?$/,
      editor:
        'main #prompt-textarea,form #prompt-textarea,#mobile-composer-prompt,main [role="textbox"].ProseMirror[contenteditable=true]',
      form: 'form,[data-type="unified-composer"],footer',
      send: 'button[data-testid="send-button"],button#composer-submit-button[aria-label*="Send" i],button[aria-label="보내기"]',
      stop: 'button[data-testid="stop-button"],button[aria-label*="Stop streaming" i],button[aria-label*="답변 중지"]',
      roles:
        'main [data-message-author-role="user"],main [data-message-author-role="assistant"],main [data-message-role="user"],main [data-message-role="assistant"],main [data-user-message-bubble],main [data-assistant-markdown]',
      user: '[data-message-author-role="user"],[data-message-role="user"],[data-user-message-bubble]',
      content: '.markdown,[data-user-message-bubble],.whitespace-pre-wrap',
      history: 'nav a[href*="/c/"],aside a[href*="/c/"]'
    }
  };
  const p = providers[location.origin];
  if (!p || window.__rivoChatView) return;
  const route = () => p.path.test(location.pathname);
  const usable = (node) =>
    !!node &&
    node.getClientRects().length > 0 &&
    !node.closest('[hidden],[aria-hidden=true]') &&
    getComputedStyle(node).visibility !== 'hidden';
  const find = (parent, selector) => [...parent.querySelectorAll(selector)].find(usable);
  function value(editor) {
    if (editor instanceof HTMLTextAreaElement) return editor.value;
    // ProseMirror and Quill use an empty paragraph with a break as their placeholder.
    return editor.textContent.trim() ? editor.innerText : '';
  }
  function controls() {
    if (!route()) return null;
    const editor = find(document, p.editor);
    const form = editor?.closest(p.form);
    if (
      !form ||
      (!editor.isContentEditable && !(editor instanceof HTMLTextAreaElement)) ||
      editor.disabled ||
      editor.readOnly
    )
      return null;
    let send = find(form, p.send),
      stop = find(form, p.stop);
    if (p.name === 'GPT') {
      const buttons = [...form.querySelectorAll('button')].filter(usable);
      const label = (button) =>
        (button.getAttribute('aria-label') || button.title || button.textContent).trim();
      send ??= buttons.find((button) =>
        /^(?:보내기|질문 보내기|메시지 보내기|프롬프트 보내기|Send(?: prompt| message)?|送信(?:する)?)$/i.test(
          label(button)
        )
      );
      stop ??= buttons.find((button) =>
        /^(?:답변 중지|응답 중지|Stop (?:generating|streaming|response)|生成を停止|回答を停止)$/i.test(
          label(button)
        )
      );
    }
    return { editor, send, stop };
  }
  function write(editor, input) {
    try {
      return replaceEditorText(editor, input);
    } catch {
      // Some embedded engines decline a controlled editor's edit or paste operation.
      return false;
    }
  }
  function replaceEditorText(editor, input) {
    if (value(editor) === input) return true;
    if (editor instanceof HTMLTextAreaElement) {
      Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, 'value').set.call(editor, input);
      editor.dispatchEvent(new Event('input', { bubbles: true, composed: true }));
    } else {
      editor.focus({ preventScroll: true });
      const range = document.createRange();
      range.selectNodeContents(editor);
      const selection = getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      const before = value(editor);
      if (!document.execCommand('insertText', false, input) && value(editor) === before) {
        // Chromium can decline insertText after a framework resets the editor between turns.
        // Give controlled editors their normal plain-text paste event first.
        const data = new DataTransfer();
        data.setData('text/plain', input);
        const useDefault = editor.dispatchEvent(
          new ClipboardEvent('paste', { bubbles: true, cancelable: true, clipboardData: data })
        );
        if (useDefault && value(editor) === before) {
          const options = { bubbles: true, composed: true, inputType: 'insertText', data: input };
          if (!editor.dispatchEvent(new InputEvent('beforeinput', { ...options, cancelable: true })))
            return false;
          range.selectNodeContents(editor);
          range.deleteContents();
          const text = document.createTextNode(input);
          range.insertNode(text);
          range.setStartAfter(text);
          range.collapse(true);
          selection.removeAllRanges();
          selection.addRange(range);
          editor.dispatchEvent(new InputEvent('input', options));
        }
      }
    }
    return value(editor).replace(/\r\n/g, '\n').trimEnd() === input.trimEnd();
  }
  // Keep the service's established layout. Only the editor, submit action and
  // plain transcript blocks get a Rivo-owned face in their existing slots.
  const words = {
    ko: {
      message: '메시지',
      send: '보내기',
      stop: '답변 중지',
      original: '원본 화면',
      rivo: '리보 화면',
      failed: '보낼 수 없어요. 입력 내용은 남아 있어요.',
      pending: '원본 화면에서 전송 상태를 확인해 주세요.'
    },
    en: {
      message: 'Message',
      send: 'Send',
      stop: 'Stop response',
      original: 'Original view',
      rivo: 'Rivo view',
      failed: 'Could not send. Your draft is still here.',
      pending: 'Check delivery in the original view.'
    },
    ja: {
      message: 'メッセージ',
      send: '送信',
      stop: '回答を停止',
      original: '元の画面',
      rivo: 'リボ画面',
      failed: '送信できませんでした。下書きは残っています。',
      pending: '元の画面で送信状態を確認してください。'
    }
  };
  const prompts = {
    Gemini: { ko: 'Gemini에게 물어보세요', en: 'Ask Gemini', ja: 'Gemini に相談' },
    GPT: { ko: 'ChatGPT에게 물어보세요', en: 'Ask ChatGPT', ja: 'ChatGPT に質問' },
    Claude: {
      ko: '오늘 어떤 도움을 드릴까요?',
      en: 'How can I help you today?',
      ja: '今日はどのようなお手伝いができますか？'
    }
  };
  let options = {},
    original = false,
    address = '',
    pendingDraft,
    current,
    menuButton,
    scheduled,
    layoutFrame;
  const messages = new Map();
  const keyText = (key) => (words[options.language] || words.ko)[key];
  const runnable = (b) => b && !b.disabled && b.getAttribute('aria-disabled') !== 'true';
  const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
  function owned(tag) {
    const item = document.createElement(tag);
    item.setAttribute('data-rivo-ai-ui', '');
    item.setAttribute('data-rivo-web-preserve', '');
    return item;
  }
  function css(node, property, value) {
    if (node.style.getPropertyValue(property) !== value) node.style.setProperty(property, value, 'important');
  }
  function blocked() {
    return [
      ...document.querySelectorAll('dialog[open],[aria-modal=true],[role=alertdialog],input[type=password]')
    ].some(usable);
  }
  function align(session) {
    if (session !== current || !session.host.isConnected) return;
    const { editor, host, draft } = session,
      rect = editor.getBoundingClientRect(),
      own = host.getBoundingClientRect();
    const scale = own.width / host.offsetWidth || editor.currentCSSZoom || 1;
    if (!rect.width || !rect.height) return;
    const left = session.x + (rect.left - own.left) / scale,
      top = session.y + (rect.top - own.top) / scale;
    session.x = left;
    session.y = top;
    css(host, 'transform', `translate(${left}px,${top}px)`);
    css(host, 'width', rect.width / scale + 'px');
    css(host, 'height', rect.height / scale + 'px');
    const style = getComputedStyle(editor);
    for (const prop of [
      'font-family',
      'font-size',
      'font-weight',
      'line-height',
      'letter-spacing',
      'text-align',
      'direction',
      'color',
      'padding-left',
      'padding-right',
      'padding-top',
      'padding-bottom'
    ])
      css(draft, prop, style.getPropertyValue(prop));
    css(draft, '-webkit-text-fill-color', style.color);
  }
  function fitDraft(s) {
    if (!s.draft.value) {
      if (s.expanded) {
        restoreHeight(s);
        scheduleLayout();
      }
      return;
    }
    s.draft.style.height = '0px';
    const content = s.draft.scrollHeight;
    s.draft.style.removeProperty('height');
    const scale = s.editor.currentCSSZoom || 1;
    const limit = Math.max(
      s.baseHeight,
      Math.min(120, ((window.visualViewport?.height || innerHeight) / scale) * 0.2)
    );
    const target = Math.min(content, limit);
    if (target > s.baseHeight + 1) {
      css(s.editor, 'min-height', target + 'px');
      s.expanded = true;
      scheduleLayout();
    } else if (s.expanded) {
      restoreHeight(s);
      scheduleLayout();
    }
  }
  function restoreHeight(s) {
    if (s.previousHeight) s.editor.style.setProperty('min-height', s.previousHeight, s.heightPriority);
    else s.editor.style.removeProperty('min-height');
    s.expanded = false;
  }
  function scheduleLayout() {
    if (!layoutFrame && current)
      layoutFrame = requestAnimationFrame(() => {
        layoutFrame = 0;
        if (current) align(current);
      });
  }
  function sourceWrite(session, text) {
    const editor = session.editor,
      focused = session.root.activeElement === session.draft;
    editor.inert = false;
    try {
      return write(editor, text);
    } finally {
      editor.inert = true;
      if (focused && current === session) session.draft.focus({ preventScroll: true });
    }
  }
  function active(session) {
    return current === session && address === location.href && session.editor.isConnected && !blocked();
  }
  function updateAction(s, parts) {
    if (s.pending && (parts.stop || !value(s.editor).trim())) {
      if (s.draft.value === s.pending) {
        s.draft.value = '';
        fitDraft(s);
      }
      s.pending = null;
      s.initial = value(s.editor);
      s.status.textContent = '';
    }
    if (!s.busy && !s.pending && s.draft.value === s.initial && value(s.editor) !== s.initial) {
      s.initial = value(s.editor);
      s.draft.value = s.initial;
    }
    const editor = s.editor;
    const placeholder =
      editor.getAttribute('placeholder') ||
      editor.getAttribute('data-placeholder') ||
      editor.getAttribute('aria-placeholder') ||
      editor.querySelector('[data-placeholder]')?.getAttribute('data-placeholder') ||
      prompts[p.name][options.language] ||
      prompts[p.name].en;
    if (s.draft.placeholder !== placeholder) s.draft.placeholder = placeholder;
    s.draft.setAttribute('aria-label', editor.getAttribute('aria-label') || placeholder);
    const actionName = keyText(parts.stop ? 'stop' : 'send');
    if (s.caption.textContent !== actionName) s.caption.textContent = actionName;
    s.button.toggleAttribute('data-stop', !!parts.stop);
    s.button.disabled = parts.stop ? !runnable(parts.stop) : s.busy || !!s.pending;
    const show = !!parts.stop || !!s.draft.value.trim();
    css(s.actions, 'display', show || s.status.textContent ? 'inline-flex' : 'none');
    s.button.hidden = !show;
    // The original editor keeps measuring the slot while the local field paints the prompt.
    s.editor.toggleAttribute('data-rivo-covered-editor', !!s.draft.value || !!value(s.editor));
    s.actions.toggleAttribute('data-rivo-local-submit', show);
    const theme = options.palette === 'light' ? { link: '#704000', bg: '#fff' } : window.__rivoWebTheme;
    if (theme) {
      css(s.actions, '--rivo-button-fill', theme.link);
      css(s.actions, '--rivo-button-ink', theme.bg);
    }
    const form = s.editor.closest(p.form);
    const more = form?.querySelector('.rivo-ai-more');
    const parent = form?.hasAttribute('data-rivo-chat-card') ? form : more?.parentElement || form;
    if (parent && s.actions.parentElement !== parent) parent.append(s.actions);
    for (const [action, wasInert] of s.covered) {
      if (!show || (action !== parts.stop && action !== parts.send)) {
        action.removeAttribute('data-rivo-covered-action');
        action.inert = wasInert;
        s.covered.delete(action);
      }
    }
    if (show)
      for (const action of [parts.stop, parts.send].filter(Boolean)) {
        if (!s.covered.has(action)) {
          action.setAttribute('data-rivo-covered-action', '');
          s.covered.set(action, action.inert);
          action.inert = true;
        }
      }
  }
  async function submit(s) {
    const parts = controls();
    if (!active(s) || !parts || parts.editor !== s.editor) return;
    if (parts.stop) {
      if (runnable(parts.stop)) parts.stop.click();
      return;
    }
    if (s.busy || s.composing || s.pending) return;
    const input = s.draft.value;
    if (!input.trim()) return;
    s.busy = true;
    s.button.disabled = true;
    s.status.textContent = '';
    try {
      if (value(s.editor) !== s.initial && value(s.editor) !== input) {
        s.status.textContent = keyText('pending');
        return;
      }
      if (!sourceWrite(s, input)) {
        s.status.textContent = keyText('failed');
        return;
      }
      s.initial = value(s.editor);
      for (let i = 0; i < 14; i++) {
        if (!active(s) || s.draft.value !== input) return;
        const next = controls();
        if (next?.editor !== s.editor || next.stop) return;
        if (runnable(next.send)) {
          s.pending = input;
          next.send.click();
          for (let j = 0; j < 20 && active(s); j++) {
            const latest = controls();
            if (!s.pending) return;
            if (latest && (latest.stop || !value(latest.editor).trim())) {
              updateAction(s, latest);
              return;
            }
            await wait(75);
          }
          if (active(s) && s.pending) s.status.textContent = keyText('pending');
          return;
        }
        await wait(75);
      }
      s.status.textContent = keyText('failed');
    } finally {
      s.busy = false;
      if (current === s) {
        const latest = controls();
        if (latest) updateAction(s, latest);
        schedule();
      }
    }
  }
  function mount(parts) {
    const editor = parts.editor,
      host = owned('rivo-chat-editor'),
      root = host.attachShadow({ mode: 'open' });
    for (const [key, v] of Object.entries({
      display: 'block',
      position: 'absolute',
      left: '0px',
      top: '0px',
      width: '100px',
      height: '1px',
      'z-index': '1',
      margin: '0',
      padding: '0',
      border: '0',
      'box-sizing': 'border-box'
    }))
      css(host, key, v);
    const style = document.createElement('style');
    style.textContent =
      'textarea{display:block;width:100%;height:100%;box-sizing:border-box;background:transparent;border:0;border-radius:0;margin:0;resize:none;outline:0;caret-color:currentColor}textarea::placeholder{opacity:0;color:inherit;-webkit-text-fill-color:currentColor}textarea:focus-visible{outline:2px solid currentColor;outline-offset:-2px}';
    const draft = document.createElement('textarea');
    draft.rows = 1;
    root.append(style, draft);
    const actions = owned('rivo-chat-actions'),
      actionRoot = actions.attachShadow({ mode: 'open' });
    const button = document.createElement('button'),
      status = document.createElement('span'),
      actionStyle = document.createElement('style');
    actionStyle.textContent =
      'button{font:600 18px/1.4 system-ui;min-height:48px;padding:8px 12px;border:0;border-radius:14px;color:var(--rivo-button-ink,#14271e);background:var(--rivo-button-fill,#cce7d3)}button:not([hidden]){display:inline-flex;gap:6px;align-items:center}button:disabled{opacity:.55}svg{width:24px;height:24px;fill:currentColor}button:not([data-stop]) rect,button[data-stop] path{display:none}span[role=status]{font:500 16px/1.4 system-ui}';
    button.type = 'button';
    const caption = document.createElement('span');
    const icon = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
    icon.setAttribute('viewBox', '0 0 24 24');
    icon.setAttribute('aria-hidden', 'true');
    const arrow = document.createElementNS(icon.namespaceURI, 'path');
    arrow.setAttribute(
      'd',
      p.name === 'Gemini' ? 'M3 4l18 8-18 8 3-7 9-1-9-1z' : 'M12 4l8 8-2 2-4.5-4.5V21h-3V9.5L6 14l-2-2z'
    );
    const square = document.createElementNS(icon.namespaceURI, 'rect');
    square.setAttribute('x', '5');
    square.setAttribute('y', '5');
    square.setAttribute('width', '14');
    square.setAttribute('height', '14');
    square.setAttribute('rx', '2');
    icon.append(arrow, square);
    button.append(icon, caption);
    status.setAttribute('role', 'status');
    actionRoot.append(actionStyle, button, status);
    let initial = value(editor);
    draft.value = pendingDraft?.address === location.href ? pendingDraft.text : initial;
    pendingDraft = null;
    const s = {
      editor,
      host,
      root,
      draft,
      actions,
      button,
      caption,
      status,
      initial,
      covered: new Map(),
      x: 0,
      y: 0,
      wasInert: editor.inert,
      baseHeight: editor.offsetHeight,
      previousHeight: editor.style.getPropertyValue('min-height'),
      heightPriority: editor.style.getPropertyPriority('min-height'),
      composing: false
    };
    current = s;
    editor.after(host);
    editor.inert = true;
    const input = () => {
      fitDraft(s);
      s.status.textContent = '';
      const latest = controls();
      if (latest) updateAction(s, latest);
    };
    draft.addEventListener('input', input);
    draft.addEventListener('compositionstart', () => {
      s.composing = true;
    });
    draft.addEventListener('compositionend', () => {
      s.composing = false;
    });
    draft.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' && (event.ctrlKey || event.metaKey) && !event.isComposing && !s.composing) {
        event.preventDefault();
        submit(s);
      }
    });
    for (const type of ['input', 'beforeinput', 'keydown', 'keyup', 'compositionstart', 'compositionend'])
      root.addEventListener(type, (e) => e.stopPropagation());
    button.addEventListener('click', (event) => {
      if (event.isTrusted) submit(s);
    });
    s.resize = new ResizeObserver(scheduleLayout);
    s.resize.observe(editor);
    s.resize.observe(editor.parentElement);
    updateAction(s, parts);
    align(s);
    scheduleLayout();
  }
  // Project plain text in the service's typographic slot. Rich blocks keep their
  // original markup, links and controls so code, tables and citations retain their appearance.
  const blockSelector = 'p,message-content,.markdown,.prose,.query-text,.whitespace-pre-wrap';
  function removeMirror(source, mirror) {
    source.removeAttribute('data-rivo-text-source');
    mirror.remove();
    messages.delete(source);
  }
  function paintText(source, mirror) {
    const next = source.textContent,
      node = mirror.firstChild;
    if (node.data === next) return;
    if (next.startsWith(node.data)) node.appendData(next.slice(node.length));
    else node.replaceData(0, node.length, next);
  }
  function syncMessages() {
    for (const [source, mirror] of messages) {
      if (
        !source.isConnected ||
        !mirror.isConnected ||
        source.parentNode !== mirror.parentNode ||
        source.childElementCount ||
        !source.closest(p.roles)
      )
        removeMirror(source, mirror);
    }
    for (const row of document.querySelectorAll(p.roles)) {
      const blocks = row.querySelectorAll(blockSelector);
      for (const source of blocks.length ? blocks : [row]) {
        if (
          messages.has(source) ||
          source.closest('[data-rivo-ai-ui]') ||
          source.childElementCount ||
          !source.textContent.trim() ||
          !usable(source)
        )
          continue;
        const mirror = owned('rivo-chat-text'),
          style = getComputedStyle(source);
        for (const prop of [
          'display',
          'font-family',
          'font-size',
          'font-weight',
          'font-style',
          'line-height',
          'letter-spacing',
          'color',
          'white-space',
          'overflow-wrap',
          'direction',
          'text-align',
          'margin',
          'padding',
          'background-color',
          'border-radius',
          'max-width',
          'box-sizing',
          'align-self'
        ]) {
          css(mirror, prop, style.getPropertyValue(prop));
        }
        mirror.append(document.createTextNode(source.textContent));
        source.after(mirror);
        source.setAttribute('data-rivo-text-source', '');
        messages.set(source, mirror);
      }
    }
  }
  function unmount(save) {
    const s = current;
    if (s) {
      if (save && s.draft.value && !s.busy) pendingDraft = { address, text: s.draft.value };
      current = null;
      s.resize.disconnect();
      if (s.expanded) restoreHeight(s);
      s.editor.inert = s.wasInert;
      s.editor.removeAttribute('data-rivo-covered-editor');
      for (const [target, wasInert] of s.covered) {
        target.removeAttribute('data-rivo-covered-action');
        target.inert = wasInert;
      }
      s.host.remove();
      s.actions.remove();
    }
    for (const [source, mirror] of messages) removeMirror(source, mirror);
  }
  function setOriginal(useOriginal) {
    if (useOriginal && current) {
      const s = current;
      if (!s.busy && s.draft.value !== s.initial && s.initial === value(s.editor))
        sourceWrite(s, s.draft.value);
    }
    if (useOriginal && current && current.draft.value !== value(current.editor)) {
      pendingDraft = { address, text: current.draft.value };
    }
    original = useOriginal;
    unmount(false);
    if (document.querySelector('.rivo-ai-menu:not([hidden])')) window.__rivoEasyAI?.back?.();
    schedule();
  }
  function syncMenu(parts) {
    const menu = parts && document.querySelector('.rivo-ai-menu');
    if (!menu) {
      menuButton?.remove();
      menuButton = null;
      return;
    }
    if (menuButton?.parentElement !== menu) {
      menuButton?.remove();
      menuButton = owned('button');
      menuButton.type = 'button';
      if (menu.getAttribute('role') === 'menu') menuButton.setAttribute('role', 'menuitem');
      menuButton.addEventListener('click', (e) => {
        if (e.isTrusted) setOriginal(!original);
      });
      menu.append(menuButton);
    }
    const label = keyText(original ? 'rivo' : 'original');
    if (menuButton.textContent !== label) menuButton.textContent = label;
  }
  let sheet;
  function refresh() {
    scheduled = 0;
    if (!options.enabled || !document.body || document.hidden) return;
    if (address !== location.href) {
      unmount(false);
      pendingDraft = null;
      original = false;
      address = location.href;
    }
    const parts = !blocked() && controls();
    syncMenu(parts);
    if (!parts || original) {
      unmount(!original);
      return;
    }
    if (!sheet?.isConnected) {
      sheet = document.createElement('style');
      sheet.textContent =
        'fieldset:has(rivo-chat-actions[data-rivo-local-submit]) :is([data-composer-placeholder],[data-composer-placeholder-ghost]){display:none!important}[data-rivo-covered-editor]{opacity:0!important}[data-rivo-text-source]{display:none!important}[data-rivo-covered-action]{position:absolute!important;opacity:0!important;pointer-events:none!important;width:1px!important;min-width:0!important;clip-path:inset(100%)!important}';
      document.head.append(sheet);
    }
    if (
      current?.editor !== parts.editor ||
      !current.host.isConnected ||
      current.host.parentNode !== parts.editor.parentNode
    ) {
      unmount(true);
      mount(parts);
    } else updateAction(current, parts);
    syncMessages();
    scheduleLayout();
  }
  function schedule() {
    if (options.enabled && !scheduled && !document.hidden) scheduled = setTimeout(refresh, 65);
  }
  const observer = new MutationObserver((records) => {
    let structural = false;
    for (const record of records) {
      const el = record.target.nodeType === 1 ? record.target : record.target.parentElement;
      if (!el || el.closest('rivo-chat-editor,rivo-chat-actions,rivo-chat-text')) continue;
      const mirror = messages.get(el);
      if (mirror && !el.childElementCount) {
        paintText(el, mirror);
        continue;
      }
      structural = true;
    }
    if (structural) schedule();
  });
  window.addEventListener('pageshow', schedule);
  window.addEventListener('popstate', schedule);
  window.navigation?.addEventListener('currententrychange', schedule);
  window.addEventListener('resize', scheduleLayout);
  window.addEventListener('rivo-page-zoom', scheduleLayout);
  document.addEventListener('visibilitychange', schedule);
  document.addEventListener('scroll', scheduleLayout, true);
  window.visualViewport?.addEventListener('resize', scheduleLayout);
  window.__rivoChatView = {
    ready: () => !!current?.host.isConnected && address === location.href,
    back: () => window.__rivoEasyAI?.back?.() === true,
    revealOriginal: () => setOriginal(true),
    setOriginal,
    set(next) {
      if (!next || typeof next.enabled !== 'boolean') return;
      options = next;
      if (!next.enabled) {
        observer.disconnect();
        clearTimeout(scheduled);
        scheduled = 0;
        unmount(false);
        sheet?.remove();
        menuButton?.remove();
        menuButton = null;
        original = false;
        pendingDraft = null;
        return;
      }
      observer.observe(document, {
        subtree: true,
        characterData: true,
        childList: true,
        attributes: true,
        attributeFilter: [
          'hidden',
          'open',
          'aria-modal',
          'aria-hidden',
          'disabled',
          'aria-disabled',
          'contenteditable',
          'class'
        ]
      });
      schedule();
    }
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
