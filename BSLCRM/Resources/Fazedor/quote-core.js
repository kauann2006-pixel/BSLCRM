(function (root) {
  "use strict";

  const STATE_CODE = /^[A-Z]{2}$/;

  function parseMoneyInput(value) {
    if (typeof value === "number") return { valid:Number.isFinite(value), empty:false, value:Number.isFinite(value) ? value : 0 };
    const raw = String(value ?? "").trim();
    if (!raw) return { valid:false, empty:true, value:0 };
    const clean = raw.replace(/^R\$\s*/i, "").replace(/\s/g, "");
    let normalized;
    if (/^-?(?:\d{1,3}(?:\.\d{3})+|\d+)(?:,\d+)?$/.test(clean)) {
      normalized = clean.replace(/\./g, "").replace(",", ".");
    } else if (/^-?\d+\.\d+$/.test(clean)) {
      normalized = clean;
    } else {
      return { valid:false, empty:false, value:0 };
    }
    const parsed = Number(normalized);
    return Number.isFinite(parsed)
      ? { valid:true, empty:false, value:parsed }
      : { valid:false, empty:false, value:0 };
  }

  function moneyToNumber(value) {
    const parsed = parseMoneyInput(value);
    return parsed.valid ? parsed.value : 0;
  }

  function nonNegativeNumber(value, fallback = 0) {
    const parsed = moneyToNumber(value);
    return parsed >= 0 ? parsed : fallback;
  }

  function positiveInteger(value, fallback = 0, max = Number.MAX_SAFE_INTEGER) {
    const parsed = Math.ceil(nonNegativeNumber(value, fallback));
    return Math.min(parsed, max);
  }

  function text(value, maxLength, multiline = false, trim = true) {
    const normalized = String(value ?? "")
      .replace(/\u0000/g, "")
      .replace(/\r\n?/g, "\n")
      .replace(multiline ? /[\u0001-\u0008\u000B\u000C\u000E-\u001F\u007F]/g : /[\u0000-\u001F\u007F]/g, multiline ? "" : " ");
    return (trim ? normalized.trim() : normalized).slice(0, maxLength);
  }

  function validPriceTable(value) {
    if (!value || typeof value !== "object" || Array.isArray(value)) return false;
    return Object.entries(value).every(([state, price]) => STATE_CODE.test(state) && Number.isFinite(nonNegativeNumber(price)));
  }

  function validConfig(config) {
    if (!config || typeof config !== "object" || Array.isArray(config)) return false;
    const groups = ["productPrices", "processorPrices", "bumperPrices", "freight", "statePrices", "productAvailability", "card"];
    return groups.some(group => config[group] && typeof config[group] === "object" && !Array.isArray(config[group]));
  }

  function productPriceReference(minimumPrice, difalPercent, basePrice = nonNegativeNumber(minimumPrice) * 1.1) {
    const factor = 1 + nonNegativeNumber(difalPercent) / 100;
    return { minimum:nonNegativeNumber(minimumPrice) * factor, base:nonNegativeNumber(basePrice) * factor };
  }

  function parseDimensions(value) {
    const match = String(value ?? "").trim().match(/^(\d+(?:[.,]\d+)?)\s*(?:x|×|\*)\s*(\d+(?:[.,]\d+)?)\s*m?$/i);
    if (!match) return null;
    const [width, height] = match.slice(1).map(part => Number(part.replace(",", ".")));
    return width > 0 && height > 0 && width <= 100 && height <= 100 ? { width, height } : null;
  }

  function physicalDimensions(product) {
    const dimensions = parseDimensions(product?.size);
    if (!dimensions) return { width:0, height:0 };
    const transpose = Math.abs(dimensions.width / dimensions.height - product.width / product.height)
      > Math.abs(dimensions.height / dimensions.width - product.width / product.height);
    return transpose ? { width:dimensions.height / 100, height:dimensions.width / 100 }
      : { width:dimensions.width / 100, height:dimensions.height / 100 };
  }

  // 96 cm and 48 cm cabinets use commercial 1 m and 0.5 m dimensions.
  // Keep both commercial and actual measurements so a quote never promises
  // 2.00 × 1.50 m of physical LED when it supplies 1.92 × 1.44 m.
  function cabinetLayout({ product, products = [], availability = {}, width, height }) {
    const w = Number(String(width ?? "").replace(",", "."));
    const h = Number(String(height ?? "").replace(",", "."));
    if (!product || !Number.isFinite(w) || !Number.isFinite(h) || w <= 0 || h <= 0 || w > 100 || h > 100) {
      return { items:[], area:0, valid:false, error:"Informe largura e altura maiores que zero, até 100 m." };
    }
    const family = products.filter(p => availability[p.id] !== false && p.mode === product.mode && p.pitch === product.pitch && p.env === product.env && p.style === product.style);
    let large = product;
    const twice = family.find(p => Math.abs(p.width * p.height - product.width * product.height * 2) < 1e-8 && (p.width === product.width || p.height === product.height));
    if (twice) large = twice;
    const half = family.find(p => Math.abs(p.width * p.height * 2 - large.width * large.height) < 1e-8 && (p.width === large.width || p.height === large.height));
    const ceil = n => Math.ceil(n - 1e-9);
    const isMultiple = (value, step) => Math.abs(value / step - Math.round(value / step)) < 1e-8;
    const fixedHalfWidthFamily = product.mode === "fixo" && half && half.width < large.width && Math.abs(half.height - large.height) < 1e-8;
    // Painel fixo indoor de 96 cm: a meia placa fecha somente a altura.
    // Uma largura fracionada (como 2,5 m) não forma uma tela comercial válida.
    if (fixedHalfWidthFamily && (!isMultiple(w, 1) || !isMultiple(h, .5))) {
      return { items:[], area:0, valid:false, error:"Esta medida não fecha para o painel fixo indoor. Use largura inteira em metros e altura em passos de 0,5 m." };
    }
    // Rental 50x100: em telas de 1,5 m de altura e largura inteira, os
    // gabinetes 50x100 são montados deitados (1,0 × 0,5 m), sem 50x50.
    const horizontalRentalRun = product.mode === "rental"
      && Math.abs(large.height - large.width * 2) < 1e-8
      && Math.abs(h - 1.5) < 1e-8 && isMultiple(w, 1);
    if (horizontalRentalRun) {
      const fullQty = Math.round(w) * 3;
      return { valid:true, items:[{ product:large, qty:fullQty, orientation:"deitado" }],
        nominalWidth:w, nominalHeight:h, actualWidth:w, actualHeight:h, area:w * h,
        adjusted:false, rotatedLarge:true, grid:{ kind:"single", cols:Math.round(w), rows:3 } };
    }
    let cols, rows, fullQty, halfQty = 0;
    const square = Math.abs(large.width - large.height) < 1e-8;
    let unitW = large.width, unitH = large.height;
    if (half && square) {
      unitW /= 2; unitH /= 2;
      cols = ceil(w / unitW); rows = ceil(h / unitH);
      if (cols % 2 && rows % 2) {
        if ((cols + 1) * rows <= cols * (rows + 1)) cols += 1;
        else rows += 1;
      }
      fullQty = Math.floor(cols / 2) * Math.floor(rows / 2);
      halfQty = (cols * rows - fullQty * 4) / 2;
    } else if (half) {
      const splitWidth = half.width < large.width;
      unitW = splitWidth ? large.width / 2 : large.width;
      unitH = splitWidth ? large.height : large.height / 2;
      cols = ceil(w / unitW); rows = ceil(h / unitH);
      fullQty = splitWidth ? Math.floor(cols / 2) * rows : cols * Math.floor(rows / 2);
      halfQty = cols * rows - fullQty * 2;
    } else {
      cols = ceil(w / unitW); rows = ceil(h / unitH); fullQty = cols * rows;
    }
    const items = [{ product:large, qty:fullQty }, ...(half ? [{ product:half, qty:halfQty }] : [])].filter(item => item.qty > 0);
    const actual = physicalDimensions(large);
    const nominalWidth = cols * unitW, nominalHeight = rows * unitH;
    const actualWidth = nominalWidth * actual.width / large.width;
    const actualHeight = nominalHeight * actual.height / large.height;
    // Grade usada pelo desenho em escala da proposta (unidades = meia/quarto de placa quando há meia placa).
    const grid = { kind:half && square ? "square-half" : half ? (half.width < large.width ? "split-width" : "split-height") : "single", cols, rows };
    return { valid:true, items, nominalWidth, nominalHeight, actualWidth, actualHeight, area:actualWidth * actualHeight,
      adjusted:Math.abs(nominalWidth - w) > 1e-8 || Math.abs(nominalHeight - h) > 1e-8, grid };
  }

  function priceForState(product, stateTables, state) {
    const table = stateTables?.[product?.id];
    const statePrice = table?.[state];
    return Number.isFinite(Number(statePrice)) && Number(statePrice) >= 0
      ? Number(statePrice)
      : nonNegativeNumber(product?.price);
  }

  function freightCaseCount(items = []) {
    const groups = new Map();
    let hasUnsupportedFixed = false;
    items.forEach(({ product, qty, lineId }, index) => {
      const count = positiveInteger(qty);
      if (!count || !product) return;
      const rental = product.mode === "rental";
      const half = ["96x48", "48x96"].includes(product.size);
      if (!rental && product.size !== "96x96" && !half) {
        hasUnsupportedFixed = true;
        return;
      }
      // Componentes do mesmo painel compartilham a equivalência de transporte.
      const key = (rental ? "rental:" : "fixed:") + (lineId ?? index);
      const caseUnits = rental ? count / 6 : count * (half ? .5 : 1) / 3;
      groups.set(key, (groups.get(key) || 0) + caseUnits);
    });
    return { cases:[...groups.values()].reduce((sum, units) => sum + Math.ceil(units - 1e-9), 0), hasUnsupportedFixed };
  }

  function freightForCases({ cases, table, manualValue, isFob, isFree = false }) {
    const manual = String(manualValue ?? "").trim();
    if (isFob || isFree) return { amount:0, requiresManual:false, automatic:false, invalidManual:false };
    if (manual) {
      const parsed = parseMoneyInput(manual);
      if (!parsed.valid || parsed.value <= 0) {
        return { amount:0, requiresManual:true, automatic:false, invalidManual:true };
      }
      return { amount:parsed.value, requiresManual:false, automatic:false, invalidManual:false };
    }
    if (cases > 10) return { amount:0, requiresManual:true, automatic:false, invalidManual:false };
    if (cases <= 0) return { amount:0, requiresManual:false, automatic:true, invalidManual:false };
    return { amount:nonNegativeNumber(table?.[cases - 1]), requiresManual:false, automatic:true, invalidManual:false };
  }

  function cardInterestPct({ installments, perInstallmentPct, minimumPct }) {
    const count = Math.max(1, positiveInteger(installments, 1));
    const total = Math.min(100, Math.max(nonNegativeNumber(perInstallmentPct) * count, nonNegativeNumber(minimumPct)));
    return Math.round(total * 1e10) / 1e10;
  }

  function financing({ total, entry, interestPct, installments }) {
    const safeTotal = nonNegativeNumber(total);
    const requestedEntry = nonNegativeNumber(entry);
    const safeEntry = Math.min(requestedEntry, safeTotal);
    const interest = Math.min(nonNegativeNumber(interestPct), 100);
    const count = Math.max(1, positiveInteger(installments, 1, 120));
    const cardTotal = safeTotal * (1 + interest / 100);
    const remainder = safeTotal - safeEntry;
    const remainderCard = remainder * (1 + interest / 100);
    return {
      total: safeTotal,
      requestedEntry,
      entry: safeEntry,
      entryExceedsTotal: requestedEntry > safeTotal,
      interest,
      installments: count,
      cardTotal,
      installment: cardTotal / count,
      remainder,
      remainderCard,
      remainderInstallment: remainderCard / count
    };
  }

  function boletoFinancing({ total, entryPct, monthlyInterestPct, installments }) {
    const safeTotal = nonNegativeNumber(total);
    const entry = safeTotal * Math.min(100, nonNegativeNumber(entryPct)) / 100;
    const balance = safeTotal - entry;
    const count = Math.max(1, Math.round(nonNegativeNumber(installments)));
    const interestPct = nonNegativeNumber(monthlyInterestPct) * count;
    const financedBalance = balance * (1 + interestPct / 100);
    const cents = value => {
      // Desloca as casas em decimal: 10,075 deve virar 10,08, mesmo em ponto flutuante.
      const [coefficient, exponent = "0"] = String(value).split("e");
      return Math.round(Number(`${coefficient}e${Number(exponent) + 2}`)) / 100;
    };
    return { entry, balance, interestPct, financedBalance:cents(financedBalance), installment:cents(financedBalance / count) };
  }

  function includedKitDefaults(components) {
    let plates = 0, area = 0, rentalPlates = 0, rentalPlatesWithCase = 0, fixedPlates = 0;
    for (const { product, qty, noCase = false } of components) {
      if (!product) continue;
      const count = Math.max(0, Math.floor(nonNegativeNumber(qty)));
      const size = physicalDimensions(product);
      plates += count;
      area += count * size.width * size.height;
      if (product.mode === "rental") {
        rentalPlates += count;
        if (!noCase) rentalPlatesWithCase += count;
      } else fixedPlates += count;
    }
    const modules = plates ? 2 * Math.ceil(area / 8 - 1e-9) : 0;
    return { modules, masks: modules * 2, flat: modules * 2, powerSupply: plates ? 1 : 0,
      receiver: plates ? 1 : 0, powerCables: plates, networkCables: plates,
      brackets: plates, screws: plates * 4, cases: Math.ceil(rentalPlatesWithCase / 6),
      crate: null, hasRental: rentalPlates > 0, hasFixed: fixedPlates > 0 };
  }

  const api = {
    includedKitDefaults,
    parseMoneyInput,
    moneyToNumber,
    nonNegativeNumber,
    positiveInteger,
    text,
    validPriceTable,
    validConfig,
    productPriceReference,
    parseDimensions,
    physicalDimensions,
    cabinetLayout,
    priceForState,
    freightForCases,
    freightCaseCount,
    cardInterestPct,
    financing,
    boletoFinancing
  };

  if (typeof module !== "undefined" && module.exports) module.exports = api;
  root.BslQuoteCore = api;
})(typeof window !== "undefined" ? window : globalThis);
