// Executor das ações do Claude na aba Pedidos (ferramenta de navegador da Anthropic).
// Roda num "mundo" de JavaScript separado do site (mesmo DOM, variáveis separadas).
// Lê a página como árvore de acessibilidade com referências [ref_N], clica, digita e preenche campos.
(() => {
  if (window.__bslAgent) return;

  const MAX_CHARS = 50000;
  let nextRef = 1;
  const refToEl = new Map();       // "ref_3" → WeakRef(elemento)
  const elToRef = new WeakMap();   // elemento → "ref_3"

  const refFor = el => {
    let ref = elToRef.get(el);
    if (!ref) {
      ref = "ref_" + nextRef++;
      elToRef.set(el, ref);
      refToEl.set(ref, new WeakRef(el));
    }
    return ref;
  };

  const elFor = ref => {
    const weak = refToEl.get(String(ref || ""));
    const el = weak && weak.deref();
    if (!el || !el.isConnected) {
      throw new Error(`${ref} is stale or not found on the current page. Re-read the page to get fresh references.`);
    }
    return el;
  };

  const clean = s => String(s == null ? "" : s).replace(/\s+/g, " ").trim();
  const short = (s, n) => { s = clean(s); return s.length > n ? s.slice(0, n - 1) + "…" : s; };
  const quote = s => '"' + short(s, 120).replace(/"/g, "'") + '"';

  function isRendered(el) {
    if (!(el instanceof Element)) return false;
    const style = getComputedStyle(el);
    if (style.display === "none" || style.visibility === "hidden" || style.visibility === "collapse") return false;
    if (parseFloat(style.opacity) === 0 && !/^(INPUT|SELECT|TEXTAREA)$/.test(el.tagName)) return false;
    const r = el.getBoundingClientRect();
    return r.width > 0 && r.height > 0;
  }

  function inViewport(el) {
    const r = el.getBoundingClientRect();
    return r.bottom > 0 && r.right > 0 && r.top < innerHeight && r.left < innerWidth;
  }

  function role(el) {
    const explicit = el.getAttribute("role");
    if (explicit) return explicit.split(" ")[0];
    const tag = el.tagName;
    if (tag === "A" && el.hasAttribute("href")) return "link";
    if (tag === "BUTTON" || tag === "SUMMARY") return "button";
    if (tag === "SELECT") return el.multiple ? "listbox" : "combobox";
    if (tag === "TEXTAREA") return "textbox";
    if (tag === "INPUT") {
      const t = (el.type || "text").toLowerCase();
      if (t === "checkbox") return "checkbox";
      if (t === "radio") return "radio";
      if (["button", "submit", "reset", "image"].includes(t)) return "button";
      if (t === "range") return "slider";
      if (t === "number") return "spinbutton";
      if (t === "search") return "searchbox";
      if (t === "file") return "button";
      if (t === "hidden") return null;
      return "textbox";
    }
    if (/^H[1-6]$/.test(tag)) return "heading";
    if (tag === "IMG" && el.getAttribute("alt")) return "img";
    if (tag === "TABLE") return "table";
    if (tag === "TR") return "row";
    if (tag === "TH") return "columnheader";
    if (tag === "TD") return "cell";
    if (tag === "LI") return "listitem";
    if (tag === "LABEL") return el.control ? null : "label"; // rótulo de campo: o nome já vai no campo
    if (tag === "DIALOG") return "dialog";
    if (el.isContentEditable && el.getAttribute("contenteditable") !== null) return "textbox";
    if (el.hasAttribute("onclick") || el.tabIndex >= 0 && tag !== "BODY") return "generic-clickable";
    return null;
  }

  const INTERACTIVE = new Set(["link", "button", "combobox", "listbox", "textbox", "searchbox", "checkbox", "radio",
    "slider", "spinbutton", "switch", "tab", "menuitem", "option", "generic-clickable", "menuitemcheckbox",
    "menuitemradio", "treeitem", "gridcell"]);

  function labelText(el) {
    if (el.labels && el.labels.length) {
      // Rótulo que envolve o campo: tira o texto do próprio campo (ex.: as opções de um select).
      return Array.from(el.labels).map(l => {
        const copy = l.cloneNode(true);
        copy.querySelectorAll("input,select,textarea,button").forEach(c => c.remove());
        return copy.textContent;
      }).join(" ");
    }
    const id = el.getAttribute("aria-labelledby");
    if (id) return id.split(" ").map(x => (document.getElementById(x) || {}).innerText || "").join(" ");
    return "";
  }

  function name(el) {
    const aria = el.getAttribute("aria-label");
    if (aria) return aria;
    const labelled = labelText(el);
    if (clean(labelled)) return labelled;
    const tag = el.tagName;
    if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT") {
      return el.getAttribute("placeholder") || el.getAttribute("title") || el.getAttribute("name") || el.id || "";
    }
    if (tag === "IMG") return el.getAttribute("alt") || "";
    const text = el.innerText || el.textContent || "";
    return text || el.getAttribute("title") || el.getAttribute("value") || "";
  }

  function describe(el, r) {
    let line = `${r === "generic-clickable" ? "clickable" : r} ${quote(name(el))}`;
    const tag = el.tagName;
    if (r === "checkbox" || r === "radio") line += el.checked ? " checked" : " unchecked";
    else if (tag === "SELECT") {
      const opts = Array.from(el.options);
      const sel = el.selectedOptions[0];
      line += ` value=${quote(sel ? sel.text : "")}`;
      line += " options=[" + opts.slice(0, 40).map(o => quote(o.text)).join(", ") + (opts.length > 40 ? `, … +${opts.length - 40}` : "") + "]";
    } else if (tag === "INPUT" || tag === "TEXTAREA") {
      if ((el.type || "") !== "password") line += ` value=${quote(el.value)}`;
      const ph = el.getAttribute("placeholder");
      if (ph && clean(ph) !== clean(name(el))) line += ` placeholder=${quote(ph)}`;
      if (el.type && !["text", "textarea"].includes(el.type)) line += ` type=${el.type}`;
    } else if (el.isContentEditable) {
      line += ` value=${quote(el.innerText)}`;
    }
    if (el.disabled || el.getAttribute("aria-disabled") === "true") line += " disabled";
    if (el.required) line += " required";
    if (el.getAttribute("aria-expanded")) line += ` expanded=${el.getAttribute("aria-expanded")}`;
    if (document.activeElement === el) line += " focused";
    return line + ` [${refFor(el)}]`;
  }

  // Texto solto que não está dentro de um elemento já listado (rótulos, títulos de seção, totais).
  function ownText(el) {
    let text = "";
    for (const node of el.childNodes) if (node.nodeType === 3) text += node.textContent;
    return clean(text);
  }

  function readPage({ filter, depth, ref }) {
    const root = ref ? elFor(ref) : document.body;
    const maxDepth = Math.max(1, Number(depth) || 15);
    const onlyInteractive = filter === "interactive";
    const includeOffscreen = filter === "all";
    const lines = [];
    let size = 0;
    let truncated = false;

    const walk = (el, level, shown) => {
      if (truncated || !(el instanceof Element)) return;
      if (/^(SCRIPT|STYLE|NOSCRIPT|TEMPLATE|SVG|PATH)$/i.test(el.tagName)) return;
      if (!isRendered(el) && el.tagName !== "BODY") return;
      const r = role(el);
      const visible = includeOffscreen || inViewport(el);
      let printed = false;
      if (r && visible && (!onlyInteractive || INTERACTIVE.has(r))) {
        // Elemento sem nome nem valor só polui (ex.: células e linhas vazias).
        const n = clean(name(el));
        const isField = /^(INPUT|SELECT|TEXTAREA)$/.test(el.tagName);
        if (n || isField || INTERACTIVE.has(r)) {
          push("  ".repeat(Math.min(shown, 12)) + describe(el, r));
          printed = true;
        }
      } else if (!onlyInteractive && visible && !r && !(el.tagName === "LABEL" && el.control)) {
        const t = ownText(el);
        if (t) push("  ".repeat(Math.min(shown, 12)) + "text " + quote(t));
      }
      // Dentro de link/botão o texto já está no nome.
      if (printed && /^(link|button|generic-clickable|option|menuitem|tab)$/.test(r)) return;
      if (el.tagName === "SELECT") return;
      if (level >= maxDepth + 40) return;
      for (const child of el.children) walk(child, level + 1, printed ? Math.min(shown + 1, maxDepth) : shown);
      if (el.shadowRoot) for (const child of el.shadowRoot.children) walk(child, level + 1, shown);
    };
    const push = line => {
      if (size + line.length + 1 > MAX_CHARS) { truncated = true; return; }
      lines.push(line);
      size += line.length + 1;
    };
    walk(root, 0, 0);
    let out = `Page: ${quote(document.title)} ${location.href}\nViewport: ${innerWidth}x${innerHeight}, scrolled to y=${Math.round(scrollY)} of ${document.documentElement.scrollHeight}\n`;
    out += lines.length ? lines.join("\n") : "(nothing visible matched)";
    if (truncated) out += `\n[Output truncated at ${MAX_CHARS} characters. Use filter "interactive", a ref, or find to narrow it.]`;
    return out;
  }

  function find({ query }) {
    const words = clean(query).toLowerCase().split(" ").filter(w => w.length > 1);
    if (!words.length) throw new Error("query is empty");
    const scored = [];
    for (const el of document.querySelectorAll("a,button,input,select,textarea,summary,label,[role],[onclick],[tabindex],[contenteditable],h1,h2,h3,h4,h5,h6,td,th,li,option")) {
      if (!isRendered(el)) continue;
      const r = role(el) || "generic";
      const hay = [name(el), el.getAttribute("placeholder"), el.getAttribute("name"), el.id, el.getAttribute("title"), r]
        .map(clean).join(" ").toLowerCase();
      let score = 0;
      for (const w of words) if (hay.includes(w)) score += 1;
      if (score > 0) scored.push([score + (INTERACTIVE.has(r) ? 0.5 : 0), el, r]);
    }
    scored.sort((a, b) => b[0] - a[0]);
    const top = scored.slice(0, 20);
    if (!top.length) return `No elements matched "${short(query, 80)}".`;
    return top.map(([, el, r]) => describe(el, r === "generic" ? "generic-clickable" : r)).join("\n");
  }

  function pageText() {
    const main = document.querySelector("main, [role=main], #main, .main, #content, .content") || document.body;
    let text = (main.innerText || "").replace(/\n{3,}/g, "\n\n").trim();
    if (main !== document.body && text.length < 200) text = (document.body.innerText || "").trim();
    if (text.length > MAX_CHARS) text = text.slice(0, MAX_CHARS) + `\n[Output truncated at ${MAX_CHARS} characters.]`;
    return text || "(page has no visible text)";
  }

  // Alvo: { type: "ref", ref } ou { type: "coordinate", x, y } (pixels da tela/viewport).
  function resolve(target, scrollIntoView = true) {
    if (!target || typeof target !== "object") throw new Error("target is required");
    if (target.type === "ref") {
      const el = elFor(target.ref);
      if (scrollIntoView) el.scrollIntoView({ block: "center", inline: "center" });
      const r = el.getBoundingClientRect();
      return { el, x: r.left + r.width / 2, y: r.top + r.height / 2 };
    }
    if (target.type === "coordinate") {
      const x = Number(target.x), y = Number(target.y);
      if (!Number.isFinite(x) || !Number.isFinite(y)) throw new Error("coordinate needs integer x and y");
      if (x < 0 || y < 0 || x > innerWidth || y > innerHeight) {
        throw new Error(`coordinate (${x}, ${y}) is outside the viewport (${innerWidth}x${innerHeight})`);
      }
      const el = document.elementFromPoint(x, y);
      if (!el) throw new Error(`nothing at (${x}, ${y})`);
      return { el, x, y };
    }
    throw new Error("target.type must be ref or coordinate");
  }

  // O que um clique acertaria (o app pede confirmação antes de botões que gravam/enviam).
  function inspect({ target }) {
    const { el } = resolve(target, false);
    const clickable = el.closest("button,a,input,[role=button],[onclick],summary,label") || el;
    const t = (clickable.type || "").toLowerCase();
    return {
      label: short(name(clickable) || clickable.value || "", 100),
      submit: t === "submit" || (clickable.tagName === "BUTTON" && !clickable.getAttribute("type") && !!clickable.form)
    };
  }

  // Enter num campo de formulário: qual seria o botão de envio desse formulário.
  function enterTarget() {
    const el = document.activeElement;
    if (!el || !el.form) return null;
    const submit = el.form.querySelector("button[type=submit],input[type=submit],button:not([type])");
    return submit ? short(name(submit) || submit.value || "", 100) : "";
  }

  const mouse = (el, type, x, y, extra = {}) =>
    el.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, view: window, clientX: x, clientY: y, button: 0, ...extra }));
  const pointer = (el, type, x, y) => {
    try { el.dispatchEvent(new PointerEvent(type, { bubbles: true, cancelable: true, clientX: x, clientY: y, pointerType: "mouse", isPrimary: true })); } catch (_) {}
  };

  function modifiersOf(chord) {
    const m = String(chord || "").toLowerCase();
    return { shiftKey: /shift/.test(m), ctrlKey: /ctrl|control/.test(m), altKey: /alt|option/.test(m), metaKey: /cmd|meta|command/.test(m) };
  }

  function click({ target, modifiers, count = 1 }) {
    const { el, x, y } = resolve(target);
    const mods = modifiersOf(modifiers);
    pointer(el, "pointerover", x, y);
    mouse(el, "mouseover", x, y, mods);
    for (let i = 1; i <= count; i++) {
      pointer(el, "pointerdown", x, y);
      mouse(el, "mousedown", x, y, { ...mods, detail: i });
      if (i === 1 && typeof el.focus === "function") el.focus({ preventScroll: true });
      pointer(el, "pointerup", x, y);
      mouse(el, "mouseup", x, y, { ...mods, detail: i });
      // click() nativo segue links, marca caixas e envia formulários como um toque de verdade.
      if (i === 1 && typeof el.click === "function" && !Object.values(mods).some(Boolean)) el.click();
      else mouse(el, "click", x, y, { ...mods, detail: i });
    }
    if (count === 2) mouse(el, "dblclick", x, y, { ...mods, detail: 2 });
    if (count === 3 && typeof el.select === "function") el.select();
    return `Clicked ${short(name(el) || el.tagName.toLowerCase(), 80)}`;
  }

  function hover({ target }) {
    const { el, x, y } = resolve(target);
    pointer(el, "pointerover", x, y);
    for (const t of ["mouseover", "mouseenter", "mousemove"]) mouse(el, t, x, y);
    return "Hovered";
  }

  function scrollAt({ target, scroll_direction, scroll_amount }) {
    const { el } = resolve(target, false);
    const notches = Math.min(Math.max(Number(scroll_amount) || 3, 1), 10);
    const step = 100 * notches;
    const dx = scroll_direction === "left" ? -step : scroll_direction === "right" ? step : 0;
    const dy = scroll_direction === "up" ? -step : scroll_direction === "down" ? step : 0;
    if (!dx && !dy) throw new Error("scroll_direction must be up, down, left or right");
    let node = el;
    while (node && node !== document.body && node !== document.documentElement) {
      const s = getComputedStyle(node);
      const canY = dy && /(auto|scroll)/.test(s.overflowY) && node.scrollHeight > node.clientHeight;
      const canX = dx && /(auto|scroll)/.test(s.overflowX) && node.scrollWidth > node.clientWidth;
      if (canY || canX) { node.scrollBy(dx, dy); return "Scrolled " + scroll_direction; }
      node = node.parentElement;
    }
    window.scrollBy(dx, dy);
    return "Scrolled " + scroll_direction;
  }

  function scrollTo({ target }) {
    if (!target || target.type !== "ref") throw new Error("scroll_to needs a ref target");
    elFor(target.ref).scrollIntoView({ block: "center", inline: "center" });
    return "Scrolled into view";
  }

  const isTextField = el => el && ((el.tagName === "INPUT" && !["checkbox", "radio", "button", "submit", "file", "image", "reset"].includes((el.type || "").toLowerCase())) || el.tagName === "TEXTAREA");

  function setNativeValue(el, value) {
    const proto = el.tagName === "TEXTAREA" ? HTMLTextAreaElement.prototype : el.tagName === "SELECT" ? HTMLSelectElement.prototype : HTMLInputElement.prototype;
    const setter = Object.getOwnPropertyDescriptor(proto, "value").set;
    setter.call(el, value);
  }

  function keyEvent(el, type, key, mods = {}) {
    const code = key.length === 1 ? (/[a-z]/i.test(key) ? "Key" + key.toUpperCase() : /[0-9]/.test(key) ? "Digit" + key : "") : key;
    return el.dispatchEvent(new KeyboardEvent(type, { key, code, bubbles: true, cancelable: true, ...mods }));
  }

  function typeText({ text }) {
    const value = String(text == null ? "" : text);
    const el = document.activeElement;
    if (!el || el === document.body) throw new Error("No field is focused. Click the field first (or use form_input).");
    if (isTextField(el)) {
      const start = el.selectionStart ?? el.value.length;
      const end = el.selectionEnd ?? el.value.length;
      for (const ch of value) keyEvent(el, "keydown", ch);
      setNativeValue(el, el.value.slice(0, start) + value + el.value.slice(end));
      try { el.setSelectionRange(start + value.length, start + value.length); } catch (_) {}
      el.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: value }));
      for (const ch of value) keyEvent(el, "keyup", ch);
      return `Typed ${value.length} characters`;
    }
    if (el.isContentEditable) {
      document.execCommand("insertText", false, value);
      return `Typed ${value.length} characters`;
    }
    throw new Error("The focused element does not accept text.");
  }

  const KEY_NAMES = { enter: "Enter", return: "Enter", tab: "Tab", escape: "Escape", esc: "Escape", backspace: "Backspace",
    delete: "Delete", space: " ", arrowup: "ArrowUp", arrowdown: "ArrowDown", arrowleft: "ArrowLeft", arrowright: "ArrowRight",
    up: "ArrowUp", down: "ArrowDown", left: "ArrowLeft", right: "ArrowRight", home: "Home", end: "End", pageup: "PageUp", pagedown: "PageDown" };

  function focusNext(back) {
    const all = Array.from(document.querySelectorAll("a[href],button,input,select,textarea,[tabindex]"))
      .filter(e => e.tabIndex >= 0 && !e.disabled && isRendered(e));
    const i = all.indexOf(document.activeElement);
    const next = all[(i + (back ? -1 : 1) + all.length) % all.length];
    if (next) next.focus();
  }

  function pressOne(chord) {
    const parts = chord.split("+");
    const raw = parts.pop();
    const mods = modifiersOf(parts.join("+"));
    const key = KEY_NAMES[raw.toLowerCase()] || raw;
    const el = document.activeElement || document.body;
    const allowed = keyEvent(el, "keydown", key, mods);
    if (allowed) {
      if ((mods.ctrlKey || mods.metaKey) && key.toLowerCase() === "a" && isTextField(el)) el.select();
      else if (key === "Tab") focusNext(mods.shiftKey);
      else if (key === "Backspace" && isTextField(el)) {
        const s = el.selectionStart ?? el.value.length, e = el.selectionEnd ?? el.value.length;
        const from = s === e ? Math.max(s - 1, 0) : s;
        setNativeValue(el, el.value.slice(0, from) + el.value.slice(e));
        try { el.setSelectionRange(from, from); } catch (_) {}
        el.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "deleteContentBackward" }));
      } else if (key === "Delete" && isTextField(el)) {
        const s = el.selectionStart ?? 0, e = el.selectionEnd ?? 0;
        setNativeValue(el, el.value.slice(0, s) + el.value.slice(s === e ? s + 1 : e));
        el.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "deleteContentForward" }));
      } else if (key === " " && el.tagName !== "INPUT" && el.tagName !== "TEXTAREA" && typeof el.click === "function") {
        el.click();
      } else if (key === "Enter" && el.form && isTextField(el) && el.tagName === "INPUT") {
        // Enter num campo envia o formulário (o app já confirmou com você antes, se for o envio do pedido).
        if (typeof el.form.requestSubmit === "function") el.form.requestSubmit(); else el.form.submit();
      } else if (key === "Enter" && el.tagName !== "TEXTAREA" && typeof el.click === "function" && el !== document.body) {
        el.click();
      }
    }
    if (key.length === 1) keyEvent(el, "keypress", key, mods);
    keyEvent(el, "keyup", key, mods);
  }

  function pressKeys({ text, repeat }) {
    const seq = clean(text).split(" ").filter(Boolean);
    if (!seq.length) throw new Error("text is required");
    const times = Math.min(Math.max(Number(repeat) || 1, 1), 100);
    for (let i = 0; i < times; i++) for (const chord of seq) pressOne(chord);
    return `Pressed ${text}${times > 1 ? " ×" + times : ""}`;
  }

  function formInput({ target, value }) {
    if (!target || target.type !== "ref") throw new Error("form_input needs a ref target");
    const el = elFor(target.ref);
    el.scrollIntoView({ block: "center" });
    const tag = el.tagName;
    if (tag === "SELECT") {
      const want = clean(value).toLowerCase();
      const opts = Array.from(el.options);
      const opt = opts.find(o => o.value === String(value)) || opts.find(o => clean(o.text).toLowerCase() === want) ||
        opts.find(o => clean(o.text).toLowerCase().includes(want));
      if (!opt) throw new Error(`No option matches "${short(value, 60)}". Options: ${opts.slice(0, 40).map(o => clean(o.text)).join(" | ")}`);
      setNativeValue(el, opt.value);
      el.dispatchEvent(new Event("input", { bubbles: true }));
      el.dispatchEvent(new Event("change", { bubbles: true }));
      return `Selected "${short(opt.text, 80)}"`;
    }
    if (tag === "INPUT" && /^(checkbox|radio)$/i.test(el.type)) {
      const want = value === true || /^(true|1|sim|yes|on)$/i.test(String(value));
      if (el.checked !== want) el.click();
      return `${el.type} is now ${el.checked ? "checked" : "unchecked"}`;
    }
    if (isTextField(el)) {
      el.focus();
      setNativeValue(el, String(value));
      el.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: String(value) }));
      el.dispatchEvent(new Event("change", { bubbles: true }));
      return `Set value to "${short(value, 80)}"`;
    }
    if (el.isContentEditable) {
      el.focus();
      document.execCommand("selectAll", false);
      document.execCommand("insertText", false, String(value));
      return "Set text";
    }
    throw new Error("This element is not a form field. Click it instead.");
  }

  window.__bslAgent = {
    run(name, input) {
      input = input || {};
      switch (name) {
        case "read_page": return readPage(input);
        case "find": return find(input);
        case "get_page_text": return pageText();
        case "inspect": return inspect(input);
        case "enter_target": return enterTarget();
        case "left_click": return click({ ...input, count: 1 });
        case "double_click": return click({ ...input, count: 2 });
        case "triple_click": return click({ ...input, count: 3 });
        case "hover": return hover(input);
        case "scroll": return scrollAt(input);
        case "scroll_to": return scrollTo(input);
        case "type": return typeText(input);
        case "key": return pressKeys(input);
        case "form_input": return formInput(input);
        case "viewport": return { width: innerWidth, height: innerHeight };
        default: throw new Error(`${name} is not supported here.`);
      }
    }
  };
})();
