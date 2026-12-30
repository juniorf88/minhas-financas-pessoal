# Controle Financeiro v1.0

App nativo de finanças pessoais para iOS, iPadOS e macOS, feito em SwiftUI e SwiftData, com interface Liquid Glass e sem backend: seus dados ficam só no seu aparelho.

## O que tem na v1.0 (30/12/2026)

- **Tela inicial em dashboard**, com a árvore do saldo: copa densa quando a conta está positiva, seca quando está negativa
- **Contas** em cards, com a logo oficial de cada instituição
- **Cartões**: vários cartões, físico ou digital, bandeira, 4 últimos dígitos e fechamento de fatura opcional
- **Assinaturas no cartão**: cadastro único e cobrança mensal automática na fatura e no extrato, com pausa, reativação e total mensal
- **Despesas** com anel interativo 3D/plano por categoria (hover e clique destacam a categoria) e extrato do mês com receitas editáveis
- **Contas fixas** com vencimentos e **pendências do mês**
- **Investimentos** com cotações do Yahoo Finance
- **Dívidas** com saldo devedor, parcelas e previsão de quitação
- Orçamento mensal com gráfico de pago × pendente
- Login local com Face ID/Touch ID ou PIN
- Backup em arquivo JSON no Google Drive ou OneDrive
- Tema claro e escuro, com troca em um toque

Correções da v1.0 (30/12/2026): tela de boas-vindas e login redesenhados no padrão visual do app nas três plataformas, foto opcional no primeiro acesso, prévia do primeiro acesso em Configurações e ícones completos para iOS, iPadOS e macOS.

## Como instalar no Mac

1. Baixe o arquivo `.dmg` desta Release (quando publicado; o código-fonte já está neste repositório)
2. Abra o `.dmg` e arraste o app para a pasta **Aplicativos**
3. Na primeira abertura, clique com o botão direito no app e escolha **Abrir**; confirme em **Abrir** na janela que aparece

## Aviso sobre o alerta do macOS

Este app ainda não é notarizado pela Apple, porque a notarização exige a conta paga do Apple Developer Program. Por isso, na primeira abertura o macOS mostra o aviso de que não foi possível verificar o app. Isso não significa que ele tenha malware: o código-fonte completo está neste repositório, e você pode compilar por conta própria no Xcode se preferir.

Se o macOS bloquear mesmo assim: Ajustes do Sistema → Privacidade e Segurança → role até a mensagem sobre o app e clique em **Abrir Mesmo Assim**.

## Requisitos

- macOS 14 ou mais recente (Liquid Glass completo no macOS 26)
- Para compilar do código-fonte: Xcode recente, conta Apple gratuita basta para rodar nos seus aparelhos

## Privacidade

Sem backend, sem conta, sem rastreamento. Os dados ficam no aparelho; o backup é um arquivo JSON que você exporta para o seu Google Drive ou OneDrive. A logo de cada banco é carregada do domínio oficial da instituição só para identificação visual.

---

Feito por [Junior Ferreira](https://juniorferreira.dev.br) · [LinkedIn](https://www.linkedin.com/in/juniorf) · Licença MIT
