# BSL CRM

App para iPad da **BSL LIGHT**: WhatsApp Web com **respostas rápidas** e o
**Fazedor de Orçamento BSL** integrados, no visual preto e vermelho do Fazedor.
Instalado pelo [SideStore](https://sidestore.io), sem Mac e sem conta paga de desenvolvedor.

> ⚠️ Repositório **público** (necessário para o source do SideStore). O Fazedor de Orçamento,
> com a tabela de preços, faz parte do app. **Nunca** coloque aqui backups da WaSpeed ou dados de
> clientes (o `.gitignore` já bloqueia os nomes comuns): eles ficam só no iPad.

## O que o app faz

| Aba | Função |
| --- | --- |
| **WhatsApp** | WhatsApp Web em tela cheia com o **painel de Respostas Rápidas à direita da conversa** (busca, filtros Todas / Mais usadas / Categoria / Tipo / Sem categoria; um toque envia; o **olho** abre "Editar e enviar": muda textos e pula passos só naquele envio; em Todas as respostas ficam em **pastas por categoria** que abrem e fecham e dá para **arrastar** e mudar a ordem). A barra de envio fica na conversa do envio (várias conversas enviam ao mesmo tempo). Áudios vão como mensagem de voz (MP3/M4A são convertidos para OGG/Opus no iPad). No painel também ficam a anotação do cliente, **Salvar contato** (como "Nome Segmento", ex.: "João Igreja"; quem não está salvo é salvo sozinho), **CNPJ encontrado na conversa** (Consultar abre a aba Cadastro), **Áudios do cliente** e **Colar orçamento**. Com a chave da OpenAI, a **transcrição aparece embaixo de cada áudio** recebido na conversa. O painel pode ser escondido (⌘R mostra de novo). O menu da esquerda fica escondido e aparece ao passar o mouse na borda esquerda (ou tocando na borda). |
| **Relatórios** | Leads novos, orçamentos enviados, fechados, perdidos, taxa de fechamento, leads por dia, respostas mais usadas, entradas por coluna e funil de agora. Período: hoje, 7 dias, 30 dias, este mês, mês passado. |
| **Respostas** | Categorias e respostas rápidas em sequência: texto (com "digitando…"), áudio (com "gravando…"), imagem, vídeo, arquivo, contato, Pix, **orçamento**, mover no Kanban, etiquetas, marcar não lida. Variáveis: `#primeiroNome`, `#nome`, `#numero`. |
| **Orçamento** | Fazedor de Orçamento BSL rodando dentro do app. Monte o orçamento e volte para a conversa: **Colar orçamento** envia a imagem na hora, sem baixar nem copiar. "Proposta em PDF" também fica pronta para colar. |
| **Vídeos** | Vídeos e fotos de painel importados de um **.zip ou .rar**. 1 toque mostra, 2 toques enviam na conversa aberta. |
| **Cadastro** | Portal DF-e/CCC da SVRS (consulta de CNPJ). |
| **Pedidos** | Site pedido.bsllight.com.br com o **Assistente** (ChatGPT) ao lado: escreva ou dite o pedido e ele lança no site, lendo os campos da página aberta no app (API da OpenAI). Antes de clicar em botão que grava/envia, o app pede confirmação. Só navega em páginas da bsllight.com.br. |
| **Ajustes** | Backup automático diário (pasta do iCloud Drive escolhida), contatos, chave da OpenAI (Keychain; transcrição e Assistente dos Pedidos), importar da WaSpeed, conectar/desconectar o WhatsApp. |

### Backup da BSL na nuvem
O branch `backup-data` (pasta `backup/`) pode guardar um backup **criptografado com AES-256-GCM** (sem o código de 20 letras ninguém lê os dados). Quando existe, o app oferece **Restaurar backup da BSL** na abertura e em **Ajustes**. Para gerar: `python3 scripts/pack_backup.py <pasta com data.json e media/> <pasta temporária> backup "Nome do backup"`.

### Fluxo do orçamento
1. Na conversa do cliente, passe o mouse na borda esquerda e toque em **Orçamento**.
2. Monte a configuração (produto, medida, estado…).
3. Volte para **WhatsApp** → **Colar orçamento** (embaixo do painel da direita). O botão **PDF** ao lado envia a proposta.
   (Ou use o botão **Enviar para Fulano** no topo da aba Orçamento.)

Também dá para criar uma resposta rápida com o passo **Orçamento (imagem)**, por exemplo:
texto "Segue seu orçamento, #primeiroNome" → imagem do orçamento → mover para a coluna "Enviei orçamento".

## Importar da WaSpeed
1. Passe o `WaSpeed-backup.zip` para o iPad (iCloud Drive, Google Drive, OneDrive…).
2. No app: **Ajustes → Importar da WaSpeed** → escolha o `.zip`
   (ou o arquivo `000005.log` da pasta `2-dados/Local Extension Settings/...`).
3. Confirme. São importados: colunas do Kanban com as conversas, respostas rápidas com áudios,
   vídeos e imagens, categorias e anotações. Tokens/chaves do backup são ignorados.

Os dados ficam só no iPad (Application Support do app). Use **Ajustes → Backup** para exportar.

## Instalar no iPad

### Pelo source do SideStore (recebe atualizações)
No SideStore: **Sources → +** e cole:

```
https://raw.githubusercontent.com/kauann2006-pixel/BSLCRM/main/sidestore/apps.json
```

Depois, em **Browse**, instale o **BSL CRM**. Cada nova versão publicada aparece como atualização.

### Manual
Baixe o `BSLCRM.ipa` em **Releases** (ou o artefato do último build na aba **Actions**) e abra com o SideStore.

### Primeiro uso
Abra o app, vá em **WhatsApp** e leia o QR code (celular → WhatsApp → Aparelhos conectados).

Limites da conta Apple gratuita no SideStore: renovar a cada 7 dias (o SideStore faz isso
sozinho) e no máximo 3 apps ativos.

## Publicar uma versão
Todo envio (push) para a branch `main` gera uma versão nova automaticamente (`1.0.<número do build>`):
o GitHub Actions compila, cria a Release com o `BSLCRM.ipa` e atualiza `sidestore/apps.json`.
O iPad recebe a atualização pelo SideStore. Para mudar o começo da versão (ex.: 1.1), edite
`MARKETING_VERSION` no `project.yml`.

## Como funciona por dentro
- **SwiftUI**, iPadOS 16+. Projeto descrito em `project.yml` ([XcodeGen](https://github.com/yonaskolb/XcodeGen)).
- **WhatsApp**: `WKWebView` com o WhatsApp Web (identificado como Safari do Mac) + a biblioteca aberta
  [WA-JS](https://github.com/wppconnect-team/wa-js) (Apache-2.0, `Resources/Web/wa-js.js`) e a ponte
  `Resources/Web/bridge.js`.
- **Orçamento**: arquivos do Fazedor em `Resources/Fazedor`, servidos em `bsl://localhost/` por
  `FazedorSchemeHandler` (mesmas rotas `/api/fazedor/*` do servidor do Windows). `Resources/Web/fazedor-shim.js`
  troca as funções do Windows (salvar, copiar, PDF) pelas do iPad.
- **Importador WaSpeed**: lê o LevelDB do `chrome.storage` direto do `.zip` (`Sources/Import`).
- **.rar** na aba Vídeos: biblioteca UnRAR da RARLAB (`BSLCRM/ThirdParty/unrar`, licença em `license.txt`),
  pela ponte em C `Sources/Videos/Rar/bsl_unrar.*`. UnRAR source code may be used in any software to handle
  RAR archives without limitations free of charge, but cannot be used to develop RAR (WinRAR) compatible
  archiver and to re-create RAR compression algorithm, which is proprietary. Distribution of modified UnRAR
  source code in separate form or as a part of other software is permitted, provided that full text of this
  paragraph, starting from "UnRAR source code" words, is included in license, or in documentation if license
  is not available, and in source code comments of resulting package.
- **Relatórios**: histórico de eventos só no iPad (`Application Support/BSLCRM/eventos.jsonl`).

```
BSLCRM/Sources/App           estrutura, tema, navegação
BSLCRM/Sources/WhatsApp      WhatsApp Web + painel de respostas à direita
BSLCRM/Sources/Kanban        quadro Kanban
BSLCRM/Sources/Reports       relatórios e histórico de eventos
BSLCRM/Sources/Contacts      salvar contato "Nome Segmento"
BSLCRM/Sources/Videos        aba Vídeos (zip, rar)
BSLCRM/Sources/QuickReplies  respostas rápidas (lista, editor, execução)
BSLCRM/Sources/Quote         Fazedor de Orçamento
BSLCRM/Sources/Import        importador WaSpeed (LevelDB + zip)
BSLCRM/Sources/Store         modelos e armazenamento local
```

### Atualizar o Fazedor de Orçamento
Copie os arquivos novos do Fazedor (`index.html`, `app.js`, `quote-core.js`, `proposal-pdf.*`,
`styles.css`, `sales-header.js`, `assets/`, `fotos-produtos/`) para `BSLCRM/Resources/Fazedor`.
O ranking de vendas (Excel Online) só funciona na versão Windows.

## Aviso
Ferramentas que modificam o WhatsApp Web não são oficiais e vão contra os termos do WhatsApp.
Evite disparos em massa para não ter o número restringido.
