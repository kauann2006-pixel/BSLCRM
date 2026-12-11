/*
 * BSL CRM — ponte entre o app (Swift) e o WhatsApp Web.
 * Usa a biblioteca aberta WA-JS (wppconnect-team/wa-js, Apache-2.0), carregada antes deste arquivo.
 * O app chama window.BSL.<função>(args) e recebe eventos por webkit.messageHandlers.bsl.
 */
(function () {
  "use strict";
  if (window.BSL) return;

  const post = message => {
    try { window.webkit.messageHandlers.bsl.postMessage(message); } catch (_) {}
  };
  const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));
  const isReady = () => !!(window.WPP && (window.WPP.isReady || (window.WPP.loader && window.WPP.loader.isReady)));

  async function waitReady(timeout = 60000) {
    const start = Date.now();
    while (!isReady()) {
      if (Date.now() - start > timeout) throw new Error("O WhatsApp ainda está carregando. Tente de novo em alguns segundos.");
      await sleep(250);
    }
  }

  const serialize = id => (id && (id._serialized || (typeof id === "string" ? id : String(id)))) || null;

  async function chatInfo(chat) {
    if (!chat) return null;
    const id = serialize(chat.id);
    if (!id) return null;
    let phone = null;
    let lid = null;
    try {
      const entry = WPP.contact.getPnLidEntry ? await WPP.contact.getPnLidEntry(id) : null;
      phone = serialize(entry && entry.phoneNumber);
      lid = serialize(entry && entry.lid);
    } catch (_) {}
    if (!phone && id.endsWith("@c.us")) phone = id;
    if (!lid && id.endsWith("@lid")) lid = id;
    const contact = chat.contact || {};
    const name = chat.formattedTitle || chat.name || contact.formattedName || contact.name || contact.pushname ||
      (phone ? "+" + phone.split("@")[0] : "");
    return { id, phone, lid, name: String(name || ""), isGroup: !!chat.isGroup };
  }

  async function resolveChatId(id) {
    if (!id) throw new Error("Nenhuma conversa aberta.");
    if (id.includes("@")) return id;
    return id + "@c.us";
  }

  async function emitActive() {
    try { post({ type: "activeChat", chat: await chatInfo(WPP.chat.getActiveChat()) }); } catch (_) {}
  }

  function start() {
    if (!window.WPP) { setTimeout(start, 300); return; }
    const onReady = () => {
      post({ type: "ready", authenticated: !!(WPP.conn && WPP.conn.isAuthenticated && WPP.conn.isAuthenticated()) });
      try { WPP.on("chat.active_chat", chat => chatInfo(chat).then(info => post({ type: "activeChat", chat: info }))); } catch (_) {}
      try { WPP.on("conn.authenticated", () => post({ type: "auth", authenticated: true })); } catch (_) {}
      try { WPP.on("conn.logout", () => post({ type: "auth", authenticated: false })); } catch (_) {}
      try { WPP.on("conn.main_ready", () => { post({ type: "auth", authenticated: true }); emitActive(); }); } catch (_) {}
      try { WPP.on("chat.new_message", msg => { try { onNewMessage(msg); } catch (_) {} }); } catch (_) {}
      emitActive();
    };
    if (isReady()) onReady();
    else if (WPP.loader && WPP.loader.onReady) WPP.loader.onReady(onReady);
    else waitReady(600000).then(onReady).catch(() => {});
  }

  const isPersonChat = id => !!id && !/@g\.us$|@broadcast$|@newsletter$|^status@/.test(id);
  const uploads = new Map(); // envio → pedaços do arquivo vindos do app (putChunk)

  // Mensagem nova. Ao voltar para o app o WhatsApp entrega de uma vez tudo o que chegou enquanto
  // estava fora (às vezes centenas): por isso aqui só se faz o mínimo e o resto vai para uma fila
  // que anda devagar, para a página e o app não travarem.
  const leadQueue = [];
  const leadSeen = new Map(); // conversa → quando foi olhada (não repete em 3 min)
  let leadWorking = false;

  function onNewMessage(msg) {
    if (!msg || !msg.id) return;
    const chatId = serialize(msg.id.remote) || serialize(msg.from);
    if (!isPersonChat(chatId)) return;
    const fromMe = !!msg.id.fromMe;
    // Só a conversa aberta interessa ao painel (áudios e CNPJ).
    const active = tryGet(() => serialize(WPP.chat.getActiveChat().id));
    if (active && active === chatId) schedulePanelPing(chatId, fromMe, msg.type || "");
    if (fromMe) return;
    const now = Date.now();
    const last = leadSeen.get(chatId);
    if (last && now - last < 3 * 60 * 1000) return;
    leadSeen.set(chatId, now);
    if (leadSeen.size > 3000) leadSeen.clear();
    leadQueue.push({ chatId, msg });
    if (!leadWorking) runLeadQueue();
  }

  let panelTimer = null;
  function schedulePanelPing(chatId, fromMe, kind) {
    clearTimeout(panelTimer);
    panelTimer = setTimeout(() => post({ type: "message", chatId, fromMe, kind }), 600);
  }

  async function runLeadQueue() {
    leadWorking = true;
    try {
      while (leadQueue.length) {
        const { chatId, msg } = leadQueue.shift();
        try { await checkLead(chatId, msg); } catch (_) {}
        await sleep(leadQueue.length > 5 ? 400 : 150);
      }
    } finally {
      leadWorking = false;
    }
  }

  async function checkLead(chatId, msg) {
    let contact = null;
    try { contact = WPP.contact.get(chatId); } catch (_) {}
    if (contact && contact.isMyContact) return;
    const info = await chatInfo(WPP.chat.get(chatId) || { id: chatId, contact: contact || {} });
    if (!info) return;
    post({ type: "newLead", chat: info, pushname: await profileName(chatId, msg) });
  }

  const looksLikePhone = s => /^[+\d\s().-]+$/.test(s);
  const cleanName = v => { const s = String(v || "").trim(); return s && !looksLikePhone(s) ? s : ""; };
  const tryGet = fn => { try { return fn(); } catch (_) { return undefined; } };

  // Nome do perfil do WhatsApp (pushname). Procura na mensagem e no contato pelo número e pelo lid,
  // porque o WhatsApp guarda o contato ora num, ora no outro.
  async function profileName(chatId, msg) {
    const found = [];
    if (msg) {
      found.push(msg.notifyName);
      const sender = tryGet(() => msg.senderObj);
      if (sender) found.push(sender.pushname, sender.verifiedName);
    }
    const ids = [chatId];
    try {
      const entry = WPP.contact.getPnLidEntry ? await WPP.contact.getPnLidEntry(chatId) : null;
      if (entry) {
        ids.push(serialize(entry.phoneNumber), serialize(entry.lid));
        if (entry.contact) found.push(entry.contact.pushname, entry.contact.verifiedName);
      }
    } catch (_) {}
    for (const id of ids) {
      const c = id ? tryGet(() => WPP.contact.get(id)) : null;
      if (c) found.push(c.pushname, c.notifyName, c.verifiedName);
    }
    const chat = tryGet(() => WPP.chat.get(chatId));
    if (chat && chat.contact) found.push(chat.contact.pushname, chat.contact.verifiedName);
    for (const v of found) { const s = cleanName(v); if (s) return s; }
    return "";
  }

  function messageText(msg) {
    return String(msg.body && typeof msg.body === "string" && msg.type === "chat" ? msg.body : (msg.caption || ""));
  }

  async function typing(chatId, seconds, recording) {
    if (!seconds || seconds <= 0) return;
    const ms = Math.min(seconds, 300) * 1000;
    try {
      if (recording) await WPP.chat.markIsRecording(chatId, ms);
      else await WPP.chat.markIsComposing(chatId, ms);
    } catch (_) {}
    await sleep(ms);
    try { await WPP.chat.markIsPaused(chatId); } catch (_) {}
  }

  // ---- Transcrição embaixo do áudio --------------------------------------------------------
  // O app manda o texto de cada áudio da conversa aberta; aqui ele vira uma caixinha embaixo do
  // balão. O WhatsApp redesenha as mensagens ao rolar, então um observador recoloca as caixas.
  const transcripts = new Map(); // id da mensagem → { state: "working" | "done" | "error", text }
  let transcriptObserver = null;
  let transcriptTimer = null;

  function transcriptStyle() {
    if (document.getElementById("bsl-transcript-style")) return;
    const style = document.createElement("style");
    style.id = "bsl-transcript-style";
    style.textContent = [
      ".bsl-transcript{display:block;box-sizing:border-box;max-width:100%;margin:6px 2px 2px;padding:6px 8px 4px;",
      "border-top:1px solid rgba(127,127,127,.28);font-size:13.5px;line-height:1.38;color:inherit;",
      "white-space:pre-wrap;word-break:break-word;-webkit-user-select:text;user-select:text}",
      ".bsl-transcript::before{content:'Transcrição';display:block;margin-bottom:2px;font-size:11px;",
      "font-weight:600;letter-spacing:.03em;text-transform:uppercase;opacity:.6}",
      ".bsl-transcript[data-state=working]{opacity:.7;font-style:italic}",
      ".bsl-transcript[data-state=error]{color:#e5484d;font-size:12.5px}",
      ".bsl-transcript.bsl-loose{max-width:420px;margin:2px 64px 8px;border:0;border-radius:8px;",
      "background:rgba(127,127,127,.14)}"
    ].join("");
    document.head.appendChild(style);
  }

  // O balão do áudio: subindo a partir da barra de progresso do áudio, o 1º bloco com fundo.
  function audioBubble(row) {
    const slider = row.querySelector('[role="slider"]');
    let node = slider ? slider.parentElement : null;
    while (node && node !== row) {
      const bg = getComputedStyle(node).backgroundColor;
      if (bg && bg !== "transparent" && bg !== "rgba(0, 0, 0, 0)" && node.offsetWidth >= 160) return node;
      node = node.parentElement;
    }
    return null;
  }

  function paintTranscripts() {
    transcriptTimer = null;
    for (const [id, item] of transcripts) {
      const row = document.querySelector('[data-id="' + CSS.escape(id) + '"]');
      if (!row) continue;
      let box = row.querySelector(".bsl-transcript");
      if (!box) {
        box = document.createElement("div");
        box.className = "bsl-transcript";
        const bubble = audioBubble(row);
        if (bubble) bubble.appendChild(box);
        else { box.classList.add("bsl-loose"); row.appendChild(box); }
      }
      if (box.dataset.state !== item.state) box.dataset.state = item.state;
      if (box.textContent !== item.text) box.textContent = item.text;
    }
  }

  function schedulePaint() {
    if (!transcriptTimer) transcriptTimer = setTimeout(paintTranscripts, 250);
  }

  function watchTranscripts() {
    if (transcripts.size && !transcriptObserver) {
      transcriptObserver = new MutationObserver(schedulePaint);
      transcriptObserver.observe(document.getElementById("app") || document.body, { childList: true, subtree: true });
    } else if (!transcripts.size && transcriptObserver) {
      transcriptObserver.disconnect();
      transcriptObserver = null;
    }
  }

  window.BSL = {
    async status() {
      return { ready: isReady(), authenticated: isReady() && WPP.conn.isAuthenticated() };
    },

    async activeChat() {
      await waitReady();
      return chatInfo(WPP.chat.getActiveChat());
    },

    async openChat({ id }) {
      await waitReady();
      const candidates = id.includes("@") ? [id] : [id + "@c.us", id + "@lid"];
      for (const candidate of candidates) {
        try { await WPP.chat.openChatBottom(candidate); return true; } catch (_) {}
        try {
          const exists = await WPP.contact.queryExists(candidate);
          if (exists && exists.wid) { await WPP.chat.openChatBottom(serialize(exists.wid)); return true; }
        } catch (_) {}
      }
      throw new Error("Não foi possível abrir essa conversa no WhatsApp.");
    },

    async typing({ chatId, seconds, recording }) {
      await waitReady();
      await typing(await resolveChatId(chatId), seconds, recording);
      return true;
    },

    async sendText({ chatId, text, typingSeconds }) {
      await waitReady();
      const id = await resolveChatId(chatId);
      await typing(id, typingSeconds, false);
      await WPP.chat.sendTextMessage(id, text, { createChat: true });
      return true;
    },

    // Arquivos chegam do app em pedaços (base64) e viram um Blob aqui.
    putChunk({ id, part }) {
      const binary = atob(part);
      const bytes = new Uint8Array(binary.length);
      for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
      if (!uploads.has(id)) uploads.set(id, { parts: [], at: Date.now() });
      uploads.get(id).parts.push(bytes);
      // Restos de envios abandonados (mais de 30 min) saem da memória.
      for (const [key, value] of uploads) if (Date.now() - value.at > 1800000) uploads.delete(key);
      return true;
    },

    dropUpload({ id }) {
      uploads.delete(id);
      return true;
    },

    async sendFile({ chatId, upload, dataUrl, kind, caption, filename, mimetype, typingSeconds, ptt, waveform }) {
      let media = dataUrl;
      if (upload) {
        const pending = uploads.get(upload);
        uploads.delete(upload);
        if (!pending) throw new Error("O arquivo não chegou inteiro ao WhatsApp. Tente de novo.");
        media = new Blob(pending.parts, { type: mimetype || "application/octet-stream" });
      }
      await waitReady();
      const id = await resolveChatId(chatId);
      await typing(id, typingSeconds, kind === "audio" && ptt !== false);
      const options = { type: kind, createChat: true };
      if (kind === "audio") {
        options.isPtt = ptt !== false;
        options.waveform = waveform !== false;
      }
      if (caption) options.caption = caption;
      if (filename) options.filename = filename;
      if (mimetype) options.mimetype = mimetype;
      const result = await WPP.chat.sendFileMessage(id, media, options);
      const sent = result && result.sendMsgResult;
      const status = sent && (sent.messageSendResult || sent);
      if (typeof status === "string" && /^ERROR/i.test(status)) {
        throw new Error("O WhatsApp recusou o arquivo (" + status + ").");
      }
      return true;
    },

    async sendContact({ chatId, contactId, name }) {
      await waitReady();
      const id = await resolveChatId(chatId);
      const contact = contactId.includes("@") ? contactId : contactId + "@c.us";
      await WPP.chat.sendVCardContactMessage(id, { id: contact, name: name || undefined });
      return true;
    },

    async markUnread({ chatId }) {
      await waitReady();
      await WPP.chat.markIsUnread(await resolveChatId(chatId));
      return true;
    },

    async unpin({ chatId }) {
      await waitReady();
      await WPP.chat.pin(await resolveChatId(chatId), false);
      return true;
    },

    async labels({ chatId, add = [], remove = [], removeAll = false }) {
      await waitReady();
      const id = await resolveChatId(chatId);
      const ops = [];
      if (removeAll) {
        const chat = WPP.chat.get(id);
        for (const labelId of (chat && chat.labels) || []) ops.push({ labelId: String(labelId), type: "remove" });
      }
      for (const labelId of remove) ops.push({ labelId: String(labelId), type: "remove" });
      for (const labelId of add) ops.push({ labelId: String(labelId), type: "add" });
      if (ops.length) await WPP.labels.addOrRemoveLabels([id], ops);
      return true;
    },

    async listLabels() {
      await waitReady();
      const labels = await WPP.labels.getAllLabels();
      return labels.map(label => ({ id: String(label.id), name: label.name, color: label.hexColor || label.color || null }));
    },

    // Últimas mensagens da conversa (texto, tipo, se é áudio) — para áudios a transcrever e CNPJ.
    async recentMessages({ chatId, count = 40 }) {
      await waitReady();
      const id = await resolveChatId(chatId);
      const list = await WPP.chat.getMessages(id, { count: Math.min(Math.max(count, 1), 200) });
      return (list || []).map(msg => ({
        id: serialize(msg.id),
        fromMe: !!(msg.id && msg.id.fromMe),
        type: msg.type || "",
        text: messageText(msg),
        t: Number(msg.t || 0),
        duration: Number(msg.duration || 0)
      }));
    },

    // Textos dos áudios da conversa aberta (substitui a lista inteira).
    setTranscripts({ items }) {
      transcripts.clear();
      for (const item of items || []) {
        if (item && item.id) transcripts.set(item.id, { state: item.state || "done", text: String(item.text || "") });
      }
      for (const box of document.querySelectorAll(".bsl-transcript")) {
        const row = box.closest("[data-id]");
        if (!row || !transcripts.has(row.getAttribute("data-id"))) box.remove();
      }
      if (transcripts.size) transcriptStyle();
      watchTranscripts();
      paintTranscripts();
      return true;
    },

    // Baixa a mídia de uma mensagem (áudio) e devolve { base64, mime }.
    async downloadMedia({ msgId }) {
      await waitReady();
      const blob = await WPP.chat.downloadMedia(msgId);
      if (!blob) throw new Error("Não consegui baixar o áudio.");
      const base64 = await new Promise((resolve, reject) => {
        const reader = new FileReader();
        reader.onload = () => resolve(String(reader.result).split(",")[1] || "");
        reader.onerror = () => reject(new Error("Não consegui ler o áudio."));
        reader.readAsDataURL(blob);
      });
      return { base64, mime: blob.type || "audio/ogg" };
    },

    // O número já está salvo nos contatos?
    async profileName({ chatId }) {
      await waitReady();
      return await profileName(await resolveChatId(chatId), null);
    },

    async isMyContact({ chatId }) {
      await waitReady();
      const contact = WPP.contact.get(await resolveChatId(chatId));
      return !!(contact && contact.isMyContact);
    },

    // Cria uma etiqueta (só WhatsApp Business) e devolve { id, name }.
    async createLabel({ name }) {
      await waitReady();
      const label = await WPP.labels.addNewLabel(String(name));
      if (!label) throw new Error("O WhatsApp não criou a etiqueta.");
      return { id: String(label.id), name: label.name, color: label.hexColor || null };
    },

    // Salva o contato no WhatsApp (e na agenda do celular) como "Nome Sobrenome".
    async saveContact({ chatId, name, surname }) {
      await waitReady();
      const id = await resolveChatId(chatId);
      await WPP.contact.save(id, String(name), { surname: surname ? String(surname) : undefined, syncAddressBook: true });
      return true;
    }
  };

  start();
})();
