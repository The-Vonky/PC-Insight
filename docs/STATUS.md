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

## Passive RC1 — independent candidate (PR #3, not integrated)
Source feat/passive-mvp-rc1; inspected revision fd0a5d57d730108e0098e862096bd1b0d3cbf0c7; evidence-only descendant a46c69e8328151103da85196829436467d8de9a3. Package-only ref snapshot/passive-rc1 at 1e3949338dd8758c05ac22844cebba03f02b3225. Snapshot has exactly 15 allowlisted files with verified blob SHAs; never merge snapshot. [PR #3](https://github.com/The-Vonky/PC-Insight/pull/3), [candidate ZIP](https://github.com/The-Vonky/PC-Insight/archive/1e3949338dd8758c05ac22844cebba03f02b3225.zip). Root launcher, cancellation, offline packager and synthetic smoke prepared; physical acceptance pending. CORE-02 now batches 44 C# assertions, 7 Rust fixtures and 55 prior pure PowerShell checks plus synthetic report and packaging validation on the exact source candidate. No new run triggered. Only one runner job, same 10-minute configured timeout; not a cost guarantee. A pass does not approve either merge or actual hardware. No new features in frozen candidates before this checkpoint.

Additional evidence (16/12/2026): independent Python transcription of the scalar fixture (16 lanes, 10,000 steps) produced 6a50f5828004c498, equal to upstream expected vector. This checks the mathematical reference only, not the compiled Rust implementation. Assistant environment has no dotnet, rustc or Windows PowerShell; DNS and public metadata download failed. Account billing endpoints rejected by connector; no confirmed remaining allowance. No external deployment, expenditure, merge or live load performed. User requested maximal autonomous work; retain authorization boundaries and consolidate unavoidable human decisions into one checkpoint.

## CORE-02 — refinamento do lote de CI
Workflow b834d826a2df7d1419b97f0c778fc6a1ad157474: prioriza smoke passivo e empacotamento independentes; checkout e revisão de SHA do core separados; C# e Rust têm dependências próprias, escalar e memória não se bloqueiam mutuamente. As etapas elegíveis continuam após falha anterior se o job não for cancelado. Veredito final exige success em 10 etapas, falha/skip/desconhecido não promovem candidata. Inspeção estática conferiu 11 IDs únicos, 10 mapeamentos de resultado e referências de dependência; modelo de referência do veredito exercitado em 761 combinações (uma execução abstrata completa e desvios simples/duplos), não é execução de YAML ou CI. Timeout global ainda pode interromper etapas, e runner real é necessário. Confirmado nesta sessão: dotnet/rustc/cargo/pwsh/powershell/csc/mcs/mono ausentes do ambiente isolado; download oficial de metadados .NET falhou por DNS e ferramenta de download. SDK 10.0.405 confirmado na página oficial Microsoft. Sem CI, despesa, merge, expansão do produto ou nova branch. PR #3 e snapshot intactos. Próxima decisão indispensável: executar lote em ambiente autorizado, com franquia disponível ou limite de custo autorizado; não ampliar código antes de resultado.

## RC2 candidate delta — 2026-12-16
PR #3 now includes optional read-only SMART/CPUID/AMD providers, off by default, Job Object guard before optional provider invocation, explicit provider states and SMART alert integration. Runtime source a4abcd26815f190847aef415fc5cf889ce9f756c; evidence-only head 7245b4ecf7a531d565cea331bc43f7fa0dae8b81. 23 allowlist entries verified, seven targeted scripts and 16 literal dependency references inspected. Existing RC1 package remains unchanged. CORE-02 workflow now pins RC2 for smoke/packaging (69 prior PowerShell rules, compile guard and negative guard fixture, syntax and synthetic report) plus 44 C# and 7 Rust cases (120 numbered checks prepared, not executed). New guard requires Windows lifecycle validation, no production advanced-provider authorization. Local toolchain discovery found none of dotnet/rustc/cargo/pwsh/powershell/csc/mcs/mono. CI quota still not confirmed; no new run/expense, merge, hardware access or active benchmarks. Preserve candidate and prior baseline. Next action: execute the frozen batch in authorized environment, then fix actual failures and perform physical acceptance; no further speculative safety claims.
