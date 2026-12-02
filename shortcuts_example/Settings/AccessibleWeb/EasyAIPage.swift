import Foundation
import UIKit

/// Presentation and user-initiated original controls only; no native content bridge.
enum EasyAIPage {
    @MainActor private static let logosJSON: String = {
        var logos: [String: String] = [:]
        for platform in EasyAIPlatform.allCases {
            if let png = UIImage(named: "AIPlatform" + platform.title)?.pngData() {
                logos[platform.rawValue] = png.base64EncodedString()
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: logos) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }()

    @MainActor static func bootstrap(enabled: Bool, palette: AccessibleWebPalette) -> String {
        source + "\n" + ServiceViewScripts.chat + "\n" + settings(enabled: enabled, palette: palette, installing: true)
    }

    @MainActor static func settings(enabled: Bool, palette: AccessibleWebPalette, installing: Bool = false) -> String {
        let language = AppLanguage.current().localizationCode ?? "ko"
        let supported = ["ko", "en", "ja"].contains(language) ? language : "ko"
        let logos = installing ? ", logos: \(logosJSON)" : ""
        return "window.__rivoChatView?.set({enabled: \(enabled), palette: '\(palette.rawValue)', language: '\(supported)'});window.__rivoEasyAI?.set({enabled: \(enabled), palette: '\(palette.rawValue)', language: '\(supported)'\(logos)});"
    }

    static let source = #"""
// Same source in EasyAIPage.swift. Original editors, messages and service actions stay in place.
(() => {
  'use strict';
  if (window !== window.top || location.protocol !== 'https:' || window.__rivoEasyAI) return;
  const host = location.hostname;
  // One layout scale keeps the service controls, Rivo inputs, and transcript in proportion.
  // Install before measuring the composer; the selectors activate only in a chat.
  if (['gemini.google.com','chatgpt.com','claude.ai'].includes(host)) {
    const installScale = () => {
      const sheet = document.createElement('style');
      sheet.textContent = 'html:is([data-rivo-provider-chat],[data-rivo-easy-ai]) {zoom:calc(var(--rivo-page-scale, 1) * 1.375)!important}';
      document.documentElement.appendChild(sheet);
    };
    if (document.documentElement) installScale();
    else document.addEventListener('DOMContentLoaded',installScale,{once:true});
  }
  const translations = {
    ko: {more:'더보기', platforms:'다른 AI 플랫폼 이동', newChat:'새 대화', history:'대화 목록', logout:'로그아웃', login:'로그인', back:'대화로 돌아가기', attach:'첨부', send:'보내기', stop:'답변 중지', model:'모델 선택', authEmail:'이메일', authPhone:'전화번호', historyLogin:'저장된 대화는 로그인 후 볼 수 있습니다.', missing:'이 기능을 지금 사용할 수 없습니다. 잠시 후 다시 시도해 주세요.'},
    en: {more:'More', platforms:'Switch AI platform', newChat:'New chat', history:'Chat list', logout:'Log out', login:'Log in', back:'Back to chat', attach:'Attach', send:'Send', stop:'Stop', model:'Choose model', authEmail:'Email', authPhone:'Phone', historyLogin:'Log in to see your saved chats.', missing:'This control is currently unavailable. Please try again shortly.'},
    ja: {more:'その他', platforms:'他のAIプラットフォームに移動', newChat:'新しい会話', history:'会話一覧', logout:'ログアウト', login:'ログイン', back:'会話に戻る', attach:'添付', send:'送信', stop:'回答を停止', model:'モデルを選択', authEmail:'メール', authPhone:'電話番号', historyLogin:'保存した会話を見るにはログインしてください。', missing:'現在この操作は利用できません。しばらくしてからもう一度お試しください。'}
  };
  const logoutLabel = /^(?:로그\s*아웃|Log\s*out|Sign\s*out|ログアウト|サインアウト)$/i;
  function chooseProfileLogout(trigger, unavailable) {
    const route = location.href;
    const controller = new AbortController();
    const {signal} = controller;
    const controls = () => document.getElementById(trigger.getAttribute('aria-controls') || '');
    const isLogout = node => node.getClientRects().length &&
      getComputedStyle(node).visibility === 'visible' && !node.matches(':disabled,[aria-disabled="true"]') &&
      !node.closest('[inert],[aria-hidden="true"]') &&
      logoutLabel.test(node.getAttribute('aria-label')?.trim() || node.textContent.trim());
    function selectLogout() {
      if (signal.aborted) return false;
      if (location.href !== route || document.hidden) { controller.abort(); return false; }
      const menu = controls();
      const items = menu ? menu.querySelectorAll('button,a[href],[role="menuitem"]') :
        document.querySelectorAll('[role="menuitem"],[data-testid="logout-menu-item"],[data-testid="log-out-menu-item"]');
      const action = [...items].find(isLogout);
      if (!action) return false;
      controller.abort();
      action.click();
      return true;
    }
    const observer = new MutationObserver(selectLogout);
    const timeout = setTimeout(() => { controller.abort(); unavailable(); }, 1500);
    signal.addEventListener('abort', () => { observer.disconnect(); clearTimeout(timeout); }, {once:true});
    window.addEventListener('pagehide', () => controller.abort(), {once:true,signal});
    document.addEventListener('visibilitychange', () => { if (document.hidden) controller.abort(); }, {signal});
    document.addEventListener('pointerdown', () => controller.abort(), {capture:true,once:true,signal});
    document.addEventListener('keydown', event => { if (event.key === 'Escape') controller.abort(); }, {capture:true,signal});
    observer.observe(document.body, {subtree:true,childList:true,attributes:true,
      attributeFilter:['aria-controls','aria-expanded','aria-hidden','hidden','data-state']});
    if (selectLogout() || trigger.getAttribute('aria-expanded') === 'true') return;
    trigger.click();
    requestAnimationFrame(() => {
      if (selectLogout() || signal.aborted || trigger.getAttribute('aria-expanded') !== 'false' ||
          trigger.getAttribute('aria-haspopup') !== 'menu') return;
      trigger.dispatchEvent(new KeyboardEvent('keydown', {key:'Enter', code:'Enter', bubbles:true, cancelable:true}));
    });
  }
  function chatPalette(mode) {
    const theme = window.__rivoWebTheme || {bg:'#181A1B',surface:'#23272B',text:'#F8F5EC',edge:'#777E84',link:'#D8B36B'};
    return mode === 'light' ? {bg:'#FFFFFF',surface:'#F0F2F5',text:'#283546',edge:'#536176',link:'#704000'} : theme;
  }
  function chatTitleCSS(root, palette) {
    return `
      ${root} {--rivo-ai-title-height:44px;}
      ${root}:has(.rivo-ai-chat-title[data-rivo-ai-title-home]) {--rivo-ai-title-height:104px;}
      ${root} .rivo-ai-chat-title {
        box-sizing:border-box!important;display:block!important;grid-column:1/-1!important;
        height:var(--rivo-ai-title-height)!important;min-width:0!important;
        margin:0!important;padding-inline:16px!important;
        font:600 18px/var(--rivo-ai-title-height) system-ui,sans-serif!important;
        text-align:center!important;white-space:nowrap!important;overflow:hidden!important;
        color:${palette.text}!important;-webkit-text-fill-color:${palette.text}!important;
      }
      ${root} .rivo-ai-chat-title-content {
        display:inline-flex!important;align-items:center!important;gap:8px!important;max-width:100%!important;
      }
      ${root} .rivo-ai-chat-title-label {
        min-width:0!important;overflow:hidden!important;text-overflow:ellipsis!important;
      }
      ${root} .rivo-ai-chat-title-logo {
        display:block!important;flex:none!important;width:20px!important;height:20px!important;
        background-color:currentColor!important;opacity:.84!important;
        -webkit-mask:var(--rivo-ai-title-mask) center/contain no-repeat!important;
        mask:var(--rivo-ai-title-mask) center/contain no-repeat!important;
      }
      ${root} .rivo-ai-chat-title[data-rivo-ai-title-home] .rivo-ai-chat-title-content {
        height:100%!important;flex-direction:column!important;justify-content:center!important;
        gap:7px!important;line-height:1.3!important;
      }
      ${root} .rivo-ai-chat-title[data-rivo-ai-title-home] .rivo-ai-chat-title-logo {
        width:48px!important;height:48px!important;
      }
      ${root} .rivo-ai-chat-title[data-rivo-ai-intro] {
        position:absolute!important;inset:clamp(12px,calc((var(--rivo-ai-viewport-height,100dvh) - var(--rivo-ai-composer-height,120px) - 156px) / 2),50dvh) 0 auto!important;
        height:156px!important;pointer-events:none;white-space:normal!important;
      }
      ${root} .rivo-ai-chat-title[data-rivo-ai-intro] .rivo-ai-chat-title-content {gap:12px!important;}
      ${root} .rivo-ai-chat-title[data-rivo-ai-intro] .rivo-ai-chat-title-logo {width:80px!important;height:80px!important;}
      ${root}[data-rivo-ai-short] .rivo-ai-chat-title[data-rivo-ai-intro],
      ${root} .rivo-ai-chat-title-logo[hidden] {display:none!important;}`;
  }
  function chatIntroduction(language) {
    return {ko:'어디서 시작할까요?',en:'Where should we begin?',ja:'どこから始めましょうか？'}[language] || 'Where should we begin?';
  }
  function createChatTitle() {
    const heading = document.createElement('h1');
    heading.className = 'rivo-ai-chat-title';
    heading.setAttribute('data-rivo-web-preserve','');
    const content = document.createElement('span');
    content.className = 'rivo-ai-chat-title-content';
    const logo = document.createElement('span');
    logo.className = 'rivo-ai-chat-title-logo';
    logo.setAttribute('aria-hidden','true');
    logo.hidden = true;
    const label = document.createElement('span');
    label.className = 'rivo-ai-chat-title-label';
    content.append(logo,label);
    heading.append(content);
    return heading;
  }
  function updateChatTitle(heading, service, isConversation, sidebarSelector, image, introduction) {
    let title = introduction || service;
    if (isConversation) {
      const path = location.pathname.replace(/\/$/, '');
      const link = [...document.querySelectorAll(sidebarSelector)].find(node => {
        if (!URL.canParse(node.href, location.href)) return false;
        const target = new URL(node.href, location.href);
        return target.origin === location.origin && target.pathname.replace(/\/$/, '') === path;
      });
      const provider = /^(?:ChatGPT|Claude|(?:Google )?Gemini)$/i;
      const pageTitle = document.title.trim()
        .replace(/^(?:ChatGPT|Claude|(?:Google )?Gemini)\s+[|·—–-]\s+/i,'')
        .replace(/\s+[|·—–-]\s+(?:ChatGPT|Claude|(?:Google )?Gemini)$/i,'');
      const candidates = [link?.textContent.trim(), pageTitle];
      title = candidates.find(value => value && !provider.test(value) &&
        !Object.values(translations).some(words => words.newChat === value)) || service;
    }
    heading.toggleAttribute('data-rivo-ai-title-home', !isConversation);
    heading.toggleAttribute('data-rivo-ai-intro', !!introduction);
    if (introduction) heading.setAttribute('aria-hidden','true');
    else heading.removeAttribute('aria-hidden');
    const label = heading.querySelector('.rivo-ai-chat-title-label');
    if (label.textContent !== title) label.textContent = title;
    const logo = heading.querySelector('.rivo-ai-chat-title-logo');
    if (logo.hidden && image) {
      logo.style.setProperty('--rivo-ai-title-mask', `url("data:image/png;base64,${image}")`);
      logo.hidden = false;
    }
  }
  function chatMenuCSS(root,p) {
    return `
      ${root} .rivo-ai-more { box-sizing:border-box!important; position:relative!important; inset:auto!important; flex:0 0 auto!important; width:var(--rivo-ai-control-height,48px)!important; min-width:var(--rivo-ai-control-height,48px)!important; height:var(--rivo-ai-control-height,48px)!important; min-height:var(--rivo-ai-control-height,48px)!important; margin:0!important; padding:0!important; border:1px solid ${p.edge}!important; border-radius:50%!important; background:transparent!important; color:${p.text}!important; -webkit-text-fill-color:${p.text}!important; font:600 28px/1 system-ui!important; cursor:pointer; }
      ${root} .rivo-ai-more::before, ${root} .rivo-ai-more::after { display:none!important; }
      ${root} .rivo-ai-menu { position:fixed!important; inset:auto 16px calc(var(--rivo-ai-composer-height,120px) + 8px) auto!important; width:min(280px,calc(var(--rivo-ai-viewport-width) - 32px))!important; max-height:calc(var(--rivo-ai-viewport-height) - var(--rivo-ai-toolbar-height) - var(--rivo-ai-composer-height,120px) - 16px)!important; overflow:auto!important; box-sizing:border-box!important; display:flex!important; flex-direction:column!important; gap:8px!important; padding:8px!important; background:${p.surface}!important; border:1px solid ${p.edge}!important; border-radius:16px!important; box-shadow:0 8px 24px #0005!important; }
      ${root} .rivo-ai-menu button { width:100%!important;min-height:64px!important;padding:12px!important;color:${p.text}!important;font:600 22px/1.4 system-ui!important;white-space:normal!important; text-align:start!important; border:0!important; border-radius:12px!important; background:transparent!important; }`;
  }
  function createChatModePicker(getLanguage, onOpen) {
    const button = document.createElement('button');
    button.className = 'rivo-ai-mode';
    button.setAttribute('data-rivo-ai-ui','');
    button.setAttribute('data-rivo-web-preserve','');
    button.setAttribute('aria-haspopup','dialog');
    button.setAttribute('aria-controls','rivo-ai-mode-dialog');
    button.setAttribute('aria-expanded','false');
    button.type = 'button';
    button.hidden = true;
    const dialog = document.createElement('dialog');
    dialog.id = 'rivo-ai-mode-dialog';
    dialog.className = 'rivo-ai-mode-dialog';
    const options = document.createElement('div');
    dialog.append(options);
    let choices = [], signature = '';
    const focusButton = () => { if (button.isConnected && !button.hidden) button.focus({preventScroll:true}); };
    dialog.addEventListener('close', () => { button.setAttribute('aria-expanded','false'); focusButton(); });
    dialog.addEventListener('click', event => { if (event.target === dialog) dialog.close(); });
    button.addEventListener('click', event => {
      event.stopPropagation();
      if (dialog.open || button.hidden) return;
      onOpen();
      dialog.showModal();
      button.setAttribute('aria-expanded','true');
      options.querySelector('[aria-pressed="true"]')?.focus();
    });
    return {
      button, dialog,
      close() { if (!dialog.open) return false; dialog.close(); return true; },
      update(active, controls) {
        const language = getLanguage();
        const names = {
          ko:{label:'채팅 모드',chat:'일반 채팅',task:'태스크',temporary:'임시 채팅',incognito:'시크릿 채팅'},
          en:{label:'Chat mode',chat:'Chat',task:'Tasks',temporary:'Temporary chat',incognito:'Incognito chat'},
          ja:{label:'チャットモード',chat:'通常のチャット',task:'タスク',temporary:'一時チャット',incognito:'シークレットチャット'}
        }[language] || {label:'Chat mode',chat:'Chat',task:'Tasks',temporary:'Temporary chat',incognito:'Incognito chat'};
        choices = controls.filter(([key, target]) => key === active || (target && !target.disabled && target.getAttribute('aria-disabled') !== 'true'));
        button.hidden = choices.length < 2;
        if (button.hidden && dialog.open) dialog.close();
        const title = names[active] || active;
        if (button.textContent !== title) button.textContent = title;
        const label = `${names.label}, ${title}`;
        if (button.getAttribute('aria-label') !== label) button.setAttribute('aria-label', label);
        if (dialog.getAttribute('aria-label') !== names.label) dialog.setAttribute('aria-label',names.label);
        const next = JSON.stringify([language,active,choices.map(([key])=>key)]);
        if (signature === next) return;
        signature = next;
        const focused = document.activeElement?.dataset.rivoMode;
        options.replaceChildren(...choices.map(([key]) => {
          const option = document.createElement('button');
          option.type = 'button';
          option.dataset.rivoMode = key;
          option.textContent = names[key] || key;
          option.setAttribute('aria-pressed',String(key === active));
          option.addEventListener('click', () => {
            const target = choices.find(([mode]) => mode === key)?.[1];
            dialog.close();
            if (key !== active) target?.click();
          });
          return option;
        }));
        if (dialog.open && focused)
          (options.querySelector(`[data-rivo-mode="${focused}"]`) || options.firstElementChild)?.focus();
      }
    };
  }
  function activeTemporaryMode(button) {
    return button?.matches('[aria-pressed="true"],[aria-checked="true"]') ||
      /끄기|종료|사용 중지|사용 해제|Turn off|Exit|Disable|終了|無効/i.test(button?.getAttribute('aria-label') || '');
  }
  function chatModeCSS(root,p) {
    return `
      ${root} .rivo-ai-mode {
        box-sizing:border-box!important;grid-area:mode!important;align-self:center!important;
        flex:0 1 auto!important;min-width:0!important;max-width:100%!important;
        min-height:var(--rivo-ai-control-height,48px)!important;padding:4px 10px!important;
        border:1px solid #CCE7D3!important;border-radius:14px!important;
        background:#CCE7D3!important;color:#14271E!important;-webkit-text-fill-color:#14271E!important;
        font:600 16px/1.3 system-ui,sans-serif!important;white-space:normal!important;
      }
      ${root} .rivo-ai-mode[hidden] {display:none!important;}
      ${root} .rivo-ai-mode:focus-visible,${root} .rivo-ai-mode-dialog button:focus-visible {
        outline:3px solid ${p.link}!important;outline-offset:2px!important;
      }
      ${root} .rivo-ai-mode-dialog[open] {
        box-sizing:border-box!important;width:min(300px,calc(var(--rivo-ai-viewport-width,100%) - 32px))!important;
        max-height:75dvh!important;overflow:auto!important;padding:8px!important;background:${p.surface}!important;
        color:${p.text}!important;border:1px solid ${p.edge}!important;border-radius:16px!important;
      }
      ${root} .rivo-ai-mode-dialog::backdrop {background:#0006!important;}
      ${root} .rivo-ai-mode-dialog button {
        display:block!important;width:100%!important;min-height:54px!important;padding:8px 14px!important;
        background:transparent!important;color:${p.text}!important;text-align:start!important;
        border:1px solid transparent!important;border-radius:10px!important;font:600 18px/1.4 system-ui,sans-serif!important;
      }
      ${root} .rivo-ai-mode-dialog button[aria-pressed="true"] {border-color:${p.link}!important;}
    `;
  }
  function gptComposerLayout(root,p) {
    const panel = /^#[0-9a-f]{6}$/i.test(p.surface) ? `${p.surface}CC` : p.surface;
    const card = `${root} [data-rivo-chat-card]`;
    return `
      ${card} {
        box-sizing:border-box!important;display:grid!important;align-items:center!important;
        grid-template-columns:minmax(0,1fr) repeat(3,auto)!important;
        grid-template-areas:"editor editor editor editor" ". more attach result"!important;
        gap:4px 8px!important;min-width:0!important;min-height:0!important;
        width:min(100%,720px,calc(var(--rivo-ai-viewport-width,100%) - 24px))!important;
        height:auto!important;padding:8px!important;border:1px solid ${p.edge}!important;
        border-radius:16px!important;background:${panel}!important;box-shadow:none!important;
      }
      ${card}:not(:has([data-rivo-chat-action="voice"],[data-rivo-chat-action="send"],[data-rivo-local-submit])) {
        grid-template-columns:minmax(0,1fr) repeat(2,auto)!important;
        grid-template-areas:"editor editor editor" ". more attach"!important;
      }
      ${card}:has(.rivo-ai-mode:not([hidden])) {
        grid-template-columns:minmax(0,1fr) repeat(4,auto)!important;
        grid-template-areas:"editor editor editor editor editor" ". mode more attach result"!important;
      }
      ${card}:has(.rivo-ai-mode:not([hidden])):not(:has([data-rivo-chat-action="voice"],[data-rivo-chat-action="send"],[data-rivo-local-submit])) {
        grid-template-columns:minmax(0,1fr) repeat(3,auto)!important;
        grid-template-areas:"editor editor editor editor" ". mode more attach"!important;
      }
      ${card} [data-rivo-chat-path] {display:contents!important;}
      ${card} rivo-chat-actions[data-rivo-local-submit] {grid-area:result!important;align-self:center!important;justify-self:end!important;z-index:1;}
      ${card}:has([data-rivo-local-submit]) [data-rivo-chat-action="voice"] {display:none!important;}
      ${card} [data-rivo-chat-path] > div:empty:not([data-rivo-chat-field],[aria-live]) {display:none!important;}
      ${card} [data-rivo-provider-model] {
        position:absolute!important;inline-size:1px!important;block-size:1px!important;
        min-width:0!important;min-height:0!important;padding:0!important;visibility:visible!important;
      }
      ${card} [data-rivo-chat-field] {
        grid-area:editor!important;box-sizing:border-box!important;position:relative!important;inset:auto!important;
        width:100%!important;min-width:0!important;min-height:var(--rivo-ai-control-height,48px)!important;
        margin:0!important;padding:4px!important;max-height:var(--rivo-ai-editor-max-height,120px)!important;
        overflow:auto!important;color:${p.text}!important;caret-color:${p.link}!important;
        font:400 24px/1.45 system-ui!important;
      }
      ${card} [data-rivo-chat-field] :is(p,span) {font-size:inherit!important;line-height:inherit!important;}
      ${card} :is(.rivo-ai-more,[data-rivo-chat-action]) {
        position:relative!important;inset:auto!important;align-self:center!important;
        justify-self:end!important;margin:0!important;z-index:auto!important;
      }
      ${card} .rivo-ai-more {grid-area:more!important;}
      ${card} [data-rivo-chat-action="attach"] {grid-area:attach!important;}
      ${card} :is([data-rivo-chat-action="voice"],[data-rivo-chat-action="send"]) {grid-area:result!important;}
      ${card}[data-rivo-chat-submit] [data-rivo-chat-action="voice"][data-rivo-ai-wave],
      ${card}:has([data-rivo-chat-action="voice"]):not([data-rivo-chat-submit]) [data-rivo-chat-action="send"] {
        display:none!important;
      }
      ${card} [data-rivo-chat-action]:is([data-rivo-ai-wave],[data-rivo-ai-control="attach"]) {
        box-sizing:border-box!important;display:inline-flex!important;align-items:center!important;justify-content:center!important;
        width:var(--rivo-ai-control-height,48px)!important;height:var(--rivo-ai-control-height,48px)!important;
        min-width:var(--rivo-ai-control-height,48px)!important;min-height:var(--rivo-ai-control-height,48px)!important;
        padding:8px!important;border:1px solid ${p.edge}!important;border-radius:50%!important;
        color:${p.text}!important;background:transparent!important;
      }
      ${card} [data-rivo-chat-action="send"] {
        display:inline-flex!important;align-items:center!important;justify-content:center!important;gap:6px!important;
        width:auto!important;min-height:var(--rivo-ai-control-height,48px)!important;padding:8px 12px!important;
        font:600 18px/1.4 system-ui!important;border-radius:14px!important;
        color:${p.bg}!important;-webkit-text-fill-color:${p.bg}!important;background:${p.link}!important;
      }
      ${card} [data-rivo-chat-action="send"]::after {content:attr(data-rivo-ai-label)!important;}
      ${card} :is([data-rivo-chat-action],[data-rivo-chat-path])[hidden] {display:none!important;}
      ${card} [data-rivo-chat-action="send"]:disabled {opacity:.5!important;}
      ${card} [data-rivo-chat-action] svg {width:24px!important;height:24px!important;flex:none!important;}
      ${card} [data-rivo-chat-action="send"] svg {color:${p.bg}!important;}
    `;
  }
  function markChatPath(card, node, mark) {
    for (let parent = node?.parentElement; parent && parent !== card && card.contains(parent); parent = parent.parentElement) {
      mark(parent, 'data-rivo-chat-path');
    }
  }
  // These adapters keep the service's editor, transcript and menus in the live document.
  function providerChatControls(isClaude, getOptions) {
    const root = document.documentElement;
    const editorSelector = isClaude
      ? 'main [data-testid="chat-input"][contenteditable="true"]'
      : 'chat-window input-area-v2 :is(rich-textarea .ql-editor[contenteditable="true"],textarea)';
    const modelSelector = isClaude
      ? 'button[data-testid="model-selector-dropdown"]'
      : 'bard-mode-switcher [data-test-id="bard-mode-menu-button"] button';
    const attachSelector = isClaude
      ? 'button[data-testid="chat-input-attach"]'
      : 'simplified-input-menu gem-icon-button button';
    const homePath = isClaude ? '/new' : '/app';
    const transcriptPath = isClaude ? /^\/chat\/[^/]+\/?$/ : /^\/app\/[^/]+\/?$/;
    const words = () => translations[getOptions().language] || translations.ko;
    let bar, heading, more, menu, modePicker, style, history, resizeObserver, currentComposer, currentModel, modelTabIndex, modelAriaHidden;
    let popup, claudeExtras, notice, logoutStatus, styleKey;
    let providerControls = {};
    const nativeMenuSelector = isClaude ? '[data-testid="sidebar-compact-trigger"]' : '[data-test-id="side-nav-menu-button"] button';
    const local = names => names[getOptions().language] || names.en;
    const claudeConsent = '[role="region"]:has(> [data-testid="consent-banner"])';

    function activateNative(name) {
      providerControls[name]?.click();
    }
    function googleSignOutOptions(link) {
      const address = link && new URL(link.href);
      return address?.origin === 'https://accounts.google.com' && address.pathname === '/SignOutOptions' ? address : null;
    }
    function openLogout() {
      const status = logoutStatus;
      status.textContent = '';
      const profile = providerControls.account;
      const unavailable = () => { if (status.isConnected) status.textContent = words().missing; };
      if (!profile?.isConnected) { unavailable(); return; }
      if (isClaude) chooseProfileLogout(profile, unavailable);
      else {
        const address = googleSignOutOptions(profile);
        if (address) location.assign(address.href);
        else unavailable();
      }
    }
    function showNotice(open) {
      if (!notice) return;
      notice.toggleAttribute('data-rivo-provider-notice-open',open);
      if (open) notice.querySelector('[data-testid="consent-customize"]')?.focus({preventScroll:true});
      else more?.focus({preventScroll:true});
    }
    function temporaryControl() {
      return isClaude ? [...document.querySelectorAll('button[aria-label]')].find(button =>
        /^(?:시크릿 모드|Incognito|シークレット)/i.test(button.getAttribute('aria-label') || ''))
        : document.querySelector('temp-chat-button button');
    }
    function updateHeader(login) {
      const nativeMenu = document.querySelector(nativeMenuSelector);
      const temporary = temporaryControl();
      const account = document.querySelector(isClaude ? '[data-testid="user-menu-button"]' : '#gb a[href*="SignOutOptions"]');
      const chat = isClaude ? null : document.querySelector('chat-spark-toggle [data-value="0"] button');
      const work = isClaude ? document.querySelector('a[href="/cowork"]')
        : document.querySelector('chat-spark-toggle [data-value="40"] button');
      const privateMode = isClaude ? 'incognito' : 'temporary';
      const isTemporary = activeTemporaryMode(temporary) || (isClaude && new URLSearchParams(location.search).has('incognito'));
      const active = isTemporary ? privateMode : work?.getAttribute('aria-pressed') === 'true' ? 'task' : 'chat';
      modePicker.update(active, [
        ['chat', isTemporary ? temporary : chat],
        [isClaude ? 'Cowork' : 'task', work],
        [privateMode, temporary]
      ]);
      providerControls = {nativeMenu,temporary,account,login};
      for (const button of [nativeMenu,temporary,isClaude ? null : account,login]) {
        if (!button) continue;
        markComposer(button,'data-rivo-provider-header-control');
        markComposer(button,'aria-hidden','true');
        markComposer(button,'tabindex','-1');
      }
      const pendingNotice = isClaude ? document.querySelector(claudeConsent) : null;
      if (notice !== pendingNotice) notice?.removeAttribute('data-rivo-provider-notice-open');
      notice = pendingNotice;
      for (const [name,node] of Object.entries({...providerControls,notice})) {
        const action = menu.querySelector(`[data-action="${name}"]`);
        if (!action) continue;
        action.hidden = !node;

      }
      menu.querySelector('[data-action="logout"]').hidden = isClaude ? !account : !googleSignOutOptions(account);
      // The home widgets can contain shortcuts. History and all provider navigation stay available in More.
      if (isClaude && location.pathname === homePath) {
        const dock = currentComposer.closest('div[class*="max-w-[41rem]"][class*="dock:contents"]');
        if (dock) for (const sibling of dock.parentElement.children) {
          if (sibling !== dock && sibling.matches('div') &&
            !sibling.querySelector('form,input,textarea,[role="alert"],[role="status"],[aria-live],dialog,[role="dialog"]')) {
            markComposer(sibling,'data-rivo-provider-home-widget');
          }
        }
      }
    }
    const composerMarks = new Map();
    function markComposer(node, name, value = '') {
      if (!node) return;
      if (!composerMarks.has(node)) composerMarks.set(node,new Map());
      const attributes = composerMarks.get(node);
      if (!attributes.has(name)) attributes.set(name,node.getAttribute(name));
      if (node.getAttribute(name) !== value) node.setAttribute(name,value);
    }
    function restoreComposer() {
      for (const [node, attributes] of composerMarks) {
        for (const [name, value] of attributes) {
          if (value === null) node.removeAttribute(name); else node.setAttribute(name,value);
        }
      }
      composerMarks.clear();
    }
    function originalAction(composer, selector, pattern) {
      return [...composer.querySelectorAll(selector)].find(button =>
        !button.closest('[hidden],[aria-hidden="true"]') &&
        (usable(button) || button.hasAttribute('data-rivo-chat-action')) &&
        (!pattern || pattern.test(button.getAttribute('aria-label') || '')));
    }
    function styleComposer(composer, editor, attach) {
      const send = isClaude ? originalAction(composer,'button[data-testid="chat-input-send"]')
        : originalAction(composer,'gem-icon-button.send-button button');
      const stop = isClaude ? originalAction(composer,'button[data-testid="chat-input-stop"],button', /^(?:답변 중지|응답 중지|Stop (?:response|generation|streaming)|生成を停止|回答を停止)/i)
        : originalAction(composer,'gem-icon-button button', /^(?:답변 중지|응답 중지|생성 중지|Stop (?:response|generation|streaming)|生成を停止|回答を停止)/i);
      const voice = isClaude ? originalAction(composer,'button[data-testid="voice-mode-button"]') : null;
      markComposer(composer,'data-rivo-chat-card');
      composer.toggleAttribute('data-rivo-chat-submit', !!(stop || (send && !send.disabled && send.getAttribute('aria-disabled') !== 'true')));
      markComposer(editor,'data-rivo-chat-field');
      markChatPath(composer,editor,markComposer);
      for (const [kind, button] of [['attach',attach],['voice',voice],['send',stop || send]]) {
        if (!button) continue;
        markComposer(button,'data-rivo-chat-action',kind);
        markChatPath(composer,button,markComposer);
        if (kind === 'attach') markComposer(button,'data-rivo-ai-control','attach');
        if (kind === 'voice') markComposer(button,'data-rivo-ai-wave');
        if (kind === 'send') markComposer(button,'data-rivo-ai-label', stop ? words().stop : words().send);
      }
      markChatPath(composer,more,markComposer);
    }
    const usable = element => !!element?.getClientRects().length;
    function setClaudeExtras(open) {
      if (!claudeExtras) return;
      claudeExtras.toggleAttribute('data-rivo-provider-extra-open',open);
      if (open) claudeExtras.querySelector('button:not([data-rivo-provider-model])')?.focus({preventScroll:true});
      else more?.focus({preventScroll:true});
    }
    function setMore(open, focus = true) {
      if (!menu || !more) return;
      menu.hidden = !open;
      more.setAttribute('aria-expanded', String(open));
      if (focus) (open ? menu.querySelector('button:not([hidden])') : more)?.focus({preventScroll:true});
    }
    function currentHistoryLinks() {
      const selector = isClaude ? 'aside.dframe-sidebar a[href]' : 'side-navigation-v2 a[href]';
      const destinations = new Map();
      for (const link of document.querySelectorAll(selector)) {
        const route = new URL(link.href, location.href);
        const title = link.textContent.trim();
        if (route.origin === location.origin && transcriptPath.test(route.pathname) && title && !destinations.has(route.pathname))
          destinations.set(route.pathname, title);
      }
      return destinations;
    }
    function openHistory() {
      const links = currentHistoryLinks();
      if (!links.size) {
        const search = !isClaude && document.querySelector('mat-sidenav a[href="/search"]');
        if (search) { search.click(); return; }
        activateNative('nativeMenu');
        return;
      }
      history = document.createElement('dialog');
      history.className = 'rivo-provider-history';
      history.setAttribute('aria-label', words().history);
      const close = document.createElement('button');
      close.type = 'button';
      close.textContent = words().back;
      close.addEventListener('click', () => history?.close());
      history.append(close);
      const list = document.createElement('ul');
      for (const [path, title] of links) {
        const li = document.createElement('li');
        const link = document.createElement('a');
        link.href = path;
        link.textContent = title;
        li.append(link);
        list.append(li);
      }
      history.append(list);
      document.body.append(history);
      const opened = history;
      opened.addEventListener('close', () => { opened.remove(); if (history === opened) history = null; more?.focus(); });
      history.showModal();
      close.focus();
    }
    function updateModel(model) {
      if (currentModel === model) return;
      if (currentModel) {
        for (const [name, value] of [['tabindex',modelTabIndex],['aria-hidden',modelAriaHidden]]) {
          if (value === null) currentModel.removeAttribute(name);
          else currentModel.setAttribute(name,value);
        }
        currentModel.removeAttribute('data-rivo-provider-model');
      }
      currentModel = model;
      if (!model) return;
      modelTabIndex = model.getAttribute('tabindex');
      modelAriaHidden = model.getAttribute('aria-hidden');
      model.setAttribute('tabindex','-1');
      model.setAttribute('aria-hidden','true');
      model.setAttribute('data-rivo-provider-model','');
    }
    function mount(composer, anchor) {
      currentComposer = composer;
      if (more?.isConnected && anchor.previousElementSibling === more) return;
      modePicker?.button.remove();
      bar?.remove();
      more?.remove();
      bar = document.createElement('div');
      bar.className = 'rivo-provider-actions';
      heading = createChatTitle();
      more = document.createElement('button');
      more.className = 'rivo-ai-more';
      more.setAttribute('data-rivo-web-preserve','');
      more.type = 'button';
      more.textContent = '⋯';
      more.setAttribute('aria-label', words().more);
      more.setAttribute('aria-expanded','false');
      more.setAttribute('aria-haspopup','menu');
      more.setAttribute('aria-controls','rivo-provider-menu');
      more.addEventListener('click', event => {
        event.stopPropagation();
        setMore(menu.hidden);
      });
      menu = document.createElement('div');
      menu.className = 'rivo-ai-menu';
      menu.id = 'rivo-provider-menu';
      menu.hidden = true;
      menu.setAttribute('role','menu');
      menu.setAttribute('aria-label',words().more);
      for (const [name, action] of [
        ['newChat', () => location.assign(homePath)],
        ['history', openHistory],
        ['model', () => currentModel?.click()],
        ['nativeMenu', () => activateNative('nativeMenu')],
        ['logout', openLogout],
        ...(isClaude ? [['extras', () => setClaudeExtras(true)], ['notice', () => showNotice(true)]] : []),
        ['platforms', () => location.assign('rivo-browser://ai-home')]
      ]) {
        const button = document.createElement('button');
        button.type = 'button';
        button.setAttribute('role','menuitem');
        button.dataset.action = name;
        const provider = isClaude ? 'Claude' : 'Gemini';
        const labels = {
          nativeMenu: local({ko:`${provider} 메뉴`,en:`${provider} menu`,ja:`${provider} メニュー`}),
          extras: local({ko:'Claude 옵션',en:'Claude options',ja:'Claude のオプション'}),
          notice: local({ko:'쿠키 설정',en:'Cookie settings',ja:'Cookie 設定'})
        };
        button.textContent = labels[name] || words()[name];
        button.addEventListener('click', () => { setMore(false); action(); });
        menu.append(button);
      }
      modePicker = createChatModePicker(() => getOptions().language, () => setMore(false,false));
      logoutStatus = document.createElement('p');
      logoutStatus.className = 'rivo-provider-logout-status';
      logoutStatus.setAttribute('role','status');
      bar.append(heading, menu, modePicker.dialog, logoutStatus);
      document.body.append(bar);
      anchor.before(modePicker.button, more);
      resizeObserver?.disconnect();
      resizeObserver = new ResizeObserver(() => {
        const h = Math.ceil(composer.getBoundingClientRect().height / (root.currentCSSZoom || parseFloat(getComputedStyle(root).zoom) || 1));
        bar?.style.setProperty('--rivo-ai-composer-height', `${h}px`);
      });
      resizeObserver.observe(composer);
    }
    document.addEventListener('pointerdown', event => {
      if (menu && !menu.hidden && !menu.contains(event.target) && !more.contains(event.target)) setMore(false,false);
      if (claudeExtras?.hasAttribute('data-rivo-provider-extra-open') && !claudeExtras.contains(event.target))
        claudeExtras.removeAttribute('data-rivo-provider-extra-open');
      if (notice?.hasAttribute('data-rivo-provider-notice-open') && !notice.contains(event.target))
        notice.removeAttribute('data-rivo-provider-notice-open');
    },true);
    document.addEventListener('focusin', event => {
      const profileTrigger = isClaude && event.target === providerControls.account;
      if (event.target === currentModel || (!profileTrigger && Object.values(providerControls).includes(event.target)))
        more?.focus({preventScroll:true});
      if (menu && !menu.hidden && !menu.contains(event.target) && !more.contains(event.target)) setMore(false,false);
    },true);
    document.addEventListener('keydown', event => {
      if (event.key === 'Escape' && notice?.hasAttribute('data-rivo-provider-notice-open')) {
        event.preventDefault(); event.stopPropagation(); showNotice(false); return;
      }
      if (!menu || menu.hidden) return;
      if (event.key === 'Escape') { event.preventDefault(); event.stopPropagation(); setMore(false); return; }
      if (!['ArrowDown','ArrowUp','Home','End'].includes(event.key) || !menu.contains(event.target)) return;
      const items = [...menu.querySelectorAll('button:not([hidden])')];
      const index = items.indexOf(event.target);
      event.preventDefault();
      items[event.key === 'Home' ? 0 : event.key === 'End' ? items.length-1 :
        (index + (event.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length]?.focus();
    },true);
    return {
      update(login) {
        const editor = [...document.querySelectorAll(editorSelector)].find(usable);
        const composer = editor?.closest(isClaude ? 'fieldset' : 'input-area-v2');
        const attach = composer?.querySelector(attachSelector) || (!isClaude && composer &&
          originalAction(composer,'button[aria-label]',/^(?:업로드 및 도구|파일 등 추가|파일 첨부|Upload and tools|Add files|アップロードとツール|ファイルを添付)$/i));
        const anchor = isClaude ? attach : (attach && (attach.closest('gem-icon-button') || attach));
        const knownSession = isClaude ? !!document.querySelector('[data-testid="user-menu-button"]') ||
          (new URLSearchParams(location.search).has('incognito') && !!temporaryControl()) :
          !!login || !!document.querySelector(modelSelector) || activeTemporaryMode(temporaryControl());
        const route = location.pathname === homePath || transcriptPath.test(location.pathname);
        const enabled = getOptions().enabled && route && knownSession && !!editor && !!anchor;
        root.toggleAttribute('data-rivo-provider-chat', enabled);
        root.toggleAttribute('data-rivo-provider-claude', enabled && isClaude);
        root.toggleAttribute('data-rivo-provider-claude-home', enabled && isClaude && location.pathname === homePath);
        if (!enabled) {
          popup?.removeAttribute('data-rivo-provider-model-popup');
          popup = null;
          updateModel(null);
          restoreComposer();
          notice?.removeAttribute('data-rivo-provider-notice-open');
          notice = null;
          providerControls = {};
          claudeExtras?.removeAttribute('data-rivo-provider-extra-open');
          claudeExtras = null;
          currentComposer?.removeAttribute('data-rivo-provider-composer');
          currentComposer?.removeAttribute('data-rivo-chat-submit');
          resizeObserver?.disconnect();
          history?.remove(); history = null;
          more?.remove(); more = null;
          modePicker?.close(); modePicker?.button.remove(); modePicker = null;
          bar?.remove(); bar = heading = menu = null;
          style?.remove(); style = null;
          root.removeAttribute('data-rivo-ai-short');
          return;
        }
        if (currentComposer !== composer) {
          restoreComposer();
          currentComposer?.removeAttribute('data-rivo-provider-composer');
          currentComposer?.removeAttribute('data-rivo-chat-submit');
        }
        composer.setAttribute('data-rivo-provider-composer','');
        mount(composer,anchor);
        updateChatTitle(heading, isClaude ? 'Claude' : 'Gemini', transcriptPath.test(location.pathname),
          isClaude ? 'aside.dframe-sidebar a[href]' : 'side-navigation-v2 a[href]',
          getOptions().logos?.[isClaude ? 'claude' : 'gemini'],
          location.pathname === homePath && !document.querySelector('main [data-testid="user-message"], main [data-testid="assistant-message"], chat-window user-query, chat-window model-response')
            ? chatIntroduction(getOptions().language)
            : null);
        styleComposer(composer,editor,attach);
        updateHeader(login);
        const extras = isClaude ? composer.querySelector('[data-chorus-chin-open]') : null;
        if (claudeExtras !== extras) claudeExtras?.removeAttribute('data-rivo-provider-extra-open');
        claudeExtras = extras;
        const extrasAction = menu.querySelector('[data-action="extras"]');
        if (extrasAction) extrasAction.hidden = !claudeExtras;
        const model = document.querySelector(modelSelector);
        updateModel(model && !model.disabled && model.getAttribute('aria-disabled') !== 'true' ? model : null);
        menu.querySelector('[data-action="model"]').hidden = !currentModel;
        const menuId = currentModel?.getAttribute('aria-controls');
        const controlled = isClaude && menuId ? document.getElementById(menuId) : null;
        const positioner = controlled?.matches('[role="menu"][data-cds-overlay]') ? controlled.parentElement : null;
        if (popup !== positioner) {
          popup?.removeAttribute('data-rivo-provider-model-popup');
          popup = positioner;
          popup?.setAttribute('data-rivo-provider-model-popup','');
        }
        const zoom = root.currentCSSZoom || parseFloat(getComputedStyle(root).zoom) || 1;
        const viewportHeight = Math.floor((window.visualViewport?.height || innerHeight) / zoom);
        const viewportWidth = Math.floor((window.visualViewport?.width || innerWidth) / zoom);
        root.toggleAttribute('data-rivo-ai-short', viewportHeight < 450);
        const scope = 'html[data-rivo-provider-chat]';
        const p = chatPalette(getOptions().palette);
        const nextStyle = JSON.stringify([p, getOptions().language, viewportWidth, viewportHeight]);
        if (style?.isConnected && styleKey === nextStyle) return;
        const css = `
          ${chatMenuCSS(scope,p)}
          ${chatModeCSS(scope,p)}
          ${chatTitleCSS(scope,p)}
          ${gptComposerLayout(scope,p)}
          ${scope} {--rivo-ai-viewport-width:${viewportWidth}px;--rivo-ai-viewport-height:${viewportHeight}px;}
          ${scope},${scope} body { background:transparent!important; }
          ${scope} chat-app { padding-block-start:var(--rivo-ai-title-height)!important; }
          ${scope}:has(.rivo-ai-chat-title[data-rivo-ai-intro]) chat-app {padding-block-start:0!important;}
          ${scope} .rivo-provider-actions > .rivo-ai-chat-title:not([data-rivo-ai-intro]) {inset:0 auto auto 0!important;}
          ${scope} .rivo-provider-actions > .rivo-ai-chat-title {
            position:fixed!important;z-index:15!important;
            width:var(--rivo-ai-viewport-width,100%)!important;pointer-events:none;
          }
          ${scope}[data-rivo-provider-claude]:not([data-rivo-provider-claude-home])
          .dframe-pane-primary:not(:has(> header.dframe-header)) {
            box-sizing:border-box!important;padding-block-start:var(--rivo-ai-title-height)!important;
          }
          ${scope} :is(.dframe-root,main.dframe-content,.dframe-content-inner,.dframe-pane-primary,main.chat-app,bard-sidenav-content,.content-wrapper,.content-container,chat-window,input-container) {
            background:transparent!important; box-shadow:none!important;
          }
          ${scope} [data-rivo-provider-composer] {margin:0 auto!important;}
          ${scope} input-container > .input-area-container {width:100%!important;max-width:none!important;padding-inline:0!important;}
          ${scope} [data-rivo-provider-composer] :is(.bg-surface-popover,.input-area,.text-input-field) {
            background:transparent!important;border:0!important;box-shadow:none!important;
          }
          ${scope} [data-rivo-provider-composer] :is(.ql-clipboard,.mic-button-container,[data-composer-placeholder-ghost],button[aria-label="받아쓰기"],button[aria-label="Dictate"]),
          ${scope} [data-rivo-provider-composer]:has([data-rivo-chat-action="voice"]) button[aria-label="마이크"] {display:none!important;}
          ${scope} [data-rivo-provider-composer] :is(at-mentions-menu-v2,.trailing-actions-wrapper) {display:contents!important;}
          ${scope} [data-rivo-provider-composer] [data-chorus-chin-open]:not([data-rivo-provider-extra-open]) {
            position:absolute!important;inset:auto 12px 12px auto!important;width:1px!important;height:1px!important;
            padding:0!important;overflow:visible!important;visibility:hidden!important;pointer-events:none!important;
          }
          ${scope} [data-rivo-provider-composer] [data-chorus-chin-open][data-rivo-provider-extra-open] {
            position:fixed!important;inset:24px 16px auto!important;z-index:40!important;
            width:min(320px,calc(${viewportWidth}px - 32px))!important;margin-inline:auto!important;
            padding:12px!important;background:${p.surface}!important;border:1px solid ${p.edge}!important;border-radius:16px!important;
          }
          ${scope} :is(main [data-testid="user-message"],chat-window user-query .user-query-bubble-with-background,
            chat-window user-query .query-text:not(.user-query-bubble-with-background .query-text)) {
            padding:18px!important;border-radius:18px!important;background:${p.surface}!important;
          }
          ${scope} :is(main [data-testid="user-message"],main [data-testid="assistant-message"] .standard-markdown,
            chat-window user-query .query-text,chat-window model-response .markdown) {
            font-size:24px!important;line-height:1.85!important;overflow-wrap:anywhere;
          }
          ${scope} :is(main [data-testid="user-message"],main [data-testid="assistant-message"] .standard-markdown,
            chat-window user-query .query-text,chat-window model-response .markdown) :is(p,li,blockquote) {
            font-size:inherit!important;line-height:inherit!important;
          }
          ${scope}[data-rivo-provider-claude],
          ${scope}[data-rivo-provider-claude] :is(body,.dframe-root) {
            height:${viewportHeight}px!important;min-height:0!important;max-height:${viewportHeight}px!important;
          }
          ${scope}[data-rivo-provider-claude],
          ${scope}[data-rivo-provider-claude] body { overflow:hidden!important; }
          ${scope}[data-rivo-provider-claude-home] [data-rivo-provider-composer] {
            position:fixed!important;z-index:20!important;inset:${viewportHeight - 12}px auto auto ${viewportWidth / 2}px!important;
            width:min(720px,calc(${viewportWidth}px - 24px))!important;box-sizing:border-box!important;
            transform:translate(-50%,-100%)!important;margin:0!important;
          }
          ${scope} [data-rivo-provider-model-popup] {
            position:fixed!important;transform:none!important;inset:auto 16px 96px auto!important;width:min(360px,calc(100% - 32px))!important;
          }
          ${scope} [data-rivo-provider-model-popup] > [role="menu"] {
            max-height:max(108px,calc(${viewportHeight}px - 112px))!important;overflow:auto!important;max-width:100%!important;
          }
          ${scope} .rivo-provider-actions .rivo-ai-menu {
            z-index:90!important;max-height:calc(100dvh - var(--rivo-ai-composer-height,120px) - 24px)!important;
            width:min(280px,calc(100% - 32px))!important;
          }
          ${scope} .rivo-provider-actions .rivo-ai-menu[hidden] {display:none!important;}
          ${scope} .rivo-provider-logout-status {
            position:fixed;z-index:89;inset:auto 16px calc(var(--rivo-ai-composer-height,120px) + 24px);
            margin:0;padding:12px;border-radius:12px;background:${p.surface};color:${p.text};
            font:400 18px/1.5 system-ui,sans-serif;
          }
          ${scope} .rivo-provider-logout-status:empty {opacity:0;pointer-events:none;}
          ${scope} [data-rivo-provider-model] { opacity:0!important;pointer-events:none!important; }
          ${scope} [data-rivo-provider-composer] button:focus-visible,
          ${scope} .rivo-provider-actions button:focus-visible {outline:3px solid ${p.link}!important;outline-offset:2px!important;}
          ${scope} .rivo-provider-history {
            box-sizing:border-box!important;width:min(560px,calc(100% - 32px))!important;max-height:85dvh!important;
            padding:16px!important;overflow:auto!important;background:${p.surface}!important;color:${p.text}!important;
            border:1px solid ${p.edge}!important;border-radius:16px!important;font:400 22px/1.45 system-ui!important;
          }
          ${scope} .rivo-provider-history::backdrop { background:#0008!important; }
          ${scope} .rivo-provider-history ul { list-style:none!important;margin:12px 0 0!important;padding:0!important; }
          ${scope} .rivo-provider-history :is(a,button) {
            display:block!important;color:inherit!important;min-height:64px!important;padding:12px!important;overflow-wrap:anywhere!important;
          }
          ${scope} .rivo-provider-history li + li {border-top:1px solid ${p.edge}!important;}
          ${scope} [data-rivo-provider-header-control] {
            opacity:0!important;pointer-events:none!important;
          }
          ${scope} .dframe-root[data-collapsed]:not(:has([data-testid="sidebar-compact-trigger"][aria-expanded="true"]))
          aside.dframe-sidebar :is(a[href],button,[role="button"]):not([data-rivo-provider-header-control]) {
            visibility:hidden!important;
          }
          ${scope}[data-rivo-provider-claude-home] [data-rivo-provider-home-widget],
          ${scope} chat-window :is(.lm-glow,.zero-state-container.modular-zero-state-container,chat-spark-toggle),
          ${scope} ${claudeConsent}:not([data-rivo-provider-notice-open]),
          ${scope} condensed-tos-disclaimer:has(gem-banner.variant-overlay [data-test-id="gem-banner-close-button"]) {
            display:none!important;
          }
          ${scope} [data-rivo-chat-field].ql-editor.ql-blank::before {
            content:${JSON.stringify(local({ko:'Gemini에게 물어보세요',en:'Ask Gemini',ja:'Gemini に質問する'}))}!important;
            color:${p.edge}!important;
          }
        `;
        if (!style) style = document.createElement('style');
        if (!style.isConnected) root.append(style);
        style.textContent = css;
        styleKey = nextStyle;
      },
      ready: () => root.hasAttribute('data-rivo-provider-chat'),
      back() {
        if (modePicker?.close()) return true;
        if (history?.open) { history.close(); return true; }
        if (notice?.hasAttribute('data-rivo-provider-notice-open')) { showNotice(false); return true; }
        if (menu && !menu.hidden) { setMore(false); return true; }
        if (claudeExtras?.hasAttribute('data-rivo-provider-extra-open')) { setClaudeExtras(false); return true; }
        if (currentModel?.getAttribute('aria-expanded') === 'true') { currentModel.click(); return true; }
        const closeNav = isClaude && providerControls.nativeMenu?.getAttribute('aria-expanded') === 'true';
        if (closeNav) { activateNative('nativeMenu'); return true; }
        return false;
      }
    };
  }
  if (host === 'accounts.google.com' || (host === 'appleid.apple.com' && location.pathname === '/auth/authorize')) {
    let providerTheme;
    window.__rivoEasyAI = {set(next) {
      providerTheme?.remove();
      if (!next.enabled || !document.documentElement) return;
      providerTheme = document.createElement('style');
      const light = next.palette === 'light';
      const bg = light ? '#F0F2F5' : '#23272B';
      const ink = light ? '#283546' : '#F8F5EC';
      const edge = light ? '#536176' : '#A8B1B9';
      providerTheme.textContent = host === 'accounts.google.com' ? `
        html[data-rivo-google-login] :is(#identifierNext,#passwordNext) button,
        html[data-rivo-google-login] :is(#identifierNext,#passwordNext) button * {
          color:#14271E!important; -webkit-text-fill-color:#14271E!important;
        }
        html[data-rivo-google-login] :is(#identifierNext,#passwordNext) button { background:#CCE7D3!important; }
      ` : `
        :is(#account_name_text_field,#password_text_field) {
          background:${bg}!important; color:${ink}!important; -webkit-text-fill-color:${ink}!important;
          caret-color:${ink}!important; border:1px solid ${edge}!important; min-height:52px!important;
        }
        :is(#account_name_text_field,#password_text_field)::placeholder,
        :is(label[for="account_name_text_field"],label[for="password_text_field"]) {
          color:${ink}!important; -webkit-text-fill-color:${ink}!important; opacity:1!important;
        }
        :is(#account_name_text_field,#password_text_field):focus-visible { outline:2px solid ${edge}!important; outline-offset:2px!important; }
        #sign-in { min-height:48px!important; }
        #sign-in:not(:disabled):not([aria-disabled="true"]) { background:#CCE7D3!important; }
        #sign-in:not(:disabled):not([aria-disabled="true"]),#sign-in:not(:disabled):not([aria-disabled="true"]) * {
          color:#14271E!important; -webkit-text-fill-color:#14271E!important;
        }
      `;
      document.documentElement.appendChild(providerTheme);
    }};
    return;
  }
  if (host === 'claude.ai' || host === 'gemini.google.com') {
    let presentation, title, geminiLogin, queued = false;
    let options = {enabled:true,palette:'dark',language:'ko'};
    const root = document.documentElement;
    const claude = 'html[data-rivo-claude-login]';
    const gemini = 'html[data-rivo-gemini-guest]';
    const chat = providerChatControls(host === 'claude.ai', () => options);
    const refreshProvider = () => {
      queued = false;
      const signIn = host === 'claude.ai' && /^\/login\/?$/.test(location.pathname) &&
        document.querySelector('main claude-sign-in:has(#signin input#email[type="email"])');
      const login = host === 'gemini.google.com' && /^\/app(?:\/|$)/.test(location.pathname) &&
        [...document.querySelectorAll('gem-button button')].find(node =>
          /^(?:로그인|Sign in|Log in|ログイン)$/i.test(node.textContent.trim()) && node.getClientRects().length);
      root.toggleAttribute('data-rivo-claude-login', !!(options.enabled && signIn));
      root.toggleAttribute('data-rivo-gemini-guest', !!(options.enabled && login));
      if (geminiLogin && geminiLogin !== login) geminiLogin.removeAttribute('data-rivo-gemini-login');
      geminiLogin = options.enabled && login || null;
      geminiLogin?.setAttribute('data-rivo-gemini-login','');
      if (!options.enabled || !signIn) { title?.remove(); title = null; }
      else if (!title?.isConnected || title.nextElementSibling !== signIn) {
        title?.remove();
        title = document.createElement('h1');
        title.setAttribute('data-rivo-claude-title','');
        title.textContent = {ko:'Claude 로그인',en:'Sign in to Claude',ja:'Claudeにログイン'}[options.language] || 'Sign in to Claude';
        signIn.before(title);
      }
      if (options.enabled && signIn) {
        for (const button of signIn.querySelectorAll('.si-social button:is([data-testid="login-with-google"],[data-testid="login-with-apple"])')) {
          const name = button.textContent.trim();
          if (name && !button.hasAttribute('aria-label')) button.setAttribute('aria-label',name);
        }
      }
      chat.update(geminiLogin);
      if (!options.enabled || (!signIn && !login)) { presentation?.remove(); presentation = null; return; }
      const light = options.palette === 'light';
      const bg = light ? '#FFFFFF' : '#181A1B';
      const surface = light ? '#F0F2F5' : '#23272B';
      const ink = light ? '#283546' : '#F8F5EC';
      const edge = light ? '#536176' : '#8C979E';
      const zoom = root.currentCSSZoom || parseFloat(getComputedStyle(root).zoom) || 1;
      const viewportHeight = Math.floor((window.visualViewport?.height || innerHeight) / zoom);
      const css = `
        ${claude},${claude} body,${claude} body > div,${claude} .cds-root,${claude} .root,
        ${claude} div:has(> main) { background:${light ? bg : 'transparent'}!important; color:${ink}!important; }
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
          min-height:${viewportHeight}px!important; justify-content:safe center!important; padding:16px 0!important;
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
          background-image:linear-gradient(90deg,rgba(66,133,244,.30),transparent 78%)!important;
        }
        ${claude} .si-social button[data-testid="login-with-apple"] {
          background-color:${surface}!important;
          background-image:linear-gradient(90deg,rgba(217,224,225,.23),transparent 78%)!important;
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
          color:#14271E!important; -webkit-text-fill-color:#14271E!important;
        }
        ${claude} claude-sign-in #signin button[type="submit"]:not(:disabled) {
          background:#CCE7D3!important; color:#14271E!important; -webkit-text-fill-color:#14271E!important;
        }
        ${claude} claude-sign-in #signin input::placeholder { color:${ink}!important; opacity:.82!important; }
        ${claude} .si-consent { display:none!important; }
        ${claude} claude-sign-in :is(input,button,a[href]):focus-visible {
          outline:3px solid ${edge}!important; outline-offset:2px!important;
        }
        ${gemini} .signed-out-tooltip-anchor .tooltip-anchor-box { display:none!important; }
        ${gemini} h1.gds-display-s { font-size:clamp(22px,5vw,34px)!important; line-height:1.35!important; text-wrap:balance; word-break:keep-all; }
        ${gemini} button[data-rivo-gemini-login] {
          min-width:84px!important; min-height:44px!important; padding-inline:14px!important; border-radius:14px!important;
          background:#CCE7D3!important; color:#14271E!important; -webkit-text-fill-color:#14271E!important;
          font-size:clamp(15px,3.5vw,20px)!important; font-weight:700!important;
        }
        ${gemini} button[data-rivo-gemini-login] * { color:inherit!important; -webkit-text-fill-color:inherit!important; }
        ${gemini} button[data-rivo-gemini-login]:focus-visible { outline:3px solid ${edge}!important; outline-offset:2px!important; }`;
      if (!presentation) { presentation = document.createElement('style'); root.appendChild(presentation); }
      if (presentation.textContent !== css) presentation.textContent = css;
    };
    const scheduleProvider = () => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(refreshProvider);
    };
    window.__rivoEasyAI = {
      ready: chat.ready, back: chat.back,
      set(next) { options = {...options,...next}; scheduleProvider(); }
    };
    document.addEventListener('rivo-service-original',scheduleProvider);
    new MutationObserver(records => {
      const relevant = records.some(record => {
        const target = record.target.nodeType === Node.ELEMENT_NODE ? record.target : record.target.parentElement;
        if (target?.closest('.rivo-provider-actions,[data-rivo-ai-ui]')) return false;
        // Streaming answer text does not change the composer. Keep insertions of controls and message containers.
        if (target?.closest('model-response,[data-testid="assistant-message"]')) {
          if (record.type === 'characterData') return false;
          if (record.type === 'childList' && [...record.addedNodes,...record.removedNodes].every(node => node.nodeType === Node.TEXT_NODE)) return false;
        }
        return true;
      });
      if (relevant) scheduleProvider();
    }).observe(document,{
      subtree:true,childList:true,characterData:true,attributes:true,
      attributeFilter:['aria-controls','aria-expanded','aria-pressed','aria-label','aria-disabled','disabled']
    });
    window.addEventListener('pageshow',scheduleProvider);
    window.addEventListener('popstate',scheduleProvider);
    window.visualViewport?.addEventListener('resize',scheduleProvider);
    window.addEventListener('rivo-page-zoom',scheduleProvider);
    return;
  }
  if (!['chatgpt.com','auth.openai.com','auth0.openai.com'].includes(host)) return;
  if (location.hostname !== 'chatgpt.com') {
    // Official authentication fields stay original; only their presentation changes.
    let loginStyle, loginConfig = {enabled:true,palette:'dark'};
    const mountLogin = () => {
      if (!document.documentElement) return;
      const known = !!document.querySelector('form input:is([type="email"],[type="password"],[autocomplete="username"],[autocomplete="one-time-code"])');
      document.documentElement.toggleAttribute('data-rivo-ai-login', loginConfig.enabled && known);
      const codeStage = location.pathname === '/email-verification' && !!document.querySelector('form input[autocomplete="one-time-code"]');
      document.documentElement.toggleAttribute('data-rivo-ai-code-stage', loginConfig.enabled && codeStage);
      if (!known || !loginConfig.enabled) { loginStyle?.remove(); loginStyle = null; return; }
      if (!loginStyle) { loginStyle = document.createElement('style'); document.documentElement.appendChild(loginStyle); }
      const p = loginConfig.palette === 'light' ? {bg:'#FFFFFF',surface:'#F0F2F5',text:'#283546',edge:'#536176',link:'#704000'} : window.__rivoWebTheme;
      if (!p) return;
      const scale = document.documentElement.currentCSSZoom || parseFloat(getComputedStyle(document.documentElement).zoom) || 1;
      const availableHeight = Math.floor((window.visualViewport?.height || innerHeight) / scale);
      const css = `html[data-rivo-ai-login],html[data-rivo-ai-login] body {background:${loginConfig.palette === 'light' ? p.bg : 'transparent'}!important;color:${p.text}!important;}
        html[data-rivo-ai-login] :is(main,#root,#auth0-lock-container) {background:transparent!important;}
        html[data-rivo-ai-login] form {box-sizing:border-box!important;width:100%!important;max-width:560px!important;margin-inline:auto!important;padding:24px!important;}
        html[data-rivo-ai-login] :is(h1,h2) {font-size:30px!important;line-height:1.5!important;}
        html[data-rivo-ai-login] form :is(label,p,a) {font-size:20px!important;line-height:1.7!important;}
        html[data-rivo-ai-login] form input:not([type="checkbox"]):not([type="radio"]) {box-sizing:border-box!important;min-height:64px!important;width:100%!important;font-size:24px!important;background:${p.surface}!important;color:${p.text}!important;}
        html[data-rivo-ai-login] form button {min-height:56px!important;font-size:22px!important;white-space:normal!important;}
        html[data-rivo-ai-login] form button[type="submit"] {width:100%!important;background:#CCE7D3!important;color:#14271E!important;-webkit-text-fill-color:#14271E!important;border-radius:14px!important;}
        html[data-rivo-ai-login] form :is(input,button,a):focus-visible {outline:3px solid ${p.link}!important;outline-offset:4px!important;}
        html[data-rivo-ai-code-stage] div:has(> div > fieldset input[autocomplete="one-time-code"]) {
          display:flex!important; align-items:center!important; justify-content:safe center!important;
          box-sizing:border-box!important; min-height:${availableHeight}px!important; height:auto!important; padding:24px 18px!important;
          background:${loginConfig.palette === 'light' ? p.bg : 'transparent'}!important;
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
    window.__rivoEasyAI = {set(next) { loginConfig = {...loginConfig,...next}; mountLogin(); }};
    new MutationObserver(records => { if(records.some(record => record.target !== loginStyle && [...record.addedNodes].some(node => node.nodeType === Node.ELEMENT_NODE && node !== loginStyle))) mountLogin(); }).observe(document,{subtree:true,childList:true});
    document.addEventListener('DOMContentLoaded',mountLogin,{once:true});
    window.visualViewport?.addEventListener('resize',mountLogin);
    window.addEventListener('rivo-page-zoom',mountLogin);
    return;
  }
  const patterns = {
    newChat:/^(?:新しいチャット|新しい会話|새 (?:채팅|대화)|New chat)$/i,
    openSidebar:/^(?:사이드바 (?:보기|열기)|Open sidebar|Show sidebar|サイドバーを(?:開く|表示))$/i,
    closeSidebar:/^(?:사이드바 닫기|Close sidebar|Hide sidebar|サイドバーを閉じる)$/i,
    account:/^(?:프로필 메뉴 열기|Open profile menu|Account menu|プロフィールメニューを開く|로그인|Log in|Sign in|ログイン)$/i,
    attach:/^(?:파일 등 추가|파일 첨부|Add (?:photos|files|attachments).*|Attach.*|ファイル.*追加|添付.*)$/i,
    send:/^(?:보내기|질문 보내기|메시지 보내기|Send(?: prompt| message)?|送信.*)$/i,
    stop:/^(?:중지|답변 중지|응답 중지|생성 중지|Stop(?: generating| streaming| response)?|生成を停止.*|回答を停止.*)$/i,
    voice:/^(?:음성 기능 시작|음성 대화(?: 시작)?|음성 모드(?: 시작| 사용)?|Start voice(?: mode| chat)?|Use voice(?: mode)?|音声モード(?:を開始)?|音声機能を開始)$/i,
    dictation:/^(?:받아쓰기 (?:시작|중지)|음성 입력|(?:Start|Stop) dictation|Dictate|音声入力|ディクテーション(?:を)?(?:開始|停止))$/i
  };
  let config = {enabled:true, palette:'dark', language:'ko'};
  let style, toolbar, chatHeading, status, modePicker, moreButton, menuPanel, moreOpen = false, main, composer, composerFooter, sidebar, closeButton, observer, resizeObserver, timer, historyTimer, pendingHistory = false, historyOpen = false, closingServiceSidebar = false, dismissingPromotion = null;
  let stableTimer, missingSince, activeAuthDialog, authMethodRow, startupComplete = false;
  let startupMain, startupEditor;
  const marked = new Map();
  const originalInert = new Map();
  const actionButtons = {};
  const presentationVariables = new Map();
  const editorHeights = new Map();
  const text = () => translations[config.language] || translations.ko;
  const own = node => node instanceof Element && !!node.closest('[data-rivo-ai-ui]');
  const label = node => node.getAttribute('aria-label') || node.textContent?.trim() || '';
  const available = node => !!node && !node.disabled && node.getAttribute('aria-disabled') !== 'true';
  const visible = node => !!node && node.getClientRects().length > 0 && getComputedStyle(node).visibility !== 'hidden';
  function mark(node, attribute, value = '') {
    if (!node) return;
    if (!marked.has(node)) marked.set(node, new Map());
    const attributes = marked.get(node);
    if (!attributes.has(attribute)) attributes.set(attribute, node.getAttribute(attribute));
    if (node.getAttribute(attribute) !== value) node.setAttribute(attribute, value);
  }
  function unmark(node, attribute) {
    const attributes = marked.get(node);
    if (!attributes?.has(attribute)) return;
    const value = attributes.get(attribute);
    if (value === null) node.removeAttribute(attribute); else node.setAttribute(attribute, value);
    attributes.delete(attribute);
  }
  function inert(node, enabled) {
    if (!node) return;
    if (!originalInert.has(node)) originalInert.set(node, node.inert);
    const next = enabled || originalInert.get(node);
    if (node.inert !== next) node.inert = next;
  }
  function originals(scope = document) {
    return [...scope.querySelectorAll('button,[role="button"],a[href]')].filter(node => !own(node));
  }
  const workSwitcher = '[class~="@container/home-mode-toggle"] [role="group"]:has(button[aria-pressed])';
  function findAction(name, scope = document) {
    if (name === 'model') return [...scope.querySelectorAll('button[aria-haspopup="menu"]')].find(button =>
      /^(?:ChatGPT 모델 선택|ChatGPT model selector|ChatGPT モデル(?:を)?選択|Model selector)$/i.test(button.getAttribute('aria-label') || '') ||
      button.matches('[data-testid="model-switcher-dropdown-button"]')) || null;
    const ids = {newChat:'create-new-chat-button', openSidebar:'open-sidebar-button', account:'profile-button', attach:'composer-button-plus', send:'send-button', stop:'stop-button'};
    const exact = ids[name] && scope.querySelector(`[data-testid="${ids[name]}"]`);
    if (exact && !own(exact)) return exact;
    const matches = originals(scope).filter(node => patterns[name]?.test(label(node)));
    return matches.find(visible) || matches[0] || null;
  }
  const loginLabel = /^(?:로그인|Log in|Sign in|ログイン)$/i;
  const historyLabel = /^(?:chat history|conversation history|채팅 기록|대화 기록|会話履歴|チャット履歴)$/i;
  const historyRegion = '#history,#chat-history,[data-testid="chat-history"],[data-testid="conversation-list"]';
  const menuRegion = '[role="menu"],[role="menuitem"],[data-testid*="settings"],[id*="settings"],[data-testid*="account-menu"]';
  function isConversationLink(node) {
    if (own(node) || node.closest(menuRegion)) return false;
    const href = node.getAttribute('href');
    if (!href || !URL.canParse(href, location.href)) return false;
    const url = new URL(href, location.href);
    return url.origin === location.origin && /^\/(?:g\/[^/]+\/)?c\/[^/]+\/?$/.test(url.pathname);
  }
  function findHistorySidebar() {
    const usable = node => !own(node) && !node.closest(menuRegion) && !main.contains(node) &&
      !node.contains(main) && !(composer && node.contains(composer));
    const known = [...document.querySelectorAll(historyRegion)].find(usable);
    if (known) return known;
    const navigation = [...document.querySelectorAll('nav,[role="navigation"]')].filter(usable);
    // A generic drawer can contain settings or account controls. Require a real
    // conversation destination before using one as the history surface.
    const withChats = node => [...node.querySelectorAll('a[href]')].some(isConversationLink);
    return navigation.findLast(node => historyLabel.test(node.getAttribute('aria-label')?.trim() || '') && withChats(node)) ||
      navigation.findLast(withChats) ||
      [...document.querySelectorAll('aside,[data-testid="sidebar"]')].filter(usable).findLast(withChats) || null;
  }
  function historyContainerVisible() {
    for (let node = sidebar?.parentElement; node; node = node.parentElement) {
      const css = getComputedStyle(node);
      if (css.display === 'none' || css.visibility === 'hidden') return false;
    }
    return !!sidebar;
  }
  function historyOpener() {
    const button = findAction('openSidebar');
    return button?.matches('button,[role="button"]') &&
      !button.closest(`${menuRegion},dialog,[role="dialog"]`) ? button : null;
  }
  function serviceSidebarOpen() {
    const mobileDrawer = document.querySelector('aside#ds-sidebar[role="dialog"]');
    if (visible(mobileDrawer) && document.querySelector('[aria-controls="ds-sidebar"][aria-expanded="true"]')) return true;
    return !!sidebar && historyOpener()?.getAttribute('aria-expanded') === 'true';
  }
  function dismissServiceSidebar() {
    if (!serviceSidebarOpen()) { closingServiceSidebar = false; return; }
    if (historyOpen || pendingHistory || closingServiceSidebar || document.querySelector('dialog[open]')) return;
    const close = originals().find(node => node.matches('button,[role="button"]') &&
      patterns.closeSidebar.test(label(node)) && available(node) && visible(node) && !node.closest(menuRegion));
    if (close) {
      closingServiceSidebar = true;
      close.click();
    }
  }
  function element(tag, value, className) {
    const node = document.createElement(tag);
    if (value) node.textContent = value;
    if (className) node.className = className;
    return node;
  }
  function variable(name, value) {
    const root = document.documentElement;
    if (!presentationVariables.has(name)) presentationVariables.set(name, [root.style.getPropertyValue(name),root.style.getPropertyPriority(name)]);
    if (root.style.getPropertyValue(name) !== value) root.style.setProperty(name, value);
  }
  function fitEditor(editor) {
    if (!editor || !config.enabled) return;
    const scale = document.documentElement.currentCSSZoom || parseFloat(getComputedStyle(document.documentElement).zoom) || 1;
    const minimum = Math.max(48, Math.ceil(48 / scale));
    const maximum = Math.max(minimum, Math.min(120, Math.floor((window.visualViewport?.height || innerHeight) / scale * .20)));
    variable('--rivo-ai-control-height', `${minimum}px`);
    variable('--rivo-ai-editor-max-height', `${maximum}px`);
    if (editor.tagName !== 'TEXTAREA') return;
    const name = '--rivo-ai-input-height';
    if (!editorHeights.has(editor)) editorHeights.set(editor, [editor.style.getPropertyValue(name),editor.style.getPropertyPriority(name)]);
    // Layout metrics only: keep the provider's editor, value and React events.
    editor.style.setProperty(name, '0px');
    editor.style.setProperty(name, `${Math.min(maximum, Math.max(minimum, editor.scrollHeight))}px`);
  }
  function resizeLayout() {
    if (!config.enabled || !document.documentElement.hasAttribute('data-rivo-easy-ai')) return;
    fitEditor(document.querySelector('[data-rivo-ai-editor]'));
    measure();
    if (activeAuthDialog?.open) requestAnimationFrame(revealAuthInput);
  }
  function revealAuthInput() {
    const dialog = activeAuthDialog;
    const field = document.activeElement;
    if (!dialog?.open || !dialog.contains(field) || !field.matches('input,textarea,[contenteditable="true"]')) return;
    const bounds = field.getBoundingClientRect();
    const viewport = window.visualViewport;
    const frame = dialog.getBoundingClientRect();
    const top = Math.max(frame.top, viewport?.offsetTop || 0) + 12;
    const bottom = Math.min(frame.bottom, (viewport?.offsetTop || 0) + (viewport?.height || innerHeight)) - 12;
    const submit = field.form?.querySelector('[data-rivo-auth-action="continue"],button[type="submit"]');
    const submitBounds = visible(submit) ? submit.getBoundingClientRect() : null;
    const targetBottom = submitBounds && submitBounds.bottom - bounds.top <= bottom - top
      ? Math.max(bounds.bottom, submitBounds.bottom) : bounds.bottom;
    const delta = bounds.top < top ? bounds.top - top : Math.max(0, targetBottom - bottom);
    const zoom = document.documentElement.currentCSSZoom || 1;
    if (delta) dialog.scrollTop += delta / zoom;
  }
  function measure() {
    if (!toolbar?.isConnected) return;
    const scale = document.documentElement.currentCSSZoom || parseFloat(getComputedStyle(document.documentElement).zoom) || 1;
    document.documentElement.toggleAttribute('data-rivo-ai-short', (window.visualViewport?.height || innerHeight) / scale < 450);
    document.documentElement.toggleAttribute('data-rivo-ai-compact', (window.visualViewport?.height || innerHeight) / scale < 600);
    variable('--rivo-ai-toolbar-height', `${Math.ceil(toolbar.getBoundingClientRect().height / scale)}px`);
    variable('--rivo-ai-viewport-width', `${Math.floor((window.visualViewport?.width || innerWidth) / scale)}px`);
    const measuredComposer = composerFooter || composer;
    if (measuredComposer) variable('--rivo-ai-composer-height', `${Math.ceil(measuredComposer.getBoundingClientRect().height / scale)}px`);
    const viewport = window.visualViewport;
    const height = (viewport?.height || innerHeight) / scale;
    const width = (viewport?.width || innerWidth) / scale;
    const top = (viewport?.offsetTop || 0) / scale;
    variable('--rivo-ai-viewport-height', `${Math.floor(height)}px`);
    variable('--rivo-ai-viewport-bottom', `${Math.floor(top + height)}px`);
    variable('--rivo-ai-dialog-top', `${top + height / 2}px`);
    variable('--rivo-ai-dialog-left', `${(viewport?.offsetLeft || 0) / scale + width / 2}px`);
    variable('--rivo-ai-menu-left', `${Math.max(16,width - 296)}px`);
    variable('--rivo-ai-menu-bottom', `${top + height * .77}px`);
    variable('--rivo-ai-model-top', `${top + height * .25}px`);
  }
  function setMore(open, focus = true) {
    moreOpen = open && !!menuPanel?.isConnected;
    if (menuPanel) menuPanel.hidden = !moreOpen;
    moreButton?.setAttribute('aria-expanded', String(moreOpen));
    if (focus) {
      if (moreOpen) [...menuPanel.querySelectorAll('button')].find(node => !node.hidden && available(node))?.focus({preventScroll:true});
      else moreButton?.focus({preventScroll:true});
    }
  }
  function setHistory(open) {
    if (open) setMore(false, false);
    historyOpen = open && !!sidebar;
    document.documentElement.toggleAttribute('data-rivo-ai-history', historyOpen);
    inert(main, historyOpen);
    if (composer && !main.contains(composer)) inert(composerFooter || composer, historyOpen);
    inert(toolbar, historyOpen);
    if (sidebar) {
      if (!originalInert.has(sidebar)) originalInert.set(sidebar, sidebar.inert);
      sidebar.inert = historyOpen ? false : originalInert.get(sidebar);
      if (historyOpen) {
        mark(sidebar, 'role', 'dialog');
        mark(sidebar, 'aria-label', text().history);
        mark(sidebar, 'aria-modal', 'true');
      } else {
        for (const attr of ['role', 'aria-label', 'aria-modal']) unmark(sidebar, attr);
      }
    }
    actionButtons.history?.setAttribute('aria-expanded', String(historyOpen));
    if (historyOpen) closeButton?.focus();
    else moreButton?.focus();
  }
  function activate(name) {
    if (name === 'history') {
      status.textContent = '';
      const account = findAction('account');
      if (account && loginLabel.test(label(account)) &&
          ![...sidebar?.querySelectorAll('a[href]') || []].some(isConversationLink)) {
        status.textContent = text().historyLogin;
        return;
      }
      if (sidebar && historyContainerVisible()) { setHistory(true); return; }
      const open = historyOpener();
      const controlled = open && document.getElementById(open.getAttribute('aria-controls') || '');
      const confirmedOpener = sidebar || (controlled && (controlled.matches(historyRegion) ||
        historyLabel.test(controlled.getAttribute('aria-label')?.trim() || ''))) ||
        (account && !loginLabel.test(label(account)) && open?.matches('[data-testid="open-sidebar-button"]'));
      if (!available(open) || !confirmedOpener) { status.textContent = text().missing; return; }
      pendingHistory = true;
      open.click();
      schedule();
      clearTimeout(historyTimer);
      historyTimer = setTimeout(() => {
        if (!pendingHistory) return;
        pendingHistory = false;
        status.textContent = text().missing;
      }, 2000);
      return;
    }
    const target = findAction(name);
    if (!available(target)) { status.textContent = text().missing; return; }
    if (name === 'account' && !loginLabel.test(label(target))) {
      status.textContent = '';
      const revealSidebar = !historyOpen && sidebar?.contains(target);
      if (revealSidebar) setHistory(true);
      chooseProfileLogout(target, () => {
        if (!status?.isConnected) return;
        if (revealSidebar && historyOpen) setHistory(false);
        status.textContent = text().missing;
      });
      return;
    }
    if (name === 'newChat') setHistory(false);
    // User-initiated activation of the service's original React control.
    target.click();
  }
  function buildToolbar() {
    if (toolbar?.isConnected) return;
    toolbar = element('section', '', 'rivo-ai-toolbar');
    toolbar.setAttribute('data-rivo-ai-ui', '');
    toolbar.setAttribute('data-rivo-web-preserve', '');
    moreButton = element('button', '⋯', 'rivo-ai-more');
    moreButton.type = 'button';
    moreButton.setAttribute('data-rivo-ai-ui', '');
    moreButton.setAttribute('data-rivo-web-preserve', '');
    moreButton.setAttribute('aria-label', text().more);
    moreButton.setAttribute('title', text().more);
    moreButton.setAttribute('aria-haspopup', 'menu');
    moreButton.setAttribute('aria-expanded', 'false');
    moreButton.setAttribute('aria-controls', 'rivo-ai-more-menu');
    moreButton.addEventListener('click', event => { event.stopPropagation(); setMore(!moreOpen); });
    moreButton.addEventListener('keydown', event => {
      if (event.key === 'ArrowDown' || event.key === 'ArrowUp') { event.preventDefault(); setMore(true); }
    });
    menuPanel = element('div', '', 'rivo-ai-menu');
    menuPanel.id = 'rivo-ai-more-menu';
    menuPanel.hidden = true;
    menuPanel.setAttribute('role', 'menu');
    menuPanel.setAttribute('aria-label', text().more);
    for (const name of ['account','newChat','history','model']) {
      const button = element('button', name === 'account' ? text().login : text()[name]);
      button.type = 'button';
      button.setAttribute('role', 'menuitem');
      button.addEventListener('click', () => { setMore(false); activate(name); });
      if (name === 'history') { button.setAttribute('aria-haspopup', 'dialog'); button.setAttribute('aria-expanded', 'false'); }
      actionButtons[name] = button;
      menuPanel.appendChild(button);
    }
    const platforms = element('button', text().platforms);
    platforms.type = 'button';
    platforms.setAttribute('role', 'menuitem');
    platforms.addEventListener('click', () => {
      setMore(false);
      location.assign('rivo-browser://ai-home');
    });
    actionButtons.platforms = platforms;
    menuPanel.appendChild(platforms);
    status = element('p', '', 'rivo-ai-status');
    status.setAttribute('role', 'status');
    chatHeading = createChatTitle();
    modePicker = createChatModePicker(() => config.language, () => setMore(false,false));
    toolbar.append(chatHeading, menuPanel, status, modePicker.dialog);
    document.body.appendChild(toolbar);
    resizeObserver = new ResizeObserver(measure);
    resizeObserver.observe(toolbar);
    measure();
  }
  function stylesheet() {
    const p = chatPalette(config.palette);
    const panel = /^#[0-9a-f]{6}$/i.test(p.surface) ? `${p.surface}CC` : p.surface;
    const root = 'html[data-rivo-easy-ai]';
    const home = `${root}:has(rivo-chat-editor):has(.rivo-ai-chat-title[data-rivo-ai-intro])`;
    const auth = `${root} #mobile-auth-dialog[open]`;
    const chatDialog = `${root} :is(dialog[open],[role="dialog"][aria-modal="true"]):not(#mobile-auth-dialog,#mobile-new-chat-dialog,#rivo-ai-mode-dialog,[data-rivo-ai-sidebar])`;
    const authSheet = `${auth} > div > div > section`;
    return `
      ${root} { --rivo-ai-bg:${p.bg}; --rivo-ai-surface:${p.surface}; --rivo-ai-text:${p.text}; --rivo-ai-edge:${p.edge}; --rivo-ai-accent:${p.link}; --rivo-ai-toolbar-height:160px;
        --main-surface-primary:transparent; --sidebar-surface-primary:${p.surface}; --message-surface:${p.surface};
        --bg-primary:transparent; --bg-secondary:${p.surface}; --color-surface:transparent; --color-surface-secondary:${p.surface}; --color-text:${p.text}; --color-text-secondary:${p.text};
        background:transparent!important; color:${p.text}!important; }
      ${root} body, ${root} [data-rivo-ai-canvas] { background:transparent!important; box-shadow:none!important; }
      ${root}::before, ${root}::after, ${root} body::before, ${root} body::after,
      ${root} [data-rivo-ai-canvas]::before, ${root} [data-rivo-ai-canvas]::after { background:transparent!important; box-shadow:none!important; border-color:transparent!important; }
      ${root} [data-rivo-ai-composer-shell] { padding:0!important; margin:0!important; row-gap:0!important; }
      ${root} [data-rivo-ai-main] { box-sizing:border-box!important; padding-top:calc(var(--rivo-ai-toolbar-height) + 12px)!important; min-width:0!important; border:0!important; }
      ${root}:not([data-rivo-ai-mobile]):has(.rivo-ai-chat-title[data-rivo-ai-title-home]):not(:has(.rivo-ai-status:not(:empty)))
      [data-rivo-ai-main] { padding-top:12px!important; }
      ${root} [data-rivo-ai-main] > header, ${root} [data-rivo-ai-site-header] { position:relative!important; inset:auto!important; min-height:56px!important; height:auto!important; flex-wrap:wrap!important; background:transparent!important; }
      ${root} [data-rivo-ai-site-header] button { font-size:20px!important; min-height:56px!important; min-width:56px!important; }
      ${root} [data-rivo-ai-site-header] { font-size:22px!important; }
      ${root} [data-rivo-ai-site-header] button { border-radius:14px!important; }
      ${root} [data-rivo-ai-guest-header], ${root} [data-rivo-ai-work-switcher], ${root} [data-rivo-ai-temporary-switcher] { display:none!important; }
      ${root} [data-rivo-ai-secondary-nav], ${root} [data-rivo-ai-dictation] { display:none!important; }
      ${root} .rivo-ai-toolbar { width:var(--rivo-ai-viewport-width,100%)!important; box-sizing:border-box!important; position:fixed!important; inset:0 0 auto!important; z-index:40!important; display:grid!important; grid-template-columns:minmax(0,1fr) auto!important; align-items:center!important; gap:12px!important; padding:16px 24px!important; background:transparent!important; color:${p.text}!important; }
      ${root} .rivo-ai-toolbar button, ${root} .rivo-ai-close { box-sizing:border-box!important; min-width:0!important; min-height:64px!important; padding:12px!important; border:1px solid ${p.edge}!important; border-radius:16px!important; background:${p.surface}!important; color:${p.text}!important; -webkit-text-fill-color:${p.text}!important; font:600 22px/1.4 system-ui!important; white-space:normal!important; cursor:pointer; }
      ${root} .rivo-ai-toolbar:has(> .rivo-ai-status:empty) { padding:0!important; min-height:0!important; }
      ${chatMenuCSS(root,p)}
      ${chatModeCSS(root,p)}
      ${chatTitleCSS(root,p)}
      ${root}:has([data-rivo-ai-intro]) [data-rivo-ai-main] h1:has([data-headline]) {display:none!important;}
      ${gptComposerLayout(root,p)}
      ${root} [data-rivo-provider-model] { opacity:0!important;pointer-events:none!important; }
      ${root} .rivo-ai-toolbar .rivo-ai-menu {
        inset:var(--rivo-ai-menu-bottom,75%) auto auto var(--rivo-ai-menu-left,16px)!important;
        transform:translateY(-100%)!important;max-height:calc(var(--rivo-ai-viewport-height,100dvh) * .7)!important;
      }
      ${root}:has([data-rivo-provider-model][aria-expanded="true"]) [data-radix-popper-content-wrapper]:has(> [role="menu"]) {
        inset:var(--rivo-ai-model-top,25%) auto auto var(--rivo-ai-menu-left,16px)!important;
        transform:none!important;max-width:calc(var(--rivo-ai-viewport-width,100%) - 32px)!important;
      }
      ${root}:has([data-rivo-provider-model][aria-expanded="true"]) [data-radix-popper-content-wrapper] > [role="menu"] {
        max-height:calc(var(--rivo-ai-viewport-height,100dvh) * .68)!important;overflow:auto!important;
      }
      ${root} .rivo-ai-toolbar [hidden], ${root} [data-empty-composer-help],
      ${root} [data-trending-slot]:has([data-empty-composer-help]):not(:has(button:not([data-empty-composer-help]),a[href],input,textarea)) { display:none!important; }
      ${root} .rivo-ai-toolbar button:disabled { opacity:.45!important; cursor:default; }
      ${root} .rivo-ai-status { grid-column:1 / -1!important; margin:0!important; font-size:18px!important; line-height:1.5!important; }
      ${root} .rivo-ai-status:empty { display:none!important; }
      ${root} [data-rivo-ai-editor] { box-sizing:border-box!important; font:400 24px/1.45 system-ui!important; min-height:var(--rivo-ai-control-height,48px)!important; border:0!important; max-height:var(--rivo-ai-editor-max-height,120px)!important; padding:4px 0!important; overflow-y:auto!important; caret-color:${p.link}!important; color:${p.text}!important; -webkit-text-fill-color:${p.text}!important; }
      ${root} [data-rivo-ai-editor] :is(p,span) { font-size:inherit!important; line-height:inherit!important; }
      ${root} [data-rivo-ai-composer] { padding:8px!important; margin:0!important; min-height:0!important; height:auto!important; border:1px solid ${p.edge}!important; border-radius:16px!important; background:${panel}!important; box-shadow:none!important; }
      ${root} [data-rivo-ai-control] { box-sizing:border-box!important; aspect-ratio:auto!important; width:auto!important; min-width:72px!important; min-height:var(--rivo-ai-control-height,48px)!important; height:auto!important; padding:8px!important; display:inline-flex!important; gap:6px!important; align-items:center!important; justify-content:center!important; border-radius:14px!important; font:600 18px/1.4 system-ui!important; }
      ${root} [data-rivo-ai-control]::before { display:none!important; }
      ${root} [data-rivo-ai-control]::after { content:attr(data-rivo-ai-label)!important; position:static!important; background:none!important; font:inherit!important; color:inherit!important; -webkit-text-fill-color:inherit!important; }
      ${root} :is([data-rivo-ai-control="attach"],[data-rivo-ai-wave]) { box-sizing:border-box!important; width:var(--rivo-ai-control-height,48px)!important; min-width:var(--rivo-ai-control-height,48px)!important; height:var(--rivo-ai-control-height,48px)!important; min-height:var(--rivo-ai-control-height,48px)!important; margin:0!important; padding:8px!important; border:1px solid ${p.edge}!important; border-radius:50%!important; background:transparent!important; color:${p.text}!important; display:inline-flex!important; align-items:center!important; justify-content:center!important; }
      ${root} [data-rivo-ai-control="attach"] { font-size:0!important; }
      ${root} :is([data-rivo-ai-control="attach"],[data-rivo-ai-wave])::before, ${root} :is([data-rivo-ai-control="attach"],[data-rivo-ai-wave])::after { display:none!important; }
      ${root} :is([data-rivo-ai-control="attach"],[data-rivo-ai-wave]) svg { width:24px!important; height:24px!important; flex:none!important; }
      ${root} [data-rivo-ai-control="send"], ${root} [data-rivo-ai-control="stop"] { margin:0!important; margin-inline-start:8px!important; background:${p.link}!important; color:${p.bg}!important; -webkit-text-fill-color:${p.bg}!important; }
      ${root} :is([data-rivo-ai-control="send"],[data-rivo-ai-control="stop"]) :is(svg,[data-rivo-web-icon-fill]) { color:${p.bg}!important; fill:${p.bg}!important; }
      ${root} :is([data-rivo-ai-control="send"],[data-rivo-ai-control="stop"]) [data-rivo-web-icon-stroke] { stroke:${p.bg}!important; }
      ${root} :is([data-message-author-role],[data-assistant-markdown],[data-user-message-bubble],main article .markdown,main article .prose) { font-size:24px!important; line-height:1.85!important; overflow-wrap:anywhere; }
      ${root} :is([data-message-author-role],[data-assistant-markdown],[data-user-message-bubble],main article .markdown,main article .prose) :is(p,li,blockquote) { font-size:inherit!important; line-height:inherit!important; }
      ${root} :is([data-message-author-role="user"],[data-user-message-bubble]) { padding:18px!important; border-radius:18px!important; background:${p.surface}!important; }
      ${root} [data-rivo-ai-sidebar] { display:none!important; }
      ${root}[data-rivo-ai-history] [data-rivo-ai-sidebar] { transform:none!important; translate:none!important; visibility:visible!important; pointer-events:auto!important; position:fixed!important; inset:0!important; z-index:60!important; display:flex!important; flex-direction:column!important; width:var(--rivo-ai-viewport-width,100%)!important; max-width:none!important; min-width:0!important; height:var(--rivo-ai-viewport-height,100dvh)!important; background:${p.bg}!important; overflow-y:auto!important; padding:20px!important; box-sizing:border-box!important; }
      ${root}[data-rivo-ai-history] [data-rivo-ai-sidebar] :is(nav,[role="navigation"]) { width:100%!important; max-width:none!important; }
      ${root}[data-rivo-ai-history] [data-rivo-ai-sidebar] :is(button,a[href]) { min-height:64px!important; height:auto!important; font-size:22px!important; line-height:1.6!important; white-space:normal!important; padding-block:12px!important; }
      ${root}[data-rivo-ai-history] [data-rivo-ai-sidebar] nav > :is(button,a[href]) { border:0!important; border-bottom:1px solid ${p.edge}!important; border-radius:0!important; text-decoration:none!important; text-align:start!important; padding:16px 12px!important; }
      ${root}[data-rivo-ai-history] .rivo-ai-close { position:sticky!important; top:0!important; z-index:2!important; flex:none!important; width:100%!important; margin-bottom:20px!important; }
      ${root} :is([role="menu"],[role="dialog"]) { background-color:${p.surface}!important; color:${p.text}!important; }
      ${chatDialog} {
        box-sizing:border-box!important;min-width:0!important;min-height:0!important;
        max-width:calc(var(--rivo-ai-viewport-width,100vw) - 24px)!important;
        max-height:calc(var(--rivo-ai-viewport-height,100dvh) - 24px)!important;
        overflow:auto!important;overscroll-behavior:contain;
      }
      ${chatDialog}.codex-dialog {
        position:fixed!important;inset:var(--rivo-ai-dialog-top,50%) auto auto var(--rivo-ai-dialog-left,50%)!important;
        margin:0!important;translate:-50% -50%!important;transform:none!important;
      }
      ${root} :is([role="menuitem"],[role="menu"] button,[role="dialog"] button) { min-height:56px!important; height:auto!important; font-size:20px!important; line-height:1.6!important; white-space:normal!important; }
      ${root} :is(button,a[href],textarea,[contenteditable="true"]):focus-visible { outline:3px solid ${p.link}!important; outline-offset:3px!important; }
      ${root}[data-rivo-ai-mobile] body { width:var(--rivo-ai-viewport-width)!important; height:var(--rivo-ai-viewport-height)!important; overflow:hidden!important; }
      ${root}[data-rivo-ai-mobile] :is([data-rivo-ai-canvas],[data-rivo-ai-mobile-path]) { box-sizing:border-box!important; min-width:0!important; max-width:100%!important; width:100%!important; height:auto!important; min-height:0!important; background-color:transparent!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-main] { position:fixed!important; top:var(--rivo-ai-toolbar-height)!important; left:0!important; width:var(--rivo-ai-viewport-width)!important; height:calc(var(--rivo-ai-viewport-height) - var(--rivo-ai-toolbar-height) - var(--rivo-ai-composer-height,120px))!important; padding:16px!important; overflow:auto!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-main] > * { max-width:100%!important; min-width:0!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-footer] > span[aria-hidden="true"]:empty { display:none!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-footer] { transform:none!important; position:fixed!important; inset:auto auto 0 0!important; width:var(--rivo-ai-viewport-width)!important; max-height:60%!important; overflow:auto!important; padding:4px 12px!important; background:transparent!important; z-index:30!important; }
      ${root} [data-rivo-ai-legal] { display:none!important; }
      ${root} :is([data-octane-recurring-login-banner],[data-octane-product-card]) { display:none!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-composer] { background:${panel}!important; display:flex!important; flex-wrap:wrap!important; gap:4px 8px!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-input-row] { flex:1 0 100%!important; position:relative!important; grid-area:auto!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-editor] { order:-1!important; resize:none!important; min-height:var(--rivo-ai-control-height,48px)!important; }
      ${root}[data-rivo-ai-mobile] textarea[data-rivo-ai-editor] { height:var(--rivo-ai-input-height,48px)!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-control-wrap] { display:contents!important; }
      ${root}[data-rivo-ai-mobile] :is([data-rivo-ai-control],[data-rivo-ai-wave]) { position:relative!important; inset:auto!important; flex:0 0 auto!important; }
      ${root}[data-rivo-ai-mobile] :is(.rivo-ai-mode:not([hidden]),.rivo-ai-more) { margin-inline-start:auto!important; }
      ${root}[data-rivo-ai-mobile] .rivo-ai-mode:not([hidden]) + .rivo-ai-more {margin-inline-start:0!important;}
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu] { position:fixed!important; inset:auto 12px calc(var(--rivo-ai-composer-height,120px) + 8px) auto!important; transform:none!important; max-width:calc(var(--rivo-ai-viewport-width) - 24px)!important; max-height:calc(var(--rivo-ai-viewport-height) - var(--rivo-ai-composer-height,120px) - var(--rivo-ai-toolbar-height) - 16px)!important; overflow:auto!important; box-sizing:border-box!important; background:${p.surface}!important; border:1px solid ${p.edge}!important; border-radius:16px!important; z-index:45!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu] nav { background:transparent!important; border:0!important; box-shadow:none!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu]::before, ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu]::after,
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu] nav::before, ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu] nav::after { display:none!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu] button { min-height:48px!important; font-size:20px!important; color:${p.text}!important; background:transparent!important; }
      ${root}[data-rivo-ai-mobile] [data-rivo-ai-attach-menu] button * { color:${p.text}!important; -webkit-text-fill-color:${p.text}!important; background-color:transparent!important; }
      ${root}[data-rivo-ai-mobile] #mobile-new-chat-dialog[open] { inset:0!important; margin:0!important; width:var(--rivo-ai-viewport-width)!important; height:var(--rivo-ai-viewport-height)!important; max-height:var(--rivo-ai-viewport-height)!important; overflow:auto!important; transform:none!important; }
      ${root}:has(#mobile-auth-dialog[open] > div > div > section) :is([data-rivo-ai-main],[data-rivo-ai-footer],.rivo-ai-toolbar,.rivo-ai-more) {
        visibility:hidden!important;
      }
      ${auth}::backdrop { background:transparent!important; }
      ${auth} {
        position:fixed!important; inset:0 auto auto 0!important; display:flex!important; flex-direction:column!important;
        margin:0!important; border:0!important; border-radius:0!important; box-shadow:none!important;
        width:var(--rivo-ai-viewport-width,100vw)!important; max-width:none!important;
        height:var(--rivo-ai-viewport-height,100dvh)!important; max-height:var(--rivo-ai-viewport-height,100dvh)!important;
        min-height:0!important; box-sizing:border-box!important; transform:none!important;
        padding:24px 18px!important; overflow:auto!important; overscroll-behavior:contain;
        background:${config.palette === 'light' ? p.bg : 'transparent'}!important;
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
        background:#CCE7D3!important; border-color:#CCE7D3!important; color:#14271E!important; -webkit-text-fill-color:#14271E!important;
        font-weight:700!important;
      }
      ${authSheet} [data-rivo-auth-action="dial-code"] {
        min-height:56px!important; width:100%!important; padding-inline:14px!important; font-size:18px!important;
      }
      ${authSheet} [data-rivo-auth-action="close"] { display:none!important; }
      ${authSheet} :is(button,input,a[href]):focus-visible { outline:3px solid ${p.link}!important; outline-offset:-3px!important; }
      ${root}[data-rivo-ai-short] [data-rivo-ai-footer] { max-height:calc(var(--rivo-ai-viewport-height) - var(--rivo-ai-toolbar-height) - 12px)!important; }
      ${root}[data-rivo-ai-compact] .rivo-ai-toolbar:has(> .rivo-ai-status:not(:empty)) { padding-top:8px!important; padding-bottom:8px!important; }
      ${root}[data-rivo-ai-compact] .rivo-ai-menu button { min-height:52px!important; font-size:20px!important; }
      @media(max-width:480px) { ${root} .rivo-ai-toolbar { padding-inline:16px!important; } ${root} .rivo-ai-menu { right:16px!important; width:min(280px,calc(100% - 32px))!important; } }
      ${home} [data-rivo-ai-composer] {
        position:fixed!important;inset:auto auto max(12px,calc(100% - var(--rivo-ai-viewport-bottom,100%) + 12px)) var(--rivo-ai-dialog-left,50%)!important;
        margin:0!important;transform:translateX(-50%)!important;z-index:20!important;
        width:min(720px,calc(var(--rivo-ai-viewport-width,100%) - 24px))!important;
      }
      ${home} .rivo-ai-chat-title[data-rivo-ai-intro] {
        position:fixed!important;left:0!important;right:0!important;width:var(--rivo-ai-viewport-width,100%)!important;
      }
      ${home} [data-home-below-composer]:not(:has(dialog[open],[aria-modal="true"],[role="alert"])) {display:none!important;}
      @media(prefers-reduced-motion:reduce) { ${root} * { scroll-behavior:auto!important; } }
    `;
  }
  function restore() {
    setMore(false, false);
    pendingHistory = false;
    clearTimeout(historyTimer);
    if (historyOpen) setHistory(false);
    for (const [node, attributes] of marked) for (const [attribute, value] of attributes) {
      if (value === null) node.removeAttribute(attribute); else node.setAttribute(attribute, value);
    }
    marked.clear();
    for (const [node, value] of originalInert) node.inert = value;
    originalInert.clear();
    for (const [name,[value,priority]] of presentationVariables) {
      if (value) document.documentElement.style.setProperty(name,value,priority);
      else document.documentElement.style.removeProperty(name);
    }
    presentationVariables.clear();
    for (const [editor,[value,priority]] of editorHeights) {
      if (value) editor.style.setProperty('--rivo-ai-input-height', value, priority);
      else editor.style.removeProperty('--rivo-ai-input-height');
    }
    editorHeights.clear();
    resizeObserver?.disconnect();
    document.documentElement.removeAttribute('data-rivo-easy-ai');
    document.documentElement.removeAttribute('data-rivo-ai-history');
    document.documentElement.removeAttribute('data-rivo-ai-mobile');
    document.documentElement.removeAttribute('data-rivo-ai-compact');
    document.documentElement.removeAttribute('data-rivo-ai-short');
    modePicker?.close(); modePicker?.button.remove(); modePicker = null;
    toolbar?.remove(); moreButton?.remove(); closeButton?.remove(); style?.remove();
    toolbar = chatHeading = closeButton = style = moreButton = menuPanel = sidebar = activeAuthDialog = authMethodRow = null;
  }
  function dismissPromotions() {
    if (!config.enabled || !document.documentElement.hasAttribute('data-rivo-easy-ai')) return;
    const sheet = document.querySelector(
      '#beacon-content-sheet[open], [role="dialog"].beacon-modal-auth_app_install_turn_count_banner');
    if (!sheet) { dismissingPromotion = null; return; }
    if (sheet === dismissingPromotion) return;
    const stayOnWeb = [...sheet.querySelectorAll('button')].find(node =>
      /^(?:웹에서 계속하기|Continue (?:on|in) (?:the )?(?:web|browser)|Stay on (?:the )?web|(?:ウェブ|Web|ブラウザ|ブラウザー)で(?:続ける|続行))$/i.test(label(node)));
    // Use the provider's explicit web alternative so its modal/inert state closes too.
    if (available(stayOnWeb)) { dismissingPromotion = sheet; stayOnWeb.click(); }
  }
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
  function findParts() {
    const main = document.querySelector('main,[role="main"]');
    const editor = [...document.querySelectorAll('#prompt-textarea,#mobile-composer-prompt,main [role="textbox"][contenteditable="true"],main textarea')].find(visible);
    return {main, editor};
  }
  function confirmStartup(main, editor) {
    if (startupComplete || document.readyState === 'loading' || serviceSidebarOpen() ||
        (main === startupMain && editor === startupEditor)) return;
    clearTimeout(stableTimer);
    startupMain = main;
    startupEditor = editor;
    stableTimer = setTimeout(() => {
      const current = findParts();
      if (current.main === main && current.editor === editor && !serviceSidebarOpen() &&
          document.documentElement.hasAttribute('data-rivo-easy-ai') && document.readyState !== 'loading') startupComplete = true;
      else { startupMain = startupEditor = null; schedule(); }
    }, 1000);
  }
  function refresh() {
    timer = undefined;
    for (const node of marked.keys()) if (!node.isConnected) { resizeObserver?.unobserve(node); marked.delete(node); originalInert.delete(node); editorHeights.delete(node); }
    if (!config.enabled || /^\/(?:auth|api|backend-api)(?:\/|$)/.test(location.pathname)) {
      startupComplete = true;
      if (style) restore();
      return;
    }
    const parts = findParts();
    if (!parts.main || !parts.editor) {
      if (style && document.querySelector('#mobile-auth-dialog[open]')) {
        styleAuthDialog();
        measure();
        return;
      }
      clearTimeout(stableTimer);
      startupMain = startupEditor = null;
      if (style) {
        missingSince ??= performance.now();
        if (performance.now() - missingSince < 1000) schedule();
        else restore();
      }
      return;
    }
    missingSince = undefined;
    if (!document.body) return;
    main = parts.main;
    const editor = parts.editor;
    if (!style) { style = element('style'); style.id = 'rivo-easy-ai-style'; style.textContent = stylesheet(); document.documentElement.appendChild(style); }
    document.documentElement.setAttribute('data-rivo-easy-ai', '');
    dismissPromotions();
    buildToolbar();
    // Guest conversations can stay on /, so the transcript determines this state.
    const hasConversation = !!main.querySelector('[data-message-author-role="user"],[data-message-author-role="assistant"],[data-message-role="user"],[data-message-role="assistant"],[data-user-message-bubble],[data-assistant-markdown]');
    const introduction = location.pathname === '/' && !hasConversation
      ? chatIntroduction(config.language)
      : null;
    updateChatTitle(chatHeading, 'GPT', /^\/(?:g\/[^/]+\/)?c\/[^/]+\/?$/.test(location.pathname),
      'nav a[href], aside a[href], [data-testid="chat-history"] a[href]', config.logos?.gpt, introduction);
    styleAuthDialog();
    mark(main, 'data-rivo-ai-main');
    mark(editor, 'data-rivo-ai-editor');
    const form = editor.closest('form') || editor.closest('[data-type="unified-composer"]');
    composer = form;
    const mobile = editor.id === 'mobile-composer-prompt';
    document.documentElement.toggleAttribute('data-rivo-ai-mobile', mobile);
    const nextFooter = mobile ? editor.closest('footer') : null;
    if (composerFooter && composerFooter !== nextFooter) resizeObserver?.unobserve(composerFooter);
    composerFooter = nextFooter;
    if (mobile) {
      mark(composerFooter, 'data-rivo-ai-footer');
      if (composerFooter) resizeObserver?.observe(composerFooter);
      for (let node = editor; node && node !== document.body; node = node.parentElement) {
        mark(node, 'data-rivo-ai-mobile-path');
        if (node === form) continue;
        if (form?.contains(node) && getComputedStyle(node).display !== 'contents') mark(node, 'data-rivo-ai-input-row');
      }
    }
    if (mobile) {
      for (const header of document.querySelectorAll('header')) {
        if (header.closest('dialog,[role="dialog"],aside') || main.contains(header)) continue;
        const account = findAction('account', header);
        if (account && /^(?:로그인|Log in|Sign in|ログイン)$/i.test(label(account))) mark(header, 'data-rivo-ai-guest-header');
        else unmark(header, 'data-rivo-ai-guest-header');
      }
    }
    for (const legal of document.querySelectorAll('[data-privacy-positioner]')) {
      // Keep the hidden notice marked on later refreshes; visibility is false by design.
      if (!main.contains(legal) && !legal.closest('dialog,[role="dialog"]')) mark(legal, 'data-rivo-ai-legal');
      else unmark(legal, 'data-rivo-ai-legal');
    }
    mark(form, 'data-rivo-ai-composer');
    for (let node = form?.parentElement; node && node !== document.body; node = node.parentElement) {
      mark(node, 'data-rivo-ai-canvas');
      if (composerFooter && node !== composerFooter && composerFooter.contains(node)) mark(node, 'data-rivo-ai-composer-shell');
    }
    fitEditor(editor);
    for (const name of ['attach','send','stop']) {
      const node = form && findAction(name, form);
      if (node) {
        mark(node, 'data-rivo-ai-control', name); mark(node, 'data-rivo-ai-label', text()[name]);
        if (mobile) for (let parent = node.parentElement; parent && parent !== form && !parent.contains(editor); parent = parent.parentElement) mark(parent, 'data-rivo-ai-control-wrap');
        if (name === 'attach') {
          if (moreButton.nextElementSibling !== node) node.before(moreButton);
          if (modePicker.button.nextElementSibling !== moreButton) moreButton.before(modePicker.button);
        }
        if (mobile && name === 'attach') for (const nav of node.parentElement.querySelectorAll('nav')) {
          for (let popup = nav; popup && popup !== node.parentElement; popup = popup.parentElement) {
            if (getComputedStyle(popup).position === 'fixed') { mark(popup, 'data-rivo-ai-attach-menu'); break; }
          }
        }
      }
    }
    const voice = form && findAction('voice', form);
    const attach = form && findAction('attach', form);
    const send = form && (findAction('stop', form) || findAction('send', form));
    if (form && attach && !mobile) {
      mark(form, 'data-rivo-chat-card');
      if (available(send) && send && !send.hidden && send.getAttribute('aria-hidden') !== 'true') mark(form,'data-rivo-chat-submit');
      else unmark(form,'data-rivo-chat-submit');
      mark(editor, 'data-rivo-chat-field');
      markChatPath(form,editor,mark);
      for (const [kind, button] of [['attach',attach],['voice',voice],['send',send]]) {
        if (!button) continue;
        mark(button, 'data-rivo-chat-action',kind);
        markChatPath(form,button,mark);
      }
      markChatPath(form,moreButton,mark);
    }
    if (voice) {
      mark(voice, 'data-rivo-ai-wave');
      if (mobile) for (let parent = voice.parentElement; parent && parent !== form && !parent.contains(editor); parent = parent.parentElement) mark(parent, 'data-rivo-ai-control-wrap');
    }
    // Keep the provider's separate waveform voice-chat control; hide dictation only.
    for (const node of form ? originals(form) : []) {
      if (patterns.dictation.test(label(node))) mark(node, 'data-rivo-ai-dictation');
      else unmark(node, 'data-rivo-ai-dictation');
    }
    for (let node = main; node && node !== document.body; node = node.parentElement) mark(node, 'data-rivo-ai-canvas');
    const header = main.querySelector('header');
    mark(header, 'data-rivo-ai-site-header');
    if (header) for (const node of header.querySelectorAll('button')) {
      if (patterns.openSidebar.test(label(node))) mark(node, 'data-rivo-ai-secondary-nav');
    }
    const nextSidebar = historyOpen && sidebar?.isConnected ? sidebar : findHistorySidebar();
    if (sidebar !== nextSidebar) {
      if (historyOpen) setHistory(false);
      unmark(sidebar, 'data-rivo-ai-sidebar');
      closeButton?.remove();
      sidebar = nextSidebar;
    }
    // The provider can restore its menu even for guests who have no saved chats.
    // Let the original close action clear the inert state from the composer.
    dismissServiceSidebar();
    if (sidebar) {
      mark(sidebar, 'data-rivo-ai-sidebar');
      if (!closeButton || !sidebar.contains(closeButton)) {
        closeButton = element('button', text().back, 'rivo-ai-close');
        closeButton.type = 'button'; closeButton.setAttribute('data-rivo-ai-ui', '');
        closeButton.addEventListener('click', () => setHistory(false));
        sidebar.prepend(closeButton);
      }
      if (pendingHistory && historyContainerVisible()) {
        pendingHistory = false;
        clearTimeout(historyTimer);
        setHistory(true);
      }
    }
    actionButtons.newChat.hidden = !hasConversation;
    const switcher = document.querySelector(workSwitcher);
    const entries = [...switcher?.querySelectorAll('button[aria-pressed]') || []];
    const work = entries.find(button => /^(?:Work|작업|仕事)$/i.test(label(button)));
    const chat = entries.find(button => button !== work);
    const temporary = originals().find(button => button.matches('button[aria-label]') &&
      /^(?:임시 채팅(?: 끄기| 켜기)?|Temporary chat|(?:Turn off|Exit) temporary chat|一時チャット(?:を終了)?)$/i.test(button.getAttribute('aria-label') || ''));
    const isTemporary = activeTemporaryMode(temporary) || new URLSearchParams(location.search).get('temporary-chat') === 'true';
    modePicker.update(isTemporary ? 'temporary' : work?.getAttribute('aria-pressed') === 'true' ? 'Work' : 'chat', [
      ['chat', isTemporary ? temporary : chat], ['Work',work], ['temporary',temporary]
    ]);
    if (work && chat) mark(switcher,'data-rivo-ai-work-switcher');
    if (temporary && !modePicker.button.hidden) mark(temporary,'data-rivo-ai-temporary-switcher');
    const model = findAction('model');
    actionButtons.model.hidden = !available(model) || !visible(model);
    if (!actionButtons.model.hidden) {
      mark(model, 'data-rivo-provider-model');
      mark(model, 'tabindex', '-1');
      mark(model, 'aria-hidden', 'true');
      if (form?.hasAttribute('data-rivo-chat-card')) markChatPath(form,model,mark);
    }
    measure();
    confirmStartup(main, editor);
    if (actionButtons.platforms.textContent !== text().platforms) actionButtons.platforms.textContent = text().platforms;
    for (const name of ['newChat','history','account']) {
      const target = name === 'history' ? null : findAction(name);
      actionButtons[name].disabled = name !== 'history' && !available(target);
      const title = name === 'account' ? (target && !loginLabel.test(label(target)) ? text().logout : text().login) : text()[name];
      if (actionButtons[name].textContent !== title) actionButtons[name].textContent = title;
    }
  }
  function schedule() { if (!timer && config.enabled) timer = setTimeout(refresh, 120); }
  window.__rivoEasyAI = {ready() { return startupComplete; }, back() {
    if (modePicker?.close()) return true;
    if (moreOpen) { setMore(false); return true; }
    const model = findAction('model');
    const modelMenuId = model?.getAttribute('aria-controls');
    const modelMenu = modelMenuId && document.getElementById(modelMenuId);
    if (model?.getAttribute('aria-expanded') === 'true' && modelMenu?.matches('[role="menu"]')) {
      modelMenu.dispatchEvent(new KeyboardEvent('keydown', {key:'Escape', code:'Escape', bubbles:true, cancelable:true}));
      return true;
    }
    const dialog = [...document.querySelectorAll('dialog[open]')].filter(visible).at(-1);
    if (dialog) {
      const authClose = dialog.id === 'mobile-auth-dialog' && dialog.querySelector('[data-rivo-auth-action="close"]');
      if (available(authClose)) { authClose.click(); return true; }
      const close = [...dialog.querySelectorAll('button')].find(node => visible(node) && /^(?:닫기|취소|Close|Cancel|閉じる|キャンセル)$/i.test(label(node)));
      if (close) { close.click(); return true; }
      if (typeof dialog.requestClose === 'function') { dialog.requestClose(); return true; }
    }
    if (!historyOpen) return false;
    setHistory(false);
    return true;
  }, set(next) {
    if (!next || typeof next.enabled !== 'boolean') return;
    const unchanged = Object.keys(next).every(key => config[key] === next[key]);
    if (unchanged && startupComplete && style?.isConnected) return;
    config = {...config, ...next};
    if (!config.enabled) { startupComplete = true; restore(); return; }
    if (style) {
      if (!style.isConnected) document.documentElement.append(style);
      const css = stylesheet();
      if (style.textContent !== css) style.textContent = css;
    }
    refresh();
  }};
  document.addEventListener('rivo-service-original',schedule);
  observer = new MutationObserver(records => {
    if (records.some(record => !own(record.target) && record.target !== style &&
        (record.type === 'attributes' || record.target.localName === 'title' ||
          record.target.parentElement?.localName === 'title' ||
          [...record.addedNodes,...record.removedNodes].some(node => node.nodeType === Node.ELEMENT_NODE && !own(node))))) schedule();
  });
  observer.observe(document, {subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['open','inert','class','id','role','aria-label','disabled','aria-expanded','aria-pressed','aria-controls','href','data-message-role','data-message-author-role']});
  document.addEventListener('toggle', event => {
    if (event.target.id === 'beacon-content-sheet' && event.newState === 'open') dismissPromotions();
  }, true);
  document.addEventListener('click', event => {
    const link = historyOpen && event.target.closest?.('a[href]');
    if (link && isConversationLink(link)) setHistory(false);
  }, true);
  document.addEventListener('pointerdown', event => {
    if (moreOpen && !menuPanel.contains(event.target) && !moreButton.contains(event.target)) setMore(false, false);
  }, true);
  document.addEventListener('focusin', event => {
    if (event.target.matches?.('[data-rivo-provider-model]')) moreButton?.focus({preventScroll:true});
    if (moreOpen && !menuPanel.contains(event.target) && !moreButton.contains(event.target)) setMore(false, false);
  }, true);
  document.addEventListener('keydown', event => {
    if (moreOpen && event.key === 'Escape') { event.preventDefault(); event.stopPropagation(); setMore(false); return; }
    if (moreOpen && menuPanel.contains(event.target) && ['ArrowDown','ArrowUp','Home','End'].includes(event.key)) {
      event.preventDefault();
      const items = [...menuPanel.querySelectorAll('button')].filter(node => !node.hidden && available(node));
      if (!items.length) return;
      const index = items.indexOf(document.activeElement);
      const next = event.key === 'Home' ? 0 : event.key === 'End' ? items.length - 1 : (index + (event.key === 'ArrowDown' ? 1 : -1) + items.length) % items.length;
      items[next].focus(); return;
    }
    if (historyOpen && event.key === 'Escape' && ![...document.querySelectorAll('[role="menu"]')].some(visible)) { event.preventDefault(); setHistory(false); }
    if (historyOpen && event.key === 'Tab' && sidebar) {
      const focusable = [...sidebar.querySelectorAll('button,a[href],input,[tabindex="0"]')].filter(node => available(node) && visible(node));
      const first = focusable[0], last = focusable.at(-1);
      if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last?.focus(); }
      else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first?.focus(); }
    }
  }, true);
  document.addEventListener('input', event => {
    if (!config.enabled || !document.documentElement.hasAttribute('data-rivo-easy-ai')) return;
    const editor = event.target instanceof Element && event.target.closest('[data-rivo-ai-editor]');
    if (editor) { fitEditor(editor); measure(); }
  }, true);
  document.addEventListener('DOMContentLoaded', schedule, {once:true});
  window.addEventListener('load', schedule, {once:true});
  window.addEventListener('pageshow', schedule);
  window.addEventListener('resize', resizeLayout);
  window.addEventListener('rivo-page-zoom', resizeLayout);
  window.visualViewport?.addEventListener('resize', resizeLayout);
  window.visualViewport?.addEventListener('scroll', measure);
})();
"""#
}
