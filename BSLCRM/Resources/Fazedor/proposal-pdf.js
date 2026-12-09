"use strict";

(() => {
  const ASSET_ROOT = "assets/proposal";
  const LOGO_WHITE = `${ASSET_ROOT}/bsl-horizontal-white.png`;
  const STORE_PHOTO = `${ASSET_ROOT}/loja-bsl.png`;
  const STOREFRONT_PHOTO = "Foto%20de%20produtos/foto%20loja%20rodape.jpg";
  const MONOGRAM = `${ASSET_ROOT}/bsl-monogram.png`;

  const Core = window.BslQuoteCore;

  const VALIDITIES = [
    ["24h", "24 horas"], ["2d", "2 dias"], ["3d", "3 dias"],
    ["4d", "4 dias"], ["5d", "5 dias"], ["6d", "6 dias"],
    ["7d", "7 dias"], ["15d", "15 dias"], ["30d", "30 dias"]
  ];

  const P4_DESCRIPTION = [
    "O Painel de LED Indoor P4 é uma excelente solução para ambientes internos que exigem alta qualidade de imagem, confiabilidade e ótimo custo-benefício. Com cores vibrantes, excelente brilho e alta taxa de atualização, entrega uma experiência visual envolvente em transmissões ao vivo, vídeos, apresentações e publicidade.",
    "Desenvolvido para visualização em médias distâncias, o P4 oferece imagens nítidas e uniformes. Exibe vídeos, apresentações, anúncios, letras de músicas, comunicados e conteúdos institucionais com excelente qualidade visual.",
    "Uma solução versátil, durável e eficiente para quem busca impacto visual e comunicação profissional em ambientes internos."
  ];

  const P4_SPECS = [
    ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD2121"],
    ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "4 mm"],
    ["Módulo de LED", "320 × 160 mm"], ["Resolução do módulo", "80 × 40 px"],
    ["Densidade de pixels", "62.500 px/m²"], ["Gabinete", "960 × 960 mm"],
    ["Resolução do gabinete", "240 × 240 px"], ["Espessura", "100 mm"],
    ["Peso por gabinete", "18 kg"], ["Material do gabinete", "Ferro"],
    ["Módulos por gabinete", "18"], ["Brilho", "1.200 a 1.500 cd/m²"],
    ["Taxa de atualização", "7.680 Hz"], ["Driver IC", "Chipone ICND1065S"],
    ["Cores", "281 trilhões"], ["Consumo máximo", "500 W/m²"],
    ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
    ["Grau de proteção", "IP33"], ["Distância ideal de visualização", "3 a 50 m"],
    ["Temperatura de operação", "-20 °C a 50 °C"], ["Sistema de controle", "NovaStar MRV208-N"]
  ];

  // Texto comercial por product.id (ver app.js para os IDs exatos). As FOTOS não ficam aqui:
  // são lidas da pasta fotos-produtos/<nome do produto>/ (front, back, structure, modules) pelo
  // servidor local, então basta colocar o arquivo na pasta para ele aparecer no app.
  // Um modelo sem texto específico recebe uma descrição baseada somente no catálogo.
  const PRODUCT_CONTENT = {
    "p4-96": {
      paragraphs: P4_DESCRIPTION,
      benefits: ["Imagem nítida e cores vibrantes", "Alta taxa de atualização: 7.680 Hz", "Manutenção frontal por módulos magnéticos", "Controle profissional NovaStar", "Excelente visualização em médias distâncias"],
      specs: P4_SPECS
    },
    "p39-out": {
      paragraphs: [
        "O Painel de LED Outdoor P3.9 é uma excelente solução com ótimo custo-benefício para a linha de eventos, aplicações residenciais e qualquer uso externo que exija qualidade de imagem aliada a economia.",
        "O modelo P3.9 Outdoor possui placas de 50 × 100 cm com 8 módulos destacáveis por placa, facilitando a manutenção. É integrado com chip de alta performance Chipone ICND1065S, garantindo altíssima durabilidade, e taxa de atualização de 7.680 Hz para captação de imagem perfeita em filmagens, sem efeito de flicker. Utiliza LEDs KingLight de 6.500 nits, proporcionando altíssimo brilho mesmo em dias de sol intenso.",
        "O gabinete do P3.9 Outdoor é fabricado em alumínio fundido, com travas de engate rápido que só se encaixam na posição correta — eliminando o risco de o painel ficar torto ou apresentar frisos entre as placas.",
        "Se você precisa de um painel de LED com ótimo custo-benefício e qualidade, esta é a solução ideal."
      ],
      benefits: [
        "8 módulos destacáveis por placa: manutenção rápida e simples",
        "Chip Chipone ICND1065S: alta performance e durabilidade",
        "Taxa de atualização de 7.680 Hz: captação de imagem sem flicker",
        "LEDs KingLight de 6.500 nits: alto brilho mesmo sob sol forte",
        "Gabinete em alumínio fundido com travas de engate rápido e encaixe guiado"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD1921"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "3,91 mm"],
        ["Módulo de LED", "250 × 250 mm"], ["Resolução do módulo", "64 × 64 px"],
        ["Pixels por módulo", "4.096"], ["Densidade de pixels", "65.536 px/m²"],
        ["Gabinete", "500 × 1.000 mm"], ["Resolução do gabinete", "128 × 256 px"],
        ["Espessura", "80 mm"], ["Peso por gabinete", "13 kg"],
        ["Material do gabinete", "Alumínio fundido (die casting)"], ["Módulos por gabinete", "8"],
        ["Brilho", "5.500 a 6.500 cd/m²"], ["Modo de varredura", "1/16 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "300 a 500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP65"], ["Distância ideal de visualização", "4 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "uf-p39-out-100": {
      paragraphs: [
        "O Painel de LED Outdoor P3.91 Fixo foi desenvolvido para instalações permanentes em ambientes externos, oferecendo alta resistência, excelente visibilidade e grande impacto visual. Com brilho elevado e proteção IP65, garante funcionamento confiável mesmo sob sol, chuva e variações climáticas.",
        "Sua estrutura robusta permite a montagem de painéis em diversos tamanhos, tornando-se uma solução ideal para comunicação visual, publicidade e entretenimento em locais de grande circulação.",
        "Com alta luminosidade e excelente definição, o Painel de LED P3.91 Outdoor proporciona imagens vibrantes e ótima visualização tanto durante o dia quanto à noite, valorizando sua marca e atraindo a atenção do público.",
        "Resistente, durável e preparado para qualquer condição climática, é a escolha ideal para instalações externas de alto desempenho."
      ],
      benefits: [
        "Proteção IP65: resistente a sol, chuva e variações climáticas",
        "Estrutura robusta em ferro para instalação fixa permanente",
        "Alta luminosidade: 5.500 a 6.500 cd/m² para visualização diurna",
        "Taxa de atualização de 7.680 Hz com chip Chipone ICND1065S",
        "Grande impacto visual para comunicação, publicidade e entretenimento"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD1921"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "3,91 mm"],
        ["Módulo de LED", "250 × 250 mm"], ["Resolução do módulo", "64 × 64 px"],
        ["Pixels por módulo", "4.096"], ["Densidade de pixels", "65.536 px/m²"],
        ["Gabinete", "1.000 × 1.000 mm"], ["Resolução do gabinete", "256 × 256 px"],
        ["Espessura", "130 mm"], ["Peso por gabinete", "30 kg"],
        ["Material do gabinete", "Ferro"], ["Módulos por gabinete", "16"],
        ["Brilho", "5.500 a 6.500 cd/m²"], ["Modo de varredura", "1/16 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "650 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP65"], ["Distância ideal de visualização", "4 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV412-N"]
      ]
    },
    "uf-p39-out-100-50": {
      paragraphs: [
        "O Painel de LED Outdoor P3.91 Fixo foi desenvolvido para instalações permanentes em ambientes externos, oferecendo alta resistência, excelente visibilidade e grande impacto visual. Com brilho elevado e proteção IP65, garante funcionamento confiável mesmo sob sol, chuva e variações climáticas.",
        "Sua estrutura robusta permite a montagem de painéis em diversos tamanhos, tornando-se uma solução ideal para comunicação visual, publicidade e entretenimento em locais de grande circulação.",
        "Com alta luminosidade e excelente definição, o Painel de LED P3.91 Outdoor proporciona imagens vibrantes e ótima visualização tanto durante o dia quanto à noite, valorizando sua marca e atraindo a atenção do público.",
        "Resistente, durável e preparado para qualquer condição climática, é a escolha ideal para instalações externas de alto desempenho."
      ],
      benefits: [
        "Proteção IP65: resistente a sol, chuva e variações climáticas",
        "Estrutura robusta em ferro para instalação fixa permanente",
        "Alta luminosidade: 5.500 a 6.500 cd/m² para visualização diurna",
        "Taxa de atualização de 7.680 Hz com chip Chipone ICND1065S",
        "Grande impacto visual para comunicação, publicidade e entretenimento"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD1921"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "3,91 mm"],
        ["Módulo de LED", "250 × 250 mm"], ["Resolução do módulo", "64 × 64 px"],
        ["Pixels por módulo", "4.096"], ["Densidade de pixels", "65.536 px/m²"],
        ["Gabinete", "1.000 × 500 mm"], ["Resolução do gabinete", "256 × 128 px"],
        ["Espessura", "130 mm"], ["Peso por gabinete", "≈15 kg"],
        ["Material do gabinete", "Ferro"], ["Módulos por gabinete", "8"],
        ["Brilho", "5.500 a 6.500 cd/m²"], ["Modo de varredura", "1/16 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "650 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP65"], ["Distância ideal de visualização", "4 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV412-N"]
      ]
    },
    "p5-96": {
      paragraphs: [
        "O Painel de LED P5 Magnético 96x96 da BSL Light combina gabinete modular e pixel pitch de 5 mm para projetos de comunicação visual em ambientes internos.",
        "Com gabinete magnético de instalação rápida e módulos destacáveis, facilita a manutenção sem abrir mão de durabilidade e estabilidade de imagem, sendo indicado para ambientes indoor que buscam ótimo desempenho visual com economia.",
        "Equipado com chip Chipone ICND2037 e LEDs KingLight, entrega cores vibrantes e boa uniformidade de brilho, sendo uma excelente porta de entrada para quem quer um painel de LED de qualidade sem pagar mais por isso."
      ],
      benefits: [
        "Gabinete magnético: instalação e manutenção rápidas",
        "Ótimo custo-benefício: qualidade BSL Light com investimento acessível",
        "Chip Chipone ICND2037 com LEDs KingLight de alta durabilidade",
        "18 módulos destacáveis por gabinete, facilitando reparos",
        "Indicado para ambientes indoor corporativos, comerciais e institucionais"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD2121"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "5 mm"],
        ["Módulo de LED", "320 × 160 mm"], ["Resolução do módulo", "64 × 32 px"],
        ["Pixels por módulo", "2.048"], ["Densidade de pixels", "40.000 px/m²"],
        ["Gabinete", "960 × 960 mm"], ["Resolução do gabinete", "192 × 192 px"],
        ["Espessura", "100 mm"], ["Peso por gabinete", "18 kg"],
        ["Material do gabinete", "Ferro"], ["Módulos por gabinete", "18"],
        ["Brilho", "1.200 a 1.500 cd/m²"], ["Modo de varredura", "1/16 scan"],
        ["Driver IC", "Chipone ICND2037"], ["Taxa de atualização", "1.920 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "300 a 500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP33"], ["Distância ideal de visualização", "5 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "p25-96": {
      paragraphs: [
        "O P2.5 Magnético é a linha premium indoor da BSL Light. Com pixel pitch de 2,5 mm e densidade de 160.000 pixels por metro quadrado, entrega uma imagem de altíssima definição, ideal para quem vai ter público próximo à tela e não pode abrir mão de nitidez.",
        "É o painel indicado para igrejas, auditórios, estúdios, recepções corporativas e qualquer ambiente onde a tela é vista de perto.",
        "Todo o conjunto é linha premium: chip Chipone ICND1065S, LED KingLight SMD2121 e sistema de controle NovaStar. A taxa de atualização de 7.680 Hz garante captação limpa em filmagens e transmissões ao vivo, sem faixas ou tremulação na imagem.",
        "O gabinete magnético de 960 × 960 mm permite montagem e manutenção rápidas, com módulos destacáveis pela frente, sem necessidade de acesso à traseira do painel."
      ],
      benefits: [
        "Altíssima definição: 160.000 pixels/m², ideal para visualização de perto",
        "Taxa de atualização de 7.680 Hz: filmagem e transmissão sem flicker",
        "Chip Chipone ICND1065S e LED KingLight SMD2121, linha premium",
        "Gabinete magnético: instalação e manutenção rápidas, com acesso frontal",
        "Controle profissional NovaStar MRV208-N"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD2121"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "2,5 mm"],
        ["Módulo de LED", "320 × 160 mm"], ["Resolução do módulo", "128 × 64 px"],
        ["Pixels por módulo", "8.192"], ["Densidade de pixels", "160.000 px/m²"],
        ["Gabinete", "960 × 960 mm"], ["Resolução do gabinete", "384 × 384 px"],
        ["Espessura", "100 mm"], ["Peso por gabinete", "18 kg"],
        ["Material do gabinete", "Ferro"], ["Módulos por gabinete", "18"],
        ["Brilho", "1.200 a 1.500 cd/m²"], ["Modo de varredura", "1/28 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "300 a 500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Umidade de operação", "10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "uf-p5-out-96": {
      paragraphs: [
        "O Painel de LED Outdoor P5 Fixo é uma solução robusta e econômica para projetos de mídia externa, oferecendo excelente visibilidade em médias e longas distâncias. Desenvolvido para instalações permanentes, possui estrutura resistente e proteção IP65, garantindo alto desempenho mesmo sob sol, chuva e demais condições climáticas.",
        "Com brilho de até 6.500 cd/m² e ampla área de visualização, é ideal para exibição de anúncios, campanhas publicitárias, informações institucionais e conteúdos promocionais que precisam alcançar um grande número de pessoas.",
        "Projetado para operação contínua, entrega imagens vibrantes, alta durabilidade e grande alcance visual, com excelente custo-benefício para projetos de publicidade externa.",
        "A escolha ideal para quem busca máxima visibilidade em campanhas de mídia outdoor e comunicação em ambientes externos."
      ],
      benefits: [
        "Proteção IP65: resistente a sol, chuva e variação climática",
        "Alto brilho: 5.500 a 6.500 cd/m², imagem nítida sob sol direto",
        "Excelente alcance visual: visualização ideal de 5 a 50 metros",
        "Estrutura robusta para instalação fixa permanente",
        "Ótimo custo-benefício para mídia externa e publicidade"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD1921"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "5 mm"],
        ["Módulo de LED", "320 × 160 mm"], ["Resolução do módulo", "64 × 32 px"],
        ["Pixels por módulo", "2.048"], ["Densidade de pixels", "40.000 px/m²"],
        ["Gabinete", "960 × 960 mm"], ["Resolução do gabinete", "192 × 192 px"],
        ["Espessura", "130 mm"], ["Peso por gabinete", "28 kg"],
        ["Material do gabinete", "Ferro"], ["Módulos por gabinete", "18"],
        ["Brilho", "5.500 a 6.500 cd/m²"], ["Modo de varredura", "1/8 scan"],
        ["Driver IC", "Chipone ICND2037"], ["Taxa de atualização", "1.920 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "250 a 450 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP65"], ["Distância ideal de visualização", "5 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "p29-in": {
      paragraphs: [
        "O Painel de LED Indoor P2.9 foi desenvolvido especialmente para eventos que exigem alta qualidade de imagem, montagem rápida e acabamento profissional. Com estrutura em alumínio fundido, combina leveza, resistência e praticidade, sendo ideal para locações e montagens temporárias.",
        "Seu pixel pitch de 2,976 mm proporciona imagens nítidas, cores vibrantes e excelente definição mesmo para o público mais próximo da tela, tornando-o perfeito para apresentações, transmissões ao vivo e experiências visuais de alto impacto.",
        "Ideal para exibição de vídeos, apresentações, conteúdos institucionais, publicidade e cenografia digital, oferecendo uma experiência visual moderna e profissional.",
        "A escolha perfeita para empresas de eventos, locadoras e produtores que buscam qualidade, praticidade e alto impacto visual."
      ],
      benefits: [
        "Alta definição: 112.896 pixels/m² para visualização de perto",
        "Gabinete em alumínio fundido: leve, resistente e de montagem rápida",
        "Taxa de atualização de 7.680 Hz: filmagem e transmissão sem flicker",
        "Chip Chipone ICND1065S com LED KingLight SMD2121",
        "Ideal para eventos, locação e cenografia digital"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD2121"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "2,976 mm"],
        ["Módulo de LED", "250 × 250 mm"], ["Resolução do módulo", "84 × 84 px"],
        ["Pixels por módulo", "7.056"], ["Densidade de pixels", "112.896 px/m²"],
        ["Gabinete", "500 × 1.000 mm"], ["Resolução do gabinete", "168 × 336 px"],
        ["Espessura", "80 mm"], ["Peso por gabinete", "13 kg"],
        ["Material do gabinete", "Alumínio fundido (die casting)"], ["Módulos por gabinete", "8"],
        ["Brilho", "1.200 a 1.500 cd/m²"], ["Modo de varredura", "1/28 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP33"], ["Distância ideal de visualização", "3 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "p29-out": {
      paragraphs: [
        "O Painel de LED Outdoor P2.9 une altíssima definição e resistência às intempéries, sendo a escolha certa para eventos externos e projetos residenciais de alto padrão.",
        "Com pixel pitch de 2,976 mm e densidade de 112.896 pixels por metro quadrado, entrega imagem nítida mesmo com o público próximo à tela. O brilho de até 6.500 cd/m² garante que o conteúdo continue perfeitamente legível sob sol direto.",
        "Proteção IP65 e gabinete em alumínio fundido asseguram operação confiável sob chuva, sol e variação de temperatura, com a leveza e a montagem rápida da linha rental.",
        "Indicado para eventos externos, áreas de lazer, fachadas e residências de alto padrão que exigem qualidade de imagem sem abrir mão da resistência."
      ],
      benefits: [
        "Altíssima definição outdoor: 112.896 pixels/m²",
        "Proteção IP65: resistente a sol, chuva e variação climática",
        "Alto brilho: 5.500 a 6.500 cd/m², nítido sob sol direto",
        "Taxa de atualização de 7.680 Hz: filmagem sem flicker",
        "Gabinete em alumínio fundido: leve e de montagem rápida"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD1415"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "2,976 mm"],
        ["Módulo de LED", "250 × 250 mm"], ["Resolução do módulo", "84 × 84 px"],
        ["Pixels por módulo", "7.056"], ["Densidade de pixels", "112.896 px/m²"],
        ["Gabinete", "500 × 1.000 mm"], ["Resolução do gabinete", "168 × 336 px"],
        ["Espessura", "80 mm"], ["Peso por gabinete", "13 kg"],
        ["Material do gabinete", "Alumínio fundido (die casting)"], ["Módulos por gabinete", "8"],
        ["Brilho", "5.500 a 6.500 cd/m²"], ["Modo de varredura", "1/21 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP65"], ["Distância ideal de visualização", "3 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "p39-in": {
      paragraphs: [
        "O Painel de LED Indoor P3.9 é a solução de melhor custo-benefício da linha rental indoor, indicada para igrejas, auditórios e eventos corporativos.",
        "Com gabinete em alumínio fundido de 50 × 100 cm e 8 módulos destacáveis, oferece montagem rápida e manutenção simples, características essenciais para quem monta e desmonta com frequência.",
        "A taxa de atualização de 7.680 Hz garante captação limpa em filmagens e transmissões ao vivo, sem faixas ou tremulação na imagem, mesmo em cultos e eventos transmitidos.",
        "Uma escolha equilibrada para quem precisa de qualidade de imagem, praticidade de montagem e investimento acessível."
      ],
      benefits: [
        "Excelente custo-benefício para igrejas, auditórios e eventos",
        "Taxa de atualização de 7.680 Hz: transmissão ao vivo sem flicker",
        "8 módulos destacáveis: manutenção rápida e simples",
        "Gabinete em alumínio fundido: leve e de montagem rápida",
        "Chip Chipone ICND1065S com LED KingLight SMD2121"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD2121"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "3,91 mm"],
        ["Módulo de LED", "250 × 250 mm"], ["Resolução do módulo", "64 × 64 px"],
        ["Pixels por módulo", "4.096"], ["Densidade de pixels", "65.536 px/m²"],
        ["Gabinete", "500 × 1.000 mm"], ["Resolução do gabinete", "128 × 256 px"],
        ["Espessura", "80 mm"], ["Peso por gabinete", "13 kg"],
        ["Material do gabinete", "Alumínio fundido (die casting)"], ["Módulos por gabinete", "8"],
        ["Brilho", "1.200 a 1.500 cd/m²"], ["Modo de varredura", "1/16 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "300 a 500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP33"], ["Distância ideal de visualização", "4 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "p18-64": {
      paragraphs: [
        "O Painel de LED P1.86 SMD Magnético 64x64 é a linha premium indoor da BSL Light, desenvolvida para quem exige o máximo em definição de imagem.",
        "Com pixel pitch de 1,86 mm e densidade de 288.900 pixels por metro quadrado, é a escolha definitiva para estúdios e ambientes que exigem visualização de curta distância com extrema nitidez.",
        "Equipado com LEDs KingLight e chip Chipone ICND1065L, entrega taxa de atualização de 7.680 Hz, garantindo captação perfeita em câmeras de estúdio e transmissões ao vivo, sem faixas ou cintilação.",
        "O gabinete magnético em alumínio de apenas 9,3 kg e 58 mm de espessura permite instalação rápida e manutenção frontal, sem necessidade de acesso à traseira do painel."
      ],
      benefits: [
        "Definição extrema: 288.900 pixels/m², a maior da linha",
        "Ideal para estúdios e visualização de curta distância",
        "Taxa de atualização de 7.680 Hz: captação perfeita em câmera",
        "Gabinete magnético em alumínio: apenas 9,3 kg e 58 mm de espessura",
        "Chip Chipone ICND1065L com LED KingLight SMD1515"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD1515"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "1,86 mm"],
        ["Módulo de LED", "320 × 160 mm"], ["Resolução do módulo", "172 × 86 px"],
        ["Pixels por módulo", "14.792"], ["Densidade de pixels", "288.900 px/m²"],
        ["Gabinete", "640 × 640 mm"], ["Resolução do gabinete", "344 × 344 px"],
        ["Espessura", "58 mm"], ["Peso por gabinete", "9,3 kg"],
        ["Material do gabinete", "Alumínio"], ["Módulos por gabinete", "8"],
        ["Brilho", "1.200 a 1.500 cd/m²"], ["Modo de varredura", "1/32 scan"],
        ["Driver IC", "Chipone ICND1065L"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "600 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP33"], ["Distância ideal de visualização", "2,5 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    },
    "p3076-96": {
      paragraphs: [
        "O Painel de LED Indoor P3.076 é uma solução de alta definição desenvolvida para ambientes internos que exigem excelente qualidade de imagem e visualização de curta distância. Com alta taxa de atualização e cores vibrantes, proporciona uma experiência visual envolvente para transmissões ao vivo, vídeos, apresentações e publicidade.",
        "Sua tecnologia oferece imagens nítidas, ótimo contraste e ampla visibilidade, tornando-o ideal para locais onde o público permanece próximo à tela e necessita de máxima qualidade de exibição.",
        "Ideal para exibição de jogos, vídeos, apresentações, anúncios, letras de músicas, comunicados e conteúdos institucionais com alta definição e excelente desempenho visual.",
        "Uma solução versátil para quem busca impacto visual, qualidade de imagem e confiabilidade em ambientes internos."
      ],
      benefits: [
        "Alta definição: 105.625 pixels/m² para visualização de perto",
        "Taxa de atualização de 7.680 Hz: filmagem e transmissão sem flicker",
        "Gabinete magnético: instalação e manutenção rápidas",
        "Chip Chipone ICND1065S com LED KingLight SMD2121",
        "Indicado para igrejas, auditórios, estúdios e ambientes corporativos"
      ],
      specs: [
        ["Marca dos LEDs", "KingLight"], ["Modelo dos LEDs", "SMD2121"],
        ["Configuração de pixel", "1R1G1B"], ["Pixel pitch", "3,076 mm"],
        ["Módulo de LED", "320 × 160 mm"], ["Resolução do módulo", "104 × 52 px"],
        ["Pixels por módulo", "5.408"], ["Densidade de pixels", "105.625 px/m²"],
        ["Gabinete", "960 × 960 mm"], ["Resolução do gabinete", "312 × 312 px"],
        ["Espessura", "100 mm"], ["Peso por gabinete", "18 kg"],
        ["Material do gabinete", "Ferro"], ["Módulos por gabinete", "18"],
        ["Brilho", "1.200 a 1.500 cd/m²"], ["Modo de varredura", "1/16 scan"],
        ["Driver IC", "Chipone ICND1065S"], ["Taxa de atualização", "7.680 Hz"],
        ["Conexão", "Flat cable HUB75"], ["Cores", "281 trilhões"],
        ["Vida útil", "≥ 100.000 horas"], ["Consumo máximo", "500 W/m²"],
        ["Ângulo de visão", "140° H / 140° V"], ["Tensão", "220 V · 50/60 Hz"],
        ["Grau de proteção", "IP33"], ["Distância ideal de visualização", "4 a 50 m"],
        ["Temperatura / umidade de operação", "-20 °C a 50 °C / 10 a 90%"],
        ["Sistema de controle", "NovaStar MRV208-N"]
      ]
    }
  };

  // Nome da pasta de fotos de cada produto, em assets/proposal/products/.
  // As pastas usam nome legível para facilitar a troca das imagens pela equipe.
  const PRODUCT_FOLDERS = {
    "p29-in": "P2.9 Indoor 50x100 Reto",
    "p29-in-curvo": "P2.9 Indoor 50x100 Curvo",
    "p29-in-quina": "P2.9 Indoor 50x100 Quina",
    "p29-out": "P2.9 Outdoor 50x100 Reto",
    "p29-out-curvo": "P2.9 Outdoor 50x100 Curvo",
    "p29-out-quina": "P2.9 Outdoor 50x100 Quina",
    "p29-in-50": "P2.9 Indoor 50x50 Reto",
    "p29-in-50c": "P2.9 Indoor 50x50 Curvo",
    "p29-in-50q": "P2.9 Indoor 50x50 Quina",
    "p29-out-50": "P2.9 Outdoor 50x50 Reto",
    "p29-out-50c": "P2.9 Outdoor 50x50 Curvo",
    "p29-out-50q": "P2.9 Outdoor 50x50 Quina",
    "p39-in": "P3.9 Indoor 50x100 Reto",
    "p39-in-curvo": "P3.9 Indoor 50x100 Curvo",
    "p39-in-quina": "P3.9 Indoor 50x100 Quina",
    "p39-out": "P3.9 Outdoor 50x100 Reto",
    "p39-out-curvo": "P3.9 Outdoor 50x100 Curvo",
    "p39-out-quina": "P3.9 Outdoor 50x100 Quina",
    "p39-in-50": "P3.9 Indoor 50x50 Reto",
    "p39-in-50c": "P3.9 Indoor 50x50 Curvo",
    "p39-in-50q": "P3.9 Indoor 50x50 Quina",
    "p39-out-50": "P3.9 Outdoor 50x50 Reto",
    "p39-out-50c": "P3.9 Outdoor 50x50 Curvo",
    "p39-out-50q": "P3.9 Outdoor 50x50 Quina",
    "uf-p39-out-100": "P3.9 Outdoor 100x100 Fixo",
    "uf-p39-out-100-50": "P3.9 Outdoor 100x50 Fixo",
    "uf-p5-out-96": "P5 Outdoor 96x96 Fixo",
    "p18-64": "P1.8 Indoor 64x64",
    "p18-64-48": "P1.8 Indoor 64x64", // mesma foto autorizada para o gabinete 64x48
    "p18-64-gob": "P1.8 Indoor 64x64", // mesmo gabinete: usa as fotos do P1.8
    "p18-64-48-gob": "P1.8 Indoor 64x64",
    "p25-96": "P2.5 Indoor 96x96",
    "p25-96-48": "P2.5 Indoor 96x48",
    "p3076-96": "P3.076 Indoor 96x96",
    "p3076-96-48": "P3.076 Indoor 96x48",
    "p4-96": "P4 Indoor 96x96",
    "p4-96-48": "P4 Indoor 96x48",
    "p5-96": "P5 Indoor 96x96",
    "p5-96-48": "P5 Indoor 96x48"
  };

  // Preenchido pelo servidor local com o que existe em assets/proposal/products/<pasta>/.
  // Formato: { "P4 Indoor 96x96": { front: "caminho", back: "caminho", ... } }
  let productImages = {};
  let productImagesVersion = 0;

  async function loadProductImages() {
    try {
      const response = await fetch("api/fazedor/product-images", { cache:"no-store", signal:AbortSignal.timeout(8000) });
      if (!response.ok) throw new Error("Fotos indisponíveis");
      productImages = await response.json();
      productImagesVersion += 1;
    } catch {
      showStatus("Não foi possível carregar as fotos. Use Atualizar fotos para tentar novamente.", true);
    }
  }

  const moneyFormatter = new Intl.NumberFormat("pt-BR", { style: "currency", currency: "BRL" });
  let catalog = null;
  let uid = 0;
  let statusTimer = null;
  const state = {
    visible: false,
    clientName: "",
    clientDocument: "",
    clientState: "SC",
    sellerName: "",
    validity: "7d",
    panels: [],
    installationEnabled: false,
    installationPrice: 0,
    processors: [],
    bumperItems: [],
    customItems: [],
    freightEnabled: false,
    freightDescription: "Frete e seguro da carga",
    freightPrice: 0,
    observation: "",
    cardInstallments: 12,
    cardMarkupPct: 18,
    cardPerInstallmentPct: 1.5,
    cardMinimumPct: 4,
    cardEntryEnabled: false,
    cardEntryValue: 0,
    boletoEntryPct: 40,
    boletoInstallments: 12,
    boletoSecondInstallments: 24,
    boletoMonthlyInterestPct: 1.5,
    // Cada forma de pagamento pode ser mostrada ou escondida no PDF.
    showAvista: true,
    showCartao: true,
    showBoleto: true,
    // Títulos das páginas removidas manualmente pela lixeirinha das miniaturas.
    hiddenPages: [],
    // Lista de itens inclusos (cortesia), exibida em duas colunas na página de investimento.
    includedItems: "",
    includedCards: [],
    // Desenho das telas em escala, ao lado de uma pessoa de 1,80 m.
    showScaleView: false,
    // Até 3 opções de orçamento no mesmo PDF. Os campos de OPTION_KEYS no nível
    // principal do estado são sempre os da opção ativa; options[] guarda as demais.
    optionTitle: "",
    optionSubtitle: "",
    options: [],
    activeOption: 0
  };

  const MAX_OPTIONS = 3;
  const OPTION_KEYS = ["panels", "processors", "bumperItems", "customItems", "installationEnabled", "installationPrice",
    "freightEnabled", "freightDescription", "freightPrice", "includedCards", "optionTitle", "optionSubtitle"];
  const optionDefaults = () => ({ panels:[], processors:[], bumperItems:[], customItems:[], installationEnabled:false,
    installationPrice:0, freightEnabled:false, freightDescription:"Frete e seguro da carga", freightPrice:0,
    includedCards:[], optionTitle:"", optionSubtitle:"" });

  function pickOption(source) {
    return Object.fromEntries(OPTION_KEYS.filter(key => source?.[key] !== undefined).map(key => [key, source[key]]));
  }

  function syncActiveOption() {
    state.options[state.activeOption] = pickOption(state);
  }

  function loadOption(index) {
    state.activeOption = index;
    Object.assign(state, optionDefaults(), pickOption(state.options[index]));
  }

  // Executa fn com os dados da opção index no lugar da opção ativa e depois restaura.
  function withOption(index, fn) {
    if (index === state.activeOption || !state.options[index]) return fn();
    syncActiveOption();
    const active = state.activeOption;
    Object.assign(state, optionDefaults(), pickOption(state.options[index]));
    try { return fn(); } finally { Object.assign(state, pickOption(state.options[active])); }
  }

  function normalizeOption(option) {
    const merged = { ...optionDefaults(), ...pickOption(option) };
    merged.panels = (Array.isArray(merged.panels) ? merged.panels : []).map(panel => ({
      ...createPanel(panel.mode || "fixo", panel.productId), ...panel, uid: panel.uid || nextId("panel") }));
    return merged;
  }

  const hasMultipleOptions = () => state.options.length > 1;
  // Confirmação da remoção feita no próprio formulário: window.confirm no Electron
  // para Windows deixa os campos sem aceitar digitação depois que a caixa fecha.
  let removeOptionPending = null;

  function optionAutoName() {
    const product = productById(state.panels[0]?.productId);
    return product ? product.pitch + " " + productEnvironment(product) : "Personalizada";
  }
  function optionName() { return state.optionTitle.trim() || "Modelo " + optionAutoName(); }
  function optionShortName() { return state.optionTitle.trim() || optionAutoName(); }

  const byId = id => document.getElementById(id);
  const numeric = value => Core.nonNegativeNumber(value);
  const integer = value => Math.max(1, Math.round(numeric(value) || 1));
  const money = value => moneyFormatter.format(numeric(value));
  const percent = value => `${numeric(value).toLocaleString("pt-BR", { maximumFractionDigits: 2 })}%`;
  const escapeHtml = value => String(value ?? "")
    .replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;")
    .replaceAll('"', "&quot;").replaceAll("'", "&#039;");

  function formatCnpj(value) {
    const digits = String(value ?? "").replace(/\D/g, "").slice(0, 14);
    return digits
      .replace(/^(\d{2})(\d)/, "$1.$2")
      .replace(/^(\d{2})\.(\d{3})(\d)/, "$1.$2.$3")
      .replace(/\.(\d{3})(\d)/, ".$1/$2")
      .replace(/(\d{4})(\d)/, "$1-$2");
  }
  function nextId(prefix) {
    uid += 1;
    return `${prefix}-${Date.now().toString(36)}-${uid}`;
  }

  function productById(id) {
    return catalog?.products.find(product => product.id === id);
  }

  function productsForMode(mode) {
    const wanted = mode === "rental" ? ["rental"] : ["fixo", "usofixo"];
    return catalog.products.filter(product => wanted.includes(product.mode) && catalog.availability[product.id] !== false);
  }

  function enabledRentalProducts() {
    return catalog.products.filter(product => product.mode === "rental" && catalog.availability[product.id] !== false);
  }

  function findRentalProduct(pitch, size, env, style) {
    return enabledRentalProducts().find(p => p.pitch === pitch && p.size === size && p.env === env && p.style === style);
  }

  function productEnvironment(product) {
    return product?.mode === "fixo" ? "Indoor" : product?.env || "Outdoor";
  }

  function usofixoPitchesForEnv(env) {
    const src = env === "Outdoor" ? "usofixo" : "fixo";
    return [...new Set(catalog.products.filter(p => p.mode === src && catalog.availability[p.id] !== false).map(p => p.pitch))];
  }

  function usofixoSizesForEnvPitch(env, pitch) {
    const src = env === "Outdoor" ? "usofixo" : "fixo";
    return catalog.products.filter(p => p.mode === src && p.pitch === pitch && catalog.availability[p.id] !== false).map(p => p.size);
  }

  function findUsofixoProduct(env, pitch, size) {
    const src = env === "Outdoor" ? "usofixo" : "fixo";
    return catalog.products.find(p => p.mode === src && p.pitch === pitch && p.size === size && catalog.availability[p.id] !== false);
  }

  function suggestedPrice(product, stateCode = state.clientState) {
    if (!product) return 0;
    try {
      const reference = catalog.priceReferenceForProduct(product.id, stateCode);
      return numeric(reference?.base ?? product.price);
    } catch {
      return numeric(product.price);
    }
  }

  function createPanel(mode = "fixo", productId = "") {
    const options = productsForMode(mode);
    const product = options.find(item => item.id === productId) || options[0];
    return {
      uid: nextId("panel"), mode, productId: product?.id || "", measure: "size",
      widthMeters: product?.width || 1, heightMeters: product?.height || 1,
      area: product ? product.width * product.height : 1, qty: 1,
      unitPrice: suggestedPrice(product), priceEdited: false, componentPrices: {}, noCase: false, selectedProductOnly: false
    };
  }

  function prefersSelectedProductOnly(product) {
    if (!product) return false;
    const productArea = product.width * product.height;
    return catalog.products.some(candidate => catalog.availability[candidate.id] !== false
      && candidate.id !== product.id && candidate.mode === product.mode && candidate.pitch === product.pitch
      && candidate.env === product.env && candidate.style === product.style
      && candidate.width * candidate.height > productArea + 1e-8);
  }

  function panelLayout(panel) {
    const product = productById(panel.productId);
    // Ao escolher uma meia placa (como 50x50) diretamente, ela é o modelo da
    // proposta. A composição automática com a placa maior continua para 50x100.
    const products = prefersSelectedProductOnly(product) ? [product] : catalog.products;
    return Core.cabinetLayout({ product, products,
      availability:catalog.availability, width:panel.widthMeters, height:panel.heightMeters });
  }

  function panelComponents(panel) {
    const product = productById(panel.productId);
    if (!product) return [];
    const layout = panel.measure === "size" ? panelLayout(panel) : null;
    const items = layout ? layout.items : [{ product, qty:panel.measure === "qty" ? integer(panel.qty)
      : Math.ceil(numeric(panel.area) / (product.width * product.height) - 1e-9) }];
    return items.filter(item => item.qty > 0).map(item => ({ ...item,
      unitPrice:item.product.id === panel.productId ? numeric(panel.unitPrice)
        : numeric(panel.componentPrices?.[item.product.id] ?? suggestedPrice(item.product)) }));
  }

  function panelQuantity(panel) { return panelComponents(panel).reduce((sum, item) => sum + item.qty, 0); }

  function panelArea(panel) {
    return panelComponents(panel).reduce((sum, item) => {
      const size = Core.physicalDimensions(item.product);
      return sum + item.qty * size.width * size.height;
    }, 0);
  }

  function panelSubtotal(panel) { return panelComponents(panel).reduce((sum, item) => sum + item.qty * item.unitPrice, 0); }

  function compositionHtml(panel) {
    const items = panelComponents(panel), layout = panel.measure === "size" ? panelLayout(panel) : null;
    const number = n => n.toLocaleString("pt-BR", { maximumFractionDigits:2 });
    if (layout && !layout.valid) return '<span class="proposal-help">' + escapeHtml(layout.error) + '</span>';
    return '<strong>' + items.map(item => item.qty + ' de ' + escapeHtml(item.product.size)).join(' e ') + '</strong>'
      + (layout?.valid ? '<span>Medida: ' + number(layout.actualWidth) + ' × ' + number(layout.actualHeight) + ' m'
        + (layout.adjusted ? ' · Medida ajustada aos gabinetes disponíveis.' : '') + '</span>' : '');
  }

  function lineItems() {
    const items = state.panels.flatMap(panel => panelComponents(panel).map(({ product, qty, unitPrice }) => ({
      qty, description:product.name, unitPrice, total:qty * unitPrice, type:"panel"
    })));
    [...state.processors, ...state.bumperItems].forEach(processor => items.push({
      qty: integer(processor.qty), description: processor.name, unitPrice: numeric(processor.unitPrice),
      total: integer(processor.qty) * numeric(processor.unitPrice), type: "processor"
    }));
    state.customItems.forEach(item => items.push({
      qty: item.noPrice ? 1 : integer(item.qty), description: item.description || "Item personalizado",
      unitPrice: item.noPrice ? 0 : numeric(item.unitPrice),
      total: item.noPrice ? 0 : integer(item.qty) * numeric(item.unitPrice),
      type: item.noPrice ? "quote" : "custom"
    }));
    if (state.freightEnabled) items.push({
      qty: 1, description: state.freightDescription || "Frete e seguro da carga", unitPrice: numeric(state.freightPrice),
      total: numeric(state.freightPrice), type: "freight"
    });
    return items;
  }

  function baseTotal() {
    return lineItems().reduce((sum, item) => sum + item.total, 0);
  }

  function grandTotal() {
    return baseTotal() + (state.installationEnabled ? numeric(state.installationPrice) : 0);
  }

  function uniqueProducts() {
    const seen = new Set();
    // A apresentação segue o modelo escolhido, mesmo durante uma medida inválida
    // ou quando a composição calculada usa somente gabinetes complementares.
    return state.panels.flatMap(panel => [productById(panel.productId),
      ...panelComponents(panel).map(item => item.product)]).filter(product => {
      if (!product || seen.has(product.id)) return false;
      seen.add(product.id);
      return true;
    });
  }

  function section(title, body, open = false) {
    return `<section class="form-section${title === "Cliente" ? " client-section" : ""}"><h2>${escapeHtml(title)}</h2>${body}</section>`;
  }

  function toggleField(name, label, on = "Ativado", off = "Desativado") {
    const options = ['installationEnabled','cardEntryEnabled'].includes(name) ? [[false,off],[true,on]] : [[true,on],[false,off]];
    return `<div class="field-row${name === 'installationEnabled' ? ' installation-row' : ''}"><label>${escapeHtml(label)}</label><div class="segmented" role="group" aria-label="${escapeHtml(label)}">${options.map(([value,text]) => `<button type="button" class="seg${state[name] === value ? " active" : ""}" data-action="toggle-scalar" data-name="${name}" data-value="${value}" aria-pressed="${state[name] === value}">${text}</button>`).join("")}</div></div>`;
  }

  function syncCardInterest() {
    state.cardMarkupPct = Core.cardInterestPct({installments:state.cardInstallments, perInstallmentPct:state.cardPerInstallmentPct, minimumPct:state.cardMinimumPct});
  }

  function segmented(name, value, options, uidValue = "") {
    return `<div class="segmented sm proposal-segmented${options.length > 3 ? " is-wrap" : ""}" role="group">
      ${options.map(([optionValue, label]) => `<button type="button" data-action="set-option"
        data-name="${escapeHtml(name)}" data-uid="${escapeHtml(uidValue)}" data-value="${escapeHtml(optionValue)}"
        aria-pressed="${value === optionValue}" class="seg${value === optionValue ? " active is-active" : ""}">${escapeHtml(label)}</button>`).join("")}
    </div>`;
  }

  function field(label, name, value, options = {}) {
    if (options.maxLength === undefined && !options.type) options.maxLength = name === "customDescription" ? 300 : 120;
    if (options.type === "textarea") options.maxLength = name === "includedItems" ? 10000 : 5000;
    const isMoney = /(?:Price|UnitPrice)$/.test(name) || name.startsWith("componentPrice:");
    if (isMoney) { options = { ...options, type:"text", inputMode:"decimal", maxLength:18 }; value = options.allowEmpty && value === "" ? "" : numeric(value).toLocaleString("pt-BR", { minimumFractionDigits:2, maximumFractionDigits:2 }); }
    const attrs = [
      `name="${escapeHtml(name)}"`,
      options.uid ? `data-uid="${escapeHtml(options.uid)}"` : "",
      options.index !== undefined ? `data-index="${options.index}"` : "",
      options.min !== undefined ? `min="${options.min}"` : "",
      options.max !== undefined ? `max="${options.max}"` : "",
      options.step !== undefined ? `step="${options.step}"` : "",
      options.placeholder ? `placeholder="${escapeHtml(options.placeholder)}"` : "",
      options.maxLength !== undefined ? `maxlength="${options.maxLength}"` : "",
      options.inputMode ? `inputmode="${escapeHtml(options.inputMode)}"` : "",
      options.required ? "required" : ""
    ].filter(Boolean).join(" ");
    if (options.type === "textarea") return `<label class="${options.wide ? "is-wide" : ""}">${escapeHtml(label)}
      <textarea ${attrs}>${escapeHtml(value)}</textarea></label>`;
    return `<label class="${options.wide ? "is-wide" : ""}">${escapeHtml(label)}
      <input type="${options.type || "text"}" value="${escapeHtml(value)}" ${attrs}></label>`;
  }

  function selectField(label, name, value, options, config = {}) {
    return `<label class="${config.wide ? "is-wide" : ""}">${escapeHtml(label)}
      <select name="${escapeHtml(name)}"${config.uid ? ` data-uid="${escapeHtml(config.uid)}"` : ""}${config.index !== undefined ? ` data-index="${config.index}"` : ""}>
        ${options.map(([optionValue, optionLabel]) => `<option value="${escapeHtml(optionValue)}"${String(value) === String(optionValue) ? " selected" : ""}>${escapeHtml(optionLabel)}</option>`).join("")}
      </select></label>`;
  }

  function panelAttrsHtml(panel) {
    const product = productById(panel.productId);
    if (panel.mode === "rental") {
      const enabled = enabledRentalProducts();
      const pitch = product?.pitch;
      const size = product?.size;
      const env = product?.env;
      const style = product?.style;
      const pitches = [...new Set(enabled.map(p => p.pitch))];
      const sizes = [...new Set(enabled.filter(p => p.pitch === pitch).map(p => p.size))];
      const environments = [...new Set(enabled.filter(p => p.pitch === pitch && p.size === size).map(p => p.env))];
      const styles = [...new Set(enabled.filter(p => p.pitch === pitch && p.size === size && p.env === env).map(p => p.style))];
      return `<div class="line-attrs">
        ${segmented("panelPitch", pitch, pitches.map(v => [v, v]), panel.uid)}
        ${segmented("panelSize", size, sizes.map(v => [v, v]), panel.uid)}
        ${segmented("panelEnv", env, environments.map(v => [v, v]), panel.uid)}
        ${segmented("panelStyle", style, styles.map(v => [v, v]), panel.uid)}
        <button type="button" class="nocase-btn${panel.noCase ? ' active' : ''}" data-action="toggle-panel-case" data-uid="${escapeHtml(panel.uid)}" aria-pressed="${Boolean(panel.noCase)}">Sem case</button>
      </div>`;
    }
    const env = productEnvironment(product);
    const pitch = product?.pitch;
    const size = product?.size;
    const pitches = usofixoPitchesForEnv(env);
    const sizes = usofixoSizesForEnvPitch(env, pitch);
    return `<div class="line-attrs proposal-fixed-attrs">
      ${segmented("panelUsofixoEnv", env, ["Indoor", "Outdoor"].filter(v => usofixoPitchesForEnv(v).length > 0).map(v => [v, v]), panel.uid)}
      <div class="proposal-fixed-options">
      ${segmented("panelUsofixoPitch", pitch, pitches.map(v => [v, v === "P1.8" ? "P1.8 SMD" : v]), panel.uid)}
      ${segmented("panelUsofixoSize", size, sizes.map(v => [v, v]), panel.uid)}
      </div>
    </div>`;
  }

  function panelCard(panel, index) {
    const product = productById(panel.productId);
    const reference = product ? catalog.priceReferenceForProduct(product.id, state.clientState) : { minimum: 0, base: 0 };
    const manualPricePending = product?.manualPriceOnly && !panel.priceEdited && numeric(panel.unitPrice) === 0;
    const quantity = panelQuantity(panel);
    const hasMultipleModels = panel.measure === "size" && panelComponents(panel).length > 1;
    const selectedPriceLabel = hasMultipleModels && product ? "Valor da placa " + product.size.replace("x", " × ") + " cm" : "Valor da placa selecionada (R$)";
    const measurementFields = panel.measure === "size"
      ? `<div class="proposal-field-grid">
          ${field("Largura desejada (m)", "panelWidth", panel.widthMeters, { type: "number", min: 0.1, step: 0.01, uid: panel.uid })}
          ${field("Altura desejada (m)", "panelHeight", panel.heightMeters, { type: "number", min: 0.1, step: 0.01, uid: panel.uid })}
        </div>`
      : panel.measure === "qty"
        ? field("Quantidade de gabinetes", "panelQty", panel.qty, { type: "number", min: 1, step: 1, uid: panel.uid })
        : field("Área desejada (m²)", "panelArea", panel.area, { type: "number", min: 0.1, step: 0.01, uid: panel.uid });
    return `<article class="product-line proposal-panel-card" data-panel-uid="${escapeHtml(panel.uid)}">
      <div class="proposal-card-head"><strong>Painel ${index + 1} · ${panel.mode === "rental" ? "Rental" : "Fixo"}${product ? ` · ${escapeHtml(product.name)}` : ""}</strong>
        <button type="button" class="remove-btn" data-action="remove-panel" data-uid="${escapeHtml(panel.uid)}">Remover</button></div>
      ${segmented("panelMode", panel.mode, [["fixo", "Fixo"], ["rental", "Rental"]], panel.uid)}
      ${panelAttrsHtml(panel)}
      ${catalog.priceReferenceHTML?.(product?.id,state.clientState) || ''}
      ${segmented("panelMeasure", panel.measure, [["size", "Medida"], ["area", "Metragem"], ["qty", "Placas"]], panel.uid)}
${panel.measure === "size" ? field("Medida rápida (largura × altura em metros)", "panelDimensions", panel.dimensionsText ?? (panel.widthMeters + "x" + panel.heightMeters), { uid:panel.uid, placeholder:"Ex.: 2x1.5 ou 2x1,5", maxLength:25 }) : ""}
${measurementFields}
<div class="panel-composition" aria-live="polite">${compositionHtml(panel)}</div>
${panelComponents(panel).filter(item => item.product.id !== panel.productId).map(item => field("Valor da placa " + item.product.size.replace("x", " × ") + " cm", "componentPrice:" + item.product.id, item.unitPrice, { uid:panel.uid })).join("")}
      ${field(selectedPriceLabel, "panelUnitPrice", manualPricePending ? "" : panel.unitPrice, { type: "number", min: 0, step: 0.01, uid: panel.uid, allowEmpty:true, required:product?.manualPriceOnly, placeholder:"Digite o preço de venda" })}
      <div class="proposal-reference-box">
        <div><span>Qtd. calculada</span><strong>${quantity}</strong></div>
        <div><span>Área fornecida</span><strong>${panelArea(panel).toLocaleString("pt-BR", { maximumFractionDigits: 2 })} m²</strong></div>
        <div><span>Ref. mínima</span><strong>${product?.manualPriceOnly && reference.minimum === 0 ? "Não definido" : money(reference.minimum)}</strong></div>
        <div><span>Subtotal</span><strong>${money(panelSubtotal(panel))}</strong></div>
      </div>
    </article>`;
  }

  function processorCard(processor, index) {
    const options = catalog.processors.map(item => [item[0], item[0]]);
    return `<article class="processor-line">
      <div class="proposal-card-head"><strong>Processadora ${index + 1}</strong>
        <button type="button" class="remove-btn" data-action="remove-processor" data-index="${index}">Remover</button></div>
      ${selectField("Modelo", "processorName", processor.name, options, { index })}
      <div class="proposal-field-grid">
        ${field("Quantidade", "processorQty", processor.qty, { type: "number", min: 1, step: 1, index })}
        ${field("Valor unitário", "processorUnitPrice", processor.unitPrice, { type: "number", min: 0, step: 0.01, index })}
      </div>
    </article>`;
  }

  function customCard(item, index) {
    return `<article class="processor-line">
      <div class="proposal-card-head"><strong>Item personalizado ${index + 1}</strong>
        <button type="button" class="remove-btn" data-action="remove-custom" data-index="${index}">Remover</button></div>
      ${field("Descrição", "customDescription", item.description, { wide: true, index })}
      <div class="proposal-toggle-line">
        <label><input type="checkbox" name="customNoPrice" data-index="${index}"${item.noPrice ? " checked" : ""}> Sem valor (a cotar)</label>
      </div>
      ${item.noPrice ? "" : `<div class="proposal-field-grid">
        ${field("Quantidade", "customQty", item.qty, { type: "number", min: 1, step: 1, index })}
        ${field("Valor unitário", "customUnitPrice", item.unitPrice, { type: "number", min: 0, step: 0.01, index })}
      </div>`}
    </article>`;
  }

  function optionsEditorHtml() {
    const active = state.activeOption;
    const tabs = state.options.map((_, index) => `<button type="button" class="proposal-option-tab${index === active ? " is-active" : ""}"
      data-action="select-option" data-option-index="${index}" aria-pressed="${index === active}">
      <strong>Opção ${index + 1}</strong><span data-option-total="${index}">${escapeHtml(withOption(index, () => money(grandTotal())))}</span></button>`).join("");
    const details = hasMultipleOptions() ? `<div class="field-grid">
        ${field("Título da opção", "optionTitle", state.optionTitle, { placeholder: "Modelo " + optionAutoName(), maxLength: 60 })}
        ${field("Frase de destaque", "optionSubtitle", state.optionSubtitle, { placeholder: "Ex.: Melhor custo-benefício.", maxLength: 90 })}
      </div>` : "";
    return `<div class="proposal-option-tabs" role="group" aria-label="Opções de orçamento">${tabs}</div>
      ${details}
      <div class="proposal-option-actions">
        ${removeOptionPending === active && hasMultipleOptions()
          ? `<button type="button" class="remove-btn" data-action="confirm-remove-option">Confirmar: remover Opção ${active + 1} e os itens dela</button>
             <button type="button" class="add-line-btn" data-action="cancel-remove-option">Cancelar</button>`
          : `${state.options.length < MAX_OPTIONS ? `<button type="button" class="add-line-btn" data-action="add-option">+ Nova opção (cópia da Opção ${active + 1})</button>` : ""}
             ${hasMultipleOptions() ? `<button type="button" class="remove-btn" data-action="remove-option">Remover Opção ${active + 1}</button>` : ""}`}
      </div>
      <p class="proposal-help">${hasMultipleOptions()
        ? "Cada opção tem seus próprios painéis, processadora, instalação, frete e itens inclusos (seções marcadas com Opção " + (active + 1) + "). Cliente, formas de pagamento e observação valem para todas. No PDF, cada opção ganha uma página de apresentação e uma de investimento."
        : "Para apresentar até 3 opções no mesmo PDF (ex.: P1.8 e P2.5 na mesma medida), crie uma nova opção e troque o modelo."}</p>`;
  }

  function renderForm() {
    const form = byId("proposalForm");
    if (!form || !catalog) return;
    const stateOptions = Object.entries(catalog.states).map(([code, label]) => [code, `${code} · ${label}`]);
    const sellerOptions = [...document.querySelectorAll('#sellerName option')].map(option => [option.value,option.textContent]);
    if (!sellerOptions.some(([value]) => value === state.sellerName)) sellerOptions.push([state.sellerName,state.sellerName || 'Selecione seu nome']);
    const group = (mode,title,subtitle) => `<div class="product-group"><div class="product-group-header"><h3>${title}</h3><span>${subtitle}</span></div>${state.panels.map((panel,index) => panel.mode === mode ? panelCard(panel,index) : '').join('')}<button type="button" class="add-line-btn" data-action="add-panel" data-mode="${mode}">+ Adicionar ${mode === 'rental' ? 'Rental' : 'Uso Fixo'}</button></div>`;
    const card = toggleField('showCartao','Mostrar no orçamento') + (state.showCartao ? `<div class="field-grid">
      ${field('Juros por parcela (%)','cardPerInstallmentPct',String(state.cardPerInstallmentPct).replace('.',','),{inputMode:'decimal'})}
      ${field('Acréscimo mínimo total (%)','cardMinimumPct',String(state.cardMinimumPct).replace('.',','),{inputMode:'decimal'})}
      ${selectField('Parcelas','cardInstallments',state.cardInstallments,Array.from({length:24},(_,i)=>[i+1,(i+1)+'x']))}
      </div><p class="proposal-help" data-card-interest-summary>Acréscimo total: ${percent(state.cardMarkupPct)}</p>${toggleField('cardEntryEnabled','Entrada + Parcelado')}${state.cardEntryEnabled ? field('Valor da entrada','cardEntryValue',state.cardEntryValue,{type:'number',min:0,step:.01}) : ''}` : '');
    const boleto = toggleField('showBoleto','Mostrar no orçamento') + (state.showBoleto ? `<div class="field-grid">
      ${field('Entrada (%)','boletoEntryPct',state.boletoEntryPct,{type:'number',min:0,max:100,step:1})}
      ${field('Juros ao mês (%)','boletoMonthlyInterestPct',state.boletoMonthlyInterestPct,{type:'number',min:0,max:100,step:.01})}
      ${field('Parcelas do saldo · opção 1','boletoInstallments',state.boletoInstallments,{type:'number',min:1,max:36,step:1})}
      ${field('Parcelas do saldo · opção 2','boletoSecondInstallments',state.boletoSecondInstallments,{type:'number',min:1,max:36,step:1})}
      </div><p class="proposal-help">Juros simples sobre o saldo após a entrada. As duas opções aparecem no PDF.</p>` : '');
    const scrollTop = form.scrollTop;
    // Seções marcadas com o sufixo pertencem à opção ativa; as demais valem para todas.
    const own = title => hasMultipleOptions() ? title + " · Opção " + (state.activeOption + 1) : title;
    form.classList.add('control-panel');
    form.innerHTML = [
      document.querySelector('.appearance-toolbar')?.outerHTML.replace('id="themeToggleBtn"','id="proposalThemeToggleBtn" data-action="toggle-theme"') || '',
      section("Cliente", `<div class="field-grid">
        ${field("Nome cliente", "clientName", state.clientName, { placeholder: "Cliente" })}
        ${selectField("Estado", "clientState", state.clientState, stateOptions)}</div><div class="field-grid">
        ${selectField("Quem é você?", "sellerName", state.sellerName, sellerOptions)}
        ${field("CNPJ do cliente", "clientDocument", state.clientDocument, { placeholder: "00.000.000/0000-00", maxLength: 18, inputMode: "numeric" })}
      </div><div class="field-row"><label>Validade da proposta</label>${segmented('validity',state.validity,VALIDITIES)}</div>`),
      section("Opções de orçamento", optionsEditorHtml()),
      section("Visualização em escala", toggleField('showScaleView','Mostrar no PDF') + `<p class="proposal-help">Adiciona uma página com o desenho das telas na medida real, divididas em gabinetes, ao lado de uma pessoa de 1,80 m. Usa os painéis informados por Medida (largura × altura).</p>`),
      section(own("Instalação"),toggleField('installationEnabled','Instalação','Sim','Não') + (state.installationEnabled ? field('Valor da instalação','installationPrice',state.installationPrice,{type:'number',min:0,step:.01}) : '')),
      section(own("Produto"),group('rental','Painéis Rental','Cases, reto, curvo ou quina') + group('fixo','Painéis Uso Fixo','Indoor ou outdoor')),
      section(own("Processadora"),state.processors.map(processorCard).join('') + '<button type="button" class="add-line-btn" data-action="add-processor">+ Processadora</button>'),
      section(own("Bumper / Gancho"),state.bumperItems.map((item,index) => `<article class="processor-line"><div class="line-remove-row"><button type="button" class="remove-btn" data-action="remove-bumper" data-index="${index}">Remover</button></div>${selectField('Modelo','bumperName',item.name,(catalog.bumpers || []).map(b=>[b.name,b.name]),{index})}<div class="field-grid">${field('Quantidade','bumperQty',item.qty,{type:'number',min:1,step:1,index})}${field('Valor unitário','bumperUnitPrice',item.unitPrice,{type:'number',min:0,step:.01,index})}</div></article>`).join('') + '<button type="button" class="add-line-btn" data-action="add-bumper">+ Bumper</button>'),
      section(own("Produto personalizado"),state.customItems.map(customCard).join('') + '<button type="button" class="add-line-btn" data-action="add-custom">+ Produto personalizado</button>'),
      section(own("Frete"),`<div class="field-grid">${field('Frete','freightPrice',state.freightEnabled ? state.freightPrice : '',{type:'number',min:0,step:.01,allowEmpty:true,placeholder:'Automático'})}</div><div class="proposal-freight-buttons"><button type="button" class="cif-btn" data-action="set-freight-fob" aria-pressed="${!state.freightEnabled}">P/ conta do comprador</button><button type="button" class="cif-btn" data-action="set-freight-free" aria-pressed="${state.freightEnabled && state.freightDescription === 'Frete grátis'}">Frete grátis</button></div>${state.freightEnabled ? field('Descrição do frete','freightDescription',state.freightDescription) : ''}`),
      section("Cartão de Crédito",card),
      section("Valor à vista",toggleField('showAvista','Mostrar no orçamento')),
      section("Boleto parcelado",boleto),
      section(own("Itens inclusos"),`<div id="proposalIncludedEditor">${includedCardsEditor()}</div>`),
      section("Observação",field('Observação','observation',state.observation,{type:'textarea',wide:true,placeholder:'Deixe vazio para não aparecer no orçamento'}))
    ].join("");
    form.scrollTop = scrollTop;
  }

  function footer(sectionName) {
    return `<footer class="proposal-page-footer"><span>BSL LIGHT · ${escapeHtml(sectionName)}</span><strong data-page-number></strong></footer>`;
  }

  // Logo + numeração no topo das páginas de conteúdo (a capa tem cabeçalho próprio).
  function pageHead() {
    return `<div class="proposal-page-head"><img src="${LOGO_WHITE}" alt="BSL Light"><span data-page-number></span></div>`;
  }

  function page(title, className, inner, id = title) {
    return `<section class="proposal-page ${className || ""}" data-page-id="${escapeHtml(id)}" data-page-title="${escapeHtml(title)}">${inner}</section>`;
  }

  function sectionTitle(number, title, subtitle = "") {
    return `<div class="proposal-section-title"><span class="proposal-section-number">${escapeHtml(number)}</span>
      <div><h2>${escapeHtml(title)}</h2>${subtitle ? `<p>${escapeHtml(subtitle)}</p>` : ""}</div></div>`;
  }

  function coverPage() {
    const today = new Date().toLocaleDateString("pt-BR");
    const validity = VALIDITIES.find(([key]) => key === state.validity)?.[1] || state.validity;
    const clientName = state.clientName || "Cliente";
    const clientCnpj = state.clientDocument;
    return page("Capa", "proposal-page--dark proposal-cover", `<div class="proposal-page-inner">
      <div class="proposal-cover-top">
        <img class="proposal-page-logo" src="${LOGO_WHITE}" alt="BSL Light">
        <div class="proposal-cover-meta">
          <div>Emissão&nbsp;${escapeHtml(today)}</div>
          <div><strong>Validade&nbsp;${escapeHtml(validity)}</strong></div>
        </div>
      </div>
      <div class="proposal-cover-main">
        <h1 class="proposal-cover-title">Proposta comercial<br>Painel de LED</h1>
        <div class="proposal-red-rule"></div>
        <p class="proposal-cover-subtitle">Solução profissional em painel de LED para ${escapeHtml(clientName)}.</p>
      </div>
      <div class="proposal-cover-grid">
        <div>
          <small>Cliente</small>
          <strong>${escapeHtml(clientName)}</strong>
          ${clientCnpj ? `<span>CNPJ ${escapeHtml(clientCnpj)}</span>` : ""}
        </div>
        <div>
          <small>Fornecedor</small>
          <strong>BRASIL SOM LUZ LTDA</strong>
          <span>CNPJ 28.229.950/0001-01</span>
        </div>
      </div>
    </div>`);
  }
  function companyPage() {
    return page("Conheça a Brasil Som Luz", "proposal-company", `<div class="proposal-page-inner">
      ${pageHead()}
      ${sectionTitle("02", "Conheça a Brasil Som Luz")}
      <div class="proposal-product-split">
        <div class="proposal-product-shot"><img src="${STORE_PHOTO}" alt="Interior da loja BSL LIGHT, com painéis de LED, iluminação e área de atendimento"></div>
        <div class="proposal-copy">
          <p>Nossa matriz fica em Quilombo, região Oeste de Santa Catarina, onde são expedidos diariamente mais de 300 metros quadrados de painel de LED.</p><p>Em estoque são 20.000 metros quadrados à pronta entrega, mais de 100 produtos diversos e uma equipe gigante por trás de toda a operação.</p><p>Somos referência nacional em painéis de LED para mais de 20 segmentos.</p>
          <ul class="proposal-list">
            <li>Compromisso com a qualidade dos produtos</li>
            <li>20 anos de know-how de mercado</li>
            <li>Logística ágil com envio diário para todo o Brasil</li>
            <li>Operação 100% legalizada com nota fiscal integral</li>
            <li>Todos os produtos à pronta entrega</li>
          </ul>
        </div>
      </div>
      <figure class="proposal-company-storefront"><img src="${STOREFRONT_PHOTO}" alt="Fachada da matriz da Brasil Som Luz em Quilombo, Santa Catarina"><figcaption>Rua das Hortênsias, 635 · Três Pinheiros · Quilombo - SC · CEP 89850-000</figcaption></figure>
    </div>`);
  }
  // ---------- Visualização em escala (pessoa de 1,80 m ao lado das telas) ----------
  const PERSON_HEIGHT_CM = 180;
  const PERSON_WIDTH_CM = 56;

  function panelGeometry(panel) {
    if (panel.measure !== "size") return null;
    const layout = panelLayout(panel);
    if (!layout.valid || !layout.grid) return null;
    return { width: layout.actualWidth * 100, height: layout.actualHeight * 100, grid: layout.grid, qty: panelQuantity(panel) };
  }

  // Retângulos dos gabinetes, em cm, a partir da grade calculada pelo núcleo.
  function cabinetRects(geometry) {
    const { kind, cols, rows } = geometry.grid;
    const uw = geometry.width / cols, uh = geometry.height / rows, rects = [];
    const add = (c, r, w, h) => rects.push([c * uw, r * uh, w * uw, h * uh]);
    const pc = Math.floor(cols / 2), pr = Math.floor(rows / 2);
    if (kind === "split-height") {
      for (let c = 0; c < cols; c++) { for (let p = 0; p < pr; p++) add(c, 2 * p, 1, 2); if (rows % 2) add(c, rows - 1, 1, 1); }
    } else if (kind === "split-width") {
      for (let r = 0; r < rows; r++) { for (let p = 0; p < pc; p++) add(2 * p, r, 2, 1); if (cols % 2) add(cols - 1, r, 1, 1); }
    } else if (kind === "square-half") {
      for (let r = 0; r < pr; r++) for (let c = 0; c < pc; c++) add(2 * c, 2 * r, 2, 2);
      if (cols % 2) for (let r = 0; r < pr; r++) add(cols - 1, 2 * r, 1, 2);
      if (rows % 2) for (let c = 0; c < pc; c++) add(2 * c, rows - 1, 2, 1);
    } else {
      for (let r = 0; r < rows; r++) for (let c = 0; c < cols; c++) add(c, r, 1, 1);
    }
    return rects;
  }

  const cm = value => Math.round(value).toLocaleString("pt-BR");
  const meters = value => (value / 100).toLocaleString("pt-BR", { minimumFractionDigits: 2, maximumFractionDigits: 2 });

  // Silhueta de pessoa em pé, 180 cm de altura, centrada em x = 0 e com os pés em y = 180.
  function personSvg(fill) {
    return `<g fill="${fill}">
      <ellipse cx="0" cy="11.5" rx="9" ry="11"/><rect x="-4.3" y="19" width="8.6" height="9" rx="2.5"/>
      <circle cx="-17" cy="33" r="7.5"/><circle cx="17" cy="33" r="7.5"/>
      <path d="M-19 33 Q-19 26 -12 26 L12 26 Q19 26 19 33 L17 94 L-17 94 Z"/>
      <rect x="-26" y="30" width="8.5" height="64" rx="4.2" transform="rotate(5 -21.75 30)"/>
      <rect x="17.5" y="30" width="8.5" height="64" rx="4.2" transform="rotate(-5 21.75 30)"/>
      <rect x="-16.8" y="88" width="15.6" height="89" rx="5.5"/><rect x="1.2" y="88" width="15.6" height="89" rx="5.5"/>
      <ellipse cx="-9.5" cy="177" rx="10" ry="3.2"/><ellipse cx="9.5" cy="177" rx="10" ry="3.2"/>
    </g>`;
  }

  function scaleSvg(geometries, maxPx, availablePx = 640) {
    const widest = Math.max(...geometries.map(g => g.width));
    const panelGap = Math.max(30, widest * .1);
    const panelsWidth = geometries.reduce((sum, g) => sum + g.width, 0) + panelGap * (geometries.length - 1);
    const personGap = Math.max(50, panelsWidth * .07);
    const maxHeight = Math.max(PERSON_HEIGHT_CM, ...geometries.map(g => g.height));
    const contentWidth = PERSON_WIDTH_CM + personGap + panelsWidth;
    // O texto acompanha a escala do desenho para manter cerca de 11 px no PDF.
    let fs = 12, left, top, bottom, width, height, labelRows = 1;
    const labels = geometries.map(g => cm(g.width) + " × " + cm(g.height) + " cm");
    for (let pass = 0; pass < 4; pass++) {
      left = fs * 5.4; top = fs * 1.4;
      // Rótulos que não cabem lado a lado descem para uma segunda linha.
      let x = left + PERSON_WIDTH_CM + personGap, lastRight = -Infinity, rows = 1;
      geometries.forEach((g, index) => {
        const labelWidth = labels[index].length * fs * .56, center = x + g.width / 2;
        if (center - labelWidth / 2 < lastRight + fs * .6) rows = 2; else lastRight = center + labelWidth / 2;
        x += g.width + panelGap;
      });
      labelRows = rows;
      bottom = fs * (labelRows === 2 ? 4.8 : 3.4);
      width = left + contentWidth + fs; height = top + maxHeight + bottom;
      fs = 11 / Math.min(availablePx / width, maxPx / height);
    }
    const floor = top + maxHeight;
    const px = fs / 11; // 1 px do PDF em cm do desenho
    const personX = left + PERSON_WIDTH_CM / 2;
    // Cores sólidas: gradientes por id falham na impressão porque as miniaturas
    // (ocultas no PDF) carregam cópias com o mesmo id.
    const parts = [];
    // Chão e cota da pessoa.
    parts.push(`<line x1="${left - fs * 1.6}" y1="${floor}" x2="${width - fs * .4}" y2="${floor}" stroke="rgba(255,255,255,.22)" stroke-width="${px.toFixed(3)}"/>`);
    const dimX = left - fs * 1.1, tick = fs * .45;
    parts.push(`<g stroke="#f05155" stroke-width="${(px * 1.4).toFixed(3)}">
      <line x1="${dimX}" y1="${floor - PERSON_HEIGHT_CM}" x2="${dimX}" y2="${floor}"/>
      <line x1="${dimX - tick}" y1="${floor - PERSON_HEIGHT_CM}" x2="${dimX + tick}" y2="${floor - PERSON_HEIGHT_CM}"/>
      <line x1="${dimX - tick}" y1="${floor}" x2="${dimX + tick}" y2="${floor}"/></g>`);
    parts.push(`<text x="${dimX - fs * .55}" y="${floor - PERSON_HEIGHT_CM + fs * .95}" fill="#fff" font-size="${fs}" font-weight="700" text-anchor="end" font-family="Arial, sans-serif">1,80 m</text>`);
    parts.push(`<g transform="translate(${personX} ${floor - PERSON_HEIGHT_CM})">${personSvg("#8f8f96")}</g>`);
    // Telas, gabinetes e cotas de largura × altura.
    let x = left + PERSON_WIDTH_CM + personGap, lastRight = -Infinity;
    geometries.forEach((g, index) => {
      const y = floor - g.height;
      const rects = cabinetRects(g);
      parts.push(`<rect x="${x}" y="${y}" width="${g.width}" height="${g.height}" fill="#2a2a2f"/>`);
      if (rects.length <= 1500) parts.push(`<g fill="none" stroke="rgba(255,255,255,.34)" stroke-width="${px.toFixed(3)}">${rects.map(([rx, ry, rw, rh]) => `<rect x="${x + rx}" y="${y + ry}" width="${rw}" height="${rh}"/>`).join("")}</g>`);
      parts.push(`<rect x="${x}" y="${y}" width="${g.width}" height="${g.height}" fill="none" stroke="rgba(255,255,255,.6)" stroke-width="${(px * 1.4).toFixed(3)}"/>`);
      const labelWidth = labels[index].length * fs * .56, center = x + g.width / 2;
      const second = labelRows === 2 && center - labelWidth / 2 < lastRight + fs * .6;
      if (!second) lastRight = center + labelWidth / 2;
      const lineY = floor + fs * 1.1, textY = floor + fs * (second ? 4.1 : 2.7);
      parts.push(`<g stroke="#f05155" stroke-width="${(px * 1.4).toFixed(3)}">
        <line x1="${x}" y1="${lineY}" x2="${x + g.width}" y2="${lineY}"/>
        <line x1="${x}" y1="${lineY - tick}" x2="${x}" y2="${lineY + tick}"/>
        <line x1="${x + g.width}" y1="${lineY - tick}" x2="${x + g.width}" y2="${lineY + tick}"/></g>`);
      parts.push(`<text x="${center}" y="${textY}" fill="#fff" font-size="${fs}" font-weight="700" text-anchor="middle" font-family="Arial, sans-serif">${escapeHtml(labels[index])}</text>`);
      x += g.width + panelGap;
    });
    return `<svg class="proposal-scale-svg" viewBox="0 0 ${width.toFixed(2)} ${height.toFixed(2)}" style="max-height:${maxPx}px" role="img"
      aria-label="Desenho em escala das telas ao lado de uma pessoa de 1,80 m" xmlns="http://www.w3.org/2000/svg">${parts.join("")}</svg>`;
  }

  // Agrupa as opções que têm exatamente a mesma composição para desenhar cada uma só uma vez.
  function scaleGroups() {
    const groups = [];
    state.options.forEach((_, index) => withOption(index, () => {
      const geometries = state.panels.map(panelGeometry).filter(Boolean);
      if (!geometries.length) return;
      const key = geometries.map(g => [g.width.toFixed(1), g.height.toFixed(1), g.grid.kind, g.grid.cols, g.grid.rows].join(":")).join("|");
      const existing = groups.find(group => group.key === key);
      if (existing) existing.options.push(index);
      else groups.push({ key, geometries, options: [index] });
    }));
    return groups;
  }

  function scaleViewPage() {
    const groups = scaleGroups();
    if (!groups.length) return "";
    const maxPx = groups.length === 1 ? 430 : groups.length === 2 ? 250 : 120;
    const figures = groups.map(group => {
      const label = !hasMultipleOptions() ? ""
        : group.options.length === state.options.length ? "Mesma composição em todas as propostas"
        : group.options.length === 1 ? "Proposta " + (group.options[0] + 1)
        : "Propostas " + group.options.map(index => index + 1).join(", ").replace(/, (\d+)$/, " e $1");
      const many = group.geometries.length > 1;
      const totalQty = group.geometries.reduce((sum, g) => sum + g.qty, 0);
      const totalArea = group.geometries.reduce((sum, g) => sum + g.width * g.height / 1e4, 0);
      const facts = group.geometries.map((g, index) => `<li><small>${many ? "Tela " + (index + 1) : "Tela"}</small>${meters(g.width)} × ${meters(g.height)} m · ${g.qty} gabinete${g.qty > 1 ? "s" : ""}</li>`);
      if (many) facts.push(`<li><small>Total</small>${totalQty} gabinetes · ${totalArea.toLocaleString("pt-BR", { maximumFractionDigits: 2 })} m² de LED</li>`);
      else facts.push(`<li><small>Área</small>${totalArea.toLocaleString("pt-BR", { maximumFractionDigits: 2 })} m² de LED</li>`);
      return `<figure class="proposal-scale-figure">
        <div class="proposal-scale-head"><img src="${LOGO_WHITE}" alt="BSL Light">${label ? `<span class="proposal-scale-label">${escapeHtml(label)}</span>` : ""}</div>
        ${scaleSvg(group.geometries, maxPx)}
        <ul class="proposal-scale-facts">${facts.join("")}</ul>
      </figure>`;
    });
    return page("Projeto em escala", "proposal-scale-page", `<div class="proposal-page-inner">
      ${pageHead()}
      ${sectionTitle("03", "Projeto em escala", "Proporção em relação a uma pessoa de 1,80 m")}
      <p class="proposal-scale-intro">Desenho das telas na medida real, com a divisão dos gabinetes, ao lado de uma pessoa de 1,80 m de altura, para facilitar a noção de tamanho no ambiente.</p>
      <div class="proposal-scale-figures">${figures.join("")}</div>
      <p class="proposal-scale-note">Ilustração gerada a partir das medidas reais dos gabinetes. A altura de instalação e o ambiente não estão representados.</p>
    </div>`, "scale-view");
  }

  // Página de abertura de cada opção quando o PDF apresenta mais de uma proposta.
  function optionDividerPage(index) {
    const pitches = [...new Set(uniqueProducts().map(product => productPills(product)[0]?.[1]).filter(Boolean))].join(" / ");
    const qty = state.panels.reduce((sum, panel) => sum + panelQuantity(panel), 0);
    const facts = [["Pixel pitch", pitches || "—"], ["Composição", qty ? qty + " gabinete" + (qty > 1 ? "s" : "") : "—"], ["Investimento", money(grandTotal())]];
    const number = String(index + 1).padStart(2, "0");
    return page("Proposta " + (index + 1), "proposal-page--dark proposal-option-divider", `<div class="proposal-page-inner">
      ${pageHead()}
      <div class="proposal-option-main">
        <span class="proposal-option-watermark" aria-hidden="true">${number}</span>
        <h1 class="proposal-option-title">Proposta ${index + 1}</h1>
        <p class="proposal-option-model">${escapeHtml(optionName())}</p>
        <div class="proposal-red-rule"></div>
        ${state.optionSubtitle.trim() ? `<p class="proposal-option-tagline">${escapeHtml(state.optionSubtitle)}</p>` : ""}
      </div>
      <div class="proposal-option-facts">${facts.map(([label, value]) => `<div><small>${label}</small><strong>${escapeHtml(value)}</strong></div>`).join("")}</div>
    </div>`, "option:" + index);
  }

  // Variações (Curvo/Quina, 50x50, 96x48) herdam o conteúdo do painel base e só
  // ajustam o que muda: formato do gabinete e dimensões da ficha técnica.
  const PRODUCT_VARIANTS = {
    "p29-in-curvo": { base: "p29-in", shape: "curvo" },
    "p29-in-quina": { base: "p29-in", shape: "quina" },
    "p29-out-curvo": { base: "p29-out", shape: "curvo" },
    "p29-out-quina": { base: "p29-out", shape: "quina" },
    "p29-in-50": { base: "p29-in", half: true },
    "p29-in-50c": { base: "p29-in", half: true, shape: "curvo" },
    "p29-in-50q": { base: "p29-in", half: true, shape: "quina" },
    "p29-out-50": { base: "p29-out", half: true },
    "p29-out-50c": { base: "p29-out", half: true, shape: "curvo" },
    "p29-out-50q": { base: "p29-out", half: true, shape: "quina" },
    "p39-in-curvo": { base: "p39-in", shape: "curvo" },
    "p39-in-quina": { base: "p39-in", shape: "quina" },
    "p39-out-curvo": { base: "p39-out", shape: "curvo" },
    "p39-out-quina": { base: "p39-out", shape: "quina" },
    "p39-in-50": { base: "p39-in", half: true },
    "p39-in-50c": { base: "p39-in", half: true, shape: "curvo" },
    "p39-in-50q": { base: "p39-in", half: true, shape: "quina" },
    "p39-out-50": { base: "p39-out", half: true },
    "p39-out-50c": { base: "p39-out", half: true, shape: "curvo" },
    "p39-out-50q": { base: "p39-out", half: true, shape: "quina" },
    "p25-96-48": { base: "p25-96", half: true },
    "p3076-96-48": { base: "p3076-96", half: true },
    "p4-96-48": { base: "p4-96", half: true },
    "p5-96-48": { base: "p5-96", half: true },
    "p18-64-gob": { base: "p18-64", shape: "gob" }
  };

  const SHAPE_TEXT = {
    curvo: "Este modelo possui gabinete curvo, que permite montar painéis em curva côncava ou convexa, criando telas arredondadas, colunas e formatos especiais sem perda de alinhamento entre as placas.",
    quina: "Este modelo possui gabinete de quina, desenvolvido para fechar cantos de 90° com acabamento perfeito, permitindo montar telas em L, cubos e estruturas fechadas.",
    gob: "Esta é a versão GOB (Glue On Board): os LEDs recebem uma camada de resina transparente que os protege contra impactos, poeira e umidade e facilita a limpeza da tela, ideal para locais com contato próximo do público."
  };

  const SHAPE_BENEFIT = {
    curvo: "Gabinete curvo: permite telas côncavas, convexas e colunas",
    quina: "Gabinete de quina: fecha cantos de 90° com acabamento perfeito",
    gob: "Proteção GOB: resina sobre os LEDs contra impactos, poeira e umidade"
  };

  // Recalcula a ficha do base para um gabinete de metade do tamanho.
  function halveSpecs(specs, product) {
    const halved = { "Gabinete": true, "Resolução do gabinete": true, "Peso por gabinete": true, "Módulos por gabinete": true };
    return specs.map(([label, value]) => {
      if (!halved[label]) return [label, value];
      if (label === "Gabinete") {
        const [w, h] = String(product.size).split("x").map(n => Number(n) * 10);
        return [label, `${w.toLocaleString("pt-BR")} × ${h.toLocaleString("pt-BR")} mm`];
      }
      if (label === "Resolução do gabinete") {
        // A metade some sempre na altura (50x100 -> 50x50, 96x96 -> 96x48).
        const nums = String(value).match(/([\d.]+)\s*×\s*([\d.]+)/);
        if (!nums) return [label, value];
        const w = Number(nums[1].replace(".", ""));
        const h = Number(nums[2].replace(".", ""));
        return [label, `${w} × ${Math.round(h / 2)} px`];
      }
      if (label === "Peso por gabinete") {
        const kg = Number(String(value).replace(/[^\d.,]/g, "").replace(",", "."));
        return kg ? [label, `≈${Math.round(kg / 2)} kg`] : [label, value];
      }
      if (label === "Módulos por gabinete") {
        const n = Number(String(value).replace(/\D/g, ""));
        return n ? [label, String(Math.round(n / 2))] : [label, value];
      }
      return [label, value];
    });
  }

  function resolveContent(product) {
    const direct = PRODUCT_CONTENT[product.id];
    if (direct) return direct;
    const variant = PRODUCT_VARIANTS[product.id];
    const base = variant && PRODUCT_CONTENT[variant.base];
    if (!base) return null;
    const baseParagraphs = base.paragraphs.map(text => text
      .replace(/P1\.86 SMD/g, variant.shape === "gob" ? "P1.86 GOB" : "P1.86 SMD")
      .replace(/(?:960|500) × (?:960|1[.]?000) mm/g, product.size.split("x").map(n => Number(n) * 10).join(" × ") + " mm")
      .replace(/50 × 100 cm|96x96/g, product.size.replace("x", " × ") + " cm")
      .replace(/8 módulos/g, variant.half ? "4 módulos" : "8 módulos"));
    const paragraphs = variant.shape
      ? [...baseParagraphs, SHAPE_TEXT[variant.shape]]
      : [...baseParagraphs];
    let benefits = variant.shape
      ? [SHAPE_BENEFIT[variant.shape], ...base.benefits.slice(0, 4)]
      : [...base.benefits];
    if (variant.half) benefits = benefits.map(text => text.replace(/18 módulos/g, "9 módulos").replace(/8 módulos/g, "4 módulos"));
    const specs = variant.half ? halveSpecs(base.specs, product) : base.specs;
    return { paragraphs, benefits, specs };
  }

  function productCopy(product) {
    const registered = resolveContent(product);
    return registered || {
      paragraphs:[product.name + ". Gabinete de " + product.size.replace("x", " × ") + " cm, com pixel pitch " + product.pitch + ".",
        product.mode === "rental" ? "Painel modular para montagem de telas em eventos. A quantidade de gabinetes é calculada conforme as medidas do projeto."
          : "Painel modular para instalação fixa em ambiente " + productEnvironment(product).toLowerCase() + ". A composição permite adequar a tela ao espaço disponível."],
      benefits:[], specs:[]
    };
  }

  function productImage(product) {
    const slots = productImages[PRODUCT_FOLDERS[product.id]] || {};
    const source = slots.front || slots.back || slots.structure || slots.modules || Object.values(slots)[0] || "";
    // A versão impede que o navegador reutilize a imagem anterior quando o arquivo
    // externo foi trocado mantendo o mesmo nome, por exemplo COSTAS.jpg.
    return source ? `${source}${source.includes("?") ? "&" : "?"}v=${productImagesVersion}` : "";
  }

  function cabinetIllustration(product) {
    const size = Core.physicalDimensions(product), w = 240, h = Math.min(410, w * size.height / size.width);
    return '<div class="cabinet-illustration"><svg viewBox="0 0 300 500" role="img" aria-label="Ilustração dimensional do gabinete">'
      + '<defs><pattern id="led-' + product.id + '" width="8" height="8" patternUnits="userSpaceOnUse"><circle cx="4" cy="4" r="1.3" fill="#ed555b"/></pattern></defs>'
      + '<rect x="30" y="40" width="' + w + '" height="' + h + '" rx="4" fill="url(#led-' + product.id + ')" stroke="#939399"/>'
      + '<text x="150" y="' + (h + 72) + '" fill="#ddd" text-anchor="middle" font-size="16">' + escapeHtml(product.size.replace('x', ' × ')) + ' cm</text></svg>'
      + '<span>Ilustração dimensional · ' + escapeHtml(product.pitch) + '</span></div>';
  }

  function productPage(product, order) {
    const copy = productCopy(product), source = productImage(product);
    return page('Produto · ' + product.pitch + ' · ' + product.size + (product.style ? ' · ' + product.style : ''), '',
      '<div class="proposal-page-inner">' + pageHead() + sectionTitle(String(order).padStart(2, '0'), product.name, '')
      + '<div class="proposal-product-split"><div class="proposal-product-shot' + (source ? '' : ' is-empty') + '">'
      + (source ? '<img src="' + escapeHtml(source) + '" alt="' + escapeHtml(product.name) + '" decoding="async">'
        : '<div class="proposal-photo-placeholder" data-photo-missing><span>Foto do produto pendente</span><small>' + escapeHtml(product.size.replace('x', ' × ')) + ' cm</small></div>')
      + '</div><div class="proposal-copy">' + copy.paragraphs.map(p => '<p>' + escapeHtml(p) + '</p>').join('') + '</div></div>'
      + '<div class="proposal-spec-pills">' + productPills(product).map(([label,value]) => '<span class="proposal-spec-pill"><small>' + escapeHtml(label) + '</small>' + escapeHtml(value) + '</span>').join('')
      + '</div></div>', 'product:' + product.id);
  }

  function productPills(product) {
    const specs = resolveContent(product)?.specs || [];
    const find = name => specs.find(([label]) => label.toLowerCase().startsWith(name))?.[1];
    return [
      ["Pixel pitch", find("pixel pitch") || product.pitch],
      ["Ambiente", product.env || (product.mode === "fixo" ? "Indoor" : "A definir")],
      ["Gabinete", find("gabinete") || `${product.size} cm`],
      ["Chip", find("driver ic") || "A cadastrar"],
      ["LED", find("modelo dos leds") ? `KingLight ${find("modelo dos leds")}` : (find("marca dos leds") || "A cadastrar")],
      ["Refresh", find("taxa de atualização") || "A cadastrar"],
      ["Brilho", find("brilho") || "A cadastrar"],
      ["Linha", product.mode === "rental" ? "Rental" : "Uso fixo"]
    ].filter(([, value]) => value && value !== "A cadastrar");
  }

  function investmentRows() {
    const items = lineItems();
    const cell = (item, value) => item.type === "courtesy" ? "Cortesia"
      : item.type === "quote" ? "A cotar" : money(value);
    const rows = items.map(item => `<tr><td>${item.type === "quote" ? "—" : item.qty}</td><td>${escapeHtml(item.description)}</td>
      <td class="proposal-unit-value">${cell(item, item.unitPrice)}</td>
      <td class="proposal-line-value">${cell(item, item.total)}</td></tr>`).join("");
    const installationRow = state.installationEnabled
      ? `<tr><td>1</td><td>Mão de obra de montagem e instalação</td>
          <td class="proposal-unit-value">${money(state.installationPrice)}</td>
          <td class="proposal-line-value">${money(state.installationPrice)}</td></tr>` : "";
    return rows + installationRow;
  }

  const INCLUDED_DEFAULTS = [
    ["modules", "Módulos de reposição"], ["masks", "Máscaras"], ["flat", "Cabos flat"],
    ["powerSupply", "Fonte"], ["receiver", "Receiver"], ["powerCables", "Cabos de energia"],
    ["networkCables", "Cabos de rede"], ["brackets", "Chapinhas"], ["screws", "Parafusos"],
    ["cases", "Cases"], ["crate", "Caixote"]
  ];

  function includedCards() {
    const defaults = Core.includedKitDefaults(state.panels.flatMap(panel => panelComponents(panel)));
    INCLUDED_DEFAULTS.forEach(([id, label]) => {
      let item = state.includedCards.find(card => card.id === id);
      if (!item) { item = { id, label, qty: defaults[id], automatic: true, removed: false }; state.includedCards.push(item); }
      if (id === "crate") item.qty = null;
      else if (item.automatic) item.qty = defaults[id];
    });
    // Máscaras e flats automáticos acompanham também a edição manual dos módulos.
    const modules = state.includedCards.find(card => card.id === "modules");
    for (const id of ["masks", "flat"]) {
      const item = state.includedCards.find(card => card.id === id);
      if (item.automatic) item.qty = modules.removed ? 0 : modules.qty * 2;
    }
    return state.includedCards.filter(item => !item.removed && (item.id !== "cases" || defaults.hasRental)
      && (item.id !== "crate" || defaults.hasFixed));
  }

  function includedCardsEditor() {
    const cards = includedCards();
    return `<div class="proposal-included-editor">${cards.map(item => `<article class="proposal-included-edit-card" data-included-card="${escapeHtml(item.id)}">
      <label>Item<input name="includedLabel" data-included-id="${escapeHtml(item.id)}" maxlength="160" value="${escapeHtml(item.label)}" required></label>
      ${item.id === "crate" ? '<p class="proposal-help">Embalagem do painel fixo · sem quantidade</p>' : `<label>Quantidade<input name="includedQty" data-included-id="${escapeHtml(item.id)}" type="number" min="0" max="1000000" step="1" value="${item.qty ?? ""}" ${item.id.startsWith("custom-") ? '' : 'required'}></label>`}
      <div class="proposal-included-card-actions"><small data-included-status>${item.automatic ? "Automático" : "Editado"}</small>
      ${!item.id.startsWith("custom-") && item.id !== "crate" ? `<button type="button" data-action="reset-included" data-included-id="${escapeHtml(item.id)}">Usar padrão</button>` : ''}
      <button type="button" class="proposal-remove-btn" data-action="remove-included" data-included-id="${escapeHtml(item.id)}" aria-label="Excluir ${escapeHtml(item.label)}">Excluir</button></div>
    </article>`).join("")}</div>
    <div class="proposal-add-row"><button type="button" class="proposal-add-btn" data-action="add-included">+ Item incluso</button>
    ${state.includedCards.some(item => item.removed) ? '<button type="button" class="proposal-add-btn" data-action="restore-included">Restaurar excluídos</button>' : ''}</div>
    <p class="proposal-help">2 módulos por bloco de até 8 m²; máscaras e flats: 2 por módulo. Por placa: 1 chapinha, 4 parafusos e 1 cabo de cada tipo. Rental: 6 placas por case. Fonte e receiver: 1 de cada por proposta. Quantidade zero não aparece no PDF. Edições manuais são mantidas.</p>`;
  }

  function includedItemsBlock() {
    const items = includedCards().filter(item => item.label.trim() && (item.qty === null || item.qty > 0));
    if (!items.length) return "";
    return `<div class="proposal-included">
      <span class="proposal-included-title">Incluso na proposta</span>
      <ul class="proposal-included-list">${items.map(item => `<li data-included-pdf="${escapeHtml(item.id)}">${item.qty === null ? '' : `<strong>${item.qty.toLocaleString("pt-BR")}</strong>`}<span>${escapeHtml(item.label)}</span></li>`).join("")}</ul>
    </div>`;
  }

  // Faixas horizontais de largura total, no formato da proposta modelo:
  // rótulo (e subtítulo opcional) à esquerda, valor grande à direita.
  function paymentBand(label, sub, value, modifier = "", valueNote = "") {
    return `<div class="proposal-payment-band${modifier}">
      <div><span>${escapeHtml(label)}</span>${sub ? `<small>${escapeHtml(sub)}</small>` : ""}</div>
      ${valueNote ? `<div class="proposal-payment-value"><strong>${escapeHtml(value)}</strong><small>${escapeHtml(valueNote)}</small></div>` : `<strong>${escapeHtml(value)}</strong>`}
    </div>`;
  }

  function paymentCards() {
    const total = grandTotal();
    const installments = integer(state.cardInstallments);
    const financing = Core.financing({ total, entry:state.cardEntryEnabled ? state.cardEntryValue : 0,
      interestPct:state.cardMarkupPct, installments });
    const bands = [];
    if (state.showAvista) {
      bands.push(paymentBand("Valor total à vista", `Validade comercial: ${VALIDITIES.find(([key]) => key === state.validity)?.[1] || state.validity}`, money(total), " is-total"));
    }
    if (state.showBoleto) {
      const entryPct = Math.min(100, numeric(state.boletoEntryPct));
      const monthlyInterestPct = numeric(state.boletoMonthlyInterestPct);
      const options = [state.boletoInstallments, state.boletoSecondInstallments].map(integer);
      const plans = options.map(installments => Core.boletoFinancing({ total, entryPct, monthlyInterestPct, installments }));
      // Título e entrada viajam juntos para evitar título isolado na continuação.
      bands.push(`<div class="proposal-boleto-start"><h3 class="proposal-boleto-title">Parcelado no boleto</h3>${paymentBand(`Entrada ${percent(entryPct)}`, "", money(plans[0].entry), " is-boleto")}</div>`);
      plans.forEach((plan, index) => {
        bands.push(paymentBand(`${index ? "Ou saldo" : "Saldo"} em ${options[index]}x de`, "", money(plan.installment), " is-boleto", "por parcela no boleto"));
      });
    }
    if (state.showCartao) {
      const markup = numeric(state.cardMarkupPct);
      if (state.cardEntryEnabled && financing.entry > 0) {
        bands.push(paymentBand("Cartão · entrada", `Saldo para parcelar: ${money(financing.remainder)}`, money(financing.entry)));
      }
      if (!state.cardEntryEnabled || financing.remainder > 0) {
        // Divide o acréscimo simples total pelo número de parcelas somente para exibição.
        const sub = markup
          ? `${installments}x sobre o saldo com acréscimo de ${percent(markup / installments)} por parcela`
          : `${installments}x sobre o saldo sem juros`;
        const value = state.cardEntryEnabled ? financing.remainderInstallment : financing.installment;
        bands.push(paymentBand("Pagamento no cartão de crédito", sub, `${installments}x ${money(value)}`, "", `Total ${markup ? "com" : "sem"} juros ${money(financing.entry + financing.remainderCard)}`));
      }
    }
    return bands.join("");
  }
  function investmentPage(order, optionIndex = 0) {
    const multi = hasMultipleOptions();
    const id = multi ? "investment-option:" + optionIndex : "Investimento";
    const title = multi ? "Investimento · Proposta " + (optionIndex + 1) : "Investimento";
    return page(title, "proposal-investment-page", `<div class="proposal-page-inner">
      ${pageHead()}
      ${sectionTitle(String(order).padStart(2, "0"), multi ? "Investimento " + optionShortName() : "Investimento",
        multi ? "Proposta " + (optionIndex + 1) + " · valores totais dos itens" : "Valores totais dos itens")}
      <table class="proposal-investment-table"><thead><tr><th>Qtd.</th><th>Descrição do item</th><th>Valor unitário</th><th>Valor total</th></tr></thead>
        <tbody>${investmentRows()}</tbody></table>
      ${includedItemsBlock()}
      <p class="proposal-installation-note">${state.installationEnabled
        ? "A instalação refere-se à fixação dos gabinetes em parede ou estrutura pré-fornecida pelo comprador para formação do display de imagem. O suporte metálico e elétrico, se necessários, são por conta do comprador."
        : "A mão de obra de instalação é de responsabilidade do comprador. O vendedor oferece suporte técnico online e remoto, mediante agendamento."}</p>
      ${state.observation.trim() ? `<div class="proposal-observation"><strong>OBS:</strong> ${escapeHtml(state.observation)}</div>` : ""}
      <div class="proposal-payment-bands">${paymentCards()}</div>
      ${state.showBoleto ? `<p class="proposal-installation-note">Condições de boleto sujeitas à análise de crédito e à aprovação comercial.</p>` : ""}
    </div>`, id);
  }

  function paginateInvestment(container, source) {
    if (!source) return;
    const baseId = source.dataset.pageId, baseTitle = source.dataset.pageTitle;
    const original = source.querySelector(".proposal-page-inner");
    const head = original.querySelector(".proposal-page-head").outerHTML;
    const title = original.querySelector(".proposal-section-title").outerHTML;
    const end = original.querySelector(".proposal-page-footer")?.outerHTML || "";
    const table = original.querySelector("table");
    const rows = [...table.tBodies[0].rows];
    // Reserva espaço para os números efetivamente exibidos, inclusive nas continuações.
    const context = document.createElement("canvas").getContext("2d");
    if (context) {
      [[0, 58, 100], [2, 135, 210], [3, 145, 220]].forEach(([column, minimum, maximum]) => {
        let width = minimum;
        rows.forEach(row => {
          const cell = row.cells[column], style = getComputedStyle(cell);
          context.font = style.fontWeight + " " + style.fontSize + " " + style.fontFamily;
          width = Math.max(width, context.measureText(cell.textContent).width
            + parseFloat(style.paddingLeft) + parseFloat(style.paddingRight) + 2);
        });
        table.tHead.rows[0].cells[column].style.width = Math.ceil(Math.min(maximum, width)) + "px";
      });
    }
    const blocks = [...original.children].filter(child => !child.matches(".proposal-page-head, .proposal-section-title, table, footer"));
    let current, body, currentTable = null, index = 0;
    function nextPage() {
      current = document.createElement("section");
      current.className = "proposal-page";
      current.dataset.pageId = !index ? baseId : baseId === "Investimento" ? "investment:" + index : baseId + ":" + index;
      current.dataset.pageTitle = index ? baseTitle + " · continuação " + index : baseTitle;
      current.innerHTML = '<div class="proposal-page-inner">' + head + title + '<div class="proposal-flow-body"></div>' + end + '</div>';
      container.insertBefore(current, source);
      body = current.querySelector(".proposal-flow-body");
      currentTable = null; index += 1;
    }
    function newTable() {
      currentTable = table.cloneNode(false);
      currentTable.append(table.tHead.cloneNode(true), document.createElement("tbody"));
      body.append(currentTable);
    }
    function overflowing() { return body.scrollHeight > body.clientHeight + 1; }
    nextPage();
    if (!body.clientHeight) { current.remove(); return; }
    rows.forEach(row => {
      if (!currentTable) newTable();
      currentTable.tBodies[0].append(row);
      if (overflowing() && currentTable.tBodies[0].rows.length > 1) {
        row.remove(); nextPage(); newTable(); currentTable.tBodies[0].append(row);
      }
    });
    const chunks = [];
    blocks.forEach(block => {
      if (block.classList.contains("proposal-payment-bands")) {
        [...block.children].forEach(band => { const wrapper = block.cloneNode(false); wrapper.append(band); chunks.push(wrapper); });
      } else if (block.classList.contains("proposal-included")) {
        const items = [...block.querySelectorAll("li")];
        for (let i = 0; i < items.length; i += 12) {
          const wrapper = block.cloneNode(false), list = document.createElement("ul");
          list.className = "proposal-included-list";
          list.append(...items.slice(i, i + 12));
          wrapper.append(block.firstElementChild.cloneNode(true), list); chunks.push(wrapper);
        }
      } else if (block.classList.contains("proposal-observation") && block.textContent.length > 700) {
        const words = block.textContent.split(/\s+/); let text = "";
        words.forEach(word => { if ((text + word).length > 700) { const piece = block.cloneNode(false); piece.textContent = text; chunks.push(piece); text = ""; } text += word + " "; });
        if (text) { const piece = block.cloneNode(false); piece.textContent = text; chunks.push(piece); }
      } else chunks.push(block);
    });
    chunks.forEach(block => {
      body.append(block);
      if (overflowing() && body.children.length > 1) { block.remove(); nextPage(); body.append(block); }
    });
    source.remove();
  }

  function renderPages() {
    const container = byId("proposalPages");
    if (!container) return;
    let order = 2;
    const pages = [coverPage(), companyPage()];
    if (state.showScaleView) { const scale = scaleViewPage(); if (scale) pages.push(scale); }
    if (!hasMultipleOptions()) {
      uniqueProducts().forEach(product => {
        pages.push(productPage(product, order)); order += 1;
      });
      pages.push(investmentPage(order));
    } else {
      // Cada opção: apresentação, produtos ainda não exibidos e investimento próprio.
      const shown = new Set();
      state.options.forEach((_, index) => withOption(index, () => {
        pages.push(optionDividerPage(index));
        uniqueProducts().forEach(product => {
          if (shown.has(product.id)) return;
          shown.add(product.id);
          pages.push(productPage(product, order)); order += 1;
        });
        pages.push(investmentPage(order, index)); order += 1;
      }));
    }
    container.innerHTML = pages.join("");
    if (state.visible) container.querySelectorAll(".proposal-investment-page").forEach(source => paginateInvestment(container, source));
    // Remove as páginas que o usuário excluiu pela lixeirinha (reversível em "Restaurar páginas").
    container.querySelectorAll(".proposal-page").forEach(element => {
      if (state.hiddenPages.includes(element.dataset.pageId)) element.remove();
    });
    const pageElements = [...container.querySelectorAll(".proposal-page")];
    pageElements.forEach((element, index) => {
      element.dataset.pageIndex = String(index);
      // A posição final, após exclusões, é a referência de toda a numeração.
      const pageNumber = String(index + 1).padStart(2, "0");
      element.querySelectorAll(".proposal-section-number").forEach(node => {
        node.textContent = pageNumber;
      });
      element.querySelectorAll("[data-page-number]").forEach(node => {
        node.textContent = `${pageNumber} / ${String(pageElements.length).padStart(2, "0")}`;
      });
    });
    byId("proposalPageCount").textContent = `${pageElements.length} páginas`;
    renderThumbnails(pageElements);
  }

  function renderThumbnails(pageElements) {
    const thumbnails = byId("proposalThumbnails");
    if (!thumbnails) return;
    thumbnails.innerHTML = "";
    pageElements.forEach((pageElement, index) => {
      const item = document.createElement("div");
      item.className = `proposal-thumbnail${index === 0 ? " is-active" : ""}`;
      item.dataset.pageIndex = String(index);
      item.tabIndex = 0;
      item.setAttribute("role", "button");
      item.setAttribute("aria-label", "Ir para " + pageElement.dataset.pageTitle);
      const frame = document.createElement("span");
      frame.className = "proposal-thumbnail-frame";
      frame.append(pageElement.cloneNode(true));
      const label = document.createElement("span");
      label.className = "proposal-thumbnail-label";
      label.textContent = `${String(index + 1).padStart(2, "0")} · ${pageElement.dataset.pageTitle}`;
      const remove = document.createElement("button");
      remove.type = "button";
      remove.className = "proposal-thumbnail-remove";
      remove.dataset.action = "hide-page";
      remove.dataset.pageId = pageElement.dataset.pageId;
      remove.dataset.pageTitle = pageElement.dataset.pageTitle;
      remove.disabled = pageElements.length === 1;
      remove.title = "Excluir esta página do PDF";
      remove.setAttribute("aria-label", `Excluir a página ${pageElement.dataset.pageTitle}`);
      remove.innerHTML = `<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 7h16M10 4h4M6 7l1 13h10l1-13M10 11v6M14 11v6"/></svg>`;
      item.append(frame, label, remove);
      thumbnails.append(item);
    });
    renderRestoreButton(thumbnails);
  }

  function renderRestoreButton(thumbnails) {
    if (!state.hiddenPages.length) return;
    const restore = document.createElement("button");
    restore.type = "button";
    restore.className = "proposal-thumbnail-restore";
    restore.dataset.action = "restore-pages";
    restore.textContent = `Restaurar ${state.hiddenPages.length} página${state.hiddenPages.length > 1 ? "s" : ""}`;
    thumbnails.append(restore);
  }

  function renderPreview() {
    const viewport = byId("proposalPagesViewport");
    const thumbnails = byId("proposalThumbnails");
    const position = {
      top: viewport?.scrollTop || 0,
      left: viewport?.scrollLeft || 0,
      thumbnailsTop: thumbnails?.scrollTop || 0,
      activePage: thumbnails?.querySelector(".proposal-thumbnail.is-active")?.dataset.pageIndex || "0"
    };
    renderPages();
    updateLiveSummary();
    fitPreview();
    const restorePosition = () => {
      if (viewport) {
        viewport.scrollTop = position.top;
        viewport.scrollLeft = position.left;
      }
      if (thumbnails) {
        thumbnails.scrollTop = position.thumbnailsTop;
        thumbnails.querySelectorAll(".proposal-thumbnail").forEach(thumbnail => {
          thumbnail.classList.toggle("is-active", thumbnail.dataset.pageIndex === position.activePage);
        });
      }
    };
    restorePosition();
    requestAnimationFrame(restorePosition);
  }

  let previewFrame = null;
  function schedulePreview() {
    saveDraft();
    if (previewFrame !== null) return;
    previewFrame = requestAnimationFrame(() => { previewFrame = null; renderPreview(); });
  }

  function updateLiveSummary() {
    const cards = includedCards();
    const editor = byId("proposalIncludedEditor");
    if (editor) {
      const ids = [...editor.querySelectorAll('[data-included-card]')].map(el => el.dataset.includedCard);
      if (ids.join('|') !== cards.map(item => item.id).join('|')) editor.innerHTML = includedCardsEditor();
      else cards.forEach(item => {
        const card = [...editor.querySelectorAll('[data-included-card]')].find(el => el.dataset.includedCard === item.id);
        const input = card?.querySelector('[name="includedQty"]');
        if (input && document.activeElement !== input) input.value = item.qty ?? '';
        const status = card?.querySelector('[data-included-status]');
        if (status) status.textContent = item.automatic ? 'Automático' : 'Editado';
      });
    }
    state.panels.forEach(panel => {
      const card = byId("proposalForm").querySelector('[data-panel-uid="' + panel.uid + '"]');
      const values = card?.querySelectorAll(".proposal-reference-box strong");
      if (values?.length) { values[0].textContent = panelQuantity(panel); values[1].textContent = panelArea(panel).toLocaleString("pt-BR", { maximumFractionDigits:2 }) + " m²"; values[3].textContent = money(panelSubtotal(panel)); }
      const composition = card?.querySelector(".panel-composition");
      if (composition) composition.innerHTML = compositionHtml(panel);
    });
    const total = byId("proposalLiveTotal");
    if (total) total.textContent = money(grandTotal());
    const optionTotal = byId("proposalForm").querySelector('[data-option-total="' + state.activeOption + '"]');
    if (optionTotal) optionTotal.textContent = money(grandTotal());
    const cardSummary = byId('proposalForm').querySelector('[data-card-interest-summary]');
    if (cardSummary) cardSummary.textContent = `Acréscimo total: ${percent(state.cardMarkupPct)}`;
  }

  const DRAFT_KEY = "bsl_proposal_draft_v2";
  function validDraft(draft) {
    if (!draft || typeof draft !== "object" || Array.isArray(draft)) return false;
    const amount = value => typeof value === "number" && Number.isFinite(value) && value >= 0 && value <= 1e9;
    const text = (value, max) => typeof value === "string" && value.length <= max;
    if (!text(draft.clientName, 120) || !text(draft.observation, 5000) || !text(draft.includedItems, 10000) || !catalog.states[draft.clientState]) return false;
    if (draft.includedCards !== undefined && (!Array.isArray(draft.includedCards) || draft.includedCards.length > 100
      || new Set(draft.includedCards.map(item => item?.id)).size !== draft.includedCards.length
      || !draft.includedCards.every(item => item && text(item.id, 100) && /^[a-zA-Z0-9-]+$/.test(item.id)
        && (INCLUDED_DEFAULTS.some(([id]) => id === item.id) || item.id.startsWith('custom-'))
        && text(item.label, 160) && (item.qty === null || (Number.isInteger(item.qty) && item.qty >= 0 && item.qty <= 1000000))
        && typeof item.automatic === 'boolean' && typeof item.removed === 'boolean'))) return false;
    if (!["panels", "processors", "customItems", "hiddenPages"].every(key => Array.isArray(draft[key]) && draft[key].length <= 100)) return false;
    if (!draft.hiddenPages.every(id => text(id, 200))) return false;
    if (!draft.panels.every(panel => panel && productById(panel.productId) && amount(panel.unitPrice)
      && ["size", "area", "qty"].includes(panel.measure) && ["fixo", "rental"].includes(panel.mode)
      && amount(panel.qty) && amount(panel.area) && amount(panel.widthMeters) && amount(panel.heightMeters)
      && (!panel.componentPrices || Object.values(panel.componentPrices).every(amount)))) return false;
    if (!draft.processors.every(item => item && text(item.name, 200) && amount(item.qty) && amount(item.unitPrice))) return false;
    if (draft.bumperItems !== undefined && (!Array.isArray(draft.bumperItems) || draft.bumperItems.length > 100 || !draft.bumperItems.every(item => item && text(item.name,200) && amount(item.qty) && amount(item.unitPrice)))) return false;
    if (!draft.customItems.every(item => item && text(item.description, 300) && amount(item.qty) && amount(item.unitPrice))) return false;
    if (!["installationPrice", "freightPrice", "cardMarkupPct", "boletoEntryPct", "cardInstallments", "boletoInstallments"].every(key => amount(draft[key]))) return false;
    if (!Number.isInteger(draft.cardInstallments) || draft.cardInstallments < 1 || draft.cardInstallments > 24 || !Number.isInteger(draft.boletoInstallments) || draft.boletoInstallments < 1 || draft.boletoInstallments > 36 || draft.boletoEntryPct > 100 || draft.cardMarkupPct > 100) return false;
    if (['cardPerInstallmentPct','cardMinimumPct'].some(key => draft[key] !== undefined && (!amount(draft[key]) || draft[key] > 100))) return false;
    if (draft.boletoMonthlyInterestPct !== undefined && (!amount(draft.boletoMonthlyInterestPct) || draft.boletoMonthlyInterestPct > 100)) return false;
    if (draft.boletoSecondInstallments !== undefined && (!Number.isInteger(draft.boletoSecondInstallments) || draft.boletoSecondInstallments < 1 || draft.boletoSecondInstallments > 36)) return false;
    if (draft.boletoMarkupPct !== undefined && (!amount(draft.boletoMarkupPct) || draft.boletoMarkupPct > 100)) return false;
    if (!["installationEnabled", "freightEnabled", "showAvista", "showCartao", "showBoleto"].every(key => typeof draft[key] === "boolean")) return false;
    if (draft.showScaleView !== undefined && typeof draft.showScaleView !== "boolean") return false;
    if ((draft.optionTitle !== undefined && !text(draft.optionTitle, 60)) || (draft.optionSubtitle !== undefined && !text(draft.optionSubtitle, 90))) return false;
    if (draft.options !== undefined && draft.options !== null) {
      if (!Array.isArray(draft.options) || !draft.options.length || draft.options.length > MAX_OPTIONS) return false;
      if (!Number.isInteger(draft.activeOption) || draft.activeOption < 0 || draft.activeOption >= draft.options.length) return false;
      // Cada opção passa pelas mesmas regras do rascunho, com os dados dela no lugar dos atuais.
      if (!draft.options.every(option => option && typeof option === "object" && !Array.isArray(option)
        && validDraft({ ...draft, ...option, options: undefined }))) return false;
    }
    return true;
  }
  function saveDraft() {
    try { syncActiveOption(); const { visible, ...draft } = state; localStorage.setItem(DRAFT_KEY, JSON.stringify(draft)); }
    catch { showStatus("Não foi possível salvar o rascunho. Exporte um backup da proposta.", true); }
  }

  function showStatus(message, isError = false) {
    const status = byId("proposalStatus");
    if (!status) return;
    clearTimeout(statusTimer);
    status.textContent = message;
    status.classList.toggle("is-error", isError);
    status.classList.add("is-visible");
    statusTimer = setTimeout(() => status.classList.remove("is-visible"), isError ? 15000 : 7000);
  }

  function toggleView(force) {
    const workspace = byId("proposalWorkspace");
    const toggle = byId("toggleAppViewBtn");
    const next = typeof force === "boolean" ? force : !state.visible;
    state.visible = next;
    document.body.classList.toggle("proposal-mode", next);
    workspace.classList.toggle("hidden", !next);
    workspace.setAttribute("aria-hidden", String(!next));
    toggle.setAttribute("aria-expanded", String(next));
    toggle.querySelector("span").textContent = next ? "Voltar ao orçamento" : "Proposta em PDF";
    if (next) renderPreview();
  }

  function updateScalar(name, rawValue, isCheckbox = false) {
    const textFields = new Set(["clientName", "clientDocument", "sellerName", "freightDescription", "observation", "includedItems", "optionTitle", "optionSubtitle"]);
    const numberFields = new Set(["installationPrice", "freightPrice", "cardInstallments", "cardMarkupPct", "cardPerInstallmentPct", "cardMinimumPct", "cardEntryValue", "boletoEntryPct", "boletoInstallments", "boletoSecondInstallments", "boletoMonthlyInterestPct"]);
    if (textFields.has(name)) state[name] = name === "clientDocument" ? formatCnpj(rawValue) : Core.text(rawValue, name === "includedItems" ? 10000 : name === "observation" ? 5000 : name === "optionTitle" ? 60 : name === "optionSubtitle" ? 90 : 120, ["includedItems", "observation"].includes(name), false);
    else if (numberFields.has(name)) {
      const limits = { cardInstallments:24, cardPerInstallmentPct:100, cardMinimumPct:100, boletoInstallments:36, boletoSecondInstallments:36, boletoEntryPct:100, cardMarkupPct:100, boletoMonthlyInterestPct:100 };
      state[name] = Math.min(limits[name] ?? 1e9, name.endsWith("Installments") ? integer(rawValue) : numeric(rawValue));
      if (['cardInstallments','cardPerInstallmentPct','cardMinimumPct'].includes(name)) syncCardInterest();
      if (name === 'freightPrice') { if (!state.freightEnabled || state.freightDescription === 'Frete grátis') state.freightDescription = 'Frete e seguro da carga'; state.freightEnabled = true; }
    }
    else if (["installationEnabled", "freightEnabled", "showAvista", "showCartao", "showBoleto", "cardEntryEnabled", "showScaleView"].includes(name)) state[name] = isCheckbox;
    else if (["clientState", "validity"].includes(name)) state[name] = rawValue;
  }

  function updatePanelInput(target) {
    const inputValue = target.type === "number" ? target.valueAsNumber : target.value;
    const panel = state.panels.find(item => item.uid === target.dataset.uid);
    if (!panel) return;
    if (target.name === "panelProduct") {
      selectPanelProduct(panel, productById(target.value));
    } else if (target.name === "panelWidth") panel.widthMeters = numeric(inputValue);
    else if (target.name === "panelHeight") panel.heightMeters = numeric(inputValue);
    else if (target.name === "panelArea") panel.area = numeric(inputValue);
    else if (target.name === "panelQty") panel.qty = integer(inputValue);
    else if (target.name === "panelNoCase") panel.noCase = target.checked;
    else if (target.name === "panelUnitPrice") { panel.unitPrice = numeric(inputValue); panel.priceEdited = true; }
    else if (target.name.startsWith("componentPrice:")) { panel.componentPrices ||= {}; panel.componentPrices[target.name.split(":")[1]] = numeric(inputValue); }
    else if (target.name === "panelDimensions") {
      panel.dimensionsText = target.value;
      const dims = Core.parseDimensions(target.value);
      target.setCustomValidity(dims ? "" : "Use uma medida como 2x1.5, até 100 m.");
      target.setAttribute("aria-invalid", String(!dims));
      if (dims) { panel.widthMeters = dims.width; panel.heightMeters = dims.height; }
    }
    if (["panelWidth", "panelHeight"].includes(target.name)) delete panel.dimensionsText;
  }

  function selectPanelProduct(panel, nextProduct) {
    if (!nextProduct || catalog.availability[nextProduct.id] === false) {
      showStatus("Essa combinação não está disponível. Escolha uma das opções habilitadas.", true);
      return;
    }
    if (panel.productId === nextProduct.id) return;
    panel.mode = nextProduct.mode === "rental" ? "rental" : "fixo";
    panel.productId = nextProduct.id;
    panel.unitPrice = suggestedPrice(nextProduct);
    panel.priceEdited = false;
    panel.componentPrices = {};
    panel.selectedProductOnly = prefersSelectedProductOnly(nextProduct);
  }

  function applyPanelAttr(panel, name, value) {
    const product = productById(panel.productId);
    const fields = { panelPitch:"pitch", panelSize:"size", panelEnv:"env", panelStyle:"style",
      panelUsofixoEnv:"env", panelUsofixoPitch:"pitch", panelUsofixoSize:"size", panelMode:"mode" };
    const field = fields[name];
    if (!field) return;
    const attribute = (p, key) => key === "env" ? productEnvironment(p)
      : key === "mode" ? (p.mode === "rental" ? "rental" : "fixo") : p[key];
    if (product && attribute(product, field) === value) return;
    const mode = field === "mode" ? value : panel.mode;
    let candidates = productsForMode(mode).filter(p => attribute(p, field) === value);
    // Nunca abandona a opção clicada. Os seletores inferiores mantêm as escolhas
    // superiores; ao mudar um superior, preserva as demais sempre que disponíveis.
    if (product && field !== "mode") {
      const order = mode === "rental" ? ["pitch", "size", "env", "style"] : ["env", "pitch", "size"];
      const parents = order.slice(0, order.indexOf(field));
      candidates = candidates.filter(p => parents.every(key => attribute(p,key) === attribute(product,key)));
    }
    const preferences = ["env","pitch","size","style"];
    const score = p => product ? preferences.reduce((sum,key,index) =>
      sum + (attribute(p,key) === attribute(product,key) ? 2 ** (preferences.length-index) : 0), 0) : 0;
    candidates.sort((a,b) => score(b)-score(a));
    const nextProduct = candidates[0];
    selectPanelProduct(panel,nextProduct);
    if (product && nextProduct && preferences.some(key =>
      key !== field && attribute(product,key) !== attribute(nextProduct,key))) {
      showStatus("Combinação disponível selecionada: " + nextProduct.name);
    }
  }

  function updateExtraInput(target) {
    const inputValue = target.type === "number" ? target.valueAsNumber : target.value;
    const index = Number(target.dataset.index);
    if (target.name.startsWith("processor")) {
      const processor = state.processors[index];
      if (!processor) return;
      if (target.name === "processorName") {
        processor.name = target.value;
        processor.unitPrice = numeric(catalog.processors.find(item => item[0] === target.value)?.[1]);
      } else if (target.name === "processorQty") processor.qty = integer(inputValue);
      else if (target.name === "processorUnitPrice") processor.unitPrice = numeric(inputValue);
    } else if (target.name.startsWith('bumper')) {
      const item = state.bumperItems[index];
      if (!item) return;
      if (target.name === 'bumperName') { item.name = target.value; item.unitPrice = numeric(catalog.bumpers.find(b => b.name === item.name)?.price); }
      else if (target.name === 'bumperQty') item.qty = integer(inputValue);
      else if (target.name === 'bumperUnitPrice') item.unitPrice = numeric(inputValue);
    } else if (target.name.startsWith("custom")) {
      const item = state.customItems[index];
      if (!item) return;
      if (target.name === "customDescription") item.description = target.value;
      else if (target.name === "customNoPrice") item.noPrice = target.checked;
      else if (target.name === "customQty") item.qty = integer(inputValue);
      else if (target.name === "customUnitPrice") item.unitPrice = numeric(inputValue);
    }
  }

  let formPointerActive = false;
  let pendingFormRender = false;
  function requestFormRender() {
    if (formPointerActive) pendingFormRender = true;
    else renderForm();
  }

  function handleFormInput(event) {
    const target = event.target;
    if (!(target instanceof HTMLInputElement || target instanceof HTMLSelectElement || target instanceof HTMLTextAreaElement)) return;
    if (target.dataset.includedId) {
      const item = state.includedCards.find(card => card.id === target.dataset.includedId);
      if (!item || !target.checkValidity()) return;
      if (target.name === 'includedQty') { item.qty = target.value === '' ? null : target.valueAsNumber; item.automatic = false; }
      else if (target.name === 'includedLabel') item.label = Core.text(target.value, 160, false, false);
      includedCards(); updateLiveSummary(); schedulePreview(); return;
    }
    if (target.inputMode === "decimal" && target.type === "text") {
      const parsed = Core.parseMoneyInput(target.value);
      const valid = parsed.valid && parsed.value >= 0 && parsed.value <= 1e9;
      target.setCustomValidity(valid ? "" : "Informe um valor válido, como 2.850,00, maior ou igual a zero.");
      target.setAttribute("aria-invalid", String(!valid));
      if (!valid) return;
    }
    if (target.name === "clientDocument") target.value = formatCnpj(target.value);
    if (target.dataset.uid) updatePanelInput(target);
    else if (target.dataset.index !== undefined) updateExtraInput(target);
    else updateScalar(target.name, target.type === "number" ? target.valueAsNumber : target.value, target.checked);
    if (target.name === "clientState") state.panels.forEach(panel => {
      if (!panel.priceEdited) panel.unitPrice = suggestedPrice(productById(panel.productId));
    });
    schedulePreview();
    updateLiveSummary();
    if (event.type === "change" && ["panelDimensions", "panelWidth", "panelHeight"].includes(target.name) && target.checkValidity()) requestFormRender();
    if (event.type === "change" && ["installationEnabled", "freightEnabled", "freightPrice", "clientState", "panelProduct", "processorName", "bumperName", "showAvista", "showCartao", "showBoleto", "customNoPrice"].includes(target.name)) requestFormRender();
  }

  function handleAction(event) {
    const button = event.target.closest("button[data-action]");
    if (!button) return;
    const action = button.dataset.action;
    // A opção ativa não troca o produto nem redefine preços editados.
    if (action === "set-option" && button.getAttribute("aria-pressed") === "true") return;
    pendingFormRender = false;
    if (action !== "remove-option") removeOptionPending = null;
    if (action === 'toggle-theme') document.getElementById('themeToggleBtn').click();
    else if (action === 'toggle-panel-case') { const panel = state.panels.find(item => item.uid === button.dataset.uid); if (panel) panel.noCase = !panel.noCase; }
    else if (action === 'toggle-scalar') updateScalar(button.dataset.name, '', button.dataset.value === 'true');
    else if (action === 'set-freight-fob') { state.freightEnabled = false; state.freightPrice = 0; state.freightDescription = 'Frete por conta do comprador'; }
    else if (action === 'set-freight-free') { state.freightEnabled = true; state.freightPrice = 0; state.freightDescription = 'Frete grátis'; }
    if (action === "remove-included") {
      const item = state.includedCards.find(card => card.id === button.dataset.includedId);
      if (item) item.removed = true;
    } else if (action === "reset-included") {
      const item = state.includedCards.find(card => card.id === button.dataset.includedId);
      if (item) item.automatic = true;
    } else if (action === "restore-included") state.includedCards.forEach(item => { item.removed = false; });
    else if (action === "add-included") {
      if (state.includedCards.length >= 100) { showStatus("Limite de 100 itens inclusos atingido.", true); return; }
      state.includedCards.push({ id: nextId('custom-included'), label:'Item incluso', qty:1, automatic:false, removed:false });
    } else if (action === "select-option") {
      const index = Number(button.dataset.optionIndex);
      if (index === state.activeOption || !state.options[index]) return;
      syncActiveOption(); loadOption(index);
    } else if (action === "add-option") {
      if (state.options.length >= MAX_OPTIONS) { showStatus("O PDF aceita até " + MAX_OPTIONS + " opções.", true); return; }
      syncActiveOption();
      const source = state.activeOption, copy = JSON.parse(JSON.stringify(pickOption(state)));
      copy.panels.forEach(panel => { panel.uid = nextId("panel"); });
      copy.optionTitle = ""; copy.optionSubtitle = "";
      state.options.push(normalizeOption(copy));
      loadOption(state.options.length - 1);
      showStatus("Opção " + state.options.length + " criada como cópia da Opção " + (source + 1) + ". Troque o modelo e os valores.");
    } else if (action === "remove-option") {
      if (!hasMultipleOptions()) return;
      removeOptionPending = state.activeOption;
    } else if (action === "confirm-remove-option") {
      if (!hasMultipleOptions()) return;
      const removed = state.activeOption;
      state.options.splice(removed, 1);
      // Páginas ocultas de opções mudam de posição: volta a exibir todas as páginas de opção.
      state.hiddenPages = state.hiddenPages.filter(id => !/^(option|investment-option):/.test(id));
      loadOption(Math.max(0, removed - 1));
      showStatus("Opção " + (removed + 1) + " removida.");
    } else if (action === "set-option") {
      const name = button.dataset.name;
      const value = button.dataset.value;
      if (name === "panelMode" || name === "panelMeasure") {
        const panel = state.panels.find(item => item.uid === button.dataset.uid);
        if (!panel) return;
        if (name === "panelMode") {
          applyPanelAttr(panel, name, value);
        } else panel.measure = value;
      } else if (["panelPitch", "panelSize", "panelEnv", "panelStyle", "panelUsofixoEnv", "panelUsofixoPitch", "panelUsofixoSize"].includes(name)) {
        const panel = state.panels.find(item => item.uid === button.dataset.uid);
        if (!panel) return;
        applyPanelAttr(panel, name, value);
      } else if (name === 'validity') state.validity = value;
    } else if (action === "add-panel") {
      if (!productsForMode(button.dataset.mode).length) { showStatus("Nenhum produto desta linha está habilitado no Gestor.", true); return; }
      state.panels.push(createPanel(button.dataset.mode));
    }
    else if (action === "remove-panel") state.panels = state.panels.filter(panel => panel.uid !== button.dataset.uid);
    else if (action === "add-processor") {
      const first = catalog.processors[0];
      state.processors.push({ name: first[0], qty: 1, unitPrice: numeric(first[1]) });
    } else if (action === "remove-processor") state.processors.splice(Number(button.dataset.index), 1);
    else if (action === 'add-bumper') { const first = catalog.bumpers?.[0]; if (first) state.bumperItems.push({name:first.name,qty:1,unitPrice:numeric(first.price)}); }
    else if (action === 'remove-bumper') state.bumperItems.splice(Number(button.dataset.index),1);
    else if (action === "add-custom") state.customItems.push({ description: "Item personalizado", qty: 1, unitPrice: 0 });
    else if (action === "remove-custom") state.customItems.splice(Number(button.dataset.index), 1);
    renderForm();
    renderPreview();
    saveDraft();
  }

  async function waitForImages() {
    const images = [...byId("proposalPages").querySelectorAll("img")];
    await Promise.all(images.map(image => image.decode().catch(() => {})));
    const broken = images.filter(image => !image.naturalWidth);
    if (broken.length) throw new Error("Não foi possível carregar " + broken.length + " imagem(ns). Atualize as fotos e tente novamente.");
  }

  async function preparePdfPhotos() {
    // O PDF usa cópias leves das fotos; arquivos e prévia continuam com os originais.
    const photos = [...byId("proposalPages").querySelectorAll(".proposal-product-shot img, .proposal-company-storefront img")];
    const cache = new Map(), prepared = [];
    for (const image of photos) {
      const original = image.getAttribute("src");
      if (!cache.has(original)) {
        const scale = Math.min(1, 1800 / Math.max(image.naturalWidth, image.naturalHeight));
        const canvas = document.createElement("canvas");
        canvas.width = Math.max(1, Math.round(image.naturalWidth * scale));
        canvas.height = Math.max(1, Math.round(image.naturalHeight * scale));
        const context = canvas.getContext("2d");
        if (!context) throw new Error("Não foi possível preparar as fotos para o PDF.");
        context.fillStyle = "#0a0a0a";
        context.fillRect(0, 0, canvas.width, canvas.height);
        context.drawImage(image, 0, 0, canvas.width, canvas.height);
        cache.set(original, canvas.toDataURL("image/jpeg", .92));
      }
      prepared.push({ image, original, optimized:cache.get(original) });
    }
    const restore = () => prepared.forEach(({image, original}) => image.setAttribute("src", original));
    try {
      prepared.forEach(({image, optimized}) => image.src = optimized);
      await Promise.all(prepared.map(({image}) => image.decode()));
    } catch (error) { restore(); throw error; }
    return restore;
  }

  function fitPreview() {
    const viewport = byId("proposalPagesViewport");
    if (!viewport?.clientWidth) return;
    viewport.style.setProperty("--page-scale", Math.min(1, Math.max(.2, (viewport.clientWidth - 48) / 794)));
  }

  function safeFilename() {
    const name = (state.clientName || "cliente").normalize("NFD").replace(/[\u0300-\u036f]/g, "")
      .replace(/[^a-zA-Z0-9 -]/g, "").trim().replace(/\s+/g, "-").slice(0, 64) || "cliente";
    return `Proposta-BSL-${name}.pdf`;
  }

  function invalidPanelMessage() {
    for (let index = 0; index < state.options.length; index++) {
      const message = withOption(index, () => {
        const invalid = state.panels.find(panel => panel.measure === "size" && !panelLayout(panel).valid);
        if (invalid) return panelLayout(invalid).error;
        if (!hasMultipleOptions()) return "";
        const unpriced = state.panels.find(panel => productById(panel.productId)?.manualPriceOnly && !numeric(panel.unitPrice));
        if (unpriced) return "Informe o valor da placa " + productById(unpriced.productId).name + ".";
        return lineItems().length ? "" : "Adicione um produto antes de exportar.";
      });
      if (message) return hasMultipleOptions() ? "Opção " + (index + 1) + ": " + message : message;
    }
    return "";
  }
  async function exportPdf() {
    if (exportInProgress) return;
    const form = byId("proposalForm");
    if (!form.reportValidity()) { showStatus("Revise os campos destacados antes de exportar.", true); return; }
    const invalidMeasure = invalidPanelMessage();
    if (invalidMeasure) { showStatus(invalidMeasure, true); return; }
    if (!lineItems().length) { showStatus("Adicione um produto antes de exportar.", true); return; }
    const finish = beginExport();
    if (!finish) return;
    showStatus("Preparando páginas A4...");
    let restorePhotos = () => {};
    try {
      renderPreview();
      await waitForImages();
      restorePhotos = await preparePdfPhotos();
      if (document.fonts?.ready) await document.fonts.ready;
      document.body.classList.add("proposal-printing");
      await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
      if (window.bslDesktop?.saveProposalPdf) {
        const result = await window.bslDesktop.saveProposalPdf(safeFilename());
        if (result?.canceled) showStatus("Exportação cancelada.");
        else if (result?.ok) showStatus(window.bslMobile?.isNative ? "PDF preparado. Destino escolhido no compartilhamento do iPhone." : "PDF salvo com sucesso.");
        else throw new Error(result?.error || "Não foi possível salvar o PDF.");
      } else {
        window.print();
        showStatus("Janela de impressão aberta. Escolha Salvar como PDF.");
      }
    } catch (error) {
      console.error(error);
      showStatus(error.message || "Não foi possível gerar o PDF.", true);
    } finally {
      restorePhotos();
      document.body.classList.remove("proposal-printing");
      finish();
    }
  }

  function setupEvents() {
    window.addEventListener("bsl-catalog-changed", () => {
      state.panels.forEach(panel => { if (!panel.priceEdited) panel.unitPrice = suggestedPrice(productById(panel.productId)); });
      renderForm(); renderPreview(); saveDraft();
    });
    byId("proposalUseQuoteBtn").addEventListener("click", () => {
      if (blockOutputForInvalidFreight()) { showStatus("Revise os dados do orçamento antes de importá-lo.", true); return; }
      testSetState(window.BSLQuoteExport()); saveDraft();
      showStatus(hasMultipleOptions() ? "Cliente, itens e valores copiados do orçamento atual para a Opção " + (state.activeOption + 1) + "."
        : "Cliente, itens e valores copiados do orçamento atual.");
    });
    byId("proposalRefreshImagesBtn").addEventListener("click", async event => {
      event.currentTarget.disabled = true;
      try { await loadProductImages(); renderForm(); renderPreview(); }
      finally { byId("proposalRefreshImagesBtn").disabled = false; }
    });
    byId("proposalBackupBtn").addEventListener("click", async () => {
      syncActiveOption();
      const { visible, ...draft } = state;
      const blob = new Blob([JSON.stringify({ format:"bsl-proposal", version:2, draft }, null, 2)], { type:"application/json" });
      try {
        const result = await downloadBlob(blob, safeFilename().replace(".pdf", ".json"));
        showStatus(result?.canceled ? "Exportação cancelada." : window.bslMobile?.isNative ? "Backup preparado. Destino escolhido no compartilhamento do iPhone." : "Backup da proposta salvo.");
      } catch (error) { showStatus(error.message || "Não foi possível exportar o backup.", true); }
    });
    byId("proposalImportBtn").addEventListener("click", () => byId("proposalImportFile").click());
    byId("proposalImportFile").addEventListener("change", async event => {
      const file = event.target.files?.[0]; event.target.value = "";
      if (!file) return;
      try {
        if (file.size > 1024 * 1024) throw new Error("O backup deve ter até 1 MB.");
        const backup = JSON.parse(await file.text());
        if (backup.format !== "bsl-proposal" || backup.version !== 2 || !validDraft(backup.draft)) throw new Error("Backup de proposta inválido.");
        testSetState({ options: null, ...backup.draft }); saveDraft(); showStatus("Proposta restaurada.");
      } catch (error) { showStatus(error.message, true); }
    });
    new ResizeObserver(fitPreview).observe(byId("proposalPagesViewport"));
    byId("proposalForm").addEventListener("pointerdown", () => { formPointerActive = true; }, true);
    const finishFormPointer = () => {
      if (!formPointerActive) return;
      formPointerActive = false;
      // O click executa primeiro a ação no botão original; em um gesto cancelado,
      // a atualização pendente é concluída sem selecionar nenhum produto.
      setTimeout(() => {
        if (pendingFormRender) { pendingFormRender = false; renderForm(); }
      }, 0);
    };
    document.addEventListener("pointerup", finishFormPointer);
    document.addEventListener("pointercancel", finishFormPointer);
    byId("proposalForm").addEventListener("submit", event => event.preventDefault());
    byId("proposalThumbnails").addEventListener("keydown", event => { if (event.target.classList.contains("proposal-thumbnail") && ["Enter", " "].includes(event.key)) { event.preventDefault(); event.target.click(); } });
    byId("toggleAppViewBtn").addEventListener("click", () => toggleView());
    byId("proposalForm").addEventListener("input", handleFormInput);
    byId("proposalForm").addEventListener("change", handleFormInput);
    byId("proposalForm").addEventListener("click", handleAction);
    byId("proposalDownloadPdfBtn").addEventListener("click", exportPdf);
    byId("proposalThumbnails").addEventListener("click", event => {
      const actionButton = event.target.closest("button[data-action]");
      if (actionButton?.dataset.action === "hide-page") {
        const title = actionButton.dataset.pageTitle;
        const id = actionButton.dataset.pageId;
        if (byId("proposalPages").children.length <= 1) return;
        if (id && !state.hiddenPages.includes(id)) state.hiddenPages.push(id);
        renderPreview();
        saveDraft();
        showStatus(`Página "${title}" removida do PDF.`);
        return;
      }
      if (actionButton?.dataset.action === "restore-pages") {
        state.hiddenPages = [];
        renderPreview();
        saveDraft();
        showStatus("Todas as páginas foram restauradas.");
        return;
      }
      const thumbnail = event.target.closest(".proposal-thumbnail");
      if (!thumbnail) return;
      const pageElement = byId("proposalPages").querySelector(`[data-page-index="${thumbnail.dataset.pageIndex}"]`);
      pageElement?.scrollIntoView({ behavior: "smooth", block: "start" });
      byId("proposalThumbnails").querySelectorAll(".proposal-thumbnail").forEach(item => item.classList.toggle("is-active", item === thumbnail));
    });
  }

  function testSetState(patch) {
    if (!patch || typeof patch !== "object") return;
    if ('customItems' in patch && !('bumperItems' in patch)) state.bumperItems = [];
    const legacyCard = 'cardMarkupPct' in patch && !('cardPerInstallmentPct' in patch) && !('cardMinimumPct' in patch);
    // O acréscimo único dos rascunhos antigos dá lugar à nova regra mensal.
    if ('boletoMarkupPct' in patch) {
      if (!('boletoMonthlyInterestPct' in patch)) state.boletoMonthlyInterestPct = 1.5;
      if (!('boletoSecondInstallments' in patch)) state.boletoSecondInstallments = 24;
    }
    // Finaliza o campo atual antes de aplicar o backup, evitando um change tardio
    // do formulário antigo sobrescrever a quantidade que acabou de ser restaurada.
    if (byId("proposalForm")?.contains(document.activeElement)) document.activeElement.blur();
    // Backups anteriores preservam cada linha livre como um card editável.
    if ('includedItems' in patch && !('includedCards' in patch)) {
      const legacy = String(patch.includedItems || '').split('\n').map(line => line.trim()).filter(Boolean);
      state.includedCards = legacy.length ? [
        ...INCLUDED_DEFAULTS.map(([id,label]) => ({id,label,qty:null,automatic:true,removed:true})),
        ...legacy.slice(0,89).map(label => ({id:nextId('custom-legacy'),label:label.slice(0,160),qty:null,automatic:false,removed:false}))
      ] : [];
    }
    Object.entries(patch).forEach(([key, value]) => {
      if (key === "panels" && Array.isArray(value)) {
        state.panels = value.map(panel => ({ ...createPanel(panel.mode || "fixo", panel.productId), ...panel, uid: panel.uid || nextId("test-panel") }));
      } else if (key === "clientDocument") state[key] = formatCnpj(value);
      else if (key === "options" || key === "activeOption") return;
      else if (key in state) state[key] = value;
    });
    if ("options" in patch) {
      if (Array.isArray(patch.options) && patch.options.length) {
        state.options = patch.options.slice(0, MAX_OPTIONS).map(normalizeOption);
        const active = Number.isInteger(patch.activeOption) ? patch.activeOption : 0;
        loadOption(Math.min(Math.max(0, active), state.options.length - 1));
      } else { state.options = [pickOption(state)]; state.activeOption = 0; }
    } else syncActiveOption();
    // Validades retiradas (como "até 31/10") voltam para 7 dias.
    if (!VALIDITIES.some(([key]) => key === state.validity)) state.validity = "7d";
    if (legacyCard) { state.cardPerInstallmentPct = numeric(patch.cardMarkupPct) / integer(state.cardInstallments); state.cardMinimumPct = 0; }
    if (legacyCard || ['cardInstallments','cardPerInstallmentPct','cardMinimumPct'].some(key => key in patch)) syncCardInterest();
    renderForm();
    renderPreview();
  }

  async function initialize(loadedCatalog) {
    catalog = loadedCatalog;
    state.panels = [createPanel("fixo", "p4-96")];
    state.options = [pickOption(state)];
    try {
      const draft = JSON.parse(localStorage.getItem(DRAFT_KEY) || "null");
      if (validDraft(draft)) testSetState({ options: null, ...draft });
    } catch { /* An invalid draft does not prevent opening the app. */ }
    await loadProductImages();
    setupEvents();
    renderForm();
    renderPreview();
    window.BSLProposalTest = {
      show: () => toggleView(true), hide: () => toggleView(false), setState: testSetState,
      getState: () => JSON.parse(JSON.stringify(state)),
      pageCount: () => byId("proposalPages").querySelectorAll(".proposal-page").length,
      render: renderPreview
    };
  }

  function waitForCatalog(attempt = 0) {
    if (window.BSLQuoteCatalog) return initialize(window.BSLQuoteCatalog);
    if (attempt > 200) {
      console.error("O catálogo do orçamento não ficou disponível para a proposta em PDF.");
      return;
    }
    setTimeout(() => waitForCatalog(attempt + 1), 50);
  }

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", () => waitForCatalog(), { once: true });
  else waitForCatalog();
})();




