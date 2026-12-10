/*
 * BSL CRM — adapta o Fazedor de Orçamento (versão Windows/Electron) para o iPad.
 * Substitui window.bslDesktop (salvar arquivo, copiar imagem, PDF) por chamadas ao app.
 */
(function () {
  "use strict";
  const call = (action, payload) =>
    window.webkit.messageHandlers.fazedor.postMessage(Object.assign({ action }, payload || {}));

  const toBase64 = bytes => new Promise((resolve, reject) => {
    const blob = bytes instanceof Blob ? bytes : new Blob([bytes]);
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result).split(",")[1] || "");
    reader.onerror = () => reject(reader.error || new Error("Falha ao ler o arquivo."));
    reader.readAsDataURL(blob);
  });

  window.bslMobile = {
    isNative: true,
    async shareBlob(blob, filename) {
      return call("share", { name: filename, base64: await toBase64(blob) });
    }
  };

  window.bslDesktop = {
    getVersion: () => call("version"),
    async saveFile(request) {
      return call("saveFile", { name: request.name, extension: request.extension, base64: await toBase64(request.bytes) });
    },
    async copyPng(bytes) {
      const result = await call("copyPng", { base64: await toBase64(bytes) });
      if (!result || !result.ok) throw new Error((result && result.error) || "Não foi possível copiar a imagem.");
      return true;
    },
    saveProposalPdf: name => call("proposalPdf", { name })
  };

  /* Resumo do orçamento atual (valor total, modelo e medida) para guardar no cliente do Kanban. */
  window.__bslQuoteSummary = function () {
    if (typeof calculate !== "function") return null;
    const calc = calculate();
    const first = (calc.pCalcs || []).find(pc => pc && pc.productName && pc.plates > 0) || null;
    let size = "";
    try {
      const line = (appState.productLines || []).find(l => l.measure === "size" && l.width && l.height);
      if (line) size = String(line.width).replace(".", ",") + " x " + String(line.height).replace(".", ",") + " m";
    } catch (_) {}
    if (!size && first && first.measureLabel) size = String(first.measureLabel).replace(/^Medida\s*/, "");
    const model = first ? String(first.productName).replace(/^(RENTAL|USO FIXO)\s*[—-]\s*/, "") : "";
    return { total: Number(calc.total) || 0, model, size };
  };

  /* Usado pelo botão "Colar orçamento" do WhatsApp: gera a imagem do orçamento atual. */
  window.__bslRenderQuoteImage = async function () {
    if (typeof canvasBlob !== "function") throw new Error("O orçamento ainda está carregando. Abra a aba Orçamento uma vez.");
    if (typeof blockOutputForInvalidFreight === "function" && blockOutputForInvalidFreight()) {
      throw new Error("Revise o orçamento (frete, medidas ou itens) na aba Orçamento antes de enviar.");
    }
    try { if (typeof updateSummary === "function" && typeof calculate === "function") updateSummary(calculate()); } catch (_) {}
    const blob = await canvasBlob({ validated: true, forClipboard: true });
    if (!blob) throw new Error("Monte o orçamento com pelo menos um item antes de enviar.");
    return toBase64(blob);
  };
})();
