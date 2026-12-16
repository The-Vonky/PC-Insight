# PC Insight — STATUS e handoff

Consulta 2026-12-16; baseline main 98c2db76f61c41c9534c354adce3e3fd70f66553. Projeto privado pessoal, Windows local-first, investimento inicial sem custo adicional. Autoridade de produto: proprietário humano; revisores independentes ainda não atribuídos. Contar Brasil: estação usada para prova passiva informada, não autorização geral de instalação, piloto ou uso de dados corporativos. Metodologia v3.0 adaptada; alçadas restritas em AGENTS.md.

| Marco | Estado de baseline | Evidência / próximo requisito |
|---|---|---|
| PC-00 | Discovery concluído | docs/PC-00-DISCOVERY.md |
| PC-01 | Auditoria parcial | Issue #1; CORE-02 compilação e fixtures pendentes |
| PC-02 | ADR condicional | docs/ADR-001-DESKTOP-FOUNDATION.md; seleção formal pendente |
| PC-03 | PoC passiva demonstrada | DESKTOP-01, execução visual em uma estação |
| PC-04 | Validação parcial | Hardware diverso e fontes independentes pendentes |
| PC-05 | Regras preliminares | ASSESS-01; paridade C# pendente |
| PC-06 | Protótipo desktop | WPF ainda não iniciado |
| PC-07 | Não homologado | Piloto exige autorização e aceite próprio |
| PC-08 | Não iniciado | Fora do incremento |

## CORE-02 (candidata, não integrada)
Branch feat/core-02-certification; Issue #1. Modo STANDARD para build e regras puras; CRITICAL para futuro acesso privilegiado/controle de carga, fora do escopo. Objetivo: SDK 10.0.405 fixo, restore sem fontes NuGet, build sem avisos, 44 asserções C# e 7 testes Rust de correção. Workflow de 10 minutos no Windows 2025, somente evento de retirar PR de Draft (ready_for_review), sem segredos, token de leitura, ações fixadas por SHA. Setup baixa toolchains oficiais; não afirmar build hermético. Nenhuma CI iniciada nesta preparação; custo/franquia ainda a verificar. Validar diff antes de autorizar CI e registrar SHA e resultado no PR. Revisão independente antes de merge, sem fechar Issue #1.

## Memória técnica / próximos riscos
- 86 verificações da regressão PowerShell em 7363300, 12 de BENCH-02 e 15 de ASSESS-01 (113 acumuladas, não C#). docs/evidence/ contém evidências específicas. Última CI confirmada CPUID em d5e046e, não comprova main atual.
- CORE-01: regras de espaço e avaliação tipadas; adapter JSON e demais regras pendentes. Testes C# não executados ainda. Núcleos Rust importados somente para fixtures de correção, sem motor cronometrado.
- CPU térmica indisponível, watchdog operacional não validado, SMART parcial; não executar carga ou instalar driver. Próxima revisão ao validar ambiente laboratorial autorizado, compatibilidade e provedor.
- UX-03 não testada. Próximo incremento: aplicação passiva portátil, sem benchmark, depois de comprovar build e paridade. Não criar frentes dependentes de contrato instável.
- Sem release comercial; sem homologação operacional. Próximo checkpoint: resultado do CORE-02 e revisão independente. Sem agentes adicionais confirmados.
