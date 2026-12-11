/// Same chat adapter as Android ai-view.js. Only native views render its output.
enum EasyAIPage {
    static let source = #"""
(() => {
  'use strict';
  const providers = {
    'https://gemini.google.com': {
      name: 'Gemini',
      path: /^\/(?:u\/\d+\/)?app(?:\/[\w-]+)?\/?$/,
      editor: 'input-area-v2 :is([contenteditable=true],textarea),chat-window rich-textarea [contenteditable=true],main rich-textarea .ql-editor[contenteditable=true]',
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
      path: /^(?:\/|\/(?:new|chat\/[\w-]+)\/?)$/,
      editor: '[data-testid="chat-input"][contenteditable=true],[data-testid="chat-input"] [contenteditable=true],main .ProseMirror[contenteditable=true]',
      form: 'fieldset,form,[data-testid="chat-input-grid-container"]',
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
      path: /^\/(?:(?:c|uc)\/[\w-]+\/?|g\/[\w-]+(?:\/c\/[\w-]+)?\/?)?$/,
      editor:
        '#prompt-textarea,main textarea,#mobile-composer-prompt,main [role="textbox"].ProseMirror[contenteditable=true]',
      form: 'form,[data-type="unified-composer"],footer',
      send: 'button[data-testid="send-button"],button#composer-submit-button[aria-label*="Send" i],button[aria-label="보내기"]',
      stop: 'button[data-testid="stop-button"],button[aria-label*="Stop streaming" i],button[aria-label*="답변 중지"]',
      roles:
        'main [data-message-author-role="user"],main [data-message-author-role="assistant"],main [data-message-role="user"],main [data-message-role="assistant"],main [data-user-message-bubble],main [data-assistant-markdown],main [data-chatgpt-assistant-response]',
      user: '[data-message-author-role="user"],[data-message-role="user"],[data-user-message-bubble]',
      content: '[data-user-message-copy],.markdown,[data-assistant-markdown],[data-response-body],.whitespace-pre-wrap',
      history: 'a[href*="/c/"]'
    }
  };
  const p = providers[location.origin];
  if (!p || window !== window.top || window.__rivoNativeChat) return;
  const route = () => p.path.test(location.pathname) || (p.name === 'Gemini' && location.pathname === '/');
  const loginPage = () => /(?:^|\/)(?:login|sign-in|signin|sign_in)(?:\/|$)/i.test(location.pathname);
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
    const editor = [...document.querySelectorAll(p.editor)].find(node => {
      if (!usable(node) || blocked(node) || node.closest(p.roles) || node.disabled || node.readOnly) return false;
      if (!node.isContentEditable && !(node instanceof HTMLTextAreaElement)) return false;
      // A generic GPT textarea needs a known composer; the named prompt fields identify themselves.
      return p.name !== 'GPT' || !node.matches('textarea') ||
        node.matches('#prompt-textarea,#mobile-composer-prompt') || !!node.closest(p.form);
    });
    if (!editor) return null;
    const form = editor.closest(p.form);
    let scope = form;
    if (!scope) {
      for (let node = editor.parentElement; node && !node.matches('main,body,html'); node = node.parentElement) {
        if (find(node, p.send) || find(node, p.stop)) { scope = node; break; }
      }
    }
    if (!scope) return { editor };
    let send = find(scope, p.send),
      stop = find(scope, p.stop);
    {
      const buttons = [...scope.querySelectorAll('button')].filter(usable);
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
    return { editor, form:scope, send, stop };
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
  // Only handles actions selected on the native chat surface.
  const gpt = p.name === 'GPT', claude = p.name === 'Claude';
  const visible = node => !!node?.getClientRects().length && getComputedStyle(node).visibility !== 'hidden';
  const enabled = node => node?.isConnected && !node.matches(':disabled,[aria-disabled="true"]');
  const label = node => (node?.getAttribute('aria-label') || node?.innerText || node?.title || '').trim();
  const items = (root, selector) => Array.from(root?.querySelectorAll(selector) || []);
  const first = (root, selector) => items(root, selector).find(node => visible(node) && !node.closest(p.roles));
  const named = (root, regex) => items(root, 'button,a[href],[role=button],[role=menuitem]').find(n => visible(n) && !n.closest(p.roles) && regex.test(label(n)));
  const logoutLabel = /^(?:로그아웃|Log out|Sign out|ログアウト|サインアウト)$/i;
  const chrome = 'header,nav,aside,[role=banner],#gb';
  const docID = crypto.randomUUID();
  const keys = new WeakMap();
  let serial = 0;
  function key(node) {
    if (!keys.has(node)) keys.set(node, docID + '-' + ++serial);
    return keys.get(node);
  }
  function chatParts() {
    const parts = controls();
    const form = parts?.form;
    const attach = first(form, '[data-testid="composer-button-plus"],[data-testid="chat-input-attach"],simplified-input-menu button')
      || named(form, /^(?:파일 등 추가|파일 첨부|업로드 및 도구|Add (?:files|photos).*|Attach.*|Upload and tools|添付.*|ファイル.*追加)$/i);
    const voice = first(form, '[data-testid="voice-mode-button"]') || named(form, /^(?:음성 기능 시작|음성 대화(?: 시작)?|음성 모드(?: 시작| 사용)?|Start voice(?: mode| chat)?|Use voice(?: mode)?|音声モード(?:を開始)?|音声機能を開始)$/i);
    const endVoice = named(document, /^(?:음성 (?:모드|대화) (?:종료|끝내기)|End voice(?: mode| chat)?|Exit voice(?: mode| chat)?|音声(?:モード|会話)を終了)$/i);
    const stop = parts?.stop || (gpt && first(document, 'button[data-testid="stop-button"]'));
    return { ...parts, stop, form, attach, voice, endVoice };
  }
  function blocked(editor) {
    if (!editor || editor.closest('[inert],[aria-hidden=true]')) return true;
    const modal = document.querySelector('dialog:modal');
    return (!!modal && !modal.contains(editor)) || getComputedStyle(editor).pointerEvents === 'none';
  }
  function modelButton() {
    return first(document,'[data-testid="model-selector-dropdown"],[data-testid="model-switcher-dropdown-button"],bard-mode-switcher button')
      || named(document, /^(?:ChatGPT 모델 선택|ChatGPT model selector|ChatGPT モデル(?:を)?選択|Model selector)$/i);
  }
  function sidebarButton() {
    return first(document,'[data-testid="open-sidebar-button"],[data-testid="sidebar-compact-trigger"],[data-test-id="side-nav-menu-button"] button')
      || named(document, /^(?:Open sidebar|Show (?:the )?sidebar|Expand sidebar|사이드바 보기|사이드바 열기|사이드바 펼치기|サイドバーを開く)$/i);
  }
  function profile() {
    return first(document,'[data-testid="profile-button"],[data-testid="user-menu-button"],[data-testid="accounts-profile"],#gb a[href*="SignOutOptions"]') ||
      items(document,chrome).map(n => named(n,/^(?:프로필 메뉴 열기|Open profile menu|Account menu|プロフィールメニューを開く)$/i)).find(Boolean);
  }
  function guest() {
    return !profile() && !historyLinks().length && !!(first(document,'[data-testid="login-button"],a[href*="accounts.google.com/ServiceLogin"]') ||
      named(document,/^(?:로그인|Log in|Sign in|ログイン)$/i));
  }
  function activePrivate(temp) {
    return temp?.matches('[aria-pressed=true],[aria-checked=true]') ||
      (temp && /끄기|종료|사용 중지|Turn off|Exit|Disable|終了|無効/i.test(label(temp))) ||
      (gpt && new URLSearchParams(location.search).get('temporary-chat') === 'true') ||
      (claude && new URLSearchParams(location.search).has('incognito'));
  }
  function activeMode() {
    const modes = modeChoices();
    if (activePrivate(temporaryButton()))
      return claude ? 'incognito' : 'temporary';
    return modes.find(([n,name])=>name!=='chat' && n.matches('[aria-pressed=true],[aria-checked=true],[data-state=active]'))?.[1] || 'chat';
  }
  function temporaryButton() {
    return first(document,'temp-chat-button button') ||
      (claude && items(document,'button[aria-label],button[title],button[data-testid],a[href*="incognito="]').find(n=>
        visible(n) && !n.closest(p.roles) &&
        (n.matches('a[href^="/new?incognito="],button[data-testid="incognito-toggle"],button[data-testid="incognito-mode-toggle"]') ||
          /시크릿|비공개 채팅|incognito|シークレット/i.test(label(n))))) || named(document,/^(?:임시 채팅|Temporary chat|Turn off temporary chat|一時チャット|시크릿 모드|Incognito|シークレット)(?:$| 모드| 켜기| 끄기| mode|を終了)/i);
  }
  function modeChoices() {
    const temporary = temporaryButton();
    const group = document.querySelector('[class~="@container/home-mode-toggle"] [role=group],chat-spark-toggle');
    const work = claude ? first(document,'a[href="/cowork"]') : first(group,'[data-value="40"] button') || named(group,/^(?:Work|작업|仕事)$/i);
    const chat = first(group,'[data-value="0"] button') || items(group,'button[aria-pressed]').find(n=>n!==work);
    if (temporary && activePrivate(temporary)) return [[temporary,'chat']].filter(([node])=>enabled(node));
    if (claude && activePrivate(null)) {
      const close = named(document,/^(?:시크릿 (?:모드|채팅) (?:종료|닫기)|Close incognito chat|Exit incognito(?: mode)?|シークレット.*終了)$/i);
      return [[close,'chat']].filter(([node])=>enabled(node));
    }
    return [[temporary, claude ? 'incognito' : 'temporary'], [work, gpt ? 'Work' : claude ? 'Cowork' : 'tasks'], [chat,'chat']].filter(([node])=>enabled(node));
  }
  const labels = {
    ko: { chat:'일반 채팅', tasks:'태스크', temporary:'임시 채팅', incognito:'시크릿 채팅', attach:'첨부', voice:'음성 대화', endVoice:'음성 대화 종료', newChat:'새 대화', model:'모델 선택', history:'대화 목록', login:'로그인', logout:'로그아웃', extras:'Claude 옵션', menu:p.name+' 메뉴', mode:'채팅 모드', file:'파일 선택' },
    en: { chat:'Chat', tasks:'Tasks', temporary:'Temporary chat', incognito:'Incognito chat', attach:'Attach', voice:'Voice chat', endVoice:'End voice chat', newChat:'New chat', model:'Choose model', history:'Chat list', login:'Log in', logout:'Log out', extras:'Claude options', menu:p.name+' menu', mode:'Chat mode', file:'Choose file' },
    ja: { chat:'通常のチャット', tasks:'タスク', temporary:'一時チャット', incognito:'シークレットチャット', attach:'添付', voice:'音声会話', endVoice:'音声会話を終了', newChat:'新しい会話', model:'モデルを選択', history:'会話一覧', login:'ログイン', logout:'ログアウト', extras:'Claude のオプション', menu:p.name+' メニュー', mode:'チャットモード', file:'ファイルを選択' }
  };
  let language = 'ko', panel = null, delivery = null, upload = null, pickedFiles = [];
  let dirty = true, revision = 0, cache, lastPath, composerWasReady = false;
  const dirtyState = () => { dirty = true; };
  new MutationObserver(dirtyState).observe(document,{childList:true,subtree:true,characterData:true,attributes:true,
    attributeFilter:['hidden','aria-disabled','disabled','aria-expanded','aria-hidden','inert','open','aria-pressed','data-state','class','contenteditable','readonly','style','data-testid']});
  const words = () => labels[language] || labels.en;
  const option = id => ({id, label:words()[id] || id});
  function uploadInput() {
    const form = controls()?.form;
    const candidates = items(form,'input[type=file]:not(:disabled)');
    if (claude && !candidates.length && controls()?.editor) {
      const local = items(document,'main input[type=file]:not(:disabled)').filter(x=>!x.closest(p.roles));
      if (local.length === 1) candidates.push(local[0]);
      else if (local.length) candidates.push(...local.filter(x=>!x.accept && !x.hasAttribute('capture')));
      else {
        // Claude's picker can render in a portal outside main.
        const portal = items(document,'input[type=file]:not(:disabled)').filter(x=>!x.closest(p.roles));
        if (portal.length === 1) candidates.push(portal[0]);
      }
    }
    // GPT's composer includes dedicated image and camera inputs alongside the general picker.
    return ((gpt || p.name === 'Gemini') && candidates.find(input => !input.accept && !input.hasAttribute('capture'))) ||
      candidates[0] || (gpt && document.querySelector('input#upload-files:not(:disabled),input[data-testid="file-upload-input"]:not(:disabled)')) || null;
  }
  // The native picker streams one explicitly selected file into its original file input.
  // Bind chunks to this document, route and input. Navigation invalidates the transfer.
  function filePart(doc, operation, token, data, mime) {
    if (operation === 'cancel' && upload?.token === token) { upload = null; return true; }
    if (doc !== routeID() || !route() || blocked(controls()?.editor)) return false;
    if (operation === 'begin') {
      const input = uploadInput();
      if (!input) return false;
      upload = {token,input,path:location.href,name:data,mime,chunks:[]};
      return true;
    }
    if (!upload || upload.token !== token) return false;
    if (upload.input !== uploadInput() || upload.path !== location.href) { upload = null; return false; }
    if (operation === 'chunk') {
      upload.chunks.push(Uint8Array.from(atob(data), c=>c.charCodeAt(0)));
      return true;
    }
    if (operation !== 'end') return false;
    const {input,name,chunks} = upload;
    const file = new File(chunks,name,{type:upload.mime});
    upload = null;
    const transfer = new DataTransfer();
    if (input.multiple) for (const prior of input.files) transfer.items.add(prior);
    transfer.items.add(file);
    input.files = transfer.files;
    input.dispatchEvent(new Event('input',{bubbles:true}));
    input.dispatchEvent(new Event('change',{bubbles:true}));
    pickedFiles = [...(input.multiple ? pickedFiles : []),name];
    dirtyState();
    return true;
  }
  const routeID = () => docID + ':' + location.pathname + location.search;
  // Export semantic chat content, never provider markup, toolbars or embedded components.
  function contentBlocks(body, geminiQuestion) {
    const blocks = [];
    let inline = '';
    function flush() {
      const text = inline.trim();
      if (text) blocks.push({kind:'text',text,rows:[]});
      inline = '';
    }
    function visit(node) {
      if (node.nodeType === Node.TEXT_NODE) { inline += node.textContent; return; }
      if (!(node instanceof Element) || node.matches('button,nav,svg,script,style,iframe,dialog,[role=dialog],[role=alertdialog],[role=toolbar],[aria-hidden=true],[hidden],.sr-only')) return;
      if (geminiQuestion && node.matches('.cdk-visually-hidden,.sr-only,.visually-hidden,.screen-reader-only,[data-test-id="user-query-label"]')) return;
      if (node.localName === 'pre') {
        flush();
        blocks.push({kind:'code',text:(node.querySelector('code') || node).textContent,rows:[]});
        return;
      }
      if (node instanceof HTMLTableElement) {
        flush();
        const rows = [...node.rows].map(row=>[...row.cells].map(cell=>cell.innerText.trim()));
        blocks.push({kind:'table',text:rows.map(row=>row.join('\t')).join('\n'),rows});
        return;
      }
      if (node.localName === 'br') { inline += '\n'; return; }
      const separate = /^(?:p|div|section|article|blockquote|h[1-6]|li|ol|ul)$/.test(node.localName);
      if (separate) flush();
      if (node.localName === 'li') {
        inline += node.parentElement?.localName === 'ol'
          ? ([...node.parentElement.children].indexOf(node) + (node.parentElement.start || 1)) + '. ' : '• ';
      }
      for (const child of node.childNodes) visit(child);
      if (separate) flush();
    }
    for (const part of body) { visit(part); flush(); }
    return blocks;
  }
  function messageList(rows = items(document,p.roles)) {
    const turns = rows.filter(n => !n.parentElement?.closest(p.roles));
    if (p.name === 'Gemini') {
      // Order only within a single exchange, never across conversation boundaries.
      const groups = new Map();
      turns.forEach((node,index) => {
        const group = node.closest('.conversation-container') || (turns.length === 2 ? document : null);
        if (!group) return;
        if (!groups.has(group)) groups.set(group, []);
        groups.get(group).push(index);
      });
      for (const indices of groups.values()) {
        const questions = indices.filter(i => turns[i].matches(p.user));
        if (questions.length !== 1 || questions[0] === indices[0]) continue;
        const ordered = [questions[0], ...indices.filter(i => i !== questions[0])].map(i => turns[i]);
        indices.forEach((i,j) => { turns[i] = ordered[j]; });
      }
    }
    return turns.map(n => {
      const gptQuestion = gpt && n.matches(p.user);
      const gptBody = gptQuestion
        ? items(n,'[data-user-message-copy],.whitespace-pre-wrap').filter(x=>!x.parentElement?.closest('[data-user-message-copy],.whitespace-pre-wrap'))
        : [];
      const content = n.matches(p.content) ? [n] : items(n,p.content).filter(child => !child.parentElement?.closest(p.content));
      const geminiQuestion = p.name === 'Gemini' && n.matches(p.user);
      // Gemini puts the screen-reader speaker label beside the actual query lines.
      const lines = geminiQuestion ? items(n,'.query-text-line') : [];
      const body = lines.length ? lines : gptBody.length ? gptBody : content.length ? content : [n];
      const blocks = contentBlocks(body, geminiQuestion);
      // Gemini can mark the visible query lines aria-hidden for a separate spoken copy.
      if (!blocks.length && lines.length) {
        const query = lines.map(line => line.innerText).join('\n').trim();
        if (query) blocks.push({kind:'text',text:query,rows:[]});
      }
      const text = blocks.map(block=>block.text).join('\n\n');
      const links = body.flatMap(node=>items(node,'a[href]')).filter(link=>/^https?:$/.test(link.protocol))
        .map(link=>({id:link.href,label:label(link) || link.hostname}))
        .filter((link,index,all)=>all.findIndex(other=>other.id === link.id) === index);
      return {id:key(n), user:n.matches(p.user), text, blocks, links};
    }).filter(m=>m.text);
  }
  function historyLinks() {
    return items(document,p.history).filter(node=>{
      if (node.closest(p.roles) || !visible(node) || !label(node)) return false;
      const url = new URL(node.href,location.href);
      return url.origin === location.origin && p.path.test(url.pathname) &&
        /\/(?:c|chat|app)\/[\w-]+\/?$/.test(url.pathname);
    });
  }
  function openPanel(type, trigger) {
    panel = {type, trigger, path:location.href, previous:new Set(items(document,'[role=menu],[role=listbox],mat-bottom-sheet-container,[role=dialog]').filter(visible)), choices:new Map()};
    if (trigger && trigger.getAttribute('aria-expanded') !== 'true') trigger.click();
    dirtyState();
  }
  function panelEntries() {
    if (!panel || panel.path !== location.href) { panel = null; return []; }
    const {type,trigger} = panel;
    let entries = [];
    if (type === 'cookies') {
      const dialog = document.querySelector('dialog#cookie-consent[open]');
      entries = items(dialog,'button').filter(visible).map(n=>[n,label(n)]);
    }
    if (type === 'signin') return [option('login')];
    if (type === 'mode') {
      const modes = modeChoices();
      if (p.name === 'Gemini' && guest()) {
        const chat = modes.find(([,name]) => name === 'chat');
        panel.choices.clear();
        if (chat) panel.choices.set(key(chat[0]),{node:chat[0],title:words().chat});
        return [...(chat ? [{id:key(chat[0]),label:words().chat}] : []),
          {id:'login', label:words().tasks + ' · ' + words().login}];
      }
      entries = modes.map(([node,name])=>[node,words()[name] || name]);
    }
    if (type === 'history') entries = historyLinks().map(n=>[n,label(n)]);
    if (type === 'extras') entries = items(document.querySelector('[data-chorus-chin-open]'),'button').filter(visible).map(n=>[n,label(n)]);
    if (type === 'menu') {
      const nav = first(document,'aside.dframe-sidebar,side-navigation-v2,mat-sidenav');
      const conversations = new Set(historyLinks());
      entries = items(nav,'a[href],button').filter(n=>visible(n) && !n.closest('[role=dialog]') &&
        (/^(?:새 (?:대화|채팅)|대화 목록|채팅 기록|프로젝트|Projects|New chat|Chat history|プロジェクト|新しい会話|チャット履歴)$/i.test(label(n)) || conversations.has(n))).map(n=>[n,label(n)]);
    }
    if (['model','attach','logout'].includes(type)) {
      const owned = document.getElementById(trigger?.getAttribute('aria-controls') || '');
      const roots = '[role=menu],[role=listbox],mat-bottom-sheet-container,[role=dialog]';
      const root = (owned && visible(owned) ? owned : null) || items(document,roots).find(n =>
        visible(n) && !panel.previous.has(n) && !n.closest(p.roles) &&
        (type !== 'model' || !n.matches('[role=dialog]') || !!n.querySelector('[role=listbox],[role=menuitemradio]')));
      if (type === 'logout') {
        const action = root && named(root,logoutLabel);
        if (action) entries = [[action,words().logout]];
      } else if (root) {
        entries = items(root,'[role=menuitem],[role=menuitemradio],[role=option],button').filter(n=>visible(n) && enabled(n) && !n.parentElement?.closest('[role=menuitem],[role=option]'))
          .filter(n=>type === 'model' || /(?:파일|업로드|사진|file|upload|photo|ファイル|アップロード|写真)/i.test(label(n))).map(n=>[n,label(n)]);
      }
    }
    panel.choices = new Map(entries.filter(([node,title])=>enabled(node) && title).map(([node,title])=>[key(node),{node,title}]));
    if (type === 'attach' && uploadInput()) return [{id:'file',label:words().file}];
    return [...panel.choices].map(([id,{title}])=>({id,label:title}));
  }
  function closePanel() {
    const trigger = panel?.trigger;
    const openHistory = panel?.type === 'history' && trigger && !controls()?.editor &&
      first(document,'mat-sidenav.mat-drawer-opened,mat-sidenav.mat-drawer-open,aside[aria-modal=true],.mat-drawer-backdrop.mat-drawer-shown');
    if (openHistory && trigger.getAttribute('aria-expanded') !== 'true') {
      const backdrop = first(document,'.mat-drawer-backdrop.mat-drawer-shown');
      (backdrop || trigger).click();
    }
    panel = null;
    if (trigger?.isConnected && trigger.getAttribute('aria-expanded') === 'true') trigger.click();
    dirtyState();
  }
  let claudeChatAvailable = false, dismissedPromo;
  function snapshot(known,lang) {
    if (language !== lang || lastPath !== location.href) {
      if (lastPath !== location.href) { upload = null; pickedFiles = []; }
      dirty = true; language = lang; lastPath = location.href;
    }
    if (!dirty && cache && !composerWasReady && !blocked(controls()?.editor)) dirty = true;
    if (dirty) {
      dirty = false;
      if (gpt) {
        const promo = document.querySelector('#beacon-content-sheet[open],[role=dialog].beacon-modal-auth_app_install_turn_count_banner');
        const web = promo && named(promo,/^(?:웹에서 계속하기|Continue (?:on|in) (?:the )?(?:web|browser)|Stay on (?:the )?web|(?:ウェブ|Web|ブラウザ)で(?:続ける|続行))$/i);
        if (enabled(web) && web !== dismissedPromo) { dismissedPromo = web; web.click(); }
      }
      const parts = chatParts();
      const messages = route() ? messageList() : [];
      if (claude) {
        if (!route() || loginPage()) claudeChatAvailable = false;
        else if (parts.editor || messages.length) claudeChatAvailable = true;
      }
      const actions = [];
      if (messages.length || route() && location.pathname !== '/' && !['/new','/app'].includes(location.pathname)) actions.push('newChat');
      actions.push('history');
      if (enabled(modelButton())) actions.push('model');
      if (!gpt && enabled(sidebarButton())) actions.push('menu');
      if (claude && first(document,'[data-chorus-chin-open] button')) actions.push('extras');
      if (profile() || (p.name === 'Gemini' && historyLinks().length)) actions.push('logout');
      else if (guest() || loginPage() || !parts.editor) actions.push('login');
      const cookie = gpt && document.querySelector('dialog#cookie-consent[open]');
      if (cookie && !panel) openPanel('cookies',null);
      if (!cookie && panel?.type === 'cookies') panel = null;
      const choices = panelEntries();
      const signedOut = guest();
      const consent = cookie ? (cookie.querySelector('h1,h2,h3,[role=heading]')?.innerText ||
        ({ko:'쿠키 설정',ja:'Cookie 設定'}[language] || 'Cookie settings')) : '';
      const data = {consent,doc:routeID(), path:location.pathname, title:messages.length ? document.title : '', messages, recent: recentHistory() || [],
        actions:actions.map(option), controls:[...(modeChoices().length || signedOut ? ['mode']:[]),...(parts.attach || uploadInput() || signedOut ? ['attach']:[]),
          ...(parts.endVoice?['endVoice']:parts.voice?['voice']:[])].map(id=>{
            const current = id === 'mode' && activeMode();
            return current ? {id,label:words()[current] || current} : option(id);
          }),
        claudeChatAvailable, requiresLogin:loginPage(), composerReady:!blocked(parts.editor), stopping:!!parts.stop, panel:panel?.type || '', choices, files:[...new Set([...pickedFiles,...Array.from(uploadInput()?.files || [],f=>f.name)])], delivery:delivery?.state || '', ticket:delivery?.ticket || ''};
      composerWasReady = data.composerReady;
      const json = JSON.stringify(data);
      if (json !== cache) { cache = json; revision++; }
    }
    const version = docID + ':' + revision;
    return known === version ? null : {version,...JSON.parse(cache)};
  }
  const wait = ms => new Promise(resolve=>setTimeout(resolve,ms));
  async function send(text,ticket) {
    const tx = delivery = {ticket,state:'sending',text,path:location.pathname};
    dirtyState();
    const startURL = location.href;
    let preparedEditor = null;
    for (let i=0; i<32; i++) {
      if (delivery !== tx || location.href !== startURL) break;
      const next = chatParts();
      if (next.stop) break;
      const editor = next.editor;
      if (!blocked(editor) && editor !== preparedEditor) {
        if (write(editor,text)) preparedEditor = editor;
      }
      if (editor && editor === preparedEditor && !blocked(editor) &&
          enabled(next.send) && value(editor).trimEnd() === text.trimEnd()) {
        const normalized = str => str.replace(/\s+/g,' ').trim();
        const expected = normalized(text);
        const userTurns = () => items(document,p.roles).filter(node =>
          node.matches(p.user) && !node.parentElement?.closest(p.roles));
        const priorCount = userTurns().length;
        const attached = uploadInput();
        const sentFiles = attached?.files;
        const acknowledge = () => {
          if (sentFiles?.length && attached.files === sentFiles) attached.value = '';
          pickedFiles = [];
          tx.state = 'sent'; dirtyState();
        };
        tx.clicked = true;
        next.send.click();
        for (let j=0;j<100;j++) {
          if (delivery !== tx) return;
          // A cleared composer acknowledges the handoff even before the reply renders.
          if (editor.isConnected && location.href === startURL && !value(editor).trim()) {
            acknowledge(); return;
          }
          if (route()) {
            const turns = userTurns();
            if (chatParts().stop || (turns.length > priorCount &&
                messageList(turns.slice(priorCount)).some(turn => normalized(turn.text) === expected))) {
              acknowledge(); return;
            }
          }
          await wait(100);
        }
        tx.path = location.pathname; tx.state = 'uncertain'; dirtyState(); return;
      }
      await wait(75);
    }
    tx.state = 'failed'; dirtyState();
  }
  function act(doc,id,arg,ticket) {
    if (doc !== routeID()) return false;
    if (id === 'close') { closePanel(); return true; }
    if (id === 'choose') {
      panelEntries();
      const action = panel?.choices.get(arg);
      if (!action || !enabled(action.node)) return false;
      if (panel.type === 'mode') {
        const selected = modeChoices().find(([node])=>node === action.node)?.[1];
        if (selected === activeMode()) { closePanel(); return true; }
      }
      if (panel.type === 'logout') {
        // A service may require a second explicit confirmation. Project only its logout action.
        openPanel('logout',action.node);
        return true;
      }
      panel = null;
      action.node.click();
      dirtyState();
      return true;
    }
    if (!route()) return false;
    if (id === 'send') {
      if (!arg.trim() || delivery?.state === 'sending' || (delivery?.state === 'uncertain' && delivery.path === location.pathname && delivery.text === arg)) return false;
      void send(arg,ticket).catch(()=>{
        if (delivery?.ticket !== ticket) return;
        delivery.state = delivery.clicked ? 'uncertain' : 'failed';
        dirtyState();
      });

      return true;
    }
    const parts = chatParts();
    if (id === 'stop' || id === 'voice' || id === 'endVoice') {
      const target = parts[id];
      if (!enabled(target) || (id !== 'endVoice' && blocked(parts.editor))) return false;
      target.click(); dirtyState(); return true;
    }
    if (id === 'newChat') {
      const geminiAccount = location.pathname.match(/^\/u\/\d+(?=\/app(?:\/|$))/)?.[0] || '';
      location.assign(gpt ? '/' : claude ? '/new' : geminiAccount + '/app');
      return true;
    }
    if (guest() && (id === 'history' || (id === 'attach' && p.name === 'Gemini') ||
        (id === 'mode' && !modeChoices().length) || (id === 'attach' && !parts.attach && !uploadInput()))) {
      openPanel('signin',null); return true;
    }
    if (id === 'attach' && uploadInput()) { openPanel(id,null); return true; }
    if (id === 'history') { openPanel(id,historyLinks().length ? null : sidebarButton()); return true; }
    if (id === 'mode' || id === 'extras') { openPanel(id,null); return true; }
    const target = {model:modelButton(),menu:sidebarButton(),attach:parts.attach,logout:profile()}[id];
    if (!enabled(target) || blocked(parts.editor)) return false;
    openPanel(id,target);
    return true;
  }

  // A user opens one provider's recent list. Never paginate or inspect a conversation body.
  let recentSidebarRequested = false;
  function recentHistory(openSidebar = false) {
    if (!document.body || document.readyState === 'loading') return null;
    const links = [];
    for (const a of historyLinks()) {
      const title = label(a);
      const path = new URL(a.href,location.href).pathname;
      if (title && !links.some(link => link.path === path)) links.push({path, title});
      if (links.length === 3) break;
    }
    if (links.length) return links;
    const button = openSidebar ? sidebarButton() : null;
    if (!recentSidebarRequested && enabled(button) && button.getAttribute('aria-expanded') !== 'true') {
      recentSidebarRequested = true;
      button.click();
    }
    // Same-origin account routes can show the nav without a composer.
    return route() || button || loginPage() ? links : null;
  }
  function lookupRecentHistory() {
    const rows = recentHistory(true);
    if (!rows) return null;
    const loginAction = named(document, /^(?:로그인|Log in|Sign in|ログイン)$/i);
    const signedOut = rows.length === 0 && (loginPage() || (loginAction && !profile()));
    return {rows, signedOut: !!signedOut};
  }
  window.__rivoNativeChat = { snapshot, act, filePart, lookupRecentHistory };
})();
"""#
}
